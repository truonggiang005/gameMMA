class_name RigPose
## Một "tư thế" là Dictionary các điểm khớp cho HumanRig. Ở đây là phép dựng, trộn và đổi hệ toạ độ.
## Toàn bộ là phần trình diễn: không đọc hay ghi bất cứ chỉ số chiến đấu nào.

const POINTS := ["head", "chest", "hip", "lhand", "rhand", "lknee", "rknee", "lfoot", "rfoot"]
const VECTORS := ["front", "lelbow", "relbow"]
const ANGLES := ["twist", "hip_twist"]

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## Thứ tự: đầu, hông, tay trái, tay phải, gối trái, gối phải, chân trái, chân phải, hướng ngực.
## Tay/chân có thể là [khoá, lệch]: bám theo một điểm trên người đối thủ.
static func make(head: Vector3, hip: Vector3, lhand: Variant, rhand: Variant, lknee: Vector3, rknee: Vector3, lfoot: Variant, rfoot: Variant, front: Vector3) -> Dictionary:
	var p := {"head": head, "chest": hip.lerp(head, 0.65), "hip": hip, "lhand": lhand, "rhand": rhand,
		"lknee": lknee, "rknee": rknee, "lfoot": lfoot, "rfoot": rfoot, "front": front.normalized(), "twist": 0.0, "hip_twist": 0.0}
	default_elbows(p)
	return p

## Hướng khuỷu mặc định: xuống phía hông, hơi bè ra ngoài.
static func default_elbows(p: Dictionary) -> void:
	var up: Vector3 = (p.head - p.hip).normalized()
	var front: Vector3 = p.front
	var across := front.cross(up).normalized()
	p.lelbow = -up - across * 0.55 - front * 0.25
	p.relbow = -up + across * 0.55 - front * 0.25

## Đổi toàn bộ tư thế từ hệ cục bộ sang hệ thế giới. Điểm bám đối thủ được xoay phần lệch.
static func to_world(p: Dictionary, t: Transform3D) -> Dictionary:
	var out := {}
	for k in p:
		var val: Variant = p[k]
		if val is Vector3:
			out[k] = t.basis * val if k in VECTORS else t * val
		elif val is Array:
			out[k] = [val[0], t.basis * (val[1] as Vector3)]
		else:
			out[k] = val
	return out

static func _dir(a: Vector3, b: Vector3, w: float) -> Vector3:
	var na := a.normalized()
	var nb := b.normalized()
	if na.dot(nb) < -0.95:
		# Ngược hướng: xoay qua một trục phụ thay vì đi xuyên qua số 0.
		var axis := na.cross(Vector3.UP)
		if axis.length() < 0.1:
			axis = na.cross(Vector3.RIGHT)
		return na.rotated(axis.normalized(), PI * w)
	return na.slerp(nb, w) if na.cross(nb).length() > 0.001 else nb

static func mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for k in b:
		if not a.has(k):
			out[k] = b[k]
		elif k in VECTORS:
			out[k] = _dir(a[k], b[k], w)
		elif k in ANGLES:
			out[k] = lerp_angle(a[k], b[k], w)
		elif a[k] is Vector3 and b[k] is Vector3:
			out[k] = (a[k] as Vector3).lerp(b[k], w)
		else:
			out[k] = b[k] if w > 0.5 else a[k]
	return out

## Cộng độ lệch (hệ thế giới) vào một điểm.
static func nudge(p: Dictionary, key: String, offset: Vector3) -> void:
	if p.has(key) and p[key] is Vector3:
		p[key] += offset

## Thay các điểm bám [khoá, lệch] bằng toạ độ thật trên người đối thủ.
static func resolve(p: Dictionary, partner: Dictionary) -> void:
	for k in ["lhand", "rhand", "lfoot", "rfoot"]:
		if p[k] is Array:
			var target: Variant = partner[p[k][0]]
			if target is Array:
				target = partner.hip
			p[k] = (target as Vector3) + (p[k][1] as Vector3)

static func smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## Đẩy một điểm ra khỏi đầu và thân đối thủ (khối cầu + con nhộng).
static func push_out(point: Vector3, body: Dictionary, radius: float) -> Vector3:
	var head: Vector3 = body.head
	var up: Vector3 = (head - (body.hip as Vector3)).normalized()
	var skull := head + up * 0.06
	var away := point - skull
	var r := 0.11 + radius
	if away.length() < r:
		point = skull + (away.normalized() if away.length() > 0.001 else Vector3.UP) * r
	var closest := Geometry3D.get_closest_point_to_segment(point, body.hip, head - up * 0.2)
	away = point - closest
	r = 0.14 + radius
	if away.length() < r:
		point = closest + (away.normalized() if away.length() > 0.001 else Vector3.UP) * r
	return point
