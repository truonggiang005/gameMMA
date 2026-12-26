extends SceneTree
## Chạy: godot --headless -s res://tests/defense_test.gd
## Phòng thủ (Task 15) cho cả hai võ sĩ: High/Body Block, Dodge, Slip, Parry, ưu tiên trúng đòn,
## chuyển đổi liên tục. Mọi tình huống đi qua Combat Engine thật.

const STEP := 1.0 / 60.0
var failed := 0
var fm: FightManager
var anim: CombatAnimator
var fs: Array[Fighter] = []
var me: Fighter       # người phòng thủ
var foe: Fighter      # người tấn công
var hits: Array = []  # [zone, blocked] do engine báo
var worst := {"step": 0.0, "head": 9.0}

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _setup(who: int, dist := 1.0) -> void:
	fs = []
	for i in 2:
		var f := Fighter.new()
		f.visuals = false
		root.add_child(f)
		f.setup(FighterData.make("F%d" % i, 55, 55, 55, 50, 55, 55), Color.RED)
		fs.append(f)
	fm = FightManager.new(fs[0], fs[1])
	fs[0].position = Vector3(0, 0, dist * 0.5)
	fs[1].position = Vector3(0, 0, -dist * 0.5)
	anim = CombatAnimator.new()
	root.add_child(anim)
	anim.bind(fm)
	me = fs[who]
	foe = fs[1 - who]
	hits = []
	foe.landed.connect(func(_a, _m, _n, zone, blocked, _c): hits.append([zone, blocked]))
	_step(40)

func _free() -> void:
	anim.free()
	for f in fs:
		f.free()

func _local(f: Fighter, key: String, of: Fighter = null) -> Vector3:
	var o: Fighter = of if of else f
	var frame := Transform3D(Basis(Vector3.UP, o.rotation.y), Vector3(o.position.x, 0, o.position.z))
	return frame.affine_inverse() * (anim.actors[f].out[key] as Vector3)

func _state() -> String:
	return anim.actors[me].defense.current()

func _step(n := 1) -> void:
	for i in n:
		var before := {}
		if me and anim and not anim.actors[me].out.is_empty():
			for k in ["head", "lhand", "rhand"]:
				before[k] = _local(me, k)
		fm.tick(STEP)
		anim.advance(STEP)
		if before.is_empty() or anim.actors[me].down_t >= 0.0:
			continue
		for k in before:
			worst.step = maxf(worst.step, _local(me, k).distance_to(before[k]))
		for k in ["lhand", "rhand"]:
			worst.head = minf(worst.head, _local(me, k).distance_to(_local(me, "head")))

## Theo dõi một tình huống trong n khung, gom số đo.
func _watch(n: int) -> Dictionary:
	var r := {"seen": {}, "lx": [0.0, 0.0], "rx": [0.0, 0.0], "head_x": 0.0, "hip_x": 0.0, "head_low": 9.0,
		"hand_gap": 9.0, "hand_y": [9.0, -9.0], "rtemple": 9.0, "foe_fist_x": 0.0, "ankle": [9.0, -9.0]}
	var head0 := _local(me, "head")
	var hip0 := _local(me, "hip")
	var l0 := _local(me, "lhand")
	var r0 := _local(me, "rhand")
	for i in n:
		_step()
		var s := _state()
		if s != "":
			r.seen[s] = true
		var h := _local(me, "head")
		var lh := _local(me, "lhand")
		var rh := _local(me, "rhand")
		r.lx = [minf(r.lx[0], lh.x - l0.x), maxf(r.lx[1], lh.x - l0.x)]
		r.rx = [minf(r.rx[0], rh.x - r0.x), maxf(r.rx[1], rh.x - r0.x)]
		if absf(h.x - head0.x) > absf(r.head_x):
			r.head_x = h.x - head0.x
		if absf(_local(me, "hip").x - hip0.x) > absf(r.hip_x):
			r.hip_x = _local(me, "hip").x - hip0.x
		r.head_low = minf(r.head_low, h.y)
		if s == "high_block" or s == "body_block":
			r.hand_gap = minf(r.hand_gap, maxf(lh.distance_to(h), rh.distance_to(h)))
			r.hand_y = [minf(r.hand_y[0], lh.y - h.y), maxf(r.hand_y[1], lh.y - h.y)]
			r.rtemple = minf(r.rtemple, rh.distance_to(h + Vector3(0.17, 0.05, -0.04)))
		if foe.state == Fighter.State.ATTACK and foe.move.limb.ends_with("hand"):
			var fist := _local(foe, foe.move.limb, me)
			if absf(fist.x) > absf(r.foe_fist_x):
				r.foe_fist_x = fist.x
		for side in ["lfoot", "rfoot"]:
			var y := _local(me, side).y
			r.ankle = [minf(r.ankle[0], y), maxf(r.ankle[1], y)]
	return r

func _settled() -> bool:
	_step(40)
	var l := _local(me, "lhand")
	var r := _local(me, "rhand")
	return me.state == Fighter.State.IDLE and _state() == "" and l.distance_to(Vector3(-0.11, 1.50, -0.34)) < 0.12 \
		and r.distance_to(Vector3(0.14, 1.48, -0.21)) < 0.12

func _run() -> void:
	for who in 2:
		var tag: String = ["đỏ", "xanh"][who]

		_setup(who)
		me.want_block = true
		var a := _watch(30)
		_check(a.seen.has("high_block") and a.hand_gap < 0.25, "%s High Block: hai găng cách đầu tối đa %.2f m" % [tag, a.hand_gap])
		me.want_block = false
		_check(_settled(), "%s High Block: hạ tay về thế thủ" % tag)
		_free()

		for attack in ["jab", "cross", "hook"]:
			_setup(who)
			me.want_block = true
			_step(30)
			foe.attack(attack)
			var b := _watch(50)
			_check(not hits.is_empty() and hits[0][1], "%s Block %s: engine tính là đỡ" % [tag, attack])
			_check(b.seen.has("high_block") and not b.seen.has("parry"), "%s Block %s: giữ đỡ là Block, không thành Parry" % [tag, attack])
			if attack == "hook":
				_check(b.rtemple < 0.06, "%s Block hook: găng phải che thái dương phải (lệch %.3f m)" % [tag, b.rtemple])
			me.want_block = false
			_check(_settled(), "%s Block %s: về thế thủ" % [tag, attack])
			_free()

		_setup(who)
		me.want_block = true
		_step(30)
		foe.attack("body_kick")
		var c := _watch(75)
		_check(c.seen.has("body_block") and c.hand_y[0] < -0.22, "%s Body Block: tay hạ che thân (thấp hơn đầu %.2f m)" % [tag, -c.hand_y[0]])
		me.want_block = false
		_check(_settled(), "%s Body Block: về thế thủ" % tag)
		_free()

		for dir in [-1.0, 1.0]:
			var side_name := "trái" if dir < 0 else "phải"
			_setup(who)
			foe.attack("hook")
			me.dodge(dir)
			var d := _watch(30)
			_check(d.seen.has("dodge") and not d.seen.has("slip"), "%s Dodge %s: đúng kiểu" % [tag, side_name])
			_check(d.head_x * dir > 0.25 and d.hip_x * dir > 0.10, "%s Dodge %s: đầu %.2f, hông %.2f m" % [tag, side_name, d.head_x, d.hip_x])
			_check(d.ankle[0] > 0.03 and d.ankle[1] < 0.22, "%s Dodge %s: mắt cá %.2f..%.2f m" % [tag, side_name, d.ankle[0], d.ankle[1]])
			_check(_settled(), "%s Dodge %s: về thế thủ" % [tag, side_name])
			_free()

			_setup(who)
			foe.attack("cross")
			me.dodge(dir)
			var e := _watch(30)
			_check(e.seen.has("slip") and not e.seen.has("dodge"), "%s Slip %s: đúng kiểu" % [tag, side_name])
			_check(e.head_x * dir > 0.25 and absf(e.hip_x) < 0.08, "%s Slip %s: đầu %.2f, hông chỉ %.2f m" % [tag, side_name, e.head_x, e.hip_x])
			_check(e.ankle[0] > 0.03 and e.ankle[1] < 0.22, "%s Slip %s: mắt cá %.2f..%.2f m" % [tag, side_name, e.ankle[0], e.ankle[1]])
			_check(_settled(), "%s Slip %s: về thế thủ" % [tag, side_name])
			_free()

		# Slip và Dodge phải khác nhau rõ: Slip nghiêng thân, Dodge hạ người và dời cả hông.
		var shape := []
		for attack in ["cross", "hook"]:
			_setup(who)
			foe.attack(attack)
			me.dodge(1.0)
			_step(12)
			var h := _local(me, "head")
			var hp := _local(me, "hip")
			shape.append([h.y, hp.y, rad_to_deg(atan2(h.x - hp.x, h.y - hp.y))])
			_free()
		_check(shape[0][1] - shape[1][1] > 0.12, "%s Slip/Dodge: hông %.2f / %.2f m" % [tag, shape[0][1], shape[1][1]])
		_check(shape[0][2] - shape[1][2] > 10.0, "%s Slip/Dodge: thân nghiêng %.0f / %.0f độ" % [tag, shape[0][2], shape[1][2]])

		# Parry gạt lệch nắm đấm đối thủ so với khi chỉ Block.
		for attack in ["jab", "cross"]:
			var paths := []
			for parry in [false, true]:
				_setup(who)
				me.want_block = not parry
				_step(30)
				foe.attack(attack)
				me.want_block = true
				var xs := []
				for i in 30:
					_step()
					xs.append(_local(foe, foe.moves[attack].limb, me))
				paths.append(xs)
				_free()
			var gap := 0.0
			for i in 30:
				gap = maxf(gap, (paths[1][i] as Vector3).distance_to(paths[0][i]))
			_check(gap > 0.08, "%s Parry %s: nắm đấm đối thủ bị gạt lệch %.2f m" % [tag, attack, gap])

		for attack in ["jab", "cross"]:
			_setup(who)
			foe.attack(attack)
			me.want_block = true
			var g := _watch(45)
			var sweep: float = (g.rx[1] - g.rx[0]) if attack == "jab" else (g.lx[1] - g.lx[0])
			_check(g.seen.has("parry"), "%s Parry %s: nhận đúng thời điểm" % [tag, attack])
			_check(sweep > 0.15, "%s Parry %s: tay gạt ngang %.2f m" % [tag, attack, sweep])
			_check(not hits.is_empty() and hits[0][1], "%s Parry %s: engine vẫn tính là đỡ" % [tag, attack])
			me.want_block = false
			_check(_settled(), "%s Parry %s: tay về vị trí thủ" % [tag, attack])
			_free()

		for dir in [-1.0, 1.0]:
			_setup(who)
			foe.attack("jab")
			me.dodge(dir)
			_step(30)
			_check(hits.is_empty(), "%s Dodge khi bị jab (%+d): engine tính trượt" % [tag, int(dir)])
			_free()

		# Trúng đá thấp trong lúc đang đỡ: phản ứng trúng đòn được ưu tiên.
		_setup(who)
		me.want_block = true
		_step(30)
		foe.attack("low_kick")
		var lowest := 1.0
		var struck := false
		for i in 60:
			_step()
			if not hits.is_empty():
				struck = true
				lowest = minf(lowest, anim.actors[me].defense.high)
		_check(struck and not hits[0][1] and lowest < 0.1, "%s trúng đá thấp khi đang đỡ: bỏ thế đỡ (còn %.2f)" % [tag, lowest])
		_free()

		# Dodge bị cắt ngang giữa chừng.
		_setup(who)
		me.dodge(1.0)
		_step(11)
		me._enter(Fighter.State.HIT)
		_step(20)
		_check(anim.actors[me].defense.evade_k == 0.0, "%s Dodge bị cắt ngang: không kẹt" % tag)
		_check(_settled(), "%s Dodge bị cắt ngang: về thế thủ" % tag)
		_free()

		# Chuyển liên tục.
		_setup(who)
		for n in 4:
			me.stamina = 100.0
			me.want_block = true
			_step(10)
			me.want_block = false
			me.dodge(1.0)
			_step(26)
			foe.attack("jab")
			me.want_block = true
			_step(25)
			me.dodge(-1.0)
			me.want_block = false
			_step(14)
			me.want_block = true
			_step(16)
		me.want_block = false
		_check(_settled(), "%s chuyển đổi liên tục: không kẹt" % tag)
		_free()
	_check(worst.step < 0.17, "không giật: đầu/tay dời tối đa %.3f m mỗi khung" % worst.step)
	_check(worst.head > 0.15, "tay không xuyên đầu của chính mình: gần nhất %.3f m" % worst.head)
	quit(1 if failed else 0)
