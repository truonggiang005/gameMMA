extends SceneTree
## Chạy: godot --headless -s res://tests/mobile_badges_test.gd
## Kiểm thử hệ thống chấm đỏ thông báo thực tế across Main Menu, NavBar, Career, WeighIn.

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _run() -> void:
	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	var pd: FighterData = scene.player_data
	var cs: CareerService = scene.career
	var ts: TournamentService = scene.tournament
	var ch: ChatService = scene.chat

	# Chụp badge khi mới tạo sự nghiệp.
	var b0 := MobileUI.get_badges()
	_check(b0.has("career") and b0.has("tournament") and b0.has("training") and b0.has("weigh") and b0.has("profile") and b0.has("chat"), "compute_badges trả về đủ các module")

	# Inbox & lời mời & hợp đồng làm tăng chấm đỏ Sự nghiệp.
	cs.state.inbox.clear()
	cs.state.offer.clear()
	cs.state.contract_offer.clear()
	var base_career := int(MobileUI.get_badges().career)
	cs.state.inbox.append({"key": "k1", "id": "ev", "title": "T", "text": "X", "expires": 99})
	cs.state.offer = {"opponent_name": "Test", "promotion": "lion", "division": "lightweight", "opponent": "test", "fight_day": 15, "purse": 5000000, "expires": 99}
	cs.state.contract_offer = {"promotion": "lion", "purse": 8000000, "bouts": 3, "days": 60, "expires": 99}
	var b1 := MobileUI.get_badges()
	_check(int(b1.career) == base_career + 3, "Sự nghiệp cộng đúng inbox + offer + contract_offer (%d -> %d)" % [base_career, int(b1.career)])

	# attach_badge tạo node _badge_dot và gỡ sạch khi count = 0.
	scene.hud.update_badges(b1)
	var career_btn: Button = scene.hud._menu_buttons["career"]
	_check(career_btn.get_node_or_null("_badge_dot") != null, "Menu chính hiển thị chấm đỏ trên nút Sự nghiệp")
	MobileUI.attach_badge(career_btn, 0)
	await process_frame
	_check(career_btn.get_node_or_null("_badge_dot") == null, "attach_badge(0) gỡ sạch chấm đỏ")

	# Chấn thương bật chấm đỏ Hồ sơ; hồi phục xoá chấm đỏ.
	pd.body_condition.add_injury("Bầm vai", FighterInjury.Type.BRUISE, FighterInjury.Severity.MODERATE, FighterInjury.Area.SHOULDER)
	_check(int(MobileUI.get_badges().profile) >= 1, "Chấn thương bật chấm đỏ nút Hồ sơ")
	pd.body_condition.rest(30.0)
	pd.body_condition.set_energy(100.0)
	pd.body_condition.set_fatigue(0.0)
	_check(int(MobileUI.get_badges().profile) == 0, "Hết chấn thương và khoẻ thì tắt chấm đỏ Hồ sơ")

	# Kiệt sức bật chấm đỏ Hồ sơ và tắt nhắc Tập luyện.
	pd.body_condition.set_energy(20.0)
	var b_tired := MobileUI.get_badges()
	_check(int(b_tired.profile) == 1 and int(b_tired.training) == 0, "Kiệt sức: bật chấm đỏ Hồ sơ, tắt chấm đỏ Tập luyện")
	pd.body_condition.set_energy(100.0)

	# Đề xuất chiến thuật trong Chat bật chấm đỏ Trò chuyện.
	ch.proposal = {"npc": "coach", "tactic": "pressure", "fight_id": "x"}
	_check(int(MobileUI.get_badges().chat) >= 1, "Đề xuất chiến thuật bật chấm đỏ Trò chuyện")
	ch.proposal.clear()

	# CareerScreen đánh dấu ● trên tab có việc.
	scene.career_screen.open_screen(0)
	_check(scene.career_screen.tabs.get_tab_title(0).begins_with("● "), "Career tab Tổng quan có ● khi có lời mời")
	_check(scene.career_screen.tabs.get_tab_title(2).begins_with("● "), "Career tab Sự kiện có ● khi có inbox")
	_check(scene.career_screen.tabs.get_tab_title(4).begins_with("● "), "Career tab Hợp đồng có ● khi có đề nghị")

	# Đăng ký giải + vượt cân bật chấm đỏ Cân ký.
	pd.profile.weight_class = FighterProfile.WeightClass.LIGHTWEIGHT
	pd.profile.current_weight = 75.0
	var reg := ts.create_cup("lion", "lightweight", 4)
	if reg.ok:
		var b_w := MobileUI.get_badges()
		_check(int(b_w.weigh) == 1, "Đang vượt cân và có trận giải -> bật chấm đỏ Cân ký")

	await process_frame
	scene.free()
	print("Tổng lỗi: %d" % failed)
	quit(1 if failed else 0)
