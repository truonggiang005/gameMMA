class_name CombatAnimator
extends Node
## Lớp trình diễn chuyển động. CHỈ ĐỌC trạng thái của Combat Engine (FightManager, Fighter,
## Grappling) rồi tạo tư thế cho cả hai võ sĩ. Không ghi bất cứ chỉ số, vị trí hay kết quả nào,
## vì vậy bỏ node này đi thì trận đấu vẫn cho ra đúng kết quả như cũ.
##
## Gọi advance(delta) một lần sau FightManager.tick().

const RELEASE_TIME := 0.2

class Actor:
	var f: Fighter
	var out := {}            # tư thế đang hiển thị (hệ thế giới)
	var feet := Footwork.new()
	var trans := {}          # chuyển tiếp: from, keys, t, dur
	var reactions: Array = []
	var strike := {}         # đòn trong clinch / dưới sàn
	var down_t := -1.0
	var down_from := {}
	var hit_zone := ""       # engine vừa báo đòn này trúng vùng nào
	var hit_blocked := false
	var last_state_time := 0.0
	var last_pos := Vector3.ZERO
	var velocity := Vector3.ZERO
	var prev_state := 0
	var demo := {}           # chỉ dùng cho công cụ xem thử
	var striking: Array = [] # tay/chân đang ra đòn ở khung hình này
	var strikes_thrown := 0
	var punch_hand := ""    # tay đang đấm đứng ở khung trước
	var release := {}       # thu tay khi đòn bị cắt ngang: from (cục bộ), hand, t
	var defense := DefensePose.new()
	var feet_goal: Array = []  # chỗ đặt chân khi đang lao vào vật (rỗng = thế thủ)

var fm: FightManager
var actors := {}
var time := 0.0
## Công cụ xem thử: ép tên đòn khoá (kể cả đòn engine chưa có).
var demo_sub := ""

var _sig := "stand"
var _info := {}
var _ground_yaw := 0.0
var _anchor := Vector3.ZERO
## Bộ điều khiển trạng thái Takedown (Task 16).
var takedown := TakedownDirector.new()
var _flash := {}        # phản ứng cặp đôi ngắn (chống vật, sprawl...)
var _hold := {}         # giữ nguyên thế khi trận dừng vì khoá siết / đấm dưới sàn
var _last_gauge := 0.0
var _tug := 0.0
var _cam_look := Vector3(0, 1, 0)

func bind(p_fm: FightManager) -> void:
	fm = p_fm
	for f: Fighter in [fm.red, fm.blue]:
		var a := Actor.new()
		a.f = f
		a.last_pos = f.position
		actors[f] = a
		f.animated_externally = true
		f.landed.connect(_on_landed)
	fm.grapple.event.connect(_on_grapple_event)
	advance(0.0)

# ---------- Sự kiện từ engine ----------

func _on_landed(attacker: Fighter, m: MoveData, amount: float, zone: String, blocked: bool, counter: bool) -> void:
	var victim: Actor = actors[attacker.opponent]
	var a: Actor = actors[attacker]
	if Strikes.BY_TITLE.has(m.title):
		a.hit_zone = zone
		a.hit_blocked = blocked
	elif m.title != "Takedown":
		a.strikes_thrown += 1
		a.strike = {"t": 0.0, "title": m.title, "zone": zone, "n": a.strikes_thrown}
	var amp := clampf(amount / 14.0, 0.25, 1.3) * (1.25 if counter else 1.0)
	var style: String = Strikes.BY_TITLE.get(m.title, "")
	var delay := 0.0 if style != "" else 0.19
	if m.title == "Takedown":
		delay = 0.55   # engine tính ngay, hình thì đợi lưng chạm sàn
	victim.reactions.append({"t": -delay, "zone": zone, "amp": amp, "style": style, "blocked": blocked, "dur": 0.28 + 0.22 * minf(amp, 1.0)})

func _on_grapple_event(kind: String, actor: Fighter, info: Dictionary) -> void:
	match kind:
		"blocked":
			if info.kind == "shot":
				if takedown.actor != actor:
					takedown.begin_entry(actor, takedown.choose(actor, actor == fm.red))
				takedown.begin_sprawl(actors[actor].out, actors[actor.opponent].out)
				for f in actors:
					actors[f].trans = {}
					actors[f].feet_goal = []
			else:
				if info.kind == "throw":
					takedown.phase = TakedownDirector.Phase.SHRUG
					takedown.t = 0.0
					for f in actors:
						_start_trans(actors[f], [], TakedownDirector.SHRUG_TIME, true)
				_flash = {"t": 0.0, "kind": info.kind, "actor": actor, "dur": TakedownDirector.SHRUG_TIME}
		"submitted":
			_hold = {"t": 0.0, "type": "tap", "info": info, "winner": actor, "loser": actor.opponent}
		"ground_stop":
			_hold = {"t": 0.0, "type": "tko", "info": info, "winner": actor, "loser": actor.opponent}

# ---------- Vòng cập nhật ----------

func advance(delta: float) -> void:
	time += delta
	for f in actors:
		var a: Actor = actors[f]
		if delta > 0.0:
			var moved: Vector3 = a.f.position - a.last_pos
			moved.y = 0.0
			a.velocity = a.velocity.lerp(moved / delta if moved.length() < 0.3 else Vector3.ZERO, 0.35)
		if a.f.position.distance_to(a.last_pos) > 0.6 and fm.grapple.mode == Grappling.Mode.NONE and _sig == "stand":
			_snap(a)   # engine đặt lại vị trí (hiệp mới / sau đếm): cắt cảnh, không trượt
		a.last_pos = a.f.position
		a.striking = []
		for r in a.reactions:
			r.t += delta
		a.reactions = a.reactions.filter(func(r): return r.t < r.dur)
		if not a.strike.is_empty():
			a.strike.t += delta
			if a.strike.t > 0.48:
				a.strike = {}
		if a.f.state == Fighter.State.ATTACK:
			if a.f.state_time < a.last_state_time or a.prev_state != Fighter.State.ATTACK:
				if not a.f.has_hit:
					a.hit_zone = ""
					a.hit_blocked = false
		a.last_state_time = a.f.state_time
		a.prev_state = a.f.state
		if not a.demo.is_empty():
			a.demo.t += delta
	if not _flash.is_empty():
		_flash.t += delta
		if _flash.t >= _flash.dur:
			_flash = {}
	var g := fm.grapple
	if g.mode == Grappling.Mode.SUB:
		_tug = maxf(0.0, _tug - delta * 4.0)
		if absf(g.gauge - _last_gauge) > 2.0:
			_tug = 1.0
		_last_gauge = g.gauge
	if not _hold.is_empty():
		_hold.t += delta

	var info := _scene_info()
	var sig := _signature(info)
	if sig != _sig:
		_change_scene(sig, info)
	_info = info
	_track_takedown(delta)

	var target := {}
	match info.kind:
		"stand":
			for f in actors:
				target[f] = _standing(actors[f], delta)
			_deflect(target)
			_windup_standing(target)
			_takedown_standing(target, delta)
		"clinch":
			target = _clinch(info)
		_:
			target = _ground(info)
	if info.kind != "stand":
		for f in actors:
			RigPose.resolve(target[f], target[f.opponent])
	_apply_flash(target)
	for f in actors:
		_finish_pose(actors[f], target, delta)

func _snap(a: Actor) -> void:
	a.trans = {}
	a.out = {}
	a.down_t = -1.0
	a.feet.reset()
	a.velocity = Vector3.ZERO
	a.reactions.clear()
	a.release = {}
	a.punch_hand = ""
	a.defense.reset()
	a.feet_goal = []
	takedown.reset()

func _scene_info() -> Dictionary:
	var g := fm.grapple
	if not _hold.is_empty():
		var held: Dictionary = _hold.info.duplicate()
		held.kind = "sub" if _hold.type == "tap" else "ground"
		return held
	match g.mode:
		Grappling.Mode.CLINCH:
			return {"kind": "clinch", "top": g.top, "bottom": g.bottom}
		Grappling.Mode.GROUND:
			return {"kind": "ground", "top": g.top, "bottom": g.bottom, "pos": int(g.pos), "anchor": g.anchor, "yaw": g.yaw}
		Grappling.Mode.SUB:
			return {"kind": "sub", "top": g.top, "bottom": g.bottom, "pos": int(g.pos), "anchor": g.anchor, "yaw": g.yaw,
				"actor": g.action.actor, "sub_name": demo_sub if demo_sub != "" else g.sub_name}
	return {"kind": "stand"}

func _signature(i: Dictionary) -> String:
	match i.kind:
		"clinch":
			return "clinch:%d" % i.top.get_instance_id()
		"ground":
			return "ground:%d:%d" % [i.pos, i.top.get_instance_id()]
		"sub":
			return "sub:%s:%d" % [i.sub_name, i.actor.get_instance_id()]
	return "stand"

# ---------- Chuyển cảnh ----------

func _start_trans(a: Actor, keys: Array, dur: float, stepped := false) -> void:
	if a.out.is_empty():
		return
	a.trans = {"from": a.out.duplicate(), "keys": keys, "t": 0.0, "dur": dur, "stepped": stepped}

func _frame(anchor: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(anchor.x, 0.0, anchor.z))

## Đổi một cặp tư thế [trên, dưới] cục bộ sang thế giới, gán cho đúng người.
func _pair_world(pair: Array, frame: Transform3D, top: Fighter, bottom: Fighter) -> Dictionary:
	var out := {top: RigPose.to_world(pair[0], frame), bottom: RigPose.to_world(pair[1], frame)}
	RigPose.resolve(out[top], out[bottom])
	RigPose.resolve(out[bottom], out[top])
	return out

func _change_scene(sig: String, info: Dictionary) -> void:
	var old := _info
	var old_kind: String = old.get("kind", "stand")
	_sig = sig
	if info.kind != "stand":
		for f in actors:
			actors[f].defense.reset()
	_flash = {}
	if fm.phase == FightManager.Phase.REST or fm.phase == FightManager.Phase.COUNT and info.kind == "stand":
		for f in actors:
			if fm.phase == FightManager.Phase.REST:
				_snap(actors[f])
		return
	match info.kind:
		"clinch":
			for f in actors:
				_start_trans(actors[f], [], 0.32)
		"ground", "sub":
			var from_standing := old_kind == "stand" or old_kind == "clinch"
			if from_standing:
				_ground_yaw = info.yaw
				_anchor = info.anchor
				var frame := _frame(_anchor, _ground_yaw)
				var style := TakedownLibrary.BODYLOCK
				if old_kind == "stand":
					style = takedown.style if takedown.actor == info.top else takedown.choose(info.top, info.top == fm.red)
				takedown.begin_entry(info.top, style)
				takedown.phase = TakedownDirector.Phase.FALL
				var keys := []
				for k in TakedownLibrary.fall(style):
					keys.append(_pair_world(k, frame, info.top, info.bottom))
				for f in actors:
					actors[f].feet_goal = []
					_start_trans(actors[f], [keys[0][f], keys[1][f]], TakedownDirector.FALL_TIME, true)
				return
			var keys: Array = []
			var dur := 0.75
			var old_top: Fighter = old.top
			var reversal: bool = info.kind == "ground" and old_kind == "ground" and old_top != info.top
			var frame := _frame(_anchor, _ground_yaw)
			if reversal:
				keys = [GroundLibrary.bridge() if old.pos == 3 else GroundLibrary.rolling(), GroundLibrary.rolling()]
				_ground_yaw += PI
				dur = 0.9
			elif old_kind == "ground" and info.kind == "ground":
				var was: int = old.pos
				var now: int = info.pos
				if now > was:
					if now == 4:
						keys = [GroundLibrary.turtle()]
						dur = 0.9
					else:
						var mid: Array = GroundLibrary.position(was)
						mid[0] = RigPose.mix(mid[0], GroundLibrary.position(now)[0], 0.5)
						mid[0].hip.y += 0.22
						mid[0].head.y += 0.12
						mid[0].rknee.y += 0.26
						keys = [mid]
				else:
					match was:
						4:
							keys = [GroundLibrary.turtle()]
						3:
							keys = [GroundLibrary.bridge(), GroundLibrary.rolling()]
							dur = 0.9
						_:
							keys = [GroundLibrary.shrimp()]
			elif info.kind == "sub":
				dur = 0.6
				var mid: Array = GroundLibrary.submission(info.sub_name, 0.0)
				var base: Array = GroundLibrary.position(old.get("pos", info.pos))
				for i in 2:
					mid[i] = RigPose.mix(base[i], mid[i], 0.5)
				if "Armbar" in info.sub_name:
					mid[0].hip.y += 0.34
					mid[0].lknee.y += 0.30
				keys = [mid]
			else:   # thoát đòn khoá
				dur = 0.8
				var mid: Array = GroundLibrary.position(info.pos)
				mid[1].hip.y += 0.14
				mid[1].lhand = ["chest", Vector3(0.05, 0.05, 0)]
				keys = [mid]
			var worlds := []
			for k in keys:
				worlds.append(_pair_world(k, frame, old.top, old.bottom))
			for f in actors:
				_start_trans(actors[f], worlds.map(func(w): return w[f]), dur)
		"stand":
			for f in actors:
				var a: Actor = actors[f]
				a.feet.reset()
				a.velocity = Vector3.ZERO
				if old_kind == "ground" or old_kind == "sub":
					# Đứng dậy kỹ thuật tại chỗ rồi lùi về thế thủ.
					var frame := _frame(a.f.position, a.f.rotation.y)
					var mid := RigPose.to_world(GroundLibrary.tech_stand(0.0), frame)
					if not a.out.is_empty():
						var shift: Vector3 = ((a.out.hip as Vector3) - (mid.hip as Vector3)) * 0.5
						shift.y = 0.0
						for k in RigPose.POINTS:
							mid[k] += shift
					_start_trans(a, [mid], 0.85)
				else:
					_start_trans(a, [], 0.35)

# ---------- Đánh đứng ----------

func _yaw_frame(f: Fighter) -> Transform3D:
	return _frame(f.position, f.rotation.y)

func _guard_pose(a: Actor) -> Dictionary:
	var f := a.f
	var tired := clampf(1.0 - f.stamina / 55.0, 0.0, 1.0)
	var rate := lerpf(6.2, 4.0, tired)
	var phase := time * rate + (0.0 if f == fm.red else 1.7)
	var bob := sin(phase) * lerpf(0.012, 0.022, tired)
	var sway := sin(phase * 0.5) * 0.012
	var head := Vector3(-0.03 + sway, 1.60 + bob - 0.035 * tired, -0.09 - 0.03 * tired)
	var hip := Vector3(sway * 0.5, 0.885 + bob * 0.6 - 0.02 * tired, 0.02)
	var drop := 0.14 * tired
	var p := RigPose.make(head, hip, Vector3(-0.11, 1.50 - drop + bob, -0.34), Vector3(0.14, 1.48 - drop + bob, -0.21),
		Vector3.ZERO, Vector3.ZERO, Vector3(-0.17, 0.08, -0.24), Vector3(0.20, 0.08, 0.24), Vector3.FORWARD)
	p.twist = -0.26
	p.hip_twist = -0.34
	p.lelbow = Vector3(-0.35, -1.0, 0.1)
	p.relbow = Vector3(0.45, -1.0, 0.1)
	# Chấn thương trong trận: chỉ đổi dáng, không đổi chỉ số.
	if f.body_hp < 55.0:
		var hurt := clampf((55.0 - f.body_hp) / 40.0, 0.0, 1.0)
		p.rhand = (p.rhand as Vector3).lerp(Vector3(0.15, 1.22, -0.18), hurt * 0.8)
		p.head.y -= 0.04 * hurt
	if f.head_hp < 45.0:
		var daze := clampf((45.0 - f.head_hp) / 35.0, 0.0, 1.0)
		p.head += Vector3(sin(time * 2.6), 0, cos(time * 1.9)) * 0.035 * daze
	# Chấn thương và mệt mỏi mang từ ngoài vào (Condition System), cùng luật dáng với ngoài trận.
	var carried := StageActor.state_of(f.data)
	if carried.values().any(func(x): return x > 0.0):
		StageActor.apply_state(p, carried, time)
	return p

func _standing(a: Actor, delta: float) -> Dictionary:
	var f := a.f
	var down := f.state == Fighter.State.DOWN or f.state == Fighter.State.OUT
	if down or a.down_t >= 0.0:
		return _fallen(a, delta, down)
	var frame := _yaw_frame(f)
	var inv := frame.affine_inverse()
	var p := _guard_pose(a)
	var foe: Actor = actors[f.opponent]
	var attacking := f.state == Fighter.State.ATTACK or not a.demo.is_empty()

	# Bước chân.
	var desired := [frame * (p.lfoot as Vector3), frame * (p.rfoot as Vector3)]
	if not a.feet_goal.is_empty():
		desired = a.feet_goal.duplicate()
	var velocity := a.velocity
	if attacking:
		desired = [a.feet.planted[0], a.feet.planted[1]]
		velocity = Vector3.ZERO
	var limp: float = lerpf(1.0, 1.7, maxf(clampf((60.0 - f.leg_hp) / 45.0, 0.0, 1.0), StageActor.state_of(f.data).leg))
	var sluggish := limp / maxf(f.condition(), 0.5)
	var feet: Array = a.feet.update(delta, desired, velocity, sluggish)
	p.lfoot = inv * (feet[0] as Vector3)
	p.rfoot = inv * (feet[1] as Vector3)
	var step := a.feet.stepping()
	var local_vel := (inv.basis * velocity).limit_length(2.2)
	var swing := sin(a.feet.progress * PI)
	if step >= 0:
		p.hip.y -= 0.015 * limp
		if limp > 1.1 and step == 0:
			p.hip.y -= 0.05 * (limp - 1.0)
			p.head.x -= 0.05 * (limp - 1.0)
		# Dồn trọng tâm sang chân trụ, hông xoay nhẹ theo hướng đi, tay nhún theo nhịp.
		var support: Vector3 = p.rfoot if step == 0 else p.lfoot
		var shift := Vector3(support.x - p.hip.x, 0, support.z - p.hip.z) * 0.12 * swing
		p.hip += shift
		p.head += shift * 0.5
		p.hip_twist -= local_vel.x * 0.07 * swing
		p.twist += local_vel.x * 0.03 * swing
		p.lhand.y -= 0.018 * swing
		p.rhand.y -= 0.018 * swing
	elif f.state == Fighter.State.IDLE and not f.blocking and local_vel.length() < Footwork.MOVING:
		_idle(a, p)
	p.head += Vector3(local_vel.x, 0, local_vel.z) * 0.04
	p.head.y -= minf(local_vel.length() * 0.012, 0.03)
	# Chân dang xa thì hạ hông để mắt cá vẫn với tới sàn.
	var stretch := 0.0
	for foot in [p.lfoot, p.rfoot]:
		stretch = maxf(stretch, Vector2(foot.x - p.hip.x, foot.z - p.hip.z).length())
	var sink := clampf((stretch - 0.30) * 0.45, 0.0, 0.16)
	p.hip.y -= sink
	p.head.y -= sink
	_knees(p)

	_defense(a, foe, p, inv, delta)
	if attacking:
		_attack(a, foe, p, frame)
	_release_punch(a, p, inv, delta)
	if a.defense.parry_w > 0.0:
		a.striking = [a.defense.parry_hand]   # tay gạt bám đúng quỹ đạo, không bị làm mượt
	p.chest = (p.hip as Vector3).lerp(p.head, 0.65)
	var world := RigPose.to_world(p, frame)
	_react(a, world, frame)
	return world

## Đứng thủ: nhún gối, chuyển trọng tâm giữa hai chân, gót chân nhả nhẹ, tay đảo nhỏ.
## Bàn chân không dịch ngang nên không trượt. Mệt thì nhịp chậm và nhỏ lại.
func _idle(a: Actor, p: Dictionary) -> void:
	var fresh := clampf(a.f.stamina / 55.0, 0.35, 1.0)
	var phase := time * lerpf(2.2, 3.4, fresh) + (0.0 if a.f == fm.red else 2.1)
	var rock := sin(phase)            # -1: dồn chân trước, +1: dồn chân sau
	var shift := Vector3(0.018 * rock, -0.012 * absf(cos(phase)), 0.024 * rock) * fresh
	p.hip += shift
	p.head += shift * 0.8
	p.lfoot.y += maxf(0.0, rock) * 0.018 * fresh
	p.rfoot.y += maxf(0.0, -rock) * 0.022 * fresh
	p.lhand += Vector3(0.012 * sin(phase * 1.5), 0.016 * cos(phase * 1.5), 0.010 * sin(phase)) * fresh
	p.rhand += Vector3(0.008 * sin(phase * 1.2 + 1.0), 0.012 * cos(phase * 1.2 + 1.0), 0) * fresh

func _knees(p: Dictionary) -> void:
	p.lknee = ((p.hip as Vector3) + (p.lfoot as Vector3)) * 0.5 + Vector3(-0.10, 0.07, -0.55)
	p.rknee = ((p.hip as Vector3) + (p.rfoot as Vector3)) * 0.5 + Vector3(0.16, 0.05, -0.50)

func _defense(a: Actor, foe: Actor, p: Dictionary, inv: Transform3D, delta: float) -> void:
	# Bị trúng đòn không đỡ được thì bỏ thế phòng thủ, ưu tiên phản ứng trúng đòn.
	var hurt := a.reactions.any(func(r): return not r.blocked and r.t >= 0.0 and (r.t < 0.2 or a.f.state == Fighter.State.HIT))
	var fist := Vector3.INF
	if foe.f.state == Fighter.State.ATTACK and foe.f.move.limb.ends_with("hand") and not foe.out.is_empty():
		fist = inv * (foe.out[foe.f.move.limb] as Vector3)
	a.defense.apply(delta, a.f, foe.f, p, hurt, fist)

## Parry thành công (engine báo đã đỡ): nắm đấm đối thủ bị gạt lệch khỏi đường đòn.
## Chỉ dời hình hiển thị, không đổi hoạt ảnh đấm và không đổi va chạm.
func _deflect(target: Dictionary) -> void:
	for f in actors:
		var a: Actor = actors[f]
		var d := a.defense
		if d.parry_w <= 0.0 or d.parry_t < DefensePose.PARRY_OUT * 0.5:
			continue
		var foe: Actor = actors[f.opponent]
		if foe.f.state != Fighter.State.ATTACK or not foe.hit_blocked:
			continue
		var s := 1.0 if d.parry_hand == "rhand" else -1.0
		var limb: String = foe.f.move.limb
		target[f.opponent][limb] += _yaw_frame(f).basis * Vector3(-s * 0.16, -0.06, 0) * d.parry_w

## Điểm chạm trên người đối thủ: bề mặt cơ thể, không phải tâm, để tay chân không xuyên qua.
func _contact(a: Actor, foe: Actor, style: String, frame: Transform3D) -> Array:
	var zone := a.hit_zone
	if zone == "":
		zone = "leg" if style == "low_kick" else ("body" if style in ["body_kick", "front_kick"] else "head")
	var kick: bool = Strikes.STYLES[style].limb.ends_with("foot")
	var target: Vector3
	var surface := 0.11
	if foe.out.is_empty():
		target = a.f.opponent.position + Vector3(0, 1.6, 0)
	else:
		match zone:
			"head":
				target = (foe.out.head as Vector3) + Vector3(0, 0.05, 0)
			"body":
				target = (foe.out.hip as Vector3).lerp(foe.out.head, 0.40)
				surface = 0.14
			_:
				target = (foe.out.lknee as Vector3).lerp(foe.out.hip, 0.30)
				target.y = 0.56
				surface = 0.08
	surface += 0.08 if kick else 0.05
	if a.hit_blocked:
		surface += 0.09
	var from := frame * (Vector3(0.11, 0.90, -0.10) if kick else Vector3(-0.17 if Strikes.STYLES[style].limb == "lhand" else 0.17, 1.42, -0.08))
	var dir := (target - from).normalized()
	var at := target - dir * surface
	var reach: float = 0.94 if kick else Strikes.STYLES[style].reach
	var lunge := clampf(from.distance_to(at) - reach, 0.0, 0.38)
	return [frame.affine_inverse() * at, lunge]

func _attack(a: Actor, foe: Actor, p: Dictionary, frame: Transform3D) -> void:
	var style: String
	var t: float
	var startup: float
	var active: float
	var recovery: float
	if a.demo.is_empty():
		var m := a.f.move
		style = Strikes.BY_TITLE.get(m.title, "jab")
		t = a.f.phase_time()
		startup = m.startup
		active = m.active
		recovery = m.recovery
	else:
		style = a.demo.style
		t = a.demo.t
		var timing: Array = a.demo.timing
		startup = timing[0]
		active = timing[1]
		recovery = timing[2]
		if t > startup + active + recovery:
			a.demo = {}
			return
	var c := _contact(a, foe, style, frame)
	var contact: Vector3 = c[0]
	var k := Strikes.extension(style, t, startup, active, recovery)
	var lunge: float = c[1] * k
	for key in ["head", "hip", "lhand", "rhand"]:
		p[key].z -= lunge
	if not Strikes.STYLES[style].limb.ends_with("foot"):
		p.lfoot += Vector3(0, sin(k * PI) * 0.05, -lunge * 0.8)
		_knees(p)
	Strikes.apply(p, style, t, startup, active, recovery, contact)
	a.striking = [Strikes.STYLES[style].limb]

## Đòn đấm bị cắt ngang (trúng đòn, engine đổi trạng thái): tay thu về trong RELEASE_TIME
## thay vì nhảy thẳng về thế thủ. Đòn kết thúc bình thường thì tay đã ở gần thế thủ sẵn.
func _release_punch(a: Actor, p: Dictionary, inv: Transform3D, delta: float) -> void:
	var now := ""
	if not a.striking.is_empty() and str(a.striking[0]).ends_with("hand"):
		now = a.striking[0]
	if a.punch_hand != "" and now != a.punch_hand and not a.out.is_empty():
		a.release = {"hand": a.punch_hand, "from": inv * (a.out[a.punch_hand] as Vector3), "t": 0.0}
	a.punch_hand = now
	if a.release.is_empty():
		return
	a.release.t += delta
	var hand: String = a.release.hand
	var u: float = a.release.t / RELEASE_TIME
	if u >= 1.0 or hand == now:
		a.release = {}
		return
	p[hand] = (a.release.from as Vector3).lerp(p[hand], RigPose.smooth(u))

## Phản ứng trúng đòn, cộng thêm lên tư thế đang có.
func _react(a: Actor, p: Dictionary, frame: Transform3D) -> void:
	for r in a.reactions:
		if r.t < 0.0:
			continue
		var env: float = r.t / 0.05 if r.t < 0.05 else pow(maxf(0.0, 1.0 - (r.t - 0.05) / (r.dur - 0.05)), 1.6)
		var s: float = env * r.amp * (0.35 if r.blocked else 1.0)
		var b := frame.basis
		var head := Vector3.ZERO
		var hip := Vector3.ZERO
		match r.zone:
			"head":
				match r.style:
					"hook":
						head = Vector3(-0.22, -0.04, 0.08)
						p.twist += 0.7 * s
					"cross":
						head = Vector3(0.05, -0.02, 0.22)
						p.twist -= 0.35 * s
						hip = Vector3(0, -0.03, 0.05)
					"uppercut":
						head = Vector3(0, 0.07, 0.17)   # cằm bị hất lên và ra sau
					"head_kick":
						head = Vector3(0.36, -0.14, 0.12)
						hip = Vector3(0.14, -0.14, 0.08)
						p.twist -= 0.5 * s
					_:
						head = Vector3(0, -0.01, 0.13)
			"body":
				hip = Vector3(0, -0.07, 0.13)
				head = Vector3(0, -0.17, -0.08)
				for key in ["lhand", "rhand"]:
					var low: Vector3 = (p.hip as Vector3).lerp(p.head, 0.45) + b * Vector3(-0.13 if key == "lhand" else 0.13, 0, -0.18)
					p[key] = (p[key] as Vector3).lerp(low, clampf(s, 0.0, 0.8))
			"leg":
				# Chân trụ trước bị đá: khuỵu gối, mất thăng bằng.
				hip = Vector3(-0.09, -0.17, 0.02)
				head = Vector3(-0.15, -0.14, -0.05)
				p.lknee += b * Vector3(0.28, -0.14, 0.12) * s
				p.lfoot += b * Vector3(0.14, 0.07, 0.05) * s
				p.lhand += b * Vector3(-0.20, -0.14, 0) * s
		if r.blocked and a.defense.parry_w <= 0.0:
			# Hấp thụ lực: tay bị ép về sau, người nhún theo hướng đòn. Parry thì không nhận lực này.
			var side: float = -1.0 if r.style == "hook" else (1.0 if r.style in ["head_kick", "body_kick"] else 0.0)
			var push := b * Vector3(side * 0.05, -0.02, 0.07) * env
			p.lhand += push
			p.rhand += push
			p.head += b * Vector3(side * 0.03, -0.015, 0.02) * env
			p.hip += b * Vector3(side * 0.01, -0.02, 0.02) * env
		p.head += b * head * s
		p.hip += b * hip * s
	p.chest = (p.hip as Vector3).lerp(p.head, 0.65)

# ---------- Knockdown và đứng dậy ----------

func _fall_pose(stage: int) -> Dictionary:
	match stage:
		0:   # choáng, hai tay rơi
			return RigPose.make(Vector3(0.06, 1.40, 0.18), Vector3(0, 0.74, 0.12), Vector3(-0.34, 1.02, -0.16), Vector3(0.34, 0.96, -0.08),
				Vector3(-0.16, 0.42, -0.42), Vector3(0.24, 0.40, -0.20), Vector3(-0.18, 0.08, -0.20), Vector3(0.22, 0.08, 0.26), Vector3.FORWARD)
		1:   # ngồi phịch
			return RigPose.make(Vector3(0.02, 0.90, 0.62), Vector3(0, 0.22, 0.34), Vector3(-0.42, 0.34, 0.50), Vector3(0.42, 0.20, 0.62),
				Vector3(-0.24, 0.50, -0.08), Vector3(0.26, 0.46, -0.02), Vector3(-0.22, 0.08, -0.32), Vector3(0.24, 0.08, -0.20), Vector3(0, 0.45, -0.9))
		2:   # nằm ngửa
			return RigPose.make(Vector3(0.04, 0.17, 1.02), Vector3(0, 0.15, 0.30), Vector3(-0.54, 0.09, 0.84), Vector3(0.50, 0.09, 0.62),
				Vector3(-0.24, 0.38, -0.06), Vector3(0.30, 0.20, -0.14), Vector3(-0.22, 0.09, -0.40), Vector3(0.32, 0.08, -0.54), Vector3.UP)
		3:   # nghiêng người chống khuỷu
			return RigPose.make(Vector3(0.20, 0.74, 0.62), Vector3(0, 0.22, 0.34), Vector3(-0.20, 0.55, 0.10), Vector3(0.44, 0.08, 0.68),
				Vector3(-0.26, 0.54, 0.0), Vector3(0.30, 0.12, 0.02), Vector3(-0.22, 0.08, -0.22), Vector3(0.10, 0.09, 0.46), Vector3(0.3, 0.3, -0.9))
	return GroundLibrary.tech_stand(0.10)

func _fallen(a: Actor, delta: float, down: bool) -> Dictionary:
	var f := a.f
	if a.down_t < 0.0:
		a.down_t = 0.0
		a.defense.reset()
		a.down_from = a.out.duplicate()
		a.trans = {}
	a.down_t += delta
	var frame := _yaw_frame(f)
	if not down:
		# Engine đã cho đứng dậy.
		a.down_t = -1.0
		a.feet.reset()
		_start_trans(a, [], 0.4)
		return _standing(a, delta)
	var rise := 0.0
	if f.state == Fighter.State.DOWN and fm.phase == FightManager.Phase.COUNT:
		rise = fm._timer - (FightManager.COUNT_TIME - 1.4)
	var frames: Array
	var times: Array
	var t: float
	if rise > 0.0:
		frames = [_fall_pose(2), _fall_pose(3), _fall_pose(4), _guard_pose(a)]
		_knees(frames[3])
		times = [0.0, 0.45, 0.92, 1.38]
		t = rise
	else:
		var from := a.down_from if not a.down_from.is_empty() else RigPose.to_world(_fall_pose(0), frame)
		frames = [null, _fall_pose(0), _fall_pose(1), _fall_pose(2)]
		times = [0.0, 0.16, 0.42, 0.72]
		frames[0] = RigPose.to_world(RigPose.make(Vector3(0, 1.6, -0.08), Vector3(0, 0.89, 0.02), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.FORWARD), frame) if from.is_empty() else from
		t = a.down_t
	var worlds := []
	for i in frames.size():
		worlds.append(frames[i] if i == 0 and rise <= 0.0 else RigPose.to_world(frames[i], frame))
	var i := 0
	while i < times.size() - 2 and t > times[i + 1]:
		i += 1
	var u := clampf((t - times[i]) / (times[i + 1] - times[i]), 0.0, 1.0)
	var pose := RigPose.mix(worlds[i], worlds[i + 1], u * u if i == 1 and rise <= 0.0 else RigPose.smooth(u))
	if rise <= 0.0 and f.state == Fighter.State.DOWN and t > 1.0:
		pose.head.y += absf(sin(time * 2.2)) * 0.05   # cố nhấc đầu trong lúc đếm
	return pose

# ---------- Lao vào / vươn tay ôm (engine còn ở trạng thái đứng) ----------

func _windup_standing(target: Dictionary) -> void:
	var g := fm.grapple
	if g.action.is_empty() or g.mode != Grappling.Mode.NONE:
		return
	var actor: Fighter = g.action.actor
	var foe: Fighter = actor.opponent
	var u := clampf(g.action.t / g.duration(), 0.0, 1.0)
	var p: Dictionary = target[actor]
	var other: Dictionary = target[foe]
	if g.action.kind == "clinch":
		var w := RigPose.smooth(u)
		p.lhand = (p.lhand as Vector3).lerp((other.head as Vector3) + Vector3(0, -0.10, 0), w)
		p.rhand = (p.rhand as Vector3).lerp((other.hip as Vector3).lerp(other.head, 0.6), w)
		var step: Vector3 = ((other.hip as Vector3) - (p.hip as Vector3)) * 0.22 * w
		step.y = 0.0
		p.head += step
		p.hip += step * 0.6

# ---------- Takedown: theo dõi trạng thái, lao vào, sprawl ----------

func _track_takedown(delta: float) -> void:
	var td := takedown
	var g := fm.grapple
	var pending: bool = not g.action.is_empty() and (g.action.kind == "shot" or g.action.kind == "throw")
	if td.phase != TakedownDirector.Phase.NONE:
		td.t += delta
	match td.phase:
		TakedownDirector.Phase.NONE, TakedownDirector.Phase.RECOVER, TakedownDirector.Phase.SPRAWL, TakedownDirector.Phase.SHRUG:
			if pending and (td.phase == TakedownDirector.Phase.NONE or td.t > 0.0):
				var who: Fighter = g.action.actor
				td.begin_entry(who, td.choose(who, who == fm.red) if g.action.kind == "shot" else TakedownLibrary.BODYLOCK)
			elif td.phase == TakedownDirector.Phase.RECOVER and td.t >= TakedownDirector.RECOVER_TIME:
				td.reset()
			elif td.phase == TakedownDirector.Phase.SHRUG and td.t >= TakedownDirector.SHRUG_TIME:
				td.reset()
			elif td.phase == TakedownDirector.Phase.SPRAWL:
				if td.sprawl_broken() or td.t >= TakedownLibrary.SPRAWL_TIME:
					for f in actors:
						actors[f].feet.reset()
						_start_trans(actors[f], [], 0.3, true)
					td.reset()
		TakedownDirector.Phase.ENTRY:
			# Hành động biến mất mà không quật được, không bị chặn: hụt hoặc bị đánh gãy đòn.
			if not pending:
				for f in actors:
					var a: Actor = actors[f]
					a.feet_goal = []
					a.feet.reset()
					_start_trans(a, [], TakedownDirector.RECOVER_TIME, true)
				td.phase = TakedownDirector.Phase.RECOVER
				td.t = 0.0
		TakedownDirector.Phase.FALL:
			if td.t >= TakedownDirector.FALL_TIME or _info.kind == "stand":
				td.reset()
	# Chỗ đặt chân phải biết trước khi dựng thế đứng, để Footwork bước chứ không trượt.
	for f in actors:
		actors[f].feet_goal = []
	if td.phase == TakedownDirector.Phase.ENTRY and g.mode == Grappling.Mode.NONE and pending:
		var keys := TakedownLibrary.entry(td.style)
		var u: float = g.action.t / g.duration()
		var key: Array = keys[0 if u < 0.45 else (1 if u < 0.82 else 2)]
		var fr := td.frames(0.4)
		for side in 2:
			var f: Fighter = td.actor if side == 0 else td.foe
			if f.state == Fighter.State.ATTACK or f.state == Fighter.State.DODGE:
				continue
			actors[f].feet_goal = [(fr[side] as Transform3D) * (key[side].lfoot as Vector3), (fr[side] as Transform3D) * (key[side].rfoot as Vector3)]

func _takedown_standing(target: Dictionary, delta: float) -> void:
	var td := takedown
	var g := fm.grapple
	match td.phase:
		TakedownDirector.Phase.ENTRY:
			if g.action.is_empty() or g.action.kind != "shot":
				return
			var u := clampf(g.action.t / g.duration(), 0.0, 1.0)
			var base_a: Dictionary = target[td.actor]
			var base_d: Dictionary = target[td.foe]
			var pair := td.entry_pose(base_a, base_d, u, 0.4)
			target[td.actor] = _keep_feet(pair[0], base_a, false)
			# Đối thủ đang ra đòn / né thì không ép họ vào thế chống.
			var busy := td.foe.state == Fighter.State.ATTACK or td.foe.state == Fighter.State.DODGE
			td.def_w = move_toward(td.def_w, 0.0 if busy else 1.0, delta / 0.15)
			if td.def_w > 0.0:
				var shown := _keep_feet(pair[1], base_d, td.style == TakedownLibrary.SINGLE and u > 0.65 and not busy)
				target[td.foe] = RigPose.mix(base_d, shown, td.def_w)
		TakedownDirector.Phase.SPRAWL:
			var pair := td.sprawl_pose(target[td.actor], target[td.foe])
			target[td.actor] = pair[0]
			target[td.foe] = pair[1]

## Bàn chân lấy từ Footwork (đã cắm sàn); riêng chân bị bắt của Single Leg đi theo tư thế.
func _keep_feet(pose: Dictionary, base: Dictionary, lifted_left: bool) -> Dictionary:
	if not lifted_left:
		pose.lfoot = base.lfoot
	pose.rfoot = base.rfoot
	return pose

# ---------- Clinch ----------

func _clinch(info: Dictionary) -> Dictionary:
	var top: Fighter = info.top
	var bottom: Fighter = info.bottom
	var mid := (top.position + bottom.position) * 0.5
	var dir := bottom.position - top.position
	var yaw := atan2(-dir.x, -dir.z)
	var frame := _frame(mid, yaw)
	# Pummel: hai người lần lượt giành underhook.
	var cycle := sin(time * 2.1)
	var a_under := RigPose.smooth(cycle * 2.0 * 0.5 + 0.5)
	var drive := sin(time * 1.35) * 0.06
	var out := {}
	for side in 2:
		var f: Fighter = top if side == 0 else bottom
		var x := 0.13
		var p := RigPose.make(Vector3(-x + sin(time * 1.7) * 0.02, 1.55, -0.13), Vector3(0, 0.86, 0.14), Vector3.ZERO, Vector3.ZERO,
			Vector3(-0.22, 0.50, -0.06), Vector3(0.24, 0.48, 0.12), Vector3(-0.22, 0.08, -0.08), Vector3(0.25, 0.08, 0.34), Vector3.FORWARD)
		p.head.x = -0.14
		p.hip.z += drive * (1.0 if side == 0 else -1.0)
		# Người chủ động đứng ở +Z, người kia ở -Z, quay mặt vào nhau.
		var local := frame * Transform3D(Basis(Vector3.UP, 0.0 if side == 0 else PI), Vector3(0, 0, 0.36 + drive if side == 0 else -(0.36 - drive)))
		out[f] = RigPose.to_world(p, local)
	for side in 2:
		var f: Fighter = top if side == 0 else bottom
		var p: Dictionary = out[f]
		var q: Dictionary = out[f.opponent]
		var under := a_under if side == 0 else 1.0 - a_under
		var basis := Basis(Vector3.UP, yaw + (0.0 if side == 0 else PI))
		for hand in ["lhand", "rhand"]:
			var sx := -1.0 if hand == "lhand" else 1.0
			# Underhook: luồn dưới nách ra sau lưng. Overhook / collar tie: vắt qua vai, ghì gáy.
			var u_w := under if hand == "rhand" else 1.0 - under
			var low: Vector3 = (q.hip as Vector3).lerp(q.head, 0.55) + basis * Vector3(sx * 0.16, -0.04, -0.13)
			var high: Vector3 = (q.head as Vector3) + basis * Vector3(sx * 0.11, -0.13, -0.08)
			var at := high.lerp(low, u_w)
			at += basis * Vector3(sx * 0.10, 0, 0.0) * sin(u_w * PI)
			p[hand] = at
			var key := "lelbow" if hand == "lhand" else "relbow"
			p[key] = basis * Vector3(sx, lerpf(0.1, -0.9, u_w), 0.2)
		var a: Actor = actors[f]
		_grapple_strike(a, p, q)
		_react(a, p, _frame(f.position, yaw + (0.0 if side == 0 else PI)))
	var g := fm.grapple
	if not g.action.is_empty():
		var u := clampf(g.action.t / g.duration(), 0.0, 1.0)
		var actor: Fighter = g.action.actor
		if g.action.kind == "throw":
			if takedown.phase == TakedownDirector.Phase.ENTRY and takedown.actor == actor:
				var pair := takedown.entry_pose(out[actor], out[actor.opponent], u, 0.36)
				out[actor] = pair[0]
				out[actor.opponent] = pair[1]
		else:
			# Tách clinch: chống tay vào ngực, đẩy hông ra.
			var p: Dictionary = out[actor]
			var q: Dictionary = out[actor.opponent]
			var w := RigPose.smooth(u)
			for hand in ["lhand", "rhand"]:
				p[hand] = (p[hand] as Vector3).lerp((q.hip as Vector3).lerp(q.head, 0.6), w)
			var away: Vector3 = (p.hip as Vector3) - (q.hip as Vector3)
			away.y = 0.0
			p.hip += away.normalized() * 0.14 * w
			p.head += away.normalized() * 0.16 * w
	return out

## Gối, chỏ, đấm dưới sàn: engine đã tính sát thương, ở đây chỉ diễn đòn (chạm sau ~0.09 giây).
func _grapple_strike(a: Actor, p: Dictionary, q: Dictionary) -> void:
	if a.strike.is_empty():
		return
	var t: float = a.strike.t
	# Vung lên (0-0.13s), giáng xuống (0.13-0.20s), giữ một nhịp rồi thu về.
	var cocking := RigPose.smooth(t / 0.13)
	var hit := clampf((t - 0.13) / 0.07, 0.0, 1.0)
	var back := RigPose.smooth((t - 0.26) / 0.20)
	var w := hit * (1.0 - back)
	var raise := cocking * (1.0 - hit)
	var up: Vector3 = ((p.head as Vector3) - (p.hip as Vector3)).normalized()
	var front: Vector3 = p.front
	var right := front.cross(up).normalized()
	var use_right: bool = a.strike.n % 2 == 1
	var limb := "rhand" if use_right else "lhand"
	var sx := 1.0 if use_right else -1.0
	match a.strike.title:
		"Lên gối":
			var knee := "rknee" if use_right else "lknee"
			var foot := "rfoot" if use_right else "lfoot"
			var target: Vector3 = (q.hip as Vector3).lerp(q.head, 0.35)
			var from: Vector3 = p[knee]
			var at := target - (target - from).normalized() * 0.15
			p.hip -= front * 0.10 * raise
			p[knee] = from.lerp(at, w)
			p[foot] = (p[foot] as Vector3).lerp((p.hip as Vector3) + Vector3(0, -0.36, 0) - front * 0.06, w)
			p.hip += front * 0.12 * w
			p.head -= front * 0.06 * w
			q.head.y -= 0.14 * w
			a.striking = [knee]
		"Chỏ":
			var head: Vector3 = q.head
			var at := head + right * sx * 0.13 - front * 0.10 + Vector3(0, 0.02, 0)
			var start: Vector3 = p[limb]
			var mid: Vector3 = head + right * sx * 0.42 - front * 0.16
			p[limb] = start.lerp(mid, cocking * (1.0 - back)).lerp(at - right * sx * 0.16, w)
			var key := "relbow" if use_right else "lelbow"
			p[key] = (p[key] as Vector3).lerp(front + right * sx * 0.4, w)
			p.twist += -sx * 0.55 * w + sx * 0.35 * raise
			a.striking = [limb]
		_:
			var target: Vector3 = (q.head as Vector3) if a.strike.zone == "head" else (q.hip as Vector3).lerp(q.head, 0.5)
			var start: Vector3 = p[limb]
			var at := target - (target - start).normalized() * 0.14
			var shoulder: Vector3 = (p.hip as Vector3).lerp(p.head, 0.75) + right * sx * 0.19
			var cock := shoulder + up * 0.20 + right * sx * 0.20 - front * 0.16
			cock.y = maxf(cock.y, 0.35)
			p[limb] = start.lerp(cock, cocking * (1.0 - back)).lerp(at, w)
			p.head += up * 0.10 * raise + (at - (p.head as Vector3)) * 0.18 * w
			p.hip += Vector3(0, 0.06 * raise, 0)
			p.twist += -sx * 0.55 * w + sx * 0.45 * raise
			var key := "relbow" if use_right else "lelbow"
			p[key] = right * sx + up * 0.3
			a.striking = [limb]

# ---------- Địa chiến và khoá siết ----------

func _ground(info: Dictionary) -> Dictionary:
	var top: Fighter = info.top
	var bottom: Fighter = info.bottom
	var frame := _frame(_anchor, _ground_yaw)
	var g := fm.grapple
	var held := not _hold.is_empty()
	var pair: Array
	if info.kind == "sub":
		var gauge: float = 100.0 if held else g.gauge
		var depth := clampf(gauge / 100.0 + _tug * 0.06, 0.0, 1.0)
		pair = GroundLibrary.submission(info.sub_name, depth)
	else:
		# Người dưới mở guard rồi khép lại khi giằng co; mở hẳn khi muốn lật hoặc đứng dậy.
		var open := RigPose.smooth(sin(time * 0.9) * 1.6 - 0.4)
		if not g.action.is_empty() and g.action.actor == bottom:
			open = maxf(open, RigPose.smooth(g.action.t / g.duration() * 2.0))
		pair = GroundLibrary.position(info.pos, open)
	var out := {top: RigPose.to_world(pair[0], frame), bottom: RigPose.to_world(pair[1], frame)}

	if not held and info.kind == "ground" and not g.action.is_empty():
		_windup_ground(out, info, frame)
	if not held:
		_struggle(out, info, frame)

	if info.kind == "sub" and not held:
		var victim: Fighter = info.actor.opponent
		var p: Dictionary = out[victim]
		var fight_back := 1.0 - clampf(g.gauge / 140.0, 0.0, 0.7)
		var wig := Vector3(sin(time * 13.0), sin(time * 9.0), cos(time * 11.0))
		# Đối thủ giãy, gỡ tay, đạp chân tìm đường thoát.
		p.hip += frame.basis * Vector3(wig.x * 0.035, maxf(0.0, wig.y) * 0.07, 0) * (fight_back + _tug * 0.4)
		p.lfoot += frame.basis * Vector3(0, maxf(0.0, wig.z) * 0.12, wig.x * 0.06) * fight_back
		p.rfoot += frame.basis * Vector3(0, maxf(0.0, -wig.z) * 0.12, -wig.x * 0.06) * fight_back
		p.head += frame.basis * Vector3(wig.z * 0.02, 0, 0) * fight_back
		var q: Dictionary = out[info.actor]
		var squeeze: float = _tug * 0.05 + sin(time * 5.0) * 0.008
		q.head += frame.basis * Vector3(0, -squeeze * 0.4, squeeze)

	for f: Fighter in [top, bottom]:
		RigPose.resolve(out[f], out[f.opponent])
		var a: Actor = actors[f]
		if info.kind == "ground" and not held:
			_grapple_strike(a, out[f], out[f.opponent])
			_cover(a, out[f], frame)
		_react_ground(a, out[f], frame)
	if held:
		_apply_hold(out, frame)
	return out

## Người đang chịu đấm dưới sàn đưa tay che đầu và xoay mặt tránh.
func _cover(a: Actor, p: Dictionary, frame: Transform3D) -> void:
	var foe: Actor = actors[a.f.opponent]
	var pressure := 0.0
	if not foe.strike.is_empty():
		pressure = sin(clampf(foe.strike.t / 0.48, 0.0, 1.0) * PI)
	if a.f.want_block and a.f.stamina > 1.0:
		pressure = 1.0
	if pressure <= 0.0 or not a.strike.is_empty():
		return
	var head: Vector3 = p.head
	var front: Vector3 = p.front
	var up := (head - (p.hip as Vector3)).normalized()
	var right := front.cross(up).normalized()
	p.lhand = (p.lhand as Vector3).lerp(head - right * 0.09 + front * 0.15, pressure)
	p.rhand = (p.rhand as Vector3).lerp(head + right * 0.09 + front * 0.14, pressure)
	p.lelbow = (p.lelbow as Vector3).lerp(front - up, pressure)
	p.relbow = (p.relbow as Vector3).lerp(front - up, pressure)

func _react_ground(a: Actor, p: Dictionary, frame: Transform3D) -> void:
	for r in a.reactions:
		if r.t < 0.0:
			continue
		var env: float = r.t / 0.04 if r.t < 0.04 else maxf(0.0, 1.0 - (r.t - 0.04) / (r.dur - 0.04))
		var s: float = env * r.amp * (0.4 if r.blocked else 1.0)
		if r.zone == "head":
			p.head += frame.basis * Vector3(0.11 * (1.0 if int(time * 3.0) % 2 == 0 else -1.0), -0.03, 0) * s
		else:
			p.hip += Vector3(0, 0.05, 0) * s
			p.head += Vector3(0, -0.04, 0) * s
		p.lfoot += Vector3(0, 0.06, 0) * s

## Giằng co liên tục: nhịp thở, ghì, đẩy, xoay hông.
func _struggle(out: Dictionary, info: Dictionary, frame: Transform3D) -> void:
	if info.kind == "sub":
		return
	var top: Dictionary = out[info.top]
	var bottom: Dictionary = out[info.bottom]
	var b := frame.basis
	var press := sin(time * 2.3)
	var turn := sin(time * 1.6 + 1.0)
	var pos: int = info.pos
	top.head += b * Vector3(turn * 0.035, press * 0.025, press * -0.02)
	top.hip += b * Vector3(-turn * 0.025, maxf(0.0, -press) * 0.03, 0)
	top.twist += turn * 0.12
	var buck := maxf(0.0, sin(time * 2.3 - 0.9))
	bottom.hip += b * Vector3(sin(time * 1.9) * 0.055, buck * (0.10 if pos == 3 else 0.05), 0)
	bottom.head += b * Vector3(-turn * 0.02, 0, 0)
	bottom.hip_twist += sin(time * 1.9) * 0.28
	bottom.twist -= sin(time * 1.9) * 0.14
	if pos != 0:
		bottom.lknee += b * Vector3(0, sin(time * 3.1) * 0.07, buck * -0.08)
		bottom.rknee += b * Vector3(0, cos(time * 2.7) * 0.07, 0)

## Trong lúc engine đang đếm thời gian cho một hành động: diễn phần lấy đà và chống đỡ.
func _windup_ground(out: Dictionary, info: Dictionary, frame: Transform3D) -> void:
	var g := fm.grapple
	var actor: Fighter = g.action.actor
	var u := clampf(g.action.t / g.duration(), 0.0, 1.0)
	var pos: int = info.pos
	var goal: Array = []
	var w := RigPose.smooth(u)
	match g.action.kind:
		"pass":
			goal = GroundLibrary.turtle() if pos == 3 else GroundLibrary.position(pos + 1)
			w *= 0.38
		"sweep":
			match pos:
				0:
					goal = GroundLibrary.rolling()
					w *= 0.45
				3:
					goal = GroundLibrary.bridge()
				4:
					goal = GroundLibrary.turtle()
					w *= 0.4
				_:
					goal = GroundLibrary.shrimp() if pos == 2 else GroundLibrary.guard(1.0)
					w *= 0.55
		"stand":
			var rise := GroundLibrary.guard(1.0)
			rise[1] = GroundLibrary.tech_stand(-0.45)
			rise[0].head.y += 0.10
			goal = rise
			w *= 0.45
		"sub":
			goal = GroundLibrary.submission(demo_sub if demo_sub != "" else g.sub_for(actor), 0.0)
			w *= 0.55
	if goal.is_empty():
		return
	var top: Fighter = info.top
	out[top] = RigPose.mix(out[top], RigPose.to_world(goal[0], frame), w)
	out[info.bottom] = RigPose.mix(out[info.bottom], RigPose.to_world(goal[1], frame), w)
	# Người còn lại chống: ghì hai tay vào ngực đối phương.
	var def: Dictionary = out[actor.opponent]
	var brace := sin(u * PI)
	def.lhand = (out[actor].head as Vector3).lerp(out[actor].hip, 0.3) if def.lhand is Array else (def.lhand as Vector3).lerp((out[actor].head as Vector3).lerp(out[actor].hip, 0.3), brace)
	def.hip += frame.basis * Vector3(sin(time * 16.0) * 0.02 * brace, 0, 0)

func _apply_hold(out: Dictionary, frame: Transform3D) -> void:
	var loser: Fighter = _hold.loser
	var winner: Fighter = _hold.winner
	var p: Dictionary = out[loser]
	var q: Dictionary = out[winner]
	var t: float = _hold.t
	if _hold.type == "tap":
		# Xin thua: vỗ tay liên tiếp lên người đối thủ.
		if t < 1.9:
			# Vỗ lên đùi đối thủ (phía máy quay nhìn thấy được), nhịp dứt khoát.
			var spot: Vector3 = (q.rknee as Vector3).lerp(q.hip, 0.25) + Vector3(0, 0.09, 0)
			var beat := absf(sin(t * 10.0))
			p.rhand = spot + Vector3(0, beat * 0.34, 0)
			p.relbow = Vector3.UP + (p.front as Vector3)
		else:
			var release := RigPose.smooth((t - 1.9) / 0.7)
			var kneel := RigPose.to_world(GroundLibrary.position(3)[0], frame)
			var rest := RigPose.to_world(GroundLibrary.position(0, 1.0)[1], frame)
			RigPose.resolve(rest, kneel)
			RigPose.resolve(kneel, rest)
			kneel.hip += frame.basis * Vector3(0.62, 0, 0.30)
			kneel.head += frame.basis * Vector3(0.62, 0.05, 0.30)
			for k in ["chest", "lhand", "rhand", "lknee", "rknee", "lfoot", "rfoot"]:
				kneel[k] = (kneel[k] as Vector3) + frame.basis * Vector3(0.62, 0, 0.30)
			out[winner] = RigPose.mix(q, kneel, release)
			out[loser] = RigPose.mix(p, rest, release)
	else:
		var limp := RigPose.smooth(t / 0.8)
		p.lhand = (p.lhand as Vector3).lerp(frame * Vector3(0.55, 0.08, -0.55), limp)
		p.rhand = (p.rhand as Vector3).lerp(frame * Vector3(-0.55, 0.08, -0.55), limp)
		var back := RigPose.smooth((t - 0.5) / 0.8)
		q.head += Vector3(0, 0.10, 0) * back
		for k in ["lhand", "rhand"]:
			q[k] = (q[k] as Vector3).lerp((q.hip as Vector3).lerp(q.head, 0.35) + frame.basis * Vector3(-0.22 if k == "lhand" else 0.22, 0, -0.10), back)

func _apply_flash(target: Dictionary) -> void:
	if _flash.is_empty():
		return
	var actor: Fighter = _flash.actor
	var def: Fighter = actor.opponent
	var u: float = _flash.t / _flash.dur
	var w := sin(clampf(u, 0.0, 1.0) * PI)
	# Chặn được body lock / đòn khác: người phòng thủ hạ hông, đẩy bật đối phương ra.
	var p: Dictionary = target[def]
	var q: Dictionary = target[actor]
	var push: Vector3 = (q.hip as Vector3) - (p.hip as Vector3)
	push.y = 0.0
	push = push.normalized()
	if _flash.kind == "throw":
		p.hip += Vector3(0, -0.14, 0) * w - push * 0.10 * w
		p.head += Vector3(0, -0.08, 0) * w
	for hand in ["lhand", "rhand"]:
		p[hand] = (p[hand] as Vector3).lerp((q.hip as Vector3).lerp(q.head, 0.6 if _flash.kind != "throw" else 0.2), w * 0.9)
	q.head += push * 0.16 * w
	q.hip += push * 0.06 * w

# ---------- Hoàn thiện và đưa lên rig ----------

func _finish_pose(a: Actor, target: Dictionary, delta: float) -> void:
	var f := a.f
	var pose: Dictionary = target[f]
	if not a.trans.is_empty():
		var tr := a.trans
		var speed := 1.0
		if _info.kind == "stand" and f.state == Fighter.State.ATTACK:
			speed = 3.5   # ra đòn thì dứt chuyển tiếp nhanh để đòn đánh hiện rõ
		tr.t += delta * speed
		var u := clampf(tr.t / tr.dur, 0.0, 1.0)
		var stops: Array = [tr.from]
		stops.append_array(tr.keys)
		stops.append(pose)
		var x := RigPose.smooth(u) * (stops.size() - 1)
		var i := mini(int(x), stops.size() - 2)
		var blended := RigPose.mix(stops[i], stops[i + 1], x - i)
		if tr.stepped:
			TakedownDirector.step_feet(stops[i], stops[i + 1], x - i, blended)
		if u >= 1.0:
			a.trans = {}
		else:
			pose = blended
	# Làm mượt phần thân; bàn chân và tay chân đang ra đòn bám đúng quỹ đạo.
	if not a.out.is_empty() and delta > 0.0:
		var w := minf(1.0, delta * 30.0)
		for k in ["head", "chest", "hip", "lhand", "rhand", "lknee", "rknee", "front", "twist", "hip_twist", "lelbow", "relbow"]:
			if k in a.striking or (_info.kind == "stand" and f.state == Fighter.State.DODGE):
				continue
			if pose[k] is float:
				pose[k] = lerp_angle(a.out[k], pose[k], w)
			elif k in RigPose.VECTORS:
				pose[k] = RigPose._dir(a.out[k], pose[k], w)
			else:
				pose[k] = (a.out[k] as Vector3).lerp(pose[k], w)
	# Không cho nắm đấm / bàn chân xuyên vào đầu, thân đối thủ.
	var foe: Actor = actors[f.opponent]
	if _info.kind == "stand" and not foe.out.is_empty() and a.down_t < 0.0:
		for limb in ["lhand", "rhand", "lfoot", "rfoot"]:
			pose[limb] = RigPose.push_out(pose[limb], foe.out, 0.07 if limb.ends_with("foot") else 0.045)
	for k in ["lhand", "rhand", "lfoot", "rfoot", "lknee", "rknee"]:
		pose[k].y = maxf(pose[k].y, 0.05)
	a.out = pose
	if f.rig:
		f.rig.apply(pose)

# ---------- Camera ----------

## [vị trí máy quay, điểm nhìn, hệ số làm mượt].
func camera_goal(current: Vector3, delta: float) -> Array:
	var a: Dictionary = actors[fm.red].out
	var b: Dictionary = actors[fm.blue].out
	var ha: Vector3 = a.hip
	var hb: Vector3 = b.hip
	ha.y = 0.0
	hb.y = 0.0
	var mid := (ha + hb) * 0.5
	var forward := (hb - ha).normalized()
	var right := forward.cross(Vector3.UP)
	var pos: Vector3
	var look: Vector3
	var rate := 4.0
	match _info.get("kind", "stand"):
		"ground", "sub":
			var frame := _frame(_anchor, _ground_yaw)
			var side := frame.basis.x
			if (current - _anchor).dot(side) < 0.0:
				side = -side
			var sub: bool = _info.kind == "sub"
			var dist := 2.15 if sub else 2.55
			# Đòn khoá ở lưng nhìn từ phía trước chéo mới thấy tay siết.
			var lean := frame.basis.z * (-1.0 if sub and "RNC" in _info.sub_name else 0.55)
			pos = _anchor + (side + lean).normalized() * dist + Vector3(0, 1.75 if sub else 2.0, 0)
			look = mid + Vector3(0, 0.38, 0)
			rate = 2.6
		"clinch":
			var side := right if (current - mid).dot(right) >= 0.0 else -right
			pos = mid + side * 2.5 - forward * 0.5 + Vector3(0, 1.85, 0)
			look = mid + Vector3(0, 1.05, 0)
			rate = 3.0
		_:
			# Lệch hẳn sang bên để thấy rõ tầm đòn và điểm chạm.
			pos = ha - forward * 1.55 + right * 2.45 + Vector3(0, 2.15, 0)
			look = ha.lerp(hb, 0.55) + Vector3(0, 1.0, 0)
			if actors[fm.red].down_t >= 0.0 or actors[fm.blue].down_t >= 0.0:
				look.y = 0.6
			rate = 6.0
	_cam_look = _cam_look.lerp(look, minf(1.0, delta * rate * 1.3))
	return [pos, _cam_look, minf(1.0, delta * rate)]
