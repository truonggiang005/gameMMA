class_name CareerState
extends Resource
## Dữ liệu sự nghiệp MỚI của save game. Chỉ chứa dữ liệu; luật nằm trong CareerService.
## Chỉ số, thể trạng, cân nặng, thành tích, xếp hạng, quan hệ NPC, ngày: KHÔNG lưu lại ở đây.

var money := CareerConfig.START_MONEY
var fame := CareerConfig.START_FAME
var contract := {}        # {promotion, purse, bouts_left, expires, negotiated, signed}
var contract_offer := {}  # hợp đồng đang chờ ký
var offer := {}           # lời mời thi đấu đang chờ
var next_offer_day := 1
var last_event_day := 0
var inbox: Array = []     # sự kiện chờ người chơi chọn
var log: Array = []       # [{day, text}]
var ledger: Array = []    # [{day, amount, reason}]
var rivalries := {}       # "promo/fighter" -> 0..100, cho võ sĩ trong danh bạ (không có NPC)
var plan := "balanced"    # lịch tập tuần
var prep := {}            # chuẩn bị cho trận kế tiếp: {bout_id, opponent, tactic, tempo, auto, scouted}
var mental_mods := {}     # tâm lý cộng vào trận kế tiếp
var seen := {}            # khoá các việc chỉ xảy ra một lần
var daily := {}           # việc mỗi ngày một lần -> ngày đã làm
var serial := 0

const _KEYS := ["money", "fame", "contract", "contract_offer", "offer", "next_offer_day", "last_event_day",
	"inbox", "log", "ledger", "rivalries", "plan", "prep", "mental_mods", "seen", "daily", "serial"]

## Ép cân trên giao diện: mỗi ngày trong lịch một lần.
func can_cut(day: int) -> bool:
	return daily.get("cut", 0) != day

func to_dict() -> Dictionary:
	var d := {}
	for key in _KEYS:
		var value = get(key)
		d[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	return d

## Save cũ không có mục "career": giữ nguyên giá trị hiện tại (mặc định).
func from_dict(d: Dictionary) -> void:
	for key in _KEYS:
		if not d.has(key):
			continue
		var value: Variant = TournamentState._restore(d[key])
		if typeof(value) == typeof(get(key)):
			set(key, value)
	emit_changed()
