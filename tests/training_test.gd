extends SceneTree
## Chạy: godot --headless -s res://tests/training_test.gd
## Chạy có cửa sổ và thêm "-- shots" để chụp màn hình vào user://.

const I := TrainingConfig.Intensity
const PATH := "user://training_test_save.json"

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _values(d: FighterData) -> Dictionary:
	var v := {}
	for id in FighterData.attribute_ids():
		v[id] = d.get_attribute(id)
	return v

func _changed(before: Dictionary, d: FighterData) -> Array:
	return before.keys().filter(func(id): return d.get_attribute(id) != before[id])

func _find(node: Node, text: String) -> bool:
	if (node is Label or node is Button) and text in node.text:
		return true
	return node.get_children().any(func(c): return _find(c, text))

func _press(node: Node, text: String) -> bool:
	if node is Button and node.text == text:
		node.pressed.emit()
		return true
	return node.get_children().any(func(c): return _press(c, text))

func _clean() -> void:
	for suffix in ["", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)

func _run() -> void:
	_clean()
	_basics()
	_every_exercise()
	_limits()
	_injuries()
	_rest()
	_balance()
	_save_load()
	await _ui()
	_clean()
	print("Số lỗi: %d" % failed)
	quit(1 if failed else 0)

func _basics() -> void:
	var d := FighterData.new()
	var t := d.training
	_check(t.day == 1.0 and t.history.is_empty() and t.progress().sessions == 0, "khởi tạo")
	var covered := []
	for disc in TrainingConfig.DISCIPLINE_NAMES:
		covered.append_array(TrainingConfig.exercise_ids(disc))
	_check(covered.size() == 24 and TrainingConfig.DISCIPLINE_NAMES.keys().map(func(x): return TrainingConfig.exercise_ids(x).size()) == [7, 7, 6, 4], "4 bộ môn, 7 + 7 + 6 + 4 bài")
	var ids := FighterData.attribute_ids()
	_check(TrainingConfig.EXERCISES.keys().all(func(e): return TrainingConfig.exercise(e).attributes.keys().all(func(a): return a in ids)), "không bài nào trỏ tới chỉ số lạ")
	_check(t.check("khong_co", I.LIGHT, 60).reason != "" and t.check("boxing", 9, 60).reason != "" and t.check("boxing", I.LIGHT, 45).reason != "", "từ chối buổi tập sai")
	_check(t.energy_cost("boxing", I.LIGHT, 60) < t.energy_cost("boxing", I.MEDIUM, 60) and t.energy_cost("boxing", I.MEDIUM, 60) < t.energy_cost("boxing", I.HIGH, 60) and t.fatigue_gain("boxing", I.LIGHT, 60) < t.fatigue_gain("boxing", I.HIGH, 60) and t.expected_gain("boxing", I.LIGHT, 60).accuracy < t.expected_gain("boxing", I.HIGH, 60).accuracy, "cường độ cao: lợi nhiều hơn, tốn nhiều hơn")
	var low := FighterData.new()
	var high := FighterData.new()
	high.set_attribute("accuracy", 90)
	var a: float = low.training.expected_gain("boxing", I.MEDIUM, 60).accuracy
	var b: float = high.training.expected_gain("boxing", I.MEDIUM, 60).accuracy
	_check(b < a * 0.15 and b > 0.0, "chỉ số cao khó tăng hơn (%.3f so với %.3f)" % [b, a])

func _every_exercise() -> void:
	var right_attrs := true
	var right_cost := true
	var right_weight := true
	for id in TrainingConfig.EXERCISES:
		var d := FighterData.new()
		var before := _values(d)
		var spec := TrainingConfig.exercise(id)
		var energy := d.training.energy_cost(id, I.MEDIUM, 60)
		var fatigue := d.training.fatigue_gain(id, I.MEDIUM, 60)
		var r := d.training.perform(id, I.MEDIUM, 60)
		var changed := _changed(before, d)
		var expected: Array = spec.attributes.keys()
		changed.sort()
		expected.sort()
		if not r.ok or changed != expected or changed.any(func(a): return d.get_attribute(a) - before[a] <= 0.0 or d.get_attribute(a) - before[a] > 0.7):
			right_attrs = false
			print("     sai: ", id, " ", changed, " ", expected)
		right_cost = right_cost and is_equal_approx(d.body_condition.get_energy(), 100.0 - energy) and is_equal_approx(d.body_condition.get_fatigue(), fatigue)
		right_weight = right_weight and is_equal_approx(d.profile.current_weight, 70.0 - spec.sweat)
	_check(right_attrs, "cả 24 bài: chỉ tăng đúng chỉ số liên quan (kể cả chỉ số đi theo), mức tăng <= 0,7")
	_check(right_cost, "cả 24 bài: năng lượng giảm và mệt mỏi tăng đúng công thức")
	_check(right_weight, "cân nặng giảm đúng theo bài")
	var d := FighterData.new()
	d.training.perform("boxing", I.MEDIUM, 60)
	_check(d.accuracy > 50.0 and d.power == 50.0, "ghi thẳng vào bộ chỉ số sẵn có (engine đọc cùng ô)")

func _limits() -> void:
	var d := FighterData.new()
	d.set_attributes({"accuracy": 99.99, "combination": 100})
	d.training.perform("boxing", I.HIGH, 90)
	_check(d.get_attribute("accuracy") <= 100.0 and d.get_attribute("combination") == 100.0 and not d.training.history[0].gains.has("combination"), "không vượt 100")
	d = FighterData.new()
	d.training.perform("focus", I.LIGHT, 30)
	var first := d.training.repeat_factor("focus")
	d.training.perform("focus", I.LIGHT, 30)
	_check(first < 1.0 and d.training.repeat_factor("focus") < first, "lặp một bài thì hiệu quả giảm")
	var third := d.training.perform("composure", I.LIGHT, 30)
	_check(not third.ok and "2 buổi" in third.reason and d.training.history.size() == 2, "tối đa 2 buổi mỗi ngày")
	d = FighterData.new()
	d.body_condition.set_energy(5)
	var before := _values(d)
	_check(not d.training.perform("boxing", I.MEDIUM, 60).ok and _changed(before, d).is_empty() and d.body_condition.get_energy() == 5.0, "thiếu năng lượng: không tập, không đổi gì")
	d.body_condition.set_energy(100)
	d.body_condition.set_fatigue(95)
	_check(not d.training.perform("focus", I.LIGHT, 30).ok, "quá mệt: không tập")
	d.body_condition.set_fatigue(65)
	var r := d.training.perform("cardio", I.HIGH, 60)
	_check(r.ok and r.warnings.any(func(w): return "quá tải" in w) and d.body_condition.get_strain() > 0.0 and d.body_condition.recovery_multiplier() < 1.0, "quá tải: cảnh báo và hồi phục chậm lại")

func _injuries() -> void:
	var d := FighterData.new()
	var t := d.training
	var c := d.body_condition
	var hand := c.add_injury("Bong gân tay", FighterInjury.Type.SPRAIN, FighterInjury.Severity.MODERATE, FighterInjury.Area.HAND)
	_check(t.check("boxing", I.LIGHT, 30).reason != "" and t.check("hand_strikes", I.LIGHT, 30).reason != "" and t.check("leg_strikes", I.HIGH, 60).reason == "" and t.check("focus", I.HIGH, 60).reason == "", "vừa ở bàn tay: cấm bài dùng tay, bài khác vẫn tập")
	c.remove_injury(hand.injury_id)
	var knee := c.add_injury("Đau gối", FighterInjury.Type.STRAIN, FighterInjury.Severity.MINOR, FighterInjury.Area.KNEE)
	_check(t.check("leg_strikes", I.LIGHT, 30).reason == "" and not t.check("leg_strikes", I.LIGHT, 30).notes.is_empty() and t.check("leg_strikes", I.MEDIUM, 30).reason != "", "nhẹ ở gối: bài chân chỉ tập Nhẹ")
	c.remove_injury(knee.injury_id)
	var rib := c.add_injury("Gãy sườn", FighterInjury.Type.FRACTURE, FighterInjury.Severity.SEVERE, FighterInjury.Area.RIB)
	_check(t.check("hand_strikes", I.HIGH, 30).reason != "" and t.check("hand_strikes", I.MEDIUM, 30).reason == "" and t.check("boxing", I.LIGHT, 30).reason != "", "chấn thương nặng: cấm cường độ Cao mọi nơi")
	c.remove_injury(rib.injury_id)
	c.add_injury("Chấn động não", FighterInjury.Type.CONCUSSION, FighterInjury.Severity.MINOR, FighterInjury.Area.HEAD)
	_check(t.check("boxing", I.LIGHT, 30).reason != "" and t.check("defense", I.LIGHT, 30).reason != "" and t.check("tactics", I.MEDIUM, 30).reason != "" and t.check("tactics", I.LIGHT, 30).reason == "", "chấn động não: cấm bài vùng đầu, tinh thần chỉ tập Nhẹ")
	var healthy := FighterData.new()
	for i in 200:
		healthy.training.perform("wrestling", I.HIGH, 90)
		healthy.training.rest()
	_check(healthy.body_condition.get_injuries().is_empty(), "tập không tự sinh chấn thương")

func _rest() -> void:
	var d := FighterData.new()
	var c := d.body_condition
	d.training.perform("cardio", I.HIGH, 60)
	d.training.perform("wrestling", I.MEDIUM, 30)
	var injury := c.add_injury("Bầm vai", FighterInjury.Type.BRUISE, FighterInjury.Severity.MINOR, FighterInjury.Area.SHOULDER)
	var before := _values(d)
	var energy := c.get_energy()
	var fatigue := c.get_fatigue()
	var weight := d.profile.current_weight
	d.training.rest()
	_check(d.training.day == 2.0 and d.training.sessions_today() == 0 and c.get_energy() > energy and c.get_fatigue() < fatigue and injury.remaining_recovery_time < 7.0, "nghỉ: sang ngày mới, hồi phục, chấn thương tiến triển")
	_check(_changed(before, d).is_empty(), "nghỉ không tăng chỉ số")
	_check(is_equal_approx(d.profile.current_weight, weight + 1.0), "bù nước, tối đa 1 kg mỗi ngày")
	c.rest(1.0)
	_check(is_equal_approx(d.profile.current_weight, 70.0) and d.training.water_debt < 0.001, "bù đủ, không lố")
	_check(d.training.day == 3.0, "nút nghỉ ở màn hình khác cũng tính ngày")
	_check(d.training.use_quick_recovery("energy") and not d.training.use_quick_recovery("energy"), "hồi phục nhanh 1 lần mỗi ngày")
	c.rest(1.0)
	_check(d.training.use_quick_recovery("energy"), "sang ngày mới dùng lại được")

## Lặp một bài 2 buổi mỗi ngày trong 100 ngày, nghỉ mỗi đêm.
func _balance() -> void:
	for level in [I.MEDIUM, I.HIGH]:
		var d := FighterData.new()
		d.training.rng.seed = 7
		var at_30 := 0.0
		for day in 100:
			for i in 2:
				d.training.perform("boxing", level, 60)
			d.training.rest()
			if day == 29:
				at_30 = d.accuracy
		print("     %s: độ chính xác 50 -> %.1f (30 ngày) -> %.1f (100 ngày), tổng thể %.1f, %d buổi" % [TrainingConfig.INTENSITY_NAMES[level], at_30, d.accuracy, FighterRatings.overall(d), d.training.history.size()])
		_check(at_30 < 62.0 and d.accuracy < 75.0 and FighterRatings.overall(d) < 55.0, "không tăng quá nhanh khi lặp một bài (%s)" % TrainingConfig.INTENSITY_NAMES[level])

func _save_load() -> void:
	var d := FighterData.make("Lưu", 55, 55, 55, 50, 55, 55)
	d.wrestling = 58
	d.profile.age = 31
	d.profile.weight_class = FighterProfile.WeightClass.FEATHERWEIGHT
	d.body_weight.set_target(66.0)
	d.body_weight.cut_day(FighterWeight.Method.NORMAL)
	d.body_condition.add_injury("Rách mí", FighterInjury.Type.CUT, FighterInjury.Severity.MINOR, FighterInjury.Area.FACE)
	d.training.perform("cardio", I.MEDIUM, 60)
	d.training.perform("wrestling", I.MEDIUM, 30)
	d.training.use_quick_recovery("fatigue")
	_check(SaveManager.save_fighter(d, PATH), "lưu")
	var e := FighterData.new()
	_check(SaveManager.load_fighter(e, PATH) == SaveManager.Result.OK, "tải")
	_check(_values(d).keys().all(func(k): return is_equal_approx(e.get_attribute(k), d.get_attribute(k))) and e.power == d.power and e.display_name == "Lưu", "chỉ số giống hệt, kể cả chỉ số đi theo")
	_check(JSON.stringify(e.to_dict(), "", true, true) == JSON.stringify(d.to_dict(), "", true, true), "hồ sơ, thể trạng, chấn thương, cân nặng, lịch sử giống hệt")
	_check(e.training.sessions_today() == 2 and not e.training.check("focus", I.LIGHT, 30).reason.is_empty() and not e.training.use_quick_recovery("fatigue"), "tải lại không xoá được giới hạn trong ngày")
	_check(e.training.progress().sessions == 2 and e.training.progress().minutes == 90 and e.profile.fighter_id == d.profile.fighter_id, "tiến độ tính lại đúng")
	e.training.rest()
	_check(e.body_condition.get_injuries()[0].remaining_recovery_time < 7.0, "sau khi tải vẫn hồi phục bình thường")
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{hỏng")
	f.close()
	var g := FighterData.new()
	_check(SaveManager.load_fighter(g, PATH) == SaveManager.Result.CORRUPT and FileAccess.file_exists(PATH + ".corrupt") and g.get_attribute("cardio") == 50.0, "file hỏng: giữ mặc định, sao lưu file hỏng")
	_clean()

func _ui() -> void:
	var scene = load("res://scenes/main/main.tscn").instantiate()
	scene.save_path = PATH
	root.add_child(scene)
	var s: TrainingScreen = scene.training_screen
	var me: FighterData = scene.player_data
	_check(_press(scene.hud, "Tập luyện") and s.visible and s.data == me, "mở từ menu")
	var used := []
	for g in DrillCatalog.GROUPS:
		_press(s, DrillCatalog.GROUPS[g][0])
		await process_frame
		_check(s.group == g and DrillCatalog.drills(g).all(func(d): return _find(s, d[1])), "chọn chế độ " + DrillCatalog.GROUPS[g][0])
		used.append_array(DrillCatalog.drills(g).map(func(d): return d[2]))
	_check(TrainingConfig.EXERCISES.keys().all(func(id): return id in used) and used.all(func(id): return TrainingConfig.EXERCISES.has(id)), "cả 24 bài cũ đều có hoạt ảnh")
	_press(s, "Boxing")
	await process_frame
	_press(s, "HLV cầm đích")
	await process_frame
	_press(s, "Cao")
	_press(s, "30 phút")
	await process_frame
	_check(s.intensity == I.HIGH and s.minutes == 30 and s.exercise_id == "boxing" and s.stage.activity == "mitts" and _find(s, "Dự kiến: HLV cầm đích".to_upper()) and _find(s, "Độ chính xác: 55.0"), "thiết lập, xem trước và hoạt ảnh đúng bài")
	_press(s, "Bắt đầu buổi tập")
	await process_frame
	_check(me.training.history.size() == 1 and s.playing > 0.0 and not _find(s, "Kết quả buổi tập".to_upper()), "dữ liệu cập nhật ngay, đang chiếu buổi tập")
	_press(s, "Bỏ qua hoạt ảnh")
	await process_frame
	await process_frame
	_check(_find(s, "Kết quả buổi tập".to_upper()) and _find(s, "Độ chính xác: +"), "xong thì hiện kết quả và chỉ số thay đổi")
	_check(_find(s.tabs, "Ngày 1 (") and _find(s, "Tổng số buổi tập: 1"), "lịch sử và tiến độ cập nhật")
	me.body_condition.add_injury("Bong gân tay", FighterInjury.Type.SPRAIN, FighterInjury.Severity.MODERATE, FighterInjury.Area.HAND)
	await process_frame
	await process_frame
	_check(s.start_button.disabled and _find(s, "Cấm tập") and _find(s, "Bong gân tay"), "chấn thương khoá nút tập")
	if "shots" in OS.get_cmdline_user_args():
		for i in 3:
			s.tabs.current_tab = i
			for f in 4:
				await process_frame
			root.get_texture().get_image().save_png("user://train%d.png" % i)
	var fits := true
	for i in 3:
		s.tabs.current_tab = i
		await process_frame
		await process_frame
		fits = fits and s._pages[i].get_combined_minimum_size().x <= s._pages[i].get_parent().size.x
	_check(fits, "không tràn ngang ở 1280x720")
	var energy := me.body_condition.get_energy()
	_press(s, "Nghỉ ngơi (1 ngày)")
	await process_frame
	await process_frame
	_check(me.training.day == 2.0 and me.body_condition.get_energy() > energy and _find(s, "Ngày 2"), "nút nghỉ ngơi")
	scene.screen.open(me)
	_check(_find(scene.screen, "%.0f" % me.body_condition.get_energy()) and _find(scene.screen, "Cân nặng: %.1f kg" % me.profile.current_weight), "hồ sơ / thể trạng / cân nặng phản ánh dữ liệu mới")
	me.body_condition.set_fatigue(50)
	await process_frame
	_press(scene.screen, "Giảm mệt mỏi")
	await process_frame
	var reduced := me.body_condition.get_fatigue()
	_press(scene.screen, "Giảm mệt mỏi")
	await process_frame
	_check(reduced < 50.0 and me.body_condition.get_fatigue() == reduced and _find(scene.screen, "Hôm nay đã dùng rồi"), "nút hồi phục nhanh chỉ dùng 1 lần mỗi ngày")
	_press(s, "Quay lại")
	_check(not s.visible, "nút quay lại")
	await process_frame
	var expected := JSON.stringify(me.to_dict(), "", true, true)
	scene.free()
	var again = load("res://scenes/main/main.tscn").instantiate()
	again.save_path = PATH
	root.add_child(again)
	_check(JSON.stringify(again.player_data.to_dict(), "", true, true) == expected and again.player_data.training.history.size() == 1, "tự lưu; mở lại game còn nguyên")
	again.start_fight("Dễ", "BJJ")
	_check(again.fight.red.data.accuracy == again.player_data.accuracy and again.player_data.accuracy > 55.0, "trận đấu dùng chỉ số đã tập")
	again.free()
	var plain = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(plain)
	_check(plain.save_path == "" and plain.player_data.training.history.is_empty(), "scene dựng trong test không đụng file lưu thật")
	plain.free()
