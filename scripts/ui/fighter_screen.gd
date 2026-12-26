class_name FighterScreen
extends CanvasLayer
## Ba trang: Hồ sơ, Thể trạng, Cân nặng. Không giữ dữ liệu riêng: mọi số đọc từ FighterData.

signal closed
signal module_requested(target: String)

const ACCENT := Color(0.93, 0.36, 0.16)
const GROUPS := {"striking": "Đánh đứng", "grappling": "Vật và khóa siết", "physical": "Thể chất", "mental": "Tinh thần"}
const NAMES := {
	"punch_power": "Sức mạnh đấm", "punch_speed": "Tốc độ đấm", "kick_power": "Sức mạnh đá", "kick_speed": "Tốc độ đá", "accuracy": "Độ chính xác", "combination": "Khả năng phối hợp đòn", "timing": "Cảm giác thời điểm", "counter_ability": "Khả năng phản đòn", "defense": "Phòng thủ",
	"takedown": "Khả năng quật ngã", "takedown_defense": "Chống quật ngã", "wrestling": "Kỹ thuật vật", "clinch": "Đánh cận chiến", "ground_control": "Kiểm soát dưới sàn", "submission": "Kỹ thuật khóa siết", "submission_defense": "Chống khóa siết", "ground_striking": "Đánh dưới sàn",
	"strength": "Sức mạnh", "speed": "Tốc độ", "endurance": "Sức bền", "cardio": "Thể lực", "agility": "Sự linh hoạt", "balance": "Khả năng giữ thăng bằng", "recovery": "Khả năng hồi phục", "chin": "Khả năng chịu đòn",
	"focus": "Sự tập trung", "composure": "Bình tĩnh", "fight_iq": "Tư duy chiến đấu", "aggression": "Sự quyết liệt", "confidence": "Sự tự tin", "discipline": "Tính kỷ luật",
}
## Theo thứ tự của FighterProfile.FightingStyle và WeightClass.
const STYLES := ["Quyền Anh", "Muay Thái", "Kickboxing", "Đấu vật", "Nhu thuật Brazil", "MMA toàn diện"]
const CLASSES := ["Hạng ruồi", "Hạng gà", "Hạng lông", "Hạng nhẹ", "Hạng bán trung", "Hạng trung", "Hạng dưới nặng", "Hạng nặng"]
const STATUS := [["Tuyệt vời", "Thể trạng rất tốt"], ["Tốt", "Đủ khả năng hoạt động"], ["Bình thường", "Thể trạng ổn định"], ["Mệt mỏi", "Cần giảm cường độ hoạt động"], ["Kiệt sức", "Cần nghỉ ngơi"], ["Chấn thương", "Đang có chấn thương hoạt động"]]
const AREAS := ["Đầu", "Mặt", "Cổ", "Vai", "Cánh tay", "Bàn tay", "Sườn", "Lưng", "Đầu gối", "Chân", "Bàn chân"]
const SEVERITY := ["Nhẹ", "Trung bình", "Nặng"]
const METHODS := ["Từ từ (0,3 kg/ngày)", "Vừa phải (0,7 kg/ngày)", "Gấp (1,5 kg/ngày, rủi ro cao)"]
const RISKS := [["Rủi ro thấp", Color(0.35, 0.8, 0.45)], ["Cảnh báo: rủi ro trung bình", Color(0.95, 0.75, 0.2)], ["NGUY HIỂM: cơ thể đang quá tải, hãy nghỉ ngơi", Color(0.95, 0.3, 0.25)]]

var data: FighterData
var tabs: TabContainer
var message: Label
var _pages: Array[VBoxContainer] = []
var _method := FighterWeight.Method.SLOW
var _target_box: SpinBox
var _nav_bar: ScrollContainer
var _queued := false

func _init() -> void:
	layer = 2
	visible = false

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = MobileUI.BG_DARK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	bg.add_child(root)
	MobileUI.apply_root_margins(root, get_viewport(), 14)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	_text(head, "HỒ SƠ VÕ SĨ", 30, ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "Quay lại", func(): closed.emit())
	_nav_bar = MobileUI.build_nav_bar(root, "profile", func(t): module_requested.emit(t))
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	for title in ["Hồ sơ", "Thể trạng", "Cân nặng"]:
		var scroll := ScrollContainer.new()
		scroll.name = title
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		MobileUI.enable_touch_scroll(scroll, "vertical")
		var page := VBoxContainer.new()
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 10)
		scroll.add_child(page)
		_pages.append(page)
	message = _text(root, "", 18, ACCENT)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func open(p_data: FighterData) -> void:
	if data != p_data:
		data = p_data
		data.body_condition.changed.connect(_queue_refresh)
		data.body_weight.changed.connect(_queue_refresh)
	message.text = ""
	visible = true
	refresh()

func close() -> void:
	visible = false

## Gộp nhiều thay đổi trong cùng một khung hình thành một lần vẽ lại.
func _queue_refresh() -> void:
	if visible and not _queued:
		_queued = true
		refresh.call_deferred()

func refresh() -> void:
	_queued = false
	for page in _pages:
		for child in page.get_children():
			page.remove_child(child)
			child.queue_free()
	_profile_page(_pages[0])
	_condition_page(_pages[1])
	_weight_page(_pages[2])
	MobileUI.refresh_nav_bar(_nav_bar)

# ---------- Hồ sơ ----------

func _profile_page(page: VBoxContainer) -> void:
	var p := data.profile
	var summary := MobileUI.card(page, MobileUI.ACCENT)
	_title(summary, "Thông tin võ sĩ")
	var info := _grid(summary, 2 if MobileUI.is_mobile() else 4)
	for pair in [["Tên", data.display_name], ["Tuổi", str(p.age)], ["Quốc tịch", p.nationality], ["Chiều cao", "%.0f cm" % p.height], ["Sải tay", "%.0f cm" % p.reach], ["Cân nặng", "%.1f kg" % p.current_weight], ["Hạng cân", CLASSES[p.weight_class]], ["Phong cách", STYLES[p.fighting_style]], ["Thắng", str(p.wins)], ["Thua", str(p.losses)], ["Hòa", str(p.draws)]]:
		var l := _text(info, "%s: %s" % pair, 17)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quick := _row(summary)
	_styled_btn(quick, "Tập luyện tăng chỉ số →", "primary", func(): module_requested.emit("training"))
	_styled_btn(quick, "Đi Cân ký →", "info", func(): module_requested.emit("weigh"))
	var rate_card := MobileUI.card(page)
	_title(rate_card, "Đánh giá năng lực")
	var ratings := _grid(rate_card, 1 if MobileUI.is_mobile() else 2)
	_bar(ratings, "Tổng thể", FighterRatings.overall(data))
	for group in GROUPS:
		_bar(ratings, GROUPS[group], FighterRatings.group_rating(data, group))
	var style_card := MobileUI.card(page)
	_title(style_card, "Độ phù hợp phong cách")
	var styles := _grid(style_card, 1 if MobileUI.is_mobile() else 2)
	for style in STYLES.size():
		_bar(styles, STYLES[style], FighterRatings.style_rating(data, style))
	var analysis_card := MobileUI.card(page)
	_title(analysis_card, "Điểm mạnh và điểm yếu")
	for row in [["Chỉ số mạnh nhất", FighterAnalysis.strengths(data), NAMES], ["Chỉ số yếu nhất", FighterAnalysis.weaknesses(data), NAMES], ["Nhóm nổi bật", FighterAnalysis.strong_groups(data), GROUPS], ["Nhóm cần cải thiện", FighterAnalysis.weak_groups(data), GROUPS]]:
		var names: Array = row[1].map(func(id): return row[2][id])
		_text(analysis_card, "%s: %s" % [row[0], ", ".join(names) if names else "không có mục nào khác biệt rõ"], 17).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for group in GROUPS:
		var gc := MobileUI.card(page)
		_title(gc, "Chi tiết: " + GROUPS[group])
		var grid := _grid(gc, 1 if MobileUI.is_mobile() else 2)
		for id in FighterData.ATTRIBUTE_GROUPS[group]:
			_bar(grid, NAMES[id], data.get_attribute(id))

# ---------- Thể trạng ----------

func _condition_page(page: VBoxContainer) -> void:
	var c := data.body_condition
	var status := c.get_condition_status()
	var sc := MobileUI.card(page, MobileUI.WARN if status >= FighterCondition.Status.EXHAUSTED else MobileUI.GOOD)
	_text(sc, "Trạng thái: %s - %s" % STATUS[status], 24, MobileUI.WARN if status >= FighterCondition.Status.EXHAUSTED else Color.WHITE)
	_bar(sc, "Năng lượng", c.get_energy())
	_bar(sc, "Mức độ mệt mỏi", c.get_fatigue(), 100.0 - c.get_fatigue())
	_bar(sc, "Khả năng hồi phục", c.get_recovery())
	_bar(sc, "Thể trạng tổng thể", c.get_physical_condition())
	if c.get_strain() > 0.0:
		_text(sc, "Hồi phục đang chậm lại do ép cân hoặc tập quá tải (căng thẳng %.0f/100)" % c.get_strain(), 17, ACCENT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := _row(sc)
	_styled_btn(actions, "Nghỉ ngơi (1 ngày)", "success", func(): _act(func(): c.rest(1.0), "Đã nghỉ ngơi một ngày."))
	_styled_btn(actions, "Hồi phục thể lực", "info", func(): _quick("energy", c.get_energy() < 100.0, func(): c.recover_energy(20.0), "Đã hồi phục năng lượng.", "Năng lượng đã đầy."))
	_styled_btn(actions, "Giảm mệt mỏi", "info", func(): _quick("fatigue", c.get_fatigue() > 0.0, func(): c.reduce_fatigue(15.0), "Đã giảm mệt mỏi.", "Võ sĩ không mệt mỏi."))
	_text(sc, "Mẹo: Hai nút hồi phục nhanh mỗi nút dùng 1 lần/ngày. Bấm Nghỉ ngơi để sang ngày mới và hồi thêm thể lực.", 15, MobileUI.DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var inj := MobileUI.card(page, MobileUI.WARN if not c.get_active_injuries().is_empty() else Color(1, 1, 1, 0.14))
	_title(inj, "Chấn thương")
	if c.get_active_injuries().is_empty():
		_text(inj, "Võ sĩ hiện không có chấn thương.", 17, MobileUI.GOOD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for injury in c.get_injuries():
		var healed := injury.is_recovered
		_text(inj, "%s %s  |  Vị trí: %s  |  Mức độ: %s  |  %s" % ["✔" if healed else "⚠", injury.injury_name, AREAS[injury.affected_area], SEVERITY[injury.severity], "Đã khỏi" if healed else "Đang hồi phục"], 18, Color(0.55, 0.8, 0.55) if healed else Color(0.98, 0.45, 0.35)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bar(inj, "Hồi phục (còn %.1f ngày)" % injury.remaining_recovery_time, injury.recovery_progress)

# ---------- Cân nặng ----------

func _weight_page(page: VBoxContainer) -> void:
	var w := data.body_weight
	var c := data.body_condition
	var check := w.validate()
	var cur := MobileUI.card(page, RISKS[0 if check.eligible else 2][1])
	_title(cur, "Thông tin hiện tại")
	_text(cur, "Cân nặng hiện tại: %.1f kg    |    Cân tự nhiên: %.1f kg" % [w.current(), w.natural()], 18).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var class_row := _row(cur)
	_text(class_row, "Hạng cân:", 18)
	var classes := _options(class_row, CLASSES, data.profile.weight_class)
	classes.item_selected.connect(func(i): _act(func():
		data.profile.weight_class = i
		data.profile.emit_changed(), "Đã đổi hạng cân."))
	_text(class_row, "Giới hạn %.1f kg - %s" % [check.limit, "Đạt cân ✓" if check.eligible else "Vượt %.1f kg ⚠" % check.over_by], 18, RISKS[0 if check.eligible else 2][1])
	var tgt := MobileUI.card(page)
	_title(tgt, "Mục tiêu & Ép cân")
	var target_row := _row(tgt)
	_target_box = SpinBox.new()
	_target_box.min_value = FighterProfile.MIN_WEIGHT_KG
	_target_box.max_value = FighterProfile.MAX_WEIGHT_KG
	_target_box.step = 0.1
	_target_box.suffix = "kg"
	_target_box.custom_minimum_size = Vector2(180 if MobileUI.is_mobile() else 120, MobileUI.btn_height(36))
	_target_box.value = w.target() if w.has_target() else w.current()
	target_row.add_child(_target_box)
	_styled_btn(target_row, "Đặt mục tiêu", "info", func():
		_target_box.apply()
		_act(func(): w.set_target(_target_box.value), "Đã đặt mục tiêu cân nặng."))
	_styled_btn(target_row, "Đi Cân ký chính thức →", "primary", func(): module_requested.emit("weigh"))
	if w.has_target():
		var need := w.remaining()
		var note := "Đã đạt mục tiêu" if w.target_reached() else "Cần %s %.1f kg" % ["tăng" if need > 0.0 else "giảm", absf(need)]
		_text(tgt, "Mục tiêu: %.1f kg - %s%s" % [w.target(), note, "" if check.target_fits_class else " (mục tiêu vượt giới hạn hạng cân)"], 18).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text(tgt, "Ban đầu: %.1f kg  |  Đã giảm: %.1f kg  |  Còn phải giảm: %.1f kg" % [w.start_weight(), maxf(0.0, w.start_weight() - w.current()), maxf(0.0, -need)], 17).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bar(tgt, "Tiến độ", w.progress())
	else:
		_text(tgt, "Chưa đặt mục tiêu cân nặng. Nhập cân đích hoặc bấm Đi Cân ký để tự khớp hạng.", 17, MobileUI.DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text(tgt, RISKS[w.risk()][0], 20, RISKS[w.risk()][1])
	_bar(tgt, "Năng lượng", c.get_energy())
	_bar(tgt, "Mệt mỏi", c.get_fatigue(), 100.0 - c.get_fatigue())
	_bar(tgt, "Thể trạng tổng thể", c.get_physical_condition())
	var cut_row := _row(tgt)
	var method := _options(cut_row, METHODS, _method)
	method.item_selected.connect(func(i): _method = i)
	_styled_btn(cut_row, "Ép cân 1 ngày", "primary", _cut)
	_styled_btn(cut_row, "Tăng 0,5 kg", "default", func(): _act(func(): w.gain(0.5), "Đã tăng cân."))
	_styled_btn(cut_row, "Duy trì", "default", func(): _act(w.maintain, "Đã ghi nhận duy trì cân nặng."))
	_styled_btn(cut_row, "Nghỉ 1 ngày", "success", func(): _act(func(): c.rest(1.0), "Đã nghỉ ngơi một ngày."))
	var hist := MobileUI.card(page)
	_title(hist, "Lịch sử cân nặng")
	if w.history.is_empty():
		_text(hist, "Chưa có thay đổi nào.", 17, MobileUI.DIM)
	for i in range(w.history.size() - 1, maxi(-1, w.history.size() - 31), -1):
		var h := w.history[i]
		_text(hist, "%s   %.1f kg   (%+.1f kg)   %s" % [h.time, h.weight, h.change, h.reason], 16).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _cut() -> void:
	if not data.career.can_cut(int(data.training.day)):
		message.text = "Hôm nay đã ép cân. Nghỉ một ngày rồi ép tiếp."
		return
	var lost := data.body_weight.cut_day(_method)
	if lost > 0.0:
		data.career.daily["cut"] = int(data.training.day)
	message.text = "Đã giảm %.1f kg." % lost if lost > 0.0 else "Hãy đặt mục tiêu thấp hơn cân nặng hiện tại."
	_queue_refresh()

func _quick(kind: String, needed: bool, action: Callable, done: String, not_needed: String) -> void:
	if not needed:
		message.text = not_needed
	elif data.training.use_quick_recovery(kind):
		_act(action, done)
	else:
		message.text = "Hôm nay đã dùng rồi. Hãy nghỉ ngơi để sang ngày mới."

func _act(action: Callable, done: String) -> void:
	action.call()
	message.text = done
	_queue_refresh()

# ---------- Thành phần giao diện ----------

func _text(parent: Node, text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", MobileUI.font_size(size))
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _title(parent: Node, text: String) -> void:
	_text(parent, text.to_upper(), 20, ACCENT)

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(160 if MobileUI.is_mobile() else 130, MobileUI.btn_height(38))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _styled_btn(parent: Node, text: String, kind: String, action: Callable) -> Button:
	var b := _button(parent, text, action)
	return MobileUI.style_button(b, kind)

func _options(parent: Node, items: Array, selected: int) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size.y = MobileUI.btn_height(36)
	for item in items:
		o.add_item(item)
	o.select(selected)
	parent.add_child(o)
	return o

func _row(parent: Node) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 10)
	parent.add_child(row)
	return row

func _grid(parent: Node, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 8)
	parent.add_child(g)
	return g

## quality quyết định màu (mặc định chính là value; mệt mỏi thì đảo lại).
func _bar(parent: Node, label: String, value: float, quality := -1.0) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	_text(row, label, 16).custom_minimum_size.x = 240 if MobileUI.is_mobile() else 210
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.value = value
	bar.custom_minimum_size = Vector2(180 if MobileUI.is_mobile() else 200, MobileUI.bar_height(14))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var q := value if quality < 0.0 else quality
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.25, 0.22) if q < 40.0 else Color(0.93, 0.55, 0.16) if q < 60.0 else Color(0.9, 0.78, 0.2) if q < 75.0 else Color(0.28, 0.72, 0.4)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	_text(row, "%.0f" % value, 16).custom_minimum_size.x = 46 if MobileUI.is_mobile() else 36
