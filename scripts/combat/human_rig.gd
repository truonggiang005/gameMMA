class_name HumanRig
extends Node3D
## Người thật (mesh có da) điều khiển bằng vài điểm khớp: đầu, ngực, hông,
## hai nắm tay, hai bàn chân. Khuỷu và gối được tính bằng IK.

const BONES := ["pelvis", "abdomen", "chest", "neck", "head",
	"upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]

static var _cache := {}

var _seg := {}
var _skeleton: RID
var _mesh: ArrayMesh
var _instance: MeshInstance3D

## look: "a", "b" hoặc "c" (xem tools/build_humans.py).
## bare: tô găng màu da cho cảnh ngoài trận (model không có bàn tay trần riêng).
## Mắt cá thực sự dựng được sau IK (để đo chân có với tới đích không).
var ankles := {}

func setup(look: String, color: Color, bare := false) -> void:
	var model: Dictionary = _load_model(look)
	_seg = model.seg
	_mesh = model.mesh
	_instance = MeshInstance3D.new()
	_instance.mesh = _mesh
	# Tư thế được đặt theo toạ độ thế giới nên hộp bao phải phủ cả sàn đấu.
	_instance.custom_aabb = AABB(Vector3(-6.0, -1.0, -6.0), Vector3(12, 4, 12))
	top_level = true
	add_child(_instance)
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = load("res://assets/characters/skin_%s.png" % look)
	skin.roughness = 0.52
	skin.metallic_specular = 0.4
	skin.rim_enabled = true
	skin.rim = 0.15
	var mats := {
		"skin": skin,
		"trunks": _flat(color.darkened(0.15), 0.6),
		"band": _flat(Color(0.04, 0.04, 0.05), 0.5),
		"glove": _flat(Color(0.56, 0.36, 0.26) if bare else Color(0.035, 0.035, 0.04), 0.38),
		"cuff": _flat(Color(0.56, 0.36, 0.26) if bare else color, 0.45),
		"eyes": _flat(Color.WHITE, 0.15),
	}
	mats.eyes.vertex_color_use_as_albedo = true
	for i in model.names.size():
		_instance.set_surface_override_material(i, mats[model.names[i]])
	_skeleton = RenderingServer.skeleton_create()
	RenderingServer.skeleton_allocate_data(_skeleton, BONES.size())
	for i in BONES.size():
		RenderingServer.skeleton_bone_set_transform(_skeleton, i, Transform3D.IDENTITY)
	RenderingServer.instance_attach_skeleton(_instance.get_instance(), _skeleton)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _skeleton.is_valid():
		RenderingServer.free_rid(_skeleton)

func _flat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

static func _load_model(look: String) -> Dictionary:
	if _cache.has(look):
		return _cache[look]
	var f := FileAccess.open("res://assets/characters/fighter_%s.bin" % look, FileAccess.READ)
	f.get_buffer(4)
	var bone_count := f.get_32()
	var surface_count := f.get_32()
	var seg := {}
	for i in bone_count:
		var v := f.get_buffer(24).to_float32_array()
		seg[BONES[i]] = [Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5])]
	var mesh := ArrayMesh.new()
	var names := []
	for s in surface_count:
		names.append(f.get_buffer(8).get_string_from_ascii())
		var n := f.get_32()
		var idx := f.get_32()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vec3(f.get_buffer(n * 12).to_float32_array())
		arrays[Mesh.ARRAY_NORMAL] = _vec3(f.get_buffer(n * 12).to_float32_array())
		var uv := f.get_buffer(n * 8).to_float32_array()
		var uvs := PackedVector2Array()
		uvs.resize(n)
		for i in n:
			uvs[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_BONES] = f.get_buffer(n * 16).to_int32_array()
		arrays[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n * 16).to_float32_array()
		var col := f.get_buffer(n * 12).to_float32_array()
		var colors := PackedColorArray()
		colors.resize(n)
		for i in n:
			colors[i] = Color(col[i * 3], col[i * 3 + 1], col[i * 3 + 2])
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = f.get_buffer(idx * 4).to_int32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cache[look] = {"seg": seg, "mesh": mesh, "names": names}
	return _cache[look]

static func _vec3(a: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(a.size() / 3)
	for i in out.size():
		out[i] = Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])
	return out

# ---------- Tạo dáng ----------

static func _frame(dir: Vector3, ref: Vector3) -> Basis:
	var y := dir.normalized()
	var z := ref - y * ref.dot(y)
	if z.length() < 0.01:
		z = y.cross(Vector3.RIGHT)
		if z.length() < 0.01:
			z = y.cross(Vector3.UP)
	z = z.normalized()
	return Basis(y.cross(z), y, z)

## Đặt xương sao cho đoạn gốc trùng đoạn a-b; ref cố định độ xoắn.
func _bone(name_: String, a: Vector3, b: Vector3, ref: Vector3, rest_ref: Vector3, max_stretch := 1.25) -> Transform3D:
	var a0: Vector3 = _seg[name_][0]
	var d0: Vector3 = _seg[name_][1] - a0
	var rot := _frame(b - a, ref) * _frame(d0, rest_ref).transposed()
	var s := clampf((b - a).length() / d0.length(), 0.75, max_stretch)
	var u := d0.normalized()
	var stretch := Basis(Vector3.RIGHT + u * u.x * (s - 1.0), Vector3.UP + u * u.y * (s - 1.0), Vector3.BACK + u * u.z * (s - 1.0))
	var m := rot * stretch
	var t := Transform3D(m, a - m * a0)
	RenderingServer.skeleton_bone_set_transform(_skeleton, BONES.find(name_), t)
	return t

## IK hai đoạn: trả về [khớp giữa, đầu cuối, hướng gập].
func _ik(upper: String, lower: String, root: Vector3, target: Vector3, pole: Vector3) -> Array:
	var l1: float = (_seg[upper][1] - _seg[upper][0]).length()
	var l2: float = (_seg[lower][1] - _seg[lower][0]).length()
	var to := target - root
	var dist := maxf(to.length(), 0.05)
	var dir := to / dist
	var k := clampf(dist / (l1 + l2), 1.0, 1.12)
	l1 *= k
	l2 *= k
	dist = clampf(dist, absf(l1 - l2) + 0.02, l1 + l2 - 0.002)
	var bend := pole - dir * pole.dot(dir)
	if bend.length() < 0.01:
		bend = dir.cross(Vector3.RIGHT)
	bend = bend.normalized()
	var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var mid := root + dir * along + bend * sqrt(maxf(l1 * l1 - along * along, 0.0))
	return [mid, root + dir * dist, bend]

## j: head, chest, hip, lhand, rhand, lfoot, rfoot, lknee, rknee, front, twist.
## Tuỳ chọn: hip_twist (xoay hông), lelbow / relbow (hướng khuỷu).
func apply(j: Dictionary) -> void:
	var front: Vector3 = j.front
	var head: Vector3 = j.head
	var hip: Vector3 = j.hip
	var up := (head - hip).normalized()
	var neck: Vector3 = head - up * 0.17
	var spine: Vector3 = neck - hip
	var twisted := front.rotated(up, j.get("twist", 0.0))
	var p1 := hip + spine * 0.17
	var p2 := hip + spine * 0.40
	var hips := front.rotated(up, j.get("hip_twist", 0.0))
	var pelvis := _bone("pelvis", hip, p1, hips, Vector3.FORWARD)
	_bone("abdomen", p1, p2, front.rotated(up, lerp_angle(j.get("hip_twist", 0.0), j.get("twist", 0.0), 0.5)), Vector3.FORWARD)
	var chest := _bone("chest", p2, neck, twisted, Vector3.FORWARD)
	var neck_from: Vector3 = chest * _seg.neck[0]
	var head_len: float = (_seg.neck[1] - _seg.neck[0]).length()
	var head_from := neck_from + (head - neck_from).normalized() * head_len
	_bone("neck", neck_from, head_from, front, Vector3.FORWARD)
	var head_up := up.lerp(Vector3.UP, 0.4 if up.y > 0.3 else 0.0)
	_bone("head", head_from, head_from + head_up.normalized() * (_seg.head[1] - _seg.head[0]).length(), front, Vector3.FORWARD)
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var across := front.cross(up).normalized()
		# Tay
		var shoulder: Vector3 = chest * _seg["upperarm_" + side][0]
		var fist: Vector3 = j[side + "hand"]
		var reach_dir := (fist - shoulder).normalized()
		var wrist := fist - reach_dir * 0.07
		var elbow_pole: Vector3 = j.get(side + "elbow", -up + across * sx * 0.7 - front * 0.3)
		var arm := _ik("upperarm_" + side, "lowerarm_" + side, shoulder, wrist, elbow_pole)
		_bone("upperarm_" + side, shoulder, arm[0], arm[2], Vector3.BACK)
		_bone("lowerarm_" + side, arm[0], arm[1], arm[2], Vector3.BACK)
		var fore: Vector3 = (arm[1] - arm[0]).normalized()
		var hand_len: float = (_seg["hand_" + side][1] - _seg["hand_" + side][0]).length()
		_bone("hand_" + side, arm[1], arm[1] + fore * hand_len, arm[2], Vector3.BACK)
		# Chân
		var socket: Vector3 = pelvis * _seg["thigh_" + side][0]
		var ankle: Vector3 = j[side + "foot"]
		var knee_pole: Vector3 = j[side + "knee"] - (socket + ankle) * 0.5
		var leg := _ik("thigh_" + side, "calf_" + side, socket, ankle, knee_pole)
		ankles[side] = leg[1]
		_bone("thigh_" + side, socket, leg[0], leg[2], Vector3.FORWARD)
		_bone("calf_" + side, leg[0], leg[1], leg[2], Vector3.FORWARD)
		var shin: Vector3 = (leg[1] - leg[0]).normalized()
		var toe := front.rotated(Vector3.UP, clampf(j.get("hip_twist", 0.0), -0.9, 0.9))
		var flat := Vector3(toe.x + sx * across.x * 0.3, 0, toe.z + sx * across.z * 0.3)
		var foot_dir := (flat.normalized() + Vector3.DOWN * 0.35).normalized()
		if up.y < 0.6 or ankle.y > 0.22:
			foot_dir = (shin + front * 0.35).normalized()
		var foot_len: float = (_seg["foot_" + side][1] - _seg["foot_" + side][0]).length()
		_bone("foot_" + side, leg[1], leg[1] + foot_dir * foot_len, -shin, Vector3.UP)
