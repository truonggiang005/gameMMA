class_name GrapplePanel
extends Control
## Gợi ý phím theo vị trí, thanh thời điểm chống vật và thanh khoá siết.
## Người chơi luôn là võ sĩ đỏ.

var fm: FightManager
## Người chơi cục bộ (Host = red, Client PvP = blue). Mặc định null = fm.red.
var local_fighter: Fighter = null
## "buttons" hoặc "swipe" (chỉ ảnh hưởng văn bản gợi ý trên thiết bị cảm ứng).
var control_mode := "buttons"

func show_state(p_fm: FightManager) -> void:
	fm = p_fm
	queue_redraw()

func _text(t: String, y: float, fs: int, c := Color.WHITE) -> void:
	if MobileUI.is_mobile():
		if control_mode == "swipe":
			for r in [
				["BẤM CHUỘT PHẢI LIÊN TỤC!", "CHẠM LIÊN TỤC ĐỂ SIẾT!"],
				["BẤM SPACE LIÊN TỤC ĐỂ THOÁT!", "CHẠM LIÊN TỤC ĐỂ THOÁT!"],
				["bấm SPACE khi vạch vào vùng xanh!", "CHẠM THANH XANH hoặc VÙNG TRÁI!"],
				["Chuột trái: chỏ", "Chạm phải: chỏ"],
				["Chuột phải: gối", "Vuốt phải lên/ngang: gối"],
				["Chuột trái: đấm", "Chạm phải: đấm"],
				["Chuột phải: ", "Vuốt phải lên: "],
				["Q: quật ngã", "Vuốt trái lên: quật ngã"],
				["E: tách ra", "Vuốt trái xuống: tách ra"],
				["Q: lên vị trí", "Vuốt trái lên: lên vị trí"],
				["Q: lật thế", "Vuốt trái lên: lật thế"],
				["Q: cải thiện vị trí", "Vuốt trái lên: cải thiện vị trí"],
				["E: đứng dậy", "Vuốt trái xuống: đứng dậy"],
				["E: thoát đứng dậy", "Vuốt trái xuống: thoát đứng dậy"],
				["Ctrl: đỡ", "Giữ phải: đỡ"],
			]:
				t = t.replace(r[0], r[1])
		else:
			for r in [
				["BẤM CHUỘT PHẢI LIÊN TỤC!", "BẤM NÚT SIẾT! LIÊN TỤC!"],
				["BẤM SPACE LIÊN TỤC ĐỂ THOÁT!", "BẤM NÚT THOÁT! LIÊN TỤC!"],
				["bấm SPACE khi vạch vào vùng xanh!", "CHẠM THANH XANH hoặc NÚT CHỐNG!"],
				["Chuột trái: chỏ", "CHỎ"],
				["Chuột phải: gối", "GỐI"],
				["Chuột trái: đấm", "ĐẤM SÀN"],
				["Chuột phải: ", "KHOÁ: "],
				["Q: quật ngã", "QUẬT"],
				["E: tách ra", "THOÁT"],
				["Q: lên vị trí", "LÊN THẾ"],
				["Q: lật thế", "LẬT THẾ"],
				["Q: cải thiện vị trí", "THOÁT THẾ"],
				["E: đứng dậy", "ĐỨNG"],
				["E: thoát đứng dậy", "THOÁT"],
				["Ctrl: đỡ", "Giữ ĐỠ"],
			]:
				t = t.replace(r[0], r[1])
	var f := get_theme_default_font()
	var x := (size.x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) * 0.5
	draw_string_outline(f, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color.BLACK)
	draw_string(f, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

func _draw() -> void:
	if not fm or fm.phase != FightManager.Phase.FIGHT:
		return
	var g := fm.grapple
	var me := local_fighter if local_fighter != null else fm.red
	var mobile := MobileUI.is_mobile()
	var bar_w := 480.0 if mobile else 400.0
	var bar_h := 48.0 if mobile else 20.0
	var base := size.y - (165.0 if mobile else 130.0)
	var bar := Rect2(size.x * 0.5 - bar_w * 0.5, base, bar_w, bar_h)
	if g.mode == Grappling.Mode.SUB:
		var attacking: bool = g.action.actor == me
		_text("%s - %s" % [g.sub_name, "BẤM CHUỘT PHẢI LIÊN TỤC!" if attacking else "BẤM SPACE LIÊN TỤC ĐỂ THOÁT!"], base - 16, 25 if mobile else 22, Color.YELLOW)
		draw_rect(bar, Color(0.1, 0.1, 0.1, 0.92))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(g.gauge / 100.0, 0, 1), bar.size.y)), Color(0.9, 0.2, 0.2) if not attacking else Color(0.2, 0.8, 0.3))
		draw_rect(bar, Color.WHITE, false, 3.0 if mobile else 2.0)
		return
	var hint := ""
	if g.mode == Grappling.Mode.CLINCH:
		hint = "CLINCH  ·  Chuột trái: chỏ  ·  Chuột phải: gối  ·  Q: quật ngã  ·  E: tách ra"
	elif g.mode == Grappling.Mode.GROUND:
		var keys := ["Chuột trái: đấm"]
		if g.top == me:
			if g.pos < Grappling.Pos.BACK:
				keys.append("Q: lên vị trí")
			keys.append("E: đứng dậy")
		else:
			keys.append("Q: " + ("lật thế" if g.pos == Grappling.Pos.GUARD else "cải thiện vị trí"))
			if g.pos <= Grappling.Pos.HALF:
				keys.append("E: thoát đứng dậy")
		if g.sub_for(me) != "":
			keys.append("Chuột phải: " + g.sub_for(me))
		keys.append("Ctrl: đỡ")
		hint = "%s (%s)  ·  %s" % [Grappling.POS_NAMES[g.pos], "TRÊN" if g.top == me else "DƯỚI", "  ·  ".join(keys)]
	if hint != "":
		_text(hint, 178.0 if mobile else base + 50, 20 if mobile else 17)
	if g.action.is_empty():
		return
	var mine: bool = g.action.actor == me
	var label: String = Grappling.ACTIONS[g.action.kind][2]
	var d := g.duration()
	if mine:
		_text("Đang: " + label, base - 16, 23 if mobile else 20)
	else:
		_text("ĐỐI THỦ: %s - bấm SPACE khi vạch vào vùng xanh!" % label, base - 16, 23 if mobile else 20, Color.YELLOW)
	draw_rect(bar, Color(0.1, 0.1, 0.1, 0.92))
	if not mine:
		var w := g.window()
		var green := Color(0.4, 0.4, 0.4) if g.action.locked else Color(0.2, 0.85, 0.35)
		draw_rect(Rect2(bar.position + Vector2(bar.size.x * w.x / d, 0), Vector2(bar.size.x * (w.y - w.x) / d, bar.size.y)), green)
	var x: float = bar.position.x + bar.size.x * clampf(g.action.t / d, 0, 1)
	draw_line(Vector2(x, base - 6), Vector2(x, base + bar_h + 6), Color.WHITE, 5.0 if mobile else 4.0)
	draw_rect(bar, Color.WHITE, false, 3.0 if mobile else 2.0)
