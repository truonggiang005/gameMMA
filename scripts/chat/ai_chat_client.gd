class_name AIChatClient
extends Node
## Gọi nhà cung cấp AI. Chỉ trả về CHỮ; không biết và không chạm tới dữ liệu game.
## Cấu hình: user://ai_config.json (xem docs/ai_config.example.json). Không ghi khoá vào mã nguồn.

const CONFIG_PATH := "user://ai_config.json"
const PROVIDERS := ["openai_compatible", "anthropic"]

var config := {
	"provider": "off", "url": "", "model": "", "api_key": "",
	"api_key_env": "FIGHTER_LIFE_AI_KEY", "timeout": 20.0, "max_tokens": 700,
}

func load_config(path := CONFIG_PATH) -> void:
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("Cấu hình AI không đọc được: %s" % path)
		return
	config.merge(json.data, true)

## Ghi vào user:// (ngoài gói Export). Khoá lưu dạng chữ thường trên máy người chơi.
func save_config(path := CONFIG_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(config, "\t"))
	return true

## Khoá chỉ được gửi qua HTTPS; HTTP chỉ cho máy chủ chạy ngay trên máy này.
static func is_safe_url(url: String) -> bool:
	if url.begins_with("https://"):
		return true
	var rest := url.trim_prefix("http://")
	if rest == url or "@" in rest:
		return false
	return rest.get_slice("/", 0).get_slice(":", 0) in ["127.0.0.1", "localhost"]

func api_key() -> String:
	var from_env := OS.get_environment(str(config.api_key_env))
	return from_env if from_env != "" else str(config.api_key)

func is_enabled() -> bool:
	if not config.provider in PROVIDERS or not is_safe_url(str(config.url)) or str(config.model) == "":
		return false
	return config.provider != "anthropic" or api_key() != ""

func build_request(system: String, messages: Array) -> Dictionary:
	var headers := PackedStringArray(["Content-Type: application/json"])
	var body := {"model": config.model, "max_tokens": int(config.max_tokens)}
	if config.provider == "anthropic":
		headers.append("x-api-key: " + api_key())
		headers.append("anthropic-version: 2023-06-01")
		body["system"] = system
		body["messages"] = messages
	else:
		if api_key() != "":
			headers.append("Authorization: Bearer " + api_key())
		body["messages"] = [{"role": "system", "content": system}] + messages
	return {"url": str(config.url), "headers": headers, "body": JSON.stringify(body)}

static func parse_response(provider: String, text: String) -> String:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return ""
	var d: Dictionary = json.data
	if provider == "anthropic":
		if d.get("content") is Array:
			for block in d.content:
				if block is Dictionary and block.get("type") == "text":
					return str(block.get("text", ""))
		return ""
	if d.get("choices") is Array and not d.choices.is_empty() and d.choices[0] is Dictionary:
		var message = d.choices[0].get("message")
		if message is Dictionary and message.get("content") is String:
			return message.content
	return ""

## Chỉ lấy "reply" và "suggestions"; mọi trường khác AI trả về đều bị bỏ.
static func parse_reply(text: String) -> Dictionary:
	var clean := text.replace("```json", "").replace("```", "").strip_edges()
	var out := {"reply": clean.left(800), "suggestions": [], "tactic": ""}
	# Một số mô hình viết thêm lời dẫn trước JSON.
	var open_at := clean.find("{")
	if open_at > 0 and clean.ends_with("}") and "\"reply\"" in clean:
		clean = clean.substr(open_at)
	if not clean.begins_with("{"):
		return out
	var json := JSON.new()
	if json.parse(clean) != OK or not json.data is Dictionary or not json.data.get("reply") is String:
		out.reply = ""
		return out
	out.reply = str(json.data.reply).strip_edges().left(800)
	if json.data.get("suggestions") is Array:
		for s in json.data.suggestions:
			if s is String and out.suggestions.size() < 3:
				out.suggestions.append(s.left(120))
	if json.data.get("tactic") is String:
		out.tactic = json.data.tactic
	return out

func ask(system: String, messages: Array) -> Dictionary:
	var req := build_request(system, messages)
	var http := HTTPRequest.new()
	http.timeout = clampf(float(config.timeout), 1.0, 120.0)
	add_child(http)
	var error := http.request(req.url, req.headers, HTTPClient.METHOD_POST, req.body)
	if error != OK:
		http.queue_free()
		return _fail("Không gửi được yêu cầu (mã %d)." % error)
	var res: Array = await http.request_completed
	http.queue_free()
	if res[0] == HTTPRequest.RESULT_TIMEOUT:
		return _fail("AI phản hồi quá lâu.")
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return _fail("Lỗi kết nối tới AI.")
	if res[1] < 200 or res[1] >= 300:
		return _fail("Nhà cung cấp AI báo lỗi %d." % res[1])
	var body: PackedByteArray = res[3]
	var parsed := parse_reply(parse_response(str(config.provider), body.get_string_from_utf8()))
	if parsed.reply == "":
		return _fail("AI trả về nội dung không đọc được.")
	return {"ok": true, "reply": parsed.reply, "suggestions": parsed.suggestions, "tactic": parsed.tactic, "error": ""}

func _fail(reason: String) -> Dictionary:
	return {"ok": false, "reply": "", "suggestions": [], "error": reason}
