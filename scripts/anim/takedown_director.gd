class_name TakedownDirector
extends RefCounted
## Bộ điều khiển trạng thái Takedown của phần trình diễn (Task 16).
## Chỉ ĐỌC Combat Engine: thành công / thất bại / chống được đều do Grappling quyết định.
##
##   NONE --(engine có hành động "shot" / "throw")--> ENTRY
##   ENTRY --(mode thành GROUND)--> FALL (CombatAnimator chạy chuyển tiếp) --> NONE
##   ENTRY --(sự kiện "blocked", shot)--> SPRAWL --> NONE
##   ENTRY --(sự kiện "blocked", throw)--> SHRUG (đẩy bật, vẫn clinch) --> NONE
##   ENTRY --(hành động mất mà không có kết quả: hụt, bị đấm trúng)--> RECOVER --> NONE

enum Phase { NONE, ENTRY, FALL, SPRAWL, SHRUG, RECOVER }

const FALL_TIME := 1.05
const RECOVER_TIME := 0.55
const SHRUG_TIME := 0.55
const SPRAWL_BREAK := 0.35   # engine cho đi tiếp ngay; đi xa hơn mức này thì bỏ dở sprawl
const SIDE_INPUT := 0.5      # giữ A/D khi lao vào -> Single Leg

var phase := Phase.NONE
var style := ""
var actor: Fighter
var foe: Fighter
var t := 0.0
## Công cụ xem thử / test: ép kiểu lao vào ("double" / "single"). Rỗng = tự chọn.
var forced := ""
var def_w := 1.0             # 0..1: người chống đang theo tư thế chống vật bao nhiêu
var _ai_shots := 0
var _start := {}             # vị trí và tư thế lúc bắt đầu sprawl
var _frame := Transform3D()

func reset() -> void:
	phase = Phase.NONE
	actor = null
	foe = null
	t = 0.0

## Engine chỉ có một đòn lao vào, nên kiểu hoạt ảnh do người trình diễn chọn:
## người chơi (đỏ) giữ A/D -> Single Leg, không thì Double Leg; máy (xanh) còn đi
## ngang cũng Single Leg, nếu không thì luân phiên. Không ảnh hưởng kết quả.
func choose(f: Fighter, is_player: bool) -> String:
	if forced != "":
		return forced
	if absf(f.move_input.x) > SIDE_INPUT:
		return TakedownLibrary.SINGLE
	if is_player:
		return TakedownLibrary.DOUBLE
	_ai_shots += 1
	return TakedownLibrary.SINGLE if _ai_shots % 2 == 0 else TakedownLibrary.DOUBLE

func begin_entry(f: Fighter, p_style: String) -> void:
	phase = Phase.ENTRY
	actor = f
	foe = f.opponent
	style = p_style
	t = 0.0
	def_w = 1.0

static func yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)

## Hệ toạ độ cặp đôi riêng cho từng người, neo ở chính vị trí engine của người đó
## (cách tâm chung `half` mét), nên không ai bị dịch khỏi chỗ engine đặt.
func frames(half: float) -> Array:
	var dir := foe.position - actor.position
	dir.y = 0.0
	dir = dir.normalized()
	var basis := Basis(Vector3.UP, yaw_to(actor.position, foe.position))
	var a := Transform3D(basis, Vector3(actor.position.x, 0, actor.position.z) + dir * half)
	var d := Transform3D(basis, Vector3(foe.position.x, 0, foe.position.z) - dir * half)
	return [a, d]

## Tư thế lao vào theo tiến trình u, trộn lên tư thế hiện có. Trả về [A, D] trong hệ thế giới.
func entry_pose(base_a: Dictionary, base_d: Dictionary, u: float, half: float) -> Array:
	var keys := TakedownLibrary.entry(style)
	var f := frames(half)
	var stops_a: Array = [base_a]
	var stops_d: Array = [base_d]
	for k in keys:
		var a := RigPose.to_world(k[0], f[0])
		var d := RigPose.to_world(k[1], f[1])
		# A bám vào chân D (toạ độ thật) trước, rồi D mới bám vào thân A của cùng mốc.
		RigPose.resolve(a, d)
		RigPose.resolve(d, a)
		stops_a.append(a)
		stops_d.append(d)
	var marks := [0.0, 0.30, 0.65, 1.0]
	var i := 0
	while i < 2 and u > marks[i + 1]:
		i += 1
	var w := RigPose.smooth((u - marks[i]) / (marks[i + 1] - marks[i]))
	var out_a := RigPose.mix(stops_a[i], stops_a[i + 1], w)
	var out_d := RigPose.mix(stops_d[i], stops_d[i + 1], w)
	step_feet(stops_a[i], stops_a[i + 1], w, out_a)
	step_feet(stops_d[i], stops_d[i + 1], w, out_d)
	return [out_a, out_d]

## Bàn chân đổi chỗ thì nhấc lên khỏi sàn theo vòng cung, không kéo lê.
static func step_feet(from: Dictionary, to: Dictionary, w: float, out: Dictionary, one_by_one := false) -> void:
	for k in ["lfoot", "rfoot"]:
		if not (from[k] is Vector3 and to[k] is Vector3):
			continue
		var far := Vector2(to[k].x - from[k].x, to[k].z - from[k].z).length()
		if far > 0.08:
			var u := clampf(w, 0.0, 1.0)
			if one_by_one:
				# Thu chân từng bên để luôn còn một chân trụ.
				u = clampf(w * 2.0 - (0.0 if k == "lfoot" else 1.0), 0.0, 1.0)
				out[k] = (from[k] as Vector3).lerp(to[k], RigPose.smooth(u))
			out[k].y += sin(u * PI) * clampf(far * 0.6, 0.05, 0.14)

# ---------- Sprawl ----------

func begin_sprawl(a_now: Dictionary, d_now: Dictionary) -> void:
	phase = Phase.SPRAWL
	t = 0.0
	var mid := (actor.position + foe.position) * 0.5
	_frame = Transform3D(Basis(Vector3.UP, yaw_to(actor.position, foe.position)), Vector3(mid.x, 0, mid.z))
	_start = {"a": a_now.duplicate(), "d": d_now.duplicate(), "pa": actor.position, "pd": foe.position}

## Một trong hai người đã được engine cho làm việc khác: không được giữ họ trong sprawl.
func sprawl_broken() -> bool:
	for f: Fighter in [actor, foe]:
		if f.state != Fighter.State.IDLE and f.state != Fighter.State.GRAPPLE:
			return true
	return actor.position.distance_to(_start.pa) > SPRAWL_BREAK or foe.position.distance_to(_start.pd) > SPRAWL_BREAK

## Trả về [A, D] trong hệ thế giới; live_* là thế đứng thật để trở về.
func sprawl_pose(live_a: Dictionary, live_d: Dictionary) -> Array:
	var times := [0.0]
	var stops_a: Array = [_start.a]
	var stops_d: Array = [_start.d]
	for k in TakedownLibrary.sprawl(style):
		var a := RigPose.to_world(k[1], _frame)
		var d := RigPose.to_world(k[2], _frame)
		RigPose.resolve(a, d)
		RigPose.resolve(d, a)
		times.append(k[0])
		stops_a.append(a)
		stops_d.append(d)
	times.append(TakedownLibrary.SPRAWL_TIME)
	stops_a.append(live_a)
	stops_d.append(live_d)
	var i := 0
	while i < times.size() - 2 and t > times[i + 1]:
		i += 1
	var w := RigPose.smooth((t - times[i]) / (times[i + 1] - times[i]))
	var a_out := RigPose.mix(stops_a[i], stops_a[i + 1], w)
	var d_out := RigPose.mix(stops_d[i], stops_d[i + 1], w)
	var home := i == times.size() - 2   # đoạn cuối: trở về thế đứng
	step_feet(stops_a[i], stops_a[i + 1], w, a_out, home)
	step_feet(stops_d[i], stops_d[i + 1], w, d_out, home)
	return [a_out, d_out]
