class_name Fighter
extends Node3D
## Trạng thái, chỉ số, va chạm và hình dáng của một võ sĩ.
## Mọi cập nhật đi qua tick(delta) để mô phỏng được cả khi không có đồ hoạ.

signal landed(attacker: Fighter, move: MoveData, amount: float, zone: String, blocked: bool, counter: bool)
signal knocked_down(fighter: Fighter)

enum State { IDLE, ATTACK, DODGE, HIT, DOWN, OUT, GRAPPLE }

const RADIUS := 0.34
const ARENA_RADIUS := 4.3
const HEALTH_SCALE := 0.14

var data: FighterData
var opponent: Fighter
var moves := MoveData.library()
var color := Color.RED

var state := State.IDLE
var state_time := 0.0
var move: MoveData
var has_hit := false
var move_input := Vector2.ZERO   # x: ngang, y: tiến (+) / lùi (-)
var running := false
var want_block := false
var blocking := false
var dodge_side := 0.0

var head_hp := 100.0
var body_hp := 100.0
var leg_hp := 100.0
var stamina := 100.0
var stun := 0.0
var knockdowns_round := 0
var round_damage := 0.0
var round_knockdowns := 0
var total_landed := 0
var total_thrown := 0
var total_damage := 0.0

var look := "a"
## false: không dựng hình (dùng cho mô phỏng trận máy - máy). Không đổi va chạm hay sát thương.
var visuals := true
## true: CombatAnimator lo phần dáng (trận đấu thật). Không ảnh hưởng va chạm hay sát thương.
var animated_externally := false
var rig: HumanRig:
	get:
		return _rig
var _rig: HumanRig
var _shown := {}
var _walk := 0.0
var pose := {}   # tư thế vật; rỗng = tư thế đứng

func setup(p_data: FighterData, p_color: Color) -> void:
	data = p_data
	color = p_color
	if visuals:
		_rig = HumanRig.new()
		add_child(_rig)
		_rig.setup(look, color)
	_animate(0.0)

func max_stamina() -> float:
	return 40.0 + 0.6 * body_hp

## 1.0 khi khoẻ, giảm còn 0.65 khi cạn thể lực.
func condition() -> float:
	return lerpf(0.65, 1.0, clampf(stamina / 40.0, 0.0, 1.0))

func can_act() -> bool:
	return state == State.IDLE

func attack(id: String) -> bool:
	if not can_act():
		return false
	var m: MoveData = moves[id]
	if stamina < m.stamina_cost * 0.5:
		return false
	move = m
	has_hit = false
	blocking = false
	stamina = maxf(0.0, stamina - m.stamina_cost)
	total_thrown += 1
	_enter(State.ATTACK)
	return true

func dodge(side: float) -> bool:
	if not can_act() or stamina < 8.0:
		return false
	stamina -= 9.0
	dodge_side = side if side != 0.0 else 1.0
	blocking = false
	_enter(State.DODGE)
	return true

func phase_time() -> float:
	# Đòn chậm lại khi mệt, nhanh hơn khi speed cao.
	return state_time * condition() * (0.85 + data.speed * 0.003)

func in_startup() -> bool:
	return state == State.ATTACK and phase_time() < move.startup

func tick(delta: float) -> void:
	state_time += delta
	stun = maxf(0.0, stun - 9.0 * delta)
	if state != State.DOWN and state != State.OUT and state != State.GRAPPLE:
		_face_opponent(delta)
	match state:
		State.IDLE:
			blocking = want_block and stamina > 1.0
			_move(delta)
		State.ATTACK:
			var t := phase_time()
			if t >= move.startup and t <= move.startup + move.active and not has_hit:
				_check_hit()
			if t > move.startup + move.active + move.recovery:
				_enter(State.IDLE)
		State.DODGE:
			_translate(global_basis.x * dodge_side * 1.8 * delta)
			if state_time > 0.38:
				_enter(State.IDLE)
		State.HIT:
			if state_time > 0.24:
				_enter(State.IDLE)
	_regen(delta)
	_animate(delta)

func _regen(delta: float) -> void:
	var rate := 6.0 + data.cardio * 0.12
	if blocking:
		rate = -2.0
	elif state != State.IDLE:
		rate *= 0.25
	elif running and move_input != Vector2.ZERO:
		rate = -7.0
	stamina = clampf(stamina + rate * delta, 0.0, max_stamina())

func _move(delta: float) -> void:
	if move_input == Vector2.ZERO:
		return
	var speed := (1.1 + data.speed * 0.012) * condition() * lerpf(0.55, 1.0, leg_hp / 100.0)
	if running and stamina > 1.0:
		speed *= 1.6
	if blocking:
		speed *= 0.55
	var dir := (global_basis.x * move_input.x - global_basis.z * move_input.y).normalized()
	_translate(dir * speed * delta)
	_walk += delta * speed * 5.0

func _translate(offset: Vector3) -> void:
	var p := position + offset
	p.y = 0.0
	if opponent:
		var away := p - opponent.position
		away.y = 0.0
		if away.length() < RADIUS * 2.0:
			p = opponent.position + away.normalized() * RADIUS * 2.0
	if Vector2(p.x, p.z).length() > ARENA_RADIUS:
		var flat := Vector2(p.x, p.z).normalized() * ARENA_RADIUS
		p = Vector3(flat.x, 0.0, flat.y)
	position = p

func _face_opponent(delta: float) -> void:
	if not opponent:
		return
	var to := opponent.position - position
	var yaw := atan2(-to.x, -to.z)
	# Đang ra đòn thì xoay chậm, nhờ vậy né ngang mới có tác dụng.
	var turn := 1.5 if state == State.ATTACK else 10.0
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, turn * delta))

func _enter(s: State) -> void:
	state = s
	state_time = 0.0

# ---------- Va chạm ----------

## Các hurtbox: tên vùng, tâm (toạ độ thế giới), bán kính.
func hurtboxes() -> Array:
	var head := Vector3(0, 1.66, -0.05)
	if state == State.DODGE:
		var k := sin(clampf(state_time / 0.38, 0.0, 1.0) * PI)
		head += Vector3(dodge_side * 0.45 * k, -0.22 * k, 0)
	return [
		["head", to_global(head), 0.17],
		["body", to_global(Vector3(0, 1.18, 0)), 0.27],
		["leg", to_global(Vector3(0, 0.52, -0.05)), 0.25],
	]

func _check_hit() -> void:
	# Quét cả đoạn từ thế thủ tới đầu đòn để đánh gần không bị xuyên qua.
	var start := to_global(_rest(move.limb) + Vector3(0, move.target.y - _rest(move.limb).y, 0))
	var tip := to_global(limb_position())
	var reach := 0.10 + data.accuracy * 0.001
	for box in opponent.hurtboxes():
		var closest := Geometry3D.get_closest_point_to_segment(box[1], start, tip)
		if closest.distance_to(box[1]) <= box[2] + reach:
			has_hit = true
			opponent.receive(self, move, box[0])
			return

func receive(from: Fighter, m: MoveData, zone: String) -> void:
	if state == State.DOWN or state == State.OUT:
		return
	var counter := state == State.ATTACK or state == State.GRAPPLE
	var amount := m.damage * (0.5 + from.data.power * 0.01) * from.condition()
	if counter:
		amount *= 1.35
	var was_blocked := blocking and zone != "leg"
	if was_blocked:
		amount *= 0.45 - data.defense * 0.003
		stamina = maxf(0.0, stamina - m.damage * 0.7)
	# Máu mất ít hơn lực đòn để trận kéo dài; độ choáng vẫn tính đủ lực.
	var wear := amount * HEALTH_SCALE
	match zone:
		"head":
			head_hp = maxf(0.0, head_hp - wear)
			stun += amount
		"body":
			body_hp = maxf(0.0, body_hp - wear * 1.1)
			stamina = maxf(0.0, stamina - amount * 0.8)
		"leg":
			leg_hp = maxf(0.0, leg_hp - wear * 1.2)
	from.total_landed += 1
	from.total_damage += amount
	from.round_damage += amount
	from.landed.emit(from, m, amount, zone, was_blocked, counter)
	# Knockdown do choáng tích luỹ, không tung xúc xắc.
	var limit := 14.0 + data.chin * 0.22 + head_hp * 0.08
	if head_hp <= 0.0 or body_hp <= 0.0 or leg_hp <= 0.0 or (zone == "head" and stun >= limit):
		knockdowns_round += 1
		from.round_knockdowns += 1
		stun = 0.0
		blocking = false
		_enter(State.DOWN)
		knocked_down.emit(self)
	elif not was_blocked and (amount >= 5.0 or counter):
		_enter(State.HIT)

func enter_grapple() -> void:
	blocking = false
	if state != State.GRAPPLE:
		_enter(State.GRAPPLE)

func leave_grapple() -> void:
	pose = {}
	_enter(State.IDLE)

## Đòn trong clinch / dưới sàn: trúng chắc, chỉ giảm được bằng cách giữ đỡ.
func receive_grapple(from: Fighter, title: String, zone: String, dmg: float) -> void:
	var amount := dmg * (0.5 + from.data.power * 0.01) * from.condition()
	var guarded := want_block and title != "Takedown" and stamina > 1.0
	if guarded:
		amount *= 0.35
		stamina = maxf(0.0, stamina - 2.0)
	var wear := amount * HEALTH_SCALE * 1.6
	if zone == "head":
		head_hp = maxf(0.0, head_hp - wear)
	else:
		body_hp = maxf(0.0, body_hp - wear)
		stamina = maxf(0.0, stamina - amount * 0.8)
	if title != "Takedown":
		from.total_landed += 1
	from.total_damage += amount
	from.round_damage += amount
	var m := MoveData.new()
	m.title = title
	from.landed.emit(from, m, amount, zone, guarded, false)

func is_finished() -> bool:
	return head_hp <= 0.0 or body_hp <= 0.0 or leg_hp <= 0.0 or knockdowns_round >= 3

func get_up() -> void:
	pose = {}
	stamina = maxf(stamina, 35.0)
	_enter(State.IDLE)

func end_of_round_rest() -> void:
	pose = {}
	head_hp = minf(100.0, head_hp + 8.0)
	body_hp = minf(100.0, body_hp + 10.0)
	leg_hp = minf(100.0, leg_hp + 6.0)
	stamina = max_stamina()
	stun = 0.0
	knockdowns_round = 0
	round_damage = 0.0
	round_knockdowns = 0
	move_input = Vector2.ZERO
	want_block = false
	blocking = false
	_enter(State.IDLE)

# ---------- Hình dáng và chuyển động ----------

func _rest(limb: String) -> Vector3:
	match limb:
		"lhand":
			return Vector3(-0.17, 1.50, -0.34)
		"rhand":
			return Vector3(0.20, 1.47, -0.24)
		"lfoot":
			return Vector3(-0.19, 0.08, -0.22)
	return Vector3(0.21, 0.08, 0.20)

## Vị trí nắm đấm / bàn chân theo tiến trình đòn đánh.
func limb_position() -> Vector3:
	var rest := _rest(move.limb)
	var t := phase_time()
	var k := 0.0
	if t < move.startup:
		k = pow(t / move.startup, 2.0)
	elif t < move.startup + move.active:
		k = 1.0
	else:
		k = 1.0 - clampf((t - move.startup - move.active) / move.recovery, 0.0, 1.0)
	var p := rest.lerp(move.target, k)
	p.x += move.arc * sin(k * PI)
	return p

## Dáng đứng, né, ra đòn. Trả về các điểm khớp cho HumanRig.
func _standing_points() -> Dictionary:
	var lean := Vector3.ZERO
	var drop := 0.0
	var twist := -0.22
	var step := 0.0       # người đổ về trước khi ra đòn
	var sway := 0.0       # thân ngả ra sau khi đá
	if state == State.DODGE:
		var k := sin(clampf(state_time / 0.38, 0.0, 1.0) * PI)
		lean.x = dodge_side * 0.45 * k
		drop = 0.22 * k
	elif state == State.HIT:
		lean.z = 0.18 * (1.0 - clampf(state_time / 0.24, 0.0, 1.0))
	elif state == State.ATTACK:
		var rest := _rest(move.limb)
		var k := clampf((limb_position().z - rest.z) / (move.target.z - rest.z), 0.0, 1.0)
		if move.limb.ends_with("foot"):
			step = 0.30 * k
			sway = 0.34 * k
			twist += 0.5 * k
		else:
			step = 0.24 * k
			sway = -0.14 * k
			twist = lerpf(twist, -0.6 if move.limb == "lhand" else 0.6, k)
	var bob := sin(Time.get_ticks_msec() * 0.006) * 0.012 if state == State.IDLE else 0.0
	var head := Vector3(0, 1.63 + bob, -0.07 - step + sway) + lean + Vector3(0, -drop, 0)
	var hip := Vector3(lean.x * 0.25, 0.91 + bob - drop * 0.5, 0.03 - step)
	var j := {"head": head, "chest": hip.lerp(head, 0.65), "hip": hip, "front": Vector3.FORWARD, "twist": twist}
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var hand := _rest(side + "hand") + lean + Vector3(0, bob - drop, -step * 0.6)
		var foot := _rest(side + "foot")
		if state == State.IDLE and move_input != Vector2.ZERO:
			foot.y += maxf(0.0, sin(_walk + (0.0 if side == "l" else PI))) * 0.09
		if blocking:
			hand = head + Vector3(sx * 0.11, -0.04, -0.19)
		if state == State.ATTACK and move.limb == side + "hand":
			hand = limb_position()
		if state == State.ATTACK and move.limb == side + "foot":
			foot = limb_position()
		j[side + "hand"] = hand
		j[side + "foot"] = foot
		j[side + "knee"] = (hip + foot) * 0.5 + Vector3(sx * 0.12, 0.1, -0.6)
	return j

func _animate(delta: float) -> void:
	var down := state == State.DOWN or state == State.OUT
	if not _rig or animated_externally:
		# Node võ sĩ vẫn ngã như cũ (logic); rig được đặt theo toạ độ thế giới.
		_apply_fall(down)
		return
	var j: Dictionary = pose.duplicate() if not pose.is_empty() else _standing_points()
	if not j.has("front"):
		j.front = Vector3.FORWARD
	# Làm mượt chuyển động; tay chân đang ra đòn thì bám sát vùng va chạm.
	var w := 1.0 if delta <= 0.0 else minf(1.0, delta * (14.0 if not pose.is_empty() else 22.0))
	if _shown.is_empty():
		w = 1.0
	for key in j:
		var instant: bool = state == State.ATTACK and key == move.limb
		if _shown.has(key) and not instant:
			if j[key] is Vector3:
				if key == "front":
					var mixed: Vector3 = _shown[key].lerp(j[key], w)
					j[key] = mixed.normalized() if mixed.length() > 0.05 else j[key]
				else:
					j[key] = _shown[key].lerp(j[key], w)
			else:
				j[key] = lerpf(_shown[key], j[key], w)
	_shown = j
	_rig.apply(j)
	_apply_fall(down)

# Nằm sàn khi bị knockdown hoặc KO.
func _apply_fall(down: bool) -> void:
	var fall := clampf(state_time / 0.45, 0.0, 1.0) if down else 0.0
	rotation.x = fall * PI * 0.46
	position.y = fall * 0.18
