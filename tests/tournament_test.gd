extends SceneTree
## Chạy: godot --headless --import  rồi  godot --headless -s res://tests/tournament_test.gd
## Trận máy - máy đấu bằng Combat Engine thật. Trận của người chơi trong phần luật được ghi thẳng
## qua record_result; riêng _engine_flow() đấu trọn một trận qua main.gd.

const PATH := "user://tournament_test_save.json"
const P := TournamentService.PLAYER

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _player() -> TournamentService:
	return TournamentService.new(FighterData.make("Bạn", 55, 55, 55, 50, 55, 55))

## Chơi hết sự kiện kế tiếp. Người chơi thắng/thua/hoà theo `outcome`.
func _play_event(s: TournamentService, comp: Dictionary, outcome: String) -> Dictionary:
	var e := s.next_event(comp)
	s.wait_until(e.day)
	s.data.body_condition.rest(5)
	s.simulate_event(e.id, root)
	var mine := s.player_bout(e)
	if not mine.is_empty():
		var foe: String = mine.blue if mine.red == P else mine.red
		s.record_result(mine.id, {"win": P, "loss": foe, "draw": ""}[outcome], "Test", [50.0, 40.0] if mine.red == P else [40.0, 50.0])
	return e

func _finish(s: TournamentService, comp: Dictionary, outcome: String) -> void:
	var guard := 20
	while comp.status == "active" and guard > 0:
		_play_event(s, comp, outcome)
		guard -= 1

func _run() -> void:
	_data_checks()
	_eligibility()
	_season()
	_cups()
	_title_rules()
	_engine_equivalence()
	await _engine_flow()
	for path in [PATH, PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("Số lỗi: %d" % failed)
	quit(1 if failed else 0)

func _data_checks() -> void:
	var list := PromotionDB.fighters("lion")
	var src := PromotionDB.source("lion")
	_check(PromotionDB.promotion("lion").name == "LION Championship" and PromotionDB.promotion("lion").divisions.size() == 9, "1. nạp tổ chức và 9 hạng cân")
	_check(list.size() == 162 and src.official == false and src.url.begins_with("https://") and src.retrieved == "2026-12-24", "2. 162 võ sĩ kèm nguồn, đánh dấu không chính thức")
	var ids := {}
	for f in list:
		ids[f.id] = true
	_check(ids.size() == list.size(), "2. không trùng võ sĩ")
	_check(PromotionDB.search("lion", "", "", "", "champion").size() == 5, "2. 5 nhà vô địch theo nguồn")
	_check(list.all(func(f): return f.status != "active" or f.rank > 0) and PromotionDB.search("lion", "", "", "", "unknown").size() > 0, "2. chỉ đánh dấu đang thi đấu khi có xếp hạng")
	_check(list.all(func(f): return not f.has("age") and not f.has("height") and not f.has("reach")), "2. không bịa tuổi, chiều cao, sải tay")
	_check(PromotionDB.search("lion", "ngoc luong").map(func(f): return f.id) == ["tran-ngoc-luong"], "3. tìm không dấu")
	_check(PromotionDB.search("lion", "", "m60").all(func(f): return f.division == "m60") and PromotionDB.search("lion", "", "", "TJ").size() == 3, "3. lọc hạng cân, quốc tịch")
	_check(PromotionDB.search("lion", "lê", "m56", "VN", "champion").size() == 1, "3. kết hợp bộ lọc")
	var sim_a := SimFighter.make(list[0])
	_check(sim_a.to_dict().stats == SimFighter.make(list[0]).to_dict().stats, "chỉ số mô phỏng cố định giữa các lần")

func _eligibility() -> void:
	var s := _player()
	_check(s.eligibility("lion", "m70").is_empty(), "4. 70,0 kg đủ điều kiện hạng 70kg")
	_check(not s.eligibility("lion", "m65").is_empty(), "5. vượt cân bị từ chối")
	_check(not s.eligibility("lion", "m77").is_empty(), "5. dưới mức tối thiểu bị từ chối")
	_check(not s.eligibility("lion", "f48").is_empty(), "5. sai giới tính bị từ chối")
	s.data.body_weight.set_target(75.0)
	_check(not s.eligibility("lion", "m70").is_empty(), "5. cân mục tiêu ngoài hạng bị từ chối")
	s.data.body_weight.set_target(68.0)
	s.data.body_condition.add_injury("Gãy tay", FighterInjury.Type.FRACTURE, FighterInjury.Severity.SEVERE, FighterInjury.Area.ARM)
	_check(not s.create_season("lion", "m70").ok and s.state.competitions.is_empty(), "4. chấn thương nặng không đăng ký được")
	_check(not _player().create_cup("lion", "m65", 4).ok, "4. đăng ký sai hạng không tạo giải")
	_check(not _player().create_cup("lion", "m70", 6).ok, "7. từ chối giải 6 võ sĩ")

func _unique_in_event(e: Dictionary) -> bool:
	var seen := {}
	for b in e.bouts:
		for fid in [b.red, b.blue]:
			if seen.has(fid):
				return false
			seen[fid] = true
	return true

func _season() -> void:
	var s := _player()
	var comp: Dictionary = s.create_season("lion", "m70").competition
	_check(comp.participants.size() == 6 and comp.events.size() == 5, "6. mùa giải 6 võ sĩ, 5 sự kiện")
	var pairs := {}
	var clean := true
	for id in comp.events:
		var e := s.event(id)
		clean = clean and _unique_in_event(e) and e.bouts.size() == 3
		for b in e.bouts:
			var pair := [b.red, b.blue]
			pair.sort()
			pairs[str(pair)] = true
	_check(clean and pairs.size() == 15, "6. vòng tròn: mỗi cặp gặp đúng một lần, không ai đấu hai trận một đêm")
	_check(not s.create_cup("lion", "m70", 4).ok, "không xếp một người vào hai giải cùng lúc")
	var first := s.event(comp.events[0])
	_check(not s.simulate_next_bout(first.id, root), "chưa tới ngày thì không mô phỏng được")
	_check(not s.check_player_bout(s.player_bout(first).id).is_empty(), "chưa tới ngày thì người chơi chưa đấu được")
	for i in 5:
		_play_event(s, comp, "win")
	var expected := {}
	var draws_ok := true
	for h in s.state.history:
		for fid in [h.red, h.blue]:
			expected[fid] = expected.get(fid, 0) + (1 if h.winner == "" else (3 if h.winner == fid else 0))
	var table := s.standings(comp)
	draws_ok = table.all(func(r): return r.pts == expected[r.id] and r.w + r.l + r.d == 5)
	_check(draws_ok, "6. điểm và số trận khớp lịch sử")
	_check(table[0].id == P and table[0].pts == 15, "6. người chơi thắng cả 5 đứng đầu")
	var decider := s.next_event(comp)
	_check(decider.bouts.size() == 1 and decider.bouts[0].type == "title" and decider.bouts[0].rounds == 5, "6. đai trống: hạng 1 gặp hạng 2, 5 hiệp")
	_check(s.title("lion", "m70").holder == "", "10. đứng đầu bảng chưa được trao đai")
	_play_event(s, comp, "win")
	var t := s.title("lion", "m70")
	_check(comp.status == "done" and t.holder == P and t.reigns.size() == 1 and t.reigns[0].defenses == 0, "10. thắng trận tranh đai mới có đai")
	_check(s.data.profile.wins == 6 and s.data.profile.losses == 0, "thành tích người chơi ghi vào FighterProfile")
	_check(PromotionDB.fighter("lion", "zhou-luo").wins == 13 and PromotionDB.fighter("lion", "zhou-luo").losses == 6, "thành tích ngoài đời không bị ghi đè")
	var second: Dictionary = s.create_season("lion", "m70").competition
	_check(second.name.begins_with("Mùa giải 2"), "6. mùa giải liên tiếp")
	for i in 5:
		_play_event(s, second, "loss")
	var defense := s.next_event(second)
	_check(defense.bouts[0].type == "defense" and P in [defense.bouts[0].red, defense.bouts[0].blue], "10. đương kim vô địch bảo vệ đai dù xếp cuối")
	_play_event(s, second, "win")
	_check(s.title("lion", "m70").reigns[0].defenses == 1 and s.title("lion", "m70").holder == P, "10. số lần bảo vệ đai tăng")
	_check(s.days_held(s.title("lion", "m70").reigns[0]) > 0, "10. thời gian giữ đai")
	var third: Dictionary = s.create_season("lion", "m70").competition
	_finish(s, third, "loss")
	var after := s.title("lion", "m70")
	_check(after.holder != P and after.reigns.size() == 2 and after.reigns[0].to_day > 0, "10. thua trận bảo vệ: đai đổi chủ, lưu lịch sử")

func _cups() -> void:
	for size in [4, 8]:
		for outcome in ["win", "loss"]:
			var s := _player()
			var comp: Dictionary = s.create_cup("lion", "m70", size).competition
			var alive: Array = comp.participants.duplicate()
			var ok := true
			var rounds := 0
			while comp.status == "active" and rounds < 5:
				var e := s.next_event(comp)
				var here := []
				for b in e.bouts:
					here.append_array([b.red, b.blue])
				here.sort()
				var expected := alive.duplicate()
				expected.sort()
				ok = ok and here == expected and _unique_in_event(e)
				_play_event(s, comp, outcome)
				alive = e.bouts.map(func(b): return b.result.get("advance", ""))
				rounds += 1
			ok = ok and rounds == (2 if size == 4 else 3) and alive.size() == 1 and comp.champion == alive[0]
			ok = ok and (comp.champion == P) == (outcome == "win") and s.title("lion", "m70").holder == ""
			_check(ok, "7. giải %d võ sĩ (người chơi %s): đúng nhánh, đúng vòng, vô địch giải" % [size, "thắng" if outcome == "win" else "bị loại"])
	var s := _player()
	var comp: Dictionary = s.create_cup("lion", "m70", 4).competition
	var e := _play_event(s, comp, "draw")
	var mine: Dictionary = e.bouts[0]
	_check(mine.result.winner == "" and mine.result.tiebreak and mine.result.advance == P and s.data.profile.draws == 1, "7. hoà: ghi hoà, đi tiếp theo sát thương")
	_check(not s.record_result(mine.id, P, "Lặp", [1.0, 0.0]) and s.data.profile.draws == 1, "không ghi một trận hai lần")
	s.cancel(comp.id)
	_check(comp.status == "cancelled" and s.active_competition().is_empty() and s.create_cup("lion", "m70", 4).ok, "bỏ giải rồi đăng ký lại được")

func _title_rules() -> void:
	var s := _player()
	var bout := {"red": "a", "blue": "b", "id": "x"}
	s._update_title("lion/t", bout, "")
	_check(s.state.titles["lion/t"].holder == "", "10. hoà khi đai trống: vẫn trống")
	s._update_title("lion/t", bout, "a")
	s._update_title("lion/t", bout, "")
	_check(s.state.titles["lion/t"].holder == "a" and s.state.titles["lion/t"].reigns[0].defenses == 1, "10. hoà khi bảo vệ: giữ đai")

## Mô phỏng không dựng hình phải cho đúng kết quả như khi có hình.
func _engine_equivalence() -> void:
	var list := PromotionDB.search("lion", "", "m60")
	var same := true
	for n in 4:
		var results := []
		for visual in [true, false]:
			var ring := Node3D.new()
			root.add_child(ring)
			var fighters := []
			for i in 2:
				var f := Fighter.new()
				f.visuals = visual
				ring.add_child(f)
				f.setup(SimFighter.make(list[n * 2 + i]), Color.RED)
				fighters.append(f)
			var fm := FightManager.new(fighters[0], fighters[1])
			var ais := [OpponentAI.new(fighters[0], "Thường", n + 1), OpponentAI.new(fighters[1], "Thường", n + 500)]
			var done := []
			fm.finished.connect(func(_w, m): done.append(m))
			var steps := 0
			while done.is_empty() and steps < 60 * 600:
				if fm.phase == FightManager.Phase.FIGHT:
					for ai in ais:
						ai.fm = fm
						ai.tick(1.0 / 60.0)
				fm.tick(1.0 / 60.0)
				steps += 1
			results.append([done, steps, fighters[0].total_damage, fighters[1].total_damage])
			ring.free()
		same = same and results[0] == results[1] and not results[0][0].is_empty()
		print("     ", results[0][0], " / không hình: ", results[1][0])
	_check(same, "9. bỏ dựng hình không làm đổi kết quả Combat Engine (4 trận)")

func _find(node: Node, text: String) -> bool:
	if (node is Label or node is Button) and text in node.text and not node.is_queued_for_deletion():
		return true
	return node.get_children().any(func(c): return _find(c, text))

func _press(node: Node, text: String) -> bool:
	if node is Button and node.text.begins_with(text) and not node.is_queued_for_deletion():
		node.pressed.emit()
		return true
	return node.get_children().any(func(c): return _press(c, text))

func _engine_flow() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var scene = load("res://scenes/main/main.tscn").instantiate()
	scene.save_path = PATH
	root.add_child(scene)
	var s: TournamentService = scene.tournament
	var ui: TournamentScreen = scene.tournament_screen
	_check(_press(scene.hud, "Giải đấu") and ui.visible, "mở màn Giải đấu từ menu")
	_check(_find(ui, "LION Championship") and _find(ui, "không phải đối tác") and _find(ui, "Trần Ngọc Lượng"), "trang Tổng quan")
	_check(_press(ui, "Loại trực tiếp 4"), "nút đăng ký")
	await process_frame
	var comp := s.active_competition()
	_check(not comp.is_empty(), "4. đăng ký qua giao diện")
	_check(_find(ui, "TRẬN CHÍNH") and _find(ui, "TRẬN ĐỒNG CHÍNH") and _find(ui, "3 hiệp × 2 phút") and _find(ui, "Góc đỏ: ") and _find(ui, ": Bạn"), "8. Fight Card")
	_check(_press(ui, "Nghỉ đến ngày"), "nút chờ đến ngày")
	await process_frame
	var e := s.next_event(comp)
	_check(s.today() == e.day, "ngày tăng qua cơ chế nghỉ sẵn có")
	var mine := s.player_bout(e)
	_press(ui, "Chuẩn bị với huấn luyện viên")
	_check(scene.chat_screen.visible and scene.chat.current_opponent() == "" and scene.chat.state.fight.opponent_name != "", "Chat: không gán NPC hư cấu cho đối thủ thật")
	var foe_name: String = scene.chat.state.fight.opponent_name
	_check(scene.chat.fill("{opponent}", "coach") == foe_name, "Chat: huấn luyện viên nhắc đúng tên đối thủ")
	scene.chat_screen.closed.emit()
	_check(ui.visible, "đóng bàn chiến thuật thì về màn Giải đấu")
	_press(ui, "Vào trận")
	_check(scene.fight == null and scene.weigh_screen.visible and "cân ký" in scene.weigh_screen.message.text, "chưa cân ký thì chưa được vào trận")
	scene.weigh_screen.weigh()
	_check(s.weighed_in(mine.id), "cân ký chính thức đạt và được ghi")
	scene.open_tournament()
	_press(ui, "Chuẩn bị với huấn luyện viên")
	scene.player_data.body_condition.set_energy(0.0)
	scene.chat_screen.start_requested.emit("Thường")
	_check(scene.fight == null and ui.visible and "kiệt sức" in ui.message.text, "không đủ điều kiện ngày đấu: báo lý do")
	scene.player_data.body_condition.set_energy(100.0)
	var energy: float = scene.player_data.body_condition.get_energy()
	_check(_press(ui, "Vào trận") and scene.fight != null and scene.bout_id == mine.id and scene.fight.blue.data.display_name == foe_name, "9. vào trận bằng Combat Engine")
	scene.chat.set_auto(true)
	var steps := 0
	while scene.fight.phase != FightManager.Phase.OVER and steps < 60 * 600:
		scene._physics_process(1.0 / 60.0)
		if scene.fight.hold_rest:
			scene._on_corner_confirmed()
		steps += 1
	_check(scene.fight.phase == FightManager.Phase.OVER and not mine.result.is_empty(), "9. kết quả trận vào giải đấu: " + str(mine.result.get("method", "")))
	_check(scene.player_data.profile.wins + scene.player_data.profile.losses + scene.player_data.profile.draws == 1 and s.state.history.size() == 1, "9. cập nhật thành tích và lịch sử")
	_check(scene.player_data.body_condition.get_energy() < energy, "trận đấu tốn thể trạng")
	_check(_find(scene.hud, "Về giải đấu") and not scene.hud._rematch.visible, "không cho Đấu lại trận của giải")
	_check(_press(scene.hud, "Về giải đấu") and ui.visible and scene.fight == null, "quay về giải đấu")
	_check(_press(ui, "Mô phỏng các trận còn lại"), "nút mô phỏng")
	for i in 30:
		await process_frame
		if not ui.busy:
			break
	_check(e.status == "done" and comp.events.size() == 2, "mô phỏng xong, tự tạo chung kết")
	ui.tabs.current_tab = 4
	ui._search.text = "Ngọc Lượng"
	ui._search.text_changed.emit(ui._search.text)
	ui.show_fighter("tran-ngoc-luong")
	_check(ui.filtered().size() == 1 and _find(ui, "Chưa có thông tin") and _find(ui, "CHỈ SỐ MÔ PHỎNG"), "3. danh bạ: tìm và xem hồ sơ")
	await process_frame
	scene.save_now()
	var copy := FighterData.new()
	_check(SaveManager.load_fighter(copy, PATH) == SaveManager.Result.OK, "11. nạp file lưu")
	_check(JSON.stringify(copy.tournament.to_dict(), "", true) == JSON.stringify(scene.player_data.tournament.to_dict(), "", true), "11. dữ liệu giải đấu giữ nguyên sau Save/Load")
	_check(copy.profile.wins == scene.player_data.profile.wins and copy.training.day == scene.player_data.training.day, "11. hồ sơ và ngày giữ nguyên")
	var resumed := TournamentService.new(copy)
	var again := resumed.active_competition()
	_finish(resumed, again, "win")
	_check(again.status == "done" and again.champion != "", "11. chơi tiếp giải sau khi nạp")
	var old: Dictionary = scene.player_data.to_dict()
	old.erase("tournament")
	old.profile.erase("gender")
	var legacy := FighterData.new()
	legacy.from_dict(JSON.parse_string(JSON.stringify(old)))
	_check(legacy.tournament.competitions.is_empty() and legacy.profile.gender == "nam" and legacy.profile.wins == scene.player_data.profile.wins, "11. file lưu cũ vẫn nạp được")
	scene.start_fight("Dễ", "BJJ")
	_check(scene.fight.max_rounds == 3 and scene.bout_id == "" and scene.fight.blue.data.display_name.begins_with("Nguyễn Khánh Duy"), "12. đấu tự do như cũ")
	scene.free()
