class_name FighterPortrait
extends Control
## Hệ thống ảnh chân dung võ sĩ LC / NPC / Người chơi.
## Ưu tiên ảnh riêng tại res://assets/portraits/fighters/<id>.png (nếu người dùng bổ sung ảnh thật),
## sau đó tự động chọn bộ chân dung minh hoạ theo giới tính, khu vực và lối đánh kèm cờ quốc tịch,
## huy hiệu Vô địch (C) và thứ hạng (#1..#15).

const CUSTOM_DIR := "res://assets/portraits/fighters/"
const ARCH_DIR := "res://assets/portraits/"

const RING_RED := Color(0.90, 0.22, 0.18)
const RING_BLUE := Color(0.26, 0.58, 0.96)
const RING_GOLD := Color(0.98, 0.78, 0.28)
const RING_DIM := Color(0.45, 0.48, 0.56)

static var _tex_cache := {}

var portrait_id := ""
var display_name := ""
var nationality := ""
var gender := "nam"
var style := "Cân bằng"
var role := "fighter"      # "fighter" | "player" | "coach" | "reporter" | "manager" | "teammate" | "promoter" | "owner"
var is_champion := false
var rank_num := 0
var ring_color := RING_DIM
var flip_h := false
var _tex: Texture2D = null

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func create_for_lc(entry: Dictionary, size_px := 72, p_ring := RING_DIM, game_champ := false) -> FighterPortrait:
	var p := FighterPortrait.new()
	p.custom_minimum_size = Vector2(size_px, size_px)
	var fid := str(entry.get("id", ""))
	p.portrait_id = fid
	p.display_name = str(entry.get("name", "?"))
	p.nationality = str(entry.get("nationality", ""))
	p.gender = str(entry.get("gender", "nam"))
	p.style = SimFighter.style(entry) if not entry.is_empty() else "Cân bằng"
	p.is_champion = game_champ or bool(entry.get("champion", false))
	p.rank_num = int(entry.get("rank", 0))
	p.ring_color = RING_GOLD if p.is_champion else p_ring
	p.flip_h = (absi(fid.hash()) % 2) == 1
	p._resolve_texture()
	return p

static func create_for_player(data: FighterData, size_px := 72, p_ring := RING_RED, is_champ := false) -> FighterPortrait:
	var p := FighterPortrait.new()
	p.custom_minimum_size = Vector2(size_px, size_px)
	p.portrait_id = "player"
	p.display_name = data.display_name if data else "Bạn"
	p.nationality = "VN"
	p.gender = data.profile.gender if data else "nam"
	p.style = "Cân bằng"
	p.role = "player"
	p.is_champion = is_champ
	p.ring_color = RING_GOLD if is_champ else p_ring
	p._resolve_texture()
	return p

static func create_for_npc(npc: Dictionary, size_px := 56, p_ring := RING_DIM) -> FighterPortrait:
	var p := FighterPortrait.new()
	p.custom_minimum_size = Vector2(size_px, size_px)
	var nid := str(npc.get("id", ""))
	p.portrait_id = nid
	p.display_name = str(npc.get("name", "?"))
	p.nationality = "VN"
	p.gender = "nu" if nid in ["manager", "reporter"] else "nam"
	p.style = str(npc.get("style", "Cân bằng"))
	p.role = str(npc.get("role", "other"))
	p.ring_color = Color.html(str(npc.get("color", "#6b7280"))) if p_ring == RING_DIM else p_ring
	p.flip_h = (absi(nid.hash()) % 2) == 1 and p.role == "opponent"
	p._resolve_texture()
	return p

static func create_for_corner(pid: String, fid: String, player_data: FighterData, is_champ: bool, size_px := 80, p_ring := RING_RED) -> FighterPortrait:
	if fid == TournamentService.PLAYER:
		return create_for_player(player_data, size_px, p_ring, is_champ)
	var entry := PromotionDB.fighter(pid, fid)
	if entry.is_empty():
		var p := FighterPortrait.new()
		p.custom_minimum_size = Vector2(size_px, size_px)
		p.portrait_id = fid
		p.display_name = fid
		p.ring_color = p_ring
		p._resolve_texture()
		return p
	return create_for_lc(entry, size_px, p_ring, is_champ)

static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			tex = res
	_tex_cache[path] = tex
	return tex

static func pick_archetype_name(p_id: String, p_role: String, p_gender: String, p_nation: String, p_style: String, p_champ: bool) -> String:
	if p_role == "coach" or p_role == "owner":
		return "npc_coach"
	if p_role == "media" or p_role == "manager":
		return "npc_reporter" if p_gender == "nu" else "npc_coach"
	if p_role == "player":
		return "vn_fighter_f" if p_gender == "nu" else ("vn_champ_m" if p_champ else "vn_striker_m")
	if p_gender == "nu":
		return "vn_fighter_f" if p_nation in ["VN", "KH", "TH", "PH", "MM", "CN", ""] else "intl_fighter_f"
	if p_champ and p_nation in ["VN", ""]:
		return "vn_champ_m"
	if p_nation in ["RU", "UZ", "TJ"]:
		return "intl_central_asia_m"
	if p_nation in ["BR", "US", "ZA", "GB", "FR", "NZ"]:
		return "intl_west_m"
	if p_nation in ["TH", "CN", "KH", "PH", "MM"]:
		return "intl_east_asia_m"
	# Võ sĩ Việt Nam: chia đều theo lối đánh + hash để danh sách trông phong phú.
	if p_style in ["Đô vật", "BJJ"]:
		return "vn_grappler_m"
	if p_style == "Tay đấm":
		return "vn_striker_m"
	var h := absi(p_id.hash()) % 3
	return ["vn_striker_m", "vn_grappler_m", "vn_champ_m"][h]

func _resolve_texture() -> void:
	_tex = null
	if portrait_id != "":
		var custom_path := CUSTOM_DIR + portrait_id + ".png"
		var custom_tex := _load_tex(custom_path)
		if custom_tex != null:
			_tex = custom_tex
			return
	var arch := pick_archetype_name(portrait_id, role, gender, nationality, style, is_champion)
	_tex = _load_tex(ARCH_DIR + arch + ".png")

func is_custom_photo() -> bool:
	return portrait_id != "" and ResourceLoader.exists(CUSTOM_DIR + portrait_id + ".png")

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 12.0 or h < 12.0:
		return
	var r := Rect2(Vector2.ZERO, size)
	var border := maxf(2.0, minf(w, h) * 0.045)

	# Nền khung tối
	draw_rect(r, Color(0.08, 0.09, 0.13))

	# Ảnh chân dung (cắt gọn bên trong viền)
	var inner := Rect2(Vector2(border, border), Vector2(w - border * 2.0, h - border * 2.0))
	if _tex != null:
		if flip_h:
			draw_set_transform(Vector2(inner.position.x + inner.size.x, inner.position.y), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(_tex, Rect2(Vector2.ZERO, inner.size), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect(_tex, inner, false)
	else:
		# Fallback gọn gàng khi thiếu ảnh (vd: test headless chưa import).
		draw_rect(inner, Color(ring_color.r * 0.25, ring_color.g * 0.25, ring_color.b * 0.25, 1.0))
		var words := display_name.split(" ")
		var ini := (words[0].left(1) + (words[words.size() - 1].left(1) if words.size() > 1 else "")).to_upper()
		var font := get_theme_default_font()
		if font == null:
			font = ThemeDB.fallback_font
		var fs := maxi(12, roundi(minf(w, h) * 0.34))
		var tw := font.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((w - tw) * 0.5, h * 0.5 + fs * 0.35), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

	# Viền khung màu góc / vàng vô địch
	draw_rect(r, ring_color, false, border)

	# Huy hiệu Vô địch (góc trên trái)
	if is_champion and minf(w, h) >= 44.0:
		var bw := clampf(w * 0.30, 18.0, 30.0)
		var badge := Rect2(border + 2.0, border + 2.0, bw, bw * 0.78)
		draw_rect(badge, RING_GOLD)
		draw_rect(badge, Color(0.28, 0.18, 0.04), false, 1.2)
		var font := get_theme_default_font()
		if font == null:
			font = ThemeDB.fallback_font
		var fs := maxi(9, roundi(bw * 0.58))
		var tw := font.get_string_size("C", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, badge.position + Vector2((badge.size.x - tw) * 0.5, badge.size.y * 0.78), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.18, 0.10, 0.02))
	elif rank_num > 0 and minf(w, h) >= 48.0:
		var tag := "#%d" % rank_num
		var font := get_theme_default_font()
		if font == null:
			font = ThemeDB.fallback_font
		var fs := maxi(9, roundi(minf(w, h) * 0.17))
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pill := Rect2(border + 2.0, border + 2.0, tw + 8.0, fs + 5.0)
		draw_rect(pill, Color(0.06, 0.06, 0.09, 0.88))
		draw_rect(pill, ring_color, false, 1.0)
		draw_string(font, pill.position + Vector2(4.0, fs + 1.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

	# Cờ quốc tịch vector nhỏ ở góc dưới phải
	if nationality != "" and minf(w, h) >= 46.0:
		var fw := clampf(w * 0.28, 16.0, 30.0)
		var fh := fw * 0.66
		var fr := Rect2(w - border - fw - 2.0, h - border - fh - 2.0, fw, fh)
		_draw_flag(fr, nationality)
		draw_rect(fr, Color(0.95, 0.95, 0.95, 0.75), false, 1.0)

func _draw_flag(r: Rect2, code: String) -> void:
	match code:
		"VN":
			draw_rect(r, Color(0.85, 0.14, 0.14))
			draw_circle(r.get_center(), minf(r.size.x, r.size.y) * 0.26, Color(0.99, 0.84, 0.16))
		"RU":
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y / 3.0)), Color.WHITE)
			draw_rect(Rect2(r.position + Vector2(0, r.size.y / 3.0), Vector2(r.size.x, r.size.y / 3.0)), Color(0.08, 0.28, 0.72))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * 2.0 / 3.0), Vector2(r.size.x, r.size.y / 3.0)), Color(0.84, 0.14, 0.14))
		"TH":
			draw_rect(r, Color(0.82, 0.14, 0.16))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.18), Vector2(r.size.x, r.size.y * 0.64)), Color.WHITE)
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.34), Vector2(r.size.x, r.size.y * 0.32)), Color(0.14, 0.20, 0.48))
		"CN":
			draw_rect(r, Color(0.86, 0.12, 0.12))
			draw_circle(r.position + Vector2(r.size.x * 0.28, r.size.y * 0.34), r.size.y * 0.18, Color(0.98, 0.86, 0.18))
		"BR":
			draw_rect(r, Color(0.10, 0.62, 0.26))
			draw_colored_polygon(PackedVector2Array([
				Vector2(r.get_center().x, r.position.y + r.size.y * 0.16),
				Vector2(r.end.x - r.size.x * 0.14, r.get_center().y),
				Vector2(r.get_center().x, r.end.y - r.size.y * 0.16),
				Vector2(r.position.x + r.size.x * 0.14, r.get_center().y),
			]), Color(0.98, 0.84, 0.12))
			draw_circle(r.get_center(), r.size.y * 0.18, Color(0.12, 0.24, 0.64))
		"FR":
			draw_rect(Rect2(r.position, Vector2(r.size.x / 3.0, r.size.y)), Color(0.08, 0.26, 0.68))
			draw_rect(Rect2(r.position + Vector2(r.size.x / 3.0, 0), Vector2(r.size.x / 3.0, r.size.y)), Color.WHITE)
			draw_rect(Rect2(r.position + Vector2(r.size.x * 2.0 / 3.0, 0), Vector2(r.size.x / 3.0, r.size.y)), Color(0.86, 0.16, 0.16))
		"UZ":
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y / 3.0)), Color(0.10, 0.62, 0.84))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y / 3.0), Vector2(r.size.x, r.size.y / 3.0)), Color.WHITE)
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * 2.0 / 3.0), Vector2(r.size.x, r.size.y / 3.0)), Color(0.14, 0.68, 0.30))
		"KH":
			draw_rect(r, Color(0.08, 0.20, 0.66))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.25), Vector2(r.size.x, r.size.y * 0.50)), Color(0.86, 0.14, 0.16))
			draw_rect(Rect2(r.get_center() - Vector2(r.size.x * 0.18, r.size.y * 0.12), Vector2(r.size.x * 0.36, r.size.y * 0.24)), Color.WHITE)
		"TJ":
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y / 3.0)), Color(0.82, 0.14, 0.16))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y / 3.0), Vector2(r.size.x, r.size.y / 3.0)), Color.WHITE)
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * 2.0 / 3.0), Vector2(r.size.x, r.size.y / 3.0)), Color(0.10, 0.52, 0.24))
		"US", "GB", "NZ":
			draw_rect(r, Color(0.08, 0.18, 0.52))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.40), Vector2(r.size.x, r.size.y * 0.20)), Color(0.86, 0.14, 0.18))
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.40, 0), Vector2(r.size.x * 0.20, r.size.y)), Color(0.86, 0.14, 0.18))
		_:
			draw_rect(r, Color(0.20, 0.24, 0.32))
			var font := get_theme_default_font()
			if font == null:
				font = ThemeDB.fallback_font
			var fs := maxi(7, roundi(r.size.y * 0.62))
			var tw := font.get_string_size(code.left(2), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, r.position + Vector2((r.size.x - tw) * 0.5, r.size.y * 0.78), code.left(2), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
