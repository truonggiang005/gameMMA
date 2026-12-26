extends SceneTree
## Chụp chuỗi di chuyển trong trận thật (không AI):
## xvfb-run godot --rendering-driver opengl3 -s res://tools/movement_shots.gd -- thư_mục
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
	for spec in [["idle", Vector2.ZERO], ["tien", Vector2(0, 1)], ["lui", Vector2(0, -1)], ["trai", Vector2(-1, 0)], ["phai", Vector2(1, 0)]]:
		fm.reset_positions()
		if spec[0] == "tien":
			fm.red.position.z = 2.6
		scene.animator._snap(scene.animator.actors[fm.red])
		for i in 30:
			fm.red.move_input = Vector2.ZERO
			fm.tick(STEP)
			scene.animator.advance(STEP)
		for shot in 4:
			for i in (13 if spec[0] == "idle" else 5):
				fm.red.move_input = spec[1]
				fm.tick(STEP)
				scene.animator.advance(STEP)
			# Camera ngang, nhìn chéo võ sĩ đỏ để thấy chân.
			var at: Vector3 = fm.red.position
			cam.position = at + Vector3(2.5, 1.2, -0.9)
			cam.look_at(at + Vector3(0, 0.85, -0.15))
			for i in 2:
				await process_frame
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [dir, spec[0], shot])
	quit()
