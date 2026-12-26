class_name DefensePose
extends RefCounted
## Hoạt ảnh phòng thủ của MỘT võ sĩ khi đánh đứng: High Block, Body Block, Dodge, Slip, Parry.
## Chỉ ĐỌC trạng thái Combat Engine. Engine chỉ có hai cơ chế (blocking và DODGE), nên:
##   - DODGE khi đối thủ đang tung jab/cross -> Slip; các trường hợp khác -> Dodge.
##   - blocking vừa bật đúng lúc jab/cross đang tới -> Parry; giữ đỡ từ trước -> Block.
## Kết quả trúng/trượt, sát thương, thể lực vẫn hoàn toàn do engine quyết định.

const RAISE := 0.10        # giây nâng tay đỡ
const LOWER := 0.14        # giây hạ tay
const YIELD := 0.07        # giây bỏ thế phòng thủ để nhường phản ứng trúng đòn
const PARRY_WINDOW := 0.15 # đỡ bật trước khi đòn ra quá mức này thì coi là Block, không phải Parry
const PARRY_OUT := 0.06    # tay đưa ra đón
const PARRY_SWEEP := 0.08  # gạt ngang
const PARRY_BACK := 0.14   # thu về
const STRAIGHT := ["jab", "cross"]

var high := 0.0            # trọng số High Block
var body := 0.0            # trọng số Body Block
var cover := 0.0           # -1..1: che bên trái / phải (hook, đá vòng)
var evade := ""            # "dodge" hoặc "slip", chốt ở khung đầu tiên
var evade_k := 0.0
var evade_side := 1.0
var lean_back := false     # né ngửa trước đá đầu
var block_age := 0.0       # đã giữ đỡ bao lâu
var parry_hand := ""       # "lhand" / "rhand" khi đang chuẩn bị hoặc đang gạt
var parry_t := -1.0        # < 0: chưa bắt đầu chuyển động gạt
var parry_w := 0.0         # độ gạt hiện tại 0..1
var _seen_attack := false
var _last_attack_time := 0.0

func reset() -> void:
	high = 0.0
	body = 0.0
	cover = 0.0
	evade = ""
	evade_k = 0.0
	block_age = 0.0
	_cancel_parry()
	_seen_attack = false

## Tên trạng thái đang hiển thị, dùng cho test và công cụ xem thử.
func current() -> String:
	if evade_k > 0.05:
		return evade
	if parry_t >= 0.0:
		return "parry"
	if body > 0.5:
		return "body_block"
	if high > 0.5:
		return "high_block"
	return ""

## p: tư thế cục bộ (sửa tại chỗ). hurt: đang có phản ứng trúng đòn không đỡ được.
## fist: nắm đấm đối thủ trong hệ toạ độ của mình (Vector3.INF nếu chưa có).
func apply(delta: float, f: Fighter, foe: Fighter, p: Dictionary, hurt: bool, fist: Vector3) -> void:
	var incoming := ""
	if foe.state == Fighter.State.ATTACK:
		incoming = Strikes.BY_TITLE.get(foe.move.title, "")
		if foe.state_time < _last_attack_time:
			_seen_attack = false
		_last_attack_time = foe.state_time
	else:
		_seen_attack = false
		_last_attack_time = 0.0
	var guarding := f.blocking and f.state != Fighter.State.ATTACK and f.state != Fighter.State.DODGE
	block_age = block_age + delta if guarding else 0.0

	_update_parry(delta, f, foe, incoming, guarding and not hurt)
	_update_evade(delta, f, foe, incoming, hurt)

	# Block: nhường cho parry, phản ứng trúng đòn và khi không còn giữ đỡ.
	var want := guarding and not hurt and parry_hand == ""
	var low := incoming == "body_kick" or incoming == "front_kick"
	_blend("high", 1.0 if want and not low else 0.0, delta, hurt)
	_blend("body", 1.0 if want and low else 0.0, delta, hurt)
	var side := 0.0
	if want:
		match incoming:
			"hook":
				side = 1.0     # đòn tay trái đối thủ tới từ bên phải mình
			"right_hook", "head_kick", "body_kick":
				side = -1.0
	cover = move_toward(cover, side, delta / 0.09)

	_pose_block(p)
	_pose_evade(p)
	_pose_parry(p, fist)

func _blend(key: String, goal: float, delta: float, hurt: bool) -> void:
	var now: float = get(key)
	var dur := RAISE if goal > now else (YIELD if hurt else LOWER)
	set(key, move_toward(now, goal, delta / dur))

# ---------- Block ----------

func _pose_block(p: Dictionary) -> void:
	if high > 0.0:
		var w := RigPose.smooth(high)
		var head: Vector3 = p.head
		var lh := head + Vector3(-0.09, 0.02, -0.17)
		var rh := head + Vector3(0.11, 0.0, -0.14)
		var le := Vector3(-0.15, -1.0, -0.25)
		var re := Vector3(0.15, -1.0, -0.25)
		# Đòn vòng: đưa găng ra che thái dương bên đó, khuỷu mở nhẹ.
		var right := maxf(cover, 0.0)
		var leftw := maxf(-cover, 0.0)
		rh = rh.lerp(head + Vector3(0.17, 0.05, -0.04), right)
		re = re.lerp(Vector3(0.75, -0.75, -0.2), right)
		lh = lh.lerp(head + Vector3(-0.17, 0.05, -0.05), leftw)
		le = le.lerp(Vector3(-0.75, -0.75, -0.2), leftw)
		p.lhand = (p.lhand as Vector3).lerp(lh, w)
		p.rhand = (p.rhand as Vector3).lerp(rh, w)
		p.lelbow = (p.lelbow as Vector3).lerp(le, w)
		p.relbow = (p.relbow as Vector3).lerp(re, w)
		p.head += Vector3(-0.03 * cover, -0.05, 0.02) * w
		p.hip.y -= 0.035 * w
	if body > 0.0:
		var w := RigPose.smooth(body)
		var leftw := maxf(-cover, 0.0)
		var lh := Vector3(-0.13, 1.27, -0.26).lerp(Vector3(-0.17, 1.23, -0.23), leftw)
		var le := Vector3(-0.12, -1.0, 0.30).lerp(Vector3(-0.22, -1.0, 0.30), leftw)
		p.lhand = (p.lhand as Vector3).lerp(lh, w)
		p.rhand = (p.rhand as Vector3).lerp(Vector3(0.15, 1.27, -0.21), w)
		p.lelbow = (p.lelbow as Vector3).lerp(le, w)
		p.relbow = (p.relbow as Vector3).lerp(Vector3(0.12, -1.0, 0.30), w)
		# Gập người che sườn.
		p.head += Vector3(0, -0.10, -0.03) * w
		p.hip.y -= 0.055 * w

# ---------- Dodge / Slip ----------

func _update_evade(delta: float, f: Fighter, foe: Fighter, incoming: String, hurt: bool) -> void:
	if f.state == Fighter.State.DODGE:
		if evade == "" or f.state_time <= delta * 1.5:
			var straight := incoming in STRAIGHT and foe.phase_time() < foe.move.startup + foe.move.active
			evade = "slip" if straight else "dodge"
			evade_side = f.dodge_side
			lean_back = incoming == "head_kick"
		# Cùng nhịp với hurtbox đầu của engine.
		evade_k = sin(clampf(f.state_time / 0.38, 0.0, 1.0) * PI)
	else:
		# Bị cắt ngang thì trả người về trong vài khung, không nhảy.
		evade_k = move_toward(evade_k, 0.0, delta / (0.08 if hurt else 0.12))
		if evade_k <= 0.0:
			evade = ""

func _pose_evade(p: Dictionary) -> void:
	if evade_k <= 0.0:
		return
	var s := evade_side
	var k := evade_k
	var move: Vector3      # độ dời của đầu
	if evade == "slip":
		# Slip: chỉ thân trên. Hông giữ cao và gần như đứng yên, đầu lách chéo ra trước, vai xoay mạnh.
		move = Vector3(s * 0.30, -0.09, -0.15) * k
		p.hip += Vector3(-s * 0.03, -0.02, 0) * k
		p.twist -= s * 0.60 * k
	elif lean_back:
		move = Vector3(s * 0.34, -0.10, 0.28) * k
		p.hip += Vector3(s * 0.08, -0.08, 0.02) * k
	else:
		# Dodge: hạ gối, đưa CẢ thân ra khỏi đường đòn (lưng vẫn thẳng), chân bên né bước nhẹ.
		move = Vector3(s * 0.45, -0.28, -0.02) * k
		var hips := Vector3(s * 0.36, -0.23, 0) * k
		p.hip += hips
		var foot := "rfoot" if s > 0.0 else "lfoot"
		p[foot] += Vector3(s * 0.20, 0.05, 0) * k
		p.lknee += hips * 0.5
		p.rknee += hips * 0.5
	p.head += move
	# Hai tay đi cùng đầu để thủ vẫn ôm mặt, găng không lấn vào mặt.
	p.lhand += move
	p.rhand += move

# ---------- Parry ----------

func _cancel_parry() -> void:
	parry_hand = ""
	parry_t = -1.0
	parry_w = 0.0

func _update_parry(delta: float, f: Fighter, foe: Fighter, incoming: String, able: bool) -> void:
	# Quyết định một lần cho mỗi đòn: đỡ có được bật đúng lúc không.
	if not _seen_attack and able and incoming in STRAIGHT and not foe.has_hit \
			and f.position.distance_to(foe.position) < 1.6:
		_seen_attack = true
		if block_age <= foe.state_time + PARRY_WINDOW and parry_t < 0.0:
			# Jab gạt bằng tay sau, cross gạt bằng tay trước.
			parry_hand = "rhand" if incoming == "jab" else "lhand"
	elif not _seen_attack and incoming != "" and f.blocking:
		_seen_attack = true
	if parry_hand == "":
		return
	if not able:
		_cancel_parry()
		return
	if parry_t < 0.0:
		if incoming == "":
			_cancel_parry()
		elif foe.phase_time() >= foe.move.startup - PARRY_OUT:
			parry_t = 0.0
		return
	parry_t += delta
	if parry_t >= PARRY_OUT + PARRY_SWEEP + PARRY_BACK:
		_cancel_parry()

func _pose_parry(p: Dictionary, fist: Vector3) -> void:
	parry_w = 0.0
	if parry_t < 0.0:
		return
	var s := 1.0 if parry_hand == "rhand" else -1.0
	var head: Vector3 = p.head
	var meet := head + Vector3(s * 0.08, -0.01, -0.40)
	if fist != Vector3.INF:
		var seen := Vector3(clampf(fist.x, -0.12, 0.12), clampf(fist.y, head.y - 0.14, head.y + 0.06),
			clampf(fist.z, head.z - 0.46, head.z - 0.28))
		meet = meet.lerp(seen, 0.6)
	var finish := head + Vector3(-s * 0.20, -0.14, -0.33)
	var guard: Vector3 = p[parry_hand]
	var at: Vector3
	if parry_t < PARRY_OUT:
		var u := parry_t / PARRY_OUT
		parry_w = u
		at = guard.lerp(meet, u)
	elif parry_t < PARRY_OUT + PARRY_SWEEP:
		parry_w = 1.0
		at = meet.lerp(finish, RigPose.smooth((parry_t - PARRY_OUT) / PARRY_SWEEP))
	else:
		var u := RigPose.smooth((parry_t - PARRY_OUT - PARRY_SWEEP) / PARRY_BACK)
		parry_w = 1.0 - u
		at = finish.lerp(guard, u)
	p[parry_hand] = at
	var elbow := "relbow" if s > 0.0 else "lelbow"
	p[elbow] = (p[elbow] as Vector3).lerp(Vector3(s * 0.55, -1.0, 0.0), parry_w)
	p.twist += s * 0.14 * parry_w
