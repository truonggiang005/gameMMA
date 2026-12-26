class_name ButtonPadController
extends RefCounted
## Bộ điều khiển Nút bấm + Joystick ảo cho bản Mobile.
## Kết nối trực tiếp vào Fighter / FightManager / Grappling hiện có.
## Không đổi công thức sát thương, stamina hay AI.

signal feedback(label: String, move_id: String, combo_label: String)

const AUTO_COMBO := ["jab", "cross", "hook", "uppercut"]
const COMBO_RESET := 1.15
const BUFFER_TIME := 0.35

const MOVE_LABELS := {
	"jab": "JAB",
	"cross": "CROSS",
	"hook": "HOOK",
	"uppercut": "UPPERCUT",
	"low_kick": "ĐÁ THẤP",
	"body_kick": "ĐÁ SƯỜN",
	"head_kick": "ĐÁ ĐẦU",
}

var me: Fighter
var fm: FightManager
var config: TouchConfig
## Khi đấu 2 máy ở vai trò Khách (Client), chuyển mọi lệnh qua mạng thay vì tự chạy cục bộ.
var net_action: Callable

var move_input := Vector2.ZERO
var running := false
var want_block := false

var _combo_idx := 0
var _combo_timer := 0.0
var _queued_move := ""
var _queued_timer := 0.0
var _last_mode := -1

func _init(p_me: Fighter, p_fm: FightManager, p_config: TouchConfig = null) -> void:
	me = p_me
	fm = p_fm
	config = p_config if p_config != null else TouchConfig.new()
	_last_mode = int(fm.grapple.mode)

func has_move_override() -> bool:
	return move_input.length_squared() > 0.0001

func is_blocking_touch() -> bool:
	return want_block

func current_context() -> String:
	var g := fm.grapple
	match g.mode:
		Grappling.Mode.CLINCH:
			return "clinch"
		Grappling.Mode.GROUND:
			return "ground_top" if g.top == me else "ground_bottom"
		Grappling.Mode.SUB:
			return "sub_attack" if g.action.get("actor") == me else "sub_defend"
	if not g.action.is_empty() and g.action.actor != me:
		return "threatened"
	return "standing"

func set_joystick(vec: Vector2, is_running: bool) -> void:
	move_input = vec.limit_length(1.0)
	running = is_running and move_input.length() > 0.1

func clear_joystick() -> void:
	move_input = Vector2.ZERO
	running = false

func set_block(down: bool) -> void:
	want_block = down
	if down:
		feedback.emit("ĐỠ", "block", "")

func reset_state() -> void:
	move_input = Vector2.ZERO
	running = false
	want_block = false
	_combo_idx = 0
	_combo_timer = 0.0
	_queued_move = ""
	_queued_timer = 0.0

func tick(delta: float) -> void:
	var g := fm.grapple
	if int(g.mode) != _last_mode:
		_last_mode = int(g.mode)
		_combo_idx = 0
		_combo_timer = 0.0
		_queued_move = ""
		_queued_timer = 0.0
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_idx = 0
	if _queued_move != "":
		if net_action.is_valid():
			_queued_move = ""
			_queued_timer = 0.0
			return
		_queued_timer -= delta
		if g.involved() or me.state == Fighter.State.DOWN or me.state == Fighter.State.OUT:
			_queued_move = ""
			_queued_timer = 0.0
		elif _queued_timer <= 0.0:
			_queued_move = ""
		elif me.attack(_queued_move):
			var done := _queued_move
			_queued_move = ""
			_queued_timer = 0.0
			_combo_timer = maxf(COMBO_RESET, config.combo_window)
			feedback.emit(MOVE_LABELS.get(done, done.to_upper()), done, "")

func _g_call(cmd: String) -> void:
	if net_action.is_valid():
		net_action.call(cmd, null)
		return
	var g := fm.grapple
	match cmd:
		"grab":
			g.press_grab(me)
		"takedown":
			g.press_takedown(me)
		"defend":
			g.press_defend(me)
		"punch":
			g.press_punch(me)
		"kick":
			g.press_kick(me)

## action: "punch" | "kick" | "heavy" | "dodge" | "grab" | "takedown" | "sub_tap"
func press(action: String) -> void:
	var g := fm.grapple
	var ctx := current_context()

	if ctx == "sub_attack":
		_g_call("kick")
		feedback.emit("SIẾT!", "sub_tug", "")
		return
	if ctx == "sub_defend":
		_g_call("defend")
		feedback.emit("THOÁT!", "sub_escape", "")
		return

	match action:
		"grab":
			_g_call("grab")
			var lbl := "ÔM CLINCH"
			if ctx == "clinch":
				lbl = "THOÁT CLINCH"
			elif ctx == "ground_top":
				lbl = "ĐỨNG DẬY"
			elif ctx == "ground_bottom":
				lbl = "THOÁT ĐỨNG DẬY"
			feedback.emit(lbl, "grab", "")
		"takedown":
			_g_call("takedown")
			var lbl := "LAO VÀO VẬT"
			if ctx == "clinch":
				lbl = "QUẬT NGÃ"
			elif ctx == "ground_top":
				lbl = "LÊN VỊ TRÍ"
			elif ctx == "ground_bottom":
				lbl = "LẬT THẾ" if g.pos == Grappling.Pos.GUARD else "CẢI THIỆN THẾ"
			feedback.emit(lbl, "takedown", "")
		"dodge":
			if ctx == "threatened" or (g.involved() and not g.action.is_empty() and g.action.actor != me):
				_g_call("defend")
				feedback.emit("CHỐNG ĐÒN!", "defend", "")
			elif not g.involved():
				var side := -1.0 if move_input.x < -0.25 else 1.0
				if net_action.is_valid():
					net_action.call("dodge", side)
					feedback.emit("NÉ", "dodge", "")
				elif me.dodge(side):
					var straight := me.opponent and me.opponent.state == Fighter.State.ATTACK and me.opponent.move and me.opponent.move.title in ["Jab", "Cross"]
					feedback.emit("SLIP" if straight else "NÉ", "slip" if straight else "dodge", "")
		"punch":
			if ctx == "clinch":
				_g_call("punch")
				feedback.emit("CHỎ", "elbow", "")
			elif ctx == "ground_top" or ctx == "ground_bottom":
				_g_call("punch")
				feedback.emit("ĐẤM SÀN", "ground_strike", "")
			else:
				_press_standing_punch()
		"kick":
			if ctx == "clinch":
				_g_call("kick")
				feedback.emit("LÊN GỐI", "knee", "")
			elif ctx == "ground_top" or ctx == "ground_bottom":
				var sub := g.sub_for(me)
				if sub != "":
					_g_call("kick")
					feedback.emit(sub.to_upper(), "submission", "")
				else:
					feedback.emit("CHƯA KHOÁ ĐƯỢC", "sub_unavailable", "")
			else:
				_press_standing_kick()
		"heavy":
			if ctx == "clinch":
				_g_call("takedown")
				feedback.emit("QUẬT NGÃ", "takedown", "")
			elif ctx == "ground_top" or ctx == "ground_bottom":
				var sub := g.sub_for(me)
				if sub != "":
					_g_call("kick")
					feedback.emit(sub.to_upper(), "submission", "")
				else:
					_g_call("punch")
					feedback.emit("ĐẤM SÀN", "ground_strike", "")
			else:
				var heavy_id := "head_kick" if absf(move_input.x) > 0.4 else "uppercut"
				_queue_move(heavy_id, "")
		"defend":
			_g_call("defend")
			feedback.emit("CHỐNG ĐÒN!", "defend", "")

func _press_standing_punch() -> void:
	var id := ""
	var combo := ""
	# Giữ hướng rõ ràng thì ưu tiên đòn theo hướng; đứng yên/đẩy nhẹ thì tự nối auto-combo!
	if absf(move_input.x) > 0.55:
		id = "hook"
	elif move_input.y > 0.55:
		id = "cross"
	else:
		id = AUTO_COMBO[_combo_idx]
		if _combo_idx > 0:
			combo = "Combo %d/%d" % [_combo_idx + 1, AUTO_COMBO.size()]
		_combo_idx = (_combo_idx + 1) % AUTO_COMBO.size()
	_combo_timer = maxf(COMBO_RESET, config.combo_window)
	_queue_move(id, combo)

func _press_standing_kick() -> void:
	var id := "low_kick"
	if absf(move_input.x) > 0.45:
		id = "head_kick"
	elif move_input.y > 0.45:
		id = "body_kick"
	_queue_move(id, "")

func _queue_move(id: String, combo_label: String) -> void:
	if not me.moves.has(id):
		return
	var lbl: String = MOVE_LABELS.get(id, id.to_upper())
	if net_action.is_valid():
		_combo_timer = maxf(COMBO_RESET, config.combo_window)
		net_action.call("attack", id)
		feedback.emit(lbl, id, combo_label)
		return
	if me.attack(id):
		_combo_timer = maxf(COMBO_RESET, config.combo_window)
		feedback.emit(lbl, id, combo_label)
	else:
		_queued_move = id
		_queued_timer = maxf(BUFFER_TIME, config.combo_window * 0.6)
		feedback.emit(lbl, id, combo_label)
