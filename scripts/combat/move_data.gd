class_name MoveData
extends Resource
## Thông số một đòn đánh. Chỉnh số ở đây để cân bằng game.

var title: String
var limb: String          # "lhand", "rhand", "rfoot"
var damage: float
var stamina_cost: float
var startup: float        # giây trước khi đòn có hiệu lực
var active: float         # giây đòn có thể trúng
var recovery: float       # giây thu đòn (sơ hở)
var target: Vector3       # điểm đích trong hệ toạ độ võ sĩ (-Z là phía trước)
var arc: float            # độ cong ngang của đòn (hook, đá vòng)

static func make(p_title: String, p_limb: String, dmg: float, cost: float, st: float, ac: float, rec: float, tgt: Vector3, p_arc := 0.0) -> MoveData:
	var m := MoveData.new()
	m.title = p_title
	m.limb = p_limb
	m.damage = dmg
	m.stamina_cost = cost
	m.startup = st
	m.active = ac
	m.recovery = rec
	m.target = tgt
	m.arc = p_arc
	return m

static func library() -> Dictionary:
	return {
		"jab": make("Jab", "lhand", 4.0, 4.0, 0.12, 0.08, 0.18, Vector3(-0.08, 1.62, -1.05)),
		"cross": make("Cross", "rhand", 8.0, 8.0, 0.22, 0.09, 0.30, Vector3(0.0, 1.62, -1.12)),
		"hook": make("Hook", "lhand", 11.0, 11.0, 0.30, 0.10, 0.38, Vector3(0.05, 1.64, -0.92), -0.55),
		"uppercut": make("Uppercut", "rhand", 9.0, 10.0, 0.30, 0.10, 0.38, Vector3(0.0, 1.62, -0.90)),
		"low_kick": make("Đá thấp", "rfoot", 8.0, 10.0, 0.30, 0.10, 0.38, Vector3(-0.05, 0.50, -1.15), 0.55),
		"body_kick": make("Đá tạt sườn", "rfoot", 12.0, 14.0, 0.38, 0.11, 0.45, Vector3(-0.05, 1.15, -1.18), 0.65),
		"head_kick": make("Đá đầu", "rfoot", 19.0, 22.0, 0.52, 0.11, 0.62, Vector3(-0.05, 1.65, -1.12), 0.70),
	}
