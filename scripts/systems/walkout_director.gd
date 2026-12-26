class_name WalkoutDirector
extends Node
## Trình diễn màn bước ra võ đài (Walkout) trước trận đấu.
## Không sửa sát thương, thể lực hay AI; kết thúc (hoặc nhấn Bỏ qua) đưa cả hai võ sĩ
## về đúng vị trí xuất phát (0, 0, ±1.3) để trận đấu bắt đầu liền mạch.

signal finished

const DURATION := 7.6
const BLUE_END := 2.9
const RED_END := 5.8
const BLUE_START := Vector3(0.0, 0.0, -4.15)
const BLUE_TARGET := Vector3(0.0, 0.0, -1.30)
const RED_START := Vector3(0.0, 0.0, 4.15)
const RED_TARGET := Vector3(0.0, 0.0, 1.30)

var fm: FightManager
var camera: Camera3D
var active := false
var time := 0.0
var stage_name := ""
var banner_title := ""
var banner_sub := ""

var _spot_blue: SpotLight3D
var _spot_red: SpotLight3D
var _blue_feet := Footwork.new()
var _red_feet := Footwork.new()
var _ui: CanvasLayer
var _banner_box: VBoxContainer
var _title_lbl: Label
var _sub_lbl: Label
var _skip_btn: Button
var _last_blue_pos := BLUE_START
var _last_red_pos := RED_START

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 6
	_ui.visible = false
	add_child(_ui)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)

	# Dải chữ điện ảnh phía trên.
	var top_bar := ColorRect.new()
	top_bar.color = Color(0.02, 0.02, 0.04, 0.68)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 112.0
	root.add_child(top_bar)

	_banner_box = VBoxContainer.new()
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_bar.add_child(_banner_box)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_size_override("font_size", 34 if MobileUI.is_mobile() else 30)
	_title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_title_lbl.add_theme_constant_override("outline_size", 6)
	_banner_box.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_lbl.add_theme_font_size_override("font_size", 20 if MobileUI.is_mobile() else 18)
	_sub_lbl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	_sub_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_sub_lbl.add_theme_constant_override("outline_size", 4)
	_banner_box.add_child(_sub_lbl)

	# Thanh nền dưới + nút BỎ QUA to dễ chạm.
	var bot_bar := ColorRect.new()
	bot_bar.color = Color(0.02, 0.02, 0.04, 0.55)
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_top = -78.0
	root.add_child(bot_bar)

	_skip_btn = Button.new()
	_skip_btn.text = "BỎ QUA  ▶"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	var sf := MobileUI.safe_margins(get_viewport())
	var bw := 210.0 if MobileUI.is_mobile() else 170.0
	var bh := 56.0 if MobileUI.is_mobile() else 44.0
	_skip_btn.custom_minimum_size = Vector2(bw, bh)
	_skip_btn.anchor_left = 1.0
	_skip_btn.anchor_right = 1.0
	_skip_btn.anchor_top = 1.0
	_skip_btn.anchor_bottom = 1.0
	_skip_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_btn.offset_right = -20.0 - float(sf.right)
	_skip_btn.offset_left = _skip_btn.offset_right - bw
	_skip_btn.offset_bottom = -14.0 - float(sf.bottom)
	_skip_btn.offset_top = _skip_btn.offset_bottom - bh
	_skip_btn.pressed.connect(skip)
	root.add_child(_skip_btn)

func begin(p_fm: FightManager, p_camera: Camera3D, p_style: String, p_bout_label := "") -> void:
	fm = p_fm
	camera = p_camera
	stage_name = p_bout_label if p_bout_label != "" else ("ĐỐI THỦ · " + p_style.to_upper())
	time = 0.0
	active = true
	_blue_feet.reset()
	_red_feet.reset()
	_last_blue_pos = BLUE_START
	_last_red_pos = RED_START

	# Đặt võ sĩ ở cửa lồng; dùng pose đi bộ thủ tục trực tiếp lên rig.
	fm.blue.position = BLUE_START
	fm.blue.rotation = Vector3(0.0, PI, 0.0)
	fm.red.position = RED_START
	fm.red.rotation = Vector3.ZERO

	_spawn_lights()
	if _ui:
		_ui.visible = true
	advance(0.0)

func skip() -> void:
	if not active:
		return
	finish()

func cancel() -> void:
	if not active:
		return
	active = false
	_cleanup_lights()
	if _ui:
		_ui.visible = false
	if fm:
		fm.reset_positions()

func finish() -> void:
	if not active:
		return
	active = false
	_cleanup_lights()
	if _ui:
		_ui.visible = false
	if fm:
		fm.reset_positions()
	finished.emit()

func advance(delta: float) -> void:
	if not active or fm == null:
		return
	time += delta
	if time >= DURATION:
		finish()
		return

	var blue_pos := BLUE_START
	var red_pos := RED_START
	var blue_hype := 0.0
	var red_hype := 0.0
	var cam_pos := Vector3(3.5, 2.2, 4.5)
	var cam_look := Vector3(0.0, 1.15, 0.0)

	if time < BLUE_END:
		var u := clampf(time / BLUE_END, 0.0, 1.0)
		var walk_u := clampf(u / 0.80, 0.0, 1.0)
		blue_pos = BLUE_START.lerp(BLUE_TARGET, RigPose.smooth(walk_u))
		red_pos = RED_START
		blue_hype = sin(clampf((u - 0.72) / 0.28, 0.0, 1.0) * PI)
		cam_pos = Vector3(2.2 * cos(u * 0.7), 1.45 + 0.35 * u, blue_pos.z + 3.0)
		cam_look = blue_pos + Vector3(0.0, 1.32, 0.0)
		banner_title = "GÓC XANH · " + fm.blue.data.display_name.to_upper()
		banner_sub = stage_name
		_set_banner_color(Color(0.38, 0.68, 1.0))
	elif time < RED_END:
		var u := clampf((time - BLUE_END) / (RED_END - BLUE_END), 0.0, 1.0)
		var walk_u := clampf(u / 0.78, 0.0, 1.0)
		blue_pos = BLUE_TARGET
		red_pos = RED_START.lerp(RED_TARGET, RigPose.smooth(walk_u))
		red_hype = sin(clampf((u - 0.70) / 0.30, 0.0, 1.0) * PI)
		cam_pos = Vector3(-2.3 * cos(u * 0.65), 1.40 + 0.38 * u, red_pos.z - 2.95)
		cam_look = red_pos + Vector3(0.0, 1.32, 0.0)
		banner_title = "GÓC ĐỎ · " + fm.red.data.display_name.to_upper()
		banner_sub = "SẴN SÀNG RA SÀN"
		_set_banner_color(Color(1.0, 0.42, 0.30))
	else:
		var u := clampf((time - RED_END) / (DURATION - RED_END), 0.0, 1.0)
		blue_pos = BLUE_TARGET
		red_pos = RED_TARGET
		# Xoay máy ngang kịch tính giữa hai võ sĩ trước tiếng còi hiệp 1.
		var ang := lerpf(-0.9, 0.55, RigPose.smooth(u))
		cam_pos = Vector3(cos(ang) * 3.1, 1.95 - 0.15 * sin(u * PI), sin(ang) * 2.1)
		cam_look = Vector3(0.0, 1.18, 0.0)
		banner_title = "ĐỐI MẶT" if u < 0.62 else "SẴN SÀNG!"
		banner_sub = "%s  VS  %s" % [fm.red.data.display_name, fm.blue.data.display_name]
		_set_banner_color(Color(1.0, 0.85, 0.30))

	var blue_vel := (blue_pos - _last_blue_pos) / maxf(delta, 0.001) if delta > 0.0 else Vector3.ZERO
	var red_vel := (red_pos - _last_red_pos) / maxf(delta, 0.001) if delta > 0.0 else Vector3.ZERO
	_last_blue_pos = blue_pos
	_last_red_pos = red_pos

	fm.blue.position = blue_pos
	fm.blue.rotation = Vector3(0.0, PI, 0.0)
	fm.red.position = red_pos
	fm.red.rotation = Vector3.ZERO

	_pose_fighter(fm.blue, blue_vel, blue_hype, _blue_feet, delta, 0.0)
	_pose_fighter(fm.red, red_vel, red_hype, _red_feet, delta, 1.4)

	if _spot_blue:
		_spot_blue.global_position = blue_pos + Vector3(0.0, 4.8, 0.6)
		_spot_blue.look_at(blue_pos + Vector3(0.0, 1.0, 0.0))
		_spot_blue.light_energy = 7.5 if time < BLUE_END else 3.2
	if _spot_red:
		_spot_red.global_position = red_pos + Vector3(0.0, 4.8, -0.6)
		_spot_red.look_at(red_pos + Vector3(0.0, 1.0, 0.0))
		_spot_red.light_energy = 8.0 if (time >= BLUE_END and time < RED_END) else 3.2

	if camera:
		var w := 1.0 if delta <= 0.0 else minf(1.0, delta * 5.0)
		camera.position = camera.position.lerp(cam_pos, w)
		camera.look_at(cam_look)

	if _title_lbl:
		_title_lbl.text = banner_title
		_sub_lbl.text = banner_sub

func _pose_fighter(f: Fighter, vel: Vector3, hype: float, feet: Footwork, delta: float, phase_off: float) -> void:
	if f.rig == null:
		return
	var moving := vel.length() > 0.15
	var frame := Transform3D(Basis(Vector3.UP, f.rotation.y), Vector3(f.position.x, 0.0, f.position.z))
	var inv := frame.affine_inverse()
	var walk_t := time * 6.5 + phase_off
	var bob := absf(sin(walk_t)) * 0.032 if moving else sin(time * 3.0 + phase_off) * 0.015
	var sway := sin(walk_t * 0.5) * 0.045 if moving else 0.0
	var head := Vector3(sway * 0.6, 1.63 + bob, -0.04)
	var hip := Vector3(sway, 0.90 + bob * 0.6, 0.02)

	var lhand := Vector3(-0.24, 1.18 + bob + sin(walk_t) * 0.07, -0.14 - sin(walk_t) * 0.08)
	var rhand := Vector3(0.24, 1.18 + bob - sin(walk_t) * 0.07, -0.14 + sin(walk_t) * 0.08)
	if not moving:
		# Thế thủ nhẹ sẵn sàng vào trận.
		lhand = Vector3(-0.14, 1.50 + bob, -0.32)
		rhand = Vector3(0.16, 1.48 + bob, -0.22)
	if hype > 0.01:
		# Giơ cao hai găng cổ vũ khán giả trước khi vào góc!
		lhand = lhand.lerp(Vector3(-0.42, 2.02, -0.10), hype)
		rhand = rhand.lerp(Vector3(0.42, 2.02, -0.10), hype)
		head.y += 0.04 * hype

	var p := RigPose.make(head, hip, lhand, rhand,
		Vector3.ZERO, Vector3.ZERO,
		Vector3(-0.16, 0.08, -0.14), Vector3(0.16, 0.08, 0.14), Vector3.FORWARD)
	p.twist = sin(walk_t) * 0.12 if moving else -0.22
	p.hip_twist = -sin(walk_t) * 0.08 if moving else -0.26
	p.lelbow = Vector3(-0.45, -1.0, 0.15)
	p.relbow = Vector3(0.45, -1.0, 0.15)

	var desired := [frame * (p.lfoot as Vector3), frame * (p.rfoot as Vector3)]
	var ft := feet.update(maxf(delta, 0.0), desired, Vector3(vel.x, 0.0, vel.z), 1.0)
	p.lfoot = inv * (ft[0] as Vector3)
	p.rfoot = inv * (ft[1] as Vector3)
	p.lknee = ((p.hip as Vector3) + (p.lfoot as Vector3)) * 0.5 + Vector3(-0.10, 0.07, -0.50)
	p.rknee = ((p.hip as Vector3) + (p.rfoot as Vector3)) * 0.5 + Vector3(0.10, 0.07, -0.50)
	p.chest = (p.hip as Vector3).lerp(p.head, 0.65)
	f.rig.apply(RigPose.to_world(p, frame))

func _set_banner_color(c: Color) -> void:
	if _title_lbl:
		_title_lbl.add_theme_color_override("font_color", c)

func _spawn_lights() -> void:
	_cleanup_lights()
	var parent := get_parent()
	if not parent:
		return
	_spot_blue = SpotLight3D.new()
	_spot_blue.light_color = Color(0.38, 0.65, 1.0)
	_spot_blue.spot_range = 14.0
	_spot_blue.spot_angle = 26.0
	_spot_blue.light_energy = 7.5
	parent.add_child(_spot_blue)

	_spot_red = SpotLight3D.new()
	_spot_red.light_color = Color(1.0, 0.42, 0.28)
	_spot_red.spot_range = 14.0
	_spot_red.spot_angle = 26.0
	_spot_red.light_energy = 3.2
	parent.add_child(_spot_red)

func _cleanup_lights() -> void:
	if _spot_blue:
		_spot_blue.queue_free()
		_spot_blue = null
	if _spot_red:
		_spot_red.queue_free()
		_spot_red = null

func _exit_tree() -> void:
	_cleanup_lights()
