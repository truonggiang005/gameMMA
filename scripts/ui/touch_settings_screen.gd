class_name TouchSettingsScreen
extends CanvasLayer
## Màn hình Cài đặt điều khiển cảm ứng & Chế độ hướng dẫn cử chỉ (Task 22).

signal closed
signal module_requested(target: String)

const ACCENT := Color(0.93, 0.36, 0.16)
const LEFT_COLOR := Color(0.32, 0.78, 1.0)
const RIGHT_COLOR := Color(1.0, 0.56, 0.22)
const OK_COLOR := Color(0.28, 0.86, 0.45)

## Danh sách bài tập tương tác trong chế độ hướng dẫn cử chỉ.
const LESSONS := [
	{"id": "move_up", "title": "1. Tiến lên", "desc": "Vùng TRÁI: Vuốt thẳng lên trên.", "zone": "left"},
	{"id": "move_diag", "title": "2. Di chuyển chéo", "desc": "Vùng TRÁI: Vuốt chéo lên-phải hoặc lên-trái.", "zone": "left"},
	{"id": "move_drag", "title": "3. Di chuyển liên tục", "desc": "Vùng TRÁI: Chạm giữ và kéo liên tục rồi thả tay.", "zone": "left"},
	{"id": "evade", "title": "4. Né / Slip", "desc": "Vùng TRÁI: Vuốt nhanh sang trái hoặc phải.", "zone": "left"},
	{"id": "jab", "title": "5. Jab", "desc": "Vùng PHẢI: Chạm nhanh 1 lần.", "zone": "right"},
	{"id": "cross", "title": "6. Cross", "desc": "Vùng PHẢI: Vuốt thẳng lên.", "zone": "right"},
	{"id": "hook", "title": "7. Hook", "desc": "Vùng PHẢI: Vuốt ngang sang trái hoặc phải.", "zone": "right"},
	{"id": "uppercut", "title": "8. Uppercut", "desc": "Vùng PHẢI: Vuốt chéo lên.", "zone": "right"},
	{"id": "low_kick", "title": "9. Đá thấp / Chỏ (Clinch)", "desc": "Vùng PHẢI: Vuốt từ trên xuống.", "zone": "right"},
	{"id": "block", "title": "10. Block (Phòng thủ)", "desc": "Vùng PHẢI: Chạm giữ cho đến khi hiện BLOCK rồi nhấc tay.", "zone": "right"},
	{"id": "combo_jh", "title": "11. Combo: Jab → Hook", "desc": "Vùng PHẢI: Chạm nhanh (Jab) rồi vuốt ngang (Hook).", "zone": "right"},
	{"id": "combo_ch", "title": "12. Combo: Cross → Hook", "desc": "Vùng PHẢI: Vuốt thẳng lên (Cross) rồi vuốt ngang (Hook).", "zone": "right"},
]

var config: TouchConfig
var save_path := TouchConfig.DEFAULT_PATH
var tabs: TabContainer

var _sliders := {}
var _checks := {}
var _mode_btn_buttons: Button
var _mode_btn_swipe: Button
var _practice_pad: PracticePad
var _lesson_title: Label
var _lesson_desc: Label
var _progress_label: Label
var _diag_label: Label
var _completed := {}
var _lesson_idx := 0
var _combo_seq: Array[String] = []
var _combo_timer := 0.0
var _last_seen_id := ""

func _init(p_config: TouchConfig = null) -> void:
	config = p_config if p_config != null else TouchConfig.new()
	layer = 4
	visible = false

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = MobileUI.BG_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	bg.add_child(root)
	MobileUI.apply_root_margins(root, get_viewport(), 14)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var title := _label(head, "CÀI ĐẶT MOBILE & CỬ CHỈ", 26, ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_button(head, "Quay lại", func(): close(); closed.emit())
	MobileUI.build_nav_bar(root, "settings", func(t): module_requested.emit(t))

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)

	_build_settings_tab()
	_build_tutorial_tab()
	_sync_controls()
	_refresh_lesson()

func open(tab_index := 0) -> void:
	_sync_controls()
	_refresh_lesson()
	if tabs:
		tabs.current_tab = clampi(tab_index, 0, tabs.get_tab_count() - 1)
	visible = true

func close() -> void:
	visible = false
	if _practice_pad:
		_practice_pad.cancel_all()

func _build_settings_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Cài đặt"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	MobileUI.enable_touch_scroll(scroll, "vertical")

	var page := VBoxContainer.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	scroll.add_child(page)

	# Chọn chế độ điều khiển: Nút bấm + Joystick HOẶC Cử chỉ vuốt (Swipe).
	var mode_lbl := _label(page, "Chế độ điều khiển Mobile", 20, ACCENT)
	mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 14)
	page.add_child(mode_row)
	_mode_btn_buttons = _button(mode_row, "Nút bấm + Joystick (Dễ chơi)", func():
		config.control_mode = "buttons"
		_persist()
		_sync_controls())
	_mode_btn_buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_btn_buttons.custom_minimum_size = Vector2(260, 56)
	_mode_btn_swipe = _button(mode_row, "Cử chỉ vuốt (Swipe)", func():
		config.control_mode = "swipe"
		_persist()
		_sync_controls())
	_mode_btn_swipe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_btn_swipe.custom_minimum_size = Vector2(260, 56)

	var walkout_chk := CheckButton.new()
	walkout_chk.text = "Bật màn bước ra võ đài (Walkout) trước trận"
	walkout_chk.toggled.connect(func(v): config.walkout_enabled = v; _persist())
	page.add_child(walkout_chk)
	_checks["walkout_enabled"] = walkout_chk

	var btn_hdr := _label(page, "Tuỳ chỉnh cụm Nút bấm + Joystick", 19, ACCENT)
	btn_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_add_slider(page, "button_scale", "Kích thước nút & joystick", 0.8, 1.35, 0.05, "%.2fx")
	_add_slider(page, "button_opacity", "Độ rõ nút bấm", 0.4, 1.0, 0.05, "%.2f")

	var sw_hdr := _label(page, "Tuỳ chỉnh chế độ Vuốt (Swipe)", 19, ACCENT)
	sw_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_add_slider(page, "sensitivity", "Độ nhạy vuốt", TouchConfig.MIN_SENSITIVITY, TouchConfig.MAX_SENSITIVITY, 0.05, "%.2fx")
	_add_slider(page, "min_swipe_distance", "Khoảng cách vuốt tối thiểu", TouchConfig.MIN_SWIPE_LIMIT, TouchConfig.MAX_SWIPE_LIMIT, 1.0, "%.0f px")
	_add_slider(page, "tap_max_duration", "Thời gian nhận diện Tap", TouchConfig.MIN_TAP_DURATION, TouchConfig.MAX_TAP_DURATION, 0.01, "%.2f s")
	_add_slider(page, "block_hold_time", "Thời gian giữ Block", TouchConfig.MIN_BLOCK_HOLD, TouchConfig.MAX_BLOCK_HOLD, 0.01, "%.2f s")
	_add_slider(page, "combo_window", "Tốc độ / cửa sổ nối Combo", TouchConfig.MIN_COMBO_WINDOW, TouchConfig.MAX_COMBO_WINDOW, 0.05, "%.2f s")

	var invert := CheckButton.new()
	invert.text = "Đảo hướng vuốt (trái ↔ phải, lên ↔ xuống)"
	invert.toggled.connect(func(v): config.invert_swipe = v; _persist())
	page.add_child(invert)
	_checks["invert_swipe"] = invert

	var guide := CheckButton.new()
	guide.text = "Hiển thị hướng dẫn cử chỉ khi thi đấu"
	guide.toggled.connect(func(v): config.show_guide = v; _persist())
	page.add_child(guide)
	_checks["show_guide"] = guide

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	page.add_child(row)
	_button(row, "Khôi phục mặc định", func():
		config.reset_defaults()
		_persist()
		_sync_controls())
	_button(row, "Thử cử chỉ ngay", func():
		tabs.current_tab = 1)

	var cheat := _label(page,
		"Tóm tắt theo trạng thái:\n" +
		"• Standing — Trái: kéo đi 360°, vuốt nhanh ngang né/slip, chạm đôi lao vào vật, giữ ôm clinch · Phải: chạm Jab, ↑ Cross, ↗ Uppercut, ↔ Hook, ↓ Đá thấp, ↘ Đá sườn, ↙ Đá đầu, giữ Block.\n" +
		"• Clinch — Trái: ↑ Quật ngã, ↓ Thoát, chạm chặn quật · Phải: chạm/↓ Chỏ, ↑/↔ Lên gối, giữ Đỡ.\n" +
		"• Ground — Trái: ↑ Lên vị trí/Lật thế, ↓ Đứng dậy, chạm chặn · Phải: chạm/↓ Đấm dưới sàn, ↑ Khoá siết, giữ Đỡ.\n" +
		"• Khoá siết (Sub) — Chạm liên tục ở cả hai vùng để siết hoặc thoát.",
		15, Color(0.82, 0.85, 0.9))
	cheat.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cheat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _add_slider(parent: Node, key: String, title: String, lo: float, hi: float, step: float, fmt: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var lbl := _label(row, title, 17, Color.WHITE)
	lbl.custom_minimum_size.x = 290
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var val_lbl := _label(row, "", 17, ACCENT)
	val_lbl.custom_minimum_size.x = 88
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v):
		config.set(key, float(v))
		val_lbl.text = fmt % float(v)
		_persist())
	_sliders[key] = {"slider": slider, "label": val_lbl, "fmt": fmt}

func _sync_controls() -> void:
	if _mode_btn_buttons and _mode_btn_swipe:
		var is_btn := config.control_mode != "swipe"
		_mode_btn_buttons.text = ("✓ " if is_btn else "") + "Nút bấm + Joystick (Dễ chơi)"
		_mode_btn_swipe.text = ("✓ " if not is_btn else "") + "Cử chỉ vuốt (Swipe)"
		MobileUI.style_button(_mode_btn_buttons, "nav_active" if is_btn else "default")
		MobileUI.style_button(_mode_btn_swipe, "nav_active" if not is_btn else "default")
	for key in _sliders:
		var info: Dictionary = _sliders[key]
		var v := float(config.get(key))
		(info.slider as HSlider).set_value_no_signal(v)
		(info.label as Label).text = info.fmt % v
	for key in _checks:
		(_checks[key] as CheckButton).set_pressed_no_signal(bool(config.get(key)))

func _persist() -> void:
	if save_path != "":
		config.save_to(save_path)

func _build_tutorial_tab() -> void:
	var page := VBoxContainer.new()
	page.name = "Hướng dẫn cử chỉ"
	page.add_theme_constant_override("separation", 8)
	tabs.add_child(page)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	page.add_child(top)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	_lesson_title = _label(info, "", 20, ACCENT)
	_lesson_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lesson_desc = _label(info, "", 16, Color.WHITE)
	_lesson_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_progress_label = _label(top, "0/%d" % LESSONS.size(), 18, OK_COLOR)
	_button(top, "Trước", func(): _step_lesson(-1))
	_button(top, "Sau", func(): _step_lesson(1))
	_button(top, "Đặt lại", func():
		_completed.clear()
		_lesson_idx = 0
		_combo_seq.clear()
		_refresh_lesson())

	_practice_pad = PracticePad.new(config)
	_practice_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_practice_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_practice_pad.custom_minimum_size = Vector2(600, 280)
	_practice_pad.gesture_detected.connect(_on_practice_gesture)
	page.add_child(_practice_pad)

	_diag_label = _label(page, "Thực hiện cử chỉ lên khung bên trên (hỗ trợ cả cảm ứng thật và chuột để thử).", 15, Color(0.85, 0.88, 0.92))
	_diag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func _step_lesson(dir: int) -> void:
	_lesson_idx = posmod(_lesson_idx + dir, LESSONS.size())
	_combo_seq.clear()
	_refresh_lesson()

func _refresh_lesson() -> void:
	if not _lesson_title:
		return
	var l: Dictionary = LESSONS[_lesson_idx]
	var done_mark := " ✓ ĐÃ ĐẠT" if _completed.has(l.id) else ""
	_lesson_title.text = l.title + done_mark
	_lesson_title.add_theme_color_override("font_color", OK_COLOR if _completed.has(l.id) else ACCENT)
	_lesson_desc.text = l.desc
	_progress_label.text = "%d/%d" % [_completed.size(), LESSONS.size()]

func _process(delta: float) -> void:
	if not visible:
		return
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_seq.clear()

func _on_practice_gesture(ev: Dictionary) -> void:
	var action := _classify_practice(ev)
	_diag_label.text = "Nhận diện: %s | Vùng: %s | Loại: %s | Hướng: %s | Dài: %.0f px | Tốc độ: %.0f px/s | Thời gian: %.2fs | Ngón: %d" % [
		action if action != "" else "-",
		"TRÁI" if ev.zone == "left" else "PHẢI",
		ev.type,
		ev.dir_name if ev.dir_name != "" else "-",
		ev.distance,
		ev.speed,
		ev.duration,
		ev.finger_id,
	]
	if action != "" and action in ["jab", "cross", "hook", "uppercut", "low_kick"]:
		_combo_seq.append(action)
		if _combo_seq.size() > 3:
			_combo_seq.pop_front()
		_combo_timer = config.combo_window
	var matched := _match_lesson(ev, action)
	if matched != "":
		_mark_done(matched)

func _classify_practice(ev: Dictionary) -> String:
	var t: String = ev.type
	var dir_name: String = ev.dir_name
	if ev.zone == "left":
		if t == "drag_start" or t == "drag_move":
			return "move_drag"
		if t == "swipe":
			if (dir_name == "left" or dir_name == "right") and float(ev.speed) >= config.effective_dodge_speed():
				return "evade"
			if dir_name == "up":
				return "move_up"
			if dir_name in ["up_left", "up_right", "down_left", "down_right"]:
				return "move_diag"
		return ""
	if t == "long_press_start":
		return "block"
	if t == "tap":
		return "jab"
	if t == "swipe":
		match dir_name:
			"up":
				return "cross"
			"up_left", "up_right":
				return "uppercut"
			"left", "right":
				return "hook"
			"down":
				return "low_kick"
	return ""

func _match_lesson(_ev: Dictionary, action: String) -> String:
	var l: Dictionary = LESSONS[_lesson_idx]
	if action == l.id:
		return l.id
	if l.id == "combo_jh" and _combo_seq.size() >= 2 and _combo_seq[_combo_seq.size() - 2] == "jab" and _combo_seq[_combo_seq.size() - 1] == "hook":
		return "combo_jh"
	if l.id == "combo_ch" and _combo_seq.size() >= 2 and _combo_seq[_combo_seq.size() - 2] == "cross" and _combo_seq[_combo_seq.size() - 1] == "hook":
		return "combo_ch"
	return ""

func _mark_done(id: String) -> void:
	_completed[id] = true
	_last_seen_id = id
	_refresh_lesson()

func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", MobileUI.font_size(size))
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150 if MobileUI.is_mobile() else 130, MobileUI.btn_height(42))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## Khung luyện cử chỉ dùng đúng GestureRecognizer của game.
class PracticePad extends Control:
	signal gesture_detected(ev: Dictionary)

	var config: TouchConfig
	var recognizer: GestureRecognizer
	var _now := 0.0
	var _last_label := ""
	var _label_time := 0.0
	var _mouse_down := false

	func _init(p_config: TouchConfig) -> void:
		config = p_config
		recognizer = GestureRecognizer.new(config)
		recognizer.gesture.connect(func(ev):
			_last_label = "%s %s" % [ev.type.to_upper(), str(ev.dir_name).to_upper()]
			_label_time = 0.9
			gesture_detected.emit(ev))
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func cancel_all() -> void:
		_mouse_down = false
		recognizer.cancel_all(_now)
		queue_redraw()

	func _process(delta: float) -> void:
		_now += delta
		recognizer.tick(_now, delta)
		if _label_time > 0.0:
			_label_time = maxf(0.0, _label_time - delta)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed:
				recognizer.on_touch_down(event.index, event.position, _now, size)
			else:
				recognizer.on_touch_up(event.index, event.position, _now)
			accept_event()
		elif event is InputEventScreenDrag:
			recognizer.on_touch_move(event.index, event.position, _now)
			accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			# Cho phép thử nhanh bằng chuột trên PC; trên Android vẫn ưu tiên sự kiện chạm thật.
			if event.pressed:
				_mouse_down = true
				recognizer.on_touch_down(99, event.position, _now, size)
			elif _mouse_down:
				_mouse_down = false
				recognizer.on_touch_up(99, event.position, _now)
			accept_event()
		elif event is InputEventMouseMotion and _mouse_down:
			recognizer.on_touch_move(99, event.position, _now)
			accept_event()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.1, 0.13))
		var split_x := size.x * config.left_zone_ratio
		draw_line(Vector2(split_x, 0), Vector2(split_x, size.y), Color(1, 1, 1, 0.25), 2.0)
		var font := get_theme_default_font()
		draw_string(font, Vector2(20, 28), "VÙNG TRÁI: Di chuyển · Né · Kéo", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, LEFT_COLOR)
		draw_string(font, Vector2(split_x + 20, 28), "VÙNG PHẢI: Đòn đánh · Block · Combo", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, RIGHT_COLOR)
		draw_rect(Rect2(1, 1, size.x - 2, size.y - 2), Color(1, 1, 1, 0.2), false, 2.0)
		for t in recognizer.fading_trails:
			var a := clampf(1.0 - float(t.age) / 0.28, 0.0, 1.0)
			var col := LEFT_COLOR if t.zone == "left" else RIGHT_COLOR
			_trail(t.points, Color(col.r, col.g, col.b, a * 0.85))
		for id in recognizer.pointers:
			var p: Dictionary = recognizer.pointers[id]
			var col := LEFT_COLOR if p.zone == "left" else RIGHT_COLOR
			_trail(p.trail, col)
			draw_circle(p.current_pos, 10.0, col)
		if _label_time > 0.0 and _last_label != "":
			var w := font.get_string_size(_last_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(font, Vector2(size.x * 0.5 - w * 0.5, size.y * 0.55), _last_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.92, 0.4, clampf(_label_time / 0.3, 0.0, 1.0)))

	func _trail(points: Array, c: Color) -> void:
		for i in range(1, points.size()):
			draw_line(points[i - 1], points[i], c, 4.0)
