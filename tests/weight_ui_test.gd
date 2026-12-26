extends SceneTree
## Chạy: godot --headless -s res://tests/weight_ui_test.gd
## Chạy có cửa sổ và thêm "-- shots" để chụp ba trang vào user://.

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _find(node: Node, text: String) -> bool:
	if (node is Label or node is Button) and text in node.text:
		return true
	return node.get_children().any(func(c): return _find(c, text))

func _press(node: Node, text: String) -> bool:
	if node is Button and node.text == text:
		node.pressed.emit()
		return true
	return node.get_children().any(func(c): return _press(c, text))

func _run() -> void:
	var d := FighterData.new()
	var w := d.body_weight
	var c := d.body_condition
	_check(w.current() == 70.0 and w.natural() == 70.0 and not w.has_target() and w.history.is_empty(), "mặc định")
	_check(w.validate().eligible and w.limit() == 70.3, "đủ cân hạng nhẹ")
	_check(not w.set_target(10) and not w.set_target(NAN) and w.cut_day(0) == 0.0, "từ chối mục tiêu sai, chưa có mục tiêu thì không ép")
	d.profile.weight_class = FighterProfile.WeightClass.FEATHERWEIGHT
	_check(not w.validate().eligible and is_equal_approx(w.validate().over_by, 4.2), "vượt giới hạn")
	_check(w.validate({FighterProfile.WeightClass.FEATHERWEIGHT: 71.0}).eligible and not w.validate({}).eligible, "giới hạn riêng của giải đấu")
	w.set_target(65.8)
	var lost := w.cut_day(FighterWeight.Method.NORMAL)
	_check(is_equal_approx(lost, 0.7) and is_equal_approx(d.profile.current_weight, 69.3), "giảm cân ghi vào hồ sơ")
	_check(is_equal_approx(c.get_energy(), 90.0) and is_equal_approx(c.get_fatigue(), 8.0) and is_equal_approx(c.get_strain(), 8.0), "ép cân tác động Condition")
	_check(is_equal_approx(w.progress(), 0.7 / 4.2 * 100.0) and w.history.size() == 1 and is_equal_approx(w.history[0].change, -0.7), "tiến độ và lịch sử")
	_check(c.recovery_multiplier() < 1.0, "căng thẳng làm chậm hồi phục")
	for i in 10:
		w.cut_day(FighterWeight.Method.RUSH)
	_check(is_equal_approx(w.current(), 65.8) and w.target_reached() and w.progress() == 100.0 and w.validate().eligible, "đạt mục tiêu, không giảm lố")
	_check(w.risk() == FighterWeight.Risk.HIGH, "ép gấp: rủi ro cao")
	c.rest(20)
	_check(c.get_strain() == 0.0 and c.recovery_multiplier() == 1.0, "nghỉ thì hết căng thẳng")
	w.gain(1.0)
	w.maintain()
	_check(is_equal_approx(w.current(), 66.8) and w.history[-1].change == 0.0 and w.natural() == 70.0, "tăng, duy trì, cân tự nhiên giữ nguyên")

	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	var s: FighterScreen = scene.screen
	var me: FighterData = scene.player_data
	_check(_press(scene.hud, "Hồ sơ võ sĩ") and s.visible and s.data == me, "mở màn hình từ menu")
	_check(FighterData.attribute_ids().all(func(id): return _find(s, FighterScreen.NAMES[id])), "hiển thị đủ 31 chỉ số")
	_check(_find(s, "Võ sĩ hiện không có chấn thương.") and _find(s, "%.0f" % FighterRatings.overall(me)), "Rating và trạng thái chấn thương thật")
	me.body_condition.apply_exertion(60, 50)
	await process_frame
	_check(_find(s, "Mệt mỏi - Cần giảm cường độ hoạt động"), "giao diện tự cập nhật khi dữ liệu đổi")
	_press(s, "Nghỉ ngơi (1 ngày)")
	await process_frame
	_check(me.body_condition.get_energy() == 82.0 and me.body_condition.get_fatigue() == 29.0, "nút nghỉ ngơi")
	_press(s, "Hồi phục thể lực")
	_press(s, "Giảm mệt mỏi")
	await process_frame
	_check(me.body_condition.get_energy() == 100.0 and me.body_condition.get_fatigue() == 13.25, "nút hồi phục, giảm mệt")
	s._target_box.get_line_edit().text = "67"  # như người chơi gõ
	_press(s, "Đặt mục tiêu")
	await process_frame
	_press(s, "Ép cân 1 ngày")
	await process_frame
	_press(s, "Tăng 0,5 kg")
	await process_frame
	_press(s, "Duy trì")
	await process_frame
	_check(me.body_weight.target() == 67.0 and is_equal_approx(me.profile.current_weight, 70.2) and me.body_weight.history.size() == 3 and _find(s, "Cân nặng: 70.2 kg"), "nút cân nặng đổi dữ liệu, hồ sơ cập nhật")
	me.body_condition.add_injury("Bầm sườn", FighterInjury.Type.BRUISE, FighterInjury.Severity.MODERATE, FighterInjury.Area.RIB)
	await process_frame
	_check(_find(s, "Bầm sườn") and _find(s, "Chấn thương - Đang có"), "hiển thị chấn thương")
	if "shots" in OS.get_cmdline_user_args():
		for i in 3:
			s.tabs.current_tab = i
			for f in 4:
				await process_frame
			root.get_texture().get_image().save_png("user://page%d.png" % i)
	var content_fits := true
	for i in 3:
		s.tabs.current_tab = i
		await process_frame
		await process_frame
		var page: Control = s._pages[i]
		content_fits = content_fits and page.get_combined_minimum_size().x <= page.get_parent().size.x
	_check(content_fits, "không tràn ngang ở 1280x720")
	_press(s, "Quay lại")
	_check(not s.visible, "nút quay lại")
	scene.start_fight("Dễ", "BJJ")
	_check(scene.fight.red.data == me and me.wrestling == 58.0 and me.bjj == 58.0, "trận đấu dùng đúng võ sĩ, chỉ số như cũ")
	scene.free()
	quit(1 if failed else 0)
