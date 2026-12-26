class_name FighterData
extends Resource
## Chỉ số võ sĩ (thang 1-100, 50 là trung bình). File này chỉ lưu dữ liệu.
## 8 biến bên dưới là chỉ số Combat Engine đang đọc. Bộ 31 thuộc tính truy cập qua
## get_attribute() / set_attribute(); thuộc tính mới chưa được engine sử dụng.

const MIN_STAT := 1.0
const MAX_STAT := 100.0
const DEFAULT_STAT := 50.0

## Thêm thuộc tính mới: chỉ cần thêm id vào nhóm, dữ liệu cũ tự nhận mặc định.
const ATTRIBUTE_GROUPS := {
	"striking": ["punch_power", "punch_speed", "kick_power", "kick_speed", "accuracy", "combination", "timing", "counter_ability", "defense"],
	"grappling": ["takedown", "takedown_defense", "wrestling", "clinch", "ground_control", "submission", "submission_defense", "ground_striking"],
	"physical": ["strength", "speed", "endurance", "cardio", "agility", "balance", "recovery", "chin"],
	"mental": ["focus", "composure", "fight_iq", "aggression", "confidence", "discipline"],
}
## Thuộc tính dùng chung ô dữ liệu với biến đã có.
const ATTRIBUTE_ALIASES := {
	"accuracy": "accuracy", "wrestling": "wrestling", "submission": "bjj",
	"speed": "speed", "cardio": "cardio", "chin": "chin", "defense": "defense",
}
## Thuộc tính tách nhỏ: khi chưa đặt riêng thì đi theo chỉ số gốc.
const ATTRIBUTE_FALLBACKS := {
	"punch_power": "power", "kick_power": "power",
	"punch_speed": "speed", "kick_speed": "speed",
	"takedown": "wrestling", "takedown_defense": "wrestling",
	"submission_defense": "bjj", "recovery": "cardio",
}

var display_name := "Võ sĩ"
## Tên trong hồ sơ; dùng chung ô dữ liệu với display_name, không lưu hai nơi.
var fighter_name: String:
	get:
		return display_name
	set(value):
		if value.strip_edges().is_empty():
			push_warning("fighter_name không được để trống")
			return
		display_name = value.strip_edges()
var profile := FighterProfile.new()
## Năng lượng, mệt mỏi, chấn thương. Tách khỏi thuộc tính.
var body_condition: FighterCondition
var body_weight: FighterWeight
## Buổi tập, lịch sử, tiến độ.
var training: FighterTraining
## Lịch sử trò chuyện, quan hệ, dữ liệu Chat & Talk theo từng trận.
var chat := ChatState.new()
## Mùa giải, sự kiện, bảng xếp hạng, đai của save game.
var tournament := TournamentState.new()
## Tiền, danh tiếng, hợp đồng, sự kiện của Career Mode.
var career := CareerState.new()
## Chỉ chứa thuộc tính đã đặt riêng và không trùng với biến bên dưới.
var _attributes := {}
var power := DEFAULT_STAT:   # sát thương
	set(value):
		power = _limit_stat("power", value)
var speed := DEFAULT_STAT:   # tốc độ di chuyển và ra đòn
	set(value):
		speed = _limit_stat("speed", value)
var accuracy := DEFAULT_STAT:   # độ rộng vùng trúng
	set(value):
		accuracy = _limit_stat("accuracy", value)
var defense := DEFAULT_STAT:   # đỡ đòn hiệu quả
	set(value):
		defense = _limit_stat("defense", value)
var cardio := DEFAULT_STAT:   # hồi thể lực
	set(value):
		cardio = _limit_stat("cardio", value)
var chin := DEFAULT_STAT:   # chịu đòn
	set(value):
		chin = _limit_stat("chin", value)
var wrestling := DEFAULT_STAT:   # vật, chống vật
	set(value):
		wrestling = _limit_stat("wrestling", value)
var bjj := DEFAULT_STAT:   # khoá siết, thoát thế
	set(value):
		bjj = _limit_stat("bjj", value)

func _init() -> void:
	body_condition = FighterCondition.new(self)
	body_weight = FighterWeight.new(self)
	training = FighterTraining.new(self)

static func make(p_name: String, p: float, s: float, a: float, d: float, c: float, ch: float) -> FighterData:
	var f := FighterData.new()
	f.display_name = p_name
	f.power = p
	f.speed = s
	f.accuracy = a
	f.defense = d
	f.cardio = c
	f.chin = ch
	return f

static func attribute_ids() -> Array:
	var ids := []
	for group in ATTRIBUTE_GROUPS.values():
		ids.append_array(group)
	return ids

func get_attribute(id: String) -> float:
	if ATTRIBUTE_ALIASES.has(id):
		return get(ATTRIBUTE_ALIASES[id])
	if _attributes.has(id):
		return _attributes[id]
	if ATTRIBUTE_FALLBACKS.has(id):
		return get(ATTRIBUTE_FALLBACKS[id])
	if not id in attribute_ids():
		push_warning("Thuộc tính không tồn tại: %s" % id)
	return DEFAULT_STAT

## Trả về false nếu id hoặc kiểu giá trị không hợp lệ (dữ liệu giữ nguyên).
func set_attribute(id: String, value: Variant) -> bool:
	if not id in attribute_ids():
		push_warning("Thuộc tính không tồn tại: %s" % id)
		return false
	if not (value is int or value is float):
		push_warning("%s phải là số" % id)
		return false
	if ATTRIBUTE_ALIASES.has(id):
		set(ATTRIBUTE_ALIASES[id], float(value))
	else:
		_attributes[id] = _limit_stat(id, value)
	return true

## Đặt nhiều thuộc tính một lần: {"punch_power": 80, "chin": 70}.
func set_attributes(values: Dictionary) -> void:
	for id in values:
		set_attribute(id, values[id])

## Bản sao {id: giá trị} của một nhóm, dùng để đọc.
func get_attribute_group(group: String) -> Dictionary:
	var result := {}
	for id in ATTRIBUTE_GROUPS.get(group, []):
		result[id] = get_attribute(id)
	return result

## Trước khi tăng một chỉ số gốc: cố định các chỉ số đang "đi theo" nó,
## để tập luyện chỉ tăng đúng thuộc tính được rèn.
func pin_dependents(id: String) -> void:
	var base: String = ATTRIBUTE_ALIASES.get(id, "")
	if base == "":
		return
	for dependent in ATTRIBUTE_FALLBACKS:
		if ATTRIBUTE_FALLBACKS[dependent] == base and not _attributes.has(dependent):
			_attributes[dependent] = get_attribute(dependent)

const _BASE_STATS := ["power", "speed", "accuracy", "defense", "cardio", "chin", "wrestling", "bjj"]

func to_dict() -> Dictionary:
	var base := {}
	for key in _BASE_STATS:
		base[key] = get(key)
	return {
		"name": display_name, "stats": base, "attributes": _attributes.duplicate(),
		"profile": profile.to_dict(), "condition": body_condition.to_dict(),
		"weight": body_weight.to_dict(), "training": training.to_dict(),
		"chat": chat.to_dict(), "tournament": tournament.to_dict(),
		"career": career.to_dict(),
	}

## Trường nào thiếu thì giữ giá trị hiện tại.
func from_dict(d: Dictionary) -> void:
	fighter_name = str(d.get("name", display_name))
	var base: Dictionary = d.get("stats", {})
	for key in _BASE_STATS:
		if base.has(key):
			set(key, float(base[key]))
	_attributes.clear()
	var saved: Dictionary = d.get("attributes", {})
	for id in saved:
		set_attribute(id, saved[id])
	profile.from_dict(d.get("profile", {}))
	body_condition.from_dict(d.get("condition", {}))
	body_weight.from_dict(d.get("weight", {}))
	training.from_dict(d.get("training", {}))
	chat.from_dict(d.get("chat", {}))
	tournament.from_dict(d.get("tournament", {}))
	career.from_dict(d.get("career", {}))

func _limit_stat(id: String, value: float) -> float:
	if is_nan(value):
		push_warning("%s không phải số, dùng %s" % [id, DEFAULT_STAT])
		return DEFAULT_STAT
	if value < MIN_STAT or value > MAX_STAT:
		push_warning("%s = %s nằm ngoài khoảng %s..%s" % [id, value, MIN_STAT, MAX_STAT])
	return clampf(value, MIN_STAT, MAX_STAT)
