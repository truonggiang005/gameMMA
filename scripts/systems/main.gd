extends Node3D
## Điểm khởi động: dựng sàn đấu, tạo võ sĩ, camera và vòng lặp trận.

var fight: FightManager
var player: PlayerController
var ai: OpponentAI
var hud: Hud
var screen: FighterScreen
var training_screen: TrainingScreen
var chat_screen: ChatScreen
var tournament: TournamentService
var tournament_screen: TournamentScreen
var weigh_screen: WeighInScreen
var career: CareerService
var career_screen: CareerScreen
var touch_config: TouchConfig
var touch_settings_screen: TouchSettingsScreen
var touch_controls: TouchControls
var walkout: WalkoutDirector
var pvp: PvPSession
var pvp_screen: PvPScreen
var pvp_remote: RemoteFighterController
var pvp_active := false
var media_service: MediaDayService
var media_screen: MediaDayScreen
var _net_send_timer := 0.0
var _last_sent_block := false
var _last_sent_move := Vector2.ZERO
const NET_SEND_INTERVAL := 0.033
## Bật Walkout khi chơi thật (mặc định tắt ở chế độ headless để test chạy nhanh).
var walkout_enabled := DisplayServer.get_name() != "headless"
## Máu/thể lực đã khác mức đầy khi vào trận (chỉ để thông báo).
var readiness_notes: Array = []
## Độ khó đã chọn khi phải đi cân trước khi vào trận.
var _bout_level := "Thường"
## Mã trận giải đấu đang đấu / đang chuẩn bị; rỗng = đấu tự do.
var bout_id := ""
var _prep_bout := ""
var chat: ChatService
var ai_client: AIChatClient
## Điều khiển võ sĩ người chơi khi bật "đánh theo chỉ đạo".
var corner_ai: OpponentAI
var tracker: RoundTracker
var opponent_notes: Array = []
## Rỗng = không lưu. Tự đặt khi chạy game thật; test gán đường dẫn riêng.
var save_path := ""
var _save_queued := false
## Võ sĩ của người chơi: một đối tượng duy nhất cho mọi màn hình và trận đấu.
var player_data := _make_player()
var camera: Camera3D
var animator: CombatAnimator
var level := "Thường"
var style := "Cân bằng"

## tên: [đòn đứng (power, speed), wrestling, bjj, mức ưa vật]
const STYLES := {
	"Cân bằng": [55, 50, 55, 55, 0.18],
	"Đô vật": [52, 48, 72, 52, 0.45],
	"BJJ": [48, 48, 58, 75, 0.40],
	"Tay đấm": [66, 60, 42, 40, 0.04],
}

static func _make_player() -> FighterData:
	var data := FighterData.make("Bạn", 70, 70, 70, 70, 70, 70)
	data.wrestling = 70
	data.bjj = 70
	return data

func _ready() -> void:
	if MobileUI.is_mobile() and get_tree().root.theme == null:
		get_tree().root.theme = MobileUI.build_theme()
	PlayerController.register_inputs()
	_build_arena()
	camera = Camera3D.new()
	camera.fov = 52
	camera.position = Vector3(3.5, 3.0, 4.5)
	add_child(camera)
	camera.look_at(Vector3(0, 1, 0))
	hud = Hud.new()
	add_child(hud)
	hud.start_requested.connect(start_fight)
	hud.menu_requested.connect(open_menu)
	screen = FighterScreen.new()
	add_child(screen)
	screen.closed.connect(open_menu)
	screen.module_requested.connect(_on_career_navigate)
	hud.fighter_requested.connect(func(): screen.open(player_data))
	training_screen = TrainingScreen.new()
	add_child(training_screen)
	training_screen.closed.connect(open_menu)
	training_screen.module_requested.connect(_on_career_navigate)
	hud.training_requested.connect(func(): training_screen.open(player_data))
	_setup_saving()
	_setup_chat()
	_setup_tournament()
	_setup_weigh_in()
	_setup_career()
	_setup_media_day()
	_setup_pvp()
	MobileUI.badge_source = func():
		return MobileUI.compute_badges(career, tournament, chat, player_data)
	_setup_touch_controls()
	walkout = WalkoutDirector.new()
	add_child(walkout)
	walkout.finished.connect(_on_walkout_finished)
	open_menu()

func _setup_touch_controls() -> void:
	touch_config = TouchConfig.new()
	if save_path != "":
		touch_config.load_from(TouchConfig.DEFAULT_PATH)
	touch_config.changed.connect(func():
		if hud:
			hud.set_control_mode(touch_config.control_mode))
	hud.set_control_mode(touch_config.control_mode)
	touch_settings_screen = TouchSettingsScreen.new(touch_config)
	if save_path == "":
		touch_settings_screen.save_path = ""
	add_child(touch_settings_screen)
	touch_settings_screen.closed.connect(open_menu)
	touch_settings_screen.module_requested.connect(_on_career_navigate)
	hud.touch_settings_requested.connect(func():
		open_menu()
		touch_settings_screen.open(0))
	if MobileUI.is_mobile():
		touch_controls = TouchControls.new(self, touch_config)
		add_child(touch_controls)

func _setup_tournament() -> void:
	tournament = TournamentService.new(player_data)
	tournament_screen = TournamentScreen.new()
	add_child(tournament_screen)
	tournament_screen.closed.connect(open_menu)
	tournament_screen.module_requested.connect(_on_career_navigate)
	tournament_screen.fight_requested.connect(go_to_bout)
	tournament_screen.weigh_requested.connect(open_weigh_in)
	tournament_screen.prep_requested.connect(prepare_tournament_bout)
	tournament_screen.media_day_requested.connect(open_media_day)
	hud.tournament_requested.connect(func(): open_tournament())
	hud.titles_requested.connect(open_titles)

func _setup_career() -> void:
	career = CareerService.new(player_data, tournament, chat)
	career_screen = CareerScreen.new()
	add_child(career_screen)
	career_screen.setup(career)
	career_screen.closed.connect(open_menu)
	career_screen.navigate.connect(_on_career_navigate)
	hud.career_requested.connect(open_career)

func _setup_media_day() -> void:
	media_service = MediaDayService.new(player_data, career, tournament, chat)
	media_screen = MediaDayScreen.new()
	add_child(media_screen)
	media_screen.closed.connect(open_menu)
	media_screen.module_requested.connect(_on_career_navigate)
	media_screen.weigh_requested.connect(func(): open_weigh_in("weigh"))
	media_screen.fight_requested.connect(func(): _on_career_navigate("fight"))
	hud.media_day_requested.connect(open_media_day)

func open_media_day(demo_npc_id := "") -> void:
	open_menu()
	media_screen.open(media_service, demo_npc_id)

func open_titles() -> void:
	open_tournament()
	tournament_screen.tabs.current_tab = 5

func _setup_pvp() -> void:
	pvp = PvPSession.new()
	add_child(pvp)
	pvp_screen = PvPScreen.new()
	add_child(pvp_screen)
	pvp_screen.closed.connect(open_menu)
	pvp_screen.module_requested.connect(_on_career_navigate)
	pvp_screen.host_requested.connect(func(eq: bool):
		var info := PvPSync.fighter_to_dict(player_data, "a")
		pvp.host(info, eq)
		pvp_screen.refresh())
	pvp_screen.join_requested.connect(func(ip: String, port: int):
		var info := PvPSync.fighter_to_dict(player_data, "b")
		pvp.join(ip, info, port)
		pvp_screen.refresh())
	pvp_screen.equal_stats_toggled.connect(func(on: bool):
		pvp.set_equal_stats(on)
		pvp_screen.refresh())
	pvp_screen.start_requested.connect(func(): pvp.start_match())
	pvp_screen.leave_requested.connect(func():
		pvp.leave(false)
		pvp_screen.open(pvp, "Đã rời phòng."))
	pvp.match_started.connect(start_pvp_fight)
	pvp.peer_lost.connect(_on_pvp_peer_lost)
	pvp.remote_input_state.connect(func(mv: Vector2, run: bool, blk: bool):
		if pvp_remote:
			pvp_remote.set_input_state(mv, run, blk))
	pvp.remote_action.connect(func(act: String, arg: Variant):
		if pvp_remote:
			pvp_remote.apply_action(act, arg))
	pvp.snapshot_received.connect(_on_pvp_snapshot)
	pvp.event_received.connect(_on_pvp_event)
	pvp.rematch_requested.connect(func():
		if pvp.is_host() and pvp.connected:
			pvp.start_match())
	hud.pvp_requested.connect(func(): open_pvp())
	hud.lobby_requested.connect(func(): open_pvp())

func open_pvp(note := "") -> void:
	if walkout and walkout.active:
		walkout.cancel()
	if touch_controls:
		touch_controls.unbind_fight()
	pvp_active = false
	pvp_remote = null
	hud.set_grapple_local(null)
	chat.abort()
	chat_screen.close()
	_clear_fight()
	screen.close()
	training_screen.close()
	tournament_screen.close()
	if weigh_screen:
		weigh_screen.close()
	if career_screen:
		career_screen.close()
	if media_screen:
		media_screen.close()
	if touch_settings_screen:
		touch_settings_screen.close()
	bout_id = ""
	_prep_bout = ""
	hud.show_menu()
	pvp_screen.open(pvp, note)

func open_career(tab_index := -1) -> void:
	open_menu()
	career_screen.open_screen(tab_index)

func _on_career_navigate(target: String) -> void:
	open_menu()
	match target:
		"menu":
			pass
		"pvp":
			open_pvp()
		"media":
			open_media_day()
		"titles":
			open_titles()
		"career":
			career_screen.open_screen(0)
		"career_events":
			career_screen.open_screen(2)
		"career_week":
			career_screen.open_screen(3)
		"profile":
			screen.open(player_data)
		"profile_condition":
			screen.open(player_data)
			screen.tabs.current_tab = 1
		"training":
			training_screen.open(player_data)
		"tournament":
			open_tournament()
		"weigh":
			open_weigh_in()
		"weigh_recovery":
			open_weigh_in("recovery")
		"chat":
			chat_screen.open(chat)
		"settings":
			touch_settings_screen.open(0)
		"prep":
			var next := career.next_fight()
			if not next.is_empty():
				prepare_tournament_bout(next.bout.id)
		"fight":
			var next := career.next_fight()
			if next.is_empty():
				return
			var errors := tournament.check_player_bout(next.bout.id)
			if errors.is_empty():
				go_to_bout(next.bout.id, career_screen.level)
			else:
				career_screen.open_screen(3)
				career_screen.message.text = " ".join(errors)

## Xoá sự nghiệp hiện tại (có sao lưu) và bắt đầu lại trên đúng đối tượng đang dùng.
func new_career() -> void:
	if save_path != "" and FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(save_path, save_path + ".old-career.bak")
	var fresh := _make_player()
	player_data.from_dict(fresh.to_dict())
	save_now()

func _setup_weigh_in() -> void:
	weigh_screen = WeighInScreen.new()
	add_child(weigh_screen)
	weigh_screen.setup(tournament, chat)
	weigh_screen.closed.connect(open_menu)
	weigh_screen.module_requested.connect(_on_career_navigate)
	weigh_screen.fight_requested.connect(func(id): start_tournament_bout(id, _bout_level))
	hud.weigh_requested.connect(open_weigh_in)

func open_weigh_in(initial_phase := "prep") -> void:
	open_menu()
	weigh_screen.open_screen(initial_phase)

## Phải đạt cân ký chính thức trước khi vào trận của giải.
func go_to_bout(id: String, p_level := "Thường") -> bool:
	_bout_level = p_level
	if tournament.weighed_in(id):
		return start_tournament_bout(id, p_level)
	open_weigh_in()
	weigh_screen.show_phase("weigh")
	weigh_screen.message.text = "Cần cân ký chính thức trước khi vào trận."
	return false

func open_tournament() -> void:
	open_menu()
	tournament_screen.open(tournament)

## [tên đối thủ, hồ sơ đối thủ trong danh bạ]; rỗng nếu trận không hợp lệ.
func _bout_opponent(id: String) -> Array:
	var found := tournament.find_bout(id)
	if found.is_empty():
		return []
	var foe_id: String = found[1].blue if found[1].red == TournamentService.PLAYER else found[1].red
	var entry := PromotionDB.fighter(found[0].promotion, foe_id)
	return [] if entry.is_empty() else [entry.name, entry]

## Bàn chiến thuật với huấn luyện viên cho một trận của giải.
func prepare_tournament_bout(id: String) -> void:
	var foe := _bout_opponent(id)
	if foe.is_empty():
		return
	tournament_screen.close()
	_prep_bout = id
	chat.prepare(SimFighter.style(foe[1]), foe[0])
	chat_screen.open(chat, "coach")

func start_tournament_bout(id: String, p_level := "Thường") -> bool:
	if not tournament.check_player_bout(id).is_empty():
		return false
	var foe := _bout_opponent(id)
	if foe.is_empty():
		return false
	start_fight(p_level, SimFighter.style(foe[1]), id)
	return true

func _setup_chat() -> void:
	ai_client = AIChatClient.new()
	add_child(ai_client)
	if save_path != "":
		ai_client.load_config()
	chat = ChatService.new(player_data, ai_client)
	chat_screen = ChatScreen.new()
	add_child(chat_screen)
	chat_screen.module_requested.connect(_on_career_navigate)
	chat_screen.closed.connect(func():
		if _prep_bout != "":
			open_tournament()
		else:
			open_menu())
	chat_screen.start_requested.connect(func(l):
		if _prep_bout == "":
			start_fight(l, chat.state.fight.style)
		else:
			var id := _prep_bout
			if not go_to_bout(id, l) and not weigh_screen.visible:
				open_tournament()
				tournament_screen.message.text = " ".join(tournament.check_player_bout(id)))
	chat_screen.corner_confirmed.connect(_on_corner_confirmed)
	hud.chat_requested.connect(func(): chat_screen.open(chat))
	hud.prepare_requested.connect(func(s):
		chat.prepare(s)
		chat_screen.open(chat, "coach"))

## Test dựng scene bằng add_child nên không đụng vào file lưu của người chơi.
func _setup_saving() -> void:
	if save_path == "" and get_tree().current_scene == self:
		save_path = SaveManager.DEFAULT_PATH
	if save_path == "":
		return
	if SaveManager.load_fighter(player_data, save_path) == SaveManager.Result.NEWER:
		save_path = ""
		return
	for source in [player_data.profile, player_data.body_condition, player_data.body_weight, player_data.training, player_data.chat, player_data.tournament, player_data.career]:
		source.changed.connect(_queue_save)

## Gộp nhiều thay đổi trong cùng một khung hình thành một lần ghi.
func _queue_save() -> void:
	if not _save_queued:
		_save_queued = true
		save_now.call_deferred()
	_refresh_badges.call_deferred()

func _refresh_badges() -> void:
	if is_instance_valid(hud) and is_inside_tree():
		hud.update_badges(MobileUI.get_badges())

func _exit_tree() -> void:
	MobileUI.badge_source = Callable()

func save_now() -> void:
	_save_queued = false
	if save_path != "":
		SaveManager.save_fighter(player_data, save_path)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if touch_controls:
			touch_controls.cancel_all()
		save_now()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if touch_controls:
			touch_controls.cancel_all()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if touch_controls:
			touch_controls.cancel_all()
		# Nút Back của Android: đang hội ý thì không huỷ trận.
		if not (fight and fight.hold_rest):
			open_menu()

func open_menu() -> void:
	if walkout and walkout.active:
		walkout.cancel()
	if touch_controls:
		touch_controls.unbind_fight()
	pvp_active = false
	pvp_remote = null
	hud.set_grapple_local(null)
	if pvp and pvp.is_active():
		pvp.leave(false)
	if pvp_screen:
		pvp_screen.close()
	chat.abort()
	chat_screen.close()
	_clear_fight()
	screen.close()
	training_screen.close()
	tournament_screen.close()
	if weigh_screen:
		weigh_screen.close()
	if career_screen:
		career_screen.close()
	if media_screen:
		media_screen.close()
	if touch_settings_screen:
		touch_settings_screen.close()
	bout_id = ""
	_prep_bout = ""
	hud.show_menu()

func _clear_fight() -> void:
	if animator:
		animator.queue_free()
		animator = null
	if fight:
		fight.red.queue_free()
		fight.blue.queue_free()
		fight = null

func start_fight(p_level: String, p_style := "", p_bout := "") -> void:
	if pvp_active and p_level == "" and p_style == "":
		if pvp and pvp.connected:
			pvp.request_rematch()
		return
	if walkout and walkout.active:
		walkout.cancel()
	pvp_active = false
	pvp_remote = null
	hud.set_grapple_local(null)
	if pvp and pvp.is_active():
		pvp.leave(false)
	if pvp_screen:
		pvp_screen.close()
	var opponent := _bout_opponent(p_bout) if p_bout != "" else []
	bout_id = p_bout if not opponent.is_empty() else ""
	_prep_bout = ""
	tournament_screen.close()
	weigh_screen.close()
	if career_screen:
		career_screen.close()
	if media_screen:
		media_screen.close()
	if touch_settings_screen:
		touch_settings_screen.close()
	chat.abort()
	chat_screen.close()
	_clear_fight()
	screen.close()
	training_screen.close()
	if p_style != "":
		style = p_style
	if p_level != "":
		level = p_level
	var red := Fighter.new()
	var blue := Fighter.new()
	add_child(red)
	add_child(blue)
	red.look = "a"
	blue.look = {"Cân bằng": "b", "Đô vật": "b", "BJJ": "c", "Tay đấm": "c"}[style]
	# Trận sự nghiệp dùng thể trạng, chấn thương và thành quả tập luyện thật; đấu tập thì không.
	var ready := FightReadiness.build(player_data) if bout_id != "" else {}
	readiness_notes = ready.get("notes", [])
	red.setup(player_data if ready.is_empty() else ready.data, Color(0.8, 0.12, 0.12))
	if not ready.is_empty():
		FightReadiness.apply_start(red, ready.start)
	var s: Array = STYLES[style]
	chat.begin_fight(level, style, "" if opponent.is_empty() else opponent[0])
	var foe: FighterData
	if opponent.is_empty():
		var foe_name: String = chat.npc(chat.opponent_id(style)).name
		foe = FighterData.make("%s (%s)" % [foe_name, level], s[0], s[1], 50, 50, 50, 55)
		foe.wrestling = s[2]
		foe.bjj = s[3]
	else:
		foe = SimFighter.make(opponent[1])
	foe.profile.fighting_style = {
		"Cân bằng": FighterProfile.FightingStyle.MIXED_MARTIAL_ARTIST,
		"Đô vật": FighterProfile.FightingStyle.WRESTLER,
		"BJJ": FighterProfile.FightingStyle.BJJ,
		"Tay đấm": FighterProfile.FightingStyle.BOXER,
	}[style]
	blue.setup(foe, Color(0.12, 0.3, 0.8))
	fight = FightManager.new(red, blue)
	animator = CombatAnimator.new()
	add_child(animator)
	animator.bind(fight)
	if bout_id != "":
		fight.max_rounds = tournament.find_bout(bout_id)[1].rounds
	player = PlayerController.new(red, fight)
	if touch_controls:
		touch_controls.bind_fight(player, fight)
	ai = OpponentAI.new(blue, level)
	ai.fm = fight
	ai.grapple_pref = s[4]
	red.landed.connect(_on_landed)
	blue.landed.connect(_on_landed)
	fight.message.connect(hud.announce)
	fight.finished.connect(_on_finished)
	corner_ai = OpponentAI.new(red, Tactics.PLAYER_BASE_LEVEL)
	corner_ai.fm = fight
	_apply_plan()
	tracker = RoundTracker.new(fight)
	fight.round_ended.connect(_on_round_ended)
	hud.show_fight()
	var should_walkout := walkout != null and walkout_enabled and (touch_config == null or touch_config.walkout_enabled)
	if should_walkout:
		hud.set_fight_hud_visible(false)
		var label := "TRẬN ĐẤU GIẢI" if bout_id != "" else ("ĐẤU TỰ DO · " + style.to_upper())
		walkout.begin(fight, camera, style, label)
	else:
		hud.announce("FIGHT!")
		_update_camera(1.0)

func start_pvp_fight(red_info: Dictionary, blue_info: Dictionary, equal_stats: bool) -> void:
	if walkout and walkout.active:
		walkout.cancel()
	if touch_controls:
		touch_controls.unbind_fight()
	chat.abort()
	chat_screen.close()
	screen.close()
	training_screen.close()
	tournament_screen.close()
	if weigh_screen:
		weigh_screen.close()
	if career_screen:
		career_screen.close()
	if media_screen:
		media_screen.close()
	if touch_settings_screen:
		touch_settings_screen.close()
	if pvp_screen:
		pvp_screen.close()
	_clear_fight()
	bout_id = ""
	_prep_bout = ""
	pvp_active = true

	var red := Fighter.new()
	var blue := Fighter.new()
	add_child(red)
	add_child(blue)
	red.look = str(red_info.get("look", "a"))
	blue.look = str(blue_info.get("look", "b"))
	var rd := PvPSync.fighter_from_dict(red_info, equal_stats)
	var bd := PvPSync.fighter_from_dict(blue_info, equal_stats)
	if rd.display_name == bd.display_name:
		rd.display_name += " · Đỏ"
		bd.display_name += " · Xanh"
	red.setup(rd, Color(0.8, 0.12, 0.12))
	blue.setup(bd, Color(0.12, 0.3, 0.8))

	fight = FightManager.new(red, blue)
	animator = CombatAnimator.new()
	add_child(animator)
	animator.bind(fight)
	ai = null
	corner_ai = null
	tracker = null

	if pvp.is_host():
		player = PlayerController.new(red, fight)
		pvp_remote = RemoteFighterController.new(blue, fight)
		hud.set_grapple_local(red)
		red.landed.connect(_on_pvp_landed)
		blue.landed.connect(_on_pvp_landed)
		fight.message.connect(_on_pvp_message)
		fight.grapple.event.connect(_on_pvp_grapple_event)
		fight.finished.connect(_on_pvp_finished)
	else:
		player = PlayerController.new(blue, fight)
		player.net_action = func(act: String, arg: Variant = null): pvp.send_action(act, arg)
		pvp_remote = null
		hud.set_grapple_local(blue)
		red.landed.connect(_on_landed)
		blue.landed.connect(_on_landed)

	if touch_controls:
		touch_controls.bind_fight(player, fight)

	_net_send_timer = 0.0
	_last_sent_block = false
	_last_sent_move = Vector2.ZERO
	hud.show_fight()
	hud.show_tactic("Đấu 2 máy (LAN) · %s" % ("Bạn: Góc đỏ" if pvp.is_host() else "Bạn: Góc xanh"))
	hud.announce("FIGHT!")
	_update_camera(1.0)
	if pvp.is_host():
		pvp.send_snapshot(PvPSync.capture(fight))

func _on_pvp_landed(a: Fighter, m: MoveData, amount: float, zone: String, blocked: bool, counter: bool) -> void:
	_on_landed(a, m, amount, zone, blocked, counter)
	if pvp and pvp.is_host():
		pvp.send_event("landed", {
			"ar": a == fight.red,
			"mv": PvPSync.move_id_of(a),
			"tt": m.title,
			"am": roundf(amount * 10.0) / 10.0,
			"z": zone,
			"b": blocked,
			"c": counter,
		})

func _on_pvp_message(text: String) -> void:
	hud.announce(text)
	if pvp and pvp.is_host():
		pvp.send_event("message", {"t": text})

func _on_pvp_grapple_event(kind: String, actor: Fighter, info: Dictionary) -> void:
	if not (pvp and pvp.is_host()):
		return
	var packed := {"kind": str(info.get("kind", ""))}
	if info.has("top"):
		packed.tr = info.top == fight.red
		packed.pos = int(info.get("pos", 0))
		var an: Vector3 = info.get("anchor", Vector3.ZERO)
		packed.an = [an.x, an.y, an.z]
		packed.yw = float(info.get("yaw", 0.0))
		packed.sn = str(info.get("sub_name", ""))
		packed.acr = info.get("actor", fight.red) == fight.red
	pvp.send_event("grapple", {"k": kind, "ar": actor == fight.red, "i": packed})

func _on_pvp_finished(winner: Fighter, method: String) -> void:
	var wside := "" if winner == null else ("red" if winner == fight.red else "blue")
	if pvp and pvp.is_host():
		pvp.send_snapshot(PvPSync.capture(fight))
		pvp.send_event("finished", {"w": wside, "m": method})
	var title := "HOÀ"
	if winner:
		title = "BẠN THẮNG!" if winner == fight.red else "BẠN THUA"
	hud.show_tactic("")
	hud.show_result(title, method, fight.red, fight.blue, false, true)

func _on_pvp_snapshot(snap: Dictionary) -> void:
	if pvp_active and pvp and pvp.is_client() and fight:
		PvPSync.apply_snapshot(fight, snap)

func _on_pvp_event(kind: String, p: Dictionary) -> void:
	if not (pvp_active and pvp and pvp.is_client() and fight):
		return
	match kind:
		"landed":
			var a := fight.red if bool(p.get("ar", true)) else fight.blue
			var mv_id := str(p.get("mv", ""))
			var m: MoveData = a.moves[mv_id] if (mv_id != "" and a.moves.has(mv_id)) else MoveData.make(str(p.get("tt", "Đòn")), "rhand", 0.0, 0.0, 0.1, 0.1, 0.1, Vector3.ZERO)
			a.landed.emit(a, m, float(p.get("am", 0.0)), str(p.get("z", "head")), bool(p.get("b", false)), bool(p.get("c", false)))
		"message":
			hud.announce(str(p.get("t", "")))
		"grapple":
			var actor := fight.red if bool(p.get("ar", true)) else fight.blue
			var raw: Dictionary = p.get("i", {})
			var info := {"kind": str(raw.get("kind", ""))}
			if raw.has("tr"):
				var tr := bool(raw.get("tr", true))
				info.top = fight.red if tr else fight.blue
				info.bottom = fight.blue if tr else fight.red
				info.pos = int(raw.get("pos", 0))
				var an: Array = raw.get("an", [0.0, 0.0, 0.0])
				info.anchor = Vector3(float(an[0]), float(an[1]), float(an[2]))
				info.yaw = float(raw.get("yw", 0.0))
				info.sub_name = str(raw.get("sn", ""))
				info.actor = fight.red if bool(raw.get("acr", true)) else fight.blue
			fight.grapple.event.emit(str(p.get("k", "")), actor, info)
		"finished":
			var w := str(p.get("w", ""))
			var title := "HOÀ" if w == "" else ("BẠN THẮNG!" if w == "blue" else "BẠN THUA")
			hud.show_tactic("")
			hud.show_result(title, str(p.get("m", "")), fight.red, fight.blue, false, true)

func _on_pvp_peer_lost(reason: String) -> void:
	if pvp_active:
		open_pvp(reason)

func _on_walkout_finished() -> void:
	if fight == null:
		return
	if animator:
		animator.advance(0.0)
	hud.set_fight_hud_visible(true)
	hud.announce("FIGHT!")
	_update_camera(1.0)

func _on_landed(a: Fighter, m: MoveData, _amount: float, zone: String, blocked: bool, counter: bool) -> void:
	var where: String = {"head": "đầu", "body": "thân", "leg": "chân"}[zone]
	var note := " (bị đỡ)" if blocked else (" - PHẢN ĐÒN!" if counter else "")
	hud.feed("%s: %s vào %s%s" % [a.data.display_name, m.title, where, note])

func _on_finished(winner: Fighter, method: String) -> void:
	var title := "HOÀ"
	if winner:
		title = "BẠN THẮNG!" if winner == fight.red else "BẠN THUA"
	var result := "draw"
	if winner:
		result = "win" if winner == fight.red else "loss"
	chat.finish(result, method, tracker.summary())
	hud.show_tactic("")
	var from_tournament := bout_id != ""
	if from_tournament:
		_record_bout(winner, method)
	hud.show_result(title, method, fight.red, fight.blue, from_tournament)

## Người chơi luôn đứng góc đỏ trên sàn; trên Fight Card có thể là góc xanh.
func _record_bout(winner: Fighter, method: String) -> void:
	var b: Dictionary = tournament.find_bout(bout_id)[1]
	var player_is_red: bool = b.red == TournamentService.PLAYER
	var foe_id: String = b.blue if player_is_red else b.red
	var winner_id := "" if winner == null else (TournamentService.PLAYER if winner == fight.red else foe_id)
	var damage := [fight.red.total_damage, fight.blue.total_damage]
	if not player_is_red:
		damage.reverse()
	var hp := {"head_hp": fight.red.head_hp, "body_hp": fight.red.body_hp, "leg_hp": fight.red.leg_hp}
	if tournament.record_result(bout_id, winner_id, method, damage):
		var lost_by_ko := winner == fight.blue and (method.begins_with("KO") or method.begins_with("TKO"))
		career.apply_fight_injuries(hp, lost_by_ko)
	bout_id = ""

## Fight Plan -> hành vi của võ sĩ khi đánh theo chỉ đạo.
func _apply_plan() -> void:
	var plan: Dictionary = chat.state.fight.plan
	Tactics.apply(corner_ai, plan.tactic, plan.tempo, chat.state.fight.mental)
	_show_plan()

func _show_plan() -> void:
	var plan: Dictionary = chat.state.fight.plan
	hud.show_tactic("Chiến thuật: %s · %s" % [Tactics.title(plan.tactic), "Đánh theo chỉ đạo" if plan.auto else "Tự điều khiển"])

func _on_round_ended(_round: int) -> void:
	fight.hold_rest = true
	var summary := tracker.summary()
	opponent_notes = Tactics.adapt_opponent(ai, level, STYLES[style][4], summary)
	chat.open_corner(summary)
	tracker.reset()
	chat_screen.open_corner(chat)

func _on_corner_confirmed() -> void:
	_apply_plan()
	chat_screen.close()
	fight.end_corner()

func _unhandled_input(event: InputEvent) -> void:
	if walkout and walkout.active:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			walkout.skip()
		return
	if event.is_action_pressed("ui_cancel"):
		# Đang hội ý thì Esc không huỷ trận.
		if not (fight and fight.hold_rest):
			open_menu()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		toggle_auto()

func toggle_auto() -> void:
	if pvp_active:
		return
	if fight and fight.phase != FightManager.Phase.OVER and not chat_screen.visible:
		if touch_controls:
			touch_controls.cancel_all()
		chat.set_auto(not chat.state.fight.plan.auto)
		_show_plan()

func _physics_process(delta: float) -> void:
	if not fight:
		return
	if pvp_active:
		if pvp.is_host():
			if fight.phase == FightManager.Phase.FIGHT:
				player.tick(delta)
				if pvp_remote:
					pvp_remote.tick(delta)
			else:
				for f in [fight.red, fight.blue]:
					f.move_input = Vector2.ZERO
					f.want_block = false
			fight.tick(delta)
			_net_send_timer -= delta
			if _net_send_timer <= 0.0:
				_net_send_timer = NET_SEND_INTERVAL
				pvp.send_snapshot(PvPSync.capture(fight))
		else:
			if fight.phase == FightManager.Phase.FIGHT:
				player.tick(delta)
				_net_send_timer -= delta
				var blk := player.me.want_block
				var mv := player.me.move_input
				if blk != _last_sent_block or mv.distance_to(_last_sent_move) > 0.08 or _net_send_timer <= 0.0:
					_last_sent_block = blk
					_last_sent_move = mv
					_net_send_timer = NET_SEND_INTERVAL
					pvp.send_input_state(mv, player.me.running, blk)
		animator.advance(delta)
		hud.update_fight(fight, delta)
		_update_camera(delta * 6.0)
		return
	if walkout and walkout.active:
		walkout.advance(delta)
		return
	if fight.phase == FightManager.Phase.FIGHT:
		if chat.state.fight.plan.auto:
			corner_ai.tick(delta)
		else:
			player.tick(delta)
		ai.tick(delta)
		tracker.tick(delta)
	else:
		for f in [fight.red, fight.blue]:
			f.move_input = Vector2.ZERO
			f.want_block = false
	fight.tick(delta)
	animator.advance(delta)
	hud.update_fight(fight, delta)
	_update_camera(delta * 6.0)

## Camera bám theo hành động đang diễn ra (CombatAnimator đề xuất góc), chuyển góc mượt.
func _update_camera(weight: float) -> void:
	var goal := animator.camera_goal(camera.position, weight / 6.0)
	camera.position = camera.position.lerp(goal[0], goal[2] if weight < 1.0 else 1.0)
	camera.look_at(goal[1])

func _build_arena() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.04, 0.04, 0.07)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.62, 0.7)
	e.ambient_light_energy = 0.32
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 30, 0)
	sun.light_energy = 0.65
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.shadow_enabled = true
	add_child(sun)
	# Đèn viền từ phía sau để thấy rõ khối cơ.
	for spec in [[Vector3(-4, 3.5, -4), Color(0.55, 0.65, 1.0)], [Vector3(4, 3.0, 3.5), Color(1.0, 0.75, 0.55)]]:
		var lamp := OmniLight3D.new()
		lamp.position = spec[0]
		lamp.light_color = spec[1]
		lamp.light_energy = 0.65
		lamp.omni_range = 11.0
		add_child(lamp)
	_cylinder(5.0, 0.2, Vector3(0, -0.1, 0), Color(0.36, 0.36, 0.39), 8)
	_cylinder(1.4, 0.01, Vector3(0, 0.005, 0), Color(0.35, 0.12, 0.14), 8)
	_cylinder(12.0, 0.1, Vector3(0, -0.6, 0), Color(0.09, 0.09, 0.11), 32)
	# Lồng bát giác: 8 cột và 3 dây mỗi cạnh.
	for i in 8:
		var p := _corner(i)
		var q := _corner(i + 1)
		_cylinder(0.07, 1.7, p + Vector3(0, 0.85, 0), Color(0.1, 0.1, 0.1), 12)
		for h in [0.45, 1.0, 1.6]:
			var rail := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(p.distance_to(q), 0.035, 0.035)
			rail.mesh = box
			rail.position = (p + q) * 0.5 + Vector3(0, h, 0)
			rail.rotation.y = atan2(-(q - p).z, (q - p).x)
			add_child(rail)

func _corner(i: int) -> Vector3:
	var ang := TAU * (i + 0.5) / 8.0
	return Vector3(cos(ang), 0, sin(ang)) * 4.9

func _cylinder(r: float, h: float, pos: Vector3, c: Color, sides: int) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = sides
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mi.material_override = mat
	mi.position = pos
	if sides == 8:
		mi.rotation.y = TAU / 16.0
	add_child(mi)
