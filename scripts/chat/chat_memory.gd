class_name ChatMemory
## Trí nhớ dài hạn: ghi các mốc đáng nhớ, khi cần chỉ lấy lại vài mục liên quan.
## Lịch sử chat bị cắt ở HISTORY_LIMIT nhưng mục đã ghi ở đây vẫn còn.

const LIMIT := 200
const MAX_CHARS := 1200
const WEIGHT := {"promise": 5.0, "disagreement": 4.0, "result": 4.0, "event": 2.5}
const PROMISE := ["hứa", "cam kết", "xin thề", "em thề", "tôi thề", "nhất định sẽ"]
const DISAGREE := ["không đồng ý", "không đồng tình", "phản đối", "không chấp nhận"]
const STOP := ["của", "là", "và", "thì", "mà", "có", "không", "cho", "với", "này", "đó", "em", "anh", "chị", "thầy", "tôi", "bạn", "cậu", "con", "bác", "mày", "tao", "được", "sẽ", "đã", "đang", "gì", "nào", "rồi", "nhé", "ạ", "ơi", "một", "các", "những", "về", "ra", "vào", "lại", "như", "thế", "để", "đi"]

## npc rỗng = chuyện ai cũng biết (kết quả trận, cân ký).
static func add(state: ChatState, npc: String, kind: String, text: String, day: int, key := "") -> void:
	if key != "" and state.memories.any(func(m): return m.get("key", "") == key):
		return
	state.memories.append({"npc": npc, "kind": kind, "text": text, "day": day, "key": key})
	while state.memories.size() > LIMIT:
		# Bỏ sự kiện thường trước, giữ lời hứa và bất đồng lâu hơn.
		var drop := 0
		for i in state.memories.size():
			if state.memories[i].kind == "event":
				drop = i
				break
		state.memories.remove_at(drop)
	state.emit_changed()

## Nhận biết đơn giản theo từ khoá; "" nếu không có gì đặc biệt.
static func detect(text: String) -> String:
	var t := text.to_lower()
	for word in DISAGREE:
		if word in t:
			return "disagreement"
	for word in PROMISE:
		var i := t.find(word)
		if i >= 0 and not t.left(i).strip_edges().ends_with("không") and not "?" in t:
			return "promise"
	return ""

static func words(text: String) -> Dictionary:
	var out := {}
	var t := text.to_lower()
	for mark in [".", ",", "?", "!", "\"", "(", ")", ":", ";", "“", "”"]:
		t = t.replace(mark, " ")
	for w in t.split(" ", false):
		if w.length() > 1 and not w in STOP:
			out[w] = true
	return out

static func _overlap(a: Dictionary, text: String) -> int:
	var n := 0
	for w in words(text):
		if a.has(w):
			n += 1
	return n

## Các mục nhớ phù hợp nhất cho NPC này, cộng vài câu cũ của người chơi khớp chủ đề.
## recent: số tin nhắn cuối đã gửi nguyên văn, không lặp lại.
static func retrieve(state: ChatState, npc: String, query: String, day: int, recent: int, limit := 6) -> Array:
	var q := words(query)
	var scored := []
	for m in state.memories:
		if m.npc != "" and m.npc != npc:
			continue
		var score: float = WEIGHT.get(m.kind, 1.0) + 2.0 * _overlap(q, m.text) + 3.0 / (1.0 + maxi(0, day - int(m.day)))
		scored.append([score, m.text])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out := scored.slice(0, limit).map(func(s): return s[1])
	var history: Array = state.history.get(npc, [])
	var old := []
	for i in maxi(0, history.size() - recent):
		var msg: Dictionary = history[i]
		var hits := _overlap(q, msg.text) if msg.from == "player" else 0
		if hits >= 2:
			old.append([hits, "Ngày %d võ sĩ từng nói: \"%s\"" % [int(msg.day), str(msg.text).left(160)]])
	old.sort_custom(func(a, b): return a[0] > b[0])
	out.append_array(old.slice(0, 3).map(func(s): return s[1]))
	var total := 0
	var kept := []
	for text in out:
		total += str(text).length()
		if total <= MAX_CHARS:
			kept.append(text)
	return kept
