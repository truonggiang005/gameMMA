class_name MobileUI
extends RefCounted
## Bộ giao diện & điều hướng dùng chung cho bản Mobile (Android/iOS).
## Tăng cỡ chữ/nút, tạo card rõ ràng, thanh điều hướng liên kết đủ 8 module
## và khung gợi ý "VIỆC NÊN LÀM TIẾP THEO" để người chơi không phải đoán.
## Khi chạy PC, giữ nguyên tỉ lệ và giao diện gốc.

const ACCENT := Color(0.93, 0.36, 0.16)
const GOOD := Color(0.28, 0.78, 0.45)
const WARN := Color(0.98, 0.42, 0.32)
const INFO := Color(0.36, 0.70, 0.98)
const GOLD := Color(0.98, 0.78, 0.30)
const DIM := Color(0.74, 0.76, 0.82)

const BG_DARK := Color(0.05, 0.05, 0.08)
const BG_CARD := Color(0.10, 0.11, 0.16, 0.96)
const BG_BTN := Color(0.16, 0.18, 0.24, 0.98)
const BG_BTN_PRESS := Color(0.85, 0.32, 0.14, 1.0)
const BG_BTN_HOVER := Color(0.23, 0.25, 0.33, 0.98)
const BORDER := Color(0.95, 0.95, 1.0, 0.20)

## Đủ toàn bộ module của game — không thiếu bất kỳ module nào.
const MODULES := [
	["menu", "Trang chủ"],
	["pvp", "2 máy"],
	["career", "Sự nghiệp"],
	["tournament", "Giải đấu"],
	["media", "Media Day"],
	["training", "Tập luyện"],
	["weigh", "Cân ký"],
	["profile", "Hồ sơ"],
	["chat", "Trò chuyện"],
	["settings", "Cài đặt"],
]

## Nhãn vòng lặp sự nghiệp giúp người chơi hiểu luồng chơi ngay lập tức.
const LOOP_STEPS := ["Tập luyện", "Nhận kèo / Giải", "Cân ký", "Hồi phục", "Vào trận"]

static func is_mobile() -> bool:
	var os_name := OS.get_name()
	return os_name == "Android" or os_name == "iOS" or DisplayServer.is_touchscreen_available()

## Quy đổi cỡ chữ dễ đọc trên màn hình điện thoại (không để chữ 12-16 px quá bé).
static func font_size(base_size: int) -> int:
	if not is_mobile():
		return base_size
	if base_size <= 13:
		return 17
	if base_size <= 15:
		return 19
	if base_size <= 17:
		return 21
	if base_size <= 19:
		return 23
	if base_size <= 22:
		return 25
	if base_size <= 26:
		return 29
	return base_size + 4

static func btn_height(base_h := 40) -> int:
	if not is_mobile():
		return base_h
	return maxi(54, roundi(float(base_h) * 1.38))

static func bar_height(base_h := 14) -> int:
	if not is_mobile():
		return base_h
	return maxi(20, roundi(float(base_h) * 1.45))

## Lề an toàn theo tai thỏ / bo góc màn hình (quy về toạ độ viewport logic).
static func safe_margins(vp: Viewport) -> Dictionary:
	var out := {"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}
	if not is_mobile() or vp == null:
		return out
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var vs := vp.get_visible_rect().size
	if win.x <= 0.0 or win.y <= 0.0 or safe.size.x <= 0 or safe.size.y <= 0:
		return out
	var sx := vs.x / win.x
	var sy := vs.y / win.y
	out.left = clampf(float(safe.position.x) * sx, 0.0, 90.0)
	out.top = clampf(float(safe.position.y) * sy, 0.0, 50.0)
	out.right = clampf((win.x - float(safe.position.x + safe.size.x)) * sx, 0.0, 90.0)
	out.bottom = clampf((win.y - float(safe.position.y + safe.size.y)) * sy, 0.0, 50.0)
	return out

static func apply_root_margins(root: Control, vp: Viewport, base := 14) -> void:
	var sf := safe_margins(vp)
	root.anchor_left = 0.0
	root.anchor_top = 0.0
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.offset_left = base + float(sf.left)
	root.offset_top = base + float(sf.top)
	root.offset_right = -(base + float(sf.right))
	root.offset_bottom = -(base + float(sf.bottom))

## Theme cỡ chữ và nút lớn áp dụng toàn cục cho bản Mobile.
static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20

	var sb_norm := _style(BG_BTN, BORDER, 10, 18, 12)
	var sb_hover := _style(BG_BTN_HOVER, ACCENT, 10, 18, 12)
	var sb_press := _style(BG_BTN_PRESS, Color.WHITE, 10, 18, 12)
	var sb_dis := _style(Color(0.10, 0.10, 0.13, 0.72), Color(1, 1, 1, 0.08), 10, 18, 12)

	for cls in ["Button", "OptionButton", "CheckButton"]:
		t.set_font_size("font_size", cls, 21)
		t.set_stylebox("normal", cls, sb_norm)
		t.set_stylebox("hover", cls, sb_hover)
		t.set_stylebox("pressed", cls, sb_press)
		t.set_stylebox("focus", cls, sb_hover)
		t.set_stylebox("disabled", cls, sb_dis)

	t.set_font_size("font_size", "Label", 20)
	t.set_font_size("font_size", "LineEdit", 21)
	t.set_stylebox("normal", "LineEdit", _style(Color(0.08, 0.09, 0.13), BORDER, 8, 14, 12))
	t.set_stylebox("focus", "LineEdit", _style(Color(0.10, 0.12, 0.17), ACCENT, 8, 14, 12))
	t.set_font_size("font_size", "SpinBox", 21)

	t.set_font_size("font_size", "TabContainer", 20)
	t.set_font_size("font_size", "TabBar", 20)
	var tab_sel := _style(Color(0.20, 0.14, 0.11), ACCENT, 10, 20, 12)
	var tab_unsel := _style(Color(0.10, 0.11, 0.15), Color(1, 1, 1, 0.12), 10, 16, 10)
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_unselected", "TabContainer", tab_unsel)
	t.set_stylebox("tab_hovered", "TabContainer", sb_hover)
	t.set_stylebox("panel", "TabContainer", _style(Color(0.07, 0.08, 0.11, 0.92), Color(1, 1, 1, 0.10), 10, 10, 10))

	# Thanh cuộn to dễ kéo bằng ngón tay.
	var scroll_bg := _style(Color(0.08, 0.08, 0.10, 0.55), Color.TRANSPARENT, 6, 8, 8)
	var scroll_grab := _style(Color(0.45, 0.46, 0.54, 0.85), Color.TRANSPARENT, 6, 10, 10)
	t.set_stylebox("scroll", "VScrollBar", scroll_bg)
	t.set_stylebox("grabber", "VScrollBar", scroll_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", _style(ACCENT, Color.TRANSPARENT, 6, 10, 10))
	t.set_stylebox("grabber_pressed", "VScrollBar", _style(ACCENT, Color.TRANSPARENT, 6, 10, 10))
	t.set_stylebox("scroll", "HScrollBar", scroll_bg)
	t.set_stylebox("grabber", "HScrollBar", scroll_grab)

	# Thanh trượt dễ kéo hơn.
	var slider_track := _style(Color(0.18, 0.20, 0.26), Color.TRANSPARENT, 6, 0, 10)
	var slider_fill := _style(ACCENT, Color.TRANSPARENT, 6, 0, 10)
	t.set_stylebox("slider", "HSlider", slider_track)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	# PopupMenu chữ to dễ chạm.
	t.set_font_size("font_size", "PopupMenu", 22)
	t.set_constant("v_separation", "PopupMenu", 14)

	# ProgressBar bo tròn rõ ràng.
	var pb_bg := _style(Color(0.08, 0.08, 0.11, 0.88), Color(1, 1, 1, 0.16), 6, 0, 0)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	return t

## Khung thẻ bo góc giúp tách rõ từng nhóm thông tin / thao tác.
## Đặt MOUSE_FILTER_IGNORE để không chặn thao tác vuốt cuộn trong ScrollContainer.
static func card(parent: Node, border_color := Color(1, 1, 1, 0.14), bg_color := BG_CARD, pad := 14) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := _style(bg_color, border_color, 12, pad, pad)
	sb.border_width_left = 3
	panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(panel)
	var inner := VBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	panel.add_child(inner)
	return inner

## Tô màu nút theo vai trò: "primary", "success", "danger", "info", "nav_active", "default".
static func style_button(b: Button, kind := "default") -> Button:
	var bg := BG_BTN
	var border := BORDER
	var hover := BG_BTN_HOVER
	match kind:
		"primary":
			bg = Color(0.84, 0.31, 0.13, 1.0)
			border = Color(1.0, 0.72, 0.50, 0.90)
			hover = Color(0.95, 0.40, 0.19, 1.0)
		"success":
			bg = Color(0.16, 0.48, 0.28, 1.0)
			border = Color(0.42, 0.88, 0.56, 0.85)
			hover = Color(0.22, 0.60, 0.35, 1.0)
		"danger":
			bg = Color(0.48, 0.14, 0.14, 1.0)
			border = Color(0.96, 0.42, 0.38, 0.85)
			hover = Color(0.62, 0.18, 0.18, 1.0)
		"info":
			bg = Color(0.14, 0.28, 0.46, 1.0)
			border = Color(0.45, 0.74, 1.0, 0.85)
			hover = Color(0.19, 0.36, 0.58, 1.0)
		"nav_active":
			bg = Color(0.32, 0.16, 0.10, 1.0)
			border = ACCENT
			hover = Color(0.42, 0.21, 0.12, 1.0)
	b.add_theme_stylebox_override("normal", _style(bg, border, 10, 16, 10))
	b.add_theme_stylebox_override("hover", _style(hover, Color.WHITE, 10, 16, 10))
	b.add_theme_stylebox_override("pressed", _style(BG_BTN_PRESS, Color.WHITE, 10, 16, 10))
	b.add_theme_stylebox_override("focus", _style(hover, border, 10, 16, 10))
	return b

const BADGE_RED := Color(0.92, 0.20, 0.18, 1.0)

## Nguồn dữ liệu badge thực do main.gd gán (không dùng thông báo giả).
static var badge_source: Callable

## Trả về {module_id: count} hiện tại.
static func get_badges() -> Dictionary:
	if badge_source.is_valid():
		var res = badge_source.call()
		if res is Dictionary:
			return res
	return {}

## Tính số việc đang chờ / cần xử lý thực tế cho từng module.
static func compute_badges(career: CareerService, tournament: TournamentService, chat: ChatService, data: FighterData) -> Dictionary:
	var b := {"menu": 0, "pvp": 0, "career": 0, "tournament": 0, "media": 0, "training": 0, "weigh": 0, "profile": 0, "chat": 0, "settings": 0}
	if data == null:
		return b
	var c := data.body_condition
	var w := data.body_weight
	var t := data.training

	# Sự nghiệp: sự kiện chờ + lời mời + đề nghị hợp đồng + hôm nay là ngày thi đấu.
	if career != null:
		var cs := career.state
		b.career = cs.inbox.size() + (0 if cs.offer.is_empty() else 1) + (0 if cs.contract_offer.is_empty() else 1)
		var nf := career.next_fight()
		if not nf.is_empty() and int(nf.days_left) <= 0:
			b.career += 1
		# Tập luyện: có lịch tập hôm nay và chưa tập buổi nào, đủ sức tập.
		var wd := GameCalendar.weekday(career.today())
		var plan_row: Array = CareerConfig.PLANS.get(cs.plan, ["", [[], [], [], [], [], [], []]])[1]
		var slot: Array = plan_row[wd] if wd >= 0 and wd < plan_row.size() else []
		if not slot.is_empty() and t.sessions_today() == 0 and c.get_energy() >= 40.0 and c.get_fatigue() < 70.0 and c.get_active_injuries().is_empty():
			b.training = 1

	# Giải đấu & Cân ký: sự kiện đã tới ngày hoặc cần ép cân / cân ký / hồi phục.
	if tournament != null:
		var comp := tournament.active_competition()
		if not comp.is_empty():
			var ev := tournament.next_event(comp)
			if not ev.is_empty():
				var mine := tournament.player_bout(ev)
				if (tournament.today() >= int(ev.day) or ev.status == "live") and not mine.is_empty() and mine.result.is_empty():
					b.tournament = 1
		var nb := tournament.next_player_bout()
		if not nb.is_empty():
			var bid: String = nb.bout.id
			var d := PromotionDB.division(nb.promotion, nb.bout.division)
			var weighed := tournament.weighed_in(bid)
			var opens := int(nb.event.day) - TournamentService.WEIGH_IN_DAYS_BEFORE
			var over: float = data.profile.current_weight - float(d.max_kg)
			if not weighed:
				if tournament.today() >= opens or over > 0.001:
					b.weigh = 1
			else:
				var rec := tournament.weigh_record(bid)
				if not rec.is_empty() and not bool(rec.get("recovered", false)):
					b.weigh = 1
			if not data.career.seen.has("media:" + bid):
				b.media = 1

	# Hồ sơ / Thể trạng: chấn thương hoặc kiệt sức hoặc ép cân nguy hiểm.
	var inj := c.get_active_injuries().size()
	if inj > 0:
		b.profile = inj
	elif c.get_energy() < 40.0 or c.get_fatigue() >= 75.0 or w.risk() == FighterWeight.Risk.HIGH:
		b.profile = 1

	# Trò chuyện: có đề xuất chiến thuật chờ duyệt hoặc hội thoại trước/sau trận chưa xong.
	if chat != null:
		if not chat.proposal.is_empty():
			b.chat += 1
		if chat.phase() in ["pre", "post"]:
			for n in chat.npcs:
				if not chat.available_dialogues(n.id).is_empty():
					b.chat += 1
					break
	return b

## Gắn / cập nhật / gỡ chấm đỏ thông báo ở góc trên phải của nút.
static func attach_badge(ctrl: Control, count: int) -> void:
	if ctrl == null:
		return
	var existing := ctrl.get_node_or_null("_badge_dot")
	if count <= 0:
		if existing:
			existing.queue_free()
		return
	var dot: BadgeDot
	if existing is BadgeDot:
		dot = existing
	else:
		if existing:
			existing.queue_free()
		dot = BadgeDot.new()
		dot.name = "_badge_dot"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.add_child(dot)
	dot.count = count
	var sz := 22.0 if is_mobile() else 18.0
	dot.anchor_left = 1.0
	dot.anchor_right = 1.0
	dot.anchor_top = 0.0
	dot.anchor_bottom = 0.0
	dot.offset_right = -2.0
	dot.offset_left = -2.0 - sz
	dot.offset_top = 2.0
	dot.offset_bottom = 2.0 + sz
	dot.queue_redraw()

## Chấm đỏ tròn có viền trắng và số đếm.
class BadgeDot extends Control:
	var count := 0

	func _draw() -> void:
		if count <= 0:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 1.0
		draw_circle(c, r, BADGE_RED)
		draw_arc(c, r, 0.0, TAU, 20, Color.WHITE, 1.8)
		var txt := "9+" if count > 9 else str(count)
		var f := get_theme_default_font()
		if f == null:
			f = ThemeDB.fallback_font
		var fs := int(clampf(r * 1.28, 10.0, 14.0))
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, c + Vector2(-tw * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

## Thanh điều hướng ngang cuộn được — liên kết đủ 8 module kèm chấm đỏ trực tiếp.
static func build_nav_bar(parent: Node, current_id: String, on_navigate: Callable) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar_h := 58 if is_mobile() else 44
	scroll.custom_minimum_size = Vector2(0, bar_h + 6)
	parent.add_child(scroll)
	enable_touch_scroll(scroll, "horizontal")

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scroll.add_child(row)

	var badges := get_badges()
	var map := {}
	for m in MODULES:
		var mid: String = m[0]
		var lbl: String = m[1]
		var active := mid == current_id
		var b := Button.new()
		b.text = ("● " if active else "") + lbl
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(150 if is_mobile() else 118, 54 if is_mobile() else 38)
		b.add_theme_font_size_override("font_size", 19 if is_mobile() else 14)
		style_button(b, "nav_active" if active else "default")
		if active:
			b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.80))
		else:
			b.pressed.connect(func(): on_navigate.call(mid))
		row.add_child(b)
		attach_badge(b, int(badges.get(mid, 0)))
		map[mid] = b
	scroll.set_meta("_nav_buttons", map)
	return scroll

## Bật cuộn cảm ứng mượt (kéo theo ngón tay + quán tính khi vẩy) cho ScrollContainer.
static func enable_touch_scroll(scroll: ScrollContainer, axis := "vertical") -> void:
	if scroll == null or scroll.has_node("_touch_scroller"):
		return
	scroll.scroll_deadzone = 12
	scroll.follow_focus = false
	var sc := SmoothTouchScroller.new()
	sc.name = "_touch_scroller"
	sc.axis = axis
	scroll.add_child(sc)

## Bộ cuộn cảm ứng quán tính cho ScrollContainer (giống cuộn gốc trên Android/iOS).
class SmoothTouchScroller extends Node:
	const DRAG_START_PX := 12.0
	const FRICTION := 4.8
	const MAX_VEL := 2800.0

	var axis := "vertical"   # "vertical" | "horizontal"
	var _scroll: ScrollContainer
	var _finger := -1
	var _down_pos := Vector2.ZERO
	var _last_pos := Vector2.ZERO
	var _last_usec := 0
	var _dragging := false
	var _pos_f := 0.0
	var _vel := 0.0

	func _ready() -> void:
		_scroll = get_parent() as ScrollContainer

	func _is_vertical() -> bool:
		return axis == "vertical"

	func _bar() -> ScrollBar:
		return _scroll.get_v_scroll_bar() if _is_vertical() else _scroll.get_h_scroll_bar()

	func _max_scroll() -> float:
		var bar := _bar()
		if bar == null:
			return 0.0
		return maxf(0.0, bar.max_value - bar.page)

	func _current_scroll() -> float:
		return float(_scroll.scroll_vertical if _is_vertical() else _scroll.scroll_horizontal)

	func _set_scroll(v: float) -> void:
		var clamped := clampf(v, 0.0, _max_scroll())
		_pos_f = clamped
		if _is_vertical():
			_scroll.scroll_vertical = roundi(clamped)
		else:
			_scroll.scroll_horizontal = roundi(clamped)

	func _hit_slider(node: Node, pos: Vector2) -> bool:
		if node is HSlider and node.is_visible_in_tree() and (node as Control).get_global_rect().has_point(pos):
			return true
		for ch in node.get_children():
			if ch is Control and (ch as Control).visible:
				if _hit_slider(ch, pos):
					return true
		return false

	func _has_deeper_scroller(node: Node, pos: Vector2) -> bool:
		for ch in node.get_children():
			if ch is ScrollContainer and ch.is_visible_in_tree() and (ch as Control).get_global_rect().has_point(pos):
				var child_sc := ch.get_node_or_null("_touch_scroller") as SmoothTouchScroller
				if child_sc != null and child_sc._max_scroll() > 0.5:
					return true
			if _has_deeper_scroller(ch, pos):
				return true
		return false

	func _blocked_by_higher_layer(pos: Vector2) -> bool:
		var my_layer := _canvas_layer_of(_scroll)
		var root := get_tree().root if get_tree() else null
		if root == null:
			return false
		return _any_higher_visible_overlay(root, my_layer, pos)

	func _canvas_layer_of(n: Node) -> int:
		var cur := n
		while cur != null:
			if cur is CanvasLayer:
				return (cur as CanvasLayer).layer
			cur = cur.get_parent()
		return 0

	func _any_higher_visible_overlay(node: Node, my_layer: int, pos: Vector2) -> bool:
		if node is CanvasLayer and (node as CanvasLayer).visible and (node as CanvasLayer).layer > my_layer:
			for ch in node.get_children():
				if ch is Control and (ch as Control).visible and (ch as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE and (ch as Control).get_global_rect().has_point(pos):
					return true
		for ch in node.get_children():
			if _any_higher_visible_overlay(ch, my_layer, pos):
				return true
		return false

	func _input(event: InputEvent) -> void:
		if _scroll == null or not _scroll.is_visible_in_tree():
			return
		if event is InputEventScreenTouch:
			if event.pressed:
				if _finger >= 0:
					return
				var p: Vector2 = event.position
				if not _scroll.get_global_rect().has_point(p):
					return
				if _blocked_by_higher_layer(p):
					return
				if _has_deeper_scroller(_scroll, p):
					return
				if _is_vertical() and _hit_slider(_scroll, p):
					return
				if _max_scroll() <= 0.5:
					return
				_finger = event.index
				_down_pos = p
				_last_pos = p
				_last_usec = Time.get_ticks_usec()
				_dragging = false
				_vel = 0.0
				_pos_f = _current_scroll()
			elif event.index == _finger:
				var was_dragging := _dragging
				_finger = -1
				_dragging = false
				if was_dragging:
					get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag and event.index == _finger:
			var p: Vector2 = event.position
			var total := p - _down_pos
			if not _dragging:
				var primary := absf(total.y) if _is_vertical() else absf(total.x)
				var cross := absf(total.x) if _is_vertical() else absf(total.y)
				if primary < DRAG_START_PX:
					return
				# Nhường cho kéo thanh trượt ngang / cuộn trục khác nếu vuốt chéo rõ.
				if cross > primary * 1.15:
					_finger = -1
					return
				_dragging = true
				_pos_f = _current_scroll()
				_last_pos = p
				_last_usec = Time.get_ticks_usec()
				get_viewport().set_input_as_handled()
				return
			var now_usec := Time.get_ticks_usec()
			var dt := clampf(float(now_usec - _last_usec) / 1000000.0, 0.004, 0.1)
			var step := (p.y - _last_pos.y) if _is_vertical() else (p.x - _last_pos.x)
			_last_pos = p
			_last_usec = now_usec
			_set_scroll(_pos_f - step)
			var inst_vel := clampf(-step / dt, -MAX_VEL, MAX_VEL)
			_vel = lerpf(_vel, inst_vel, 0.45)
			get_viewport().set_input_as_handled()

	func _process(delta: float) -> void:
		if _scroll == null or not _scroll.is_visible_in_tree():
			_dragging = false
			_finger = -1
			_vel = 0.0
			return
		if _dragging:
			return
		if absf(_vel) > 12.0:
			var max_s := _max_scroll()
			var next := _pos_f + _vel * delta
			if next <= 0.0 or next >= max_s:
				_set_scroll(next)
				_vel = 0.0
			else:
				_set_scroll(next)
				_vel *= exp(-FRICTION * delta)
		else:
			_vel = 0.0
			_pos_f = _current_scroll()

## Cập nhật lại các chấm đỏ trên thanh điều hướng đã dựng sẵn.
static func refresh_nav_bar(nav: ScrollContainer) -> void:
	if nav == null or not nav.has_meta("_nav_buttons"):
		return
	var map: Dictionary = nav.get_meta("_nav_buttons")
	var badges := get_badges()
	for mid in map:
		attach_badge(map[mid], int(badges.get(mid, 0)))

## Thanh mô tả 5 bước chơi chính (biết ngay mình đang ở bước nào).
static func build_loop_strip(parent: Node, active_step: int) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)
	parent.add_child(row)
	for i in LOOP_STEPS.size():
		var l := Label.new()
		var mark := "✔ " if i < active_step else ("▶ " if i == active_step else "")
		l.text = "%s%d. %s%s" % [mark, i + 1, LOOP_STEPS[i], "  →" if i < LOOP_STEPS.size() - 1 else ""]
		l.add_theme_font_size_override("font_size", font_size(14))
		var col := GOOD if i < active_step else (ACCENT if i == active_step else DIM)
		l.add_theme_color_override("font_color", col)
		row.add_child(l)

## Phân tích trạng thái hiện tại để chỉ ra ĐÚNG 1 việc nên làm tiếp (không phải đoán).
static func next_step_info(career: CareerService) -> Dictionary:
	if career == null:
		return {"step": 0, "title": "Sẵn sàng thi đấu", "desc": "Chọn Tập luyện để nâng chỉ số hoặc vào Giải đấu.", "btn": "Đi Giải đấu", "target": "tournament", "kind": "primary"}
	var s := career.state
	var c := career.data.body_condition
	var next := career.next_fight()
	if not s.inbox.is_empty():
		return {"step": 1, "title": "Có %d sự kiện đang chờ quyết định" % s.inbox.size(), "desc": "Vào tab Sự kiện trong Sự nghiệp để chọn hướng xử lý trước khi hết hạn.", "btn": "Mở Sự kiện", "target": "career_events", "kind": "primary"}
	if not s.offer.is_empty():
		return {"step": 1, "title": "Có lời mời thi đấu: gặp %s" % s.offer.opponent_name, "desc": "Bấm Nhận lời để xếp lịch hoặc Từ chối để chờ kèo khác.", "btn": "Xem lời mời", "target": "career", "kind": "primary"}
	if not next.is_empty():
		var bid: String = next.bout.id
		var d := PromotionDB.division(next.promotion, next.bout.division)
		var weighed := career.tournament.weighed_in(bid)
		var over: float = career.data.profile.current_weight - float(d.max_kg)
		var opens := int(next.day) - TournamentService.WEIGH_IN_DAYS_BEFORE
		if not weighed:
			if over > 0.001:
				return {"step": 2, "title": "Cần giảm %.1f kg để đạt cân hạng %s" % [over, d.name], "desc": "Cân hiện tại %.1f kg / giới hạn %.0f kg. Mở màn Cân ký để ép cân trước ngày %d." % [career.data.profile.current_weight, float(d.max_kg), int(next.day)], "btn": "Đi ép cân / Cân ký", "target": "weigh", "kind": "danger"}
			if career.today() >= opens:
				return {"step": 2, "title": "Đã mở cân ký cho trận gặp %s!" % next.opponent_name, "desc": "Cân đang đạt (%.1f/%.0f kg). Bước lên cân chính thức để được phép thi đấu." % [career.data.profile.current_weight, float(d.max_kg)], "btn": "Cân ký chính thức", "target": "weigh", "kind": "primary"}
			return {"step": 0, "title": "Còn %d ngày nữa tới trận gặp %s" % [maxi(0, int(next.days_left)), next.opponent_name], "desc": "Bạn có thể tập luyện nâng chỉ số hoặc tua nhanh tới ngày cân ký (ngày %d)." % opens, "btn": "Đi Tập luyện", "target": "training", "kind": "info"}
		var rec := career.tournament.weigh_record(bid)
		if not rec.is_empty() and not bool(rec.get("recovered", false)):
			return {"step": 3, "title": "Đã đạt cân! Hãy bù nước & hồi phục", "desc": "Vào mục Hồi phục trong Cân ký để lấy lại thể lực trước khi lên sàn.", "btn": "Đi Hồi phục", "target": "weigh_recovery", "kind": "success"}
		var errors := career.tournament.check_player_bout(bid)
		if errors.is_empty():
			return {"step": 4, "title": "ĐỦ ĐIỀU KIỆN — Sẵn sàng đấu %s!" % next.opponent_name, "desc": "Bạn đã đạt cân và hồi phục. Có thể bàn chiến thuật hoặc vào trận ngay.", "btn": "VÀO TRẬN NGAY", "target": "fight", "kind": "success"}
		return {"step": 3, "title": "Đã đạt cân — chờ ngày thi đấu (%s)" % next.opponent_name, "desc": " ".join(errors), "btn": "Mở Tuần thi đấu", "target": "career_week", "kind": "info"}
	if not c.get_active_injuries().is_empty():
		return {"step": 0, "title": "Đang bị chấn thương", "desc": "Nghỉ ngơi hoặc trị liệu trong Sự nghiệp / Hồ sơ để hồi phục nhanh.", "btn": "Xem Thể trạng", "target": "profile_condition", "kind": "danger"}
	if c.get_energy() < 40.0 or c.get_fatigue() >= 70.0:
		return {"step": 0, "title": "Võ sĩ đang mệt (Năng lượng %.0f)" % c.get_energy(), "desc": "Hãy Nghỉ ngơi 1 ngày trong Tập luyện hoặc Hồ sơ để tránh chấn thương.", "btn": "Đi Nghỉ ngơi", "target": "training", "kind": "danger"}
	return {"step": 1, "title": "Chưa có lịch thi đấu sắp tới", "desc": "Đăng ký Mùa giải hoặc Loại trực tiếp trong Giải đấu, hoặc tua ngày chờ lời mời.", "btn": "Đăng ký Giải đấu", "target": "tournament", "kind": "primary"}

static func _style(bg: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	if border.a > 0.0:
		sb.border_width_left = 2
		sb.border_width_right = 2
		sb.border_width_top = 2
		sb.border_width_bottom = 2
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb
