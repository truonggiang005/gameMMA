extends SceneTree
## Chạy: godot --headless -s res://tests/sim_test.gd
## Kiểm tra đòn đánh trúng được và cho AI đấu AI đến khi có kết quả.

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _make(name_: String) -> Fighter:
	var f := Fighter.new()
	root.add_child(f)
	f.setup(FighterData.make(name_, 55, 55, 55, 50, 55, 55), Color.RED)
	return f

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _run() -> void:
	for id in MoveData.library():
		for dist in [0.75, 1.0, 1.25]:
			var a := _make("A")
			var b := _make("B")
			var fm := FightManager.new(a, b)
			a.position = Vector3(0, 0, dist / 2)
			b.position = Vector3(0, 0, -dist / 2)
			a.attack(id)
			for i in 90:
				fm.tick(1.0 / 60.0)
			print("     %-10s cách %.2f m: trúng %d, sát thương %.1f, đầu %.0f thân %.0f chân %.0f" % [id, dist, a.total_landed, a.total_damage, b.head_hp, b.body_hp, b.leg_hp])
			a.free()
			b.free()
	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	scene.start_fight("Thường", "BJJ")
	for i in 30:
		await physics_frame
	_check(scene.fight != null and scene.player != null and scene.fight.time_left < 120.0, "màn hình chính nạp và chạy được")
	scene.free()
	_grapple_checks()
	var methods := {}
	var wins := {}
	var positions := {}
	var ends := []
	for match_index in 30:
		var levels: Array = ["Khó", "Dễ"] if match_index < 15 else ["Thường", "Thường"]
		var a := _make("A")
		var b := _make("B")
		var fm := FightManager.new(a, b)
		var ai_a := OpponentAI.new(a, levels[0], match_index + 1)
		var ai_b := OpponentAI.new(b, levels[1], match_index + 1000)
		ai_a.fm = fm
		ai_b.fm = fm
		ai_a.grapple_pref = [0.18, 0.45, 0.40][match_index % 3]
		ai_b.grapple_pref = [0.45, 0.18, 0.04][match_index % 3]
		var seen := {}
		var result := []
		fm.finished.connect(func(w, m): result.append([w, m]))
		var steps := 0
		while result.is_empty() and steps < 60 * 500:
			if fm.phase == FightManager.Phase.FIGHT:
				ai_a.tick(1.0 / 60.0)
				ai_b.tick(1.0 / 60.0)
			fm.tick(1.0 / 60.0)
			if fm.grapple.mode != Grappling.Mode.NONE:
				seen[fm.grapple.mode] = true
				if fm.grapple.mode != Grappling.Mode.CLINCH:
					positions[fm.grapple.pos] = true
			steps += 1
		if result.is_empty():
			_check(false, "trận %d không kết thúc" % match_index)
		else:
			ends.append(result[0][1])
			var method: String = result[0][1].split(" ")[0]
			methods[method] = methods.get(method, 0) + 1
			var who: String = "hoà" if result[0][0] == null else result[0][0].data.display_name
			var key := "%s vs %s: %s" % [levels[0], levels[1], who]
			wins[key] = wins.get(key, 0) + 1
			if match_index % 5 == 0:
				print("     trận %d: %s thắng, %s, %.0f giây, A trúng %d/%d, B trúng %d/%d" % [match_index, who, result[0][1], steps / 60.0, a.total_landed, a.total_thrown, b.total_landed, b.total_thrown])
		a.free()
		b.free()
	print("Cách kết thúc: ", methods)
	print("Kết quả: ", wins)
	print("Vị trí đã xuất hiện: ", positions.keys())
	print("Kết thúc bằng khoá siết: ", ends.filter(func(e): return e.begins_with("Khoá siết")).size())
	_check(failed == 0, "tất cả trận đều kết thúc")
	quit(1 if failed else 0)

func _step(fm: FightManager, seconds: float) -> void:
	for i in int(seconds * 60.0):
		fm.tick(1.0 / 60.0)

func _grapple_checks() -> void:
	var a := _make("A")
	var b := _make("B")
	var fm := FightManager.new(a, b)
	var g := fm.grapple
	a.position = Vector3(0, 0, 0.5)
	b.position = Vector3(0, 0, -0.5)
	g.press_grab(a)
	_step(fm, 0.6)
	_check(g.mode == Grappling.Mode.CLINCH, "E vào được clinch")
	_step(fm, 1.0)
	g.press_takedown(a)
	_step(fm, 0.1)
	g.press_defend(b)
	_step(fm, 1.0)
	_check(g.mode == Grappling.Mode.GROUND, "bấm đỡ quá sớm thì vẫn bị quật")
	for target in [Grappling.Pos.HALF, Grappling.Pos.SIDE, Grappling.Pos.MOUNT, Grappling.Pos.BACK]:
		_step(fm, 1.0)
		g.press_takedown(a)
		_step(fm, 1.1)
		_check(g.pos == target, "lên được " + Grappling.POS_NAMES[target])
	_step(fm, 1.0)
	g.press_kick(a)
	_step(fm, 0.9)
	_check(g.mode == Grappling.Mode.SUB, "vào được đòn siết")
	var result := []
	fm.finished.connect(func(_w, m): result.append(m))
	for i in 300:
		g.press_kick(a)
		fm.tick(1.0 / 60.0)
		if not result.is_empty():
			break
	_check(not result.is_empty(), "đối thủ không chống thì xin thua: " + str(result))
	a.free()
	b.free()
	a = _make("A")
	b = _make("B")
	fm = FightManager.new(a, b)
	g = fm.grapple
	a.position = Vector3(0, 0, 0.7)
	b.position = Vector3(0, 0, -0.7)
	g.press_takedown(a)
	var w := g.window()
	_step(fm, (w.x + w.y) * 0.5)
	g.press_defend(b)
	_step(fm, 0.5)
	_check(g.mode == Grappling.Mode.NONE and a.state == Fighter.State.IDLE, "chống vật đúng lúc thì chặn được")
	a.free()
	b.free()
