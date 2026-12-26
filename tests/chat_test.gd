extends SceneTree
## Chạy: godot --headless --import   (một lần, để Godot nhận các class mới)
##       godot --headless -s res://tests/chat_test.gd

const PATH := "user://chat_test_save.json"

var failed := 0

## AI giả: trả đúng đường xử lý của câu trả lời thật, kèm các trường "độc hại".
class FakeAI extends AIChatClient:
	func is_enabled() -> bool:
		return true
	func ask(_system: String, _messages: Array) -> Dictionary:
		var p := AIChatClient.parse_reply('{"reply":"Thầy đây.","suggestions":["Vâng"],"money":999999,"rel":{"trust":50},"event":"evt_coach_deep"}')
		return {"ok": true, "reply": p.reply, "suggestions": p.suggestions, "error": ""}

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _press(node: Node, text: String) -> bool:
	if node is Button and node.text == text and not node.is_queued_for_deletion():
		node.pressed.emit()
		return true
	return node.get_children().any(func(c): return _press(c, text))

func _game_data(d: FighterData) -> String:
	var copy := d.to_dict()
	copy.erase("chat")
	return JSON.stringify(copy)

func _pick(chat: ChatService, part: String) -> bool:
	for c in chat.choices():
		if part in c.text:
			return chat.choose(c.index)
	return false

func _run() -> void:
	await _dialogue_and_ai()
	_fight_flow()
	_save_load()
	_strategy()
	await _scene()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	print("Số lỗi: %d" % failed)
	quit(1 if failed else 0)

func _dialogue_and_ai() -> void:
	var data := FighterData.make("Bạn", 55, 55, 55, 50, 55, 55)
	var chat := ChatService.new(data)
	_check(chat.npcs.size() == 10, "1. danh sách NPC")
	_check(chat.start_dialogue("teammate", "normal_team"), "2. mở hội thoại có sẵn")
	var before: int = chat.relation("teammate").relationship
	_check(_pick(chat, "Chơi luôn") and chat.relation("teammate").relationship == before + 3, "5. lựa chọn đổi quan hệ")
	_check(not chat.start_dialogue("teammate", "normal_team"), "không lặp hội thoại trong ngày để cày quan hệ")
	await chat.send_free("manager", "Chào chị")
	_check(chat.state.messages("manager").back().source == "fallback", "4. chưa cấu hình AI thì dùng câu dự phòng")
	var broken := AIChatClient.new()
	root.add_child(broken)
	broken.config.merge({"provider": "openai_compatible", "url": "http://127.0.0.1:1/v1", "model": "x", "timeout": 3}, true)
	chat.client = broken
	var count := chat.state.messages("manager").size()
	var result: Dictionary = await chat.send_free("manager", "Em hỏi thêm")
	_check(not result.ok and chat.state.messages("manager").size() == count + 2, "4. lỗi kết nối: dự phòng, giữ lịch sử")
	broken.queue_free()
	var fake := FakeAI.new()
	chat.client = fake
	var game := _game_data(data)
	var relations := JSON.stringify(chat.relation("coach"))
	await chat.send_free("coach", "BÍ_MẬT_CỦA_THẦY")
	_check(chat.state.messages("coach").back().source == "ai", "3. đường xử lý câu trả lời AI (AI giả)")
	_check(_game_data(data) == game and JSON.stringify(chat.relation("coach")) == relations and chat.state.flags.is_empty() and chat.state.events.is_empty(), "18. AI không đổi dữ liệu game")
	_check(not "BÍ_MẬT" in JSON.stringify(chat.build_messages("teammate")) + chat.build_system("teammate"), "16. không lẫn dữ liệu giữa NPC")
	fake.free()
	var anthropic := '{"content":[{"type":"text","text":"a"}]}'
	var openai := '{"choices":[{"message":{"content":"b"}}]}'
	_check(AIChatClient.parse_response("anthropic", anthropic) == "a" and AIChatClient.parse_response("openai_compatible", openai) == "b", "đọc đúng hai dạng phản hồi")

func _fight_flow() -> void:
	var data := FighterData.make("Bạn", 55, 55, 55, 50, 55, 55)
	data.wrestling = 58
	var chat := ChatService.new(data)
	chat.relation("coach").trust = 63
	chat.prepare("Đô vật")
	_check(chat.phase() == "pre" and chat.start_dialogue("coach", "pre_coach_plan"), "6. hội thoại trước trận")
	_pick(chat, "chống vật")
	_pick(chat, "Chậm và chắc")
	_check(chat.state.fight.plan.tactic == "anti_wrestling" and chat.state.fight.plan.tempo == "low", "7. tạo Fight Plan")
	_check(chat.state.flags.has("coach_deep"), "mở lời khuyên chuyên sâu khi đủ tin tưởng")
	for i in 10:
		chat.apply_mental({"anger": 999})
	_check(chat.state.fight.mental.anger <= chat.state.fight.mental_base.anger + ChatService.MENTAL_RANGE, "tâm lý có giới hạn")
	chat.start_dialogue("reporter", "pre_media")
	_pick(chat, "Tôi sẽ thắng")
	_pick(chat, "tôn trọng")
	var mental: Dictionary = chat.state.fight.mental.duplicate()
	var id: String = chat.begin_fight("Thường", "Đô vật").id
	_check(chat.phase() == "fight" and chat.state.fight.mental == mental, "8. tâm lý chuyển sang trận")
	var summary := {"round": 1, "score": [9, 10],
		"me": {"landed": 3, "thrown": 12, "head": 1, "body": 1, "leg": 1, "takedowns": 0, "control": 0.0, "stamina": 50.0, "hp": {"head": 90.0, "body": 90.0, "leg": 90.0}},
		"foe": {"landed": 5, "thrown": 9, "head": 2, "body": 2, "leg": 1, "takedowns": 2, "control": 20.0, "stamina": 60.0, "hp": {"head": 95.0, "body": 95.0, "leg": 95.0}}}
	var corner := chat.open_corner(summary)
	_check(corner.advice[0] == "anti_wrestling", "9. lời khuyên dựa trên số liệu hiệp")
	_check(chat.confirm_corner("own", "counter", true) and chat.state.fight.plan.tactic == "counter", "10. đổi chiến thuật")
	_check(not chat.confirm_corner("follow", "anti_wrestling", true), "mỗi hiệp chỉ xác nhận một lần")
	chat.finish("win", "Tính điểm 29 - 28")
	_check(chat.phase() == "post" and chat.start_dialogue("coach", "post_coach_win"), "13. hội thoại sau trận")
	_check(chat.state.events.any(func(e): return e.id == "evt_promise_kept") and chat.state.flags.size() >= 1, "14. sự kiện sau trận")
	chat.prepare("Đô vật")
	_check(chat.state.fight.id != id and chat.state.fight.plan.tactic == "balanced" and chat.state.fight.corner.is_empty() and chat.state.fight.flags.is_empty(), "17. trận mới không dùng dữ liệu cũ")
	chat.apply_mental({"anger": 10})
	data.body_condition.rest()
	_check(chat.phase() == "normal", "tâm lý chuẩn bị hết hạn khi sang ngày")

func _save_load() -> void:
	var data := FighterData.make("Bạn", 55, 55, 55, 50, 55, 55)
	var chat := ChatService.new(data)
	chat.start_dialogue("coach", "normal_coach")
	_pick(chat, "chỉ thêm")
	chat.prepare("BJJ")
	chat.set_auto(true)
	SaveManager.save_fighter(data, PATH)
	var other := FighterData.make("Bạn", 55, 55, 55, 50, 55, 55)
	SaveManager.load_fighter(other, PATH)
	var loaded := ChatService.new(other)
	_check(loaded.state.messages("coach").size() == chat.state.messages("coach").size() and int(loaded.relation("coach").trust) == int(chat.relation("coach").trust) and loaded.state.fight.id == chat.state.fight.id and loaded.state.fight.plan.auto, "15. lưu và tải")
	chat.begin_fight("Dễ", "BJJ")
	SaveManager.save_fighter(data, PATH)
	SaveManager.load_fighter(other, PATH)
	_check(other.chat.fight.status == "aborted", "trận dở dang không được áp dụng lại")

func _fighter(name_: String) -> Fighter:
	var f := Fighter.new()
	root.add_child(f)
	f.setup(FighterData.make(name_, 55, 55, 55, 50, 55, 55), Color.RED)
	return f

func _strategy() -> void:
	var a := _fighter("A")
	var b := _fighter("B")
	var fm := FightManager.new(a, b)
	var ai := OpponentAI.new(a, "Thường", 7)
	ai.fm = fm
	Tactics.apply(ai, "distance", "normal")
	var moves := {}
	var backed := 0
	for i in 600:
		a.position = Vector3(0, 0, 0.45)
		b.position = Vector3(0, 0, -0.45)
		a.state = Fighter.State.IDLE
		a.stamina = 100.0
		ai._think = 0.0
		ai.tick(1.0 / 60.0)
		if a.state == Fighter.State.ATTACK:
			moves[a.move.title] = true
		elif a.move_input.y < 0.0:
			backed += 1
	_check(backed > 200 and not moves.has("Hook"), "11. AI võ sĩ thực sự giữ khoảng cách (lùi %d/600)" % backed)
	var summary := {"score": [20, 18], "me": {"takedowns": 1, "hp": {"head": 90.0, "body": 90.0, "leg": 60.0}}}
	Tactics.adapt_opponent(ai, "Thường", 0.4, summary)
	_check(ai.level.aggression > OpponentAI.LEVELS["Thường"].aggression and "low_kick" in ai.bias and ai.td_defend > 0.0, "12. đối thủ phản ứng theo trận")
	a.free()
	b.free()

func _scene() -> void:
	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	_check(_press(scene.hud, "Chuẩn bị trận đấu") and scene.chat_screen.visible, "mở màn chuẩn bị từ menu")
	_check(_press(scene.chat_screen, "Bắt đầu: Thường") and scene.fight != null, "bắt đầu trận từ màn chuẩn bị")
	scene.fight.time_left = 0.01
	for i in 10:
		await physics_frame
	_check(scene.chat_screen.visible and scene.fight.hold_rest, "9. góc đài mở khi hết hiệp")
	for i in 420:
		await physics_frame
	_check(scene.fight.round_number == 1, "trận chờ người chơi quyết định")
	_check(_press(scene.chat_screen, "Làm theo lời khuyên"), "bấm xác nhận")
	for i in 150:
		await physics_frame
	_check(scene.fight.round_number == 2 and not scene.chat_screen.visible, "sang hiệp 2")
	_check(scene.corner_ai.avoid == Tactics.TACTICS[scene.chat.state.fight.plan.tactic].avoid, "11. trận nhận đúng chiến thuật")
	scene.fight.stoppage(scene.fight.blue, "TKO")
	await process_frame
	_check(scene.chat.phase() == "post" and _press(scene.hud, "Trò chuyện sau trận"), "19. trận kết thúc bình thường")
	scene.free()
