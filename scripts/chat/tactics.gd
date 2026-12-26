class_name Tactics
extends RefCounted
## Fight Strategy Data: chiến thuật chỉ đổi HÀNH VI của OpponentAI (chọn đòn, khoảng cách,
## vật, đỡ). Không đổi sát thương, độ trúng, thể lực hay cách chấm điểm.
## space: lùi ra khi gần hơn mức này (m). grapple < 0: giữ mức mặc định. td: thêm khả năng chống vật.
## escape: tìm cách tách clinch / đứng dậy.

const TACTICS := {
	"balanced": {"name": "Toàn diện", "desc": "Đánh theo diễn biến.", "aggr": 0.0, "defend": 0.0, "punish": 0.0, "grapple": -1.0, "space": 0.0, "td": 0.0, "escape": false, "bias": [], "avoid": []},
	"defense": {"name": "Tăng phòng thủ", "desc": "Đỡ và né nhiều hơn, bớt ra đòn.", "aggr": -0.15, "defend": 0.18, "punish": 0.0, "grapple": -1.0, "space": 0.0, "td": 0.0, "escape": false, "bias": [], "avoid": ["head_kick"]},
	"striking": {"name": "Tập trung đánh đứng", "desc": "Không chủ động vật, tìm cách đứng dậy.", "aggr": 0.05, "defend": 0.0, "punish": 0.0, "grapple": 0.0, "space": 0.0, "td": 0.1, "escape": true, "bias": ["jab", "cross", "cross"], "avoid": []},
	"anti_wrestling": {"name": "Tăng cường chống vật", "desc": "Canh chống vật, tách clinch, bỏ đá cao.", "aggr": -0.05, "defend": 0.0, "punish": 0.0, "grapple": 0.0, "space": 1.1, "td": 0.25, "escape": true, "bias": [], "avoid": ["head_kick", "body_kick"]},
	"distance": {"name": "Giữ khoảng cách", "desc": "Lùi khi bị áp sát, dùng jab và đá thấp.", "aggr": -0.05, "defend": 0.0, "punish": 0.0, "grapple": 0.03, "space": 1.25, "td": 0.0, "escape": true, "bias": ["jab", "low_kick", "low_kick"], "avoid": ["hook"]},
	"counter": {"name": "Tập trung phản đòn", "desc": "Chờ đối thủ ra đòn rồi trả đòn.", "aggr": -0.2, "defend": 0.1, "punish": 0.3, "grapple": -1.0, "space": 0.0, "td": 0.0, "escape": false, "bias": ["cross"], "avoid": []},
	"low_risk": {"name": "Giảm mạo hiểm", "desc": "Bỏ đòn nặng tốn sức.", "aggr": -0.12, "defend": 0.08, "punish": 0.0, "grapple": 0.05, "space": 0.0, "td": 0.0, "escape": false, "bias": ["jab", "jab"], "avoid": ["head_kick", "hook"]},
	"pressure": {"name": "Chủ động gây áp lực", "desc": "Ra đòn nhiều và liên tục.", "aggr": 0.2, "defend": -0.08, "punish": 0.1, "grapple": -1.0, "space": 0.0, "td": 0.0, "escape": false, "bias": ["cross", "hook"], "avoid": []},
	"grappling": {"name": "Chủ động vật", "desc": "Tìm cơ hội vật và khống chế dưới sàn.", "aggr": 0.0, "defend": 0.0, "punish": 0.0, "grapple": 0.45, "space": 0.0, "td": 0.0, "escape": false, "bias": [], "avoid": []},
}
const TEMPOS := {"low": ["Chậm và chắc", -0.1], "normal": ["Vừa phải", 0.0], "high": ["Ép sân", 0.1]}
const PLAYER_BASE_LEVEL := "Thường"
const PLAYER_BASE_GRAPPLE := 0.18

static func title(id: String) -> String:
	return TACTICS.get(id, TACTICS.balanced).name

## Tâm lý chỉ tác động rất nhẹ (tối đa ±0,05) và chỉ khi võ sĩ tự đánh theo chỉ đạo.
static func mental_bias(mental: Dictionary) -> Vector2:
	if mental.is_empty():
		return Vector2.ZERO
	var aggr: float = (float(mental.anger) - 10.0) * 0.002 + (float(mental.confidence) - 50.0) * 0.001
	var defend: float = (float(mental.calm) - 50.0) * 0.001 + (float(mental.focus) - 50.0) * 0.001 - (float(mental.anxiety) - 20.0) * 0.001
	return Vector2(clampf(aggr, -0.05, 0.05), clampf(defend, -0.05, 0.05))

## Luôn tính lại từ mức gốc nên không cộng dồn qua các hiệp.
static func apply(ai: OpponentAI, tactic_id: String, tempo: String, mental := {}) -> void:
	var t: Dictionary = TACTICS.get(tactic_id, TACTICS.balanced)
	var lv: Dictionary = OpponentAI.LEVELS[PLAYER_BASE_LEVEL].duplicate()
	var bias := mental_bias(mental)
	var tempo_add: float = TEMPOS.get(tempo, TEMPOS.normal)[1]
	lv.aggression = clampf(lv.aggression + t.aggr + tempo_add + bias.x, 0.15, 0.9)
	lv.defend = clampf(lv.defend + t.defend + bias.y, 0.1, 0.85)
	lv.punish = clampf(lv.punish + t.punish, 0.05, 0.9)
	ai.level = lv
	ai.grapple_pref = PLAYER_BASE_GRAPPLE if t.grapple < 0.0 else t.grapple
	ai.td_defend = -1.0 if t.td == 0.0 else clampf(lv.defend + t.td, 0.1, 0.9)
	ai.space = t.space
	ai.escape = t.escape
	ai.bias = t.bias.duplicate()
	ai.avoid = t.avoid.duplicate()

## Đối thủ đổi cách tiếp cận giữa hiệp, chỉ dựa trên số liệu trận đấu.
static func adapt_opponent(ai: OpponentAI, level_name: String, base_grapple: float, s: Dictionary) -> Array:
	var lv: Dictionary = OpponentAI.LEVELS[level_name].duplicate()
	var notes := []
	ai.grapple_pref = base_grapple
	ai.td_defend = -1.0
	ai.bias = []
	var lead: int = int(s.score[1]) - int(s.score[0])
	if lead < 0:
		lv.aggression = minf(0.9, lv.aggression + 0.12)
		notes.append("Đối thủ đang bị dẫn điểm và sẽ tăng áp lực.")
	elif lead > 0:
		lv.aggression = maxf(0.15, lv.aggression - 0.08)
		lv.defend = minf(0.85, lv.defend + 0.08)
		notes.append("Đối thủ đang dẫn điểm và sẽ đánh thận trọng hơn.")
	for zone in [["leg", ["low_kick", "low_kick"]], ["body", ["body_kick", "body_kick"]], ["head", ["head_kick", "hook"]]]:
		if float(s.me.hp[zone[0]]) < 75.0:
			ai.bias.append_array(zone[1])
	if not ai.bias.is_empty():
		notes.append("Đối thủ sẽ nhắm vào chỗ cậu đang đau.")
	if int(s.me.takedowns) > 0:
		ai.td_defend = minf(0.85, lv.defend + 0.15)
		notes.append("Đối thủ sẽ canh chống vật kỹ hơn.")
	ai.level = lv
	return notes
