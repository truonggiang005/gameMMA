extends SceneTree
## Chụp chuỗi phòng thủ trong trận thật (không AI), mỗi tình huống 5 khung:
## xvfb-run godot --rendering-driver opengl3 -s res://tools/defense_shots.gd -- thư_mục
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
	# [tên, đòn đối thủ, kiểu thủ, khung bắt đầu chụp, cách nhau]
	for spec in [["high_block", "jab", "block", 2, 4], ["block_hook", "hook", "block", 8, 4],
			["body_block", "body_kick", "block", 10, 6], ["parry_jab", "jab", "parry", 3, 3],
			["parry_cross", "cross", "parry", 9, 3], ["slip", "cross", "slip", 5, 4],
			["dodge", "hook", "dodge", 5, 4]]:
		fm.reset_positions()
		me.position = Vector3(0, 0, 0.5)
		foe.position = Vector3(0, 0, -0.5)
		for f: Fighter in [me, foe]:
			f.stamina = 100.0
			f.head_hp = 100.0
			f.body_hp = 100.0
			f.stun = 0.0
			f.want_block = false
			f._enter(Fighter.State.IDLE)
			scene.animator._snap(scene.animator.actors[f])
		me.want_block = spec[2] == "block"
		_step(scene, 30)
		foe.attack(spec[1])
		if spec[2] == "parry":
			me.want_block = true
		elif spec[2] == "slip" or spec[2] == "dodge":
			me.dodge(1.0)
		_step(scene, spec[3])
		for shot in 5:
			var mid: Vector3 = (me.position + foe.position) * 0.5
			cam.position = mid + Vector3(2.0, 1.55, 1.0)
			cam.look_at(mid + Vector3(0, 1.15, 0))
			for i in 2:
				await process_frame
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [dir, spec[0], shot])
			_step(scene, spec[4])
	quit()

func _step(scene: Node, n: int) -> void:
	for i in n:
		scene.fight.tick(STEP)
		scene.animator.advance(STEP)
