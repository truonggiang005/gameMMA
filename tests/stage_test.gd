extends SceneTree
## Hoạt ảnh tập luyện và cảnh cân ký: godot --headless -s res://tests/stage_test.gd
var fails := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, name_: String) -> void:
	print(("OK   " if ok else "FAIL ") + name_)
	fails += 0 if ok else 1

## Dấu vân tay chuyển động: vị trí các khớp của a tại nhiều thời điểm.
func _print_of(id: String) -> Array:
	var out := []
	for i in 40:
		var s := ActivityLibrary.sample(id, i * 0.2)
		var w := RigPose.to_world(s.a[0], s.a[1])
		for k in RigPose.POINTS:
			out.append(w[k])
	return out

func _run() -> void:
	var ids := []
	for g in DrillCatalog.GROUPS:
		ids.append_array(DrillCatalog.drills(g).map(func(d): return d[0]))
	ids.append_array(["scale_check", "weigh_official", "weigh_fail", "faceoff", "light_cardio", "rest", "rehydrate"])
	var bad := []
	var still := []
	var prints := {}
	for id in ids:
		var low := 9.0
		var high := -9.0
		var jump := 0.0
		var prev := {}
		for i in 600:
			var s := ActivityLibrary.sample(id, i / 60.0)
			for who in ["a", "b"]:
				if not s.has(who):
					continue
				var w := RigPose.to_world(s[who][0], s[who][1])
				for k in RigPose.POINTS:
					var p: Vector3 = w[k]
					if not p.is_finite():
						bad.append(id + " NaN")
					low = minf(low, p.y)
					high = maxf(high, p.y)
					if prev.has(who + k):
						jump = maxf(jump, p.distance_to(prev[who + k]))
					prev[who + k] = p
		if low < -0.02 or high > 2.7:
			bad.append("%s ngoài sàn/trần: %.2f..%.2f" % [id, low, high])
		# Đòn đá nhanh nhất đi khoảng 0,3 m mỗi khung; hơn thế là giật.
		if jump > 0.45:
			bad.append("%s giật %.2f m/khung" % [id, jump])
		var print_ := _print_of(id)
		if range(1, 40).all(func(i): return print_.slice(0, 9) == print_.slice(9 * i, 9 * i + 9)):
			still.append(id)
		prints[id] = print_
	_check(bad.is_empty(), "%d hoạt động: không NaN, không xuyên sàn, không giật %s" % [ids.size(), bad])
	_check(still.is_empty(), "hoạt động nào cũng chuyển động %s" % [still])
	var same := []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if prints[ids[i]] == prints[ids[j]]:
				same.append([ids[i], ids[j]])
	_check(same.is_empty(), "không hai hoạt động nào giống hệt nhau %s" % [same])

	var data := FighterData.new()
	var stage := ActivityStage.new()
	root.add_child(stage)
	for id in ids:
		stage.play(id, data)
		stage.advance(0.7)
	_check(stage.actors.size() == 2, "dựng được mọi cảnh với đúng 2 nhân vật dùng chung rig")
	_check(data.body_condition.get_energy() == 100.0 and data.training.history.is_empty(), "trình diễn không đổi dữ liệu")

	var fresh := StageActor.state_of(data)
	data.body_condition.apply_exertion(70, 80)
	data.body_condition.add_injury("Đau gối", FighterInjury.Type.SPRAIN, FighterInjury.Severity.MODERATE, FighterInjury.Area.KNEE)
	var hurt := StageActor.state_of(data)
	var a := ActivityLibrary.guard()
	var b := ActivityLibrary.guard()
	StageActor.apply_state(b, hurt, 0.0)
	_check(fresh.tired == 0.0 and hurt.tired > 0.5 and hurt.leg > 0.0, "thể trạng lấy từ Condition System")
	_check(b.lhand.y < a.lhand.y - 0.05 and b.hip.x < a.hip.x - 0.03 and b.head.y < a.head.y, "mệt hạ tay, đau chân dồn sang chân lành")
	stage.queue_free()
	await process_frame
	print("Số lỗi: %d" % fails)
	quit(1 if fails else 0)
