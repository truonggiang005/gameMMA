class_name Strikes
## Hoạt ảnh đòn đứng: chuẩn bị -> vung đòn -> chạm -> thu về.
## Thời gian lấy nguyên từ MoveData của Combat Engine, ở đây chỉ quyết định hình dáng.

## reach: khoảng vai-đích mà thân người lao vào để đạt (nhỏ = đứng sát hơn, khuỷu gập hơn).
## load: tỉ lệ thời gian lấy đà trong pha startup. twist / hip_twist: góc xoay vai / hông khi chạm.
const STYLES := {
	"jab": {"limb": "lhand", "reach": 0.66, "load": 0.25, "twist": -0.60, "hip_twist": -0.45, "head": Vector3(0.02, -0.02, -0.09), "hip": Vector3(0, -0.01, -0.06)},
	"cross": {"limb": "rhand", "reach": 0.72, "load": 0.35, "twist": 0.70, "hip_twist": 0.35, "head": Vector3(-0.07, -0.05, -0.17), "hip": Vector3(-0.03, -0.03, -0.10)},
	"hook": {"limb": "lhand", "reach": 0.40, "load": 0.45, "twist": 0.45, "hip_twist": 0.20, "head": Vector3(0.08, -0.05, -0.10), "hip": Vector3(0.03, -0.05, -0.06)},
	"right_hook": {"limb": "rhand", "reach": 0.40, "load": 0.45, "twist": 0.75, "hip_twist": 0.45, "head": Vector3(-0.09, -0.05, -0.12), "hip": Vector3(-0.03, -0.05, -0.08)},
	"uppercut": {"limb": "rhand", "reach": 0.46, "load": 0.50, "twist": 0.45, "hip_twist": 0.20, "head": Vector3(-0.04, 0.0, -0.09), "hip": Vector3(0, 0.02, -0.09)},
	"low_kick": {"limb": "rfoot", "load": 0.45, "twist": 0.35, "hip_twist": 0.85, "head": Vector3(-0.12, -0.08, 0.06), "hip": Vector3(-0.08, -0.07, -0.14)},
	"body_kick": {"limb": "rfoot", "load": 0.50, "twist": 0.45, "hip_twist": 1.15, "head": Vector3(-0.16, -0.06, 0.20), "hip": Vector3(-0.08, 0.0, -0.14)},
	"head_kick": {"limb": "rfoot", "load": 0.55, "twist": 0.50, "hip_twist": 1.25, "head": Vector3(-0.24, -0.12, 0.34), "hip": Vector3(-0.08, 0.02, -0.12)},
	"front_kick": {"limb": "rfoot", "load": 0.55, "twist": -0.05, "hip_twist": 0.30, "head": Vector3(0, -0.02, 0.22), "hip": Vector3(-0.02, 0.01, -0.14)},
}

## Tên đòn của engine -> kiểu hoạt ảnh.
const BY_TITLE := {"Jab": "jab", "Cross": "cross", "Hook": "hook", "Uppercut": "uppercut", "Đá thấp": "low_kick", "Đá tạt sườn": "body_kick", "Đá đầu": "head_kick"}

## Đòn đã dựng hoạt ảnh nhưng Combat Engine chưa có: thời gian chỉ dùng để xem thử.
const DEMO_TIMING := {"right_hook": [0.30, 0.10, 0.38], "uppercut": [0.30, 0.10, 0.38], "front_kick": [0.36, 0.10, 0.42]}

## Phần thân được duỗi ra: 0 = thế thủ, 1 = chạm đích.
static func extension(style: String, t: float, startup: float, active: float, recovery: float) -> float:
	var wind: float = STYLES[style].load * startup
	if t < wind:
		return 0.0
	if t < startup:
		return pow((t - wind) / (startup - wind), 1.6)
	if t < startup + active:
		return 1.0
	return 1.0 - RigPose.smooth((t - startup - active) / recovery)

static func load_amount(style: String, t: float, startup: float) -> float:
	var wind: float = STYLES[style].load * startup
	if t < wind:
		return sin(t / wind * PI * 0.5)
	return 1.0 - clampf((t - wind) / maxf(startup - wind, 0.01), 0.0, 1.0)

static func _bez(a: Vector3, c: Vector3, b: Vector3, u: float) -> Vector3:
	return a.lerp(c, u).lerp(c.lerp(b, u), u)

## Áp đòn vào tư thế cục bộ p. contact: điểm chạm (cục bộ). Trả về tiến độ duỗi 0..1.
static func apply(p: Dictionary, style: String, t: float, startup: float, active: float, recovery: float, contact: Vector3) -> float:
	var s: Dictionary = STYLES[style]
	var limb: String = s.limb
	var k := extension(style, t, startup, active, recovery)
	var wind := load_amount(style, t, startup)
	var retracting := t > startup + active
	var kick := limb.ends_with("foot")
	# Lấy đà: xoay ngược chiều đòn, hạ trọng tâm.
	var base_twist: float = p.twist
	var base_hip: float = p.hip_twist
	p.twist = lerpf(base_twist - (s.twist - base_twist) * 0.22 * wind, s.twist, k)
	p.hip_twist = lerpf(base_hip - (s.hip_twist - base_hip) * 0.2 * wind, s.hip_twist, minf(1.0, k * 1.35))
	p.head += (s.head as Vector3) * k
	p.hip += (s.hip as Vector3) * k
	p.head.y -= 0.03 * wind
	p.hip.y -= (0.10 if style == "uppercut" else 0.035) * wind
	p.chest = (p.hip as Vector3).lerp(p.head, 0.65)
	var start: Vector3 = p[limb]
	var chamber := start
	var ctrl := start.lerp(contact, 0.5)
	match style:
		"jab":
			chamber += Vector3(0, -0.01, 0.03)
		"cross":
			chamber += Vector3(0.04, -0.02, 0.06)
			ctrl += Vector3(0.03, 0.03, 0)
		"hook":
			chamber += Vector3(-0.12, -0.04, 0.05)
			ctrl = contact + Vector3(-0.52, 0.0, 0.20)
		"right_hook":
			chamber += Vector3(0.12, -0.04, 0.05)
			ctrl = contact + Vector3(0.52, 0.0, 0.20)
		"uppercut":
			chamber = Vector3(0.16, 1.12, -0.18)
			ctrl = Vector3(contact.x + 0.05, contact.y - 0.42, contact.z + 0.02)
		"low_kick":
			chamber = Vector3(0.42, 0.34, 0.16)
			ctrl = contact + Vector3(0.50, 0.14, 0.10)
		"body_kick":
			chamber = Vector3(0.44, 0.62, 0.14)
			ctrl = contact + Vector3(0.62, -0.02, 0.18)
		"head_kick":
			chamber = Vector3(0.44, 0.78, 0.08)
			ctrl = contact + Vector3(0.66, -0.20, 0.22)
		"front_kick":
			chamber = Vector3(0.10, 0.62, -0.16)
			ctrl = Vector3(0.05, contact.y - 0.08, contact.z + 0.34)
	var at := start
	if t < startup:
		var load_t: float = s.load * startup
		if t < load_t:
			at = start.lerp(chamber, RigPose.smooth(t / load_t))
		else:
			at = _bez(chamber, ctrl, contact, k)
	elif not retracting:
		at = contact
	else:
		# Thu đòn: gập tay/gối kéo về đúng thế thủ, không đi lại đường vung.
		var u := RigPose.smooth((t - startup - active) / recovery)
		var back := chamber if kick else start.lerp(contact, 0.45) + Vector3(0, -0.03, 0)
		at = _bez(contact, back, start, u)
	p[limb] = at
	var reach_up := maxf(k, wind * 0.6)
	match style:
		"hook":
			p.lelbow = (p.lelbow as Vector3).lerp(Vector3(-1.0, 0.05, 0.15), maxf(k, wind))
		"right_hook":
			p.relbow = (p.relbow as Vector3).lerp(Vector3(1.0, 0.05, 0.15), maxf(k, wind))
		"uppercut":
			p.relbow = (p.relbow as Vector3).lerp(Vector3(0.3, -1.0, 0.2), reach_up)
		"jab", "cross":
			var key := "lelbow" if limb == "lhand" else "relbow"
			var side := -1.0 if limb == "lhand" else 1.0
			p[key] = (p[key] as Vector3).lerp(Vector3(side * 0.6, -0.6, 0), k)
	if kick:
		var bend := maxf(k, maxf(wind, 1.0 - clampf((t - startup - active) / recovery, 0.0, 1.0) if retracting else 0.0))
		var knee_dir := Vector3(0.75, 0.55, -0.35) if style != "front_kick" else Vector3(0, 1.0, -0.4)
		var socket: Vector3 = p.hip + Vector3(0.11, 0, 0)
		var normal: Vector3 = (socket + at) * 0.5 + knee_dir.normalized() * 0.4
		p.rknee = (p.rknee as Vector3).lerp(normal, clampf(bend * 1.4, 0.0, 1.0))
		# Chân trụ xoay gót, tay đối diện vung giữ thăng bằng.
		var swing := maxf(k, wind * 0.5)
		if style != "front_kick":
			p.lknee += Vector3(-0.22, 0, 0.05) * swing
			p.rhand = (p.rhand as Vector3).lerp(Vector3(0.44, p.head.y - 0.52, 0.12), swing)
		p.lhand = (p.lhand as Vector3).lerp(p.head + Vector3(-0.05, -0.10, -0.26), swing)
	elif limb == "rhand":
		# Đấm tay sau: kiễng gót chân sau để đẩy hông.
		p.rfoot += Vector3(-0.02, 0.07, -0.04) * k
		p.rknee += Vector3(-0.16, -0.06, -0.10) * k
		p.lhand = (p.lhand as Vector3).lerp(p.head + Vector3(-0.09, -0.08, -0.13), maxf(k, wind))
	else:
		p.lknee += Vector3(0.06, -0.04, -0.06) * k
		p.rhand = (p.rhand as Vector3).lerp(p.head + Vector3(0.09, -0.08, -0.12), maxf(k, wind))
	return k
