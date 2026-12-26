class_name Grappling
extends RefCounted
## State machine: Đứng -> Clinch -> Takedown -> Địa chiến -> Khoá siết / Đứng dậy.
## Đòn vật không tung xúc xắc: người bị tấn công phải bấm đỡ đúng "vùng xanh".

## Báo cho phần trình diễn biết chuyện gì vừa xảy ra. Không tham gia tính toán.
## kind: "blocked", "submitted", "ground_stop".
signal event(kind: String, actor: Fighter, info: Dictionary)

enum Mode { NONE, CLINCH, GROUND, SUB }
enum Pos { GUARD, HALF, SIDE, MOUNT, BACK }

const POS_NAMES := ["Guard", "Half Guard", "Side Control", "Mount", "Back Control"]
## Đòn khoá của người nằm trên ở từng vị trí ("" = không khoá được).
const TOP_SUBS := ["", "Khoá Kimura", "Siết tay-cổ (Arm Triangle)", "Khoá tay (Armbar)", "Siết cổ sau (RNC)"]
const BOTTOM_SUB := "Siết tam giác (Triangle)"
## Thời lượng và điểm bắt đầu vùng đỡ (giây) của từng hành động.
const ACTIONS := {
	"clinch": [0.45, 0.20, "Ôm clinch"],
	"shot": [0.70, 0.35, "Lao vào vật"],
	"throw": [0.85, 0.48, "Quật ngã"],
	"pass": [0.95, 0.55, "Chuyển vị trí"],
	"sweep": [0.95, 0.55, "Lật / thoát vị trí"],
	"stand": [0.90, 0.50, "Đứng dậy"],
	"sub": [0.80, 0.45, "Vào đòn khoá"],
}

var fm: FightManager
var mode := Mode.NONE
var top: Fighter      # ở clinch: người chủ động ôm
var bottom: Fighter
var pos := Pos.GUARD
var action := {}      # kind, actor, t, locked
var gauge := 0.0      # khoá siết: 100 = xin thua, 0 = thoát
var sub_time := 0.0
var sub_name := ""
var idle_time := 0.0
var anchor := Vector3.ZERO
var yaw := 0.0
var _cool := {}
## Task 16: sau khi chống được cú lao vào, giữ CẢ HAI thêm bấy nhiêu giây để diễn trọn Sprawl.
## Mặc định 0 = như cũ (được đi và đánh ngay, Sprawl thường bị cắt ngang). 1.45 = diễn trọn.
## Đây là thay đổi nhịp trận đấu, nên để tắt cho tới khi được quyết định bật.
var sprawl_hold := 0.0
var _held := 0.0

func _init(p_fm: FightManager) -> void:
	fm = p_fm

func other(f: Fighter) -> Fighter:
	return f.opponent

func involved() -> bool:
	return mode != Mode.NONE

func _skill(f: Fighter, kind: String) -> float:
	return f.data.bjj if kind in ["sub", "sweep"] else f.data.wrestling

## Độ rộng vùng đỡ: phụ thuộc chênh lệch kỹ năng và thể lực người đỡ.
func window() -> Vector2:
	var actor: Fighter = action.actor
	var def := other(actor)
	var start: float = ACTIONS[action.kind][1]
	var w := 0.22 * clampf(1.0 + (_skill(def, action.kind) - _skill(actor, action.kind)) / 60.0, 0.5, 1.6)
	w *= lerpf(0.55, 1.0, clampf(def.stamina / 40.0, 0.0, 1.0))
	return Vector2(start, minf(start + w, ACTIONS[action.kind][0]))

func duration() -> float:
	return ACTIONS[action.kind][0]

func _ready_to_act(f: Fighter) -> bool:
	return action.is_empty() and _cool.get(f, 0.0) <= 0.0

func _begin(kind: String, actor: Fighter, cost: float) -> bool:
	if not _ready_to_act(actor) or actor.stamina < cost * 0.5:
		return false
	actor.stamina = maxf(0.0, actor.stamina - cost)
	action = {"kind": kind, "actor": actor, "t": 0.0, "locked": false}
	idle_time = 0.0
	return true

# ---------- Lệnh từ người chơi / AI ----------

## Phím E: ôm clinch, tách ra, hoặc đứng dậy.
func press_grab(f: Fighter) -> void:
	match mode:
		Mode.NONE:
			if f.can_act() and f.position.distance_to(other(f).position) < 1.35 and _begin("clinch", f, 7.0):
				f.enter_grapple()
		Mode.CLINCH:
			_begin("stand", f, 8.0)
		Mode.GROUND:
			# Người trên đứng dậy tự do; người dưới phải thoát ra.
			if f == top:
				if _ready_to_act(f):
					release("Đứng dậy")
			elif pos <= Pos.HALF:
				_begin("stand", f, 14.0)

## Phím Q: lao vào vật, quật, chuyển vị trí, lật.
func press_takedown(f: Fighter) -> void:
	match mode:
		Mode.NONE:
			if f.can_act() and f.position.distance_to(other(f).position) < 1.9 and _begin("shot", f, 14.0):
				f.enter_grapple()
		Mode.CLINCH:
			_begin("throw", f, 12.0)
		Mode.GROUND:
			if f == top:
				if pos < Pos.BACK:
					_begin("pass", f, 9.0)
			else:
				_begin("sweep", f, 12.0)

## Phím Space: đỡ đòn vật. Bấm sớm hoặc trễ là mất lượt đỡ.
func press_defend(f: Fighter) -> void:
	if mode == Mode.SUB:
		_tug(f)
		return
	if action.is_empty() or action.actor == f or action.locked:
		return
	if f.state == Fighter.State.DOWN or f.state == Fighter.State.OUT:
		return
	var w := window()
	if action.t >= w.x and action.t <= w.y:
		var actor: Fighter = action.actor
		var was_shot: bool = action.kind == "shot"
		event.emit("blocked", actor, {"kind": action.kind})
		f.stamina = maxf(0.0, f.stamina - 4.0)
		action = {}
		_cool[actor] = 1.1
		if mode == Mode.NONE:
			if sprawl_hold > 0.0 and was_shot:
				_held = sprawl_hold
				f.enter_grapple()
			else:
				actor.leave_grapple()
		fm.message.emit("CHẶN ĐƯỢC!")
	else:
		action.locked = true

## Chuột trái: chỏ trong clinch, đấm dưới sàn.
func press_punch(f: Fighter) -> void:
	if mode == Mode.CLINCH:
		_strike(f, "Chỏ", "head", 7.0, 7.0)
	elif mode == Mode.GROUND:
		_strike(f, "Đấm dưới sàn", "head", 9.0 if f == top else 3.0, 6.0)

## Chuột phải: gối trong clinch, khoá siết dưới sàn.
func press_kick(f: Fighter) -> void:
	if mode == Mode.CLINCH:
		_strike(f, "Lên gối", "body", 9.0, 9.0)
	elif mode == Mode.GROUND:
		if sub_for(f) != "":
			_begin("sub", f, 14.0)
	elif mode == Mode.SUB:
		_tug(f)

func sub_for(f: Fighter) -> String:
	if f == top:
		return TOP_SUBS[pos]
	return BOTTOM_SUB if pos == Pos.GUARD else ""

func _strike(f: Fighter, title: String, zone: String, dmg: float, cost: float) -> void:
	if _cool.get(f, 0.0) > 0.0 or f.stamina < cost * 0.5:
		return
	_cool[f] = 0.55
	f.stamina = maxf(0.0, f.stamina - cost)
	f.total_thrown += 1
	idle_time = 0.0
	other(f).receive_grapple(f, title, zone, dmg)
	if other(f).is_finished():
		var victim := other(f)
		if mode == Mode.GROUND:
			event.emit("ground_stop", f, snapshot())
		release("")
		fm.stoppage(victim, "TKO (%s)" % title)

# ---------- Cập nhật ----------

func tick(delta: float) -> void:
	for f in _cool:
		_cool[f] = maxf(0.0, _cool[f] - delta)
	if _held > 0.0:
		_held -= delta
		if _held <= 0.0 and mode == Mode.NONE and action.is_empty():
			for f: Fighter in [fm.red, fm.blue]:
				if f.state == Fighter.State.GRAPPLE:
					f.leave_grapple()
	if not action.is_empty() and mode != Mode.SUB:
		_tick_action(delta)
	match mode:
		Mode.CLINCH:
			idle_time += delta
			if idle_time > 6.0:
				release("Trọng tài tách ra")
		Mode.GROUND:
			idle_time += delta
			if idle_time > 9.0:
				release("Trọng tài cho đứng dậy")
		Mode.SUB:
			_tick_sub(delta)

func _tick_action(delta: float) -> void:
	var actor: Fighter = action.actor
	# Bị đánh trúng khi đang lao vào thì đòn vật bị huỷ.
	if mode == Mode.NONE and actor.state != Fighter.State.GRAPPLE:
		action = {}
		return
	action.t += delta
	if action.kind == "shot":
		var to := other(actor).position - actor.position
		if to.length() > 0.8:
			actor.position += to.normalized() * 1.7 * delta
	if action.t >= duration():
		var kind: String = action.kind
		action = {}
		_succeed(kind, actor)

func _succeed(kind: String, actor: Fighter) -> void:
	var target := other(actor)
	_cool[actor] = 0.8
	match kind:
		"clinch", "shot":
			var reach := 1.4 if kind == "clinch" else 1.25
			var unavailable := target.state in [Fighter.State.DODGE, Fighter.State.DOWN, Fighter.State.OUT]
			if unavailable or actor.position.distance_to(target.position) > reach:
				actor.leave_grapple()
				_cool[actor] = 1.2
				return
			if kind == "clinch":
				_start_clinch(actor)
			else:
				_takedown(actor)
		"throw":
			_takedown(actor)
		"pass":
			pos = (pos + 1) as Pos
			actor.round_damage += 4.0
			fm.message.emit(POS_NAMES[pos].to_upper())
		"sweep":
			if pos == Pos.GUARD:
				bottom = top
				top = actor
				actor.round_damage += 6.0
				fm.message.emit("LẬT NGƯỢC THẾ!")
			else:
				pos = (Pos.HALF if pos == Pos.BACK else pos - 1) as Pos
				fm.message.emit(POS_NAMES[pos].to_upper())
		"stand":
			release("Thoát ra")
		"sub":
			sub_name = sub_for(actor)
			if sub_name != "":
				mode = Mode.SUB
				action = {"kind": "sub", "actor": actor, "t": 0.0, "locked": true}
				gauge = 40.0
				sub_time = 0.0
				actor.round_damage += 6.0
				fm.message.emit(sub_name.to_upper())
	_apply_poses()

func _start_clinch(actor: Fighter) -> void:
	mode = Mode.CLINCH
	top = actor
	bottom = other(actor)
	idle_time = 0.0
	var dir := bottom.position - top.position
	dir.y = 0.0
	dir = dir.normalized()
	var mid := (top.position + bottom.position) * 0.5
	mid = mid.limit_length(Fighter.ARENA_RADIUS - 0.4)
	top.position = mid - dir * 0.34
	bottom.position = mid + dir * 0.34
	top.rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
	bottom.rotation = Vector3(0, atan2(dir.x, dir.z), 0)
	top.enter_grapple()
	bottom.enter_grapple()
	fm.message.emit("CLINCH")
	_apply_poses()

func _takedown(actor: Fighter) -> void:
	top = actor
	bottom = other(actor)
	mode = Mode.GROUND
	pos = Pos.GUARD
	idle_time = 0.0
	anchor = ((top.position + bottom.position) * 0.5).limit_length(Fighter.ARENA_RADIUS - 1.0)
	anchor.y = 0.0
	var dir := bottom.position - top.position
	yaw = atan2(-dir.x, -dir.z)
	top.enter_grapple()
	bottom.enter_grapple()
	actor.round_damage += 8.0
	bottom.receive_grapple(top, "Takedown", "body", 6.0)
	fm.message.emit("TAKEDOWN!")
	_apply_poses()

# ---------- Khoá siết ----------

## Hai bên bấm liên tục; tối đa khoảng 5 lần/giây, sức mỗi lần theo BJJ và thể lực.
func _tug(f: Fighter) -> void:
	if _cool.get(f, 0.0) > 0.0:
		return
	_cool[f] = 0.19
	var power := (4.0 + f.data.bjj * 0.05) * lerpf(0.35, 1.0, clampf(f.stamina / 40.0, 0.0, 1.0))
	f.stamina = maxf(0.0, f.stamina - 1.6)
	if f == action.actor:
		var deep := 1.15 if pos == Pos.BACK or pos == Pos.MOUNT else 1.0
		gauge += power * deep
	else:
		gauge -= power

func _tick_sub(delta: float) -> void:
	var actor: Fighter = action.actor
	sub_time += delta
	gauge += (actor.data.bjj - other(actor).data.bjj) * 0.05 * delta
	if gauge >= 100.0:
		var victim := other(actor)
		var name_ := sub_name
		event.emit("submitted", actor, snapshot())
		release("")
		fm.stoppage(victim, "Khoá siết: " + name_)
	elif gauge <= 0.0 or sub_time >= 8.0:
		_cool[actor] = 2.0
		action = {}
		mode = Mode.GROUND
		idle_time = 0.0
		# Trượt đòn khoá từ thế cao thì mất vị trí.
		if actor == top and pos >= Pos.MOUNT:
			pos = Pos.HALF
		fm.message.emit("THOÁT ĐƯỢC ĐÒN KHOÁ!")
		_apply_poses()

# ---------- Kết thúc và tư thế ----------

## Ảnh chụp tình huống hiện tại để hoạt ảnh giữ nguyên thế khi trận dừng.
func snapshot() -> Dictionary:
	return {"top": top, "bottom": bottom, "pos": int(pos), "anchor": anchor, "yaw": yaw, "sub_name": sub_name, "actor": action.get("actor", top)}


func release(text: String) -> void:
	var was := mode
	mode = Mode.NONE
	action = {}
	_held = 0.0
	for f: Fighter in [fm.red, fm.blue]:
		if f.state == Fighter.State.GRAPPLE:
			f.leave_grapple()
	if was == Mode.GROUND or was == Mode.SUB:
		fm.red.position = anchor + Vector3(0, 0, 0.8)
		fm.blue.position = anchor - Vector3(0, 0, 0.8)
	elif was == Mode.CLINCH:
		var away := top.position - bottom.position
		top.position += away.normalized() * 0.35
		bottom.position -= away.normalized() * 0.35
	_cool[fm.red] = 0.8
	_cool[fm.blue] = 0.8
	if text != "":
		fm.message.emit(text)

func _apply_poses() -> void:
	if mode == Mode.NONE:
		return
	if mode == Mode.CLINCH:
		top.pose = Poses.clinch(true)
		bottom.pose = Poses.clinch(false)
		return
	for f: Fighter in [top, bottom]:
		f.position = anchor
		f.rotation = Vector3(0, yaw, 0)
	top.pose = Poses.ground(pos, true)
	bottom.pose = Poses.ground(pos, false)
	if mode == Mode.SUB and action.actor == bottom:
		bottom.pose = Poses.triangle()
