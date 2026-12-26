class_name FighterProfile
extends Resource
## Hồ sơ võ sĩ: thông tin cá nhân, thể chất và thành tích.
## Tách khỏi chỉ số chiến đấu trong FighterData; Combat Engine không đọc file này.
## Giá trị ngoài giới hạn được kéo về khoảng hợp lệ kèm cảnh báo.

enum WeightClass { FLYWEIGHT, BANTAMWEIGHT, FEATHERWEIGHT, LIGHTWEIGHT, WELTERWEIGHT, MIDDLEWEIGHT, LIGHT_HEAVYWEIGHT, HEAVYWEIGHT }
enum FightingStyle { BOXER, MUAY_THAI, KICKBOXER, WRESTLER, BJJ, MIXED_MARTIAL_ARTIST }

const MIN_AGE := 18
const MAX_AGE := 60
const MIN_HEIGHT_CM := 140.0
const MAX_HEIGHT_CM := 220.0
const MIN_REACH_CM := 140.0
const MAX_REACH_CM := 230.0
const MIN_WEIGHT_KG := 45.0
const MAX_WEIGHT_KG := 150.0
const UNKNOWN_NATIONALITY := "Chưa rõ"

@export_group("Cá nhân")
@export var fighter_id := "":
	set(value):
		if value.strip_edges().is_empty():
			push_warning("fighter_id không được để trống, giữ mã cũ")
			return
		fighter_id = value.strip_edges()
@export var age := 25:
	set(value):
		age = int(_limit("age", value, MIN_AGE, MAX_AGE))
@export var nationality := UNKNOWN_NATIONALITY:
	set(value):
		nationality = value.strip_edges() if not value.strip_edges().is_empty() else UNKNOWN_NATIONALITY

## "nam" hoặc "nu"; file lưu cũ không có thì là "nam".
@export var gender := "nam":
	set(value):
		if value in ["nam", "nu"]:
			gender = value
		else:
			push_warning("gender không hợp lệ: %s" % value)

@export_group("Thể chất")
@export var height := 178.0:          # cm
	set(value):
		height = _limit("height", value, MIN_HEIGHT_CM, MAX_HEIGHT_CM)
@export var reach := 180.0:           # cm
	set(value):
		reach = _limit("reach", value, MIN_REACH_CM, MAX_REACH_CM)
@export var current_weight := 70.0:   # kg
	set(value):
		current_weight = _limit("current_weight", value, MIN_WEIGHT_KG, MAX_WEIGHT_KG)
@export var weight_class := WeightClass.LIGHTWEIGHT:
	set(value):
		if value in WeightClass.values():
			weight_class = value
		else:
			push_warning("weight_class không hợp lệ: %s" % value)

@export_group("Chiến đấu")
@export var fighting_style := FightingStyle.MIXED_MARTIAL_ARTIST:
	set(value):
		if value in FightingStyle.values():
			fighting_style = value
		else:
			push_warning("fighting_style không hợp lệ: %s" % value)
@export var wins := 0:
	set(value):
		wins = _count("wins", value)
@export var losses := 0:
	set(value):
		losses = _count("losses", value)
@export var draws := 0:
	set(value):
		draws = _count("draws", value)

func _init() -> void:
	fighter_id = "FTR-" + Crypto.new().generate_random_bytes(8).hex_encode()

func _limit(field: String, value: float, low: float, high: float) -> float:
	if is_nan(value):
		push_warning("%s không phải số, dùng %s" % [field, low])
		return low
	if value < low or value > high:
		push_warning("%s = %s nằm ngoài khoảng %s..%s" % [field, value, low, high])
	return clampf(value, low, high)

func _count(field: String, value: int) -> int:
	if value < 0:
		push_warning("%s không được âm" % field)
	return maxi(value, 0)

const _SAVED := ["fighter_id", "age", "nationality", "gender", "height", "reach", "current_weight", "weight_class", "fighting_style", "wins", "losses", "draws"]

func to_dict() -> Dictionary:
	var d := {}
	for key in _SAVED:
		d[key] = get(key)
	return d

func from_dict(d: Dictionary) -> void:
	for key in _SAVED:
		if d.has(key):
			# JSON đọc mọi số thành float: đưa về đúng kiểu của biến.
			set(key, type_convert(d[key], typeof(get(key))))
