class_name TakedownLibrary
## Tư thế then chốt CẶP ĐÔI của Double Leg, Single Leg, Body Lock và Sprawl (Task 16).
## Hệ toạ độ chung (cùng quy ước với GroundLibrary): người vật A ở +Z nhìn về -Z,
## người chống D ở -Z nhìn về +Z. Bên trái của D là +X, bên trái của A là -X.
## Mỗi khoá là [A, D]. Tay ghi [điểm, lệch] sẽ bám vào người kia.

const DOUBLE := "double"
const SINGLE := "single"
const BODYLOCK := "bodylock"
const TITLES := {"double": "Double Leg", "single": "Single Leg", "bodylock": "Body Lock"}

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func _p(head: Vector3, hip: Vector3, lhand: Variant, rhand: Variant, lknee: Vector3, rknee: Vector3, lfoot: Vector3, rfoot: Vector3, front: Vector3) -> Dictionary:
	return RigPose.make(head, hip, lhand, rhand, lknee, rknee, lfoot, rfoot, front)

# ---------- Lao vào (trong lúc engine đang chạy hành động) ----------

## Ba mốc ứng với tiến trình 0.30 / 0.65 / 1.00 của hành động.
static func entry(style: String) -> Array:
	match style:
		SINGLE:
			return _single_entry()
		BODYLOCK:
			return _bodylock_entry()
	return _double_entry()

static func _double_entry() -> Array:
	# Hạ trọng tâm.
	var a1 := _p(v(0.04, 1.16, 0.12), v(0, 0.60, 0.42), v(-0.16, 0.92, 0.02), v(0.16, 0.92, 0.02),
		v(-0.24, 0.42, -0.14), v(0.24, 0.30, 0.36), v(-0.17, 0.08, 0.12), v(0.20, 0.08, 0.68), v(0, -0.25, -1))
	var d1 := _p(v(0, 1.50, -0.36), v(0, 0.83, -0.46), v(-0.14, 1.26, -0.08), v(0.14, 1.26, -0.08),
		v(0.26, 0.46, -0.06), v(-0.28, 0.46, -0.40), v(0.20, 0.08, -0.18), v(-0.22, 0.08, -0.66), v(0, -0.1, 1))
	# Bước xâm nhập: đầu ép ra ngoài hông, hai tay vòng sau gối.
	var a2 := _p(v(0.30, 0.98, -0.18), v(0.04, 0.56, 0.20), ["rknee", v(-0.02, 0.0, -0.10)], ["lknee", v(0.02, 0.0, -0.10)],
		v(-0.10, 0.20, -0.30), v(0.26, 0.30, 0.24), v(-0.08, 0.08, -0.04), v(0.24, 0.08, 0.66), v(0, -0.35, -1))
	var d2 := _p(v(-0.02, 1.42, -0.34), v(0, 0.84, -0.50), ["chest", v(0.14, 0.06, 0.02)], ["chest", v(-0.12, 0.02, 0.06)],
		v(0.28, 0.46, -0.10), v(-0.30, 0.46, -0.44), v(0.22, 0.08, -0.20), v(-0.24, 0.08, -0.68), v(0, -0.3, 1))
	# Đẩy tới, giật gối về: D mất thăng bằng ra sau.
	var a3 := _p(v(0.30, 1.00, -0.40), v(0.06, 0.62, 0.00), ["rknee", v(-0.04, 0.02, -0.10)], ["lknee", v(0.04, 0.02, -0.10)],
		v(-0.16, 0.24, -0.34), v(0.24, 0.36, 0.14), v(-0.14, 0.08, -0.08), v(0.24, 0.08, 0.48), v(0, -0.2, -1))
	var d3 := _p(v(-0.08, 1.42, -0.74), v(0, 0.80, -0.62), ["chest", v(0.14, 0.04, 0.02)], v(-0.46, 1.20, -0.66),
		v(0.28, 0.54, -0.28), v(-0.30, 0.46, -0.52), v(0.24, 0.20, -0.26), v(-0.24, 0.08, -0.72), v(0, 0.2, 1))
	return [[a1, d1], [a2, d2], [a3, d3]]

static func _single_entry() -> Array:
	var a1 := _p(v(-0.04, 1.18, 0.10), v(0.02, 0.62, 0.40), v(-0.14, 0.94, 0.0), v(0.18, 0.90, 0.02),
		v(-0.24, 0.42, -0.14), v(0.24, 0.30, 0.36), v(-0.14, 0.08, 0.10), v(0.22, 0.08, 0.66), v(0, -0.25, -1))
	var d1 := _p(v(0, 1.50, -0.36), v(0, 0.84, -0.46), v(-0.14, 1.28, -0.08), v(0.14, 1.28, -0.08),
		v(0.24, 0.46, -0.06), v(-0.28, 0.46, -0.40), v(0.17, 0.08, -0.16), v(-0.20, 0.08, -0.64), v(0, -0.1, 1))
	# Bắt chân trước (chân trái của D), đầu áp phía trong.
	var a2 := _p(v(-0.10, 1.00, -0.14), v(0.10, 0.58, 0.20), ["lknee", v(0.10, -0.06, -0.06)], ["lknee", v(-0.08, -0.14, -0.04)],
		v(-0.06, 0.22, -0.20), v(0.30, 0.30, 0.20), v(-0.04, 0.08, 0.04), v(0.30, 0.08, 0.60), v(0.1, -0.35, -1))
	var d2 := _p(v(-0.08, 1.40, -0.34), v(-0.02, 0.84, -0.48), ["chest", v(0.04, 0.10, -0.02)], ["head", v(-0.10, -0.08, 0.02)],
		v(0.26, 0.48, -0.08), v(-0.28, 0.46, -0.42), v(0.18, 0.08, -0.12), v(-0.20, 0.08, -0.64), v(0, -0.25, 1))
	# Nhấc chân lên: D nhảy lò cò giữ thăng bằng, vịn vai và dang tay.
	var a3 := _p(v(-0.12, 1.22, -0.14), v(0.12, 0.76, 0.20), ["lknee", v(0.10, -0.06, 0.0)], ["lknee", v(-0.06, -0.14, 0.04)],
		v(-0.14, 0.46, -0.06), v(0.30, 0.42, 0.18), v(-0.10, 0.08, 0.08), v(0.34, 0.08, 0.54), v(0.1, -0.1, -1))
	var d3 := _p(v(-0.26, 1.41, -0.68), v(-0.08, 0.85, -0.56), ["head", v(0.14, -0.14, -0.04)], v(-0.66, 1.34, -0.34),
		v(0.26, 0.82, -0.14), v(-0.26, 0.48, -0.44), v(0.24, 0.62, 0.14), v(-0.20, 0.08, -0.62), v(0.25, 0.05, 1))
	return [[a1, d1], [a2, d2], [a3, d3]]

static func _bodylock_entry() -> Array:
	# Áp sát, hai tay luồn ra sau lưng.
	var a1 := _p(v(0.20, 1.50, -0.02), v(0, 0.82, 0.22), ["chest", v(0.20, -0.14, -0.10)], ["chest", v(-0.20, -0.14, -0.10)],
		v(-0.24, 0.48, -0.06), v(0.26, 0.46, 0.14), v(-0.20, 0.08, -0.08), v(0.25, 0.08, 0.34), v(0, -0.1, -1))
	var d1 := _p(v(-0.14, 1.52, -0.26), v(0, 0.86, -0.30), ["chest", v(0.18, 0.10, 0.02)], ["chest", v(-0.18, 0.10, 0.02)],
		v(0.24, 0.48, -0.14), v(-0.26, 0.46, -0.36), v(0.22, 0.08, -0.12), v(-0.24, 0.08, -0.52), v(0, 0, 1))
	# Khoá tay, hạ hông thấp hơn đối thủ.
	var a2 := _p(v(0.22, 1.34, -0.04), v(0, 0.70, 0.16), ["hip", v(-0.02, 0.16, -0.19)], ["hip", v(0.02, 0.16, -0.19)],
		v(-0.24, 0.42, -0.14), v(0.26, 0.40, 0.08), v(-0.14, 0.08, -0.20), v(0.26, 0.08, 0.30), v(0, -0.05, -1))
	var d2 := _p(v(-0.18, 1.52, -0.36), v(0, 0.87, -0.22), ["chest", v(0.20, 0.08, 0.0)], ["head", v(-0.08, -0.16, 0.0)],
		v(0.24, 0.50, -0.08), v(-0.26, 0.48, -0.30), v(0.24, 0.08, -0.12), v(-0.26, 0.08, -0.50), v(0, 0.1, 1))
	# Xoay hông, chêm chân sau gót đối thủ, kéo trọng tâm lệch sang bên.
	var a3 := _p(v(0.40, 1.28, -0.20), v(0.14, 0.74, 0.08), ["hip", v(-0.04, 0.16, -0.18)], ["hip", v(0.04, 0.16, -0.18)],
		v(0.06, 0.46, -0.24), v(0.38, 0.42, 0.02), v(0.10, 0.10, -0.34), v(0.36, 0.08, 0.20), v(-0.45, -0.1, -0.9))
	var d3 := _p(v(0.12, 1.40, -0.66), v(-0.06, 0.82, -0.32), ["chest", v(0.20, 0.06, 0.0)], v(-0.56, 1.14, -0.30),
		v(0.20, 0.50, -0.12), v(-0.32, 0.56, -0.16), v(0.24, 0.08, -0.16), v(-0.40, 0.26, -0.22), v(0.4, 0.3, 0.85))
	return [[a1, d1], [a2, d2], [a3, d3]]

# ---------- Quật xuống (sau khi engine báo thành công) ----------

## Hai mốc giữa tư thế lao vào và Guard của GroundLibrary.
static func fall(style: String) -> Array:
	match style:
		SINGLE:
			return _single_fall()
		BODYLOCK:
			return _bodylock_fall()
	return _double_fall()

## Chạm sàn chung: D ngã bằng mông rồi lưng, hai tay đập sàn đỡ ngã; A theo xuống bằng gối.
static func _landing(side: float) -> Array:
	var a := _p(v(0.22 * side, 0.86, -0.24), v(0.02, 0.46, 0.30), ["hip", v(-0.20, 0.06, 0.04)], ["hip", v(0.20, 0.06, 0.04)],
		v(-0.26, 0.10, 0.10), v(0.26, 0.10, 0.10), v(-0.22, 0.08, 0.56), v(0.22, 0.08, 0.56), v(0, -0.45, -0.9))
	var d := _p(v(-0.04 * side, 0.46, -0.72), v(0, 0.22, -0.08), v(0.52, 0.09, -0.40), v(-0.52, 0.09, -0.40),
		v(0.40, 0.58, 0.18), v(-0.40, 0.58, 0.18), v(0.46, 0.20, 0.50), v(-0.46, 0.20, 0.50), v(0, 0.9, 0.45))
	return [a, d]

static func _double_fall() -> Array:
	# Nhấc hai chân khỏi sàn, dồn vai tới.
	var a := _p(v(0.32, 1.02, -0.48), v(0.06, 0.66, -0.02), ["rknee", v(-0.04, 0.0, -0.08)], ["lknee", v(0.04, 0.0, -0.08)],
		v(-0.22, 0.34, -0.30), v(0.26, 0.40, 0.14), v(-0.16, 0.08, -0.04), v(0.24, 0.08, 0.44), v(0, -0.35, -0.94))
	var d := _p(v(-0.08, 1.02, -0.98), v(0, 0.64, -0.46), v(0.50, 0.82, -0.82), v(-0.50, 0.82, -0.82),
		v(0.34, 0.68, -0.06), v(-0.34, 0.68, -0.06), v(0.38, 0.34, 0.20), v(-0.38, 0.34, 0.20), v(0, 0.55, 0.83))
	return [[a, d], _landing(1.0)]

static func _single_fall() -> Array:
	# Quét chân trụ trong khi vẫn giữ chân bị bắt.
	var a := _p(v(-0.12, 1.10, -0.30), v(0.12, 0.68, 0.10), ["lknee", v(0.09, -0.04, 0.0)], ["lknee", v(-0.08, -0.10, 0.02)],
		v(-0.20, 0.30, -0.28), v(0.32, 0.38, 0.14), v(-0.20, 0.08, -0.34), v(0.34, 0.08, 0.50), v(-0.15, -0.2, -0.97))
	var d := _p(v(-0.30, 1.04, -0.94), v(-0.08, 0.60, -0.46), ["head", v(0.16, -0.16, -0.02)], v(-0.68, 0.40, -0.70),
		v(0.28, 0.74, -0.06), v(-0.34, 0.56, -0.12), v(0.30, 0.52, 0.26), v(-0.36, 0.24, -0.20), v(0.35, 0.45, 0.82))
	var land := _landing(-0.6)
	land[1].rhand = v(-0.54, 0.09, -0.34)
	return [[a, d], land]

static func _bodylock_fall() -> Array:
	# Nhấc nhẹ và xoay người đối thủ qua chân chêm.
	var a := _p(v(0.34, 1.16, -0.40), v(0.10, 0.70, -0.04), ["hip", v(-0.06, 0.16, -0.16)], ["hip", v(0.06, 0.16, -0.16)],
		v(-0.06, 0.42, -0.30), v(0.40, 0.36, -0.02), v(0.02, 0.09, -0.26), v(0.38, 0.08, 0.26), v(-0.3, -0.35, -0.9))
	var d := _p(v(-0.14, 0.98, -0.90), v(-0.04, 0.60, -0.36), ["chest", v(0.20, 0.06, 0.0)], v(-0.62, 0.50, -0.62),
		v(0.30, 0.62, -0.06), v(-0.38, 0.66, -0.04), v(0.30, 0.20, 0.10), v(-0.42, 0.38, 0.14), v(0.25, 0.6, 0.76))
	var land := _landing(1.0)
	land[0].lhand = ["hip", v(-0.04, 0.14, -0.12)]
	return [[a, d], land]

# ---------- Sprawl và đẩy ra ----------

## Mốc [giây, A, D] sau khi engine báo CHẶN ĐƯỢC. Mốc đầu là tư thế đang có,
## mốc cuối (SPRAWL_TIME) là thế đứng thật của hai người.
const SPRAWL_TIME := 1.45

static func sprawl(style: String) -> Array:
	var full := GroundLibrary.sprawl()
	var a: Dictionary = full[0]
	var d: Dictionary = full[1]
	# D hạ hông, hai chân bật ra sau (đang trên không).
	var a1 := _p(v(0.04, 0.80, -0.16), v(0.02, 0.54, 0.34), ["hip", v(0.18, -0.12, 0.08)], ["hip", v(-0.18, -0.12, 0.08)],
		v(-0.20, 0.14, 0.14), v(0.24, 0.30, 0.34), v(-0.20, 0.08, 0.40), v(0.24, 0.08, 0.74), v(0, -0.5, -0.85))
	var d1 := _p(v(0, 1.10, 0.0), v(0, 0.66, -0.50), ["chest", v(0.20, 0.0, 0.04)], ["chest", v(-0.20, 0.0, 0.04)],
		v(0.32, 0.36, -0.58), v(-0.32, 0.36, -0.58), v(0.32, 0.22, -0.84), v(-0.32, 0.22, -0.84), v(0, -0.45, 0.9))
	if style == SINGLE:
		# Trước tiên giật chân bị bắt ra khỏi tay đối thủ.
		d1.lfoot = v(0.26, 0.30, -0.66)
		d1.lknee = v(0.34, 0.52, -0.40)
		d1.rfoot = v(-0.26, 0.08, -0.72)
	# Đè nặng: hông D ép xuống, A bị ghì gần sát sàn.
	var a2: Dictionary = a.duplicate()
	var d2: Dictionary = d.duplicate()
	var a3: Dictionary = a.duplicate()
	var d3: Dictionary = d.duplicate()
	a3.head = a.head + v(0, -0.05, 0.02)
	a3.chest = (a3.hip as Vector3).lerp(a3.head, 0.65)
	d3.hip = d.hip + v(0, -0.07, 0.02)
	d3.chest = (d3.hip as Vector3).lerp(d3.head, 0.65)
	# Đẩy vai đối thủ ra, thu chân về.
	var a4 := _p(v(0.02, 0.92, 0.14), v(0, 0.50, 0.52), v(-0.24, 0.62, 0.14), v(0.24, 0.62, 0.14),
		v(-0.24, 0.10, 0.34), v(0.26, 0.42, 0.34), v(-0.22, 0.08, 0.78), v(0.24, 0.08, 0.46), v(0, -0.2, -1))
	var d4 := _p(v(0, 1.20, -0.20), v(0, 0.70, -0.56), ["chest", v(0.20, 0.06, -0.04)], ["chest", v(-0.20, 0.06, -0.04)],
		v(0.28, 0.44, -0.40), v(-0.30, 0.36, -0.60), v(0.24, 0.20, -0.56), v(-0.26, 0.08, -0.86), v(0, -0.2, 1))
	return [[0.18, a1, d1], [0.42, a2, d2], [0.78, a3, d3], [1.08, a4, d4]]
