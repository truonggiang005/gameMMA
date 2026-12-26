extends SceneTree
## Chạy: godot --headless -s res://tests/swipe_touch_test.gd
## Kiểm thử toàn diện hệ thống điều khiển cảm ứng vuốt (Task 22).

const STEP := 1.0 / 60.0
const VP := Vector2(1280, 720)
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
	f.setup(FighterData.make(name_, 55, 55, 55, 50, 55, 55), Color.RED)
	return f

func _step_fight(fm: FightManager, pc: PlayerController, seconds: float) -> void:
	var steps := maxi(1, roundi(seconds / STEP))
	for i in steps:
		pc.tick(STEP)
		fm.tick(STEP)

func _swipe(sc: SwipeController, id: int, from: Vector2, to: Vector2, dur: float, fm: FightManager, pc: PlayerController) -> void:
	sc.on_screen_touch(id, true, from, VP)
	var frames := maxi(2, roundi(dur / STEP))
	for i in range(1, frames + 1):
		var u := float(i) / float(frames)
		sc.on_screen_drag(id, from.lerp(to, u), VP)
		pc.tick(STEP)
		fm.tick(STEP)
	sc.on_screen_touch(id, false, to, VP)
	pc.tick(STEP)
	fm.tick(STEP)

func _tap(sc: SwipeController, id: int, pos: Vector2, fm: FightManager, pc: PlayerController, hold := 0.05) -> void:
	sc.on_screen_touch(id, true, pos, VP)
	_step_fight(fm, pc, hold)
	sc.on_screen_touch(id, false, pos, VP)
	pc.tick(STEP)
	fm.tick(STEP)

func _run() -> void:
	PlayerController.register_inputs()
	_test_config()
	_test_recognizer()
	_test_standing_moves_and_combos()
	_test_movement_drag_and_multitouch()
	_test_defense_block_dodge_slip()
	_test_clinch_ground_and_sub()
	_test_sprawl_and_defense_bar()
	await _test_ui_and_main_integration()
	print("Tổng lỗi: %d" % failed)
	quit(1 if failed else 0)

func _test_config() -> void:
	var c := TouchConfig.new()
	c.sensitivity = 99.0
	_check(c.sensitivity == TouchConfig.MAX_SENSITIVITY, "config giới hạn sensitivity tối đa")
	c.min_swipe_distance = NAN
	_check(not is_nan(c.min_swipe_distance), "config chặn giá trị NaN")
	c.sensitivity = 1.4
	c.min_swipe_distance = 72.0
	c.tap_max_duration = 0.28
	c.block_hold_time = 0.24
	c.combo_window = 0.85
	c.invert_swipe = true
	c.show_guide = false
	var tmp := "user://test_touch_cfg.json"
	_check(c.save_to(tmp), "lưu touch config thành công")
	var c2 := TouchConfig.new()
	_check(c2.load_from(tmp), "nạp touch config thành công")
	_check(is_equal_approx(c2.sensitivity, 1.4) and is_equal_approx(c2.min_swipe_distance, 72.0) and c2.invert_swipe and not c2.show_guide, "nạp đúng toàn bộ giá trị touch config")
	DirAccess.remove_absolute(tmp)
	c2.reset_defaults()
	_check(is_equal_approx(c2.sensitivity, 1.0) and not c2.invert_swipe and c2.show_guide, "khôi phục mặc định touch config")

func _test_recognizer() -> void:
	var cfg := TouchConfig.new()
	var rec := GestureRecognizer.new(cfg)
	var events: Array = []
	rec.gesture.connect(func(e): events.append(e))

	# Kiểm tra đủ 8 hướng vuốt.
	var dirs := {
		"up": Vector2(0, -100),
		"down": Vector2(0, 100),
		"left": Vector2(-100, 0),
		"right": Vector2(100, 0),
		"up_right": Vector2(80, -80),
		"up_left": Vector2(-80, -80),
		"down_right": Vector2(80, 80),
		"down_left": Vector2(-80, 80),
	}
	var all_ok := true
	var t := 0.0
	for expected in dirs:
		events.clear()
		var origin := Vector2(960, 360)
		var delta: Vector2 = dirs[expected]
		rec.on_touch_down(0, origin, t, VP)
		rec.on_touch_move(0, origin + delta * 0.5, t + 0.04)
		rec.on_touch_move(0, origin + delta, t + 0.08)
		rec.on_touch_up(0, origin + delta, t + 0.09)
		var sw := events.filter(func(e): return e.type == "swipe")
		if sw.size() != 1 or sw[0].dir_name != expected:
			all_ok = false
			print("     direction mismatch: expected %s got %s" % [expected, str(sw)])
		else:
			var e: Dictionary = sw[0]
			if not (e.zone == "right" and e.finger_id == 0 and e.distance >= cfg.effective_min_swipe() and e.speed > 500.0 and e.duration > 0.0):
				all_ok = false
		t += 0.5
	_check(all_ok, "recognizer nhận diện chính xác cả 8 hướng kèm metadata")

	# Tap rung nhẹ không được nhận nhầm thành Swipe.
	events.clear()
	rec.on_touch_down(1, Vector2(900, 350), t, VP)
	rec.on_touch_move(1, Vector2(908, 355), t + 0.04)
	rec.on_touch_up(1, Vector2(905, 352), t + 0.08)
	_check(events.size() == 1 and events[0].type == "tap", "chạm ngắn có rung nhẹ -> Tap, không phải Swipe")
	t += 0.5

	# Kéo chậm liên tục bên phải không được bắn nhiều đòn đánh.
	events.clear()
	rec.on_touch_down(2, Vector2(850, 360), t, VP)
	for i in range(1, 25):
		rec.on_touch_move(2, Vector2(850 + i * 6.0, 360), t + i * 0.04)
	rec.on_touch_up(2, Vector2(850 + 24 * 6.0, 360), t + 1.0)
	_check(events.filter(func(e): return e.type == "swipe").is_empty(), "kéo chậm liên tục bên phải không phát Swipe/tấn công lặp")
	t += 1.5

	# Đảo hướng vuốt.
	cfg.invert_swipe = true
	events.clear()
	rec.on_touch_down(3, Vector2(960, 360), t, VP)
	rec.on_touch_move(3, Vector2(960, 250), t + 0.08)
	rec.on_touch_up(3, Vector2(960, 250), t + 0.09)
	var inv_sw := events.filter(func(e): return e.type == "swipe")
	_check(inv_sw.size() == 1 and inv_sw[0].dir_name == "down", "đảo hướng vuốt biến up -> down")
	cfg.invert_swipe = false
	t += 0.5

	# Chạm ra ngoài màn hình và cancel_all vẫn nhả Long Press sạch sẽ.
	events.clear()
	rec.on_touch_down(4, Vector2(1000, 400), t, VP)
	rec.tick(t + cfg.block_hold_time + 0.05)
	_check(events.any(func(e): return e.type == "long_press_start"), "chạm giữ vùng phải phát long_press_start")
	rec.on_touch_move(4, Vector2(1400, 900), t + 0.4)
	rec.cancel_all(t + 0.5)
	_check(events.any(func(e): return e.type == "long_press_end") and rec.active_count() == 0, "ra ngoài màn hình / cancel_all vẫn nhả Long Press sạch sẽ")

func _test_standing_moves_and_combos() -> void:
	var a := _make_fighter("A")
	var b := _make_fighter("B")
	var fm := FightManager.new(a, b)
	var pc := PlayerController.new(a, fm)
	var sc := SwipeController.new(a, fm, TouchConfig.new())
	pc.swipe = sc
	var seen_moves: Array = []
	var seen_combos: Array = []
	sc.feedback.connect(func(_lbl, mv, combo, _meta):
		if mv != "":
			seen_moves.append(mv)
		if combo != "":
			seen_combos.append(combo))

	var cases := [
		["jab", "tap", Vector2.ZERO],
		["cross", "swipe", Vector2(0, -110)],
		["hook", "swipe", Vector2(-120, 0)],
		["uppercut", "swipe", Vector2(95, -95)],
		["low_kick", "swipe", Vector2(0, 120)],
		["body_kick", "swipe", Vector2(95, 95)],
		["head_kick", "swipe", Vector2(-95, 95)],
	]
	for c in cases:
		a.stamina = 100.0
		_step_fight(fm, pc, 0.9)
		var origin := Vector2(960, 380)
		if c[1] == "tap":
			_tap(sc, 0, origin, fm, pc)
		else:
			_swipe(sc, 0, origin, origin + c[2], 0.09, fm, pc)
		_check(a.state == Fighter.State.ATTACK and a.move == a.moves[c[0]], "Standing gesture kích hoạt đúng đòn thật: " + c[0])
		_check(Strikes.BY_TITLE.has(a.move.title), "Đòn %s có animation sẵn trong Strikes.BY_TITLE" % c[0])

	# Kiểm tra sát thương thật khi đứng gần (Uppercut + Hook).
	a.position = Vector3(0, 0, 0.42)
	b.position = Vector3(0, 0, -0.42)
	a.stamina = 100.0
	b.head_hp = 100.0
	_step_fight(fm, pc, 1.0)
	_swipe(sc, 0, Vector2(960, 420), Vector2(1060, 310), 0.08, fm, pc)
	_step_fight(fm, pc, 0.9)
	_check(b.head_hp < 100.0, "Uppercut từ cử chỉ vuốt chéo lên gây sát thương thật lên đối thủ")

	# Kiểm tra 4 chuỗi combo yêu cầu trong đề bài.
	var combo_tests := [
		["Combo: Jab → Hook", "tap", Vector2.ZERO, "swipe", Vector2(-120, 0)],
		["Combo: Jab → Jab", "tap", Vector2.ZERO, "tap", Vector2.ZERO],
		["Combo: Cross → Hook", "swipe", Vector2(0, -110), "swipe", Vector2(120, 0)],
		["Combo: Uppercut → Hook", "swipe", Vector2(95, -95), "swipe", Vector2(-120, 0)],
	]
	for ct in combo_tests:
		a.stamina = 100.0
		_step_fight(fm, pc, 1.1)
		seen_combos.clear()
		var o := Vector2(960, 380)
		if ct[1] == "tap":
			_tap(sc, 0, o, fm, pc)
		else:
			_swipe(sc, 0, o, o + ct[2], 0.08, fm, pc)
		_step_fight(fm, pc, 0.08)
		if ct[3] == "tap":
			_tap(sc, 0, o, fm, pc)
		else:
			_swipe(sc, 0, o, o + ct[4], 0.08, fm, pc)
		_step_fight(fm, pc, 1.0)
		_check(ct[0] in seen_combos, "nhận diện và thực thi thành công %s" % ct[0])

	a.free()
	b.free()

func _test_movement_drag_and_multitouch() -> void:
	var a := _make_fighter("A")
	var b := _make_fighter("B")
	var fm := FightManager.new(a, b)
	var pc := PlayerController.new(a, fm)
	var sc := SwipeController.new(a, fm, TouchConfig.new())
	pc.swipe = sc

	# Vuốt tiến / lùi / trái / phải / chéo bên vùng trái.
	var start_z := a.position.z
	_swipe(sc, 0, Vector2(280, 460), Vector2(280, 360), 0.22, fm, pc)
	_step_fight(fm, pc, 0.22)
	_check(a.position.z < start_z - 0.1, "vùng trái vuốt lên -> tiến về phía trước")

	var mid_z := a.position.z
	_swipe(sc, 0, Vector2(280, 360), Vector2(280, 460), 0.22, fm, pc)
	_step_fight(fm, pc, 0.22)
	_check(a.position.z > mid_z + 0.1, "vùng trái vuốt xuống -> lùi về phía sau")

	# Vuốt chéo.
	sc.on_screen_touch(0, true, Vector2(250, 450), VP)
	sc.on_screen_drag(0, Vector2(330, 370), VP)
	pc.tick(STEP)
	_check(a.move_input.x > 0.3 and a.move_input.y > 0.3, "kéo/vuốt chéo tạo vector di chuyển chéo cả X và Y")

	# Đa điểm: ngón 0 đang kéo đi vùng trái (> 0.25s), ngón 1 đồng thời tung Jab ở vùng phải!
	_step_fight(fm, pc, 0.25)
	_tap(sc, 1, Vector2(960, 400), fm, pc)
	_check(a.state == Fighter.State.ATTACK and a.move == a.moves.jab, "đa điểm: tấn công tay phải trong khi đang kéo di chuyển tay trái")
	_check(sc.has_move_override(), "đa điểm: ngón trái vẫn giữ trạng thái di chuyển không bị ngón phải cắt mất")
	sc.on_screen_touch(0, false, Vector2(330, 370), VP)
	pc.tick(STEP)
	_check(a.move_input == Vector2.ZERO and not sc.has_move_override(), "thả tay trái -> dừng di chuyển ngay")

	a.free()
	b.free()

func _test_defense_block_dodge_slip() -> void:
	var a := _make_fighter("A")
	var b := _make_fighter("B")
	var fm := FightManager.new(a, b)
	var pc := PlayerController.new(a, fm)
	var sc := SwipeController.new(a, fm, TouchConfig.new())
	pc.swipe = sc
	var evades: Array = []
	sc.feedback.connect(func(_lbl, mv, _c, _m):
		if mv in ["slip", "dodge", "retreat_block"]:
			evades.append(mv))

	# Block: giữ tay vùng phải -> blocking = true, thả tay -> blocking = false ngay.
	sc.on_screen_touch(0, true, Vector2(980, 400), VP)
	_step_fight(fm, pc, sc.config.block_hold_time + 0.08)
	_check(a.want_block and a.blocking, "chạm giữ vùng phải kích hoạt Block")
	sc.on_screen_touch(0, false, Vector2(980, 400), VP)
	pc.tick(STEP)
	fm.tick(STEP)
	_check(not a.want_block and not a.blocking, "nhấc tay nhả Block ngay, không bị kẹt")

	# Vuốt lùi trong khi giữ Block -> retreat_block và tự nhả sau thời gian ngắn.
	sc.on_screen_touch(0, true, Vector2(980, 340), VP)
	_step_fight(fm, pc, sc.config.block_hold_time + 0.06)
	sc.on_screen_drag(0, Vector2(980, 470), VP)
	_step_fight(fm, pc, 0.05)
	sc.on_screen_touch(0, false, Vector2(980, 470), VP)
	_check("retreat_block" in evades and sc.is_blocking_touch(), "giữ Block rồi vuốt lùi -> lùi phòng thủ")
	_step_fight(fm, pc, SwipeController.RETREAT_DURATION + 0.1)
	_check(not sc.is_blocking_touch() and not a.want_block, "lùi phòng thủ tự nhả Block sau khi kết thúc, không bị kẹt")

	# Dodge vs Slip phân biệt chính xác.
	evades.clear()
	_step_fight(fm, pc, 0.5)
	_swipe(sc, 0, Vector2(360, 400), Vector2(180, 400), 0.07, fm, pc)
	_check(a.state == Fighter.State.DODGE and "dodge" in evades, "vuốt ngang nhanh vùng trái khi đối thủ không đấm thẳng -> Dodge")

	_step_fight(fm, pc, 0.6)
	evades.clear()
	b.attack("jab")
	_step_fight(fm, pc, 0.04)
	_swipe(sc, 0, Vector2(200, 400), Vector2(380, 400), 0.07, fm, pc)
	_check(a.state == Fighter.State.DODGE and "slip" in evades, "vuốt ngang nhanh khi đối thủ tung Jab thẳng -> Slip")

	a.free()
	b.free()

func _test_clinch_ground_and_sub() -> void:
	var a := _make_fighter("A")
	var b := _make_fighter("B")
	var fm := FightManager.new(a, b)
	var pc := PlayerController.new(a, fm)
	var sc := SwipeController.new(a, fm, TouchConfig.new())
	pc.swipe = sc
	a.position = Vector3(0, 0, 0.5)
	b.position = Vector3(0, 0, -0.5)

	# Giữ vùng trái -> vào Clinch.
	sc.on_screen_touch(0, true, Vector2(260, 400), VP)
	_step_fight(fm, pc, sc.config.block_hold_time * GestureRecognizer.LEFT_LONG_PRESS_MULT + 0.08)
	sc.on_screen_touch(0, false, Vector2(260, 400), VP)
	_step_fight(fm, pc, 0.55)
	_check(fm.grapple.mode == Grappling.Mode.CLINCH, "Clinch: giữ vùng trái vào được Clinch")

	# Clinch: chờ hết cooldown 0.8s của Grappling sau khi vào clinch rồi chạm phải -> Chỏ (không lẫn đòn đứng!).
	_step_fight(fm, pc, 0.9)
	var hp_before := b.head_hp
	_tap(sc, 0, Vector2(960, 400), fm, pc)
	_check(b.head_hp < hp_before and a.state == Fighter.State.GRAPPLE, "Clinch: chạm phải ra đòn Chỏ thật, không lẫn đòn đứng")

	# Clinch: vuốt trái lên -> Quật ngã xuống Ground.
	_step_fight(fm, pc, 0.9)
	_swipe(sc, 0, Vector2(260, 480), Vector2(260, 320), 0.08, fm, pc)
	_step_fight(fm, pc, 1.0)
	_check(fm.grapple.mode == Grappling.Mode.GROUND, "Clinch: vuốt trái lên quật ngã xuống Ground")

	# Ground Top: đấm dưới sàn + lên vị trí.
	hp_before = b.head_hp
	_step_fight(fm, pc, 0.9)
	_tap(sc, 0, Vector2(960, 400), fm, pc)
	_check(b.head_hp < hp_before, "Ground: chạm phải đấm dưới sàn gây sát thương thật")
	_step_fight(fm, pc, 0.9)
	_swipe(sc, 0, Vector2(260, 480), Vector2(260, 320), 0.08, fm, pc)
	_step_fight(fm, pc, 1.1)
	_check(fm.grapple.pos == Grappling.Pos.HALF, "Ground Top: vuốt trái lên chuyển vị trí lên Half Guard")

	# Ground Top: vuốt phải lên -> vào Khoá siết (Kimura ở Half Guard).
	_step_fight(fm, pc, 0.9)
	_swipe(sc, 0, Vector2(960, 460), Vector2(960, 320), 0.08, fm, pc)
	_step_fight(fm, pc, 0.95)
	_check(fm.grapple.mode == Grappling.Mode.SUB, "Ground Top: vuốt phải lên vào được đòn Khoá siết")

	# Submission Attack: chạm liên tục làm tăng thanh khoá.
	var g0 := fm.grapple.gauge
	for i in 4:
		_tap(sc, 0, Vector2(960, 400), fm, pc, 0.03)
		_step_fight(fm, pc, 0.22)
	_check(fm.grapple.gauge > g0 + 5.0, "Submission: chạm liên tục siết tăng thanh khoá")

	# Ground Bottom: vuốt trái lên -> Reversal (từ Guard), vuốt trái xuống -> thoát đứng dậy.
	fm.grapple.release("")
	a.position = Vector3(0, 0, 0.5)
	b.position = Vector3(0, 0, -0.5)
	_step_fight(fm, pc, 1.0)
	fm.grapple.press_takedown(b)
	_step_fight(fm, pc, 0.9)
	_check(fm.grapple.mode == Grappling.Mode.GROUND and fm.grapple.bottom == a, "setup Ground Bottom thành công")
	_step_fight(fm, pc, 0.9)
	_swipe(sc, 0, Vector2(260, 480), Vector2(260, 320), 0.08, fm, pc)
	_step_fight(fm, pc, 1.1)
	_check(fm.grapple.top == a, "Ground Bottom: vuốt trái lên lật ngược thế (Reversal)")

	_step_fight(fm, pc, 0.9)
	_swipe(sc, 0, Vector2(260, 320), Vector2(260, 480), 0.08, fm, pc)
	_step_fight(fm, pc, 0.2)
	_check(fm.grapple.mode == Grappling.Mode.NONE, "Ground: vuốt trái xuống đứng dậy thoát địa chiến")

	a.free()
	b.free()

func _test_sprawl_and_defense_bar() -> void:
	var a := _make_fighter("A")
	var b := _make_fighter("B")
	var fm := FightManager.new(a, b)
	var pc := PlayerController.new(a, fm)
	var sc := SwipeController.new(a, fm, TouchConfig.new())
	pc.swipe = sc
	a.position = Vector3(0, 0, 0.7)
	b.position = Vector3(0, 0, -0.7)

	fm.grapple.press_takedown(b)
	var w := fm.grapple.window()
	_step_fight(fm, pc, (w.x + w.y) * 0.5)
	# Chạm thẳng vào thanh xanh ở giữa đáy.
	sc.on_screen_touch(0, true, Vector2(640, VP.y - 125.0), VP)
	sc.on_screen_touch(0, false, Vector2(640, VP.y - 125.0), VP)
	_step_fight(fm, pc, 0.3)
	_check(fm.grapple.mode == Grappling.Mode.NONE and fm.grapple.action.is_empty(), "chạm thanh vùng xanh chặn takedown thành công")

	a.free()
	b.free()

func _test_ui_and_main_integration() -> void:
	# Xác nhận các action PC không bị hỏng.
	PlayerController.register_inputs()
	for action in ["forward", "back", "left", "right", "run", "dodge", "block", "grab", "takedown", "punch", "kick"]:
		_check(InputMap.has_action(action), "PC InputMap action vẫn tồn tại: " + action)

	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	_check(scene.touch_config != null and scene.touch_settings_screen != null, "main.tscn nạp TouchConfig và TouchSettingsScreen thành công")
	scene.touch_settings_screen.open(1)
	_check(scene.touch_settings_screen.visible and scene.touch_settings_screen.tabs.current_tab == 1, "mở được tab Hướng dẫn cử chỉ")
	scene.touch_settings_screen.close()
	scene.start_fight("Thường", "Cân bằng")
	await physics_frame
	await physics_frame
	_check(scene.fight != null and scene.player != null, "vào trận bình thường trên main.tscn")

	# Kiểm tra TouchControls (chế độ swipe) không chứa nút cố định / joystick và cancel_all nhả Block sạch.
	scene.touch_config.control_mode = "swipe"
	var tc := TouchControls.new(scene, scene.touch_config)
	root.add_child(tc)
	tc.bind_fight(scene.player, scene.fight)
	var has_buttons := false
	for ch in tc.get_children():
		if ch is BaseButton:
			has_buttons = true
	_check(not has_buttons, "TouchControls không tạo nút bấm cố định / BaseButton")
	tc.controller.on_screen_touch(0, true, Vector2(980, 400), VP)
	_step_fight(scene.fight, scene.player, scene.touch_config.block_hold_time + 0.08)
	_check(tc.controller.is_blocking_touch(), "TouchControls giữ Block qua SwipeController")
	tc.cancel_all()
	scene.player.tick(STEP)
	_check(not tc.controller.is_blocking_touch() and not scene.player.me.want_block, "TouchControls.cancel_all() nhả Block tức thì")
	tc.unbind_fight()
	tc.free()

	# Kiểm tra bài hướng dẫn cử chỉ (Tutorial Mode) nhận diện hoàn thành.
	scene.touch_settings_screen.open(1)
	scene.touch_settings_screen._lesson_idx = 4   # 5. Jab
	scene.touch_settings_screen._on_practice_gesture({"type": "tap", "zone": "right", "dir_name": "", "distance": 0.0, "speed": 0.0, "duration": 0.08, "finger_id": 0})
	_check(scene.touch_settings_screen._completed.has("jab"), "chế độ hướng dẫn ghi nhận hoàn thành bài Jab")
	scene.touch_settings_screen._lesson_idx = 10  # 11. Combo: Jab -> Hook
	scene.touch_settings_screen._combo_seq.clear()
	scene.touch_settings_screen._on_practice_gesture({"type": "tap", "zone": "right", "dir_name": "", "distance": 0.0, "speed": 0.0, "duration": 0.08, "finger_id": 0})
	scene.touch_settings_screen._on_practice_gesture({"type": "swipe", "zone": "right", "dir_name": "left", "distance": 110.0, "speed": 900.0, "duration": 0.12, "finger_id": 0})
	_check(scene.touch_settings_screen._completed.has("combo_jh"), "chế độ hướng dẫn ghi nhận hoàn thành Combo Jab → Hook")
	scene.touch_settings_screen.close()
	scene.free()
