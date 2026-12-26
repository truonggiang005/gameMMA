class_name DrillCatalog
## Danh sách bài tập hiển thị. Mỗi bài trỏ tới MỘT bài của TrainingConfig: chỉ số tăng, thể lực,
## cân nặng, chấn thương và phạt lặp đều tính theo bài đó. File này chỉ quyết định hình ảnh.

## nhóm: [tên, [[id hoạt ảnh, tên hiển thị, id bài trong TrainingConfig]]]
const GROUPS := {
	"boxing": ["Boxing", [["bag", "Đấm bao cát", "hand_strikes"], ["mitts", "HLV cầm đích", "boxing"], ["combo", "Tổ hợp đòn", "boxing"], ["slip", "Né và phản đòn", "counters"], ["footwork", "Di chuyển chân", "balance"], ["guard", "Phòng thủ", "defense"]]],
	"muay": ["Muay Thai / Kickboxing", [["kick_bag", "Đấm đá bao cát", "muay_thai"], ["kick_pads", "Đá đích", "leg_strikes"], ["knee_elbow", "Gối và chỏ", "muay_thai"], ["kb_combo", "Tổ hợp đòn", "kickboxing"], ["check_counter", "Phản đòn", "counters"]]],
	"wrestling": ["Wrestling", [["pummel", "Vật với bạn tập", "wrestling"], ["single_leg", "Single Leg", "freestyle"], ["double_leg", "Double Leg", "freestyle"], ["sprawl", "Sprawl", "wrestling"], ["td_defense", "Takedown Defense", "wrestling"], ["clinch", "Clinch Practice", "clinch"]]],
	"bjj": ["Brazilian Jiu-Jitsu", [["submit", "Khóa siết", "submissions"], ["escape", "Thoát khóa", "sub_defense"], ["transition", "Chuyển vị trí", "bjj"], ["guard_pos", "Guard", "bjj"], ["mount", "Mount", "ground_control"], ["side_control", "Side Control", "ground_control"], ["ground_control", "Ground Control", "ground_control"]]],
	"sc": ["Strength & Conditioning", [["weights", "Tập tạ", "strength"], ["pushup", "Chống đẩy", "strength"], ["squat", "Squat", "strength"], ["pullup", "Pull-up", "strength"], ["running", "Chạy bộ", "cardio"], ["burpee", "Tập thể lực", "cardio"], ["rope", "Tập sức bền", "endurance"], ["sprint", "Tập tốc độ", "speed"], ["stretch", "Linh hoạt", "flexibility"], ["balance", "Thăng bằng", "balance"]]],
	"mental": ["Mental Training", [["coach_talk", "Trao đổi với HLV", "discipline"], ["analysis", "Phân tích chiến thuật", "tactics"], ["meditate", "Tập trung tinh thần", "focus"], ["mental_prep", "Chuẩn bị tâm lý", "composure"]]],
}

static func drills(group: String) -> Array:
	return GROUPS[group][1]

static func find(id: String) -> Array:
	for g in GROUPS:
		for d in GROUPS[g][1]:
			if d[0] == id:
				return d
	return []
