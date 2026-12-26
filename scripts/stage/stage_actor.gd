class_name StageActor
extends RefCounted
## Nhân vật dùng chung cho tập luyện, cân ký, đối mặt, hồi phục: HumanRig + thể trạng.
## Chỉ ĐỌC FighterData để đổi dáng; không ghi gì.

var rig: HumanRig
var world := {}   # tư thế đang hiển thị (hệ thế giới)

func _init(parent: Node, look: String, color: Color, bare := false) -> void:
	rig = HumanRig.new()
	parent.add_child(rig)
	rig.setup(look, color, bare)

## {tired 0..1, leg, arm, trunk, head 0..1} từ Condition System.
static func state_of(data: FighterData) -> Dictionary:
	var s := {"tired": 0.0, "leg": 0.0, "arm": 0.0, "trunk": 0.0, "head": 0.0}
	if data == null:
		return s
	var c := data.body_condition
	s.tired = clampf(maxf((c.get_fatigue() - 25.0) / 55.0, (60.0 - c.get_energy()) / 45.0), 0.0, 1.0)
	for injury in c.get_active_injuries():
		var amount: float = [0.4, 0.7, 1.0][injury.severity]
		var key := "trunk"
		if injury.affected_area in TrainingConfig.KICK:
			key = "leg"
		elif injury.affected_area in TrainingConfig.PUNCH:
			key = "arm"
		elif injury.affected_area in TrainingConfig.HEAD:
			key = "head"
		s[key] = maxf(s[key], amount)
	return s

## Áp dáng mệt / đau lên tư thế đứng CỤC BỘ (nhìn về -Z). Chân phải và tay phải là bên đau.
static func apply_state(p: Dictionary, s: Dictionary, time: float) -> void:
	var upright: bool = (p.head as Vector3).y - (p.hip as Vector3).y > 0.5
	var breathe: float = sin(time * lerpf(2.0, 5.5, s.tired)) * 0.022 * s.tired
	p.head.y += breathe
	if upright:
		p.head += Vector3(0, -0.06, -0.07) * s.tired
		for hand in ["lhand", "rhand"]:
			if p[hand] is Vector3 and (p[hand] as Vector3).y > 0.9:
				p[hand].y -= 0.20 * s.tired
		p.head += Vector3(0, -0.05, -0.09) * s.trunk
		p.head += Vector3(0.02, -0.06, -0.04) * s.head
		if s.leg > 0.0:
			# Dồn trọng tâm sang chân lành, chân đau co nhẹ và ít nhấc.
			p.hip.x -= 0.07 * s.leg
			p.head.x -= 0.05 * s.leg
			p.hip.y -= 0.025 * s.leg
			if p.rfoot is Vector3:
				p.rfoot.y = lerpf(p.rfoot.y, minf(p.rfoot.y, 0.30), s.leg)
				p.rfoot.x += 0.05 * s.leg
	if s.arm > 0.0 and upright and p.rhand is Vector3:
		p.rhand = (p.rhand as Vector3).lerp((p.hip as Vector3) + Vector3(0.12, 0.26, -0.18), s.arm * 0.85)

func show_pose(local: Dictionary, at: Transform3D) -> void:
	world = RigPose.to_world(local, at)

func commit() -> void:
	if not world.is_empty():
		rig.apply(world)
