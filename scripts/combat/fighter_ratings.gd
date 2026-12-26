class_name FighterRatings
extends RefCounted
## Tính Rating từ thuộc tính trong FighterData. Chỉ đọc, không lưu, không đổi dữ liệu.
## Mỗi bảng trọng số có tổng 100, nên Rating luôn nằm trong 1-100.
## Muốn cân bằng lại: sửa số trong bảng, giữ tổng bằng 100.

const GROUP_WEIGHTS := {
	"striking": {"punch_power": 13, "punch_speed": 11, "kick_power": 11, "kick_speed": 9, "accuracy": 14, "combination": 10, "timing": 12, "counter_ability": 9, "defense": 11},
	"grappling": {"takedown": 15, "takedown_defense": 15, "wrestling": 16, "clinch": 10, "ground_control": 13, "submission": 12, "submission_defense": 11, "ground_striking": 8},
	"physical": {"strength": 13, "speed": 14, "endurance": 13, "cardio": 16, "agility": 11, "balance": 10, "recovery": 10, "chin": 13},
	"mental": {"focus": 15, "composure": 18, "fight_iq": 22, "aggression": 10, "confidence": 15, "discipline": 20},
}
const OVERALL_WEIGHTS := {"striking": 30, "grappling": 30, "physical": 25, "mental": 15}

const STYLE_WEIGHTS := {
	FighterProfile.FightingStyle.BOXER: {"punch_power": 17, "punch_speed": 16, "accuracy": 16, "combination": 14, "timing": 13, "counter_ability": 12, "defense": 7, "agility": 5},
	FighterProfile.FightingStyle.MUAY_THAI: {"kick_power": 18, "clinch": 18, "kick_speed": 10, "chin": 10, "cardio": 10, "punch_power": 9, "timing": 9, "accuracy": 8, "defense": 8},
	FighterProfile.FightingStyle.KICKBOXER: {"kick_power": 15, "kick_speed": 14, "combination": 14, "punch_power": 12, "punch_speed": 12, "accuracy": 10, "timing": 8, "cardio": 8, "agility": 7},
	FighterProfile.FightingStyle.WRESTLER: {"takedown": 22, "wrestling": 22, "takedown_defense": 18, "ground_control": 16, "strength": 12, "cardio": 6, "balance": 4},
	FighterProfile.FightingStyle.BJJ: {"submission": 24, "ground_control": 20, "submission_defense": 18, "clinch": 10, "fight_iq": 10, "composure": 10, "agility": 8},
}
## Balanced MMA: trung bình Striking và Grappling, trừ điểm khi hai bên chênh nhau.
const BALANCE_PENALTY := 0.25

static func group_rating(data: FighterData, group: String) -> float:
	if not GROUP_WEIGHTS.has(group):
		push_warning("Nhóm không tồn tại: %s" % group)
		return FighterData.MIN_STAT
	return _weighted(GROUP_WEIGHTS[group], data.get_attribute)

static func striking(data: FighterData) -> float:
	return group_rating(data, "striking")

static func grappling(data: FighterData) -> float:
	return group_rating(data, "grappling")

static func physical(data: FighterData) -> float:
	return group_rating(data, "physical")

static func mental(data: FighterData) -> float:
	return group_rating(data, "mental")

static func overall(data: FighterData) -> float:
	return _weighted(OVERALL_WEIGHTS, func(group): return group_rating(data, group))

## style là một giá trị của FighterProfile.FightingStyle.
static func style_rating(data: FighterData, style: int) -> float:
	if style == FighterProfile.FightingStyle.MIXED_MARTIAL_ARTIST:
		var s := striking(data)
		var g := grappling(data)
		return (s + g) * 0.5 - absf(s - g) * BALANCE_PENALTY
	if not STYLE_WEIGHTS.has(style):
		push_warning("Phong cách không tồn tại: %s" % style)
		return FighterData.MIN_STAT
	return _weighted(STYLE_WEIGHTS[style], data.get_attribute)

static func _weighted(weights: Dictionary, value_of: Callable) -> float:
	var total := 0.0
	var weight_sum := 0.0
	for key in weights:
		total += value_of.call(key) * weights[key]
		weight_sum += weights[key]
	return total / weight_sum
