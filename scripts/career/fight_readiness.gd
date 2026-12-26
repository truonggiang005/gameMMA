class_name FightReadiness
extends RefCounted
## Đưa dữ liệu thật của sự nghiệp vào trận: chỉ đổi DỮ LIỆU ĐẦU VÀO của Combat Engine
## (chỉ số và máu/thể lực ban đầu), không đổi công thức nào. Võ sĩ gốc không bị sửa.
## Võ sĩ khoẻ, chưa tập thuộc tính phụ: trả về đúng đối tượng gốc, không đổi gì.

## Chỉ số engine đọc -> thuộc tính tập luyện chi tiết góp thêm vào (chỉ phần vượt chỉ số gốc).
const SUPPORT := {
	"power": ["punch_power", "kick_power"],
	"speed": ["punch_speed", "kick_speed"],
	"wrestling": ["takedown", "takedown_defense"],
	"bjj": ["submission_defense", "ground_control"],
	"cardio": ["endurance", "recovery"],
	"defense": ["timing"],
}
const SUPPORT_WEIGHT := 0.5
const FRESH_CONDITION := 85.0   # từ mức này trở lên không bị trừ
const MAX_CONDITION_PENALTY := 0.15
const HP_LOSS := [6.0, 14.0, 25.0]      # theo FighterInjury.Severity

static func _head(area: int) -> bool:
	return area in [FighterInjury.Area.HEAD, FighterInjury.Area.FACE, FighterInjury.Area.NECK]

static func _leg(area: int) -> bool:
	return area in [FighterInjury.Area.KNEE, FighterInjury.Area.LEG, FighterInjury.Area.FOOT]

## {"data": FighterData, "start": {head_hp, body_hp, leg_hp, stamina}, "notes": [String]}
static func build(data: FighterData) -> Dictionary:
	var c := data.body_condition
	var notes: Array[String] = []
	var start := {"head_hp": 100.0, "body_hp": 100.0, "leg_hp": 100.0, "stamina": 100.0}
	for injury in c.get_active_injuries():
		var zone := "head_hp" if _head(injury.affected_area) else ("leg_hp" if _leg(injury.affected_area) else "body_hp")
		start[zone] = maxf(40.0, start[zone] - HP_LOSS[injury.severity])
		notes.append("Chấn thương %s: vào trận đã bị đau sẵn." % injury.injury_name)
	if c.get_energy() < 80.0:
		start.stamina = 100.0 * (0.6 + 0.4 * c.get_energy() / 80.0)
		notes.append("Năng lượng thấp (%.0f): thể lực đầu trận chỉ %.0f." % [c.get_energy(), start.stamina])
	var condition := c.get_physical_condition()
	var factor := 1.0 - MAX_CONDITION_PENALTY * clampf((FRESH_CONDITION - condition) / FRESH_CONDITION, 0.0, 1.0)
	if factor < 0.999:
		notes.append("Thể trạng %.0f/100: chỉ số thi đấu giảm %.0f%%." % [condition, (1.0 - factor) * 100.0])

	var stats := {}
	var changed := factor < 0.999
	for key in FighterData._BASE_STATS:
		var base: float = data.get(key)
		var bonus := 0.0
		var support: Array = SUPPORT.get(key, [])
		for id in support:
			bonus += maxf(0.0, data.get_attribute(id) - base) / support.size()
		bonus *= SUPPORT_WEIGHT
		if bonus >= 0.05:
			changed = true
		stats[key] = clampf((base + bonus) * factor, FighterData.MIN_STAT, FighterData.MAX_STAT)

	var out := data
	if changed:
		out = FighterData.new()
		out.display_name = data.display_name
		out.profile.from_dict(data.profile.to_dict())
		for key in stats:
			out.set(key, stats[key])
	return {"data": out, "start": start, "notes": notes, "stats": stats}

## Gọi sau Fighter.setup().
static func apply_start(fighter: Fighter, start: Dictionary) -> void:
	fighter.head_hp = start.head_hp
	fighter.body_hp = start.body_hp
	fighter.leg_hp = start.leg_hp
	fighter.stamina = minf(start.stamina, fighter.max_stamina())
