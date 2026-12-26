class_name TournamentState
extends Resource

## Phát sau mỗi trận CỦA NGƯỜI CHƠI được ghi nhận (không lưu).
signal bout_recorded(info: Dictionary)
## Toàn bộ dữ liệu giải đấu CỦA SAVE GAME. Chỉ chứa dữ liệu; luật nằm trong TournamentService.
## Người chơi có mã "player"; thành tích của người chơi nằm trong FighterProfile, không lưu bản sao.

var competitions: Array = []   # mùa giải ("season") và giải loại trực tiếp ("cup")
var events: Array = []         # sự kiện kèm Fight Card và kết quả
var records := {}              # "promo/fighter" -> {w, l, d} trong game (trừ người chơi)
var rankings := {}             # "promo/division" -> {fighter_id: {w, l, d, pts, diff}}
var titles := {}               # "promo/division" -> {holder, reigns: [...]}
var history: Array = []        # lịch sử trận đã đấu trong save
var serial := 0

const _KEYS := ["competitions", "events", "records", "rankings", "titles", "history", "serial"]

func to_dict() -> Dictionary:
	var d := {}
	for key in _KEYS:
		var value = get(key)
		d[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	return d

## File lưu cũ chưa có mục này: giữ nguyên dữ liệu hiện tại.
func from_dict(d: Dictionary) -> void:
	for key in _KEYS:
		if d.has(key) and (typeof(d[key]) == typeof(get(key)) or key == "serial"):
			set(key, _restore(d[key]))
	emit_changed()

## JSON đọc mọi số nguyên thành float: đưa về int để hiển thị và so sánh đúng.
static func _restore(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return value.map(func(v): return _restore(v))
	if value is Dictionary:
		var out := {}
		for k in value:
			out[k] = _restore(value[k])
		return out
	return value
