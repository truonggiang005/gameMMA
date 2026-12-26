class_name ActivityLibrary
## Hoạt ảnh thủ tục cho từng hoạt động ngoài trận. sample(id, t) chỉ phụ thuộc t.
## Tái dùng Strikes (đòn đứng) và GroundLibrary (vật, khoá siết) của Combat.
## Trả về {a: [pose, Transform3D], b: [...]?, props: {tên: Transform3D}, cam: [vị trí, điểm nhìn], cue}.

const U := Vector3.UP

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func at(x: float, z: float, yaw := 0.0, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

static func _make(head: Vector3, hip: Vector3, lh: Vector3, rh: Vector3, lf: Vector3, rf: Vector3, front := Vector3.FORWARD) -> Dictionary:
	var p := RigPose.make(head, hip, lh, rh, Vector3.ZERO, Vector3.ZERO, lf, rf, front)
	knees(p)
	return p

static func knees(p: Dictionary) -> void:
	p.lknee = ((p.hip as Vector3) + (p.lfoot as Vector3)) * 0.5 + v(-0.10, 0.07, -0.55)
	p.rknee = ((p.hip as Vector3) + (p.rfoot as Vector3)) * 0.5 + v(0.16, 0.05, -0.50)

static func guard(t := 0.0, phase := 0.0) -> Dictionary:
	var bob := sin(t * 6.0 + phase) * 0.014
	var p := _make(v(-0.03, 1.60 + bob, -0.09), v(0, 0.885 + bob * 0.6, 0.02), v(-0.11, 1.50 + bob, -0.34), v(0.14, 1.48 + bob, -0.21), v(-0.17, 0.08, -0.24), v(0.20, 0.08, 0.24))
	p.twist = -0.26
	p.hip_twist = -0.34
	p.lelbow = v(-0.35, -1.0, 0.1)
	p.relbow = v(0.45, -1.0, 0.1)
	return p

static func stand(t := 0.0) -> Dictionary:
	var bob := sin(t * 2.2) * 0.008
	return _make(v(0, 1.66 + bob, 0), v(0, 0.92, 0.01), v(-0.30, 0.90, -0.02), v(0.30, 0.90, -0.02), v(-0.17, 0.08, 0), v(0.17, 0.08, 0))

## Đặt một đòn của Strikes lên tư thế. contact ở hệ THẾ GIỚI.
static func strike(p: Dictionary, style: String, t: float, contact: Vector3, place: Transform3D) -> float:
	if t < 0.0 or t > 0.72:
		return 0.0
	var k := Strikes.apply(p, style, t, 0.26, 0.09, 0.34, place.affine_inverse() * contact)
	p.chest = (p.hip as Vector3).lerp(p.head, 0.65)
	return k

static func sm(x: float) -> float:
	return RigPose.smooth(x)

## Lên rồi xuống 0..1..0 theo chu kỳ.
static func wave(t: float, period: float) -> float:
	return 0.5 - 0.5 * cos(t / period * TAU)

## Nội suy qua các mốc [[thời điểm, giá trị]] của tư thế đơn.
static func keyed(keys: Array, t: float) -> Dictionary:
	for i in keys.size() - 1:
		if t < keys[i + 1][0]:
			return RigPose.mix(keys[i][1], keys[i + 1][1], sm((t - keys[i][0]) / (keys[i + 1][0] - keys[i][0])))
	return keys.back()[1].duplicate()

static func _resolve(pair: Array) -> Array:
	var a: Dictionary = pair[0].duplicate()
	var b: Dictionary = pair[1].duplicate()
	RigPose.resolve(a, b)
	RigPose.resolve(b, a)
	return [a, b]

## Nội suy giữa các cặp tư thế địa chiến: [[thời điểm, [trên, dưới]]].
static func keyed_pair(keys: Array, t: float) -> Array:
	for i in keys.size() - 1:
		if t < keys[i + 1][0]:
			var w := sm((t - keys[i][0]) / (keys[i + 1][0] - keys[i][0]))
			var x := _resolve(keys[i][1])
			var y := _resolve(keys[i + 1][1])
			return [RigPose.mix(x[0], y[0], w), RigPose.mix(x[1], y[1], w)]
	return _resolve(keys.back()[1])

static func sample(id: String, t: float) -> Dictionary:
	match id:
		"bag", "kick_bag":
			return _bag(id == "kick_bag", t)
		"mitts", "kick_pads":
			return _pads(id == "kick_pads", t)
		"combo", "kb_combo":
			return _combo(id == "kb_combo", t)
		"slip", "guard", "check_counter":
			return _exchange(id, t)
		"footwork":
			return _footwork(t)
		"knee_elbow":
			return _knee_elbow(t)
		"pummel", "clinch":
			return _clinch(id == "clinch", t)
		"single_leg", "double_leg", "sprawl", "td_defense":
			return _takedown(id, t)
		"submit", "escape", "transition", "guard_pos", "mount", "side_control", "ground_control":
			return _ground(id, t)
		"weights", "squat", "pushup", "pullup", "running", "burpee", "rope", "sprint", "stretch", "balance":
			return _conditioning(id, t)
	return _scene(id, t)

# ---------- Đánh đứng ----------

const COACH := Color(0.12, 0.12, 0.14)

static func _out(a: Dictionary, ta: Transform3D, cue: String, cam := [v(2.5, 1.55, 0.7), v(0, 1.0, 0)]) -> Dictionary:
	return {"a": [a, ta], "props": {}, "cue": cue, "cam": cam}

static func _bag(kicks: bool, t: float) -> Dictionary:
	var seq := ["jab", "cross", "hook", "body_kick", "cross", "low_kick"] if kicks else ["jab", "jab", "cross", "hook", "cross", "right_hook"]
	var i := int(t / 0.78) % seq.size()
	var u := fmod(t, 0.78)
	var style: String = seq[i]
	var ta := at(0, 0.42)
	var p := guard(t)
	var height := {"body_kick": 1.0, "low_kick": 0.62}.get(style, 1.45) as float
	strike(p, style, u, v(0, height, -0.20), ta)
	var out := _out(p, ta, {"jab": "Jab", "cross": "Cross", "hook": "Hook trái", "right_hook": "Hook phải", "body_kick": "Đá tạt sườn", "low_kick": "Đá thấp"}[style])
	var swing := sin(clampf((u - 0.28) / 0.45, 0.0, 1.0) * PI) * (0.14 if style.ends_with("kick") else 0.08)
	out.props = {"bag": Transform3D(Basis(Vector3.RIGHT, swing), v(0, 2.6, -0.42))}
	return out

static func _pads(kicks: bool, t: float) -> Dictionary:
	var seq := ["body_kick", "low_kick", "body_kick", "head_kick"] if kicks else ["jab", "cross", "hook", "cross"]
	var period := 1.15 if kicks else 0.9
	var i := int(t / period) % seq.size()
	var u := fmod(t, period)
	var style: String = seq[i]
	var ta := at(0, 0.56)
	var tb := at(0, -0.56, PI)
	var targets := {"jab": v(-0.08, 1.52, -0.12), "cross": v(0.08, 1.52, -0.12), "hook": v(0.02, 1.50, -0.14),
		"body_kick": v(0.10, 1.10, -0.10), "low_kick": v(0.10, 0.70, -0.18), "head_kick": v(0.14, 1.55, -0.10)}
	var target: Vector3 = targets[style]
	var p := guard(t)
	var k := strike(p, style, u, target, ta)
	var c := guard(t, 1.7)
	var ready := sm(u / 0.2) * (1.0 - sm((u - 0.6) / 0.25))
	var inv := tb.affine_inverse()
	var push := v(0, 0, -0.07) * maxf(0.0, k - 0.7) / 0.3
	if kicks:
		# Hai đích Thái xếp chồng, đưa ra đúng tầm đá.
		c.lhand = (c.lhand as Vector3).lerp(inv * (target + push + v(0, 0.08, -0.06)), ready)
		c.rhand = (c.rhand as Vector3).lerp(inv * (target + push + v(0, -0.08, -0.06)), ready)
		c.hip.y -= 0.08 * ready
		c.head.y -= 0.08 * ready
		knees(c)
	else:
		var hand := "rhand" if style == "cross" else "lhand"
		c[hand] = (c[hand] as Vector3).lerp(inv * (target + push + v(0, 0, -0.05)), ready)
	var out := _out(p, ta, "HLV: " + {"jab": "“Jab!”", "cross": "“Cross!”", "hook": "“Hook!”", "body_kick": "“Đá sườn!”", "low_kick": "“Đá thấp!”", "head_kick": "“Đá cao!”"}[style])
	out.b = [c, tb]
	var lh: Vector3 = tb * (c.lhand as Vector3)
	var rh: Vector3 = tb * (c.rhand as Vector3)
	out.props = {("thai_l" if kicks else "mitt_l"): at(lh.x, lh.z, 0, lh.y), ("thai_r" if kicks else "mitt_r"): at(rh.x, rh.z, 0, rh.y)}
	return out

static func _combo(kicks: bool, t: float) -> Dictionary:
	var seq: Array = [[0.0, "jab"], [0.35, "cross"], [0.75, "hook"], [1.25, "body_kick" if kicks else "uppercut"], [2.0 if kicks else 1.7, "cross"]]
	var u := fmod(t, 3.2)
	var p := guard(t)
	var cue := "Giữ thế thủ"
	for s in seq:
		if u >= s[0] and u < s[0] + 0.69:
			# Các đòn gối nhau được cộng dồn lên cùng một tư thế nên không bị giật.
			var y := 1.05 if s[1] == "body_kick" else 1.55
			strike(p, s[1], u - s[0], v(0, y, -0.45), at(0, 0.3))
			cue = {"jab": "Jab", "cross": "Cross", "hook": "Hook", "uppercut": "Uppercut", "body_kick": "Đá sườn"}[s[1]]
	return _out(p, at(0, 0.3), cue)

static func _exchange(id: String, t: float) -> Dictionary:
	var seq := ["low_kick", "body_kick"] if id == "check_counter" else ["jab", "cross", "hook"]
	var period := 1.7
	var i := int(t / period) % seq.size()
	var u := fmod(t, period)
	var style: String = seq[i]
	var ta := at(0, 0.55)
	var tb := at(0, -0.55, PI)
	var c := guard(t, 1.7)
	var p := guard(t)
	var slip := sin(clampf((u - 0.12) / 0.45, 0.0, 1.0) * PI)
	var cue := "Đối thủ ra đòn"
	if id == "slip":
		strike(c, style, u, v(0.02, 1.58, 0.40), tb)
		var side := 1.0 if style == "jab" else -1.0
		p.head += v(side * 0.30, -0.20, 0) * slip
		p.hip += v(side * 0.08, -0.12, 0) * slip
		p.lhand += v(side * 0.24, -0.16, 0) * slip
		p.rhand += v(side * 0.24, -0.16, 0) * slip
		knees(p)
		cue = "Né đầu"
	elif id == "guard":
		strike(c, style, u, v(0, 1.55, 0.30), tb)
		p.lhand = (p.lhand as Vector3).lerp((p.head as Vector3) + v(-0.09, 0.02, -0.17), slip)
		p.rhand = (p.rhand as Vector3).lerp((p.head as Vector3) + v(0.11, 0.0, -0.14), slip)
		p.head.y -= 0.07 * slip
		cue = "Đỡ cao"
	else:
		strike(c, style, u, v(-0.10, 0.60 if style == "low_kick" else 1.05, 0.45), tb)
		p.lfoot += v(-0.04, 0.34, -0.06) * slip
		p.lknee = (p.lknee as Vector3).lerp(v(-0.22, 0.80, -0.55), slip)
		p.lhand = (p.lhand as Vector3).lerp((p.head as Vector3) + v(-0.10, -0.05, -0.16), slip)
		cue = "Nhấc ống chân chặn"
	var counter := "cross" if i % 2 == 0 else "hook"
	if id != "guard" and u > 0.68:
		p = guard(t)
		strike(p, counter, u - 0.68, v(0, 1.55, -0.45), ta)
		cue = "Phản đòn!"
	var out := _out(p, ta, cue)
	out.b = [c, tb]
	return out

static func _footwork(t: float) -> Dictionary:
	var path := func(s: float) -> Vector3: return v(sin(s * 1.3) * 0.8, 0, sin(s * 2.6) * 0.35 + 0.1)
	var here: Vector3 = path.call(t)
	var p := guard(t)
	# Bước đệm kiểu boxing: chân phía đi tới nhấc trước, chân kia theo sau.
	for i in 2:
		var key: String = ["lfoot", "rfoot"][i]
		var beat := t * 2.4 - 0.5 * i
		var n := floorf(beat)
		var u := clampf((beat - n) * 2.0, 0.0, 1.0)
		var from: Vector3 = path.call((n + 0.5 * i) / 2.4)
		var to: Vector3 = path.call((n + 1.0 + 0.5 * i) / 2.4)
		p[key] += from.lerp(to, sm(u)) - here + v(0, sin(u * PI) * 0.06, 0)
	knees(p)
	var out := _out(p, at(here.x, here.z), "Di chuyển quanh cọc", [v(0.4, 2.2, 3.0), v(0, 0.8, 0)])
	out.props = {"cones": at(0, 0)}
	return out

static func _knee_elbow(t: float) -> Dictionary:
	var u := fmod(t, 1.1)
	var knee := int(t / 1.1) % 2 == 0
	var p := guard(t)
	var k := sin(clampf((u - 0.1) / 0.7, 0.0, 1.0) * PI)
	if knee:
		p.lhand = (p.lhand as Vector3).lerp(v(-0.10, 1.55, -0.55), sm(u / 0.2))
		p.rhand = (p.rhand as Vector3).lerp(v(0.10, 1.55, -0.55), sm(u / 0.2))
		p.hip += v(0, 0.04, -0.14) * k
		p.head += v(0, 0, 0.10) * k
		p.rfoot = (p.rfoot as Vector3).lerp(v(0.14, 0.52, -0.02), k)
		knees(p)
		p.rknee = (p.rknee as Vector3).lerp(v(0.06, 1.30, -0.75), k)
	else:
		p.twist = lerpf(-0.26, 0.85, k)
		p.hip_twist = lerpf(-0.34, 0.45, k)
		p.rhand = (p.rhand as Vector3).lerp(v(-0.14, 1.52, -0.22), k)
		p.relbow = (p.relbow as Vector3).lerp(v(0.5, 0.15, -1.0), k)
		p.head += v(-0.04, -0.02, -0.10) * k
		p.hip += v(0, -0.02, -0.08) * k
	p.chest = (p.hip as Vector3).lerp(p.head, 0.65)
	var out := _out(p, at(0, 0.22), "Gối phải" if knee else "Chỏ ngang")
	out.props = {"bag": Transform3D(Basis(Vector3.RIGHT, k * 0.07), v(0, 2.6, -0.44))}
	return out

# ---------- Vật ----------

static func _facing(a: Dictionary, az: float, b: Dictionary, bz: float) -> Array:
	return [RigPose.to_world(a, at(0, az)), RigPose.to_world(b, at(0, bz, PI))]

static func _clinch_pair(knees_drill: bool, t: float) -> Array:
	var cycle := sin(t * 2.1)
	var pair := []
	for side in 2:
		var p := _make(v(-0.14, 1.55, -0.13), v(0, 0.86, 0.14), v(-0.2, 1.3, -0.5), v(0.2, 1.3, -0.5), v(-0.22, 0.08, -0.08), v(0.25, 0.08, 0.34))
		var drive := sin(t * 1.35) * 0.07 * (1.0 if side == 0 else -1.0)
		p.hip.z += drive
		p.head.z += drive
		pair.append(RigPose.to_world(p, at(0, 0.36 if side == 0 else -0.36, 0.0 if side == 0 else PI)))
	for side in 2:
		var p: Dictionary = pair[side]
		var q: Dictionary = pair[1 - side]
		var sign_ := 1.0 if side == 0 else -1.0
		for hand in ["lhand", "rhand"]:
			var sx := (-1.0 if hand == "lhand" else 1.0) * sign_
			var under := sm(cycle * sign_ * (1.0 if hand == "rhand" else -1.0) + 0.5)
			var low: Vector3 = (q.hip as Vector3).lerp(q.head, 0.55) + v(sx * 0.16, -0.04, -0.13 * sign_)
			var high: Vector3 = (q.head as Vector3) + v(sx * 0.11, -0.13, -0.08 * sign_)
			p[hand] = high if knees_drill and side == 0 else high.lerp(low, under) + v(sx * 0.10 * sin(under * PI), 0, 0)
			p["lelbow" if hand == "lhand" else "relbow"] = v(sx, lerpf(0.1, -0.9, under), 0.2 * sign_)
	if knees_drill:
		var k := sin(clampf(fmod(t, 1.2) / 0.7, 0.0, 1.0) * PI)
		var foot := "lfoot" if int(t / 1.2) % 2 == 0 else "rfoot"
		var knee := "lknee" if foot == "lfoot" else "rknee"
		var p: Dictionary = pair[0]
		p[foot] = (p[foot] as Vector3).lerp(v(0.14 if foot == "rfoot" else -0.14, 0.45, 0.30), k)
		p[knee] = (p[knee] as Vector3).lerp(v(0.0, 1.20, -0.35), k)
		p.hip += v(0, 0.04, -0.10) * k
	return pair

static func _clinch(knees_drill: bool, t: float) -> Dictionary:
	var pair := _clinch_pair(knees_drill, t)
	var out := _out(pair[0], at(0, 0), "Ghì cổ, lên gối" if knees_drill else "Giành underhook")
	out.b = [pair[1], at(0, 0)]
	return out

static func _takedown(id: String, t: float) -> Dictionary:
	var u := fmod(t, 3.6)
	var single := id == "single_leg"
	var start := _facing(guard(t), 0.72, guard(t, 1.7), -0.72)
	var keys := []
	var cue := ""
	# Trong GroundLibrary, shot/lift: [người lao vào ở +Z, người đứng ở -Z]; sprawl: [người lao, người chống].
	if id == "single_leg" or id == "double_leg":
		keys = [[0.0, start], [0.4, start], [1.0, GroundLibrary.shot(single)], [1.7, GroundLibrary.lift(single)], [2.4, GroundLibrary.side()], [3.0, GroundLibrary.side()], [3.6, start]]
		cue = "Hạ trọng tâm, áp sát" if u < 1.0 else ("Ôm một chân, quật" if single else "Ôm hai chân, nhấc và quật") if u < 2.4 else "Giữ Side Control"
	else:
		var sp := GroundLibrary.sprawl()
		var end: Array = sp if id == "sprawl" else [sp[0], RigPose.mix(sp[1], start[1], 0.45)]
		keys = [[0.0, start], [0.5, start], [1.0, GroundLibrary.shot(false)], [1.4, sp], [2.4, end], [3.6, start]]
		cue = "Đối thủ lao vào" if u < 1.0 else "Đá chân ra sau, đè hông" if u < 2.4 else "Trở lại thế thủ"
	var pair := keyed_pair(keys, u)
	# a luôn là võ sĩ của người chơi.
	var me := 0 if id == "single_leg" or id == "double_leg" else 1
	var out := _out(pair[me], at(0, 0), cue, [v(2.8, 1.5, 0.4), v(0, 0.7, -0.1)])
	out.b = [pair[1 - me], at(0, 0)]
	return out

static func _ground(id: String, t: float) -> Dictionary:
	var g := GroundLibrary
	var keys := []
	var cue := ""
	var me := 0
	var u := 0.0
	match id:
		"submit":
			u = fmod(t, 9.0)
			keys = [[0.0, g.side()], [0.9, g.armbar(0.0)], [2.4, g.armbar(1.0)], [3.0, g.armbar(1.0)], [3.9, g.back()], [5.4, g.rear_naked(1.0)], [6.0, g.rear_naked(1.0)], [6.9, g.side()], [8.2, g.kimura(1.0)], [9.0, g.side()]]
			cue = "Armbar" if u < 3.5 else "Rear Naked Choke" if u < 6.5 else "Kimura"
		"escape":
			# Võ sĩ luôn ở vai người bị khống chế.
			u = fmod(t, 7.6)
			keys = [[0.0, g.armbar(0.9)], [1.4, g.armbar(0.2)], [2.4, g.side()], [3.4, g.shrimp()], [4.4, g.guard(0.0)], [5.2, g.mount()], [6.0, g.bridge()], [6.8, g.side()], [7.6, g.armbar(0.9)]]
			me = 1
			cue = "Gỡ Armbar: giấu khuỷu" if u < 2.4 else "Shrimp, lấy lại Guard" if u < 4.8 else "Bắc cầu thoát Mount"
		"transition":
			u = fmod(t, 8.0)
			keys = [[0.0, g.guard(0.0)], [1.0, g.guard(1.0)], [2.0, g.half()], [3.2, g.side()], [4.4, g.mount()], [5.4, g.turtle()], [6.4, g.back()], [7.2, g.back()], [8.0, g.guard(0.0)]]
			cue = "Guard" if u < 1.5 else "Half Guard" if u < 2.7 else "Side Control" if u < 3.9 else "Mount" if u < 5.0 else "Back Control"
		"guard_pos":
			u = fmod(t, 4.0)
			keys = [[0.0, g.guard(0.0)], [1.2, g.guard(0.0)], [2.0, g.guard(1.0)], [3.0, g.guard(1.0)], [4.0, g.guard(0.0)]]
			me = 1
			cue = "Closed Guard: kéo tư thế" if u < 1.6 else "Open Guard: chân giữ khoảng cách"
		"mount":
			u = fmod(t, 4.2)
			var posted := g.mount()
			posted[0].lhand = v(-0.46, 0.07, -0.66)
			posted[0].rhand = v(0.46, 0.07, -0.66)
			keys = [[0.0, g.mount()], [1.4, g.mount()], [2.1, g.bridge()], [2.7, posted], [4.2, g.mount()]]
			cue = "Giữ Mount" if u < 1.5 else "Chống tay, giữ thăng bằng khi bị bắc cầu"
		"side_control":
			u = fmod(t, 4.2)
			keys = [[0.0, g.side()], [1.4, g.side()], [2.2, g.shrimp()], [3.2, g.side()], [4.2, g.side()]]
			cue = "Đè ngực giữ Side Control" if u < 1.5 else "Bạn tập shrimp, áp lại hông"
		_:
			u = fmod(t, 7.0)
			keys = [[0.0, g.side()], [1.2, g.mount()], [2.4, g.mount()], [3.2, g.bridge()], [4.0, g.mount()], [5.0, g.turtle()], [5.8, g.back()], [7.0, g.side()]]
			cue = "Chuyển Side Control → Mount → Back"
	var pair := keyed_pair(keys, u)
	var out := _out(pair[me], at(0, 0), cue, [v(2.2, 1.7, 0.9), v(0.1, 0.35, -0.15)])
	out.b = [pair[1 - me], at(0, 0)]
	return out

# ---------- Thể lực ----------

static func _plank(depth: float) -> Dictionary:
	var p := _make(v(0, 0.56 - 0.30 * depth, -0.62), v(0, 0.40 - 0.20 * depth, 0.06), v(-0.26, 0.07, -0.48), v(0.26, 0.07, -0.48), v(-0.14, 0.10, 0.86), v(0.14, 0.10, 0.86), Vector3.DOWN)
	p.lknee = v(-0.14, 0.12, 0.45)
	p.rknee = v(0.14, 0.12, 0.45)
	p.lelbow = v(-0.6, 0.2, 1.0)
	p.relbow = v(0.6, 0.2, 1.0)
	return p

static func _squat_pose(d: float) -> Dictionary:
	var p := _make(v(0, 1.62 - 0.52 * d, -0.02 - 0.18 * d), v(0, 0.92 - 0.47 * d, 0.02 + 0.22 * d), v(-0.30, 1.0, -0.1), v(0.30, 1.0, -0.1), v(-0.24, 0.08, 0), v(0.24, 0.08, 0))
	p.lknee = v(-0.34, 0.55, -0.45)
	p.rknee = v(0.34, 0.55, -0.45)
	return p

static func _conditioning(id: String, t: float) -> Dictionary:
	var p := stand(t)
	var place := at(0, 0)
	var props := {}
	var cue := ""
	var cam := [v(2.6, 1.4, 1.0), v(0, 1.0, 0)]
	match id:
		"weights":
			# Deadlift rồi đẩy qua đầu.
			var u := fmod(t, 4.0)
			var low := _squat_pose(0.75)
			low.head = v(0, 1.0, -0.42)
			low.lhand = v(-0.34, 0.30, -0.34)
			low.rhand = v(0.34, 0.30, -0.34)
			var mid := stand()
			mid.lhand = v(-0.34, 0.88, -0.14)
			mid.rhand = v(0.34, 0.88, -0.14)
			var rack := mid.duplicate()
			rack.lhand = v(-0.32, 1.45, -0.20)
			rack.rhand = v(0.32, 1.45, -0.20)
			var top := mid.duplicate()
			top.lhand = v(-0.34, 2.06, -0.04)
			top.rhand = v(0.34, 2.06, -0.04)
			p = keyed([[0.0, low], [1.1, mid], [1.7, rack], [2.4, top], [2.9, rack], [3.4, mid], [4.0, low]], u)
			var bar: Vector3 = (p.lhand as Vector3).lerp(p.rhand, 0.5)
			props = {"barbell": at(bar.x, bar.z, 0, bar.y)}
			cue = "Kéo tạ (deadlift)" if u < 1.4 else "Đẩy qua đầu" if u < 2.8 else "Hạ tạ"
		"squat":
			var d := wave(t, 2.4)
			p = _squat_pose(d)
			var neck: Vector3 = (p.hip as Vector3).lerp(p.head, 0.78)
			p.lhand = neck + v(-0.42, -0.02, 0.06)
			p.rhand = neck + v(0.42, -0.02, 0.06)
			props = {"barbell": at(0, neck.z + 0.10, 0, neck.y + 0.02)}
			cue = "Squat"
		"pushup":
			p = _plank(wave(t, 1.6))
			cue = "Chống đẩy"
			cam = [v(2.3, 0.9, 0.3), v(0, 0.3, 0.1)]
		"pullup":
			var k := wave(t, 2.2)
			var y := lerpf(1.50, 1.98, k)
			p = _make(v(0, y + 0.02, 0.08), v(0, y - 0.72, 0.10), v(-0.34, 2.14, 0), v(0.34, 2.14, 0), v(-0.12, y - 1.36, 0.42), v(0.12, y - 1.36, 0.42))
			p.lelbow = v(-1.0, -0.8, 0.1)
			p.relbow = v(1.0, -0.8, 0.1)
			props = {"pullbar": at(0, 0, 0, 2.16)}
			cue = "Kéo xà"
			cam = [v(2.4, 1.6, 2.0), v(0, 1.3, 0)]
		"running", "sprint":
			var fast := id == "sprint"
			var rate := 12.5 if fast else 8.5
			var s := sin(t * rate)
			var c := cos(t * rate)
			var lean := 0.26 if fast else 0.10
			p = _make(v(0, 1.62 + 0.04 * absf(c), -lean), v(0, 0.90 + 0.03 * absf(c), 0), v(-0.24, 1.15 + 0.14 * s, -0.10 - 0.30 * s), v(0.24, 1.15 - 0.14 * s, -0.10 + 0.30 * s),
				v(-0.11, 0.10 + 0.34 * maxf(0.0, c), 0.45 * s), v(0.11, 0.10 + 0.34 * maxf(0.0, -c), -0.45 * s))
			if fast:
				place = at(sin(t * 1.4) * 1.2, 0, -PI / 2.0 * clampf(cos(t * 1.4) * 4.0, -1.0, 1.0))
				props = {"cones": at(0, 0)}
				cue = "Chạy con thoi"
				cam = [v(0.2, 1.5, 3.6), v(0, 0.9, 0)]
			else:
				place = at(0, 0, 0, 0.14)
				props = {"treadmill": at(0, 0)}
				cue = "Chạy bộ"
		"burpee":
			var crouch := _squat_pose(1.0)
			crouch.lhand = v(-0.24, 0.10, -0.40)
			crouch.rhand = v(0.24, 0.10, -0.40)
			crouch.head = v(0, 0.85, -0.40)
			var jump := stand()
			for key in ["head", "hip", "chest", "lfoot", "rfoot", "lknee", "rknee"]:
				jump[key] += v(0, 0.26, 0)
			jump.lhand = v(-0.20, 2.35, -0.05)
			jump.rhand = v(0.20, 2.35, -0.05)
			p = keyed([[0.0, stand()], [0.4, crouch], [0.8, _plank(0.1)], [1.3, _plank(0.9)], [1.7, _plank(0.1)], [2.0, crouch], [2.35, jump], [2.8, stand()]], fmod(t, 2.8))
			cue = "Burpee"
		"rope":
			var hop := pow(absf(sin(t * 6.5)), 2.0) * 0.09
			p = _make(v(0, 1.64 + hop, -0.02), v(0, 0.91 + hop, 0), v(-0.40, 0.95 + hop, -0.10), v(0.40, 0.95 + hop, -0.10), v(-0.10, 0.08 + hop, 0), v(0.10, 0.08 + hop, 0))
			props = {"rope": Transform3D(Basis(Vector3.RIGHT, t * 6.5 + PI), v(0, 0.98 + hop, -0.08))}
			cue = "Nhảy dây"
		"stretch":
			var k := wave(t, 5.0)
			var sit := _make(v(0, 0.86 - 0.30 * k, 0.0 - 0.45 * k), v(0, 0.16, 0.08), v(-0.45, 0.25, -0.45 - 0.2 * k), v(0.45, 0.25, -0.45 - 0.2 * k), v(-0.72, 0.08, -0.45), v(0.72, 0.08, -0.45))
			sit.lknee = v(-0.40, 0.40, -0.20)
			sit.rknee = v(0.40, 0.40, -0.20)
			p = sit
			cue = "Giãn cơ hông và lưng"
			cam = [v(1.6, 1.3, -2.2), v(0, 0.45, 0)]
		"balance":
			var k := wave(t, 4.0)
			p = stand(t)
			p.hip.x -= 0.09
			p.head.x -= 0.07 + 0.015 * sin(t * 7.0)
			p.lfoot.x = -0.06
			p.rfoot = v(0.14, 0.25 + 0.65 * k, -0.20 - 0.45 * k)
			p.lhand = v(-0.70, 1.35, 0)
			p.rhand = v(0.70, 1.35, 0)
			knees(p)
			p.rknee = v(0.16, 0.80 + 0.35 * k, -0.75)
			cue = "Giữ một chân"
	p.chest = (p.hip as Vector3).lerp(p.head, 0.65)
	var out := _out(p, place, cue, cam)
	out.props = props
	return out

# ---------- Tinh thần, cân ký, đối mặt, hồi phục ----------

static func _sit(t: float, height := 0.50) -> Dictionary:
	var b := sin(t * 1.8) * 0.008
	var p := _make(v(0, height + 0.70 + b, -0.10), v(0, height + 0.06, 0.04), v(-0.20, height + 0.12, -0.30), v(0.20, height + 0.12, -0.30), v(-0.22, 0.08, -0.42), v(0.22, 0.08, -0.42))
	p.lknee = v(-0.26, height + 0.10, -0.60)
	p.rknee = v(0.26, height + 0.10, -0.60)
	return p

static func _walk(t: float) -> Dictionary:
	var s := sin(t * 6.0)
	var c := cos(t * 6.0)
	var p := _make(v(0, 1.66 + 0.02 * absf(c), -0.02), v(0, 0.91 + 0.015 * absf(c), 0), v(-0.30, 0.92, 0.22 * s), v(0.30, 0.92, -0.22 * s),
		v(-0.13, 0.08 + 0.12 * maxf(0.0, c), 0.28 * s), v(0.13, 0.08 + 0.12 * maxf(0.0, -c), -0.28 * s))
	return p

static func _flex() -> Dictionary:
	var p := stand()
	p.lhand = v(-0.36, 1.82, -0.02)
	p.rhand = v(0.36, 1.82, -0.02)
	p.lelbow = v(-1.0, -0.15, 0)
	p.relbow = v(1.0, -0.15, 0)
	return p

const SCALE_TOP := 0.14

## a: võ sĩ; b: HLV (hoặc đối thủ khi đối mặt).
static func _scene(id: String, t: float) -> Dictionary:
	var coach_at := at(-1.05, -0.45, -PI * 0.65)
	var out := {}
	match id:
		"coach_talk":
			var c := stand(t)
			var g := maxf(0.0, sin(t * 1.6))
			c.rhand = (c.rhand as Vector3).lerp(v(0.24, 1.35, -0.45), g)
			c.lhand = (c.lhand as Vector3).lerp(v(-0.24, 1.25, -0.35), maxf(0.0, sin(t * 1.1 + 2.0)))
			var p := _sit(t)
			p.head.y += sin(t * 3.2) * 0.02 * (1.0 - g)
			out = _out(p, at(0, 0.35), "HLV trao đổi, võ sĩ lắng nghe", [v(2.4, 1.4, 0.2), v(0, 0.95, -0.1)])
			out.b = [c, at(0, -0.65, PI)]
			out.props = {"bench": at(0, 0.45)}
		"analysis":
			var c := stand(t)
			c.rhand = v(0.20 + sin(t * 1.4) * 0.22, 1.50 + cos(t * 2.1) * 0.12, -0.55)
			var p := stand(t)
			p.lhand = v(0.08, 1.24, -0.18)
			p.rhand = v(-0.02, 1.50, -0.20) if fmod(t, 6.0) < 3.0 else v(-0.08, 1.20, -0.20)
			out = _out(p, at(0.55, 0.55, 0.25), "Xem sơ đồ, bàn phương án", [v(1.4, 1.7, 2.8), v(-0.1, 1.2, -0.4)])
			out.b = [c, at(-0.55, -0.45, -0.3)]
			out.props = {"board": at(-0.15, -1.15)}
		"meditate":
			var b := sin(t * 1.2)
			var p := _make(v(0, 0.90 + 0.02 * b, 0), v(0, 0.17, 0.04), v(-0.34, 0.30, -0.26), v(0.34, 0.30, -0.26), v(0.14, 0.09, -0.30), v(-0.14, 0.13, -0.34))
			p.lknee = v(-0.56, 0.14, -0.20)
			p.rknee = v(0.56, 0.14, -0.20)
			out = _out(p, at(0, 0), "Hít vào…" if cos(t * 1.2) > 0.0 else "Thở ra…", [v(1.0, 1.1, -2.1), v(0, 0.55, 0)])
		"mental_prep":
			var u := fmod(t, 7.0)
			var bowed := _sit(t)
			bowed.head = v(0, 0.98, -0.34)
			bowed.lhand = v(-0.05, 0.80, -0.48)
			bowed.rhand = v(0.05, 0.80, -0.48)
			var ready := guard(t)
			var p := keyed([[0.0, bowed], [2.5, bowed], [3.3, stand()], [4.2, ready], [6.0, ready], [7.0, bowed]], u)
			if u > 4.4 and u < 6.0:
				strike(p, "jab" if u < 5.2 else "cross", fmod(u - 4.4, 0.8), v(0, 1.55, -0.5), at(0, 0))
			out = _out(p, at(0, 0), "Hình dung trận đấu" if u < 2.5 else "Đứng dậy, vào trạng thái thi đấu")
			out.props = {"bench": at(0, 0.10)} if u < 2.8 else {}
		"scale_check", "weigh_official", "weigh_fail":
			var official := id != "scale_check"
			var walk_end := 3.0 if official else 1.6
			var from := 2.6 if official else 1.2
			var p := _walk(t)
			var z := lerpf(from, 0.42, clampf(t / walk_end, 0.0, 1.0))
			var y := 0.0
			var cue := "Võ sĩ bước vào khu vực cân" if official else "Đi tới bàn cân"
			if t >= walk_end:
				var u := clampf((t - walk_end) / 1.0, 0.0, 1.0)
				z = lerpf(0.42, 0.0, sm(u))
				y = SCALE_TOP * sm(u * 1.6)
				p = stand(t)
				p.rfoot.y += sin(clampf(u * 2.0, 0.0, 1.0) * PI) * 0.16
				knees(p)
				cue = "Bước lên bàn cân"
				if u >= 1.0:
					p = keyed([[0.0, stand()], [0.5, stand()], [1.2, _flex()], [2.6, _flex()], [3.3, stand()]], t - walk_end - 1.0) if official else stand(t)
					cue = "Trên bàn cân"
					if id == "weigh_fail":
						# Trượt cân: cúi đầu, không ăn mừng.
						var down := stand()
						down.head = v(0, 1.54, -0.20)
						down.lhand = v(-0.10, 1.00, -0.20)
						down.rhand = v(0.10, 1.00, -0.20)
						p = keyed([[0.0, stand()], [0.4, stand()], [1.4, down]], t - walk_end - 1.0)
			var cam := [v(1.7, 1.55, -2.6), v(0, 1.05, 0)]
			if official and t < walk_end:
				cam = [v(2.8, 1.9, -1.6), v(0, 1.0, 1.0)]
			out = _out(p, at(0, z, 0, y), cue, cam)
			var c := stand(t + 1.0)
			c.lhand = v(-0.10, 1.20, -0.28)
			c.rhand = v(0.10, 1.22, -0.30)
			out.b = [c, at(-1.0, -0.1, -PI * 0.62)]
			out.props = {"scale": at(0, 0)}
		"faceoff":
			var u := clampf(t / 3.2, 0.0, 1.0)
			var z := lerpf(2.2, 0.36, sm(u))
			var pose := func(phase: float) -> Dictionary:
				if u < 1.0:
					return _walk(t + phase)
				var k := sm((t - 3.2) / 0.8)
				var stare := guard(t, phase)
				stare.head = v(0, 1.62, -0.16)
				stare.lhand = v(-0.16, 1.30, -0.22)
				stare.rhand = v(0.16, 1.28, -0.20)
				return RigPose.mix(stand(t + phase), stare, k)
			var shot := int(t / 2.6) % 4
			var cam: Array = [[v(3.4, 1.6, 0), v(0, 1.0, 0)], [v(3.4, 1.6, 0), v(0, 1.0, 0)], [v(1.35, 1.72, 0.85), v(0, 1.55, -0.15)], [v(1.5, 1.55, 0.05), v(0, 1.48, 0)]][shot]
			if shot == 0:
				cam = [v(2.0, 2.3, 3.0), v(0, 0.9, 0)]
			out = _out(pose.call(0.0), at(0, z), "Hai võ sĩ tiến vào" if u < 1.0 else "Đối mặt", cam)
			out.b = [pose.call(1.7), at(0, -z, PI)]
		"light_cardio":
			out = _conditioning("running", t * 0.65)
			out.cue = "Chạy nhẹ, HLV theo dõi"
			out.b = [stand(t), at(-1.1, -0.6, -PI * 0.66)]
		"rest":
			var p := _sit(t * 0.7)
			p.head.y -= 0.05
			out = _out(p, at(0, 0.1), "Nghỉ ngơi, hồi phục", [v(1.8, 1.3, -1.9), v(0, 0.8, 0)])
			out.b = [stand(t), coach_at]
			out.props = {"bench": at(0, 0.20)}
		"rehydrate":
			var p := _sit(t)
			var drink := sm(sin(t * 1.2) * 2.0)
			p.rhand = (p.rhand as Vector3).lerp((p.head as Vector3) + v(0.02, -0.08, -0.14), drink)
			p.relbow = v(0.6, -1.0, -0.2)
			var at_ := at(0, 0.1)
			out = _out(p, at_, "Bù nước và ăn nhẹ, đội ngũ theo dõi", [v(1.8, 1.3, -1.9), v(0, 0.8, 0)])
			out.b = [stand(t), coach_at]
			var hand: Vector3 = at_ * (p.rhand as Vector3)
			out.props = {"bench": at(0, 0.20), "bottle": at(hand.x, hand.z, 0, hand.y + 0.06)}
		_:
			out = _out(stand(t), at(0, 0), "")
	return out

static func has(id: String) -> bool:
	return not DrillCatalog.find(id).is_empty() or id in ["scale_check", "weigh_official", "weigh_fail", "faceoff", "light_cardio", "rest", "rehydrate"]
