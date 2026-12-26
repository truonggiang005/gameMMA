class_name PromotionDB
extends RefCounted
## Dữ liệu NGOÀI ĐỜI THỰC của các tổ chức (chỉ đọc). Kết quả trong game không bao giờ ghi vào đây.
## Thêm tổ chức: thêm một mục vào promotions.json, trỏ "fighters" tới file võ sĩ của nó.

const PATH := "res://data/tournament/promotions.json"
const STATUS_NAMES := {"champion": "Nhà vô địch", "active": "Đang thi đấu", "former": "Võ sĩ cũ", "unknown": "Chưa xác định"}
const COUNTRIES := {"VN": "Việt Nam", "UZ": "Uzbekistan", "RU": "Nga", "KH": "Campuchia", "CN": "Trung Quốc", "TH": "Thái Lan", "BR": "Brazil", "US": "Mỹ", "PH": "Philippines", "TJ": "Tajikistan", "MM": "Myanmar", "ZA": "Nam Phi", "GB": "Anh", "FR": "Pháp", "NZ": "New Zealand"}
const UNKNOWN := "Chưa có thông tin"
const _FOLD := {"a": "àáạảãâầấậẩẫăằắặẳẵ", "e": "èéẹẻẽêềếệểễ", "i": "ìíịỉĩ", "o": "òóọỏõôồốộổỗơờớợởỡ", "u": "ùúụủũưừứựửữ", "y": "ỳýỵỷỹ", "d": "đ"}

static var _promotions: Array = []
static var _books := {}   # promotion_id -> {source, list, by_id}

static func _read(path: String) -> Variant:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		push_error("Dữ liệu giải đấu hỏng hoặc thiếu: %s" % path)
	return parsed

static func promotions() -> Array:
	if _promotions.is_empty():
		var parsed = _read(PATH)
		if parsed is Array:
			_promotions = parsed
	return _promotions

static func promotion(id: String) -> Dictionary:
	for p in promotions():
		if p.id == id:
			return p
	return {}

static func division(pid: String, did: String) -> Dictionary:
	for d in promotion(pid).get("divisions", []):
		if d.id == did:
			return d
	return {}

static func _book(pid: String) -> Dictionary:
	if not _books.has(pid):
		var book := {"source": {}, "list": [], "by_id": {}}
		var path: String = promotion(pid).get("fighters", "")
		var parsed = _read(path) if path != "" else null
		if parsed is Dictionary:
			book.source = parsed.source
			book.list = parsed.fighters
			for f in book.list:
				for key in ["wins", "losses", "draws", "rank"]:
					f[key] = int(f[key])
				book.by_id[f.id] = f
		_books[pid] = book
	return _books[pid]

static func source(pid: String) -> Dictionary:
	return _book(pid).source

static func fighters(pid: String) -> Array:
	return _book(pid).list

static func fighter(pid: String, fid: String) -> Dictionary:
	return _book(pid).by_id.get(fid, {})

static func country(code: String) -> String:
	return COUNTRIES.get(code, code if code != "" else UNKNOWN)

## Chữ thường, bỏ dấu: gõ "luong" vẫn tìm được "Lượng".
static func fold(text: String) -> String:
	var out := ""
	for ch in text.to_lower():
		var mapped := ch
		for base in _FOLD:
			if ch in _FOLD[base]:
				mapped = base
				break
		out += mapped
	return out

## Bộ lọc rỗng ("") nghĩa là không lọc.
static func search(pid: String, text := "", division_id := "", nationality := "", status := "") -> Array:
	var needle := fold(text.strip_edges())
	return fighters(pid).filter(func(f):
		return (needle == "" or needle in fold(f.name)) \
			and (division_id == "" or f.division == division_id) \
			and (nationality == "" or f.nationality == nationality) \
			and (status == "" or f.status == status))
