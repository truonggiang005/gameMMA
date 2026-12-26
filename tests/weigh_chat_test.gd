extends SceneTree
## Cân ký + trí nhớ + AI. Cần: python3 tests/mock_ai.py 8765 /tmp/mock.log (chạy song song).
## godot --headless -s res://tests/weigh_chat_test.gd
var fails := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, name_: String) -> void:
	print(("OK   " if ok else "FAIL ") + name_)
	fails += 0 if ok else 1

func _run() -> void:
	_weigh()
	_memory()
	await _ai()
	await _screens()
	print("Số lỗi: %d" % fails)
	quit(1 if fails else 0)

func _cup(data: FighterData) -> Array:
	data.profile.current_weight = 70.0
	var s := TournamentService.new(data)
	var did: String = PromotionDB.promotion("lion").divisions.filter(func(d): return d.max_kg >= 70.0 and d.min_kg < 70.0 and d.gender == data.profile.gender)[0].id
	s.create_cup("lion", did, 4)
	return [s, s.next_player_bout()]

func _weigh() -> void:
	var data := FighterData.new()
	var made := _cup(data)
	var s: TournamentService = made[0]
	var n: Dictionary = made[1]
	var id: String = n.bout.id
	var limit: float = PromotionDB.division("lion", n.bout.division).max_kg
	_check(not s.official_weigh_in(id).ok, "chưa đến ngày thì chưa được cân")
	s.wait_until(int(n.event.day) - 1)
	data.body_weight.change(limit + 1.0 - data.body_weight.current(), "test")
	data.body_weight.set_target(limit)
	var r := s.official_weigh_in(id)
	_check(r.ok and not r.passed and not s.weighed_in(id), "quá cân: KHÔNG đạt, có ghi lại")
	_check(data.profile.wins + data.profile.losses == 0 and s.state.history.is_empty(), "trượt cân không làm sai thành tích")
	_check(not s.recover_after_weigh_in(id).ok, "chưa đạt cân thì chưa hồi phục")
	while data.body_weight.current() > limit:
		data.body_weight.cut_day(FighterWeight.Method.NORMAL)
	r = s.official_weigh_in(id)
	_check(r.passed and r.record.attempts.size() == 2 and absf(r.record.weight - data.body_weight.current()) < 0.001, "cân lại đạt, đúng số cân")
	_check(not s.official_weigh_in(id).ok, "không ghi đè kết quả đã đạt")
	var energy := data.body_condition.get_energy()
	var kg := data.body_weight.current()
	var rec := s.recover_after_weigh_in(id)
	_check(rec.ok and data.body_condition.get_energy() > energy and data.body_weight.current() > kg, "hồi phục tăng cân và năng lượng")
	_check(not s.recover_after_weigh_in(id).ok, "chỉ hồi phục một lần")
	s.wait_until(int(n.event.day))
	_check(data.body_weight.current() > limit and s.check_player_bout(id).is_empty(), "cân sau hồi phục vượt hạng vẫn được đấu")
	var copy := FighterData.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
	_check(TournamentService.new(copy).weighed_in(id), "lưu và khôi phục kết quả cân ký")

func _memory() -> void:
	var data := FighterData.new()
	var chat := ChatService.new(data)
	_check(ChatMemory.detect("Em hứa sẽ tập chăm") == "promise" and ChatMemory.detect("em không hứa đâu") == "" and ChatMemory.detect("Em không đồng ý") == "disagreement", "nhận biết lời hứa và bất đồng")
	ChatMemory.add(chat.state, "coach", "promise", "Võ sĩ từng nói: \"Em hứa sẽ bỏ đá đầu liều lĩnh\"", 1)
	for i in 30:
		ChatMemory.add(chat.state, "coach", "event", "chuyện vặt số %d" % i, 1)
		chat.state.add_message("coach", {"from": "player", "text": "tin số %d" % i, "source": "free", "day": 1, "time": "", "kind": "normal", "fight_id": ""})
	var found := ChatMemory.retrieve(chat.state, "coach", "chuyện đá đầu thế nào", 40, 12)
	_check(found.size() <= 9 and "bỏ đá đầu" in found[0], "lấy đúng lời hứa liên quan, chỉ vài mục")
	_check(not "bỏ đá đầu" in "\n".join(ChatMemory.retrieve(chat.state, "manager", "đá đầu", 40, 12)), "chuyện riêng với thầy không lộ cho quản lý")
	_check(chat.build_messages("coach")[0].content.count("tin số") <= 12 and not "tin số 3\n" in JSON.stringify(chat.build_messages("coach")), "không gửi toàn bộ lịch sử")
	chat.prepare("Đô vật")
	chat.begin_fight("Thường", "Đô vật")
	chat.finish("loss", "Tính điểm")
	_check("thua" in chat.build_system("opp_wrestler") and "Đối đầu" not in chat.build_system("opp_bjj").get_slice("Trí nhớ", 1), "đối thủ nhớ lần đối đầu của mình")
	data.body_condition.add_injury("Đau gối", FighterInjury.Type.SPRAIN, FighterInjury.Severity.MODERATE, FighterInjury.Area.KNEE)
	_check("Đau gối" in chat.build_system("coach") and not "Đau gối" in chat.build_system("reporter"), "HLV biết chấn thương, phóng viên không")
	var copy := FighterData.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(data.to_dict())))
	_check(copy.chat.memories.size() == data.chat.memories.size() and copy.chat.messages("coach").size() == data.chat.messages("coach").size(), "lưu và khôi phục trí nhớ, lịch sử")

func _ai() -> void:
	var data := FighterData.new()
	var client := AIChatClient.new()
	root.add_child(client)
	var chat := ChatService.new(data, client)
	chat.prepare("Đô vật")
	var base := "http://127.0.0.1:8765"
	client.config.merge({"provider": "anthropic", "url": base + "/ok", "model": "mock", "api_key": "test-key", "api_key_env": "FL_NONE", "timeout": 2}, true)
	var before := JSON.stringify([data.to_dict().stats, data.to_dict().condition, data.to_dict().weight])
	var r: Dictionary = await chat.send_free("coach", "Thầy ơi, đánh với đô vật sao đây?")
	_check(r.ok and chat.state.messages("coach").back().source == "ai" and "MOCK" in chat.state.messages("coach").back().text, "câu tự do đi qua HTTP và nhận phản hồi")
	var log_ := FileAccess.get_file_as_string("/tmp/mock.log")
	_check("Thầy Hùng" in log_ and "đánh với đô vật" in log_ and "test-key" in log_, "gửi đúng nhân vật, câu hỏi, khoá ở header")
	_check(before == JSON.stringify([data.to_dict().stats, data.to_dict().condition, data.to_dict().weight]) and chat.state.fight.plan.tactic == "balanced", "AI không tự đổi dữ liệu (kể cả trường lạ)")
	_check(chat.proposal.get("tactic", "") == "defense" and chat.resolve_proposal(true) and chat.state.fight.plan.tactic == "defense", "đề xuất chỉ áp dụng khi người chơi đồng ý")
	r = await chat.ask_opening("reporter")
	_check(r.ok and chat.state.messages("reporter").size() == 1, "NPC chủ động phỏng vấn")
	client.config.url = base + "/error"
	r = await chat.send_free("manager", "Chị ơi?")
	_check(not r.ok and "500" in r.error and chat.state.messages("manager").back().source == "fallback", "lỗi máy chủ: báo lỗi và chuyển ngoại tuyến")
	client.config.url = base + "/slow"
	client.config.timeout = 1
	r = await chat.send_free("manager", "Chị còn đó không?")
	_check(not r.ok and "quá lâu" in r.error and chat.pending == "", "quá thời gian: báo lỗi, không kẹt")
	_check(not "câu soạn" in JSON.stringify(chat.build_messages("manager")) and chat.build_messages("manager").size() == 1, "câu ngoại tuyến không gửi lại cho AI")
	_check(AIChatClient.is_safe_url("https://a.b/v1") and AIChatClient.is_safe_url("http://localhost:11434/v1") and not AIChatClient.is_safe_url("http://evil.com") and not AIChatClient.is_safe_url("http://localhost@evil.com"), "không gửi khoá qua HTTP ra ngoài")
	client.config.provider = "off"
	r = await chat.ask_opening("reporter")
	_check(not r.ok, "tắt AI thì không giả lời mở đầu")

func _screens() -> void:
	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	var w: WeighInScreen = scene.weigh_screen
	scene.open_weigh_in()
	for phase in WeighInScreen.PHASES:
		w.show_phase(phase)
		await process_frame
	_check(w.visible, "mở được cả 4 giai đoạn khi chưa có giải")
	var made := _cup(scene.player_data)
	var s: TournamentService = scene.tournament
	var n := s.next_player_bout()
	s.wait_until(int(n.event.day) - 1)
	w.show_phase("weigh")
	w.weigh()
	_check(w.stage.activity == "weigh_official" and w.waiting > 0.0 and s.weighed_in(n.bout.id), "cảnh cân ký chạy, kết quả được ghi")
	w.finish_scene()
	w.show_phase("faceoff")
	w.stage.advance(4.0)
	_check(w.stage.activity == "faceoff" and w.stage.actors[1].rig.visible, "đối mặt có hai võ sĩ")
	w.choose_stance("provoke")
	_check(scene.chat.state.fight.used.has("face_off") and not scene.chat.face_off("silent").ok, "đối mặt chỉ một lần")
	w.show_phase("recovery")
	w.recover()
	_check(w.stage.activity == "rehydrate" and s.weigh_record(n.bout.id).recovered, "hồi phục có cảnh và ghi nhận")
	scene.chat_screen.open(scene.chat)
	scene.chat_screen.toggle_settings()
	_check(scene.chat_screen._settings.visible and scene.chat_screen._fields.api_key.secret, "bảng cài đặt AI, khoá được che")
	scene.chat_screen.save_settings("")
	scene.open_menu()
	_check(not w.visible, "về menu")
	scene.queue_free()
	await process_frame
