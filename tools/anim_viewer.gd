extends Node
## Công cụ xem thử chuyển động (không phải một phần của trận đấu).
## Mở res://tools/anim_viewer.tscn rồi nhấn F6.  ←/→ đổi mục, Space xem lại, S chạy chậm, C đổi góc.
## Chụp ảnh hàng loạt: godot res://tools/anim_viewer.tscn -- --capture <thư mục> [chuỗi lọc]

const STEP := 1.0 / 60.0

var game: Node3D
var list: Array = []
var index := 0
var clock := 0.0
var slow := false
var side_view := 0
var _events: Array = []
var _label: Label
var _manual := true

func _ready() -> void:
	_build_list()
	game = load("res://scenes/main/main.tscn").instantiate()
	add_child(game)
	game.set_physics_process(false)
	game.set_process_unhandled_input(false)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(20, 150)
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "--capture":
		_manual = false
		_capture(args[1], args[2] if args.size() > 2 else "")
	else:
		play(0)

# ---------- Kịch bản ----------

## dist: khoảng cách ban đầu; dur: độ dài; shots: thời điểm chụp; events: [[giây, lệnh]].
func _add(key: String, title: String, dist: float, dur: float, shots: Array, events: Array) -> void:
	list.append({"key": key, "title": title, "dist": dist, "dur": dur, "shots": shots, "events": events})

func _build_list() -> void:
	_add("move", "Di chuyển: tiến, lùi, ngang", 2.6, 3.2, [0.25, 0.45, 0.65, 1.2, 1.9, 2.6], [
		[0.1, func(f): f.red.move_input = Vector2(0, 1)], [0.9, func(f): f.red.move_input = Vector2(0, -1)],
		[1.6, func(f): f.red.move_input = Vector2(1, 0)], [2.4, func(f): f.red.move_input = Vector2(-1, 0)]])
	for spec in [["jab", "Jab", 1.0], ["cross", "Cross", 1.05], ["hook", "Left Hook", 0.9], ["low_kick", "Low Kick", 1.05], ["body_kick", "Middle Kick / Roundhouse", 1.1], ["head_kick", "High Kick", 1.1]]:
		var id: String = spec[0]
		var m: MoveData = MoveData.library()[id]
		var hit := m.startup
		_add(id, spec[1], spec[2], hit + m.active + m.recovery + 0.3, [0.02, hit * 0.45, hit * 0.8, hit + 0.04, hit + m.active + m.recovery * 0.5, hit + m.active + m.recovery + 0.2],
			[[0.02, func(f): f.red.attack(id)]])
	for spec in [["right_hook", "Right Hook (chưa có trong engine)", 0.9], ["uppercut", "Uppercut (chưa có trong engine)", 0.85], ["front_kick", "Front Kick (chưa có trong engine)", 1.1]]:
		var id: String = spec[0]
		var tm: Array = Strikes.DEMO_TIMING[id]
		_add(id, spec[1], spec[2], tm[0] + tm[1] + tm[2] + 0.3, [0.02, tm[0] * 0.45, tm[0] * 0.8, tm[0] + 0.04, tm[0] + tm[1] + tm[2] * 0.5, tm[0] + tm[1] + tm[2] + 0.2],
			[[0.02, func(f): game.animator.actors[f.red].demo = {"style": id, "t": 0.0, "timing": tm}]])
	_add("guard_high", "High Guard đỡ đòn / Parry", 1.0, 1.2, [0.2, 0.36, 0.45, 0.6], [
		[0.02, func(f): f.blue.want_block = true], [0.2, func(f): f.red.attack("cross")]])
	_add("guard_low", "Low Guard đỡ đá sườn", 1.1, 1.2, [0.2, 0.5, 0.6, 0.75], [
		[0.02, func(f): f.blue.want_block = true], [0.2, func(f): f.red.attack("body_kick")]])
	for spec in [["slip_l", "Slip Left", -1.0, "jab"], ["slip_r", "Slip Right", 1.0, "jab"], ["dodge_back", "Né ngả sau (đá đầu)", 1.0, "head_kick"]]:
		var side: float = spec[2]
		var id: String = spec[3]
		var wait: float = 0.3 if id == "head_kick" else 0.02
		_add(spec[0], spec[1], 1.1, 1.2, [wait, wait + 0.12, wait + 0.19, wait + 0.3], [
			[0.02, func(f): f.red.attack(id)], [wait + 0.01, func(f): f.blue.dodge(side)]])
	_add("knockdown", "Knockdown rồi đứng dậy", 1.1, 5.2, [0.65, 0.85, 1.6, 3.7, 4.1, 4.5], [
		[0.02, func(f):
			f.blue.stun = 60.0
			f.red.attack("head_kick")]])
	_add("clinch", "Clinch: pummel, chỏ, gối, tách ra", 1.0, 5.0, [0.3, 0.75, 1.5, 2.29, 3.09, 4.45], [
		[0.02, func(f): f.grapple.press_grab(f.red)], [2.2, func(f): f.grapple.press_punch(f.red)],
		[3.0, func(f): f.grapple.press_kick(f.red)], [3.9, func(f): f.grapple.press_grab(f.red)]])
	_add("td_double", "Double Leg Takedown", 1.5, 2.3, [0.25, 0.6, 0.85, 1.05, 1.3, 1.9], [
		[0.02, func(f): f.grapple.press_takedown(f.red)]])
	_add("td_single", "Single Leg Takedown", 1.5, 2.3, [0.25, 0.6, 0.85, 1.05, 1.3, 1.9], [
		[0.0, func(_f): game.animator.takedown.forced = "single"],
		[0.02, func(f): f.grapple.press_takedown(f.red)]])
	_add("sprawl", "Sprawl (chống vật)", 1.5, 1.8, [0.3, 0.45, 0.65, 0.8, 1.0, 1.5], [
		[0.02, func(f): f.grapple.press_takedown(f.red)],
		[0.42, func(f): f.grapple.press_defend(f.blue)]])
	_add("td_clinch", "Body Lock từ Clinch rồi xuống sàn", 1.0, 3.6, [1.35, 1.9, 2.3, 2.5, 2.75, 3.3], [
		[0.02, func(f): f.grapple.press_grab(f.red)], [1.45, func(f): f.grapple.press_takedown(f.red)]])
	for pos in 5:
		var p: int = pos
		var names: Array = ["Guard", "Half Guard", "Side Control", "Mount", "Back Control"]
		_add("pos%d" % pos, names[pos] + ": đánh và che đầu", 1.2, 4.0, [0.9, 1.63, 1.72, 2.63, 2.72, 3.4], [
			[0.02, func(f): _ground(f, p)], [1.5, func(f): f.grapple.press_punch(f.red)],
			[2.5, func(f):
				f.blue.want_block = true
				f.grapple.press_punch(f.red)]])
	_add("passes", "Chuyển vị trí: Guard → Back", 1.2, 8.6, [0.9, 1.5, 3.4, 5.4, 6.9, 7.6], [
		[0.02, func(f): _ground(f, 0)], [0.3, func(f): f.grapple.press_takedown(f.red)],
		[2.3, func(f): f.grapple.press_takedown(f.red)], [4.3, func(f): f.grapple.press_takedown(f.red)],
		[6.3, func(f): f.grapple.press_takedown(f.red)]])
	_add("sweeps", "Thoát thế: Bridge, Shrimp, Reversal", 1.2, 8.8, [1.0, 1.55, 3.0, 5.0, 7.0, 8.4], [
		[0.02, func(f): _ground(f, 3)], [0.3, func(f): f.grapple.press_takedown(f.blue)],
		[2.3, func(f): f.grapple.press_takedown(f.blue)], [4.3, func(f): f.grapple.press_takedown(f.blue)],
		[6.3, func(f): f.grapple.press_takedown(f.blue)]])
	_add("standup", "Đứng dậy kỹ thuật", 1.2, 3.2, [0.3, 1.0, 1.3, 1.5, 1.8, 2.8], [
		[0.02, func(f): _ground(f, 0)], [0.3, func(f): f.grapple.press_grab(f.blue)]])
	for spec in [["sub_kimura", "Kimura", 1, ""], ["sub_armtri", "Arm Triangle", 2, ""], ["sub_armbar", "Armbar", 3, ""], ["sub_rnc", "Rear Naked Choke", 4, ""],
			["sub_triangle", "Triangle (người dưới)", 0, ""], ["sub_guillotine", "Guillotine (chưa có trong engine)", 0, "Guillotine"], ["sub_americana", "Americana (chưa có trong engine)", 1, "Americana"]]:
		var p: int = spec[2]
		var demo: String = spec[3]
		var from_bottom: bool = spec[0] in ["sub_triangle", "sub_guillotine"]
		_add(spec[0], spec[1], 1.2, 3.6, [0.55, 1.1, 1.8, 2.4, 3.0, 3.4], [
			[0.02, func(f):
				_ground(f, p)
				game.animator.demo_sub = demo],
			[0.3, func(f): f.grapple.press_kick(f.blue if from_bottom else f.red)],
			[1.6, func(f): f.grapple.press_kick(f.blue if from_bottom else f.red)],
			[2.2, func(f): f.grapple.press_kick(f.blue if from_bottom else f.red)],
			[2.6, func(f): f.grapple.gauge = minf(90.0, f.grapple.gauge + 25.0)]])
	_add("escape", "Thoát đòn khoá", 1.2, 3.0, [0.9, 1.4, 1.6, 1.8, 2.0, 2.8], [
		[0.02, func(f): _ground(f, 3)], [0.3, func(f): f.grapple.press_kick(f.red)], [1.5, func(f): f.grapple.gauge = 0.0]])
	_add("tapout", "Xin thua (tap out)", 1.2, 4.6, [1.3, 1.75, 1.9, 2.06, 3.4, 4.4], [
		[0.02, func(f): _ground(f, 4)], [0.3, func(f): f.grapple.press_kick(f.red)], [1.6, func(f): f.grapple.gauge = 110.0]])
	_add("tko_ground", "TKO do đấm dưới sàn", 1.2, 3.4, [1.45, 1.66, 1.9, 2.2, 2.7, 3.3], [
		[0.02, func(f):
			_ground(f, 3)
			f.blue.head_hp = 0.5], [1.5, func(f): f.grapple.press_punch(f.red)]])

## Đặt thẳng xuống sàn ở một vị trí (chỉ công cụ này làm vậy).
func _ground(f: FightManager, pos: int) -> void:
	var g := f.grapple
	g._takedown(f.red)
	g.pos = pos as Grappling.Pos
	g._apply_poses()

# ---------- Phát ----------

func play(i: int) -> void:
	index = posmod(i, list.size())
	var s: Dictionary = list[index]
	seed(1)
	game.start_fight("Thường", "BJJ")
	game.animator.demo_sub = ""
	var f: FightManager = game.fight
	f.red.position = Vector3(0, 0, s.dist * 0.5)
	f.blue.position = Vector3(0, 0, -s.dist * 0.5)
	for fighter in [f.red, f.blue]:
		game.animator._snap(game.animator.actors[fighter])
	game.animator._sig = "stand"
	game.animator.advance(0.0)
	game._update_camera(1.0)
	game.hud.announce("", 0.0)
	_events = s.events.duplicate()
	clock = 0.0
	_label.text = "%d/%d  %s" % [index + 1, list.size(), s.title]

func step() -> void:
	var f: FightManager = game.fight
	while not _events.is_empty() and clock >= _events[0][0]:
		var e: Array = _events.pop_front()
		e[1].call(f)
	f.red.stamina = f.red.max_stamina()
	f.blue.stamina = f.blue.max_stamina()
	f.grapple.idle_time = 0.0
	f.tick(STEP)
	game.animator.advance(STEP)
	game.hud.update_fight(f, STEP)
	game._update_camera(STEP * 6.0)
	if side_view > 0:
		var mid: Vector3 = (game.animator.actors[f.red].out.hip + game.animator.actors[f.blue].out.hip) * 0.5
		var dir := Vector3.RIGHT if side_view == 1 else Vector3.LEFT
		game.camera.position = Vector3(mid.x, 1.3, mid.z) + dir * 2.9
		game.camera.look_at(Vector3(mid.x, 0.75, mid.z))
	clock += STEP

func _physics_process(_delta: float) -> void:
	if not _manual or not game.fight:
		return
	if slow and Engine.get_physics_frames() % 4 != 0:
		return
	step()
	if clock > list[index].dur + 0.6:
		play(index)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_RIGHT: play(index + 1)
		KEY_LEFT: play(index - 1)
		KEY_SPACE: play(index)
		KEY_S: slow = not slow
		KEY_C: side_view = (side_view + 1) % 3
		KEY_ESCAPE: get_tree().quit()

# ---------- Chụp ----------

func _capture(dir: String, filter: String) -> void:
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(dir)
	var args := OS.get_cmdline_user_args()
	side_view = int(args[3]) if args.size() > 3 else 0
	var keys := filter.split(",", false)
	for i in list.size():
		var s: Dictionary = list[i]
		if not keys.is_empty() and s.key not in keys:
			continue
		play(i)
		var n := 0
		for t in s.shots:
			while clock < t:
				step()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [dir, s.key, n])
			n += 1
		print("chụp ", s.key)
	get_tree().quit()
