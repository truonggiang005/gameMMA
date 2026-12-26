class_name Hud
extends CanvasLayer

signal start_requested(level: String, style: String)
signal menu_requested
signal fighter_requested
signal training_requested
signal chat_requested
signal prepare_requested(style: String)
signal tournament_requested
signal weigh_requested
signal career_requested
signal touch_settings_requested
signal pvp_requested
signal lobby_requested
signal media_day_requested
signal titles_requested

var _bars := [{}, {}]
var _bar_boxes: Array[Control] = []
var _names := []
var _clock: Label
var _center: Label
var _feed: Label
var _menu: Control
var _menu_buttons := {}
var _result: Control
var _result_text: Label
var _result_chat: Button
var _rematch: Button
var _to_tournament: Button
var _to_lobby: Button
var _result_career: Button
var _root: Control
var _style: OptionButton
var _grapple: GrapplePanel
var _tactic: Label
var _help: Label
var _center_time := 0.0
var _feed_time := 0.0

func _ready() -> void:
	var mobile := MobileUI.is_mobile()
	var sf := MobileUI.safe_margins(get_viewport())
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var bar_w := 285.0 if mobile else 260.0
	for i in 2:
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.custom_minimum_size = Vector2(390 if mobile else 340, 0)
		box.add_theme_constant_override("separation", 5 if mobile else 3)
		_root.add_child(box)
		box.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if i == 0 else Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
		if i == 0:
			box.offset_left += float(sf.left)
			box.offset_top += float(sf.top)
		else:
			box.offset_right -= float(sf.right)
			box.offset_top += float(sf.top)
			box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_bar_boxes.append(box)
		_names.append(_label(box, "", 25 if mobile else 22))
		for spec in [["head", "Đầu", Color(0.86, 0.25, 0.25), 22 if mobile else 14], ["body", "Thân", Color(0.9, 0.55, 0.2), 16 if mobile else 14], ["leg", "Chân", Color(0.75, 0.7, 0.25), 16 if mobile else 14], ["stamina", "Thể lực", Color(0.25, 0.7, 0.4), 20 if mobile else 14]]:
			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(row)
			var l := _label(row, spec[1], 17 if mobile else 15)
			l.custom_minimum_size.x = 84 if mobile else 70
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			var bar := ProgressBar.new()
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(bar_w, spec[3])
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var fill := StyleBoxFlat.new()
			fill.bg_color = spec[2]
			fill.corner_radius_top_left = 4
			fill.corner_radius_top_right = 4
			fill.corner_radius_bottom_left = 4
			fill.corner_radius_bottom_right = 4
			bar.add_theme_stylebox_override("fill", fill)
			row.add_child(bar)
			_bars[i][spec[0]] = bar
	_clock = _anchored_label(Control.PRESET_CENTER_TOP, 30 if mobile else 26, 16 + int(sf.top))
	_tactic = _anchored_label(Control.PRESET_CENTER_TOP, 18 if mobile else 16, (56 if mobile else 56) + int(sf.top))
	_center = _anchored_label(Control.PRESET_CENTER_TOP, 48 if mobile else 40, (162 if mobile else 148) + int(sf.top))
	_feed = _anchored_label(Control.PRESET_CENTER_BOTTOM, 24 if mobile else 22, (52 if mobile else 46) + int(sf.bottom))
	_help = _anchored_label(Control.PRESET_CENTER_BOTTOM, 14, 12)
	_help.text = "WASD · Shift chạy · Chuột trái đấm (+W/A/D) · Chuột phải đá (+W/A/D) · Ctrl đỡ · Space né / chống vật · E clinch · Q vật · T theo chỉ đạo · Esc menu"
	_help.visible = not mobile
	_grapple = GrapplePanel.new()
	_grapple.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grapple.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_grapple)

	if mobile:
		_build_mobile_menu(sf)
	else:
		_build_desktop_menu()

	_result = _panel()
	_result_text = _label(_result.get_child(0), "", 30 if mobile else 26)
	var rh := 58 if mobile else 46
	var rw := 320 if mobile else 260
	_result_chat = _button(_result.get_child(0), "Trò chuyện sau trận", func(): chat_requested.emit(), rw, rh)
	_rematch = _button(_result.get_child(0), "Đấu lại", func(): start_requested.emit("", ""), rw, rh)
	_to_tournament = _button(_result.get_child(0), "Về giải đấu", func(): tournament_requested.emit(), rw, rh)
	_to_lobby = _button(_result.get_child(0), "Về phòng chờ", func(): lobby_requested.emit(), rw, rh)
	_result_career = _button(_result.get_child(0), "Trung tâm sự nghiệp", func(): career_requested.emit(), rw, rh)
	_button(_result.get_child(0), "Menu chính", func(): menu_requested.emit(), rw, rh)
	_result.hide()

func _build_desktop_menu() -> void:
	_menu = _panel()
	var box := _menu.get_child(0)
	_label(box, "FIGHTER LIFE", 56)
	_label(box, "Phong cách đối thủ", 20)
	_style = OptionButton.new()
	_style.custom_minimum_size = Vector2(260, 40)
	_style.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for s in ["Cân bằng", "Đô vật", "BJJ", "Tay đấm"]:
		_style.add_item(s)
	box.add_child(_style)
	_label(box, "Chọn độ khó", 20)
	for level in OpponentAI.LEVELS:
		_button(box, level, func(): start_requested.emit(level, _style.get_item_text(_style.selected)))
	var career := HBoxContainer.new()
	career.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(career)
	_menu_buttons["career"] = _button(career, "Sự nghiệp", func(): career_requested.emit(), 180)
	_menu_buttons["tournament"] = _button(career, "Giải đấu", func(): tournament_requested.emit(), 160)
	_menu_buttons["titles"] = MobileUI.style_button(_button(career, "Đai vô địch", func(): titles_requested.emit(), 170), "primary")
	_menu_buttons["training"] = _button(career, "Tập luyện", func(): training_requested.emit(), 160)
	_menu_buttons["weigh"] = _button(career, "Cân ký", func(): weigh_requested.emit(), 150)
	var prof_row := HBoxContainer.new()
	prof_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(prof_row)
	_menu_buttons["profile"] = _button(prof_row, "Hồ sơ võ sĩ", func(): fighter_requested.emit())
	_menu_buttons["pvp"] = MobileUI.style_button(_button(prof_row, "Đấu 2 máy (LAN)", func(): pvp_requested.emit()), "info")
	var talk := HBoxContainer.new()
	talk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(talk)
	_menu_buttons["chat"] = _button(talk, "Trò chuyện", func(): chat_requested.emit(), 175)
	_menu_buttons["media"] = MobileUI.style_button(_button(talk, "Media Day", func(): media_day_requested.emit(), 175), "info")
	_menu_buttons["prep"] = _button(talk, "Chuẩn bị trận đấu", func(): prepare_requested.emit(_style.get_item_text(_style.selected)), 210)
	_menu_buttons["settings"] = _button(talk, "Cài đặt cảm ứng", func(): touch_settings_requested.emit(), 195)

func _build_mobile_menu(sf: Dictionary) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.05, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	_menu = bg

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 38)
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.offset_left = 36.0 + float(sf.left)
	cols.offset_right = -36.0 - float(sf.right)
	cols.offset_top = 24.0 + float(sf.top)
	cols.offset_bottom = -24.0 - float(sf.bottom)
	bg.add_child(cols)

	# Cột trái: Tiêu đề + chọn phong cách + vào trận nhanh.
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	cols.add_child(left)
	var logo := _label(left, "FIGHTER LIFE", 58)
	logo.add_theme_color_override("font_color", MobileUI.ACCENT)
	_label(left, "Phong cách đối thủ", 22)
	_style = OptionButton.new()
	_style.custom_minimum_size = Vector2(360, 56)
	_style.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for s in ["Cân bằng", "Đô vật", "BJJ", "Tay đấm"]:
		_style.add_item(s)
	left.add_child(_style)
	_label(left, "Vào trận nhanh", 22)
	for level in OpponentAI.LEVELS:
		var b := _button(left, "ĐẤU · " + level.to_upper(), func(): start_requested.emit(level, _style.get_item_text(_style.selected)), 360, 56)
		b.add_theme_color_override("font_color", Color.WHITE)
	_menu_buttons["pvp"] = MobileUI.style_button(_button(left, "ĐẤU 2 MÁY (WIFI / HOTSPOT)", func(): pvp_requested.emit(), 360, 62), "info")

	# Cột phải: Lưới nút to 2x4 cho mọi tính năng.
	var right_wrap := VBoxContainer.new()
	right_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wrap.add_theme_constant_override("separation", 16)
	cols.add_child(right_wrap)
	_label(right_wrap, "CHỨC NĂNG", 24)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	right_wrap.add_child(grid)
	_menu_buttons["career"] = _button(grid, "Sự nghiệp", func(): career_requested.emit(), 250, 62)
	_menu_buttons["tournament"] = _button(grid, "Giải đấu", func(): tournament_requested.emit(), 250, 62)
	_menu_buttons["titles"] = MobileUI.style_button(_button(grid, "Đai vô địch", func(): titles_requested.emit(), 250, 62), "primary")
	_menu_buttons["media"] = MobileUI.style_button(_button(grid, "Media Day", func(): media_day_requested.emit(), 250, 62), "info")
	_menu_buttons["training"] = _button(grid, "Tập luyện", func(): training_requested.emit(), 250, 62)
	_menu_buttons["weigh"] = _button(grid, "Cân ký", func(): weigh_requested.emit(), 250, 62)
	_menu_buttons["profile"] = _button(grid, "Hồ sơ võ sĩ", func(): fighter_requested.emit(), 250, 62)
	_menu_buttons["chat"] = _button(grid, "Trò chuyện", func(): chat_requested.emit(), 250, 62)
	_menu_buttons["prep"] = _button(grid, "Chuẩn bị trận", func(): prepare_requested.emit(_style.get_item_text(_style.selected)), 250, 62)
	_menu_buttons["settings"] = _button(grid, "Cài đặt Mobile", func(): touch_settings_requested.emit(), 250, 62)

func update_badges(badges: Dictionary) -> void:
	for id in _menu_buttons:
		MobileUI.attach_badge(_menu_buttons[id], int(badges.get(id, 0)))

func set_control_mode(mode: String) -> void:
	if _grapple:
		_grapple.control_mode = mode
		_grapple.queue_redraw()

func set_grapple_local(f: Fighter) -> void:
	if _grapple:
		_grapple.local_fighter = f
		_grapple.queue_redraw()

func set_fight_hud_visible(show_bars: bool) -> void:
	for box in _bar_boxes:
		box.visible = show_bars
	if _clock:
		_clock.visible = show_bars
	if _tactic:
		_tactic.visible = show_bars
	if _grapple:
		_grapple.visible = show_bars
	if _help:
		_help.visible = show_bars and not MobileUI.is_mobile()
	if not show_bars:
		_center_time = 0.0
		_feed_time = 0.0
		if _center:
			_center.visible = false
		if _feed:
			_feed.visible = false

func _label(parent: Node, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	parent.add_child(l)
	return l

func _anchored_label(preset: int, size: int, margin: int) -> Label:
	var l := _label(_root, "", size)
	l.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	return l

func _button(parent: Node, text: String, action: Callable, w := 260, h := 46) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _panel() -> Control:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.05, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(box)
	return bg

func show_menu() -> void:
	_menu.show()
	_result.hide()
	set_fight_hud_visible(true)
	update_badges(MobileUI.get_badges())

func show_fight() -> void:
	_menu.hide()
	_result.hide()
	_feed.text = ""
	set_fight_hud_visible(true)

func show_tactic(text: String) -> void:
	_tactic.text = text

func announce(text: String, seconds := 1.4) -> void:
	_center.text = text
	_center_time = seconds

func feed(text: String) -> void:
	_feed.text = text
	_feed_time = 1.2

func show_result(title: String, method: String, a: Fighter, b: Fighter, from_tournament := false, is_pvp := false) -> void:
	_result_chat.visible = not is_pvp
	_result_career.visible = not is_pvp
	_rematch.visible = not from_tournament
	_to_tournament.visible = from_tournament and not is_pvp
	_to_lobby.visible = is_pvp
	var lines := [title, method, ""]
	for f in [a, b]:
		lines.append("%s: trúng %d/%d đòn, %d sát thương" % [f.data.display_name, f.total_landed, f.total_thrown, roundi(f.total_damage)])
	_result_text.text = "\n".join(lines)
	_result.modulate.a = 0.0
	_result.show()
	var tween := _result.create_tween()
	tween.tween_interval(1.6 if is_pvp else 2.4)
	tween.tween_property(_result, "modulate:a", 1.0, 0.5)

func update_fight(fm: FightManager, delta: float) -> void:
	var fighters := [fm.red, fm.blue]
	for i in 2:
		var f: Fighter = fighters[i]
		_names[i].text = f.data.display_name
		_bars[i].head.value = f.head_hp
		_bars[i].body.value = f.body_hp
		_bars[i].leg.value = f.leg_hp
		_bars[i].stamina.value = f.stamina
	var t := ceili(fm.time_left)
	_clock.text = "HIỆP %d/%d   %d:%02d" % [fm.round_number, fm.max_rounds, t / 60, t % 60]
	_grapple.show_state(fm)
	_center_time -= delta
	_feed_time -= delta
	_center.visible = _center_time > 0.0
	_feed.visible = _feed_time > 0.0
