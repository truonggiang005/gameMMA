extends SceneTree
## Di chuyển đấu đứng: godot --headless -s res://tests/movement_test.gd
## Đo trên FightManager + CombatAnimator thật: thứ tự bước, trượt chân, tầm với, hướng mặt, lồng.
const STEP := 1.0 / 60.0
const DIRS := {"tiến": Vector2(0, 1), "lùi": Vector2(0, -1), "trái": Vector2(-1, 0), "phải": Vector2(1, 0)}
## Chân bước trước (0 trái/trước, 1 phải/sau): chân ở phía hướng đi.
const LEAD := {"tiến": 0, "lùi": 1, "trái": 0, "phải": 1}
var fails := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	fails += 0 if ok else 1

func _setup(red_at: Vector3, blue_at: Vector3, speed := 50.0) -> Array:
	var fs: Array[Fighter] = []
	for i in 2:
		var f := Fighter.new()
		root.add_child(f)
		var d := FighterData.make("F%d" % i, 55, 55, speed, 50, 55, 55)
		f.setup(d, Color.RED)
		fs.append(f)
	var fm := FightManager.new(fs[0], fs[1])
	var anim := CombatAnimator.new()
	root.add_child(anim)
	anim.bind(fm)
	fs[0].position = red_at
	fs[1].position = blue_at
	var yaw := atan2(-(blue_at - red_at).x, -(blue_at - red_at).z)
	fs[0].rotation.y = yaw
	fs[1].rotation.y = yaw + PI
	anim._snap(anim.actors[fs[0]])
	anim._snap(anim.actors[fs[1]])
	for i in 60:
		fm.tick(STEP)
		anim.advance(STEP)
	return [fm, anim, fs[0], fs[1], anim.actors[fs[0]]]

func _free(c: Array) -> void:
	for n in [c[1], c[2], c[3]]:
		n.queue_free()

## Chạy một hướng trong `seconds` giây, trả về số đo.
func _walk(c: Array, input: Vector2, seconds: float, running := false) -> Dictionary:
	var fm: FightManager = c[0]
	var me: Fighter = c[2]
	var a = c[4]
	var m := {"first": -1, "order": [], "slide": 0.0, "short": 0.0, "width": 9.0, "depth": 9.0, "face": 0.0, "radius": 0.0, "lift": 0.0, "hip": [], "hand": [], "moved": 0.0}
	var start := me.position
	var prev := {}
	var last := -1
	var was := -1     # chân đang bước ở khung trước (khung chạm sàn vẫn thuộc cú bước)
	for i in int(seconds / STEP):
		me.move_input = input
		me.running = running
		me.stamina = me.max_stamina()
		fm.tick(STEP)
		c[1].advance(STEP)
		var out: Dictionary = a.out
		var inv := Transform3D(Basis(Vector3.UP, me.rotation.y), me.position).affine_inverse()
		var step: int = a.feet.stepping()
		if step >= 0 and step != last:
			m.order.append(step)
			if m.first < 0:
				m.first = step
		last = step
		var local := []
		for k in 2:
			var key: String = ["lfoot", "rfoot"][k]
			var foot: Vector3 = out[key]
			local.append(inv * foot)
			m.lift = maxf(m.lift, foot.y - 0.08)
			m.radius = maxf(m.radius, Vector2(foot.x, foot.z).length())
			# Chân đang đặt trên sàn ở hai khung liền nhau thì không được dịch ngang.
			if prev.has(k) and foot.y < 0.085 and prev[k].y < 0.085 and step != k and was != k:
				m.slide = maxf(m.slide, Vector2(foot.x - prev[k].x, foot.z - prev[k].z).length())
			prev[k] = foot
			m.short = maxf(m.short, (me.rig.ankles["l" if k == 0 else "r"] as Vector3).distance_to(foot))
		was = step
		m.width = minf(m.width, local[1].x - local[0].x)
		m.depth = minf(m.depth, local[1].z - local[0].z)
		var to := me.opponent.position - me.position
		m.face = maxf(m.face, absf(wrapf(atan2(-to.x, -to.z) - me.rotation.y, -PI, PI)))
		m.hip.append(inv * (out.hip as Vector3))
		m.hand.append(inv * (out.lhand as Vector3))
	m.moved = me.position.distance_to(start)
	return m

static func _range(points: Array) -> float:
	var lo: Vector3 = points[0]
	var hi: Vector3 = points[0]
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	return lo.distance_to(hi)

func _run() -> void:
	var c := _setup(Vector3(0, 0, 1.3), Vector3(0, 0, -1.3))
	var m := _walk(c, Vector2.ZERO, 5.0)
	print("     đứng yên: hông %.3f m, tay %.3f m, gót nhấc %.3f m, trượt %.4f" % [_range(m.hip), _range(m.hand), m.lift, m.slide])
	_check(_range(m.hip) > 0.03 and _range(m.hand) > 0.02 and m.lift > 0.008, "Idle: hông, tay, chân đều có chuyển động")
	_check(m.slide < 0.002 and m.moved == 0.0, "Idle: không trượt, không trôi")
	var guard: Dictionary = c[4].out
	_check(guard.lhand.y > 1.3 and guard.rhand.y > 1.3 and guard.lfoot.z < guard.rfoot.z - 0.2, "Idle: tay thủ cao, chân trước chân sau")
	_free(c)

	for speed in [50.0, 100.0]:
		for running in [false, true]:
			for name_ in DIRS:
				var at_z: float = 3.0 if name_ == "tiến" else 0.8
				c = _setup(Vector3(0, 0, at_z), Vector3(0, 0, at_z - (5.0 if name_ == "tiến" else 2.0)))
				c[2].data.speed = speed
				var seconds := 0.6 if running or speed > 50.0 else 1.0
				m = _walk(c, DIRS[name_], seconds, running)
				var alternate := range(1, m.order.size()).all(func(i): return m.order[i] != m.order[i - 1])
				var tag := "%s%s spd%d" % [name_, " chạy" if running else "", speed]
				print("     %s: đi %.2f m, bước %s, trượt %.4f, hụt chân %.3f, rộng %.2f, sâu %.2f, lệch mặt %.0f°" % [tag, m.moved, str(m.order.slice(0, 6)), m.slide, m.short, m.width, m.depth, rad_to_deg(m.face)])
				_check(m.first == LEAD[name_] and alternate and m.order.size() >= 2, tag + ": đúng thứ tự chân")
				_check(m.slide < 0.002 and m.short < 0.03, tag + ": không trượt, chân với tới sàn")
				_check(m.width > 0.08 and m.depth > 0.08, tag + ": không bắt chéo / chụm chân")
				_check(m.face < 0.35, tag + ": luôn quay mặt về đối thủ")
				# Dừng lại: chân về thế thủ.
				_walk(c, Vector2.ZERO, 0.6)
				_check(c[4].feet.stepping() < 0, tag + ": dừng thì hết bước")
				_free(c)
				await process_frame

	# Dựa lồng: đẩy vào giữa một cạnh và vào góc.
	for ang in [0.0, PI / 8.0]:
		var dir := Vector3(cos(ang), 0, sin(ang))
		c = _setup(dir * 3.6, dir * 1.6)
		var seen := 0.0
		for input in [Vector2(0, -1), Vector2(-1, -0.5), Vector2(1, -0.5)]:
			m = _walk(c, input, 1.2)
			for p in [c[4].out.lfoot, c[4].out.rfoot]:
				for i in 8:
					var n := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
					seen = maxf(seen, n.dot(p))
		_check(Vector2(c[2].position.x, c[2].position.z).length() <= 4.3001 and seen <= 4.46, "lồng: chân không lọt ra ngoài (xa nhất %.2f / 4.53)" % seen)
		_free(c)
	print("Số lỗi: %d" % fails)
	quit(1 if fails else 0)
