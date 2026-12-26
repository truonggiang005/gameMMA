class_name FighterCondition
extends Resource
## Tình trạng thể chất lâu dài của một võ sĩ (giữa các trận / buổi tập).
## Khác với stamina trong trận và Fighter.condition(): Combat Engine không đọc file này.
## Thời gian tính bằng ngày.

## Phát ra sau mỗi lần nghỉ; hệ thống tập luyện dùng để sang ngày mới.
signal rested(days: float)

enum Status { EXCELLENT, GOOD, NORMAL, TIRED, EXHAUSTED, INJURED }

const MAX_VALUE := 100.0
const ENERGY_PER_DAY := 40.0       # hồi mỗi ngày nghỉ khi Recovery = 50
const FATIGUE_PER_DAY := 20.0      # giảm mỗi ngày nghỉ khi Recovery = 50
const ENERGY_WEIGHT := 0.6
const FRESHNESS_WEIGHT := 0.4      # freshness = 100 - fatigue
const INJURY_PENALTY := {FighterInjury.Severity.MINOR: 5.0, FighterInjury.Severity.MODERATE: 12.0, FighterInjury.Severity.SEVERE: 25.0}
const MAX_INJURY_PENALTY := 50.0

var _energy := MAX_VALUE
var _fatigue := 0.0
## Căng thẳng do ép cân hoặc tập quá tải (0-100): làm chậm hồi phục, giảm dần khi nghỉ.
var _strain := 0.0
var _injuries: Array[FighterInjury] = []
## Tham chiếu yếu tới FighterData để đọc Recovery mà không tạo vòng tham chiếu.
var _owner: WeakRef

func _init(owner: FighterData = null) -> void:
	if owner:
		_owner = weakref(owner)

func get_energy() -> float:
	return _energy

func set_energy(value: float) -> void:
	_energy = _limit(value, _energy)
	emit_changed()

func get_fatigue() -> float:
	return _fatigue

func set_fatigue(value: float) -> void:
	_fatigue = _limit(value, _fatigue)
	emit_changed()

## Lấy từ thuộc tính "recovery" của võ sĩ, không lưu bản sao.
func get_recovery() -> float:
	var data: FighterData = _owner.get_ref() if _owner else null
	return data.get_attribute("recovery") if data else FighterData.DEFAULT_STAT

func get_strain() -> float:
	return _strain

func add_strain(amount: float) -> void:
	if _valid_amount(amount):
		_strain = minf(MAX_VALUE, _strain + amount)
		emit_changed()

## Recovery 1 -> 0.51, 50 -> 1.0, 100 -> 1.5. Căng thẳng tối đa làm giảm một nửa.
func recovery_multiplier() -> float:
	return (0.5 + get_recovery() / 100.0) * (1.0 - _strain / 200.0)

## Hoạt động (tập luyện, thi đấu): tốn năng lượng và tích mệt mỏi.
func apply_exertion(energy_cost: float, fatigue_gain: float) -> void:
	if not (_valid_amount(energy_cost) and _valid_amount(fatigue_gain)):
		return
	set_energy(_energy - energy_cost)
	set_fatigue(_fatigue + fatigue_gain)

## base_amount là lượng hồi khi Recovery = 50.
func recover_energy(base_amount: float) -> void:
	if _valid_amount(base_amount):
		set_energy(_energy + base_amount * recovery_multiplier())

func reduce_fatigue(base_amount: float) -> void:
	if _valid_amount(base_amount):
		set_fatigue(_fatigue - base_amount * recovery_multiplier())

func update_injury_recovery(days: float) -> void:
	if not _valid_amount(days):
		return
	for injury in get_active_injuries():
		injury.remaining_recovery_time -= days * recovery_multiplier()
	emit_changed()

## Nghỉ ngơi: hồi năng lượng, giảm mệt mỏi và tiến triển chấn thương.
func rest(days := 1.0) -> void:
	if not _valid_amount(days):
		return
	recover_energy(ENERGY_PER_DAY * days)
	reduce_fatigue(FATIGUE_PER_DAY * days)
	update_injury_recovery(days)
	_strain = maxf(0.0, _strain - 15.0 * days)
	emit_changed()
	rested.emit(days)

## Trả về chấn thương vừa thêm, hoặc null nếu dữ liệu không hợp lệ.
func add_injury(injury_name: String, type: int, severity: int, area: int, days := -1.0) -> FighterInjury:
	var injury := FighterInjury.make(injury_name, type, severity, area, days)
	if injury:
		_injuries.append(injury)
		emit_changed()
	return injury

func remove_injury(injury_id: String) -> bool:
	for i in _injuries.size():
		if _injuries[i].injury_id == injury_id:
			_injuries.remove_at(i)
			emit_changed()
			return true
	return false

## Kể cả chấn thương đã khỏi (lịch sử). Mảng trả về là bản sao.
func get_injuries() -> Array[FighterInjury]:
	return _injuries.duplicate()

func get_active_injuries() -> Array[FighterInjury]:
	return _injuries.filter(func(i): return not i.is_recovered)

## Giá trị tính toán 0-100, không lưu.
func get_physical_condition() -> float:
	var penalty := 0.0
	for injury in get_active_injuries():
		penalty += INJURY_PENALTY[injury.severity]
	var base := _energy * ENERGY_WEIGHT + (MAX_VALUE - _fatigue) * FRESHNESS_WEIGHT
	return clampf(base - minf(penalty, MAX_INJURY_PENALTY), 0.0, MAX_VALUE)

## Có chấn thương đang hoạt động thì luôn là INJURED.
func get_condition_status() -> Status:
	return Status.INJURED if not get_active_injuries().is_empty() else get_fatigue_status()

## Trạng thái chỉ theo năng lượng và mệt mỏi, dùng được cả khi đang chấn thương.
## Xét từ xấu đến tốt, gặp điều kiện đầu tiên thì dừng.
func get_fatigue_status() -> Status:
	if _energy <= 20.0 or _fatigue >= 80.0:
		return Status.EXHAUSTED
	if _energy <= 40.0 or _fatigue >= 60.0:
		return Status.TIRED
	if _energy >= 85.0 and _fatigue <= 15.0:
		return Status.EXCELLENT
	if _energy >= 70.0 and _fatigue <= 30.0:
		return Status.GOOD
	return Status.NORMAL

func _limit(value: float, current: float) -> float:
	if is_nan(value):
		push_warning("Giá trị không phải số, giữ nguyên %s" % current)
		return current
	return clampf(value, 0.0, MAX_VALUE)

## Lượng hoạt động / hồi phục phải là số hữu hạn, không âm.
func _valid_amount(value: float) -> bool:
	if is_nan(value) or is_inf(value) or value < 0.0:
		push_warning("Lượng không hợp lệ: %s" % value)
		return false
	return true

func to_dict() -> Dictionary:
	return {"energy": _energy, "fatigue": _fatigue, "strain": _strain, "injuries": _injuries.map(func(i): return i.to_dict())}

func from_dict(d: Dictionary) -> void:
	_energy = _limit(float(d.get("energy", _energy)), _energy)
	_fatigue = _limit(float(d.get("fatigue", _fatigue)), _fatigue)
	_strain = _limit(float(d.get("strain", _strain)), _strain)
	if d.has("injuries"):
		_injuries.clear()
		for saved in d.injuries:
			var injury := FighterInjury.from_dict(saved)
			if injury:
				_injuries.append(injury)
	emit_changed()
