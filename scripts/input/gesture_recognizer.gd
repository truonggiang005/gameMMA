class_name GestureRecognizer
extends RefCounted
## Bộ nhận diện cử chỉ cảm ứng độc lập (Task 22): Tap, Long Press, Swipe, Drag, Multi-touch.
## Không phụ thuộc node UI để kiểm thử tự động được trong môi trường headless.

signal gesture(event: Dictionary)

enum PointerKind { NONE, ACTIVE, DRAG, LONG_PRESS, SWIPE }

const MAX_TRAIL := 18
const DOUBLE_TAP_TIME := 0.30
const DOUBLE_TAP_RADIUS := 70.0
const VELOCITY_WINDOW := 0.14
const LEFT_LONG_PRESS_MULT := 1.55

var config: TouchConfig
var viewport_size := Vector2(1280.0, 720.0)
## Lưu trạng thái từng ngón tay theo finger_id (đa điểm độc lập).
var pointers := {}
## Các vệt vuốt đang mờ dần để UI vẽ phản hồi trực quan.
var fading_trails: Array = []

var _last_tap := {}   # zone -> {"pos": Vector2, "time": float}
var _last_pinch_dist := -1.0

func _init(p_config: TouchConfig = null) -> void:
	config = p_config if p_config != null else TouchConfig.new()

func active_count() -> int:
	return pointers.size()

func zone_of(pos: Vector2) -> String:
	return "left" if pos.x < viewport_size.x * config.left_zone_ratio else "right"

func is_zone_holding_long_press(zone: String) -> bool:
	for id in pointers:
		var p: Dictionary = pointers[id]
		if p.zone == zone and p.kind == PointerKind.LONG_PRESS:
			return true
	return false

func on_touch_down(id: int, pos: Vector2, now: float, p_viewport_size := Vector2.ZERO) -> void:
	if p_viewport_size.x > 0.0 and p_viewport_size.y > 0.0:
		viewport_size = p_viewport_size
	if pointers.has(id):
		cancel_finger(id, now)
	var zone := zone_of(pos)
	var p := {
		"id": id,
		"zone": zone,
		"start_pos": pos,
		"current_pos": pos,
		"last_pos": pos,
		"start_time": now,
		"current_time": now,
		"max_travel": 0.0,
		"path_length": 0.0,
		"kind": PointerKind.ACTIVE,
		"long_press_emitted": false,
		"swipe_emitted": false,
		"drag_emitted": false,
		"block_flick_origin": pos,
		"block_flick_time": now,
		"trail": [pos],
		"samples": [{"pos": pos, "t": now}],
	}
	pointers[id] = p
	# Kiểm tra cử chỉ đa điểm khi có >= 2 ngón cùng một vùng (vd: hai ngón vùng trái).
	var same_zone := _pointers_in_zone(zone)
	if same_zone.size() >= 2:
		if same_zone.size() == 2:
			_last_pinch_dist = (same_zone[0].current_pos as Vector2).distance_to(same_zone[1].current_pos)
		gesture.emit({
			"type": "multi_touch",
			"zone": zone,
			"finger_id": id,
			"start_pos": pos,
			"end_pos": pos,
			"delta": Vector2.ZERO,
			"direction": Vector2.ZERO,
			"dir_name": "",
			"distance": 0.0,
			"duration": 0.0,
			"speed": 0.0,
			"active_fingers": pointers.size(),
			"same_zone_fingers": same_zone.size(),
			"pinch_delta": 0.0,
		})

func on_touch_move(id: int, pos: Vector2, now: float) -> void:
	if not pointers.has(id):
		return
	var p: Dictionary = pointers[id]
	var step: float = (pos - p.current_pos).length()
	p.last_pos = p.current_pos
	p.current_pos = pos
	p.current_time = now
	p.path_length += step
	p.max_travel = maxf(p.max_travel, pos.distance_to(p.start_pos))
	_push_trail(p, pos)
	_push_sample(p, pos, now)

	var same_zone := _pointers_in_zone(p.zone)
	if same_zone.size() == 2 and _last_pinch_dist >= 0.0:
		var d: float = (same_zone[0].current_pos as Vector2).distance_to(same_zone[1].current_pos)
		var pd := d - _last_pinch_dist
		if absf(pd) >= config.effective_min_swipe() * 0.6:
			_last_pinch_dist = d
			gesture.emit(_make_event("multi_touch", p, pos - p.start_pos, pd))

	var min_swipe := config.effective_min_swipe()
	var slop := config.tap_slop()

	if p.zone == "left":
		# Vùng trái: kéo qua ngưỡng là chuyển ngay sang Drag để di chuyển mượt 360°.
		if p.kind == PointerKind.ACTIVE and p.max_travel >= slop:
			p.kind = PointerKind.DRAG
			p.drag_emitted = true
			gesture.emit(_make_event("drag_start", p, pos - p.start_pos))
		elif p.kind == PointerKind.DRAG:
			gesture.emit(_make_event("drag_move", p, pos - p.start_pos))
		return

	# Vùng phải:
	if p.kind == PointerKind.LONG_PRESS:
		# Đang giữ Block: nếu người chơi vẩy nhanh sang bên hoặc lùi, nhả Block và phát Swipe né/lùi!
		var flick: Vector2 = pos - p.block_flick_origin
		var flick_dist := flick.length()
		var vel := _recent_velocity(p, now)
		if flick_dist >= min_swipe * 0.85 and vel >= config.effective_min_speed():
			_emit_long_press_end(p, now)
			p.kind = PointerKind.SWIPE
			p.swipe_emitted = true
			var ev := _make_event("swipe", p, flick)
			ev.speed = vel
			ev.while_blocking = true
			ev.duration = maxf(0.001, now - float(p.block_flick_time))
			gesture.emit(ev)
		elif flick_dist < slop:
			p.block_flick_time = now
		return

	if p.kind == PointerKind.SWIPE:
		return

	if p.kind == PointerKind.ACTIVE and p.max_travel >= min_swipe:
		var vel := _recent_velocity(p, now)
		if vel >= config.effective_min_speed():
			# Chốt một cú vuốt tấn công ngay khi đủ tốc độ/khoảng cách để phản hồi nhanh.
			p.kind = PointerKind.SWIPE
			p.swipe_emitted = true
			var ev := _make_event("swipe", p, pos - p.start_pos)
			ev.speed = vel
			gesture.emit(ev)
		elif p.max_travel >= slop * 1.4:
			# Kéo chậm quá ngưỡng -> Drag, tuyệt đối không bắn nhiều đòn đánh.
			p.kind = PointerKind.DRAG
			p.drag_emitted = true
			gesture.emit(_make_event("drag_start", p, pos - p.start_pos))
	elif p.kind == PointerKind.DRAG:
		gesture.emit(_make_event("drag_move", p, pos - p.start_pos))

func on_touch_up(id: int, pos: Vector2, now: float) -> void:
	if not pointers.has(id):
		return
	var p: Dictionary = pointers[id]
	p.current_pos = pos
	p.current_time = now
	var delta_vec: Vector2 = pos - p.start_pos
	var dist := delta_vec.length()
	p.max_travel = maxf(p.max_travel, dist)
	_push_trail(p, pos)
	_push_sample(p, pos, now)

	var duration := maxf(0.001, now - float(p.start_time))
	var avg_speed := dist / duration
	var peak_speed := maxf(avg_speed, _recent_velocity(p, now))
	var min_swipe := config.effective_min_swipe()
	var slop := config.tap_slop()

	# Lưu vệt vẽ mờ dần (nếu đủ dài để người chơi thấy hướng vuốt).
	if (p.trail as Array).size() >= 2 and p.max_travel >= 12.0:
		fading_trails.append({"points": (p.trail as Array).duplicate(), "age": 0.0, "zone": p.zone, "swipe": p.swipe_emitted or (dist >= min_swipe)})

	pointers.erase(id)
	if pointers.size() < 2:
		_last_pinch_dist = -1.0

	if p.kind == PointerKind.LONG_PRESS:
		_emit_long_press_end(p, now)
		return

	if p.swipe_emitted:
		return

	# Vùng trái: thả tay khi vừa vẩy nhanh (<= 0.24s) phát Swipe; kéo giữ lâu (> 0.24s) dừng ngay.
	if p.zone == "left":
		if dist >= min_swipe and peak_speed >= config.effective_min_speed() and duration <= 0.24:
			var ev := _make_event("swipe", p, delta_vec)
			ev.speed = peak_speed
			ev.duration = duration
			gesture.emit(ev)
		if p.drag_emitted:
			gesture.emit(_make_event("drag_end", p, delta_vec))
		elif p.max_travel < slop and duration <= config.tap_max_duration:
			_emit_tap(p, now)
		return

	# Vùng phải:
	if p.drag_emitted:
		# Nếu kết thúc cú kéo đủ nhanh & xa vẫn xem xét Swipe 1 lần (chưa bắn trước đó).
		if dist >= min_swipe and peak_speed >= config.effective_min_speed() and duration <= 0.32:
			var ev := _make_event("swipe", p, delta_vec)
			ev.speed = peak_speed
			ev.duration = duration
			gesture.emit(ev)
		gesture.emit(_make_event("drag_end", p, delta_vec))
		return

	if dist >= min_swipe and peak_speed >= config.effective_min_speed():
		var ev := _make_event("swipe", p, delta_vec)
		ev.speed = peak_speed
		ev.duration = duration
		gesture.emit(ev)
	elif p.max_travel < slop and duration <= config.tap_max_duration:
		_emit_tap(p, now)

## Cập nhật theo khung hình để phát hiện Long Press (Block vùng phải / Clinch vùng trái) và làm mờ vệt vuốt.
func tick(now: float, delta := 0.016) -> void:
	for id in pointers.keys():
		var p: Dictionary = pointers[id]
		if p.kind != PointerKind.ACTIVE:
			continue
		var held := now - float(p.start_time)
		var threshold: float = config.block_hold_time if p.zone == "right" else config.block_hold_time * LEFT_LONG_PRESS_MULT
		if held >= threshold and p.max_travel < config.tap_slop():
			p.kind = PointerKind.LONG_PRESS
			p.long_press_emitted = true
			p.block_flick_origin = p.current_pos
			p.block_flick_time = now
			gesture.emit(_make_event("long_press_start", p, Vector2.ZERO))
	var keep := []
	for t in fading_trails:
		t.age += delta
		if t.age < 0.28:
			keep.append(t)
	fading_trails = keep

func cancel_finger(id: int, now: float) -> void:
	if not pointers.has(id):
		return
	var p: Dictionary = pointers[id]
	p.current_time = now
	pointers.erase(id)
	if pointers.size() < 2:
		_last_pinch_dist = -1.0
	if p.kind == PointerKind.LONG_PRESS:
		_emit_long_press_end(p, now)
	elif p.drag_emitted:
		gesture.emit(_make_event("drag_end", p, p.current_pos - p.start_pos))
	gesture.emit(_make_event("cancel", p, Vector2.ZERO))

func cancel_all(now: float) -> void:
	for id in pointers.keys():
		cancel_finger(id, now)
	fading_trails.clear()
	_last_tap.clear()

static func classify_direction(dir: Vector2) -> String:
	if dir.length_squared() < 0.0001:
		return ""
	var deg := rad_to_deg(atan2(dir.y, dir.x))
	if deg >= -112.5 and deg < -67.5:
		return "up"
	if deg >= -67.5 and deg < -22.5:
		return "up_right"
	if deg >= -22.5 and deg <= 22.5:
		return "right"
	if deg > 22.5 and deg <= 67.5:
		return "down_right"
	if deg > 67.5 and deg <= 112.5:
		return "down"
	if deg > 112.5 and deg <= 157.5:
		return "down_left"
	if deg < -112.5 and deg >= -157.5:
		return "up_left"
	return "left"

func _emit_tap(p: Dictionary, now: float) -> void:
	var prev: Dictionary = _last_tap.get(p.zone, {})
	var is_double := not prev.is_empty() and (now - float(prev.time)) <= DOUBLE_TAP_TIME and (p.current_pos as Vector2).distance_to(prev.pos) <= DOUBLE_TAP_RADIUS
	if is_double:
		_last_tap.erase(p.zone)
	else:
		_last_tap[p.zone] = {"pos": p.current_pos, "time": now}
	var ev := _make_event("tap", p, Vector2.ZERO)
	ev.is_double = is_double
	ev.duration = maxf(0.001, now - float(p.start_time))
	gesture.emit(ev)

func _emit_long_press_end(p: Dictionary, now: float) -> void:
	p.current_time = now
	gesture.emit(_make_event("long_press_end", p, p.current_pos - p.start_pos))

func _make_event(type: String, p: Dictionary, raw_delta: Vector2, pinch_delta := 0.0) -> Dictionary:
	var delta_vec := -raw_delta if config.invert_swipe else raw_delta
	var dist := delta_vec.length()
	var dir := delta_vec / dist if dist > 0.001 else Vector2.ZERO
	var duration := maxf(0.001, float(p.current_time) - float(p.start_time))
	return {
		"type": type,
		"zone": p.zone,
		"finger_id": p.id,
		"start_pos": p.start_pos,
		"end_pos": p.current_pos,
		"delta": delta_vec,
		"direction": dir,
		"dir_name": classify_direction(dir) if dist > 0.001 else "",
		"distance": dist,
		"duration": duration,
		"speed": dist / duration,
		"active_fingers": pointers.size(),
		"same_zone_fingers": _pointers_in_zone(p.zone).size(),
		"pinch_delta": pinch_delta,
		"while_blocking": false,
		"is_double": false,
	}

func _pointers_in_zone(zone: String) -> Array:
	var res := []
	for id in pointers:
		if pointers[id].zone == zone:
			res.append(pointers[id])
	return res

func _push_trail(p: Dictionary, pos: Vector2) -> void:
	var trail: Array = p.trail
	if trail.is_empty() or (trail[trail.size() - 1] as Vector2).distance_to(pos) >= 6.0:
		trail.append(pos)
		if trail.size() > MAX_TRAIL:
			trail.pop_front()

func _push_sample(p: Dictionary, pos: Vector2, now: float) -> void:
	var samples: Array = p.samples
	samples.append({"pos": pos, "t": now})
	while samples.size() > 2 and (now - float(samples[0].t)) > VELOCITY_WINDOW:
		samples.pop_front()

func _recent_velocity(p: Dictionary, now: float) -> float:
	var samples: Array = p.samples
	if samples.size() < 2:
		return 0.0
	var first: Dictionary = samples[0]
	var last: Dictionary = samples[samples.size() - 1]
	var dt := maxf(0.001, now - float(first.t))
	return (last.pos as Vector2).distance_to(first.pos) / dt
