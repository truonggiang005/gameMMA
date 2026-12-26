class_name TrainingConfig
extends RefCounted
## Toàn bộ số liệu cân bằng và danh sách bài tập. Muốn chỉnh game: sửa file này.

enum Intensity { LIGHT, MEDIUM, HIGH }

const INTENSITY_NAMES := ["Nhẹ", "Trung bình", "Cao"]
## [hệ số tăng chỉ số, hệ số tốn năng lượng, hệ số mệt mỏi]
const INTENSITY := [[0.6, 0.65, 0.6], [1.0, 1.0, 1.0], [1.4, 1.5, 1.65]]
## phút: [hệ số tăng chỉ số, hệ số tiêu hao]. Tập dài thì lợi ích tăng chậm hơn chi phí.
const DURATIONS := {30: [0.6, 0.5], 60: [1.0, 1.0], 90: [1.3, 1.5]}

const DISCIPLINE_NAMES := {"striking": "Đánh đứng", "grappling": "Vật và khóa siết", "conditioning": "Thể lực", "mental": "Tinh thần"}

## Tăng chỉ số: xem FighterTraining.expected_gain()
const BASE_GAIN := 0.5          # điểm / buổi 60 phút, cường độ trung bình, chỉ số 50
const GROWTH_RATE := 1.0        # núm chỉnh tốc độ phát triển chung
const LEVEL_EXPONENT := 1.5     # càng lớn thì chỉ số cao càng khó tăng
const MAX_LEVEL_FACTOR := 1.5
const RANDOM_SPREAD := 0.15     # dao động ±15%
const REPEAT_PENALTY := 0.35    # mỗi lần lặp cùng bài trong REPEAT_WINDOW ngày
const REPEAT_WINDOW := 3
## Theo FighterCondition.Status (không kể INJURED): Tuyệt vời .. Kiệt sức
const READINESS := [1.05, 1.0, 0.9, 0.6, 0.3]

## Giới hạn
const MAX_SESSIONS_PER_DAY := 2
const MAX_FATIGUE_TO_TRAIN := 90.0
const FATIGUE_STACKING := 200.0  # mệt 100 thì buổi tập gây mệt thêm 50%
const OVERLOAD_FATIGUE := 70.0
const OVERLOAD_ENERGY := 30.0
const OVERLOAD_STRAIN := 8.0     # căng thẳng (làm chậm hồi phục) mỗi lần quá tải
const WATER_PER_DAY := 1.0       # kg nước tối đa bù lại mỗi ngày nghỉ

const A := FighterInjury.Area
const HEAD := [A.HEAD, A.FACE, A.NECK]
const PUNCH := [A.SHOULDER, A.ARM, A.HAND]
const KICK := [A.KNEE, A.LEG, A.FOOT]
const TRUNK := [A.RIB, A.BACK]

## (static var vì GDScript không cho ghép mảng trong const)
## id: [tên, bộ môn, năng lượng/60p, mệt mỏi/60p, kg mất/60p, {chỉ số: trọng số}, vùng chịu tải]
static var EXERCISES := {
	"boxing": ["Quyền Anh", "striking", 24, 16, 0.3, {"accuracy": 1.0, "combination": 1.0, "punch_speed": 0.5, "defense": 0.5}, HEAD + PUNCH + TRUNK],
	"muay_thai": ["Muay Thái", "striking", 28, 20, 0.4, {"clinch": 1.0, "kick_power": 1.0, "timing": 0.5, "balance": 0.5}, HEAD + PUNCH + KICK + TRUNK],
	"kickboxing": ["Kickboxing", "striking", 27, 19, 0.4, {"combination": 1.0, "kick_speed": 1.0, "punch_speed": 0.5, "cardio": 0.5}, HEAD + PUNCH + KICK + TRUNK],
	"hand_strikes": ["Luyện đòn tay", "striking", 20, 14, 0.2, {"punch_power": 1.0, "punch_speed": 1.0, "accuracy": 0.5}, PUNCH],
	"leg_strikes": ["Luyện đòn chân", "striking", 22, 16, 0.2, {"kick_power": 1.0, "kick_speed": 1.0, "balance": 0.5}, KICK],
	"counters": ["Luyện phản đòn", "striking", 18, 12, 0.2, {"counter_ability": 1.0, "timing": 1.0, "fight_iq": 0.5}, HEAD + PUNCH],
	"defense": ["Luyện phòng thủ", "striking", 18, 12, 0.2, {"defense": 1.0, "timing": 0.5, "composure": 0.5}, HEAD + [A.ARM, A.RIB]],

	"wrestling": ["Đấu vật", "grappling", 30, 22, 0.5, {"takedown": 1.0, "takedown_defense": 1.0, "strength": 0.5}, [A.NECK, A.SHOULDER, A.BACK, A.KNEE, A.RIB]],
	"freestyle": ["Vật tự do", "grappling", 30, 22, 0.5, {"wrestling": 1.0, "takedown": 0.5, "agility": 0.5}, [A.NECK, A.SHOULDER, A.BACK, A.KNEE, A.LEG]],
	"clinch": ["Vật áp sát", "grappling", 26, 18, 0.3, {"clinch": 1.0, "takedown_defense": 0.5, "balance": 0.5}, [A.NECK, A.SHOULDER, A.ARM, A.RIB, A.BACK]],
	"bjj": ["Nhu thuật Brazil", "grappling", 23, 16, 0.3, {"submission": 0.5, "submission_defense": 0.5, "ground_control": 0.5, "fight_iq": 0.5}, [A.NECK, A.SHOULDER, A.ARM, A.BACK, A.KNEE]],
	"submissions": ["Khóa siết", "grappling", 20, 14, 0.2, {"submission": 1.0, "ground_control": 0.5}, [A.NECK, A.ARM, A.HAND, A.KNEE]],
	"sub_defense": ["Phòng thủ khóa siết", "grappling", 20, 14, 0.2, {"submission_defense": 1.0, "composure": 0.5}, [A.NECK, A.SHOULDER, A.ARM, A.KNEE, A.FOOT]],
	"ground_control": ["Kiểm soát dưới sàn", "grappling", 24, 17, 0.3, {"ground_control": 1.0, "ground_striking": 1.0, "strength": 0.5}, [A.SHOULDER, A.HAND, A.BACK, A.KNEE, A.RIB]],

	"strength": ["Tập sức mạnh", "conditioning", 26, 20, 0.1, {"strength": 1.0, "punch_power": 0.3, "kick_power": 0.3}, [A.SHOULDER, A.ARM, A.HAND, A.BACK, A.KNEE, A.LEG]],
	"endurance": ["Tập sức bền", "conditioning", 30, 22, 0.6, {"endurance": 1.0, "cardio": 0.5, "discipline": 0.3}, KICK + TRUNK],
	"speed": ["Tập tốc độ", "conditioning", 24, 16, 0.3, {"speed": 1.0, "agility": 0.5}, KICK],
	"flexibility": ["Tập sự linh hoạt", "conditioning", 10, 5, 0.1, {"agility": 1.0, "recovery": 0.5}, [A.BACK, A.LEG, A.KNEE, A.SHOULDER]],
	"balance": ["Tập khả năng giữ thăng bằng", "conditioning", 14, 8, 0.1, {"balance": 1.0, "agility": 0.3}, KICK],
	"cardio": ["Tập thể lực tim mạch", "conditioning", 30, 21, 0.7, {"cardio": 1.0, "endurance": 0.5, "recovery": 0.3}, KICK + [A.RIB]],

	"focus": ["Luyện tập trung", "mental", 8, 4, 0.0, {"focus": 1.0, "accuracy": 0.3}, []],
	"tactics": ["Luyện tư duy chiến đấu", "mental", 10, 5, 0.0, {"fight_iq": 1.0, "counter_ability": 0.3}, []],
	"composure": ["Luyện khả năng giữ bình tĩnh", "mental", 9, 4, 0.0, {"composure": 1.0, "confidence": 0.5}, []],
	"discipline": ["Luyện kỷ luật", "mental", 12, 7, 0.0, {"discipline": 1.0, "focus": 0.3}, []],
}

static func exercise(id: String) -> Dictionary:
	if not EXERCISES.has(id):
		return {}
	var e: Array = EXERCISES[id]
	return {"id": id, "name": e[0], "discipline": e[1], "energy": float(e[2]), "fatigue": float(e[3]), "sweat": float(e[4]), "attributes": e[5], "areas": e[6]}

static func exercise_ids(discipline: String) -> Array:
	return EXERCISES.keys().filter(func(id): return EXERCISES[id][1] == discipline)
