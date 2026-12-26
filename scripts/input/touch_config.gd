class_name TouchConfig
extends RefCounted
## Cấu hình điều khiển cảm ứng vuốt (Task 22). Lưu riêng ở user://touch_config.json
## để không ảnh hưởng định dạng file lưu nhân vật (SaveManager).

signal changed

const DEFAULT_PATH := "user://touch_config.json"

## Giới hạn an toàn cho từng thông số tuỳ chỉnh.
const MIN_SENSITIVITY := 0.5
const MAX_SENSITIVITY := 2.0
const MIN_SWIPE_LIMIT := 30.0
const MAX_SWIPE_LIMIT := 120.0
const MIN_TAP_DURATION := 0.12
const MAX_TAP_DURATION := 0.38
const MIN_BLOCK_HOLD := 0.08
const MAX_BLOCK_HOLD := 0.45
const MIN_COMBO_WINDOW := 0.30
const MAX_COMBO_WINDOW := 1.20

var sensitivity := 1.0:
	set(v):
		sensitivity = _clamp_finite(v, MIN_SENSITIVITY, MAX_SENSITIVITY, 1.0)
		changed.emit()

var min_swipe_distance := 55.0:
	set(v):
		min_swipe_distance = _clamp_finite(v, MIN_SWIPE_LIMIT, MAX_SWIPE_LIMIT, 55.0)
		changed.emit()

var tap_max_duration := 0.22:
	set(v):
		tap_max_duration = _clamp_finite(v, MIN_TAP_DURATION, MAX_TAP_DURATION, 0.22)
		changed.emit()

var block_hold_time := 0.18:
	set(v):
		block_hold_time = _clamp_finite(v, MIN_BLOCK_HOLD, MAX_BLOCK_HOLD, 0.18)
		changed.emit()

var combo_window := 0.65:
	set(v):
		combo_window = _clamp_finite(v, MIN_COMBO_WINDOW, MAX_COMBO_WINDOW, 0.65)
		changed.emit()

var invert_swipe := false:
	set(v):
		invert_swipe = v
		changed.emit()

var show_guide := true:
	set(v):
		show_guide = v
		changed.emit()

var left_zone_ratio := 0.5

## Chế độ điều khiển mobile: "buttons" (Nút bấm + Joystick, dễ chơi) hoặc "swipe" (Vuốt).
var control_mode := "buttons":
	set(v):
		control_mode = "swipe" if v == "swipe" else "buttons"
		changed.emit()

var button_scale := 1.0:
	set(v):
		button_scale = _clamp_finite(v, 0.8, 1.35, 1.0)
		changed.emit()

var button_opacity := 0.85:
	set(v):
		button_opacity = _clamp_finite(v, 0.4, 1.0, 0.85)
		changed.emit()

var walkout_enabled := true:
	set(v):
		walkout_enabled = v
		changed.emit()

## Khoảng cách vuốt thực tế (px trong viewport chuẩn 1280x720) đã tính độ nhạy.
func effective_min_swipe() -> float:
	return clampf(min_swipe_distance / clampf(sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY), 22.0, 160.0)

## Tốc độ vuốt tối thiểu (px/s) để phân biệt với kéo chậm (drag).
func effective_min_speed() -> float:
	return clampf(260.0 / clampf(sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY), 130.0, 560.0)

## Tốc độ vuốt nhanh bên vùng trái để kích hoạt Dodge/Slip thay vì bước đi.
func effective_dodge_speed() -> float:
	return clampf(540.0 / clampf(sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY), 280.0, 980.0)

## Ngưỡng xê dịch tối đa khi chạm Tap (tránh nhầm Tap run tay thành Swipe).
func tap_slop() -> float:
	return clampf(effective_min_swipe() * 0.48, 14.0, 30.0)

## Bán kính kéo trên vùng trái để đạt 100% tốc độ đi và chạy.
func drag_radius() -> float:
	return clampf(95.0 / clampf(sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY), 55.0, 150.0)

func reset_defaults() -> void:
	control_mode = "buttons"
	button_scale = 1.0
	button_opacity = 0.85
	walkout_enabled = true
	sensitivity = 1.0
	min_swipe_distance = 55.0
	tap_max_duration = 0.22
	block_hold_time = 0.18
	combo_window = 0.65
	invert_swipe = false
	show_guide = true

func to_dict() -> Dictionary:
	return {
		"control_mode": control_mode,
		"button_scale": button_scale,
		"button_opacity": button_opacity,
		"walkout_enabled": walkout_enabled,
		"sensitivity": sensitivity,
		"min_swipe_distance": min_swipe_distance,
		"tap_max_duration": tap_max_duration,
		"block_hold_time": block_hold_time,
		"combo_window": combo_window,
		"invert_swipe": invert_swipe,
		"show_guide": show_guide,
	}

func from_dict(d: Dictionary) -> void:
	if d.has("control_mode"):
		control_mode = str(d.control_mode)
	if d.has("button_scale"):
		button_scale = float(d.button_scale)
	if d.has("button_opacity"):
		button_opacity = float(d.button_opacity)
	if d.has("walkout_enabled"):
		walkout_enabled = bool(d.walkout_enabled)
	if d.has("sensitivity"):
		sensitivity = float(d.sensitivity)
	if d.has("min_swipe_distance"):
		min_swipe_distance = float(d.min_swipe_distance)
	if d.has("tap_max_duration"):
		tap_max_duration = float(d.tap_max_duration)
	if d.has("block_hold_time"):
		block_hold_time = float(d.block_hold_time)
	if d.has("combo_window"):
		combo_window = float(d.combo_window)
	if d.has("invert_swipe"):
		invert_swipe = bool(d.invert_swipe)
	if d.has("show_guide"):
		show_guide = bool(d.show_guide)

func save_to(path := DEFAULT_PATH) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t", true, true))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

func load_from(path := DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		return false
	from_dict(json.data)
	return true

static func _clamp_finite(v: float, lo: float, hi: float, fallback: float) -> float:
	if is_nan(v) or is_inf(v):
		return fallback
	return clampf(v, lo, hi)
