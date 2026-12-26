class_name TrainingScreen
extends FighterScreen
## Màn hình Tập luyện. Dùng lại thành phần giao diện của FighterScreen, không giữ dữ liệu riêng.

const WARN := Color(0.98, 0.45, 0.35)
const DIM := Color(0.7, 0.7, 0.7)

## Thời gian xem võ sĩ tập trước khi hiện kết quả (bỏ qua được).
const PLAY_SECONDS := 6.0

var group := "boxing"
var drill_id := "bag"
## Bài trong TrainingConfig mà hoạt ảnh đang chọn tính chỉ số theo.
var exercise_id := "hand_strikes"
var stage: ActivityStage
var playing := 0.0
var _progress_bar: ProgressBar
var _info: VBoxContainer
var _left: VBoxContainer
var intensity := TrainingConfig.Intensity.MEDIUM
var minutes := 60
var last_result := {}
var start_button: Button
var _overview: VBoxContainer

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = MobileUI.BG_DARK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	bg.add_child(root)
	MobileUI.apply_root_margins(root, get_viewport(), 14)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	_text(head, "TẬP LUYỆN", 30, ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "Quay lại", func(): closed.emit())
	_nav_bar = MobileUI.build_nav_bar(root, "training", func(t): module_requested.emit(t))
	_overview = VBoxContainer.new()
	_overview.add_theme_constant_override("separation", 6)
	root.add_child(_overview)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	for title in ["Buổi tập", "Lịch sử tập luyện", "Tiến độ"]:
		var scroll := ScrollContainer.new()
		scroll.name = title
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		MobileUI.enable_touch_scroll(scroll, "vertical")
		var page := VBoxContainer.new()
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 8)
		scroll.add_child(page)
		_pages.append(page)
	message = _text(root, "", 18, ACCENT)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_session(_pages[0])

## Sân khấu dựng một lần; phần chữ quanh nó được vẽ lại.
func _build_session(page: VBoxContainer) -> void:
	var mobile := MobileUI.is_mobile()
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	page.add_child(columns)
	_left = VBoxContainer.new()
	if mobile:
		_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_left.size_flags_stretch_ratio = 1.45
	else:
		_left.custom_minimum_size.x = 600
	_left.add_theme_constant_override("separation", 8)
	columns.add_child(_left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	columns.add_child(right)
	stage = ActivityStage.new()
	stage.custom_minimum_size = Vector2(360, 250) if mobile else Vector2(560, 340)
	right.add_child(stage)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 6)
	right.add_child(_info)

func open(p_data: FighterData) -> void:
	if data != p_data:
		last_result = {}
		if data:
			data.training.changed.disconnect(_queue_refresh)
		p_data.training.changed.connect(_queue_refresh)
	playing = 0.0
	super(p_data)

func close() -> void:
	playing = 0.0
	if stage:
		stage.set_active(false)
	super()

func _process(delta: float) -> void:
	if playing <= 0.0 or not visible:
		return
	playing -= delta
	if is_instance_valid(_progress_bar):
		_progress_bar.value = 100.0 * (1.0 - playing / PLAY_SECONDS)
	if playing <= 0.0:
		finish_playback()

func finish_playback() -> void:
	playing = 0.0
	message.text = "Đã hoàn thành buổi tập."
	_queue_refresh()

func refresh() -> void:
	_queued = false
	for box in [_overview, _left, _info] + _pages.slice(1):
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_overview_area()
	_session_page()
	stage.play(drill_id, data)
	_history_page(_pages[1])
	_progress_page(_pages[2])
	MobileUI.refresh_nav_bar(_nav_bar)

# ---------- Tổng quan và nghỉ ngơi ----------

func _overview_area() -> void:
	var c := data.body_condition
	var t := data.training
	var oc := MobileUI.card(_overview)
	var row := _row(oc)
	var status := c.get_condition_status()
	var left_sessions := maxi(0, TrainingConfig.MAX_SESSIONS_PER_DAY - t.sessions_today())
	_text(row, "Ngày %d  |  Còn %d/%d buổi hôm nay  |  %s" % [int(t.day), left_sessions, TrainingConfig.MAX_SESSIONS_PER_DAY, STATUS[status][0]], 18, WARN if status >= FighterCondition.Status.EXHAUSTED or left_sessions == 0 else Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_styled_btn(row, "Nghỉ ngơi (1 ngày)", "success", _rest)
	var bars := _grid(oc, 1 if MobileUI.is_mobile() else 3)
	_bar(bars, "Năng lượng", c.get_energy())
	_bar(bars, "Mệt mỏi", c.get_fatigue(), 100.0 - c.get_fatigue())
	_bar(bars, "Khả năng hồi phục", c.get_recovery())
	if not MobileUI.is_mobile():
		for cell in bars.get_children():
			cell.get_child(0).custom_minimum_size.x = 140
			cell.get_child(1).custom_minimum_size.x = 100
	var injuries := c.get_active_injuries().map(func(i): return "%s (%s, %s, còn %.1f ngày)" % [i.injury_name, AREAS[i.affected_area], SEVERITY[i.severity], i.remaining_recovery_time])
	if injuries:
		_wrap(oc, "⚠ Chấn thương: " + "; ".join(injuries), 16, WARN)
	if c.get_strain() > 0.0:
		_text(oc, "Hồi phục đang chậm lại (căng thẳng %.0f/100)" % c.get_strain(), 16, ACCENT)

func _rest() -> void:
	var c := data.body_condition
	var energy := c.get_energy()
	var fatigue := c.get_fatigue()
	data.training.rest()
	last_result = {}
	playing = 0.0
	message.text = "Đã nghỉ một ngày: năng lượng +%.0f, mệt mỏi -%.0f." % [c.get_energy() - energy, fatigue - c.get_fatigue()]
	_queue_refresh()

# ---------- Chọn bài, thiết lập, kết quả ----------

func _session_page() -> void:
	if playing > 0.0:
		var pc := MobileUI.card(_left, MobileUI.ACCENT)
		_text(pc, "Đang tập: %s" % DrillCatalog.find(drill_id)[1], 22, ACCENT)
		_progress_bar = ProgressBar.new()
		_progress_bar.custom_minimum_size.y = 30
		pc.add_child(_progress_bar)
		_styled_btn(pc, "Bỏ qua hoạt ảnh", "primary", finish_playback)
		return
	var step1 := MobileUI.card(_left)
	_title(step1, "1. Chọn bộ môn")
	var groups := _row(step1)
	for id in DrillCatalog.GROUPS:
		_toggle(groups, DrillCatalog.GROUPS[id][0], id == group, func(): choose_group(id))
	_title(step1, "2. Chọn bài tập")
	var list := _grid(step1, 2 if MobileUI.is_mobile() else 3)
	for drill in DrillCatalog.drills(group):
		var e := TrainingConfig.exercise(drill[2])
		var allowed: bool = data.training.check(drill[2], TrainingConfig.Intensity.LIGHT, 30).reason == ""
		var injured: bool = not data.training.injury_check(e, TrainingConfig.Intensity.LIGHT).reason.is_empty()
		var b := _toggle(list, drill[1] + ("  ⚠" if injured else ""), drill[0] == drill_id, func(): choose_drill(drill[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not allowed:
			b.modulate = Color(1, 1, 1, 0.55)
	_title(step1, "3. Cường độ & thời lượng")
	var levels := _row(step1)
	for i in TrainingConfig.INTENSITY_NAMES.size():
		_toggle(levels, TrainingConfig.INTENSITY_NAMES[i], i == intensity, func(): _choose(func(): intensity = i))
	var times := _row(step1)
	for m in TrainingConfig.DURATIONS:
		_toggle(times, "%d phút" % m, m == minutes, func(): _choose(func(): minutes = m))
	if not last_result.is_empty():
		_result_area(_info)
	_preview_area(_info)
	# Đưa nút Bắt đầu ngay dưới khung 3D bên phải để bấm liền tay không cần cuộn.
	if start_button and start_button.get_parent() == _info:
		_info.move_child(start_button, 0)

func _preview_area(box: VBoxContainer) -> void:
	var t := data.training
	var e := TrainingConfig.exercise(exercise_id)
	var check := t.check(exercise_id, intensity, minutes)
	start_button = _styled_btn(box, "Bắt đầu buổi tập" if check.reason == "" else "Chưa thể tập", "primary" if check.reason == "" else "default", _train)
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.disabled = check.reason != ""
	if check.reason != "":
		var why := MobileUI.card(box, MobileUI.WARN)
		_wrap(why, "⚠ Lý do: " + check.reason, 17, WARN)
		var fix := _row(why)
		_styled_btn(fix, "Nghỉ ngơi (sang ngày mới)", "success", _rest)
		_styled_btn(fix, "Xem Thể trạng", "info", func(): module_requested.emit("profile_condition"))
	var pv := MobileUI.card(box)
	_title(pv, "Dự kiến: " + DrillCatalog.find(drill_id)[1])
	_wrap(pv, "Năng lượng -%.0f   |   Mệt mỏi +%.0f   |   Cân -%.2f kg" % [t.energy_cost(exercise_id, intensity, minutes), t.fatigue_gain(exercise_id, intensity, minutes), t.weight_loss(exercise_id, intensity, minutes)], 17)
	var gains := t.expected_gain(exercise_id, intensity, minutes)
	for id in gains:
		var spread := TrainingConfig.RANDOM_SPREAD
		_text(pv, "%s: %.1f  (+%.2f đến +%.2f)" % [NAMES[id], data.get_attribute(id), gains[id] * (1.0 - spread), minf(gains[id] * (1.0 + spread), 100.0 - data.get_attribute(id))], 16, MobileUI.GOOD)
	if t.repeat_factor(exercise_id) < 1.0:
		_wrap(pv, "Lặp lại bài \"%s\" gần đây: hiệu quả còn %.0f%%." % [e.name, t.repeat_factor(exercise_id) * 100.0], 15, DIM)
	for note in check.notes:
		_wrap(pv, note, 16, ACCENT)
	var links := _row(pv)
	_styled_btn(links, "Đi Cân ký →", "default", func(): module_requested.emit("weigh"))
	_styled_btn(links, "Về Sự nghiệp →", "default", func(): module_requested.emit("career"))

func _result_area(box: VBoxContainer) -> void:
	var entry: Dictionary = last_result.entry
	_title(box, "Kết quả buổi tập")
	_wrap(box, "%s  |  %s  |  %d phút" % [entry.name, TrainingConfig.INTENSITY_NAMES[entry.intensity], entry.minutes], 18)
	for id in entry.gains:
		_text(box, "%s: +%.2f  (nay %.1f)" % [NAMES[id], entry.gains[id], data.get_attribute(id)], 16, Color(0.55, 0.85, 0.55))
	if entry.gains.is_empty():
		_text(box, "Không có chỉ số nào tăng.", 16, DIM)
	_wrap(box, "Năng lượng đã tiêu hao: %.0f   |   Mệt mỏi tăng thêm: %.0f" % [entry.energy, entry.fatigue], 16)
	for warning in last_result.warnings:
		_wrap(box, warning, 17, WARN)
	box.add_child(HSeparator.new())

func choose_group(id: String) -> void:
	group = id
	choose_drill(DrillCatalog.drills(id)[0][0])

func choose_drill(id: String) -> void:
	_choose(func():
		drill_id = id
		exercise_id = DrillCatalog.find(id)[2])

func _choose(change: Callable) -> void:
	change.call()
	last_result = {}
	message.text = ""
	_queue_refresh()

func _train() -> void:
	var result := data.training.perform(exercise_id, intensity, minutes)
	if result.ok:
		last_result = result
		playing = PLAY_SECONDS
		message.text = "Võ sĩ đang tập…"
	else:
		message.text = result.reason
	_queue_refresh()

# ---------- Lịch sử và tiến độ ----------

func _history_page(page: VBoxContainer) -> void:
	var history := data.training.history
	if history.is_empty():
		_text(page, "Chưa có buổi tập nào.", 17)
	for i in range(history.size() - 1, maxi(-1, history.size() - 51), -1):
		var h := history[i]
		_wrap(page, "Ngày %d (%s)  |  %s - %s  |  %s, %d phút  |  Năng lượng -%.0f, mệt mỏi +%.0f" % [h.day, h.time, TrainingConfig.DISCIPLINE_NAMES.get(h.discipline, ""), h.name, TrainingConfig.INTENSITY_NAMES[h.intensity], h.minutes, h.energy, h.fatigue], 16)
		var gains: Array = h.gains.keys().map(func(id): return "%s +%.2f" % [NAMES.get(id, ""), h.gains[id]])
		_wrap(page, "      " + (", ".join(gains) if gains else "Không tăng chỉ số"), 15, Color(0.55, 0.85, 0.55))
	if history.size() > 50:
		_text(page, "Chỉ hiển thị 50 buổi gần nhất; tổng số liệu ở mục Tiến độ tính trên tất cả.", 14, DIM)

func _progress_page(page: VBoxContainer) -> void:
	var p := data.training.progress()
	if p.sessions == 0:
		_text(page, "Chưa có dữ liệu tiến độ. Hãy hoàn thành buổi tập đầu tiên.", 17)
		return
	_text(page, "Tổng số buổi tập: %d    |    Tổng thời gian: %d giờ %d phút" % [p.sessions, p.minutes / 60, p.minutes % 60], 18)
	_text(page, "Bộ môn tập thường xuyên nhất: %s" % TrainingConfig.DISCIPLINE_NAMES.get(p.favorite, ""), 18)
	_text(page, "Đánh giá tổng thể: %.2f  (%+.2f kể từ buổi tập đầu tiên)" % [p.overall, p.overall_gain], 18)
	_title(page, "Số buổi theo bộ môn")
	for id in p.by_discipline:
		_text(page, "%s: %d buổi" % [TrainingConfig.DISCIPLINE_NAMES.get(id, ""), p.by_discipline[id]], 16)
	_title(page, "Chỉ số đã cải thiện nhờ tập luyện")
	var ids: Array = p.gains.keys()
	ids.sort_custom(func(a, b): return p.gains[a] > p.gains[b])
	for id in ids:
		_text(page, "%s: +%.2f  (nay %.1f)" % [NAMES.get(id, ""), p.gains[id], data.get_attribute(id)], 16)

# ---------- Thành phần ----------

func _wrap(parent: Node, text: String, size: int, color := Color.WHITE) -> void:
	_text(parent, text, size, color).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _toggle(parent: Node, text: String, on: bool, action: Callable) -> Button:
	var b := _button(parent, text, action)
	b.toggle_mode = true
	MobileUI.style_button(b, "nav_active" if on else "default")
	if on:
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.80))
	b.button_pressed = on
	return b
