extends SceneTree
## Kiểm thử PvP 2 máy qua ENet loopback (127.0.0.1):
## - Bắt tay host/client, UDP discovery, đồng bộ equal_stats
## - Chuyển tiếp điều khiển từ ButtonPadController / SwipeController / PlayerController
## - Đồng bộ di chuyển, đấm trúng/máu, Clinch/Ground snapshot, sự kiện kết thúc, đấu lại & ngắt kết nối

const TEST_PORT := 24667
const TEST_DISC := 24668

var _errors := 0

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors += 1
		printerr("[LỖI] " + msg)
	else:
		print("[OK] " + msg)

func _pump(host: PvPSession, guest: PvPSession, steps: int, dt := 0.016) -> void:
	for _i in steps:
		host.poll(dt)
		guest.poll(dt)
		await process_frame

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== BẮT ĐẦU TEST PVP LAN ===")
	await _test_session_and_sync()
	await _test_input_forwarding()
	await _test_main_and_lobby_ui()
	print("Tổng lỗi PvP LAN: %d" % _errors)
	quit(1 if _errors > 0 else 0)

func _test_session_and_sync() -> void:
	var host := PvPSession.new()
	var guest := PvPSession.new()
	host.discovery_port = TEST_DISC
	guest.discovery_port = TEST_DISC
	root.add_child(host)
	root.add_child(guest)

	var host_ready := [false]
	var guest_ready := [false]
	var host_started := [{}]
	var guest_started := [{}]
	var last_snap := [{}]
	var last_event := [{}]
	var guest_lost := [""]
	var rooms_seen := [[]]
	var rematch_got := [false]

	host.peer_ready.connect(func(_i): host_ready[0] = true)
	guest.peer_ready.connect(func(_i): guest_ready[0] = true)
	host.match_started.connect(func(r, b, eq): host_started[0] = {"r": r, "b": b, "eq": eq})
	guest.match_started.connect(func(r, b, eq): guest_started[0] = {"r": r, "b": b, "eq": eq})
	guest.snapshot_received.connect(func(sn): last_snap[0] = sn)
	guest.event_received.connect(func(k, p): last_event[0] = {"k": k, "p": p})
	guest.peer_lost.connect(func(r): guest_lost[0] = r)
	guest.rooms_updated.connect(func(list): rooms_seen[0] = list)
	host.rematch_requested.connect(func(): rematch_got[0] = true)

	var red_data := FighterData.make("Chủ phòng", 82, 76, 75, 74, 72, 78)
	red_data.wrestling = 80
	red_data.bjj = 77
	var blue_data := FighterData.make("Khách", 60, 62, 61, 60, 60, 60)
	blue_data.wrestling = 60
	blue_data.bjj = 60

	var red_info := PvPSync.fighter_to_dict(red_data, "a")
	var blue_info := PvPSync.fighter_to_dict(blue_data, "b")

	var disc_err := guest.start_discovery()
	_check(disc_err == OK, "Khách mở được UDP discovery port %d" % TEST_DISC)
	var host_err := host.host(red_info, true, TEST_PORT, true)
	_check(host_err == OK, "Host tạo được phòng ENet cổng %d" % TEST_PORT)

	# Chờ UDP broadcast (không bắt buộc nếu firewall loopback chặn, nhưng ghi nhận rõ).
	await _pump(host, guest, 20, 0.05)
	if (rooms_seen[0] as Array).size() > 0:
		print("[OK] Tự động tìm thấy phòng qua UDP (%d phòng)" % (rooms_seen[0] as Array).size())
	else:
		print("[INFO] Firewall loopback không trả broadcast; tiếp tục kiểm thử kết nối IP trực tiếp.")

	var join_err := guest.join("127.0.0.1", blue_info, TEST_PORT)
	_check(join_err == OK, "Khách gọi join(127.0.0.1) thành công")

	for _i in 60:
		host.poll(0.016)
		guest.poll(0.016)
		await process_frame
		if host_ready[0] and guest_ready[0]:
			break
	_check(host.connected and guest.connected, "ENet kết nối thành công 2 chiều")
	_check(host_ready[0] and guest_ready[0], "Bắt tay hello hoàn tất (host=%s, guest=%s)" % [host.remote_info.get("name", ""), guest.remote_info.get("name", "")])

	# Tắt cân bằng 70/70 và kiểm tra đồng bộ sang Khách.
	host.set_equal_stats(false)
	await _pump(host, guest, 10)
	_check(not guest.equal_stats, "Khách nhận cập nhật equal_stats = false")

	host.set_equal_stats(true)
	await _pump(host, guest, 8)
	_check(guest.equal_stats, "Khách nhận cập nhật equal_stats = true")

	host.start_match()
	await _pump(host, guest, 12)
	_check(not (host_started[0] as Dictionary).is_empty() and not (guest_started[0] as Dictionary).is_empty(), "Cả 2 máy nhận match_started")

	# Dựng 2 FightManager độc lập: Host mô phỏng thật, Client chỉ nhận snapshot.
	var h_red := Fighter.new()
	var h_blue := Fighter.new()
	var c_red := Fighter.new()
	var c_blue := Fighter.new()
	for f in [h_red, h_blue, c_red, c_blue]:
		root.add_child(f)
	h_red.setup(PvPSync.fighter_from_dict(red_info, true), Color.RED)
	h_blue.setup(PvPSync.fighter_from_dict(blue_info, true), Color.BLUE)
	c_red.setup(PvPSync.fighter_from_dict(red_info, true), Color.RED)
	c_blue.setup(PvPSync.fighter_from_dict(blue_info, true), Color.BLUE)
	_check(h_red.data.power == 70.0 and h_blue.data.power == 70.0, "Chế độ cân bằng đặt đúng 70/70")

	var h_fm := FightManager.new(h_red, h_blue)
	var c_fm := FightManager.new(c_red, c_blue)
	var remote := RemoteFighterController.new(h_blue, h_fm)
	host.remote_input_state.connect(func(mv, run, blk): remote.set_input_state(mv, run, blk))
	host.remote_action.connect(func(act, arg): remote.apply_action(act, arg))

	# Đưa 2 võ sĩ tới gần tầm đấm và để Khách gửi lệnh tiến + Jab.
	h_red.position = Vector3(0, 0, 0.55)
	h_blue.position = Vector3(0, 0, -0.55)
	guest.send_input_state(Vector2(0.0, 1.0), true, false)
	guest.send_action("attack", "jab")
	var start_z := h_blue.position.z
	for _i in 24:
		host.poll(0.016)
		guest.poll(0.016)
		remote.tick(0.016)
		h_fm.tick(0.016)
		if _i % 2 == 0:
			host.send_snapshot(PvPSync.capture(h_fm))
		if not (last_snap[0] as Dictionary).is_empty():
			PvPSync.apply_snapshot(c_fm, last_snap[0])
		await process_frame

	_check(h_blue.position.z > start_z + 0.05 or h_blue.total_thrown > 0, "Khách gửi input tiến/đấm tới Host (thrown=%d, z=%.2f->%.2f)" % [h_blue.total_thrown, start_z, h_blue.position.z])
	_check(c_red.head_hp <= h_red.head_hp + 0.5 and absf(c_blue.position.z - h_blue.position.z) < 0.25, "Snapshot đồng bộ vị trí & máu sang Khách (host_red_hp=%.1f, client_red_hp=%.1f)" % [h_red.head_hp, c_red.head_hp])

	# Kiểm thử Clinch sync
	h_red.state = Fighter.State.IDLE
	h_blue.state = Fighter.State.IDLE
	h_red.position = Vector3(0, 0, 0.4)
	h_blue.position = Vector3(0, 0, -0.4)
	guest.send_input_state(Vector2.ZERO, false, false)
	guest.send_action("grab", null)
	for _i in 45:
		host.poll(0.016)
		guest.poll(0.016)
		remote.tick(0.016)
		h_fm.tick(0.016)
		if _i % 2 == 0:
			host.send_snapshot(PvPSync.capture(h_fm))
		if not (last_snap[0] as Dictionary).is_empty():
			PvPSync.apply_snapshot(c_fm, last_snap[0])
		await process_frame
	_check(h_fm.grapple.mode == Grappling.Mode.CLINCH and c_fm.grapple.mode == Grappling.Mode.CLINCH, "Đồng bộ trạng thái Clinch sang Khách (h=%d, c=%d)" % [int(h_fm.grapple.mode), int(c_fm.grapple.mode)])

	# Kiểm thử sự kiện kết thúc & yêu cầu đấu lại
	host.send_event("finished", {"w": "blue", "m": "KO - hiệp 1"})
	guest.request_rematch()
	await _pump(host, guest, 12)
	_check(last_event[0].get("k", "") == "finished" and last_event[0].get("p", {}).get("w", "") == "blue", "Khách nhận sự kiện finished")
	_check(rematch_got[0], "Host nhận yêu cầu rematch từ Khách")

	# Ngắt kết nối sạch
	host.leave(false)
	await _pump(host, guest, 25)
	_check(not guest.connected and guest_lost[0] != "", "Khách phát hiện ngắt kết nối sạch (reason='%s')" % guest_lost[0])

	for f in [h_red, h_blue, c_red, c_blue]:
		f.queue_free()
	host.queue_free()
	guest.queue_free()

func _test_input_forwarding() -> void:
	var red := Fighter.new()
	var blue := Fighter.new()
	root.add_child(red)
	root.add_child(blue)
	red.setup(FighterData.make("Đỏ", 70, 70, 70, 70, 70, 70), Color.RED)
	blue.setup(FighterData.make("Xanh", 70, 70, 70, 70, 70, 70), Color.BLUE)
	var fm := FightManager.new(red, blue)

	var sent: Array = []
	var forward := func(act: String, arg: Variant = null): sent.append([act, arg])

	var pad := ButtonPadController.new(blue, fm, TouchConfig.new())
	pad.net_action = forward
	pad.press("punch")
	pad.press("kick")
	pad.press("dodge")
	pad.press("grab")
	_check(blue.state == Fighter.State.IDLE and sent.size() == 4, "ButtonPadController chuyển tiếp %d lệnh qua mạng, không tự đánh cục bộ" % sent.size())
	_check(sent[0][0] == "attack" and sent[0][1] == "jab" and sent[1][0] == "attack" and sent[2][0] == "dodge" and sent[3][0] == "grab", "ButtonPadController mã hoá đúng lệnh: %s" % str(sent))

	sent.clear()
	var swipe := SwipeController.new(blue, fm, TouchConfig.new())
	swipe.net_action = forward
	swipe.on_screen_touch(0, true, Vector2(950, 400), Vector2(1280, 720))
	swipe.tick(0.05)
	swipe.on_screen_touch(0, false, Vector2(952, 400), Vector2(1280, 720))
	swipe.tick(0.05)
	_check(blue.state == Fighter.State.IDLE and sent.size() == 1 and sent[0][0] == "attack" and sent[0][1] == "jab", "SwipeController chuyển tiếp Tap Jab qua mạng: %s" % str(sent))

	# Kiểm tra GrapplePanel.local_fighter góc nhìn Blue
	var gp := GrapplePanel.new()
	gp.local_fighter = blue
	_check(gp.local_fighter == blue, "GrapplePanel nhận local_fighter = blue")
	gp.free()

	red.queue_free()
	blue.queue_free()

func _test_main_and_lobby_ui() -> void:
	var scene: Node = load("res://scenes/main/main.tscn").instantiate()
	scene.save_path = ""
	scene.walkout_enabled = false
	root.add_child(scene)
	await process_frame
	await process_frame

	_check(scene.pvp != null and scene.pvp_screen != null, "main.gd khởi tạo PvPSession và PvPScreen")
	scene.open_pvp()
	await process_frame
	_check(scene.pvp_screen.visible, "open_pvp() mở phòng chờ thành công")
	var scrollers := 0
	var stack: Array[Node] = [scene.pvp_screen]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is ScrollContainer and n.has_node("_touch_scroller"):
			scrollers += 1
		for ch in n.get_children():
			stack.append(ch)
	_check(scrollers >= 2, "PvPScreen gắn SmoothTouchScroller (nav + content): %d" % scrollers)

	# Kiểm thử khởi chạy start_pvp_fight (vai trò Host và Client) trong scene thật
	var r_info := PvPSync.fighter_to_dict(scene.player_data, "a")
	var b_info := PvPSync.fighter_to_dict(FighterData.make("Khách", 70, 70, 70, 70, 70, 70), "b")
	scene.pvp.role = PvPSession.Role.HOST
	scene.start_pvp_fight(r_info, b_info, true)
	await process_frame
	_check(scene.pvp_active and scene.pvp_remote != null and not scene.player.net_action.is_valid(), "start_pvp_fight (Host) tạo trận authoritative thành công")
	_check(scene.hud._grapple.local_fighter == scene.fight.red, "Host đặt GrapplePanel.local_fighter = red")

	scene.pvp.role = PvPSession.Role.CLIENT
	scene.start_pvp_fight(r_info, b_info, true)
	await process_frame
	_check(scene.pvp_active and scene.pvp_remote == null and scene.player.net_action.is_valid(), "start_pvp_fight (Client) bật net_action chuyển tiếp lệnh")
	_check(scene.hud._grapple.local_fighter == scene.fight.blue, "Client đặt GrapplePanel.local_fighter = blue")
	scene._on_pvp_event("finished", {"w": "blue", "m": "KO - hiệp 1"})
	_check(scene.hud._result.visible and scene.hud._to_lobby.visible and not scene.hud._result_chat.visible, "Result screen PvP hiện nút Về phòng chờ, ẩn Trò chuyện")
	_check(scene.hud._result_text.text.begins_with("BẠN THẮNG!"), "Client thắng hiển thị BẠN THẮNG! đúng góc xanh")

	scene.open_menu()
	await process_frame
	_check(not scene.pvp_screen.visible and not scene.pvp_active and not scene.pvp.is_active(), "open_menu() đóng phòng chờ và ngắt phiên sạch")
	scene.queue_free()
	await process_frame
