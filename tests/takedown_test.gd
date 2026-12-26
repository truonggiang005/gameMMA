extends SceneTree
## Chạy: godot --headless -s res://tests/takedown_test.gd
## Task 16: Double / Single Leg, Body Lock, Sprawl. Mọi tình huống đi qua Combat Engine thật.
## Đo trên tư thế đang hiển thị: phản ứng của đối thủ, chồng thân, giật khung, trượt chân, bay.

const STEP := 1.0 / 60.0
var failed := 0
var fm: FightManager
var anim: CombatAnimator
var a: Fighter   # người vật
var d: Fighter   # người chống
var m := {}

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _setup(who: int, dist: float, center := Vector3.ZERO) -> void:
	var fs: Array[Fighter] = []
	for i in 2:
		var f := Fighter.new()
		f.visuals = false
		root.add_child(f)
		f.setup(FighterData.make("F%d" % i, 55, 55, 55, 50, 55, 55), Color.RED)
		fs.append(f)
	fm = FightManager.new(fs[0], fs[1])
	fs[0].position = center + Vector3(0, 0, dist * 0.5)
	fs[1].position = center + Vector3(0, 0, -dist * 0.5)
	anim = CombatAnimator.new()
	root.add_child(anim)
	anim.bind(fm)
	a = fs[who]
	d = fs[1 - who]
	m = {"body": 9.0, "head": 9.0, "jump": 0.0, "slid": 0, "planted": 0, "slide_max": 0.0, "high": 0.0, "low": 9.0,
		"def_move": 0.0, "hands": 9.0, "prev": {}}
	_step(30, false)

func _free() -> void:
	anim.free()
	fm.red.free()
	fm.blue.free()

func _pose(f: Fighter) -> Dictionary:
	return anim.actors[f].out

func _torso(p: Dictionary) -> Array:
	return [p.hip, (p.hip as Vector3).lerp(p.head, 0.65)]

func _step(n: int, measure := true) -> void:
	for i in n:
		fm.tick(STEP)
		anim.advance(STEP)
		var pa := _pose(a)
		var pd := _pose(d)
		if measure:
			var ta := _torso(pa)
			var td := _torso(pd)
			var near := Geometry3D.get_closest_points_between_segments(ta[0], ta[1], td[0], td[1])
			m.body = minf(m.body, near[0].distance_to(near[1]))
			m.head = minf(m.head, (pa.head as Vector3).distance_to(pd.head))
			if OS.get_environment("DBG") != "" and (pa.head as Vector3).distance_to(pd.head) < 0.18: print("HD ", anim.takedown.phase, " t=%.2f " % anim.takedown.t, " mode ", fm.grapple.mode, " act ", fm.grapple.action.get("t", -1.0), pa.head, pd.head)
			for hand in ["lhand", "rhand"]:
				for k in ["lknee", "rknee", "hip", "chest"]:
					m.hands = minf(m.hands, (pa[hand] as Vector3).distance_to(pd[k]))
		for f: Fighter in [a, d]:
			var p := _pose(f)
			if measure and m.prev.has(f):
				var last: Dictionary = m.prev[f]
				m.jump = maxf(m.jump, (p.hip as Vector3).distance_to(last.hip))
				for k in ["lfoot", "rfoot"]:
					# Chân đang chạm sàn ở cả hai khung mà dịch ngang = trượt.
					if (p[k] as Vector3).y < 0.085 and (last[k] as Vector3).y < 0.085:
						var s := Vector2(p[k].x - last[k].x, p[k].z - last[k].z).length()
						m.planted += 1
						if s > 0.012:
							m.slid += 1
							m.slide_max = maxf(m.slide_max, s)
							if OS.get_environment("DBG") != "": print("SL ", anim.takedown.phase, " t=%.2f " % anim.takedown.t, "A" if f == a else "D", k, " %.3f" % s, " mode ", fm.grapple.mode, " act ", fm.grapple.action.get("t", -1.0))
			m.prev[f] = {"hip": p.hip, "lfoot": p.lfoot, "rfoot": p.rfoot}
			m.high = maxf(m.high, (p.hip as Vector3).y)
			for k in RigPose.POINTS:
				m.low = minf(m.low, (p[k] as Vector3).y)

## Chạy đến lúc bấm đỡ đúng giữa vùng xanh.
func _defend() -> void:
	var w := fm.grapple.window()
	var at := (w.x + w.y) * 0.5
	while not fm.grapple.action.is_empty() and fm.grapple.action.t < at:
		_step(1)
	fm.grapple.press_defend(d)

func _common(tag: String) -> void:
	print("     %s: thân cách nhau ≥ %.2f m, đầu ≥ %.2f m, hông nhảy ≤ %.3f m/khung, chân trượt %d/%d (tối đa %.3f m), hông cao nhất %.2f, điểm thấp nhất %.2f" % [tag, m.body, m.head, m.jump, m.slid, m.planted, m.slide_max, m.high, m.low])
	_check(m.body > 0.10 and m.head > 0.18, "%s: không xuyên thân / đầu" % tag)
	_check(m.jump < 0.12, "%s: không giật khung" % tag)
	_check(float(m.slid) / maxi(1, m.planted) < 0.08, "%s: chân chạm sàn ít trượt (< 8%% số mẫu)" % tag)
	_check(m.high < 1.0 and m.low > 0.0, "%s: không bay, không lún sàn" % tag)

func _ground_ok(tag: String) -> void:
	_check(fm.grapple.mode == Grappling.Mode.GROUND and fm.grapple.top == a and fm.grapple.pos == Grappling.Pos.GUARD, "%s: engine ở địa chiến, người vật ở trên" % tag)
	_check(anim.takedown.phase == TakedownDirector.Phase.NONE and anim.actors[a].trans.is_empty(), "%s: bộ điều khiển đã kết thúc" % tag)
	var pa := _pose(a)
	var pd := _pose(d)
	_check(pd.head.y < 0.35 and pd.hip.y < 0.35 and pa.hip.y < 0.55 and pa.head.y > pd.head.y + 0.4,
		"%s: D nằm (đầu %.2f, hông %.2f), A ngồi trên (hông %.2f)" % [tag, pd.head.y, pd.hip.y, pa.hip.y])

func _standing_ok(tag: String) -> void:
	_check(fm.grapple.mode == Grappling.Mode.NONE and a.state == Fighter.State.IDLE and d.state == Fighter.State.IDLE, "%s: engine về đứng" % tag)
	_check(anim.takedown.phase == TakedownDirector.Phase.NONE, "%s: bộ điều khiển không kẹt" % tag)
	_check(_pose(a).hip.y > 0.8 and _pose(d).hip.y > 0.8 and _pose(a).head.y > 1.45 and _pose(d).head.y > 1.45, "%s: cả hai đứng thủ lại" % tag)

## Đến hết hành động lao vào: đối thủ phải phản ứng và hai người phải chạm nhau.
func _entry(tag: String, style: String) -> void:
	var guard_hip: Vector3 = _pose(d).hip
	var guard_left: float = _pose(d).lfoot.y
	var frames := int(fm.grapple.duration() / STEP) - 2
	_step(frames)
	_check(anim.takedown.style == style, "%s: đúng kiểu %s" % [tag, TakedownLibrary.TITLES[style]])
	var moved: float = (_pose(d).hip as Vector3).distance_to(guard_hip)
	_check(moved > 0.08, "%s: đối thủ phản ứng trước khi ngã (hông dời %.2f m)" % [tag, moved])
	_check(m.hands < 0.30, "%s: tay tiếp xúc đối thủ (gần nhất %.2f m)" % [tag, m.hands])
	if style == TakedownLibrary.SINGLE:
		_check(_pose(d).lfoot.y > guard_left + 0.3 and _pose(d).rfoot.y < 0.12, "%s: một chân bị nhấc (%.2f m), chân kia trụ" % [tag, _pose(d).lfoot.y])
	if style == TakedownLibrary.DOUBLE:
		_check(_pose(a).hip.y < 0.72, "%s: hạ trọng tâm (hông %.2f m)" % [tag, _pose(a).hip.y])

func _run() -> void:
	for who in 2:
		var tag: String = ["đỏ", "xanh"][who]
		for style in [TakedownLibrary.DOUBLE, TakedownLibrary.SINGLE]:
			var name_: String = "%s %s" % [tag, TakedownLibrary.TITLES[style]]
			for dist in [1.0, 1.7]:
				_setup(who, dist)
				anim.takedown.forced = style
				fm.grapple.press_takedown(a)
				_entry("%s %.1fm" % [name_, dist], style)
				_step(100)
				_ground_ok("%s %.1fm" % [name_, dist])
				_common("%s %.1fm thành công" % [name_, dist])
				_free()

			# Thất bại vì bị chống: Sprawl.
			_setup(who, 1.4)
			anim.takedown.forced = style
			fm.grapple.press_takedown(a)
			_defend()
			_step(1)
			_check(anim.takedown.phase == TakedownDirector.Phase.SPRAWL, "%s bị chống: vào Sprawl" % name_)
			_step(30)
			var pa := _pose(a)
			var pd := _pose(d)
			var behind := Vector2(pd.lfoot.x - pd.hip.x, pd.lfoot.z - pd.hip.z).length()
			_check(pd.hip.y < 0.62 and behind > 0.4 and pa.hip.y < 0.6, "%s Sprawl: hông D %.2f m, chân ra sau %.2f m, A bị ghì %.2f m" % [name_, pd.hip.y, behind, pa.hip.y])
			_step(90)
			_standing_ok("%s Sprawl" % name_)
			_common("%s Sprawl" % name_)
			_free()

			# Thất bại vì hụt: đối thủ né đúng lúc.
			_setup(who, 1.5)
			anim.takedown.forced = style
			fm.grapple.press_takedown(a)
			_step(30)
			d.dodge(1.0)
			_step(90)
			_standing_ok("%s hụt" % name_)
			_common("%s hụt" % name_)
			_free()

			# Thất bại vì bị đấm trúng khi đang lao vào.
			_setup(who, 1.2)
			anim.takedown.forced = style
			fm.grapple.press_takedown(a)
			_step(20)
			a.receive(d, d.moves["cross"], "head")
			_step(90)
			_standing_ok("%s bị đánh gãy" % name_)
			_free()

			# Người chơi phòng thủ bấm đỡ khi đang sprawl rồi đi/đấm ngay: bỏ dở gọn.
			_setup(who, 1.4)
			anim.takedown.forced = style
			fm.grapple.press_takedown(a)
			_defend()
			_step(12)
			d.attack("cross")
			_step(90)
			_standing_ok("%s Sprawl rồi phản đòn" % name_)
			_check(m.jump < 0.12, "%s Sprawl rồi phản đòn: không giật (%.3f)" % [name_, m.jump])
			_free()

		for fail in [false, true]:
			var name_: String = "%s Body Lock %s" % [tag, "bị chống" if fail else "thành công"]
			_setup(who, 1.0)
			fm.grapple.press_grab(a)
			_step(90, false)
			m.prev = {}
			fm.grapple.press_takedown(a)
			if fail:
				_defend()
				_step(70)
				_check(fm.grapple.mode == Grappling.Mode.CLINCH and anim.takedown.phase == TakedownDirector.Phase.NONE, "%s: vẫn trong clinch" % name_)
				_check(_pose(a).hip.y > 0.75 and _pose(d).hip.y > 0.75, "%s: cả hai còn đứng" % name_)
			else:
				_entry(name_, TakedownLibrary.BODYLOCK)
				_step(100)
				_ground_ok(name_)
			_common(name_)
			_free()

	# Sát lồng: engine kéo điểm ngã vào trong, đo riêng để biết mức dịch.
	_setup(0, 1.2, Vector3(0, 0, -3.6))
	fm.grapple.press_takedown(a)
	_step(150)
	_ground_ok("sát lồng")
	_common("sát lồng")
	_free()

	# Tuỳ chọn giữ nhịp sprawl: Sprawl diễn trọn kể cả khi cả hai cố đi tiếp.
	for hold in [0.0, TakedownLibrary.SPRAWL_TIME]:
		_setup(0, 1.4)
		fm.grapple.sprawl_hold = hold
		fm.grapple.press_takedown(a)
		_defend()
		a.move_input = Vector2(0, -1)
		d.move_input = Vector2(0, -1)
		var shown := 0
		for i in 120:
			_step(1)
			if anim.takedown.phase == TakedownDirector.Phase.SPRAWL:
				shown += 1
		if hold > 0.0:
			_check(shown * STEP > 1.3, "giữ nhịp %.2f s: Sprawl diễn trọn (%.2f s)" % [hold, shown * STEP])
		else:
			_check(shown * STEP < 0.5, "mặc định: đi ngay thì Sprawl bị bỏ dở (%.2f s), đúng giới hạn đã báo" % [shown * STEP])
		_check(a.state == Fighter.State.IDLE and d.state == Fighter.State.IDLE, "hold %.2f: không ai bị kẹt" % hold)
		_check(m.jump < 0.12, "hold %.2f: không giật (%.3f)" % [hold, m.jump])
		_free()

	# Người chơi chọn Single Leg bằng phím ngang, không thì Double Leg.
	for x in [0.0, 1.0]:
		_setup(0, 1.4)
		a.move_input = Vector2(x, 0)
		fm.grapple.press_takedown(a)
		_step(2)
		_check(anim.takedown.style == ("single" if x > 0.0 else "double"), "phím ngang %.0f -> %s" % [x, anim.takedown.style])
		_free()
	quit(1 if failed else 0)
