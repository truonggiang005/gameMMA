class_name PlayerController
extends RefCounted
## Đọc bàn phím / chuột và điều khiển một Fighter.

const BUFFER := 0.18   # bấm sớm một chút vẫn ra đòn

var me: Fighter
var fm: FightManager
## Điều khiển mobile: dùng 1 trong 2 (ButtonPadController hoặc SwipeController). null trên PC.
var swipe: SwipeController
var pad: ButtonPadController
## Khi đấu 2 máy ở vai trò Khách (Client), chuyển mọi lệnh qua mạng thay vì tự mô phỏng cục bộ.
var net_action: Callable
var _queued := ""
var _queued_time := 0.0

func _init(p_me: Fighter, p_fm: FightManager) -> void:
	me = p_me
	fm = p_fm

static func register_inputs() -> void:
	var keys := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "run": KEY_SHIFT, "dodge": KEY_SPACE, "block": KEY_CTRL, "grab": KEY_E, "takedown": KEY_Q}
	for name in keys:
		if not InputMap.has_action(name):
			InputMap.add_action(name)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[name]
			InputMap.action_add_event(name, ev)
	var buttons := {"punch": MOUSE_BUTTON_LEFT, "kick": MOUSE_BUTTON_RIGHT}
	for name in buttons:
		if not InputMap.has_action(name):
			InputMap.add_action(name)
			if MobileUI.is_mobile():
				continue
			var ev := InputEventMouseButton.new()
			ev.button_index = buttons[name]
			InputMap.action_add_event(name, ev)

func tick(delta: float) -> void:
	var side := Input.get_axis("left", "right")
	var fwd := Input.get_axis("back", "forward")
	var kb_move := Vector2(side, fwd)
	var kb_run := Input.is_action_pressed("run")
	var kb_block := Input.is_action_pressed("block")
	if pad:
		pad.tick(delta)
		if pad.has_move_override():
			me.move_input = pad.move_input
			me.running = pad.running
		else:
			me.move_input = kb_move
			me.running = kb_run
		me.want_block = kb_block or pad.is_blocking_touch()
	elif swipe:
		swipe.tick(delta)
		if swipe.has_move_override():
			me.move_input = swipe.move_input
			me.running = swipe.running
		else:
			me.move_input = kb_move
			me.running = kb_run
		me.want_block = kb_block or swipe.is_blocking_touch()
	else:
		me.move_input = kb_move
		me.running = kb_run
		me.want_block = kb_block
	var g := fm.grapple
	var threatened: bool = not g.action.is_empty() and g.action.actor != me
	if net_action.is_valid():
		if Input.is_action_just_pressed("grab"):
			net_action.call("grab", null)
		if Input.is_action_just_pressed("takedown"):
			net_action.call("takedown", null)
		if g.involved() or threatened:
			if Input.is_action_just_pressed("punch"):
				net_action.call("punch", null)
			if Input.is_action_just_pressed("kick"):
				net_action.call("kick", null)
			if Input.is_action_just_pressed("dodge"):
				net_action.call("defend", null)
			if g.involved():
				return
		if Input.is_action_just_pressed("punch"):
			net_action.call("attack", "hook" if side != 0.0 else ("cross" if fwd > 0.0 else "jab"))
		if Input.is_action_just_pressed("kick"):
			net_action.call("attack", "head_kick" if side != 0.0 else ("body_kick" if fwd > 0.0 else "low_kick"))
		if Input.is_action_just_pressed("dodge") and not threatened:
			net_action.call("dodge", side)
		return
	if Input.is_action_just_pressed("grab"):
		g.press_grab(me)
	if Input.is_action_just_pressed("takedown"):
		g.press_takedown(me)
	if g.involved() or threatened:
		_queued = ""
		if Input.is_action_just_pressed("punch"):
			g.press_punch(me)
		if Input.is_action_just_pressed("kick"):
			g.press_kick(me)
		if Input.is_action_just_pressed("dodge"):
			g.press_defend(me)
		if g.involved():
			return
		# Đang bị lao vào: Space là chống vật, còn đấm đá vẫn dùng được.
	if Input.is_action_just_pressed("punch"):
		_queue("hook" if side != 0.0 else ("cross" if fwd > 0.0 else "jab"))
	if Input.is_action_just_pressed("kick"):
		_queue("head_kick" if side != 0.0 else ("body_kick" if fwd > 0.0 else "low_kick"))
	if Input.is_action_just_pressed("dodge") and not threatened:
		me.dodge(side)
	_queued_time -= delta
	if _queued != "" and _queued_time > 0.0 and me.attack(_queued):
		_queued = ""

func _queue(id: String) -> void:
	_queued = id
	_queued_time = BUFFER
