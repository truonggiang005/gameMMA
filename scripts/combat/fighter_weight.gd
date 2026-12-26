class_name FighterWeight
extends Resource
## Quản lý cân nặng. Cân hiện tại và hạng cân nằm trong FighterProfile, không lưu bản sao.
## Ép cân là cơ chế game: mỗi lượt là một ngày, cái giá đi qua FighterCondition.

enum Method { SLOW, NORMAL, RUSH }
enum Risk { LOW, MEDIUM, HIGH }

## [kg mỗi ngày, tốn năng lượng, tăng mệt mỏi, căng thẳng hồi phục]
const METHODS := {
	Method.SLOW: [0.3, 4.0, 3.0, 0.0],
	Method.NORMAL: [0.7, 10.0, 8.0, 8.0],
	Method.RUSH: [1.5, 25.0, 20.0, 25.0],
}
const SAFE_CUT := 0.05   # giảm quá 5% cân lúc đặt mục tiêu: rủi ro tăng
const HARD_CUT := 0.08   # quá 8%: cái giá nhân 1,5

var history: Array[Dictionary] = []
var _natural := 0.0
var _target := 0.0
var _start := 0.0
var _owner: WeakRef

func _init(owner: FighterData = null) -> void:
	if owner:
		_owner = weakref(owner)

func _data() -> FighterData:
	return _owner.get_ref()

func current() -> float:
	return _data().profile.current_weight

func natural() -> float:
	return _natural if _natural > 0.0 else current()

func set_natural(kg: float) -> bool:
	if not is_valid_weight(kg):
		return false
	_natural = kg
	emit_changed()
	return true

static func is_valid_weight(kg: float) -> bool:
	return not is_nan(kg) and kg >= FighterProfile.MIN_WEIGHT_KG and kg <= FighterProfile.MAX_WEIGHT_KG

func has_target() -> bool:
	return _target > 0.0

func target() -> float:
	return _target

func start_weight() -> float:
	return _start

## Đặt mục tiêu mới: tiến độ được tính lại từ cân hiện tại.
func set_target(kg: float) -> bool:
	if not is_valid_weight(kg):
		return false
	_target = kg
	_start = current()
	emit_changed()
	return true

## Dương: cần tăng. Âm: cần giảm.
func remaining() -> float:
	return _target - current() if has_target() else 0.0

func target_reached() -> bool:
	if not has_target():
		return false
	return current() <= _target + 0.05 if _target <= _start else current() >= _target - 0.05

func progress() -> float:
	if not has_target():
		return 0.0
	if target_reached():
		return 100.0
	return clampf((current() - _start) / (_target - _start), 0.0, 1.0) * 100.0

func limit(limits := WeightConfig.DEFAULT_LIMITS) -> float:
	return limits.get(_data().profile.weight_class, 0.0)

## Kết quả cho hệ thống giải đấu.
func validate(limits := WeightConfig.DEFAULT_LIMITS) -> Dictionary:
	var max_kg := limit(limits)
	var over := maxf(0.0, current() - max_kg) if max_kg > 0.0 else 0.0
	return {
		"has_limit": max_kg > 0.0,
		"limit": max_kg,
		"over_by": over,
		"eligible": max_kg > 0.0 and over < 0.001,
		"target_fits_class": has_target() and _target <= max_kg + 0.001,
		"target_reached": target_reached(),
	}

## Thay đổi cân và ghi lịch sử. Trả về số kg thực sự thay đổi.
func change(delta: float, reason: String) -> float:
	if is_nan(delta) or is_inf(delta):
		return 0.0
	if _natural <= 0.0:
		_natural = current()
	var before := current()
	_data().profile.current_weight = clampf(before + delta, FighterProfile.MIN_WEIGHT_KG, FighterProfile.MAX_WEIGHT_KG)
	var real := current() - before
	history.append({"time": Time.get_datetime_string_from_system(false, true), "weight": current(), "change": real, "reason": reason})
	emit_changed()
	return real

func gain(kg: float, reason := "Tăng cân") -> float:
	return change(maxf(0.0, kg), reason)

func maintain() -> void:
	change(0.0, "Duy trì cân nặng")

## Ép cân một ngày. Trả về số kg đã giảm (0 nếu chưa có mục tiêu thấp hơn cân hiện tại).
func cut_day(method: int) -> float:
	if not has_target() or not METHODS.has(method) or current() - _target < 0.001:
		return 0.0
	var spec: Array = METHODS[method]
	var lost := -change(-minf(spec[0], current() - _target), "Ép cân: %s" % ["từ từ", "vừa phải", "gấp"][method])
	var share: float = lost / spec[0]
	if cut_ratio() > HARD_CUT:
		share *= 1.5
	var condition := _data().body_condition
	condition.apply_exertion(spec[1] * share, spec[2] * share)
	condition.add_strain(spec[3] * share)
	emit_changed()
	return lost

## Tỉ lệ cân đã giảm so với lúc đặt mục tiêu.
func cut_ratio() -> float:
	return maxf(0.0, _start - current()) / _start if _start > 0.0 else 0.0

func risk() -> Risk:
	var condition := _data().body_condition
	var state := condition.get_fatigue_status()
	if cut_ratio() > HARD_CUT or condition.get_strain() >= 50.0 or state == FighterCondition.Status.EXHAUSTED:
		return Risk.HIGH
	if cut_ratio() > SAFE_CUT or condition.get_strain() >= 20.0 or state == FighterCondition.Status.TIRED:
		return Risk.MEDIUM
	return Risk.LOW

func to_dict() -> Dictionary:
	return {"history": history, "natural": _natural, "target": _target, "start": _start}

func from_dict(d: Dictionary) -> void:
	_natural = float(d.get("natural", _natural))
	_target = float(d.get("target", _target))
	_start = float(d.get("start", _start))
	if d.has("history"):
		history.clear()
		for h in d.history:
			if h is Dictionary and h.has_all(["time", "weight", "change", "reason"]):
				history.append(h.duplicate())
	emit_changed()
