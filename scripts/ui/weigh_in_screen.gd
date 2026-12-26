class_name WeighInScreen
extends FighterScreen
## Chuẩn bị cân -> Cân ký chính thức -> Đối mặt -> Hồi phục -> Vào trận.
## Giao diện Mobile có thanh 4 bước rõ ràng, thẻ trạng thái và lối tắt đủ 8 module.

signal fight_requested(bout_id: String)

const PHASES := {"prep": "1. Chuẩn bị cân", "weigh": "2. Cân ký", "faceoff": "3. Đối mặt", "recovery": "4. Hồi phục"}
const REVEAL := {"weigh": 4.6, "faceoff": 3.8}
const WARN := Color(0.98, 0.45, 0.35)
const GOOD := Color(0.45, 0.85, 0.55)

var service: TournamentService
var chat: ChatService
var phase := "prep"
var stage: ActivityStage
var waiting := 0.0
var activity := "rest"
var result_text := ""
var _passed := false
var _panel: VBoxContainer
var _bar_row: HFlowContainer

func _ready() -> void:
	var mobile := MobileUI.is_mobile()
	var bg := ColorRect.new()
	bg.color = MobileUI.BG_DARK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	bg.add_child(root)
	MobileUI.apply_root_margins(root, get_viewport(), 14)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	_text(head, "CÂN KÝ", 30, ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "Quay lại", func(): closed.emit())
	_nav_bar = MobileUI.build_nav_bar(root, "weigh", func(t):
		if t == "weigh_recovery":
			show_phase("recovery")
		else:
			module_requested.emit(t))
	_bar_row = _row(root)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	root.add_child(columns)
	stage = ActivityStage.new()
	stage.custom_minimum_size = Vector2(400, 290) if mobile else Vector2(660, 440)
	if mobile:
		stage.size_flags_stretch_ratio = 0.85
	columns.add_child(stage)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if mobile:
		scroll.size_flags_stretch_ratio = 1.25
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	MobileUI.enable_touch_scroll(scroll, "vertical")
	_panel = VBoxContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_theme_constant_override("separation", 10)
	scroll.add_child(_panel)
	message = _text(root, "", 18, ACCENT)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func setup(p_service: TournamentService, p_chat: ChatService) -> void:
	service = p_service
	chat = p_chat
	data = service.data

func open_screen(initial_phase := "prep") -> void:
	visible = true
	message.text = ""
	show_phase(initial_phase)

func close() -> void:
	visible = false
	waiting = 0.0
	if stage:
		stage.set_active(false)

func _queue_refresh() -> void:
	if visible:
		refresh.call_deferred()

func show_phase(id: String) -> void:
	phase = id
	waiting = 0.0
	result_text = ""
	activity = {"prep": "light_cardio", "weigh": "scale_check", "faceoff": "faceoff", "recovery": "rest"}[id]
	refresh()

func _process(delta: float) -> void:
	if waiting <= 0.0 or not visible:
		return
	waiting -= delta
	if waiting <= 0.0:
		finish_scene()

func finish_scene() -> void:
	waiting = 0.0
	refresh()

func _bout() -> Dictionary:
	return service.next_player_bout()

func _opponent_name() -> String:
	var n := _bout()
	if n.is_empty():
		return ""
	return service.name_of(n.promotion, n.bout.blue if n.bout.red == TournamentService.PLAYER else n.bout.red)

## {name, min, max}: hạng của trận sắp tới, hoặc hạng trong hồ sơ.
func _limits() -> Dictionary:
	var n := _bout()
	if n.is_empty():
		return {"name": CLASSES[data.profile.weight_class], "min": 0.0, "max": data.body_weight.limit()}
	var d := PromotionDB.division(n.promotion, n.bout.division)
	return {"name": d.name, "min": float(d.min_kg), "max": float(d.max_kg)}

func _partner() -> Array:
	if activity != "faceoff":
		return []
	var n := _bout()
	var style: String = str(chat.state.fight.get("style", "Cân bằng"))
	if not n.is_empty():
		var foe: String = n.bout.blue if n.bout.red == TournamentService.PLAYER else n.bout.red
		style = SimFighter.style(PromotionDB.fighter(n.promotion, foe))
	return [{"Cân bằng": "b", "Đô vật": "b", "BJJ": "c", "Tay đấm": "c"}.get(style, "b"), Color(0.12, 0.3, 0.8)]

func _phase_done(id: String) -> bool:
	var n := _bout()
	if n.is_empty():
		return false
	var weighed := service.weighed_in(n.bout.id)
	match id:
		"prep":
			return data.body_weight.current() <= _limits().max + 0.001 or weighed
		"weigh":
			return weighed
		"faceoff":
			return chat.state.fight.get("used", {}).has("face_off") and chat.state.fight.get("opponent_name", "") == _opponent_name()
		"recovery":
			return weighed and bool(service.weigh_record(n.bout.id).get("recovered", false))
	return false

func refresh() -> void:
	if not visible:
		return
	for box in [_bar_row, _panel]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var nb := _bout()
	var step_dots := {"prep": 0, "weigh": 0, "faceoff": 0, "recovery": 0}
	if not nb.is_empty():
		var bid: String = nb.bout.id
		var weighed_now := service.weighed_in(bid)
		var over_now: bool = data.body_weight.current() > _limits().max + 0.001
		var opens_now := int(nb.event.day) - TournamentService.WEIGH_IN_DAYS_BEFORE
		if not weighed_now and over_now:
			step_dots["prep"] = 1
		elif not weighed_now and service.today() >= opens_now:
			step_dots["weigh"] = 1
		elif weighed_now and not _phase_done("faceoff"):
			step_dots["faceoff"] = 1
		elif weighed_now and not _phase_done("recovery"):
			step_dots["recovery"] = 1
	for id in PHASES:
		var done := _phase_done(id)
		var active: bool = id == phase
		var prefix := "✔ " if done and not active else ("▶ " if active else "")
		var kind := "nav_active" if active else ("success" if done else "default")
		var sb := _styled_btn(_bar_row, prefix + PHASES[id], kind, show_phase.bind(id))
		MobileUI.attach_badge(sb, int(step_dots.get(id, 0)))
	MobileUI.refresh_nav_bar(_nav_bar)
	# Chưa đạt cân thì không có cảnh đối mặt.
	if activity == "faceoff" and not _bout().is_empty() and not service.weighed_in(_bout().bout.id):
		activity = "rest"
	stage.play(activity, data, _partner())
	_tracking()
	if waiting > 0.0:
		_styled_btn(_panel, "Bỏ qua cảnh", "primary", finish_scene)
		return
	if result_text != "":
		var rc := MobileUI.card(_panel, GOOD if _passed else WARN)
		_text(rc, result_text, 20, GOOD if _passed else WARN).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	call("_%s_actions" % phase)

func _wrap(text: String, size: int, color := Color.WHITE) -> void:
	_text(_panel, text, size, color).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _wrap_in(parent: Node, text: String, size: int, color := Color.WHITE) -> void:
	_text(parent, text, size, color).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

# ---------- Bảng theo dõi ----------

func _tracking() -> void:
	var w := data.body_weight
	var c := data.body_condition
	var lim := _limits()
	var n := _bout()
	var over: float = w.current() - lim.max
	var tc := MobileUI.card(_panel, WARN if over > 0.001 else GOOD, MobileUI.BG_CARD, 10)
	if n.is_empty():
		_wrap_in(tc, "Chưa có trận trong giải: đang ở chế độ cân thử (không ghi kết quả).", 16, MobileUI.DIM)
	else:
		_wrap_in(tc, "Đối thủ: %s · thi đấu ngày %d (hôm nay ngày %d)" % [_opponent_name(), int(n.event.day), service.today()], 17, ACCENT)
	_wrap_in(tc, "Cân hiện tại: %.1f kg  |  Mục tiêu: %s" % [w.current(), "%.1f kg" % w.target() if w.has_target() else "chưa đặt"], 19)
	_wrap_in(tc, "Hạng %s (≤ %.1f kg) — %s" % [lim.name, lim.max, "còn phải giảm %.1f kg" % over if over > 0.001 else "✔ trong giới hạn"], 17, WARN if over > 0.001 else GOOD)
	if w.has_target():
		_bar(tc, "Tiến trình", w.progress())
	_bar(tc, "Năng lượng", c.get_energy())
	_bar(tc, "Mệt mỏi", c.get_fatigue(), 100.0 - c.get_fatigue())
	_bar(tc, "Thể trạng", c.get_physical_condition())
	for child in tc.get_children():
		if child is HBoxContainer:
			child.get_child(0).custom_minimum_size.x = 135 if MobileUI.is_mobile() else 100
			child.get_child(1).custom_minimum_size.x = 120
	_wrap_in(tc, RISKS[w.risk()][0], 16, RISKS[w.risk()][1])
	var injuries := c.get_active_injuries().map(func(i): return i.injury_name)
	if not injuries.is_empty():
		_wrap_in(tc, "⚠ Chấn thương: " + ", ".join(injuries), 16, WARN)
	_wrap_in(tc, "HLV: " + _coach_line(over), 16, Color(0.75, 0.85, 0.98))

## Nhận xét theo số liệu (luật game, không phải AI).
func _coach_line(over: float) -> String:
	if data.body_weight.risk() == FighterWeight.Risk.HIGH:
		return "Dừng lại. Cơ thể đang quá tải, nghỉ đã."
	if data.body_condition.get_fatigue() >= 60.0:
		return "Cậu mệt rồi, ưu tiên hồi phục."
	if over > 2.0:
		return "Còn nặng khá nhiều. Đi từng ngày, đừng dồn."
	if over > 0.001:
		return "Gần tới rồi, giữ nhịp."
	return "Cân ổn. Giữ sức cho trận đấu."

# ---------- Chuẩn bị ----------

func _prep_actions() -> void:
	var w := data.body_weight
	var ac := MobileUI.card(_panel, MobileUI.ACCENT, MobileUI.BG_CARD, 10)
	_title(ac, "Bước 1: Đưa cân về giới hạn hạng")
	var row1 := _row(ac)
	_styled_btn(row1, "Đặt mục tiêu = giới hạn hạng", "info", func():
		if w.set_target(_limits().max):
			message.text = "Mục tiêu: %.1f kg." % w.target()
		refresh())
	_styled_btn(row1, "Kiểm tra cân", "default", func():
		activity = "scale_check"
		message.text = "Bàn cân: %.1f kg." % w.current()
		refresh())
	var methods := _options(ac, METHODS, _method)
	methods.item_selected.connect(func(i): _method = i)
	var row2 := _row(ac)
	_styled_btn(row2, "Ép cân 1 ngày", "primary", cut)
	_styled_btn(row2, "Tập thể lực nhẹ (30 phút)", "default", light_session)
	_styled_btn(row2, "Nghỉ ngơi (1 ngày)", "success", rest)
	if w.current() <= _limits().max + 0.001:
		_styled_btn(ac, "Đã đủ cân → Sang Bước 2: Cân ký", "success", show_phase.bind("weigh"))
	_wrap_in(ac, "Ép cân ở đây là cơ chế game đã giản lược, không phải hướng dẫn giảm cân ngoài đời.", 14, MobileUI.DIM)

func cut() -> void:
	if not data.career.can_cut(int(data.training.day)):
		message.text = "Hôm nay đã ép cân. Nghỉ một ngày rồi ép tiếp."
		return
	var lost := data.body_weight.cut_day(_method)
	if lost > 0.0:
		data.career.daily["cut"] = int(data.training.day)
	activity = "light_cardio" if lost > 0.0 else activity
	message.text = "Đã giảm %.1f kg." % lost if lost > 0.0 else "Hãy đặt mục tiêu thấp hơn cân nặng hiện tại."
	refresh()

## Đi qua Training System: cùng công thức, giới hạn buổi/ngày và chấn thương.
func light_session() -> void:
	var r := data.training.perform("cardio", TrainingConfig.Intensity.LIGHT, 30)
	if r.ok:
		activity = "light_cardio"
		message.text = "Xong buổi nhẹ: năng lượng -%.0f, mệt mỏi +%.0f, cân %.2f kg." % [r.entry.energy, r.entry.fatigue, r.entry.weight]
	else:
		message.text = r.reason
	refresh()

func rest() -> void:
	var c := data.body_condition
	var before := [c.get_energy(), c.get_fatigue()]
	data.training.rest()
	activity = "rest"
	message.text = "Nghỉ một ngày: năng lượng +%.0f, mệt mỏi -%.0f." % [c.get_energy() - before[0], before[1] - c.get_fatigue()]
	refresh()

# ---------- Cân ký ----------

func _weigh_actions() -> void:
	var n := _bout()
	var ac := MobileUI.card(_panel, MobileUI.ACCENT)
	_title(ac, "Bước 2: Cân ký chính thức")
	if n.is_empty():
		_styled_btn(ac, "Cân thử", "primary", weigh)
		return
	if service.weighed_in(n.bout.id):
		_wrap_in(ac, "✔ Đã ĐẠT CÂN: %.1f kg." % float(service.weigh_record(n.bout.id).weight), 19, GOOD)
		_styled_btn(ac, "Sang Bước 3: Đối mặt →", "success", show_phase.bind("faceoff"))
		return
	var opens := int(n.event.day) - TournamentService.WEIGH_IN_DAYS_BEFORE
	if service.today() < opens:
		_wrap_in(ac, "Cân ký mở từ ngày %d (hôm nay ngày %d)." % [opens, service.today()], 17, MobileUI.INFO)
		_styled_btn(ac, "Nghỉ đến ngày cân ký (ngày %d)" % opens, "info", func():
			service.wait_until(opens)
			refresh())
		return
	_styled_btn(ac, "BƯỚC LÊN CÂN KÝ CHÍNH THỨC", "primary", weigh)

func weigh() -> void:
	var n := _bout()
	var lim := _limits()
	var kg := data.body_weight.current()
	if n.is_empty():
		_passed = kg <= lim.max + 0.001
	else:
		var r := service.official_weigh_in(n.bout.id)
		if not r.ok:
			message.text = r.reason
			return
		_passed = r.passed
		chat.note_weigh_in(r.record, _opponent_name())
	result_text = "Cân thực tế %.1f kg · Giới hạn %.1f kg\n%s" % [kg, lim.max, "ĐẠT CÂN" if _passed else "KHÔNG ĐẠT CÂN"]
	if not _passed and not n.is_empty():
		result_text += "\nĐã ghi lần cân. Chưa được thi đấu; giảm thêm ở Bước 1 rồi cân lại."
	activity = "weigh_official" if _passed else "weigh_fail"
	stage.activity = ""
	waiting = REVEAL.weigh
	refresh()

# ---------- Đối mặt ----------

func _faceoff_actions() -> void:
	var n := _bout()
	var ac := MobileUI.card(_panel, MobileUI.ACCENT)
	_title(ac, "Bước 3: Đối mặt đối thủ")
	if not n.is_empty():
		var foe_id: String = n.bout.blue if n.bout.red == TournamentService.PLAYER else n.bout.red
		var vs_row := HBoxContainer.new()
		vs_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vs_row.alignment = BoxContainer.ALIGNMENT_CENTER
		vs_row.add_theme_constant_override("separation", 14)
		ac.add_child(vs_row)
		vs_row.add_child(FighterPortrait.create_for_player(data, 82 if MobileUI.is_mobile() else 68, FighterPortrait.RING_RED, service.title(n.promotion, n.bout.division).holder == TournamentService.PLAYER))
		if bool(n.bout.title):
			var belt := BeltBadge.new().configure(PromotionDB.division(n.promotion, n.bout.division).get("name", "LC"), "", 0, false, false)
			belt.custom_minimum_size = Vector2(150, 56)
			vs_row.add_child(belt)
		else:
			_text(vs_row, "VS", 26, MobileUI.GOLD)
		vs_row.add_child(FighterPortrait.create_for_corner(n.promotion, foe_id, data, service.title(n.promotion, n.bout.division).holder == foe_id, 82 if MobileUI.is_mobile() else 68, FighterPortrait.RING_BLUE))
		_styled_btn(ac, "Mở Media Day & Trash Talk →", "info", func(): module_requested.emit("media"))
	if not n.is_empty() and not service.weighed_in(n.bout.id):
		_wrap_in(ac, "Đối mặt chỉ mở sau khi đạt cân ở Bước 2.", 17, WARN)
		_styled_btn(ac, "Quay lại Bước 2: Cân ký", "primary", show_phase.bind("weigh"))
		return
	if not n.is_empty():
		var foe: String = n.bout.blue if n.bout.red == TournamentService.PLAYER else n.bout.red
		chat.prepare(SimFighter.style(PromotionDB.fighter(n.promotion, foe)), _opponent_name())
	if chat.phase() != "pre":
		_wrap_in(ac, "Đối mặt thử. Dùng “Chuẩn bị trận đấu” ở menu hoặc vào từ Giải đấu để gặp đúng đối thủ.", 16, MobileUI.DIM)
		return
	if chat.state.fight.used.has("face_off"):
		_wrap_in(ac, "✔ Đã hoàn tất đối mặt.", 18, GOOD)
		_styled_btn(ac, "Sang Bước 4: Hồi phục →", "success", show_phase.bind("recovery"))
		return
	var row := _row(ac)
	for id in ChatService.STANCES:
		_styled_btn(row, ChatService.STANCES[id].title, "primary" if id == "confident" else "default", choose_stance.bind(id))

func choose_stance(id: String) -> void:
	var r := chat.face_off(id)
	if r.ok:
		var who := _opponent_name() if _opponent_name() != "" else str(chat.npc(chat.current_opponent()).get("name", "Đối thủ"))
		message.text = r.text + ("  %s: “%s”" % [who, r.reply] if r.reply != "" else "  %s nhìn thẳng lại, không đáp." % who)
	refresh()

# ---------- Hồi phục ----------

func _recovery_actions() -> void:
	var n := _bout()
	var ac := MobileUI.card(_panel, MobileUI.GOOD)
	_title(ac, "Bước 4: Hồi phục & Vào trận")
	if n.is_empty() or not service.weighed_in(n.bout.id):
		_wrap_in(ac, "Hồi phục sau cân mở khi đã đạt cân chính thức ở Bước 2.", 17, WARN)
		_styled_btn(ac, "Nghỉ ngơi (1 ngày)", "success", rest)
		return
	if not service.weigh_record(n.bout.id).recovered:
		_wrap_in(ac, "Bù nước ngay để hồi cân, tăng năng lượng và giảm mệt mỏi trước trận.", 17)
		_styled_btn(ac, "BÙ NƯỚC, ĂN UỐNG VÀ NGHỈ", "success", recover)
		return
	_wrap_in(ac, "✔ Đã hồi phục sau cân.", 18, GOOD)
	if service.today() < int(n.event.day):
		_styled_btn(ac, "Nghỉ đến ngày thi đấu (ngày %d)" % int(n.event.day), "info", func():
			service.wait_until(int(n.event.day))
			refresh())
	else:
		_styled_btn(ac, "VÀO TRẬN NGAY!", "primary", func(): fight_requested.emit(n.bout.id))

func recover() -> void:
	var r := service.recover_after_weigh_in(_bout().bout.id)
	if r.ok:
		activity = "rehydrate"
		message.text = "Hồi phục: cân +%.1f kg, năng lượng +%.0f, mệt mỏi -%.0f." % [r.regained, r.energy, r.fatigue]
	else:
		message.text = r.reason
	refresh()
