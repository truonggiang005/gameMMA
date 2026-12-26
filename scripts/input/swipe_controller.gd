class_name SwipeController
extends RefCounted
## Kết nối GestureRecognizer trực tiếp với Combat Engine (Fighter, FightManager, Grappling)
## và hệ thống combo theo trạng thái Standing / Clinch / Ground / Submission (Task 22).
## Không tự tạo sát thương, công thức stamina hay AI riêng.

signal feedback(label: String, move_id: String, combo_label: String, meta: Dictionary)

const STEP_DURATION := 0.28
const RETREAT_DURATION := 0.32
const STRAIGHT_TITLES := ["Jab", "Cross"]

const COMBOS := {
	"jab>jab": "Combo: Jab → Jab",
	"jab>hook": "Combo: Jab → Hook",
	"jab>cross": "Combo: Jab → Cross",
	"cross>hook": "Combo: Cross → Hook",
	"uppercut>hook": "Combo: Uppercut → Hook",
	"jab>low_kick": "Combo: Jab → Đá thấp",
	"cross>body_kick": "Combo: Cross → Đá sườn",
	"cross>head_kick": "Combo: Cross → Đá đầu",
	"jab>cross>hook": "Combo: Jab → Cross → Hook",
	"jab>uppercut>hook": "Combo: Jab → Uppercut → Hook",
}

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
var recognizer: GestureRecognizer
## Khi đấu 2 máy ở vai trò Khách (Client), chuyển mọi lệnh qua mạng thay vì tự chạy cục bộ.
var net_action: Callable

var move_input := Vector2.ZERO
var running := false
var want_block := false

var combo_chain: Array[String] = []
var last_combo_name := ""
var _combo_timer := 0.0
var _queued_move := ""
var _queued_timer := 0.0

var _drag_active := false
var _drag_vec := Vector2.ZERO
var _drag_run := false
var _step_vec := Vector2.ZERO
var _step_run := false
var _step_timer := 0.0
var _retreat_guard_timer := 0.0
var _block_finger := -1
var _last_mode := -1
var _now := 0.0

func _init(p_me: Fighter, p_fm: FightManager, p_config: TouchConfig = null) -> void:
	me = p_me
	fm = p_fm
	config = p_config if p_config != null else TouchConfig.new()
	recognizer = GestureRecognizer.new(config)
	recognizer.gesture.connect(_on_gesture)

func set_viewport_size(sz: Vector2) -> void:
	if sz.x > 0.0 and sz.y > 0.0:
		recognizer.viewport_size = sz

func has_move_override() -> bool:
	return _drag_active or _step_timer > 0.0

func is_blocking_touch() -> bool:
	return want_block or _retreat_guard_timer > 0.0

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

func reset_state() -> void:
	recognizer.cancel_all(_now)
	_drag_active = false
	_drag_vec = Vector2.ZERO
	_drag_run = false
	_step_vec = Vector2.ZERO
	_step_run = false
	_step_timer = 0.0
	_retreat_guard_timer = 0.0
	_block_finger = -1
	want_block = false
	move_input = Vector2.ZERO
	running = false
	_clear_combo()

func tick(delta: float) -> void:
	_now += delta
	recognizer.tick(_now, delta)
	var g := fm.grapple
	if int(g.mode) != _last_mode:
		_last_mode = int(g.mode)
		_clear_combo()
		# Không giữ bước đi đứng khi vừa vào clinch/ground/sub.
		if g.mode != Grappling.Mode.NONE:
			_step_timer = 0.0
			_step_vec = Vector2.ZERO
			_step_run = false

	# Đảm bảo không bao giờ bị kẹt Block nếu ngón tay giữ Block không còn tồn tại.
	if _block_finger >= 0 and not recognizer.pointers.has(_block_finger):
		_block_finger = -1
		want_block = false

	# Hết thời hạn nối combo thì làm mới chuỗi.
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			combo_chain.clear()
			last_combo_name = ""

	# Xử lý bước di chuyển theo cử chỉ vuốt ngắn bên vùng trái.
	if _step_timer > 0.0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_vec = Vector2.ZERO
			_step_run = false

	# Đỡ tạm khi vuốt lùi tránh đòn trong trạng thái phòng thủ — luôn tự nhả.
	if _retreat_guard_timer > 0.0:
		_retreat_guard_timer = maxf(0.0, _retreat_guard_timer - delta)

	if _drag_active:
		move_input = _drag_vec
		running = _drag_run
	elif _step_timer > 0.0:
		move_input = _step_vec
		running = _step_run
	else:
		move_input = Vector2.ZERO
		running = false

	# Thực thi đòn đã xếp hàng (combo buffer) ngay khi võ sĩ ở trạng thái IDLE.
	if _queued_move != "":
		if net_action.is_valid():
			_queued_move = ""
			_queued_timer = 0.0
		else:
			_queued_timer -= delta
			if g.involved() or me.state == Fighter.State.DOWN or me.state == Fighter.State.OUT:
				_queued_move = ""
				_queued_timer = 0.0
			elif _queued_timer <= 0.0:
				_queued_move = ""
			elif me.attack(_queued_move):
				var executed := _queued_move
				_queued_move = ""
				_queued_timer = 0.0
				_register_combo_hit(executed)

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

func on_screen_touch(index: int, pressed: bool, pos: Vector2, vp_size: Vector2) -> void:
	set_viewport_size(vp_size)
	if pressed:
		# Chạm thẳng vào thanh vùng xanh khi đối thủ đang lao vào/chuyển vị trí/vào khoá.
		if _is_on_defense_bar(pos, vp_size):
			_g_call("defend")
			feedback.emit("CHỐNG ĐÒN", "defend", "", {"context": current_context()})
			return
		recognizer.on_touch_down(index, pos, _now, vp_size)
	else:
		recognizer.on_touch_up(index, pos, _now)

func on_screen_drag(index: int, pos: Vector2, vp_size: Vector2) -> void:
	set_viewport_size(vp_size)
	recognizer.on_touch_move(index, pos, _now)

func _is_on_defense_bar(pos: Vector2, vp_size: Vector2) -> bool:
	var g := fm.grapple
	if g.action.is_empty() or g.action.actor == me:
		return false
	if g.mode == Grappling.Mode.SUB:
		return false
	var base := vp_size.y - 130.0
	var rect := Rect2(vp_size.x * 0.5 - 230.0, base - 36.0, 460.0, 92.0)
	return rect.has_point(pos)

func _clear_combo() -> void:
	combo_chain.clear()
	last_combo_name = ""
	_combo_timer = 0.0
	_queued_move = ""
	_queued_timer = 0.0

func _on_gesture(ev: Dictionary) -> void:
	var ctx := current_context()
	var t: String = ev.type
	var zone: String = ev.zone

	# Nhả Block luôn được ưu tiên xử lý ở MỌI trạng thái để tuyệt đối không kẹt Block.
	if t == "long_press_end" and ev.finger_id == _block_finger:
		_block_finger = -1
		want_block = false
		return

	if t == "cancel":
		if ev.finger_id == _block_finger:
			_block_finger = -1
			want_block = false
		if zone == "left" and not _has_active_left_drag():
			_drag_active = false
			_drag_vec = Vector2.ZERO
			_drag_run = false
		return

	if t == "long_press_start":
		if zone == "right":
			_block_finger = ev.finger_id
			want_block = true
			feedback.emit("BLOCK", "block", "", ev)
		elif zone == "left" and ctx == "standing":
			_g_call("grab")
			feedback.emit("CLINCH", "clinch", "", ev)
		return

	if t == "drag_start" or t == "drag_move":
		if zone == "left" and (ctx == "standing" or ctx == "threatened"):
			var raw: Vector2 = (ev.end_pos as Vector2) - (ev.start_pos as Vector2)
			if config.invert_swipe:
				raw = -raw
			var rad := config.drag_radius()
			var ratio := minf(raw.length() / rad, 1.0)
			if ratio > 0.12:
				var dir := raw.normalized()
				# Trong hệ màn hình: +X là phải, -Y là tiến lên (forward).
				_drag_vec = Vector2(dir.x, -dir.y) * ratio
				_drag_run = raw.length() >= rad * 0.92
				_drag_active = true
		return

	if t == "drag_end":
		if zone == "left" and not _has_active_left_drag():
			_drag_active = false
			_drag_vec = Vector2.ZERO
			_drag_run = false
		return

	if t == "multi_touch":
		if zone == "left" and ctx == "standing" and int(ev.get("same_zone_fingers", 0)) == 2 and float(ev.get("pinch_delta", 0.0)) == 0.0:
			_g_call("grab")
			feedback.emit("CLINCH", "clinch", "", ev)
		return

	# Phân nhánh theo trạng thái chiến đấu.
	match ctx:
		"sub_attack":
			if t == "tap" or t == "swipe":
				_g_call("kick")
				feedback.emit("SIẾT MẠNH!", "sub_tug", "", ev)
		"sub_defend":
			if t == "tap" or t == "swipe":
				_g_call("defend")
				feedback.emit("THOÁT KHOÁ!", "sub_escape", "", ev)
		"clinch":
			_handle_clinch(ev)
		"ground_top", "ground_bottom":
			_handle_ground(ev, ctx == "ground_top")
		"threatened":
			_handle_threatened(ev)
		_:
			_handle_standing(ev)

func _has_active_left_drag() -> bool:
	for id in recognizer.pointers:
		var p: Dictionary = recognizer.pointers[id]
		if p.zone == "left" and p.kind == GestureRecognizer.PointerKind.DRAG:
			return true
	return false

# ---------- Standing ----------

func _handle_standing(ev: Dictionary) -> void:
	var t: String = ev.type
	var zone: String = ev.zone
	var dir_name: String = ev.dir_name

	if zone == "left":
		if t == "tap":
			if bool(ev.get("is_double", false)):
				_g_call("takedown")
				feedback.emit("LAO VÀO VẬT", "shot", "", ev)
			return
		if t != "swipe":
			return
		var speed: float = ev.speed
		var is_lateral := dir_name == "left" or dir_name == "right"
		if is_lateral and speed >= config.effective_dodge_speed():
			_perform_evade(-1.0 if dir_name == "left" else 1.0, ev)
			return
		# Nếu đang giữ Block và vuốt xuống: lùi tránh đòn kết hợp phòng thủ.
		var vec := _dir_to_move(ev.direction)
		_step_vec = vec
		_step_timer = RETREAT_DURATION if (want_block and dir_name == "down") else STEP_DURATION
		_step_run = (want_block and dir_name == "down") or speed >= config.effective_dodge_speed()
		var label := "LÙI PHÒNG THỦ" if (want_block and dir_name == "down") else _move_label(dir_name)
		feedback.emit(label, "move_" + dir_name, "", ev)
		return

	# Vùng phải (Standing):
	if t == "tap":
		_queue_strike("jab", ev)
		return
	if t != "swipe":
		return

	# Đang giữ Block rồi vuốt nhanh sang ngang = Dodge/Slip; vuốt lùi = Lùi tránh đòn giữ đỡ.
	if bool(ev.get("while_blocking", false)):
		if dir_name == "left" or dir_name == "right":
			_perform_evade(-1.0 if dir_name == "left" else 1.0, ev)
			return
		if dir_name == "down":
			_retreat_guard_timer = RETREAT_DURATION
			_step_vec = Vector2(0.0, -1.0)
			_step_run = true
			_step_timer = RETREAT_DURATION
			feedback.emit("LÙI PHÒNG THỦ", "retreat_block", "", ev)
			return

	match dir_name:
		"up":
			_queue_strike("cross", ev)
		"up_left", "up_right":
			_queue_strike("uppercut", ev)
		"left", "right":
			_queue_strike("hook", ev)
		"down":
			_queue_strike("low_kick", ev)
		"down_right":
			_queue_strike("body_kick", ev)
		"down_left":
			_queue_strike("head_kick", ev)

func _handle_threatened(ev: Dictionary) -> void:
	var t: String = ev.type
	var zone: String = ev.zone
	if zone == "left":
		if t == "tap" or t == "swipe":
			_g_call("defend")
			feedback.emit("CHỐNG VẬT!", "sprawl", "", ev)
		return
	# Vùng phải khi bị lao vào vẫn đánh phản hoặc né/đỡ được như PC.
	_handle_standing(ev)

# ---------- Clinch ----------

func _handle_clinch(ev: Dictionary) -> void:
	var t: String = ev.type
	var zone: String = ev.zone
	var dir_name: String = ev.dir_name
	var g := fm.grapple
	var enemy_acting: bool = not g.action.is_empty() and g.action.actor != me

	if zone == "left":
		if t == "tap" and enemy_acting:
			_g_call("defend")
			feedback.emit("CHỐNG QUẬT!", "defend", "", ev)
		elif t == "swipe":
			if dir_name in ["up", "up_left", "up_right"]:
				_g_call("takedown")
				feedback.emit("QUẬT NGÃ", "throw", "", ev)
			elif enemy_acting and (dir_name == "left" or dir_name == "right"):
				_g_call("defend")
				feedback.emit("CHỐNG QUẬT!", "defend", "", ev)
			else:
				_g_call("grab")
				feedback.emit("THOÁT CLINCH", "clinch_break", "", ev)
		return

	# Vùng phải (Clinch): Tap / vuốt xuống = Chỏ; Vuốt lên / ngang = Gối.
	if t == "tap":
		_g_call("punch")
		feedback.emit("CHỎ (CLINCH)", "elbow", "", ev)
	elif t == "swipe":
		if dir_name == "down":
			_g_call("punch")
			feedback.emit("CHỎ (CLINCH)", "elbow", "", ev)
		else:
			_g_call("kick")
			feedback.emit("LÊN GỐI", "knee", "", ev)

# ---------- Ground ----------

func _handle_ground(ev: Dictionary, is_top: bool) -> void:
	var t: String = ev.type
	var zone: String = ev.zone
	var dir_name: String = ev.dir_name
	var g := fm.grapple
	var enemy_acting: bool = not g.action.is_empty() and g.action.actor != me

	if zone == "left":
		if t == "tap" and enemy_acting:
			_g_call("defend")
			feedback.emit("CHẶN CHUYỂN THẾ!", "defend", "", ev)
		elif t == "swipe":
			if enemy_acting and (dir_name == "left" or dir_name == "right"):
				_g_call("defend")
				feedback.emit("CHẶN CHUYỂN THẾ!", "defend", "", ev)
			elif dir_name in ["up", "up_left", "up_right"]:
				_g_call("takedown")
				var label := "CHUYỂN VỊ TRÍ" if is_top else ("LẬT NGƯỢC THẾ" if g.pos == Grappling.Pos.GUARD else "CẢI THIỆN VỊ TRÍ")
				feedback.emit(label, "ground_pass" if is_top else "ground_reversal", "", ev)
			elif dir_name == "down":
				_g_call("grab")
				feedback.emit("ĐỨNG DẬY" if is_top else "THOÁT ĐỨNG DẬY", "ground_escape", "", ev)
		return

	# Vùng phải (Ground): Tap / vuốt xuống = Đấm dưới sàn; Vuốt lên/chéo lên = Khoá siết.
	if t == "tap":
		_g_call("punch")
		feedback.emit("ĐẤM DƯỚI SÀN", "ground_strike", "", ev)
	elif t == "swipe":
		if dir_name in ["up", "up_left", "up_right"]:
			var sub := g.sub_for(me)
			if sub != "":
				_g_call("kick")
				feedback.emit(sub.to_upper(), "submission", "", ev)
			else:
				feedback.emit("VỊ TRÍ NÀY CHƯA KHOÁ ĐƯỢC", "sub_unavailable", "", ev)
		elif dir_name == "down":
			_g_call("punch")
			feedback.emit("ĐẤM DƯỚI SÀN", "ground_strike", "", ev)

# ---------- Hỗ trợ Đòn, Né và Combo ----------

func _is_slip_situation() -> bool:
	var foe := me.opponent
	if not foe or foe.state != Fighter.State.ATTACK or not foe.move:
		return false
	return foe.move.title in STRAIGHT_TITLES and foe.phase_time() < foe.move.startup + foe.move.active

func _perform_evade(side: float, ev: Dictionary) -> void:
	var is_slip := _is_slip_situation()
	var ok := true
	if net_action.is_valid():
		net_action.call("dodge", side)
	else:
		ok = me.dodge(side)
	if ok:
		_retreat_guard_timer = 0.0
		var kind := "slip" if is_slip else "dodge"
		var label := ("SLIP TRÁI" if side < 0.0 else "SLIP PHẢI") if is_slip else ("NÉ TRÁI" if side < 0.0 else "NÉ PHẢI")
		var meta := ev.duplicate()
		meta.evade_kind = kind
		feedback.emit(label, kind, "", meta)

func _queue_strike(move_id: String, ev: Dictionary) -> void:
	if not me.moves.has(move_id):
		return
	if net_action.is_valid():
		net_action.call("attack", move_id)
		_register_combo_hit(move_id)
		return
	if me.attack(move_id):
		_register_combo_hit(move_id)
	else:
		# Đang ra đòn trước -> lưu vào buffer để nối combo ngay khi khung hồi kết thúc.
		_queued_move = move_id
		_queued_timer = config.combo_window
		var preview := _preview_combo(move_id)
		var label: String = MOVE_LABELS.get(move_id, move_id.to_upper())
		feedback.emit(label, move_id, preview, ev)

func _register_combo_hit(move_id: String) -> void:
	if _combo_timer <= 0.0:
		combo_chain.clear()
	combo_chain.append(move_id)
	if combo_chain.size() > 4:
		combo_chain.pop_front()
	_combo_timer = config.combo_window
	last_combo_name = _match_combo(combo_chain)
	var label: String = MOVE_LABELS.get(move_id, move_id.to_upper())
	feedback.emit(label, move_id, last_combo_name, {"chain": combo_chain.duplicate()})

func _preview_combo(next_move: String) -> String:
	var tmp: Array[String] = []
	if _combo_timer > 0.0:
		tmp = combo_chain.duplicate()
	tmp.append(next_move)
	return _match_combo(tmp)

func _match_combo(chain: Array[String]) -> String:
	if chain.size() >= 3:
		var key3 := "%s>%s>%s" % [chain[chain.size() - 3], chain[chain.size() - 2], chain[chain.size() - 1]]
		if COMBOS.has(key3):
			return COMBOS[key3]
	if chain.size() >= 2:
		var key2 := "%s>%s" % [chain[chain.size() - 2], chain[chain.size() - 1]]
		if COMBOS.has(key2):
			return COMBOS[key2]
	return ""

static func _dir_to_move(screen_dir: Vector2) -> Vector2:
	if screen_dir.length_squared() < 0.0001:
		return Vector2.ZERO
	return Vector2(screen_dir.x, -screen_dir.y).normalized()

static func _move_label(dir_name: String) -> String:
	match dir_name:
		"up":
			return "TIẾN"
		"down":
			return "LÙI"
		"left":
			return "SANG TRÁI"
		"right":
			return "SANG PHẢI"
		"up_left":
			return "CHÉO TIẾN TRÁI"
		"up_right":
			return "CHÉO TIẾN PHẢI"
		"down_left":
			return "CHÉO LÙI TRÁI"
		"down_right":
			return "CHÉO LÙI PHẢI"
	return "DI CHUYỂN"
