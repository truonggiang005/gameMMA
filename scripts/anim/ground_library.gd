class_name GroundLibrary
## Tư thế cặp đôi khi vật. Hệ toạ độ chung của địa chiến: người dưới nằm quay đầu về -Z,
## người trên nhìn về -Z. Khi nằm ngửa, bên TRÁI của người dưới là +X.
## Mỗi mục trả về [người trên, người dưới].

const U := Vector3.UP
const D := Vector3.DOWN
const F := Vector3(0, 0, -1)
const B := Vector3(0, 0, 1)

static func _p(head: Vector3, hip: Vector3, lhand: Variant, rhand: Variant, lknee: Vector3, rknee: Vector3, lfoot: Variant, rfoot: Variant, front: Vector3) -> Dictionary:
	return RigPose.make(head, hip, lhand, rhand, lknee, rknee, lfoot, rfoot, front)

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

# ---------- Năm vị trí của Combat Engine ----------

## open: 0 = khép guard (vắt chéo cổ chân), 1 = mở guard (bàn chân đạp vào hông).
static func guard(open: float) -> Array:
	var top := _p(v(0, 0.92, -0.04), v(0, 0.40, 0.40), ["chest", v(0.13, 0.13, 0.02)], ["chest", v(-0.13, 0.13, 0.02)],
		v(-0.26, 0.09, 0.14), v(0.26, 0.09, 0.14), v(-0.22, 0.08, 0.60), v(0.22, 0.08, 0.60), v(0, -0.55, -0.83))
	var closed := _p(v(0, 0.17, -0.66), v(0, 0.17, 0.10), ["rhand", v(0.02, 0.02, 0.0)], ["lhand", v(-0.02, 0.02, 0.0)],
		v(0.42, 0.52, 0.30), v(-0.42, 0.52, 0.30), v(-0.06, 0.40, 0.66), v(0.06, 0.50, 0.66), U)
	var opened := _p(v(0, 0.19, -0.66), v(0, 0.18, 0.06), ["rhand", v(0.0, 0.02, 0.0)], ["lhand", v(0.0, 0.02, 0.0)],
		v(0.30, 0.64, 0.14), v(-0.30, 0.64, 0.14), ["hip", v(0.19, 0.02, -0.10)], ["hip", v(-0.19, 0.02, -0.10)], U)
	return [top, RigPose.mix(closed, opened, open)]

static func half() -> Array:
	var top := _p(v(-0.20, 0.60, -0.44), v(0.10, 0.34, 0.20), ["head", v(-0.13, 0.00, 0.02)], ["chest", v(-0.26, -0.02, 0.02)],
		v(-0.40, 0.09, 0.14), v(0.30, 0.12, 0.30), v(-0.44, 0.08, 0.60), v(0.34, 0.09, 0.72), v(0, -0.9, -0.45))
	var bottom := _p(v(0.04, 0.17, -0.68), v(0, 0.17, 0.08), ["hip", v(-0.14, 0.08, -0.18)], ["chest", v(-0.12, -0.04, 0.02)],
		v(0.34, 0.50, 0.30), v(-0.02, 0.26, 0.46), v(0.34, 0.09, 0.56), v(0.36, 0.20, 0.54), v(-0.25, 1, 0))
	return [top, bottom]

static func side() -> Array:
	var top := _p(v(-0.36, 0.48, -0.44), v(0.46, 0.32, -0.34), ["hip", v(-0.16, -0.02, -0.14)], ["head", v(-0.06, -0.02, -0.04)],
		v(0.56, 0.09, -0.06), v(0.56, 0.09, -0.62), v(0.98, 0.08, 0.02), v(0.98, 0.08, -0.70), D)
	var bottom := _p(v(-0.02, 0.17, -0.70), v(0, 0.17, 0.06), ["hip", v(0.30, 0.12, -0.34)], ["head", v(0.02, 0.06, 0.12)],
		v(0.22, 0.44, 0.34), v(-0.22, 0.44, 0.34), v(0.24, 0.09, 0.60), v(-0.24, 0.09, 0.60), U)
	return [top, bottom]

static func mount() -> Array:
	var top := _p(v(0, 1.03, -0.20), v(0, 0.40, 0.02), ["chest", v(0.11, 0.16, 0.02)], ["chest", v(-0.11, 0.16, 0.02)],
		v(-0.34, 0.09, -0.20), v(0.34, 0.09, -0.20), v(-0.30, 0.08, 0.28), v(0.30, 0.08, 0.28), v(0, -0.35, -0.94))
	var bottom := _p(v(0, 0.17, -0.70), v(0, 0.17, 0.06), ["hip", v(0.20, 0.04, -0.06)], ["hip", v(-0.20, 0.04, -0.06)],
		v(0.16, 0.42, 0.42), v(-0.16, 0.42, 0.42), v(0.20, 0.09, 0.58), v(-0.20, 0.09, 0.58), U)
	return [top, bottom]

static func back() -> Array:
	var top := _p(v(0.19, 0.95, 0.10), v(0, 0.22, 0.34), ["chest", v(0.02, -0.02, -0.17)], ["chest", v(-0.04, 0.12, -0.16)],
		v(-0.46, 0.34, 0.02), v(0.46, 0.34, 0.02), v(-0.14, 0.14, -0.20), v(0.14, 0.14, -0.20), F)
	var bottom := _p(v(-0.05, 0.90, -0.14), v(0, 0.19, 0.04), ["rhand", v(-0.02, -0.02, -0.03)], ["rhand", v(0.02, -0.08, -0.03)],
		v(-0.24, 0.42, -0.36), v(0.24, 0.42, -0.36), v(-0.28, 0.09, -0.72), v(0.28, 0.09, -0.72), F)
	return [top, bottom]

static func position(pos: int, open := 0.0) -> Array:
	match pos:
		0:
			return guard(open)
		1:
			return half()
		2:
			return side()
		3:
			return mount()
	return back()

# ---------- Khoá siết. s: độ sâu 0..1 ----------

static func rear_naked(s: float) -> Array:
	var lean := v(0, -0.07, 0.14) * s
	var top := _p(v(0.17, 0.94, 0.06) + lean, v(0, 0.22, 0.34), ["head", v(0.05, 0.02, 0.15)], ["head", v(-0.13, -0.15, -0.07)],
		v(-0.44, 0.34, 0.0), v(0.44, 0.34, 0.0), v(-0.12, 0.15, -0.24), v(0.12, 0.15, -0.24), F)
	top.relbow = v(0.1, -0.5, -1.0)
	var bottom := _p(v(-0.04, 0.90, -0.12) + lean * 1.2, v(0, 0.19, 0.04), ["rhand", v(-0.05, 0.0, -0.05)], ["rhand", v(0.07, -0.01, -0.04)],
		v(-0.24, 0.42, -0.36), v(0.24, 0.42, -0.36), v(-0.30, 0.09, -0.74), v(0.30, 0.09, -0.74), F)
	return [top, bottom]

## Người DƯỚI khoá: hai chân kẹp đầu và một tay người trên.
static func triangle(s: float) -> Array:
	var top := _p(v(0.04, 0.74 - 0.12 * s, -0.08), v(0, 0.40, 0.44), ["hip", v(0.20, 0.06, 0.06)], ["chest", v(-0.16, 0.04, 0.10)],
		v(-0.30, 0.09, 0.22), v(0.30, 0.09, 0.22), v(-0.24, 0.08, 0.66), v(0.24, 0.08, 0.66), v(0, -0.7, -0.7))
	var bottom := _p(v(0, 0.14, -0.56), v(0, 0.34 + 0.10 * s, 0.10), ["head", v(0.05, 0.07, -0.02)], ["head", v(-0.05, 0.07, -0.02)],
		v(0.36, 0.86, 0.06), v(-0.36, 0.78 - 0.04 * s, 0.10), v(-0.14, 0.80 - 0.10 * s, 0.10), v(0.02, 0.66 - 0.06 * s, 0.30), U)
	return [top, bottom]

## Người TRÊN ngã ngửa ra, hai chân vắt qua thân, kéo thẳng tay người dưới.
static func armbar(s: float) -> Array:
	var wrist := v(0.60 + 0.12 * s, 0.52 - 0.10 * s, -0.44)
	var top := _p(v(0.98, 0.34 - 0.14 * s, -0.42), v(0.36, 0.20 + 0.10 * s, -0.42), ["lhand", v(0.02, 0.02, 0.06)], ["lhand", v(0.02, 0.02, -0.06)],
		v(0.06, 0.50, -0.18), v(0.06, 0.50, -0.68), v(-0.34, 0.26, -0.16), v(-0.32, 0.30, -0.70), U)
	var bottom := _p(v(-0.02, 0.17, -0.68), v(0, 0.18, 0.08), wrist, ["lhand", v(-0.10, -0.02, 0.02)],
		v(0.20, 0.50, 0.32), v(-0.20, 0.50, 0.32), v(0.24, 0.09, 0.58), v(-0.24, 0.09, 0.58), U)
	bottom.lelbow = v(0, -1, 0)
	return [top, bottom]

## Khoá vai: tay bị bẻ ra sau (kimura) hoặc ép lên phía đầu (americana).
static func kimura(s: float) -> Array:
	var wrist := v(0.46, 0.16 + 0.04 * s, -0.36 - 0.26 * s)
	var top := _p(v(0.22, 0.60, -0.48), v(0.06, 0.34, 0.18), ["lhand", v(0.02, 0.03, 0.0)], ["lhand", v(-0.10, 0.04, -0.06)],
		v(-0.30, 0.09, 0.08), v(0.34, 0.09, 0.22), v(-0.36, 0.08, 0.56), v(0.40, 0.09, 0.66), v(0.25, -0.9, -0.3))
	var bottom := _p(v(-0.04, 0.17, -0.68), v(0, 0.17, 0.08), wrist, ["lhand", v(-0.10, 0.02, 0.06)],
		v(0.30, 0.50, 0.32), v(-0.04, 0.26, 0.46), v(0.30, 0.09, 0.58), v(0.36, 0.20, 0.54), U)
	bottom.lelbow = v(1, 0.4, 0.2)
	return [top, bottom]

static func americana(s: float) -> Array:
	var pair := kimura(0.0)
	var wrist := v(0.40, 0.10, -0.82 + 0.20 * s)
	pair[1].lhand = wrist
	pair[1].lelbow = v(1, 0.1, 0.4)
	pair[0].head = v(0.02, 0.60, -0.50)
	pair[0].chest = (pair[0].hip as Vector3).lerp(pair[0].head, 0.65)
	pair[0].lhand = ["lhand", v(0.0, 0.05, 0.0)]
	pair[0].rhand = ["lhand", v(-0.14, 0.02, 0.10)]
	return pair

## Siết tay-cổ: ép vai và đầu vào cổ, hai tay khoá quanh.
static func arm_triangle(s: float) -> Array:
	var pair := side()
	pair[0].head = v(-0.24, 0.34 - 0.08 * s, -0.66)
	pair[0].hip = v(0.48, 0.30, -0.36)
	pair[0].chest = (pair[0].hip as Vector3).lerp(pair[0].head, 0.65)
	pair[0].lhand = ["head", v(-0.14, -0.05, 0.06)]
	pair[0].rhand = ["head", v(-0.10, -0.05, -0.08)]
	pair[1].rhand = ["head", v(0.14, 0.14, 0.0)]
	pair[1].lhand = ["head", v(-0.02, 0.20, 0.12)]
	return pair

## Người DƯỚI kẹp cổ người trên vào nách (guillotine) trong closed guard.
static func guillotine(s: float) -> Array:
	var pair := guard(0.0)
	var top: Dictionary = pair[0]
	top.head = v(-0.14, 0.44 - 0.08 * s, -0.30)
	top.hip = v(0, 0.42, 0.42)
	top.chest = (top.hip as Vector3).lerp(top.head, 0.65)
	top.lhand = v(-0.38, 0.08, -0.16)
	top.rhand = ["hip", v(-0.20, 0.10, -0.10)]
	var bottom: Dictionary = pair[1]
	bottom.head = v(0.10, 0.34 + 0.06 * s, -0.54)
	bottom.chest = (bottom.hip as Vector3).lerp(bottom.head, 0.65)
	bottom.lhand = ["head", v(0.06, -0.13, -0.02)]
	bottom.rhand = ["head", v(-0.04, -0.14, 0.02)]
	return pair

static func submission(sub_name: String, s: float) -> Array:
	if "RNC" in sub_name:
		return rear_naked(s)
	if "Triangle)" in sub_name and "Arm" not in sub_name:
		return triangle(s)
	if "Arm Triangle" in sub_name:
		return arm_triangle(s)
	if "Armbar" in sub_name:
		return armbar(s)
	if "Kimura" in sub_name:
		return kimura(s)
	if "Americana" in sub_name:
		return americana(s)
	if "Guillotine" in sub_name:
		return guillotine(s)
	return triangle(s)

# ---------- Tư thế trung gian cho chuyển tiếp ----------

static func turtle() -> Array:
	var top := _p(v(0.08, 0.90, -0.14), v(0, 0.56, 0.36), ["chest", v(0.20, -0.02, -0.04)], ["chest", v(-0.20, -0.02, -0.04)],
		v(-0.34, 0.09, 0.34), v(0.34, 0.09, 0.34), v(-0.36, 0.08, 0.76), v(0.36, 0.08, 0.76), v(0, -0.8, -0.6))
	var bottom := _p(v(0, 0.40, -0.56), v(0, 0.44, 0.10), v(-0.18, 0.07, -0.50), v(0.18, 0.07, -0.50),
		v(-0.20, 0.09, 0.12), v(0.20, 0.09, 0.12), v(-0.22, 0.08, 0.56), v(0.22, 0.08, 0.56), D)
	return [top, bottom]

## Bắc cầu: người dưới đẩy hông lên, người trên mất thăng bằng.
static func bridge() -> Array:
	var pair := mount()
	pair[1].hip = v(0.05, 0.44, 0.10)
	pair[1].head = v(-0.02, 0.15, -0.64)
	pair[1].chest = v(0.02, 0.32, -0.30)
	pair[1].lknee = v(0.22, 0.52, 0.46)
	pair[1].rknee = v(-0.22, 0.52, 0.46)
	pair[1].lhand = ["hip", v(0.16, -0.06, 0.0)]
	pair[1].rhand = ["hip", v(-0.16, -0.06, 0.0)]
	pair[0].hip = v(0.08, 0.66, -0.12)
	pair[0].head = v(0.20, 1.02, -0.52)
	pair[0].chest = (pair[0].hip as Vector3).lerp(pair[0].head, 0.65)
	pair[0].lhand = v(-0.20, 0.07, -0.78)
	pair[0].rhand = v(0.46, 0.07, -0.70)
	return pair

## Shrimp: người dưới nghiêng người, đẩy hông ra xa, chen gối vào.
static func shrimp() -> Array:
	var pair := side()
	pair[1].hip = v(-0.22, 0.20, 0.16)
	pair[1].head = v(0.04, 0.20, -0.62)
	pair[1].chest = (pair[1].hip as Vector3).lerp(pair[1].head, 0.65)
	pair[1].front = v(0.8, 0.6, 0).normalized()
	pair[1].lknee = v(0.20, 0.34, -0.06)
	pair[1].rknee = v(-0.26, 0.30, 0.46)
	pair[1].lfoot = v(0.04, 0.16, 0.30)
	pair[1].rfoot = v(-0.04, 0.09, 0.66)
	pair[1].lhand = ["hip", v(-0.22, 0.04, -0.04)]
	pair[1].rhand = ["chest", v(-0.04, -0.12, 0.02)]
	pair[0].hip = v(0.52, 0.44, -0.30)
	pair[0].head = v(-0.26, 0.58, -0.46)
	pair[0].chest = (pair[0].hip as Vector3).lerp(pair[0].head, 0.65)
	return pair

## Đang lật: hai người cùng nghiêng sang một bên.
static func rolling() -> Array:
	var top := _p(v(0.46, 0.46, -0.30), v(0.40, 0.34, 0.34), ["chest", v(-0.02, 0.04, 0.02)], ["hip", v(0.0, 0.10, -0.10)],
		v(0.20, 0.14, 0.16), v(0.62, 0.50, 0.14), v(0.10, 0.09, 0.56), v(0.66, 0.09, 0.50), v(-1, 0, -0.2))
	var bottom := _p(v(0.04, 0.34, -0.56), v(0.02, 0.36, 0.14), ["chest", v(0.04, -0.06, 0.0)], ["head", v(-0.08, -0.04, 0.0)],
		v(0.24, 0.16, 0.44), v(0.34, 0.62, 0.36), v(0.20, 0.09, 0.72), v(0.56, 0.36, 0.56), v(1, 0.3, 0))
	return [top, bottom]

## Đứng dậy kỹ thuật: chống một tay, rút chân ra sau. Trả về một tư thế (người nhìn về -Z).
static func tech_stand(z: float) -> Dictionary:
	return _p(v(0.04, 0.92, z - 0.10), v(0.02, 0.46, z + 0.14), v(-0.14, 0.88, z - 0.34), v(0.34, 0.07, z + 0.40),
		v(-0.24, 0.52, z - 0.28), v(0.14, 0.09, z + 0.20), v(-0.22, 0.08, z - 0.24), v(0.16, 0.09, z + 0.58), v(0, -0.2, -1))

# ---------- Takedown (người phòng thủ đứng ở -Z, nhìn về +Z) ----------

## single: bắt một chân (single leg), ngược lại ôm cả hai (double leg).
static func shot(single: bool) -> Array:
	var top := _p(v(0.20, 0.96, -0.04), v(0.04, 0.60, 0.36), ["hip", v(0.17, -0.20, 0.04)], ["hip", v(-0.17, -0.20, 0.04)],
		v(-0.22, 0.16, -0.06), v(0.24, 0.30, 0.34), v(-0.24, 0.09, 0.18), v(0.28, 0.10, 0.80), v(0, -0.3, -1))
	var bottom := _p(v(-0.04, 1.44, -0.52), v(0, 0.88, -0.26), ["head", v(0.02, -0.10, 0.06)], ["chest", v(-0.10, 0.10, 0.12)],
		v(0.20, 0.48, -0.30), v(-0.20, 0.48, -0.36), v(0.22, 0.08, -0.22), v(-0.24, 0.08, -0.56), B)
	if single:
		top.lhand = ["lknee", v(0.06, 0.02, 0.06)]
		top.rhand = ["lknee", v(-0.04, -0.06, 0.08)]
		bottom.lfoot = v(0.14, 0.52, 0.22)
		bottom.lknee = v(0.20, 0.70, 0.0)
		bottom.hip = v(0, 0.86, -0.32)
		top.head = v(0.26, 1.10, 0.06)
		top.hip = v(0.04, 0.68, 0.40)
		top.chest = (top.hip as Vector3).lerp(top.head, 0.65)
	return [top, bottom]

static func lift(single: bool) -> Array:
	var top := _p(v(0.14 if single else 0.06, 0.98, -0.12), v(0, 0.56, 0.36), ["hip", v(0.18, -0.10, 0.06)], ["hip", v(-0.18, -0.10, 0.06)],
		v(-0.24, 0.09, 0.06), v(0.26, 0.20, 0.30), v(-0.26, 0.09, 0.50), v(0.30, 0.09, 0.66), v(0, -0.4, -0.9))
	var bottom := _p(v(0, 0.80, -0.66), v(0, 0.56, -0.02), v(0.44, 0.34, -0.60), ["chest", v(-0.06, 0.10, 0.10)],
		v(0.28, 0.66, 0.34), v(-0.28, 0.58, 0.30), v(0.30, 0.30, 0.56), v(-0.30, 0.22, 0.50), v(0, 0.75, 0.66))
	if single:
		# Một chân bị giữ cao, chân trụ còn trên sàn thì bị quét.
		top.head = v(0.24, 1.22, -0.08)
		top.hip = v(0.04, 0.80, 0.30)
		top.chest = (top.hip as Vector3).lerp(top.head, 0.65)
		top.lhand = ["lknee", v(0.08, -0.02, 0.04)]
		top.rhand = ["lknee", v(-0.08, -0.08, 0.04)]
		top.rknee = v(0.22, 0.48, 0.14)
		bottom.head = v(-0.04, 1.14, -0.80)
		bottom.hip = v(0, 0.70, -0.30)
		bottom.chest = (bottom.hip as Vector3).lerp(bottom.head, 0.65)
		bottom.lknee = v(0.20, 0.88, 0.02)
		bottom.lfoot = v(0.14, 0.80, 0.34)
		bottom.rknee = v(-0.24, 0.40, -0.22)
		bottom.rfoot = v(-0.26, 0.09, -0.24)
		bottom.front = v(0, 0.45, 0.9).normalized()
	return [top, bottom]

## Body lock từ clinch: khoá tay sau lưng, chêm chân, đổ người.
static func trip() -> Array:
	var top := _p(v(0.20, 1.34, -0.10), v(0, 0.84, 0.22), ["chest", v(0.10, -0.12, -0.14)], ["chest", v(-0.10, -0.12, -0.14)],
		v(-0.20, 0.50, -0.12), v(0.22, 0.50, 0.14), v(-0.10, 0.10, -0.34), v(0.24, 0.09, 0.40), v(0, -0.2, -1))
	var bottom := _p(v(-0.16, 1.24, -0.62), v(0, 0.78, -0.22), v(0.46, 0.92, -0.44), ["chest", v(-0.02, 0.10, 0.12)],
		v(0.22, 0.50, 0.04), v(-0.20, 0.42, -0.22), v(0.26, 0.20, 0.14), v(-0.24, 0.09, -0.34), v(0, 0.35, 1))
	return [top, bottom]

## Sprawl: người phòng thủ đá hai chân ra sau, đè ngực lên lưng người lao vào.
## Ở đây [người vật (nhìn -Z), người chống (nhìn +Z)].
static func sprawl() -> Array:
	var shooter := _p(v(-0.14, 0.52, -0.16), v(0, 0.44, 0.44), ["hip", v(0.20, -0.04, 0.10)], ["hip", v(-0.20, -0.04, 0.10)],
		v(-0.22, 0.09, 0.30), v(0.22, 0.09, 0.30), v(-0.24, 0.08, 0.78), v(0.24, 0.08, 0.78), v(0, -0.8, -0.6))
	var defender := _p(v(0.02, 0.82, 0.18), v(0, 0.52, -0.48), ["chest", v(0.22, -0.10, 0.04)], ["chest", v(-0.22, -0.10, 0.04)],
		v(0.26, 0.22, -0.62), v(-0.26, 0.22, -0.62), v(0.34, 0.08, -1.00), v(-0.34, 0.08, -1.00), v(0, -0.7, 0.7))
	return [shooter, defender]
