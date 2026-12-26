class_name OpponentAI
extends RefCounted
## Độ khó chỉ đổi phản xạ và chất lượng quyết định, không đổi sát thương.

const LEVELS := {
	"Dễ": {"react": 0.30, "defend": 0.25, "think": 0.65, "aggression": 0.40, "punish": 0.15},
	"Thường": {"react": 0.20, "defend": 0.50, "think": 0.42, "aggression": 0.55, "punish": 0.45},
	"Khó": {"react": 0.13, "defend": 0.72, "think": 0.28, "aggression": 0.65, "punish": 0.80},
}

var me: Fighter
var level: Dictionary
var rng := RandomNumberGenerator.new()
var _think := 0.0
var _hold_block := 0.0
var _seen := false
var fm: FightManager
var grapple_pref := 0.12   # mức ưa thích vật (0..1)
var _action_id := {}
var _press_at := -1.0
var _tap := 0.0
## Chỉ đạo chiến thuật (Tactics). Giá trị mặc định giữ nguyên hành vi cũ.
var space := 0.0       # lùi ra khi gần hơn mức này
var td_defend := -1.0  # < 0: dùng level.defend
var escape := false    # tìm cách tách clinch / đứng dậy
var bias: Array = []   # đòn được ưu tiên thêm
var avoid: Array = []  # đòn tránh dùng

func _init(p_me: Fighter, level_name: String, seed_value := 0) -> void:
	me = p_me
	level = LEVELS[level_name]
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()

## Trả về true nếu đang bận xử lý vật / địa chiến.
func _grapple_tick(delta: float) -> bool:
	var g := fm.grapple
	_tap -= delta
	if g.mode == Grappling.Mode.SUB:
		me.want_block = false
		if _tap <= 0.0:
			_tap = 0.19 + level.react * rng.randf_range(0.4, 1.3)
			g.press_kick(me)
		return true
	# Chống đòn vật: chọn trước thời điểm bấm trong (hoặc ngoài) vùng đỡ.
	if not g.action.is_empty() and g.action.actor != me:
		if not is_same(_action_id, g.action):
			_action_id = g.action
			var w := g.window()
			var chance: float = level.defend if td_defend < 0.0 else td_defend
			_press_at = (w.x + w.y) * 0.5 if rng.randf() < chance else w.x - 0.12
			if rng.randf() < 0.2:
				_press_at = -1.0
		if _press_at >= 0.0 and g.action.t >= _press_at:
			_press_at = -1.0
			g.press_defend(me)
	if not g.involved():
		return false
	me.move_input = Vector2.ZERO
	if _think > 0.0:
		return true
	_think = level.think * rng.randf_range(0.9, 1.8)
	me.want_block = false
	var roll := rng.randf()
	if me.stamina < 20.0:
		me.want_block = true
	elif escape and g.mode == Grappling.Mode.CLINCH and roll < 0.6:
		g.press_grab(me)
	elif escape and g.mode == Grappling.Mode.GROUND and roll < 0.6 and (g.top == me or g.pos <= Grappling.Pos.HALF):
		g.press_grab(me)
	elif g.mode == Grappling.Mode.CLINCH:
		if roll < grapple_pref:
			g.press_takedown(me)
		elif roll < grapple_pref + 0.2:
			g.press_grab(me)
		elif roll < 0.8:
			g.press_kick(me)
		else:
			g.press_punch(me)
	elif g.top == me:
		if roll < 0.35 and g.pos < Grappling.Pos.BACK:
			g.press_takedown(me)
		elif roll < 0.35 + grapple_pref * 0.5 and g.sub_for(me) != "":
			g.press_kick(me)
		elif roll < 0.95:
			g.press_punch(me)
		elif grapple_pref < 0.3:
			g.press_grab(me)
	else:
		me.want_block = roll > 0.75
		if roll < 0.3:
			g.press_takedown(me)
		elif roll < 0.55:
			g.press_grab(me)
		elif roll < 0.55 + grapple_pref * 0.4:
			g.press_kick(me)
	return true

func tick(delta: float) -> void:
	if _grapple_tick(delta):
		_think -= delta
		return
	var foe := me.opponent
	var dist := me.position.distance_to(foe.position)
	_think -= delta
	_hold_block -= delta
	me.want_block = _hold_block > 0.0
	me.running = false
	if foe.state == Fighter.State.DOWN or foe.state == Fighter.State.OUT:
		me.move_input = Vector2(0, -1) if dist < 2.0 else Vector2.ZERO
		return

	# Phản ứng với đòn của đối thủ sau một khoảng trễ.
	if foe.state == Fighter.State.ATTACK:
		if not _seen and foe.state_time >= level.react and dist < 1.9:
			_seen = true
			if rng.randf() < level.defend:
				if foe.move.limb != "rfoot" and rng.randf() < 0.4:
					me.dodge(-1.0 if rng.randf() < 0.5 else 1.0)
				elif foe.move == foe.moves.low_kick:
					me.move_input = Vector2(0, -1)
					_think = 0.3
				else:
					_hold_block = 0.45
	else:
		_seen = false

	# Trừng phạt khi đối thủ đang thu đòn.
	if me.can_act() and foe.state == Fighter.State.ATTACK and not foe.in_startup() and dist < 1.35:
		if rng.randf() < level.punish * delta * 12.0:
			_hold_block = 0.0
			me.want_block = false
			me.attack("cross")

	if _think > 0.0:
		return
	_think = level.think * rng.randf_range(0.7, 1.3)

	var tired := me.stamina < 28.0
	if not tired and me.can_act() and rng.randf() < grapple_pref * 0.45:
		if dist < 1.3:
			fm.grapple.press_grab(me)
			return
		if dist < 1.8:
			fm.grapple.press_takedown(me)
			return
	if tired:
		me.move_input = Vector2(rng.randf_range(-1, 1), -1)
		if dist < 1.3:
			_hold_block = 0.5
	elif dist > 1.45:
		me.move_input = Vector2(rng.randf_range(-0.3, 0.3), 1)
		me.running = dist > 2.6
	elif space > 0.0 and dist < space and rng.randf() < 0.6:
		me.move_input = Vector2(rng.randf_range(-0.4, 0.4), -1)
	elif rng.randf() < level.aggression:
		me.move_input = Vector2.ZERO
		var pool: Array = ["jab", "jab", "cross", "cross", "hook", "low_kick", "body_kick"]
		if dist > 1.1:
			pool = ["jab", "cross", "low_kick", "low_kick", "body_kick", "head_kick"]
		pool.append_array(bias)
		if not avoid.is_empty():
			pool = pool.filter(func(id): return not id in avoid)
		me.attack(pool[rng.randi() % pool.size()])
	else:
		me.move_input = Vector2([-1.0, 1.0][rng.randi() % 2], rng.randf_range(-0.6, 0.3))
