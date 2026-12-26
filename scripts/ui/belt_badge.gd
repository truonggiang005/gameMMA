class_name BeltBadge
extends Control
## Huy hiệu Đai vô địch MMA (LION Championship) vẽ bằng vector để sắc nét ở mọi độ phân giải.

var division_label := "70KG"
var holder_name := ""
var defenses := 0
var is_vacant := true
var is_player := false

func configure(p_div: String, p_holder := "", p_defenses := 0, p_vacant := true, p_player := false) -> BeltBadge:
	division_label = p_div.to_upper()
	holder_name = p_holder
	defenses = p_defenses
	is_vacant = p_vacant
	is_player = p_player
	queue_redraw()
	return self

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 76)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 24.0:
		return
	var cx := w * 0.5
	var cy := h * 0.5
	var s := minf(w / 220.0, h / 76.0)

	var gold_hi := Color(0.99, 0.85, 0.38) if not is_vacant else Color(0.68, 0.65, 0.56)
	var gold_mid := Color(0.84, 0.62, 0.16) if not is_vacant else Color(0.46, 0.44, 0.38)
	var gold_dk := Color(0.46, 0.31, 0.06) if not is_vacant else Color(0.24, 0.23, 0.20)
	var leather := Color(0.11, 0.09, 0.08)
	var leather_edge := Color(0.28, 0.22, 0.16)
	var gem := Color(0.92, 0.18, 0.16) if is_player else (Color(0.20, 0.78, 0.46) if not is_vacant else Color(0.45, 0.45, 0.48))

	# Dây da chính
	var strap_h := 28.0 * s
	var strap := Rect2(cx - 104.0 * s, cy - strap_h * 0.5, 208.0 * s, strap_h)
	draw_rect(strap, leather)
	draw_rect(strap, leather_edge, false, 1.8 * s)
	# Viền chỉ da
	draw_line(strap.position + Vector2(6 * s, 4 * s), strap.position + Vector2(strap.size.x - 6 * s, 4 * s), Color(0.42, 0.34, 0.24, 0.5), 1.0)
	draw_line(strap.position + Vector2(6 * s, strap.size.y - 4 * s), strap.position + Vector2(strap.size.x - 6 * s, strap.size.y - 4 * s), Color(0.42, 0.34, 0.24, 0.5), 1.0)

	# Hai mảng vàng bên hông (side plates)
	for side in [-1.0, 1.0]:
		var px: float = cx + float(side) * 64.0 * s
		var pts := PackedVector2Array([
			Vector2(px - 18 * s, cy - 16 * s),
			Vector2(px + 18 * s, cy - 16 * s),
			Vector2(px + 22 * s, cy),
			Vector2(px + 18 * s, cy + 16 * s),
			Vector2(px - 18 * s, cy + 16 * s),
			Vector2(px - 22 * s, cy),
		])
		draw_colored_polygon(pts, gold_mid)
		draw_polyline(pts + PackedVector2Array([pts[0]]), gold_hi, 1.6 * s)
		draw_circle(Vector2(px, cy), 5.0 * s, gold_dk)
		draw_circle(Vector2(px, cy), 3.0 * s, gem)

	# Đá nhỏ phụ trên đai
	for side in [-1.0, 1.0]:
		draw_circle(Vector2(cx + side * 90.0 * s, cy), 3.2 * s, gold_mid)

	# Hào quang nhẹ nếu đã có chủ
	if not is_vacant:
		draw_circle(Vector2(cx, cy), 34.0 * s, Color(gold_hi.r, gold_hi.g, gold_hi.b, 0.14))

	# Mặt chính trung tâm (bát giác MMA Championship)
	var plate := PackedVector2Array([
		Vector2(cx - 24 * s, cy - 30 * s),
		Vector2(cx + 24 * s, cy - 30 * s),
		Vector2(cx + 42 * s, cy - 14 * s),
		Vector2(cx + 42 * s, cy + 14 * s),
		Vector2(cx + 24 * s, cy + 30 * s),
		Vector2(cx - 24 * s, cy + 30 * s),
		Vector2(cx - 42 * s, cy + 14 * s),
		Vector2(cx - 42 * s, cy - 14 * s),
	])
	draw_colored_polygon(plate, gold_dk)
	var inner := PackedVector2Array([
		Vector2(cx - 21 * s, cy - 26 * s),
		Vector2(cx + 21 * s, cy - 26 * s),
		Vector2(cx + 37 * s, cy - 12 * s),
		Vector2(cx + 37 * s, cy + 12 * s),
		Vector2(cx + 21 * s, cy + 26 * s),
		Vector2(cx - 21 * s, cy + 26 * s),
		Vector2(cx - 37 * s, cy + 12 * s),
		Vector2(cx - 37 * s, cy - 12 * s),
	])
	draw_colored_polygon(inner, gold_hi)
	draw_polyline(plate + PackedVector2Array([plate[0]]), gold_hi, 2.0 * s)

	# Nền tâm tối nổi bật chữ LC
	var core := Rect2(cx - 29 * s, cy - 15 * s, 58 * s, 30 * s)
	draw_rect(core, Color(0.14, 0.09, 0.05))
	draw_rect(core, gold_mid, false, 1.5 * s)

	# Vương miện nhỏ phía trên
	var crown := PackedVector2Array([
		Vector2(cx - 12 * s, cy - 17 * s),
		Vector2(cx - 14 * s, cy - 23 * s),
		Vector2(cx - 5 * s, cy - 19 * s),
		Vector2(cx, cy - 25 * s),
		Vector2(cx + 5 * s, cy - 19 * s),
		Vector2(cx + 14 * s, cy - 23 * s),
		Vector2(cx + 12 * s, cy - 17 * s),
	])
	draw_colored_polygon(crown, gold_dk)

	# Chữ "LC" và hạng cân
	var font := get_theme_default_font()
	if font == null:
		font = ThemeDB.fallback_font
	var fs_lc := maxi(10, roundi(14.0 * s))
	var tw_lc := font.get_string_size("LC", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_lc).x
	draw_string(font, Vector2(cx - tw_lc * 0.5, cy - 1.0 * s), "LC", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_lc, gold_hi)
	var sub := division_label.replace(" NAM", " NAM").replace(" NỮ", " NỮ").left(8)
	var fs_sub := maxi(8, roundi(9.0 * s))
	var tw_sub := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_sub).x
	draw_string(font, Vector2(cx - tw_sub * 0.5, cy + 10.5 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_sub, Color.WHITE)

	# Đính đá hồng ngọc hai bên mặt chính
	draw_circle(Vector2(cx - 31 * s, cy), 3.3 * s, gem)
	draw_circle(Vector2(cx + 31 * s, cy), 3.3 * s, gem)

	# Các ngôi sao thể hiện số lần bảo vệ đai (tối đa 5 sao hiển thị, nếu >5 ghi số)
	var stars := mini(defenses, 5)
	if stars > 0:
		var spacing := 9.0 * s
		var sx := cx - (stars - 1) * spacing * 0.5
		for i in stars:
			draw_circle(Vector2(sx + i * spacing, cy + 21.0 * s), 2.5 * s, Color(0.95, 0.25, 0.18))
			draw_circle(Vector2(sx + i * spacing, cy + 21.0 * s), 1.3 * s, Color.WHITE)
	elif is_vacant:
		var vt := "TRỐNG"
		var fs_v := maxi(8, roundi(8.5 * s))
		var tw_v := font.get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_v).x
		draw_string(font, Vector2(cx - tw_v * 0.5, cy + 23.0 * s), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_v, Color(0.2, 0.16, 0.12))
