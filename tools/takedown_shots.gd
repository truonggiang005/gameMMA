extends SceneTree
## Ghi khung hình Takedown trong trận thật (không AI):
## xvfb-run godot --rendering-driver opengl3 -s res://tools/takedown_shots.gd -- thư_mục
## Mỗi tình huống một thư mục con, 20 khung/giây, ghép được thành video bằng ffmpeg.
const STEP := 1.0 / 60.0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var scene = load("res://scenes/main/main.tscn").instantiate()
	scene.save_path = ""
	root.add_child(scene)
	scene.start_fight("Thường")
	scene.set_physics_process(false)
	scene.hud.visible = false
	var fm: FightManager = scene.fight
	var cam: Camera3D = scene.camera
	var me: Fighter = fm.red
	var foe: Fighter = fm.blue
	var anim: CombatAnimator = scene.animator
	# [tên, kiểu, chống?, từ clinch?, giây]
	for spec in [["double", "double", false, false, 2.4], ["single", "single", false, false, 2.4],
			["bodylock", "", false, true, 2.4], ["sprawl_double", "double", true, false, 2.6],
			["sprawl_single", "single", true, false, 2.6], ["bodylock_chan", "", true, true, 2.0]]:
		fm.grapple.release("")
		fm.grapple._cool.clear()
		fm.reset_positions()
		me.position = Vector3(0, 0, 0.6)
		foe.position = Vector3(0, 0, -0.6)
		for f: Fighter in [me, foe]:
			f.stamina = 100.0
			f.head_hp = 100.0
			f.body_hp = 100.0
			f.pose = {}
			f._enter(Fighter.State.IDLE)
			anim._snap(anim.actors[f])
		anim._sig = "stand"
		anim._info = {}
		anim.takedown.forced = spec[1]
		_step(scene, 30)
		if spec[3]:
			fm.grapple.press_grab(me)
			_step(scene, 80)
		fm.grapple.press_takedown(me)
		DirAccess.make_dir_recursive_absolute("%s/%s" % [dir, spec[0]])
		var blocked: bool = not spec[2]
		for i in int(spec[4] * 60.0):
			if not blocked and not fm.grapple.action.is_empty():
				var w := fm.grapple.window()
				if fm.grapple.action.t >= (w.x + w.y) * 0.5:
					fm.grapple.press_defend(foe)
					blocked = true
			_step(scene, 1)
			if i % 3 == 0:
				var mid: Vector3 = (me.position + foe.position) * 0.5
				cam.position = mid + Vector3(2.7, 1.45, 0.5)
				cam.look_at(mid + Vector3(0, 0.75, -0.1))
				await process_frame
				root.get_texture().get_image().save_png("%s/%s/%03d.png" % [dir, spec[0], i / 3])
	quit()

func _step(scene: Node, n: int) -> void:
	for i in n:
		scene.fight.tick(STEP)
		scene.animator.advance(STEP)
