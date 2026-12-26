extends SceneTree
## Chạy: godot --headless -s res://tests/mobile_ui_walkout_test.gd
## Kiểm thử: chỉ số khởi đầu 70, MobileUI theme, chế độ Nút bấm + Joystick,
## chuyển đổi 2 chế độ (buttons / swipe) và màn bước ra võ đài (Walkout).

const STEP := 1.0 / 60.0
var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _make_fighter(name_: String) -> Fighter:
	var f := Fighter.new()
	f.visuals = false
	root.add_child(f)
	f.setup(FighterData.make(name_, 70, 70, 70, 70, 70, 70), Color.RED)
	return f

func _step(fm: FightManager, pc: PlayerController, sec: float) -> void:
	for i in maxi(1, roundi(sec / STEP)):
		pc.tick(STEP)
		fm.tick(STEP)

func _run() -> void:
	PlayerController.register_inputs()
	_test_stats_and_theme()
	_test_button_pad_controls()
	await _test_dual_mode_and_walkout()
	print("Tổng lỗi: %d" % failed)
	quit(1 if failed else 0)

func _test_stats_and_theme() -> void:
	var main_script = load("res://scripts/systems/main.gd")
	var pd: FighterData = main_script._make_player()
	var all_70 := true
	for k in ["power", "speed", "accuracy", "defense", "cardio", "chin", "wrestling", "bjj"]:
		if not is_equal_approx(float(pd.get(k)), 70.0):
			all_70 = false
	_check(all_70, "toàn bộ 8 chỉ số khởi đầu của người chơi đều là 70")

	var t := MobileUI.build_theme()
	_check(t != null and t.default_font_size >= 20, "MobileUI theme có font lớn (>= 20 px)")

	var cfg := TouchConfig.new()
	_check(cfg.control_mode == "buttons" and cfg.walkout_enabled, "mặc định mobile là chế độ Nút bấm và bật Walkout")
	cfg.control_mode = "swipe"
	cfg.button_scale = 1.25
	cfg.button_opacity = 0.70
	cfg.walkout_enabled = false
	var tmp := "user://test_mobile_cfg.json"
	_check(cfg.save_to(tmp), "lưu cấu hình mobile mới thành công")
	var cfg2 := TouchConfig.new()
	_check(cfg2.load_from(tmp), "nạp cấu hình mobile mới thành công")
	_check(cfg2.control_mode == "swipe" and is_equal_approx(cfg2.button_scale, 1.25) and is_equal_approx(cfg2.button_opacity, 0.70) and not cfg2.walkout_enabled, "nạp đúng mode, cỡ nút, độ rõ, walkout")
	DirAccess.remove_absolute(tmp)
	cfg2.control_mode = "invalid_value"
	_check(cfg2.control_mode == "buttons", "giá trị control_mode lạ tự về buttons an toàn")

func _test_button_pad_controls() -> void:
	var a := _make_fighter("A")
	var b := _make_fighter("B")
	var fm := FightManager.new(a, b)
	var pc := PlayerController.new(a, fm)
	var pad := ButtonPadController.new(a, fm, TouchConfig.new())
	pc.pad = pad

	# Auto-combo khi bấm ĐẤM liên tiếp (không kéo joystick).
	var expected := ["jab", "cross", "hook", "uppercut", "jab"]
	for id in expected:
		a.stamina = 100.0
		while a.state != Fighter.State.IDLE:
			_step(fm, pc, STEP)
		pad.press("punch")
		_check(a.state == Fighter.State.ATTACK and a.move == a.moves[id], "Auto-combo nút ĐẤM ra đúng đòn: " + id)

	# Nút MẠNH ra Uppercut (đứng yên) và Đá đầu (kéo ngang).
	a.stamina = 100.0
	_step(fm, pc, 0.95)
	pad.clear_joystick()
	pad.press("heavy")
	_check(a.move == a.moves.uppercut, "nút MẠNH đứng yên -> Uppercut")

	a.stamina = 100.0
	_step(fm, pc, 0.95)
	pad.set_joystick(Vector2(0.8, 0.0), false)
	pad.press("heavy")
	_check(a.move == a.moves.head_kick, "nút MẠNH + kéo ngang -> Đá đầu")

	# Nút ĐÁ theo hướng joystick (chờ đòn head_kick dài ~1.2s thu xong).
	a.stamina = 100.0
	_step(fm, pc, 1.35)
	pad.clear_joystick()
	pad.press("kick")
	_check(a.move == a.moves.low_kick, "nút ĐÁ đứng yên -> Đá thấp")

	a.stamina = 100.0
	_step(fm, pc, 1.15)
	pad.set_joystick(Vector2(0.0, 0.8), false)
	pad.press("kick")
	_check(a.move == a.moves.body_kick, "nút ĐÁ + tiến -> Đá sườn")

	# ĐỠ giữ và thả không kẹt.
	_step(fm, pc, 0.95)
	pad.clear_joystick()
	pad.set_block(true)
	_step(fm, pc, 0.1)
	_check(a.want_block and a.blocking, "nút ĐỠ giữ -> blocking = true")
	pad.set_block(false)
	_step(fm, pc, 0.05)
	_check(not a.want_block and not a.blocking, "nhả nút ĐỠ -> blocking = false ngay")

	# Joystick kéo chéo và dừng ngay khi thả.
	pad.set_joystick(Vector2(0.7, 0.7), true)
	pc.tick(STEP)
	_check(a.move_input.x > 0.5 and a.move_input.y > 0.5 and a.running, "Joystick kéo chéo hết biên -> chạy chéo")
	pad.clear_joystick()
	pc.tick(STEP)
	_check(a.move_input == Vector2.ZERO and not a.running, "thả Joystick -> dừng ngay")

	# Chuyển sang Clinch / Ground / Submission.
	a.position = Vector3(0, 0, 0.5)
	b.position = Vector3(0, 0, -0.5)
	pad.press("grab")
	_step(fm, pc, 0.6)
	_check(fm.grapple.mode == Grappling.Mode.CLINCH, "nút ÔM vào được Clinch")
	_step(fm, pc, 0.9)
	var hp0 := b.head_hp
	pad.press("punch")
	_check(b.head_hp < hp0, "Clinch: nút ĐẤM đánh Chỏ thật")
	_step(fm, pc, 0.9)
	pad.press("takedown")
	_step(fm, pc, 1.0)
	_check(fm.grapple.mode == Grappling.Mode.GROUND, "Clinch: nút VẬT quật ngã xuống Ground")
	_step(fm, pc, 0.9)
	pad.press("takedown")
	_step(fm, pc, 1.1)
	_check(fm.grapple.pos == Grappling.Pos.HALF, "Ground Top: nút VẬT lên Half Guard")
	_step(fm, pc, 0.9)
	pad.press("kick")
	_step(fm, pc, 0.95)
	_check(fm.grapple.mode == Grappling.Mode.SUB, "Ground Top: nút ĐÁ vào Khoá siết")

	# Chống vật khi đối thủ lao vào.
	fm.grapple.release("")
	a.position = Vector3(0, 0, 0.7)
	b.position = Vector3(0, 0, -0.7)
	_step(fm, pc, 1.0)
	fm.grapple.press_takedown(b)
	var w := fm.grapple.window()
	_step(fm, pc, (w.x + w.y) * 0.5)
	pad.press("dodge")
	_step(fm, pc, 0.25)
	_check(fm.grapple.mode == Grappling.Mode.NONE and fm.grapple.action.is_empty(), "khi địch lao vào, nút NÉ/CHỐNG chặn thành công")

	a.free()
	b.free()

func _test_dual_mode_and_walkout() -> void:
	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	scene.walkout_enabled = true
	scene.touch_config.control_mode = "buttons"

	var tc := TouchControls.new(scene, scene.touch_config)
	root.add_child(tc)
	scene.touch_controls = tc

	scene.start_fight("Thường", "Tay đấm")
	_check(scene.walkout.active, "bắt đầu trận bật Walkout")
	_check(scene.player.pad != null and scene.player.swipe == null, "chế độ buttons gắn ButtonPadController, tắt SwipeController")

	# Trong lúc Walkout, đồng hồ hiệp 1 chưa chạy.
	for i in 15:
		await physics_frame
	_check(is_equal_approx(scene.fight.time_left, FightManager.ROUND_TIME), "Walkout đóng băng đồng hồ trận cho tới khi xong")
	_check(scene.walkout.banner_title.begins_with("GÓC XANH"), "Walkout mở đầu bằng góc xanh")

	# Đổi nóng sang chế độ Vuốt và quay lại Nút bấm.
	scene.touch_config.control_mode = "swipe"
	_check(scene.player.swipe != null and scene.player.pad == null, "đổi nóng sang swipe gắn SwipeController")
	scene.touch_config.control_mode = "buttons"
	_check(scene.player.pad != null and scene.player.swipe == null, "đổi nóng về buttons gắn lại ButtonPadController")

	# Nhấn BỎ QUA kết thúc Walkout và bắt đầu trận ngay.
	scene.walkout.skip()
	_check(not scene.walkout.active, "skip() kết thúc Walkout ngay")
	_check(scene.fight.red.position.is_equal_approx(Vector3(0, 0, 1.3)) and scene.fight.blue.position.is_equal_approx(Vector3(0, 0, -1.3)), "kết thúc Walkout đưa 2 võ sĩ về đúng (0, 0, ±1.3)")
	for i in 10:
		await physics_frame
	_check(scene.fight.time_left < FightManager.ROUND_TIME, "sau Walkout đồng hồ trận bắt đầu đếm bình thường")

	# Kiểm tra kích thước _pad và toạ độ nút nằm gọn trong màn hình 1280x720.
	root.size = Vector2i(1280, 720)
	tc._sync_pad_size()
	var vs := tc._view_size()
	var all_inside := vs.x >= 1200.0 and vs.y >= 700.0
	for b in tc._action_buttons():
		var p: Vector2 = b.pos
		var r: float = b.r
		if p.x - r < 0.0 or p.x + r > vs.x or p.y - r < 0.0 or p.y + r > vs.y:
			all_inside = false
	_check(all_inside, "toàn bộ nút bấm và joystick nằm gọn trong khung màn hình (%s)" % str(vs))
	var jp := tc._joy_home()
	_check(jp.x > 0.0 and jp.y > 0.0 and jp.x < vs.x and jp.y < vs.y, "tâm joystick nằm trong màn hình (%s)" % str(jp))

	# Kiểm tra Walkout chạy hết tự nhiên + cancel() không phát finished.
	scene.start_fight("Thường", "BJJ")
	_check(scene.walkout.active, "trận mới lại chạy Walkout")
	var fired := [false]
	scene.walkout.finished.connect(func(): fired[0] = true)
	scene.walkout.cancel()
	_check(not scene.walkout.active and not fired[0], "cancel() tắt Walkout sạch sẽ không phát finished")

	scene.start_fight("Thường", "Đô vật")
	scene.walkout.advance(WalkoutDirector.BLUE_END + 0.5)
	_check(scene.walkout.banner_title.begins_with("GÓC ĐỎ"), "giữa Walkout chuyển sang góc đỏ")
	scene.walkout.advance(WalkoutDirector.DURATION)
	_check(not scene.walkout.active, "Walkout chạy hết thời lượng tự kết thúc")

	scene.open_menu()
	tc.unbind_fight()
	tc.free()
	scene.touch_controls = null
	scene.free()
