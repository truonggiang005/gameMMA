extends SceneTree
## Chụp ảnh các hoạt động: xvfb-run godot -s res://tools/shots.gd -- thư_mục id[@giây] ...
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage := ActivityStage.new()
	root.add_child(stage)
	stage.size = Vector2(480, 320)
	var data := FighterData.new()
	for spec in args.slice(1):
		var parts: PackedStringArray = spec.split("@")
		stage.play(parts[0], data)
		stage.set_process(false)
		stage.time = float(parts[1]) if parts.size() > 1 else 1.0
		stage._snap_camera = true
		stage.advance(0.0)
		for i in 3:
			await process_frame
		stage._view.get_texture().get_image().save_png("%s/%s.png" % [args[0], spec.replace("@", "_")])
	quit()
