extends SceneTree
## Vòng lặp sự nghiệp đầu-cuối trên scene thật: godot --headless -s res://tests/career_test.gd

var failed := 0
const PATH := "user://career_test.json"

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text and not node.is_queued_for_deletion():
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found:
			return found
	return null

func _press(node: Node, text: String) -> bool:
	var b := _find_button(node, text)
	if b:
		b.pressed.emit()
	return b != null

func _scene() -> Node:
	var scene = load("res://scenes/main/main.tscn").instantiate()
	scene.save_path = PATH
	root.add_child(scene)
	return scene

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	for suffix in ["", ".v1.bak", ".old-career.bak"]:
		DirAccess.remove_absolute(PATH + suffix)
	# Save phiên bản 1 (không có "career") phải tải được và được sao lưu.
	var old := FighterData.make("Cũ", 55, 55, 55, 50, 55, 55).to_dict()
	old.erase("career")
	old.profile.wins = 3
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "fighter": old}))
	file.close()
	var scene := _scene()
	await process_frame
	var me: FighterData = scene.player_data
	var career: CareerService = scene.career
	_check(me.profile.wins == 3 and me.career.money == CareerConfig.START_MONEY and FileAccess.file_exists(PATH + ".v1.bak"), "save cũ tải được, dữ liệu mới có mặc định, có bản sao lưu")

	# Sự nghiệp mới
	_check(_press(scene.hud, "Sự nghiệp") and scene.career_screen.visible, "mở Trung tâm sự nghiệp từ menu")
	var hub: CareerScreen = scene.career_screen
	_press(hub, "Tạo sự nghiệp mới")
	await process_frame
	_press(hub, "Xác nhận xoá và chơi lại")
	await process_frame
	_check(me.profile.wins == 0 and me.training.day == 1.0 and FileAccess.file_exists(PATH + ".old-career.bak"), "tạo sự nghiệp mới, giữ bản sao")
	_check(not me.career.offer.is_empty() and not me.career.contract_offer.is_empty(), "có lời mời thi đấu và đề nghị hợp đồng")

	# Hợp đồng
	_press(hub, "Đàm phán")
	await process_frame
	_press(hub, "Ký hợp đồng")
	await process_frame
	_check(me.career.contract.get("bouts_left", 0) == CareerConfig.CONTRACT_BOUTS, "ký hợp đồng")

	# Tập theo lịch -> chỉ số, thể trạng, cân nặng
	var before := [me.body_condition.get_energy(), me.body_condition.get_fatigue(), me.profile.current_weight, me.get_attribute("combination")]
	_press(hub, "Tập theo lịch hôm nay")
	await process_frame
	_check(me.body_condition.get_energy() < before[0] and me.body_condition.get_fatigue() > before[1] and me.profile.current_weight < before[2] and me.get_attribute("combination") > before[3], "tập luyện đổi chỉ số, năng lượng, mệt mỏi, cân nặng")
	_check(not career.train_scheduled().ok, "bài theo lịch chỉ một lần mỗi ngày")
	var day := career.today()
	_press(hub, "Kết thúc ngày (nghỉ)")
	await process_frame
	_check(career.today() == day + 1, "lịch chung tăng ngày")

	# Sự kiện và lựa chọn
	_check(not me.career.inbox.is_empty(), "có sự kiện chờ")
	var item: Dictionary = me.career.inbox[0]
	var snapshot := JSON.stringify([me.career.fame, me.career.money, me.chat.relations, me.career.mental_mods, me.body_condition.to_dict()])
	_check(career.choose(item.key, 0).ok and JSON.stringify([me.career.fame, me.career.money, me.chat.relations, me.career.mental_mods, me.body_condition.to_dict()]) != snapshot, "lựa chọn có hệ quả: " + item.id)
	_check(not career.choose(item.key, 0).ok, "không chọn lại được")

	# Nhận trận -> lịch -> Fight Week
	_press(hub, "Nhận lời")
	await process_frame
	var f := career.next_fight()
	_check(not f.is_empty() and f.days_left >= CareerConfig.FIGHT_WEEK_DAYS, "nhận lời tạo lịch thi đấu")
	_check(career.set_plan("defense", "low", true), "lập Fight Plan")
	_check(career.scout().ok and me.career.prep.scouted, "phân tích đối thủ")
	while career.next_fight().days_left > CareerConfig.FIGHT_WEEK_DAYS:
		career.end_day()
	var press_items := me.career.inbox.filter(func(e): return e.id == "press_conference")
	_check(press_items.size() == 1, "Fight Week mở họp báo đúng một lần")
	_check(career.choose(press_items[0].key, 1).ok and career.rivalry_with("lion", f.opponent_id) > 0, "họp báo làm tăng đối đầu")
	career.tournament.wait_until(f.day - 1)
	_check(not scene.go_to_bout(f.bout.id, "Dễ"), "chưa cân ký thì không vào trận được")
	_check(me.career.prep.tactic == "defense", "Fight Plan còn giữ sau nhiều ngày")
	var kg_limit := float(PromotionDB.division(f.promotion, f.bout.division).max_kg)
	if me.profile.current_weight > kg_limit:
		me.body_weight.set_target(kg_limit)
		while me.profile.current_weight > kg_limit:
			me.body_weight.cut_day(FighterWeight.Method.NORMAL)
	_check(career.tournament.official_weigh_in(f.bout.id).passed, "cân ký đạt")
	career.tournament.wait_until(f.day)
	me.set_attribute("takedown", 90.0)
	me.body_condition.set_energy(50.0)
	me.body_condition.add_injury("Bầm sườn thử", FighterInjury.Type.BRUISE, FighterInjury.Severity.MINOR, FighterInjury.Area.RIB)
	var wrestling := me.wrestling

	# Fight Night
	_check(scene.go_to_bout(f.bout.id, "Dễ"), "vào trận")
	var red: Fighter = scene.fight.red
	_check(red.data != me and red.data.wrestling > 0.0 and me.wrestling == wrestling, "trận dùng bản thi đấu, võ sĩ gốc không bị sửa")
	_check(red.body_hp < 100.0 and red.stamina < 100.0, "chấn thương và năng lượng thấp ảnh hưởng đầu trận")
	_check(me.chat.fight.plan.tactic == "defense" and me.chat.fight.plan.tempo == "low" and me.chat.fight.plan.auto, "Fight Plan được dùng trong trận")
	var money := me.career.money
	red.head_hp = 15.0
	scene._on_finished(scene.fight.blue, "KO - hiệp 1")

	# Hậu trận
	_check(me.profile.losses == 1 and me.career.money > money, "thành tích và thù lao cập nhật")
	_check(me.career.contract.bouts_left == CareerConfig.CONTRACT_BOUTS - 1, "hợp đồng trừ một trận")
	_check(me.body_condition.get_active_injuries().any(func(i): return i.injury_type == FighterInjury.Type.CONCUSSION), "thua KO bị chấn động não")
	_check(career.next_fight().is_empty() and me.career.next_offer_day == career.today() + CareerConfig.KO_SUSPENSION_DAYS, "trận đã xong, tạm nghỉ sau KO")
	_check(me.career.inbox.any(func(e): return e.id == "post_media_loss") and me.career.rivalries.size() == 1, "truyền thông sau trận và rivalry")
	for i in CareerConfig.KO_SUSPENSION_DAYS:
		career.end_day()
	_check(not me.career.offer.is_empty(), "sau khi nghỉ có lời mời mới")

	# Bỏ lỡ trận
	me.body_condition.rest(40.0)
	career.sync()
	for i in CareerConfig.OFFER_RETRY_DAYS + 1:
		if me.career.offer.is_empty():
			career.end_day()
	var accepted := career.accept_offer()
	_check(accepted.ok, "nhận trận tiếp theo " + str(accepted.errors))
	var fame := me.career.fame
	var losses := me.profile.losses
	for i in CareerConfig.OFFER_NOTICE_DAYS + CareerConfig.MISSED_GRACE_DAYS + 2:
		career.end_day()
	_check(career.next_fight().is_empty() and me.career.fame < fame and me.profile.losses == losses, "bỏ lỡ trận bị huỷ và mất danh tiếng")

	# Giao diện và Save/Load
	scene.open_career()
	var fits := true
	for i in CareerScreen.CTABS.size():
		hub.tabs.current_tab = i
		await process_frame
		await process_frame
		var page: Control = hub._pages[i]
		fits = fits and page.get_combined_minimum_size().x <= page.get_parent().size.x
	_check(fits, "không tràn ngang ở 1280x720")
	scene.save_now()
	var expected := JSON.stringify(me.to_dict(), "", true, true)
	scene.free()
	var again := _scene()
	await process_frame
	var loaded := JSON.stringify(again.player_data.to_dict(), "", true, true)
	_check(loaded == expected, "lưu, thoát, tải lại giữ nguyên toàn bộ sự nghiệp")
	again.free()
	for suffix in ["", ".v1.bak", ".old-career.bak"]:
		DirAccess.remove_absolute(PATH + suffix)
	print("Số lỗi: %d" % failed)
	quit(1 if failed else 0)
