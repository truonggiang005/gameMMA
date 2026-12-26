extends SceneTree
## Kiểm thử tổng hợp: Hệ thống Tranh đai vô địch LC, Ảnh chân dung nhân vật, Trash Talk & Media Day.

var _errors := 0

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors += 1
		printerr("[LỖI] " + msg)
	else:
		print("[OK] " + msg)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== BẮT ĐẦU TEST ĐAI VÔ ĐỊCH / ẢNH / MEDIA DAY ===")
	_test_portraits_and_belt()
	_test_title_system()
	await _test_media_and_screens()
	print("Tổng lỗi: %d" % _errors)
	quit(1 if _errors > 0 else 0)

func _test_portraits_and_belt() -> void:
	var archs := ["vn_striker_m", "vn_grappler_m", "vn_champ_m", "intl_east_asia_m", "intl_central_asia_m", "intl_west_m", "vn_fighter_f", "intl_fighter_f", "npc_coach", "npc_reporter"]
	var loaded := 0
	for a in archs:
		var path := "res://assets/portraits/%s.png" % a
		if ResourceLoader.exists(path):
			var tex := load(path)
			if tex is Texture2D:
				loaded += 1
	_check(loaded == archs.size(), "Nạp đủ %d/%d ảnh chân dung MMA" % [loaded, archs.size()])

	var lc := PromotionDB.fighters("lion")
	_check(lc.size() == 162, "Danh bạ LC giữ đủ 162 võ sĩ")
	var sample_ok := true
	for f in lc:
		var p := FighterPortrait.create_for_lc(f, 64)
		if p._tex == null:
			sample_ok = false
		p.free()
	_check(sample_ok, "Cả 162 võ sĩ LC đều ánh xạ được ảnh chân dung hợp lệ")

	var coach_p := FighterPortrait.create_for_npc({"id": "coach", "name": "Thầy Hùng", "role": "coach", "color": "#c2571f"})
	var rep_p := FighterPortrait.create_for_npc({"id": "reporter", "name": "Thu Hà", "role": "media", "color": "#b03a72"})
	_check(coach_p._tex != null and rep_p._tex != null, "NPC Thầy Hùng và phóng viên Thu Hà có chân dung riêng")
	coach_p.free()
	rep_p.free()

	var belt := BeltBadge.new().configure("70kg nam", "Bạn", 2, false, true)
	_check(belt.division_label == "70KG NAM" and belt.defenses == 2 and not belt.is_vacant, "BeltBadge cấu hình đúng")
	belt.free()

func _test_title_system() -> void:
	var pd := FighterData.make("Chiến binh", 70, 70, 70, 70, 70, 70)
	pd.wrestling = 70
	pd.bjj = 70
	var ts := TournamentService.new(pd)
	var stats := ts.all_title_stats("lion")
	_check(stats.size() == 9, "all_title_stats trả về đủ 9 hạng cân LC")
	var real_champs := stats.filter(func(x): return not (x.real_champion as Dictionary).is_empty()).size()
	_check(real_champs == 5, "Có đúng 5 nhà vô địch ngoài đời tham chiếu (%d)" % real_champs)

	# Chưa thắng trận & danh tiếng thấp -> chưa mở tranh đai trống
	var chk0 := ts.can_challenge_title("lion", "m70")
	_check(not chk0.ok and chk0.mode == "vacant", "Ban đầu đai m70 trống và khoá điều kiện (cần thắng ≥1 hoặc fame ≥15)")

	# Đủ danh tiếng -> mở khoá tranh đai trống 5 hiệp
	pd.career.fame = 18
	var chk1 := ts.can_challenge_title("lion", "m70")
	_check(chk1.ok and chk1.mode == "vacant", "Đủ danh tiếng 18 -> mở khoá Tranh đai trống m70")
	var res := ts.create_title_bout("lion", "m70")
	_check(res.ok and res.mode == "vacant", "create_title_bout tạo trận tranh đai trống thành công")
	var ev := ts.next_event(res.competition)
	var b: Dictionary = ev.bouts[0]
	_check(bool(b.title) and int(b.rounds) == 5, "Trận tranh đai là trận 5 hiệp có gắn cờ title=true")

	# Giành đai
	ts.wait_until(int(ev.day))
	_check(ts.record_result(b.id, TournamentService.PLAYER, "KO - hiệp 2", [80.0, 20.0]), "Ghi nhận thắng trận tranh đai")
	var t := ts.title("lion", "m70")
	_check(t.holder == TournamentService.PLAYER and t.reigns.size() == 1 and int(t.reigns[0].defenses) == 0, "Người chơi chính thức giữ đai vô địch m70")

	# Mở & thắng trận bảo vệ đai
	var chk_def := ts.can_challenge_title("lion", "m70")
	_check(chk_def.ok and chk_def.mode == "defense", "Đang giữ đai -> chuyển sang chế độ BẢO VỆ ĐAI")
	var res_def := ts.create_title_bout("lion", "m70")
	var ev_def := ts.next_event(res_def.competition)
	ts.wait_until(int(ev_def.day))
	ts.record_result(ev_def.bouts[0].id, TournamentService.PLAYER, "Tính điểm 49 - 46", [90.0, 70.0])
	_check(int(ts.title("lion", "m70").reigns[0].defenses) == 1, "Thắng bảo vệ đai -> defenses tăng lên 1")

func _test_media_and_screens() -> void:
	var scene: Node = load("res://scenes/main/main.tscn").instantiate()
	scene.save_path = ""
	scene.walkout_enabled = false
	root.add_child(scene)
	await process_frame
	await process_frame

	# Kiểm tra mở Media Day giao lưu (chưa có trận giải)
	scene.open_media_day("opp_boxer")
	await process_frame
	var ms: MediaDayService = scene.media_service
	_check(scene.media_screen.visible and ms.bout_id == "" and ms.opponent_id == "opp_boxer", "Mở Media Day giao lưu với Phạm Gia Bảo")
	for _i in 3:
		ms.answer_press(2)
	_check(ms.stage == "trashtalk", "Trả lời đủ 3 câu họp báo -> chuyển sang Trash Talk")
	for _i in 3:
		ms.send_trashtalk(1)
	_check(ms.stage == "faceoff", "Đấu khẩu đủ 3 hiệp -> chuyển sang Face-Off")
	var money_before_demo: int = scene.career.state.money
	ms.perform_faceoff("heated")
	_check(ms.stage == "recap" and ms.bonus_money == 0 and scene.career.state.money == money_before_demo, "Chế độ giao lưu không cộng tiền vô hạn")

	# Kiểm tra Media Day với trận Tranh đai thật -> cộng tiền + fame + tắt chấm đỏ
	scene.player_data.career.fame = 20
	var created: Dictionary = scene.tournament.create_title_bout("lion", "m70")
	_check(created.ok, "Tạo trận tranh đai trong scene thật thành công")
	var bid: String = scene.tournament.next_player_bout().bout.id
	_check(int(MobileUI.get_badges().media) == 1, "Có trận chưa làm Media Day -> bật chấm đỏ Media Day")
	scene.open_media_day()
	await process_frame
	_check(ms.bout_id == bid and ms.is_title_bout, "Media Day tự nhận diện trận tranh đai thật")
	var money_before: int = scene.career.state.money
	for _i in 3:
		ms.answer_press(2)
	for _i in 3:
		ms.send_trashtalk(1)
	ms.perform_faceoff("heated")
	_check(ms.bonus_money > 0 and scene.career.state.money == money_before + ms.bonus_money, "Hoàn tất Media Day trận thật cộng thưởng truyền thông: %d" % ms.bonus_money)
	_check(int(MobileUI.get_badges().media) == 0, "Hoàn tất Media Day -> tắt chấm đỏ Media Day")
	_check(ms.is_done_for(bid) and ms.headlines.size() == 4, "Lưu lại 4 tiêu đề báo chí và khoá không cho farm lại")

	# Kiểm tra các màn hình mở bình thường + có ảnh & tab Đai vô địch
	scene.open_titles()
	await process_frame
	_check(scene.tournament_screen.visible and scene.tournament_screen.tabs.current_tab == 5, "open_titles() mở đúng tab 5 (Đai vô địch)")
	scene.tournament_screen.tabs.current_tab = 4
	await process_frame
	scene.tournament_screen.show_fighter("tran-ngoc-luong")
	await process_frame
	var has_p := false
	var stack: Array[Node] = [scene.tournament_screen._detail]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is FighterPortrait:
			has_p = true
		for ch in n.get_children():
			stack.append(ch)
	_check(has_p, "Chi tiết võ sĩ LC có hiển thị FighterPortrait")

	scene.chat_screen.open(scene.chat)
	await process_frame
	scene.weigh_screen.open_screen("faceoff")
	await process_frame
	_check(scene.weigh_screen.visible, "WeighInScreen Face-Off mở bình thường kèm chân dung")

	scene.open_menu()
	await process_frame
	scene.queue_free()
	await process_frame
