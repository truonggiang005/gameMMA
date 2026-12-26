class_name Footwork
extends RefCounted
## Bàn chân được "cắm" xuống sàn theo toạ độ thế giới, chỉ chân đang bước mới di chuyển.
## Quy tắc bước khi di chuyển (bước - kéo): chân ở PHÍA HƯỚNG ĐI bước trước, chân kia theo sau,
## luân phiên. Tiến: chân trước; lùi: chân sau; sang trái: chân trái; sang phải: chân phải.
## Nhờ vậy không trượt, không bắt chéo chân.

const ANKLE := 0.08
const MOVING := 0.25          # m/s; chậm hơn thì coi như đứng
const STRIDE := 0.2           # quãng thân đi trong một bước (m); bước càng nhanh khi đi càng nhanh
const MIN_STEP := 0.065
const MAX_STEP := 0.15
const CAGE := 4.45            # nửa bề rộng bát giác cho bàn chân (mép dây ở 4,53)

var planted: Array = [Vector3.ZERO, Vector3.ZERO]
var progress := 0.0           # 0..1 của bước đang diễn ra
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _foot := -1
var _last := -1
var _heading := Vector3.ZERO
var _t := 0.0
var _dur := MAX_STEP
var _ready := false

func reset() -> void:
	_ready = false
	_foot = -1
	_last = -1
	progress = 0.0

func stepping() -> int:
	return _foot

## Kéo một điểm vào trong lồng bát giác (8 cạnh, pháp tuyến cách nhau 45°).
static func inside_cage(p: Vector3) -> Vector3:
	for i in 8:
		var n := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		var over := n.dot(p) - CAGE
		if over > 0.0:
			p -= n * over
	return p

## desired: vị trí đứng lý tưởng của [chân trái, chân phải]. Trả về vị trí thật của hai chân.
func update(delta: float, desired: Array, velocity: Vector3, sluggish: float) -> Array:
	var home := [inside_cage(desired[0]), inside_cage(desired[1])]
	if not _ready or (planted[0] as Vector3).distance_to(home[0]) > 1.1:
		reset()
		planted = [home[0], home[1]]
		_ready = true
	var speed := velocity.length()
	if _foot < 0:
		_start_step(home, velocity, speed, sluggish)
	var out := [planted[0], planted[1]]
	progress = 0.0
	if _foot >= 0:
		_t += delta
		# Đáp xuống trước vị trí lý tưởng nửa bước, để độ lệch trước/sau cân nhau.
		_to = inside_cage((home[_foot] as Vector3) + velocity * (_dur * 0.5))
		progress = clampf(_t / _dur, 0.0, 1.0)
		var at := _from.lerp(_to, RigPose.smooth(progress))
		at.y = ANKLE + sin(progress * PI) * 0.055 / sluggish
		out[_foot] = at
		if progress >= 1.0:
			planted[_foot] = Vector3(_to.x, ANKLE, _to.z)
			out[_foot] = planted[_foot]
			_foot = -1
	return out

func _start_step(home: Array, velocity: Vector3, speed: float, sluggish: float) -> void:
	var pick := -1
	if speed > MOVING:
		var dir := velocity / speed
		# Vừa bắt đầu đi hoặc đổi hướng gắt: chọn lại chân dẫn. Đang đi đều: luân phiên.
		if _last < 0 or dir.dot(_heading) < 0.5:
			pick = 0 if dir.dot((home[0] as Vector3) - (home[1] as Vector3)) > 0.0 else 1
		else:
			pick = 1 - _last
		_heading = dir
		_dur = clampf(STRIDE / speed, MIN_STEP, MAX_STEP)
	else:
		# Đứng lại hoặc xoay người: chỉnh chân nào lệch nhiều hơn, rồi đứng yên.
		var worst := 0.07
		for i in 2:
			var err: float = (planted[i] as Vector3).distance_to(home[i])
			if err > worst:
				worst = err
				pick = i
		_dur = MAX_STEP
		if pick < 0:
			_last = -1
			return
	_foot = pick
	_last = pick
	_t = 0.0
	_from = planted[pick]
	_dur *= minf(sluggish, 1.2)
