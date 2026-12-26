class_name CareerConfig
extends RefCounted
## Số liệu cân bằng của Career Mode. Tiền là đơn vị trong game (VNĐ mô phỏng).

const START_MONEY := 5_000_000
const START_FAME := 5
const BASE_PURSE := 5_000_000
const TITLE_PURSE_FACTOR := 2
const CONTRACT_BOUTS := 3
const CONTRACT_DAYS := 120
const NEGOTIATE_RAISE := 1.2
const NEGOTIATE_FAME := 20
const NEGOTIATE_TRUST := 60
const PHYSIO_COST := 2_000_000

const OFFER_NOTICE_DAYS := 14    # nhận lời trước trận bấy nhiêu ngày
const OFFER_VALID_DAYS := 5
const OFFER_RETRY_DAYS := 3
const FIGHT_WEEK_DAYS := 7
const MISSED_GRACE_DAYS := 3
const KO_SUSPENSION_DAYS := 14
const EVENT_EVERY_DAYS := 3
const OFFER_MAX_CUT := 0.06      # được mời khi cân cao hơn trần hạng không quá 6%

const LOG_LIMIT := 60
const LEDGER_LIMIT := 60
const INBOX_LIMIT := 30

## Lịch tuần mẫu: mỗi phần tử là [mã bài trong TrainingConfig, cường độ], rỗng = nghỉ.
const PLANS := {
	"balanced": ["Toàn diện", [["boxing", 1], ["wrestling", 1], ["cardio", 1], [], ["bjj", 1], ["muay_thai", 1], []]],
	"striking": ["Đánh đứng", [["boxing", 1], ["hand_strikes", 2], ["cardio", 1], [], ["kickboxing", 1], ["defense", 1], []]],
	"wrestling": ["Vật", [["wrestling", 2], ["freestyle", 1], ["strength", 1], [], ["clinch", 1], ["endurance", 1], []]],
	"bjj": ["Nhu thuật", [["bjj", 1], ["submissions", 1], ["flexibility", 1], [], ["ground_control", 2], ["sub_defense", 1], []]],
	"conditioning": ["Thể lực", [["cardio", 2], ["strength", 1], ["speed", 1], [], ["endurance", 2], ["balance", 1], []]],
	"taper": ["Giảm tải (tuần thi đấu)", [["tactics", 0], ["defense", 0], ["composure", 0], [], ["focus", 0], [], []]],
}
