class_name ActivityStage
extends SubViewportContainer
## Sân khấu 3D nhỏ dùng chung cho mọi hoạt động ngoài trận. Đạo cụ là khối hình cơ bản (tạm).

var activity := ""
var time := 0.0
var cue: Label
var data: FighterData
var actors: Array[StageActor] = []
var _state := {}
var _view: SubViewport
var _world: Node3D
var _camera: Camera3D
var _props := {}
var _looks := []
var _snap_camera := true

func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(420, 280)

func _ready() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	add_child(_view)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.07, 0.07, 0.10)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.65, 0.66, 0.75)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 35, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	_view.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 45
	_view.add_child(_camera)
	_world = Node3D.new()
	_view.add_child(_world)
	cue = Label.new()
	cue.add_theme_font_size_override("font_size", 18)
	cue.add_theme_color_override("font_outline_color", Color.BLACK)
	cue.add_theme_constant_override("outline_size", 6)
	cue.position = Vector2(10, 8)
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.add_child(cue)
	set_active(false)

func set_active(on: bool) -> void:
	set_process(on)
	if _view:
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

## partner: [look, màu] của người thứ hai; mặc định là bạn tập / HLV theo hoạt động.
func play(id: String, p_data: FighterData, partner: Array = []) -> void:
	data = p_data
	_state = StageActor.state_of(data)
	set_active(true)
	var looks := [["a", Color(0.8, 0.12, 0.12)], partner]
	if partner.is_empty():
		var coach: bool = id in ["mitts", "kick_pads", "coach_talk", "analysis", "scale_check", "weigh_official", "weigh_fail", "light_cardio", "rest", "rehydrate"]
		looks[1] = ["c", ActivityLibrary.COACH] if coach else ["b", Color(0.12, 0.3, 0.8)]
	var bare: bool = DrillCatalog.GROUPS.sc[1].any(func(d): return d[0] == id) or id in ["coach_talk", "analysis", "meditate", "scale_check", "weigh_official", "weigh_fail", "faceoff", "rest", "rehydrate"]
	var key := [looks, bare]
	var changed: bool = id != activity or key != _looks
	if key != _looks:
		_looks = key
		for a in actors:
			a.rig.queue_free()
		actors.clear()
		for spec in looks:
			actors.append(StageActor.new(_world, spec[0], spec[1], bare))
	if changed:
		activity = id
		time = 0.0
		_snap_camera = true
		_build_props(id)
	advance(0.0)

func _process(delta: float) -> void:
	if is_visible_in_tree():
		advance(delta)

func advance(delta: float) -> void:
	if activity == "":
		return
	# Mệt thì động tác chậm lại.
	time += delta * (1.0 - 0.3 * float(_state.get("tired", 0.0)))
	var s := ActivityLibrary.sample(activity, time)
	cue.text = s.cue
	var me: Dictionary = (s.a[0] as Dictionary).duplicate()
	StageActor.apply_state(me, _state, time)
	actors[0].show_pose(me, s.a[1])
	actors[0].commit()
	actors[1].rig.visible = s.has("b")
	if s.has("b"):
		actors[1].show_pose(s.b[0], s.b[1])
		actors[1].commit()
	for name_ in _props:
		_props[name_].visible = s.props.has(name_)
		if s.props.has(name_):
			_props[name_].transform = s.props[name_]
	var goal: Vector3 = s.cam[0]
	if _snap_camera or goal.distance_to(_camera.position) > 1.2:
		_camera.position = goal   # cắt cảnh
		_snap_camera = false
	else:
		_camera.position = _camera.position.lerp(goal, minf(1.0, delta * 4.0))
	_camera.look_at_from_position(_camera.position, s.cam[1])

# ---------- Không gian và đạo cụ ----------

func _build_props(id: String) -> void:
	for child in _world.get_children():
		if not actors.any(func(a): return a.rig == child):
			_world.remove_child(child)
			child.queue_free()
	_props = {}
	var room := _room(id)
	_box(_world, Vector3(9, 0.1, 9), Vector3(0, -0.05, 0), room[0])
	_box(_world, Vector3(9, 3.2, 0.1), Vector3(0, 1.6, -3.2), room[1])
	_box(_world, Vector3(0.1, 3.2, 9), Vector3(-3.6, 1.6, 0), room[1].darkened(0.15))
	if room[2].a > 0.0:
		_box(_world, Vector3(3.2, 0.012, 3.2), Vector3(0, 0.006, -0.1), room[2])
	for name_ in ActivityLibrary.sample(id, 0.0).props.keys() + (["bench"] if id == "mental_prep" else []):
		if not _props.has(name_):
			_props[name_] = _prop(name_)

## [sàn, tường, thảm]
static func _room(id: String) -> Array:
	if id in ["weigh_official", "weigh_fail", "faceoff"]:
		return [Color(0.12, 0.12, 0.14), Color(0.20, 0.05, 0.07), Color(0.35, 0.06, 0.08)]
	if id in ["rest", "rehydrate", "coach_talk", "analysis", "scale_check"]:
		return [Color(0.30, 0.24, 0.18), Color(0.22, 0.24, 0.28), Color(0, 0, 0, 0)]
	if id in ["meditate", "mental_prep"]:
		return [Color(0.16, 0.13, 0.11), Color(0.08, 0.09, 0.13), Color(0.14, 0.18, 0.28)]
	if id in ["weights", "squat", "pullup", "pushup", "running", "burpee", "rope", "sprint", "stretch", "balance", "light_cardio"]:
		return [Color(0.18, 0.18, 0.20), Color(0.30, 0.27, 0.22), Color(0, 0, 0, 0)]
	if id in ["pummel", "single_leg", "double_leg", "sprawl", "td_defense", "clinch", "submit", "escape", "transition", "guard_pos", "mount", "side_control", "ground_control"]:
		return [Color(0.24, 0.25, 0.28), Color(0.20, 0.22, 0.26), Color(0.13, 0.28, 0.45)]
	return [Color(0.26, 0.25, 0.25), Color(0.24, 0.20, 0.20), Color(0.35, 0.10, 0.10)]

func _prop(name_: String) -> Node3D:
	var n := Node3D.new()
	_world.add_child(n)
	var steel := Color(0.55, 0.57, 0.62)
	var black := Color(0.05, 0.05, 0.06)
	match name_:
		"bag":
			_cyl(n, 0.02, 0.7, Vector3(0, -0.35, 0), steel)
			_cyl(n, 0.19, 1.45, Vector3(0, -1.40, 0), Color(0.45, 0.07, 0.07))
		"mitt_l", "mitt_r":
			_cyl(n, 0.11, 0.05, Vector3(0, 0, 0.05), Color(0.8, 0.65, 0.1)).rotation.x = PI / 2.0
		"thai_l", "thai_r":
			_box(n, Vector3(0.24, 0.15, 0.09), Vector3(0, 0, 0.04), Color(0.75, 0.15, 0.1))
		"barbell":
			_cyl(n, 0.018, 1.7, Vector3.ZERO, steel).rotation.z = PI / 2.0
			for x in [-0.72, 0.72]:
				_cyl(n, 0.22, 0.09, Vector3(x, 0, 0), black).rotation.z = PI / 2.0
		"pullbar":
			_cyl(n, 0.022, 1.3, Vector3.ZERO, steel).rotation.z = PI / 2.0
			for x in [-0.65, 0.65]:
				_cyl(n, 0.035, 2.2, Vector3(x, -1.08, 0), black)
		"treadmill":
			_box(n, Vector3(0.75, 0.14, 1.7), Vector3(0, 0.07, 0), black)
			for x in [-0.4, 0.4]:
				_box(n, Vector3(0.05, 1.0, 0.05), Vector3(x, 0.55, -0.8), steel)
			_box(n, Vector3(0.85, 0.18, 0.08), Vector3(0, 1.08, -0.82), black)
		"rope":
			# Cung dây quay quanh trục ngang qua hai tay.
			var prev := Vector3(-0.42, 0, 0)
			for i in range(1, 17):
				var x := -0.42 + 0.84 * i / 16.0
				var next := Vector3(x, -1.02 * sqrt(maxf(0.0, 1.0 - pow(x / 0.42, 2))), 0)
				var seg := _cyl(n, 0.008, prev.distance_to(next), (prev + next) * 0.5, black)
				seg.quaternion = Quaternion(Vector3.UP, (next - prev).normalized())
				prev = next
		"cones":
			for p in [Vector3(-1.5, 0, 0.35), Vector3(1.5, 0, 0.35), Vector3(0, 0, -0.8)]:
				var c := _cyl(n, 0.11, 0.25, p + Vector3(0, 0.125, 0), Color(0.95, 0.45, 0.05))
				(c.mesh as CylinderMesh).top_radius = 0.02
		"bench":
			_box(n, Vector3(1.1, 0.08, 0.36), Vector3(0, 0.46, 0), Color(0.35, 0.2, 0.1))
			for x in [-0.45, 0.45]:
				_box(n, Vector3(0.08, 0.44, 0.3), Vector3(x, 0.22, 0), black)
		"board":
			_box(n, Vector3(1.7, 1.0, 0.05), Vector3(0, 1.4, 0), Color(0.88, 0.9, 0.9))
			# Sơ đồ: vị trí hai võ sĩ và hướng di chuyển.
			for mark in [[-0.4, 1.55, Color(0.8, 0.1, 0.1)], [0.35, 1.45, Color(0.1, 0.25, 0.8)], [-0.15, 1.15, Color(0.8, 0.1, 0.1)]]:
				_cyl(n, 0.07, 0.02, Vector3(mark[0], mark[1], 0.04), mark[2]).rotation.x = PI / 2.0
			for i in 6:
				_box(n, Vector3(0.07, 0.022, 0.01), Vector3(-0.32 + i * 0.11, 1.53 - i * 0.015, 0.035), black)
		"scale":
			_box(n, Vector3(0.7, ActivityLibrary.SCALE_TOP - 0.005, 0.6), Vector3(0, (ActivityLibrary.SCALE_TOP - 0.005) * 0.5, 0), steel)
			_box(n, Vector3(0.06, 1.5, 0.06), Vector3(0.55, 0.75, -0.2), steel)
			_box(n, Vector3(0.34, 0.2, 0.05), Vector3(0.55, 1.55, -0.2), black)
		"bottle":
			_cyl(n, 0.035, 0.2, Vector3.ZERO, Color(0.3, 0.6, 0.95))
	return n

func _box(parent: Node, size_: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size_
	return _mesh(parent, m, pos, c)

func _cyl(parent: Node, r: float, h: float, pos: Vector3, c: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 20
	return _mesh(parent, m, pos, c)

func _mesh(parent: Node, mesh: Mesh, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.75
	mi.material_override = mat
	parent.add_child(mi)
	return mi
