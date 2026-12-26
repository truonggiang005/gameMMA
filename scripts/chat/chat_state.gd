class_name ChatState
extends Resource
## Toàn bộ dữ liệu Chat & Talk được lưu: quan hệ, lịch sử, cờ, sự kiện, hồ sơ từng trận.
## Chỉ chứa dữ liệu. Mọi thay đổi có luật nằm trong ChatService.

const HISTORY_LIMIT := 100
const PAST_LIMIT := 20

var relations := {}            # npc_id -> {relationship, trust, respect, rivalry?}
var history := {}              # npc_id -> [{from, text, time, day, fight_id, kind, source}]
var flags := {}                # cờ lâu dài (mở nhánh hội thoại)
var events: Array = []         # [{id, key, fight_id, source, day}]
var story: Array = []          # [{fight_id, npc, text, day}]
var memories: Array = []       # trí nhớ dài hạn, xem ChatMemory
var used := {}                 # "npc/dialogue" -> ngày đã dùng (hội thoại thường)
var fight := {}                # hồ sơ trận hiện tại, rỗng = chưa có
var past: Array = []           # hồ sơ các trận cũ, không bao giờ được áp dụng lại

static func new_fight(style: String, day: int) -> Dictionary:
	return {
		"id": "F-" + Crypto.new().generate_random_bytes(6).hex_encode(),
		"style": style, "level": "", "status": "pre", "day": day,
		"mental": {}, "plan": {"tactic": "balanced", "tempo": "normal", "auto": false},
		"corner": [], "rounds": [], "flags": {}, "used": {}, "result": "", "method": "",
	}

func archive_fight() -> void:
	if fight.is_empty():
		return
	past.append(fight)
	while past.size() > PAST_LIMIT:
		past.pop_front()
	fight = {}

func add_message(npc_id: String, msg: Dictionary) -> void:
	if not history.has(npc_id):
		history[npc_id] = []
	var list: Array = history[npc_id]
	list.append(msg)
	while list.size() > HISTORY_LIMIT:
		list.pop_front()
	emit_changed()

## Bản sao: người đọc không sửa được lịch sử.
func messages(npc_id: String) -> Array:
	return history.get(npc_id, []).duplicate(true)

func to_dict() -> Dictionary:
	return {
		"relations": relations, "history": history, "flags": flags, "events": events,
		"story": story, "memories": memories, "used": used, "fight": fight, "past": past,
	}.duplicate(true)

## File lưu cũ chưa có mục này: giữ nguyên dữ liệu hiện tại.
func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	for key in ["relations", "history", "flags", "used", "fight"]:
		if d.get(key) is Dictionary:
			set(key, d[key].duplicate(true))
	for key in ["events", "story", "memories", "past"]:
		if d.get(key) is Array:
			set(key, d[key].duplicate(true))
	# Game tắt giữa trận: trận đó bị huỷ, không áp dụng sang trận sau.
	if fight.get("status", "") == "active":
		fight.status = "aborted"
	emit_changed()
