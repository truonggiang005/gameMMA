class_name RemoteFighterController
extends RefCounted
## Trên máy chủ (Host): nhận trạng thái và hành động mạng của máy khách (Blue)
## rồi áp trực tiếp vào FightManager / Fighter / Grappling hiện có.

const BUFFER := 0.22

var me: Fighter
var fm: FightManager
var move_input := Vector2.ZERO
var running := false
var want_block := false
var _queued := ""
var _queued_time := 0.0

func _init(p_me: Fighter, p_fm: FightManager) -> void:
	me = p_me
	fm = p_fm

func set_input_state(vec: Vector2, is_running: bool, blocking_want: bool) -> void:
	move_input = vec.limit_length(1.0)
	running = is_running and move_input.length() > 0.1
	want_block = blocking_want

func apply_action(action: String, arg: Variant = null) -> void:
	var g := fm.grapple
	var threatened: bool = not g.action.is_empty() and g.action.actor != me
	match action:
		"attack":
			var id := str(arg)
			if me.moves.has(id) and not g.involved():
				_queued = id
				_queued_time = BUFFER
		"dodge":
			if g.involved() or threatened:
				g.press_defend(me)
			else:
				var side := float(arg) if (arg is float or arg is int) else (move_input.x if absf(move_input.x) > 0.2 else 1.0)
				me.dodge(-1.0 if side < 0.0 else 1.0)
		"grab":
			g.press_grab(me)
		"takedown":
			g.press_takedown(me)
		"defend":
			g.press_defend(me)
		"punch":
			if g.involved():
				g.press_punch(me)
		"kick":
			if g.involved():
				g.press_kick(me)

func tick(delta: float) -> void:
	me.move_input = move_input
	me.running = running
	me.want_block = want_block
	if fm.grapple.involved():
		_queued = ""
		_queued_time = 0.0
		return
	if _queued != "":
		_queued_time -= delta
		if _queued_time <= 0.0:
			_queued = ""
		elif me.attack(_queued):
			_queued = ""
