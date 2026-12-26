class_name TouchControls
extends CanvasLayer
## Lớp điều khiển cảm ứng hỗ trợ 2 chế độ chọn trong Cài đặt Mobile:
##   - "buttons" (mặc định, dễ chơi): Joystick ảo + cụm nút ĐẤM / ĐÁ / MẠNH / ĐỠ / NÉ / ÔM / VẬT.
##   - "swipe" (Task 22): Điều khiển hoàn toàn bằng cử chỉ vuốt, không nút / không joystick.

const LEFT_COLOR := Color(0.32, 0.78, 1.0)
const RIGHT_COLOR := Color(1.0, 0.56, 0.22)
const BLOCK_COLOR := Color(0.35, 0.85, 1.0)
const DODGE_COLOR := Color(0.25, 0.86, 0.52)
const HEAVY_COLOR := Color(0.95, 0.26, 0.24)
const KICK_COLOR := Color(0.98, 0.74, 0.22)
const GRAP_COLOR := Color(0.68, 0.50, 0.98)

const JOY_BASE_R := 76.0
const JOY_KNOB_R := 32.0

var main: Node
var config: TouchConfig
var controller: SwipeController
var pad_controller: ButtonPadController

var _pad := Control.new()
var _feedback_text := ""
var _combo_text := ""
var _feedback_time := 0.0
var _feedback_color := Color.WHITE
var _held_chip := {}     # finger_id -> "menu" | "auto"
var _held_btn := {}      # finger_id -> action name (buttons mode)
var _joy_finger := -1
var _joy_origin := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _joy_active := false
var _bound_player: PlayerController
var _bound_fm: FightManager
var _active_mode := ""
var _pulse := 0.0

func _init(p_main: Node, p_config: TouchConfig = null) -> void:
	main = p_main
	config = p_config if p_config != null else TouchConfig.new()
	layer = 5

func _ready() -> void:
	add_child(_pad)
	_pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_pad)
	get_viewport().size_changed.connect(_sync_pad_size)
	_sync_pad_size()
	if not config.changed.is_connected(_on_config_changed):
		config.changed.connect(_on_config_changed)
	visible = false

func _view_size() -> Vector2:
	var r := _pad.get_viewport_rect().size
	if r.x > 0.0 and r.y > 0.0:
		return r
	if _pad.size.x > 0.0 and _pad.size.y > 0.0:
		return _pad.size
	return Vector2(1280.0, 720.0)

func _sync_pad_size() -> void:
	var r := _pad.get_viewport_rect().size
	if r.x > 0.0 and r.y > 0.0:
		_pad.position = Vector2.ZERO
		_pad.size = r

func _on_config_changed() -> void:
	if _bound_player != null and _bound_fm != null and _active_mode != config.control_mode:
		bind_fight(_bound_player, _bound_fm)
	_pad.queue_redraw()

func bind_fight(p_player: PlayerController, p_fm: FightManager) -> void:
	unbind_fight()
	_bound_player = p_player
	_bound_fm = p_fm
	if p_player == null or p_fm == null:
		return
	_active_mode = config.control_mode
	if _active_mode == "swipe":
		controller = SwipeController.new(p_player.me, p_fm, config)
		controller.net_action = p_player.net_action
		controller.set_viewport_size(_view_size())
		controller.feedback.connect(_on_swipe_feedback)
		p_player.swipe = controller
		p_player.pad = null
	else:
		pad_controller = ButtonPadController.new(p_player.me, p_fm, config)
		pad_controller.net_action = p_player.net_action
		pad_controller.feedback.connect(_on_pad_feedback)
		p_player.pad = pad_controller
		p_player.swipe = null

func unbind_fight() -> void:
	if _bound_player:
		_bound_player.swipe = null
		_bound_player.pad = null
	if controller:
		controller.reset_state()
		if controller.feedback.is_connected(_on_swipe_feedback):
			controller.feedback.disconnect(_on_swipe_feedback)
		controller = null
	if pad_controller:
		pad_controller.reset_state()
		if pad_controller.feedback.is_connected(_on_pad_feedback):
			pad_controller.feedback.disconnect(_on_pad_feedback)
		pad_controller = null
	_bound_player = null
	_bound_fm = null
	_active_mode = ""
	_held_chip.clear()
	_held_btn.clear()
	_joy_finger = -1
	_joy_active = false
	_joy_knob = Vector2.ZERO
	_feedback_text = ""
	_combo_text = ""
	_feedback_time = 0.0

func cancel_all() -> void:
	_held_chip.clear()
	_held_btn.clear()
	_joy_finger = -1
	_joy_active = false
	_joy_knob = Vector2.ZERO
	if controller:
		controller.reset_state()
	if pad_controller:
		pad_controller.reset_state()
	_pad.queue_redraw()

func _is_fight_active() -> bool:
	var f: FightManager = main.fight
	if f == null or (controller == null and pad_controller == null):
		return false
	if main.walkout and main.walkout.active:
		return false
	if f.phase != FightManager.Phase.FIGHT or f.hold_rest:
		return false
	if main.chat_screen and main.chat_screen.visible:
		return false
	if main.touch_settings_screen and main.touch_settings_screen.visible:
		return false
	if main.pvp_screen and main.pvp_screen.visible:
		return false
	if main.media_screen and main.media_screen.visible:
		return false
	return true

func _process(delta: float) -> void:
	var on := _is_fight_active()
	if visible and not on:
		cancel_all()
	visible = on
	if not on:
		return
	_sync_pad_size()
	_pulse += delta * 7.0
	if _feedback_time > 0.0:
		_feedback_time = maxf(0.0, _feedback_time - delta)
		if _feedback_time <= 0.0:
			_feedback_text = ""
			_combo_text = ""
	_pad.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		cancel_all()

func _safe() -> Dictionary:
	return MobileUI.safe_margins(get_viewport())

func _chip_rects() -> Dictionary:
	var sf := _safe()
	var cx := _view_size().x * 0.5
	var y := 92.0 + float(sf.top)
	if bool(main.get("pvp_active")):
		return {"menu": Rect2(cx - 64.0, y, 128.0, 42.0)}
	return {
		"menu": Rect2(cx - 134.0, y, 122.0, 42.0),
		"auto": Rect2(cx + 12.0, y, 122.0, 42.0),
	}

# ---------- Hình học cụm nút (chế độ buttons) ----------

func _joy_home() -> Vector2:
	var sf := _safe()
	var s := config.button_scale
	return Vector2(float(sf.left) + 128.0 * s, _view_size().y - float(sf.bottom) - 122.0 * s)

func _action_buttons() -> Array:
	var sz := _view_size()
	var sf := _safe()
	var s := config.button_scale
	var rx := sz.x - float(sf.right)
	var by := sz.y - float(sf.bottom)
	var ctx := pad_controller.current_context() if pad_controller else "standing"
	var g := _bound_fm.grapple if _bound_fm else null
	var threatened: bool = g != null and not g.action.is_empty() and g.action.actor != _bound_player.me

	if ctx == "sub_attack" or ctx == "sub_defend":
		var attack := ctx == "sub_attack"
		return [
			{"id": "sub_tap", "pos": Vector2(rx - 155.0 * s, by - 145.0 * s), "r": 88.0 * s, "label": "SIẾT!" if attack else "THOÁT!", "color": DODGE_COLOR if attack else HEAVY_COLOR, "enabled": true},
		]

	var punch_lbl := "ĐẤM"
	var kick_lbl := "ĐÁ"
	var heavy_lbl := "MẠNH"
	var dodge_lbl := "CHỐNG!" if threatened else "NÉ"
	var grab_lbl := "ÔM"
	var td_lbl := "VẬT"
	var kick_on := true
	var grab_on := true
	var td_on := true

	if ctx == "clinch":
		punch_lbl = "CHỎ"
		kick_lbl = "GỐI"
		heavy_lbl = "QUẬT"
		grab_lbl = "THOÁT"
		td_lbl = "QUẬT"
	elif ctx == "ground_top":
		punch_lbl = "ĐẤM SÀN"
		kick_lbl = "KHOÁ"
		kick_on = g != null and g.sub_for(_bound_player.me) != ""
		heavy_lbl = "KHOÁ" if kick_on else "ĐẤM SÀN"
		grab_lbl = "ĐỨNG"
		td_lbl = "LÊN THẾ"
		td_on = g != null and g.pos < Grappling.Pos.BACK
	elif ctx == "ground_bottom":
		punch_lbl = "ĐẤM SÀN"
		kick_lbl = "KHOÁ"
		kick_on = g != null and g.sub_for(_bound_player.me) != ""
		heavy_lbl = "KHOÁ" if kick_on else "ĐẤM SÀN"
		grab_lbl = "THOÁT"
		grab_on = g != null and g.pos <= Grappling.Pos.HALF
		td_lbl = "LẬT THẾ" if (g != null and g.pos == Grappling.Pos.GUARD) else "THOÁT THẾ"

	var lx := float(sf.left)
	return [
		# Cụm phải (xếp hình cung dễ với ngón cái)
		{"id": "punch", "pos": Vector2(rx - 105.0 * s, by - 120.0 * s), "r": 62.0 * s, "label": punch_lbl, "color": RIGHT_COLOR, "enabled": true},
		{"id": "kick", "pos": Vector2(rx - 226.0 * s, by - 96.0 * s), "r": 50.0 * s, "label": kick_lbl, "color": KICK_COLOR, "enabled": kick_on},
		{"id": "heavy", "pos": Vector2(rx - 96.0 * s, by - 254.0 * s), "r": 46.0 * s, "label": heavy_lbl, "color": HEAVY_COLOR, "enabled": true},
		{"id": "dodge", "pos": Vector2(rx - 226.0 * s, by - 226.0 * s), "r": 48.0 * s, "label": dodge_lbl, "color": DODGE_COLOR, "enabled": true, "pulse": threatened},
		{"id": "block", "pos": Vector2(rx - 338.0 * s, by - 108.0 * s), "r": 48.0 * s, "label": "ĐỠ", "color": BLOCK_COLOR, "enabled": true},
		# 2 nút phụ phía trên joystick trái
		{"id": "grab", "pos": Vector2(lx + 68.0 * s, by - 270.0 * s), "r": 44.0 * s, "label": grab_lbl, "color": GRAP_COLOR, "enabled": grab_on},
		{"id": "takedown", "pos": Vector2(lx + 174.0 * s, by - 270.0 * s), "r": 44.0 * s, "label": td_lbl, "color": GRAP_COLOR, "enabled": td_on},
	]

func _defense_bar_hit(p: Vector2) -> bool:
	if _bound_fm == null or _bound_player == null:
		return false
	var g := _bound_fm.grapple
	if g.action.is_empty() or g.action.actor == _bound_player.me or g.mode == Grappling.Mode.SUB:
		return false
	var sz := _view_size()
	var base := sz.y - 165.0
	var r := Rect2(sz.x * 0.5 - 260.0, base - 38.0, 520.0, 112.0)
	return r.has_point(p)

# ---------- Xử lý chạm ----------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	_sync_pad_size()
	var sz := _view_size()
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			var chips := _chip_rects()
			for key in chips:
				if (chips[key] as Rect2).has_point(p):
					_held_chip[event.index] = key
					if key == "menu":
						main.open_menu()
					else:
						main.toggle_auto()
					get_viewport().set_input_as_handled()
					return
			if _active_mode == "swipe" and controller:
				controller.on_screen_touch(event.index, true, p, sz)
			elif _active_mode == "buttons" and pad_controller:
				_buttons_touch_down(event.index, p)
		else:
			if _held_chip.has(event.index):
				_held_chip.erase(event.index)
				return
			if _active_mode == "swipe" and controller:
				controller.on_screen_touch(event.index, false, p, sz)
			elif _active_mode == "buttons" and pad_controller:
				_buttons_touch_up(event.index)
		_pad.queue_redraw()
	elif event is InputEventScreenDrag:
		if _held_chip.has(event.index):
			return
		if _active_mode == "swipe" and controller:
			controller.on_screen_drag(event.index, event.position, sz)
		elif _active_mode == "buttons" and pad_controller:
			_buttons_touch_drag(event.index, event.position)
		_pad.queue_redraw()

func _buttons_touch_down(id: int, p: Vector2) -> void:
	# Chạm thẳng thanh vùng xanh để chống vật / chuyển vị trí.
	if _defense_bar_hit(p):
		pad_controller.press("defend")
		return
	# Kiểm tra cụm nút trước.
	var best := {}
	var best_d := 1e9
	for b in _action_buttons():
		var d: float = p.distance_to(b.pos)
		if d <= float(b.r) + 14.0 and d < best_d:
			best = b
			best_d = d
	if not best.is_empty():
		var act: String = best.id
		_held_btn[id] = act
		if act == "block":
			pad_controller.set_block(true)
		else:
			pad_controller.press(act)
		return
	# Không trúng nút -> nếu ở góc trái màn hình thì kích hoạt Joystick ảo.
	var sz := _view_size()
	if _joy_finger < 0 and p.x < sz.x * 0.44 and p.y > sz.y * 0.25:
		_joy_finger = id
		_joy_active = true
		var s := config.button_scale
		var margin := 84.0 * s
		_joy_origin = Vector2(clampf(p.x, margin, sz.x * 0.40), clampf(p.y, sz.y * 0.42, sz.y - margin))
		_joy_knob = Vector2.ZERO
		_update_joystick(p)

func _buttons_touch_drag(id: int, p: Vector2) -> void:
	if id == _joy_finger:
		_update_joystick(p)

func _buttons_touch_up(id: int) -> void:
	if id == _joy_finger:
		_joy_finger = -1
		_joy_active = false
		_joy_knob = Vector2.ZERO
		pad_controller.clear_joystick()
		return
	if _held_btn.has(id):
		var act: String = _held_btn[id]
		_held_btn.erase(id)
		if act == "block" and not ("block" in _held_btn.values()):
			pad_controller.set_block(false)

func _update_joystick(p: Vector2) -> void:
	var r := JOY_BASE_R * config.button_scale
	var d := p - _joy_origin
	if d.length() > r:
		d = d.normalized() * r
	_joy_knob = d
	var norm := d / r
	# Trong hệ Fighter: +X phải, +Y tiến (màn hình -Y là lên).
	pad_controller.set_joystick(Vector2(norm.x, -norm.y), norm.length() > 0.88)

# ---------- Phản hồi ----------

func _on_swipe_feedback(label: String, move_id: String, combo_label: String, _meta: Dictionary) -> void:
	_set_feedback(label, move_id, combo_label)

func _on_pad_feedback(label: String, move_id: String, combo_label: String) -> void:
	_set_feedback(label, move_id, combo_label)

func _set_feedback(label: String, move_id: String, combo_label: String) -> void:
	_feedback_text = label
	_combo_text = combo_label
	_feedback_time = 0.85 if combo_label != "" else 0.65
	if move_id in ["block", "retreat_block", "sprawl", "defend", "slip", "dodge"]:
		_feedback_color = BLOCK_COLOR
	elif move_id.begins_with("move_"):
		_feedback_color = LEFT_COLOR
	else:
		_feedback_color = RIGHT_COLOR

# ---------- Vẽ giao diện ----------

func _draw_pad() -> void:
	_sync_pad_size()
	var sz := _view_size()
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var font := _pad.get_theme_default_font()
	if font == null:
		font = ThemeDB.fallback_font

	# 2 chip tiện ích lớn phía trên (MENU / AI) dùng chung cho cả 2 chế độ.
	var chips := _chip_rects()
	var is_pvp := bool(main.get("pvp_active"))
	_draw_chip(chips.menu, "THOÁT" if is_pvp else "MENU", false, font)
	if chips.has("auto"):
		var auto_on := false
		if main.chat and main.chat.state and main.chat.state.fight:
			auto_on = bool(main.chat.state.fight.plan.auto)
		_draw_chip(chips.auto, "AI: BẬT" if auto_on else "TỰ ĐÁNH", auto_on, font)

	if _active_mode == "buttons" and pad_controller:
		_draw_buttons_mode(sz, font)
	elif _active_mode == "swipe" and controller:
		_draw_swipe_mode(sz, font)

	# Nhãn phản hồi đòn / né / combo.
	if _feedback_time > 0.0 and _feedback_text != "":
		var alpha := clampf(_feedback_time / 0.30, 0.0, 1.0)
		var fc := Color(_feedback_color.r, _feedback_color.g, _feedback_color.b, alpha)
		var y := sz.y * 0.28
		var tw := font.get_string_size(_feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		_pad.draw_string_outline(font, Vector2(sz.x * 0.5 - tw * 0.5, y), _feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color(0, 0, 0, alpha * 0.85))
		_pad.draw_string(font, Vector2(sz.x * 0.5 - tw * 0.5, y), _feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, fc)
		if _combo_text != "":
			var cw := font.get_string_size(_combo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			_pad.draw_string_outline(font, Vector2(sz.x * 0.5 - cw * 0.5, y + 30.0), _combo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, alpha * 0.85))
			_pad.draw_string(font, Vector2(sz.x * 0.5 - cw * 0.5, y + 30.0), _combo_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.92, 0.35, alpha))

func _draw_buttons_mode(_sz: Vector2, font: Font) -> void:
	var op := config.button_opacity
	var s := config.button_scale
	# Vẽ Joystick ảo (ẩn nhẹ khi đang khoá siết Sub).
	var ctx := pad_controller.current_context()
	if ctx != "sub_attack" and ctx != "sub_defend":
		var jc := _joy_origin if _joy_active else _joy_home()
		var jr := JOY_BASE_R * s
		var kr := JOY_KNOB_R * s
		_pad.draw_circle(jc, jr, Color(0.06, 0.08, 0.12, (0.45 if _joy_active else 0.24) * op))
		_pad.draw_arc(jc, jr, 0.0, TAU, 36, Color(1, 1, 1, (0.65 if _joy_active else 0.32) * op), 2.5)
		_pad.draw_circle(jc + _joy_knob, kr, Color(LEFT_COLOR.r, LEFT_COLOR.g, LEFT_COLOR.b, (0.62 if _joy_active else 0.30) * op))
		_pad.draw_arc(jc + _joy_knob, kr, 0.0, TAU, 24, Color(1, 1, 1, (0.85 if _joy_active else 0.40) * op), 2.0)

	# Vẽ các nút bấm lớn.
	var held_vals := _held_btn.values()
	for b in _action_buttons():
		var down: bool = b.id in held_vals
		var enabled: bool = bool(b.get("enabled", true))
		var pulse_on: bool = bool(b.get("pulse", false))
		var c: Color = b.color
		var r: float = b.r
		var fill_a := (0.62 if down else (0.28 + 0.18 * absf(sin(_pulse)) if pulse_on else 0.26)) * op
		var ring_a := (0.98 if down else (0.95 if pulse_on else 0.72)) * op
		if not enabled:
			fill_a *= 0.35
			ring_a *= 0.35
		var draw_r := r * (0.93 if down else (1.0 + 0.06 * absf(sin(_pulse)) if pulse_on else 1.0))
		_pad.draw_circle(b.pos, draw_r, Color(c.r * 0.45, c.g * 0.45, c.b * 0.45, fill_a))
		_pad.draw_arc(b.pos, draw_r, 0.0, TAU, 32, Color(c.r, c.g, c.b, ring_a), 4.0 if (down or pulse_on) else 2.5)
		var lbl: String = b.label
		var fs := int(clampf(draw_r * 0.36, 15.0, 28.0))
		if lbl.length() >= 8:
			fs = int(fs * 0.78)
		elif lbl.length() >= 6:
			fs = int(fs * 0.88)
		var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var text_c := Color(1, 1, 1, (0.98 if enabled else 0.45) * op)
		_pad.draw_string_outline(font, b.pos + Vector2(-tw * 0.5, fs * 0.34), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85 * op))
		_pad.draw_string(font, b.pos + Vector2(-tw * 0.5, fs * 0.34), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_c)

func _draw_swipe_mode(sz: Vector2, font: Font) -> void:
	var split_x := sz.x * config.left_zone_ratio
	if controller.is_blocking_touch():
		_pad.draw_rect(Rect2(split_x, 0, sz.x - split_x, sz.y), Color(BLOCK_COLOR.r, BLOCK_COLOR.g, BLOCK_COLOR.b, 0.08))
		_pad.draw_rect(Rect2(split_x + 2, 2, sz.x - split_x - 4, sz.y - 4), Color(BLOCK_COLOR.r, BLOCK_COLOR.g, BLOCK_COLOR.b, 0.45), false, 4.0)
	if config.show_guide:
		_draw_dashed_divider(split_x, 155.0, sz.y - 48.0)
		var hints := _context_hints(controller.current_context())
		_draw_hint(font, hints[0], Vector2(split_x * 0.5, sz.y - 18.0), Color(LEFT_COLOR.r, LEFT_COLOR.g, LEFT_COLOR.b, 0.78))
		_draw_hint(font, hints[1], Vector2(split_x + (sz.x - split_x) * 0.5, sz.y - 18.0), Color(RIGHT_COLOR.r, RIGHT_COLOR.g, RIGHT_COLOR.b, 0.78))
	for t in controller.recognizer.fading_trails:
		var a := clampf(1.0 - float(t.age) / 0.28, 0.0, 1.0)
		var col := LEFT_COLOR if t.zone == "left" else RIGHT_COLOR
		_draw_trail(t.points, Color(col.r, col.g, col.b, a * (0.85 if t.swipe else 0.45)), 5.0 if t.swipe else 3.0)
	for id in controller.recognizer.pointers:
		var p: Dictionary = controller.recognizer.pointers[id]
		var col := LEFT_COLOR if p.zone == "left" else (BLOCK_COLOR if p.kind == GestureRecognizer.PointerKind.LONG_PRESS else RIGHT_COLOR)
		_draw_trail(p.trail, Color(col.r, col.g, col.b, 0.9), 5.0)
		_pad.draw_circle(p.current_pos, 14.0 if p.kind == GestureRecognizer.PointerKind.LONG_PRESS else 9.0, Color(col.r, col.g, col.b, 0.55))
		_pad.draw_arc(p.current_pos, 18.0 if p.kind == GestureRecognizer.PointerKind.LONG_PRESS else 12.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.85), 2.0)

func _context_hints(ctx: String) -> Array:
	match ctx:
		"clinch":
			return ["TRÁI: ↑ Quật · ↓ Thoát · Chạm chặn", "PHẢI: Chạm/↓ Chỏ · ↑/↔ Gối · Giữ Đỡ"]
		"ground_top":
			return ["TRÁI: ↑ Lên thế · ↓ Đứng dậy", "PHẢI: Chạm/↓ Đấm · ↑ Khoá · Giữ Đỡ"]
		"ground_bottom":
			return ["TRÁI: ↑ Lật/Thoát thế · ↓ Đứng dậy", "PHẢI: Chạm/↓ Đấm · ↑ Khoá · Giữ Đỡ"]
		"sub_attack":
			return ["CHẠM LIÊN TỤC ĐỂ SIẾT!", "CHẠM LIÊN TỤC ĐỂ SIẾT!"]
		"sub_defend":
			return ["CHẠM LIÊN TỤC ĐỂ THOÁT!", "CHẠM LIÊN TỤC ĐỂ THOÁT!"]
		"threatened":
			return ["TRÁI / THANH XANH: Chống vật!", "PHẢI: Đánh phản · Giữ Đỡ"]
	return ["TRÁI: Kéo đi · Vuốt nhanh né · 2 chạm vật · Giữ ôm", "PHẢI: Chạm Jab · ↑ Cross · ↗ Uppercut · ↔ Hook · ↓ Đá · Giữ Block"]

func _draw_chip(r: Rect2, text: String, active: bool, font: Font) -> void:
	_pad.draw_rect(r, Color(0.93, 0.36, 0.16, 0.50) if active else Color(0.06, 0.07, 0.10, 0.62))
	_pad.draw_rect(r, Color(1, 1, 1, 0.45), false, 2.0)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_pad.draw_string(font, Vector2(r.position.x + (r.size.x - tw) * 0.5, r.position.y + 27.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.96))

func _draw_dashed_divider(x: float, y0: float, y1: float) -> void:
	var y := y0
	while y < y1:
		_pad.draw_line(Vector2(x, y), Vector2(x, minf(y + 12.0, y1)), Color(1, 1, 1, 0.16), 1.5)
		y += 24.0

func _draw_hint(font: Font, text: String, center: Vector2, c: Color) -> void:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_pad.draw_string_outline(font, Vector2(center.x - tw * 0.5, center.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 3, Color(0, 0, 0, 0.72))
	_pad.draw_string(font, Vector2(center.x - tw * 0.5, center.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)

func _draw_trail(points: Array, c: Color, width: float) -> void:
	if points.size() < 2:
		return
	for i in range(1, points.size()):
		var seg_a := float(i) / float(points.size() - 1)
		_pad.draw_line(points[i - 1], points[i], Color(c.r, c.g, c.b, c.a * seg_a), width * (0.4 + 0.6 * seg_a))
