class_name MediaDayScreen
extends CanvasLayer
## Màn hình Media Day & Trash Talk như thật:
##   1. Họp báo (3 câu hỏi với phóng viên Thu Hà)
##   2. Khẩu chiến trực tiếp (Trash Talk 3 hiệp mặt đối mặt)
##   3. Chụp ảnh & Face-Off (Staredown + hiệu ứng flash máy ảnh)
##   4. Bản tin truyền thông & Thưởng Hype / PPV / Danh tiếng

signal closed
signal module_requested(target: String)
signal weigh_requested
signal fight_requested

const STAGE_LABELS := {
	"press": "1. Họp báo",
	"trashtalk": "2. Trash Talk",
	"faceoff": "3. Face-Off",
	"recap": "4. Bản tin",
}
const TONE_LABELS := {
	"confident": ["TỰ TIN", "primary"],
	"respect": ["TÔN TRỌNG", "success"],
	"provoke": ["KHIÊU KHÍCH", "danger"],
	"calm": ["LẠNH LÙNG", "info"],
	"ko_call": ["HỨA KO", "primary"],
	"skill": ["CHÊ KỸ NĂNG", "danger"],
	"mind_game": ["ĐÁNH TÂM LÝ", "danger"],
	"legacy": ["NGẠO MẠN", "primary"],
}

var service: MediaDayService
var _nav_bar: ScrollContainer
var _stage_bar: HFlowContainer
var _content: VBoxContainer
var _status: Label
var _flash: ColorRect
var _flash_alpha := 0.0
var _npc_picker: OptionButton
var _selected_demo := "opp_wrestler"

func _init() -> void:
	layer = 3
	visible = false

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.07)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	bg.add_child(root)
	MobileUI.apply_root_margins(root, get_viewport(), 14)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	root.add_child(head)
	_text(head, "MEDIA DAY & TRASH TALK", 28, MobileUI.ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(head, "Quay lại", func(): closed.emit(), "default", 132 if MobileUI.is_mobile() else 104)

	_nav_bar = MobileUI.build_nav_bar(root, "media", func(t): module_requested.emit(t))

	_stage_bar = HFlowContainer.new()
	_stage_bar.add_theme_constant_override("h_separation", 8)
	_stage_bar.add_theme_constant_override("v_separation", 6)
	root.add_child(_stage_bar)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	MobileUI.enable_touch_scroll(scroll, "vertical")

	_content = VBoxContainer.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	scroll.add_child(_content)

	_status = _text(root, "", 15, MobileUI.GOLD)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Lớp flash máy ảnh phóng viên (không chặn chạm)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func open(p_service: MediaDayService, demo_npc_id := "") -> void:
	service = p_service
	if demo_npc_id != "":
		_selected_demo = demo_npc_id
	service.begin(demo_npc_id)
	visible = true
	refresh()

func close() -> void:
	visible = false

func _process(delta: float) -> void:
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.8)
		_flash.color = Color(1.0, 0.98, 0.92, _flash_alpha * 0.65)

func _trigger_flash(strength: float) -> void:
	_flash_alpha = clampf(strength, 0.2, 1.0)

func _clear(node: Node) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()

func refresh() -> void:
	if _content == null or service == null:
		return
	_clear(_stage_bar)
	_clear(_content)
	MobileUI.refresh_nav_bar(_nav_bar)

	# Thanh tiến trình 4 chặng + độ nóng Hype
	var stages := ["press", "trashtalk", "faceoff", "recap"]
	var cur_i := stages.find(service.stage)
	for i in stages.size():
		var k: String = stages[i]
		var prefix := "✔ " if i < cur_i else ("▶ " if i == cur_i else "")
		var b := _btn(_stage_bar, prefix + STAGE_LABELS[k], func(): pass, "nav_active" if i == cur_i else ("success" if i < cur_i else "default"))
		b.disabled = (i != cur_i)
		b.custom_minimum_size = Vector2(140 if MobileUI.is_mobile() else 112, MobileUI.btn_height(34))

	_build_hype_banner()

	match service.stage:
		"press":
			_build_press()
		"trashtalk":
			_build_trashtalk()
		"faceoff":
			_build_faceoff()
		_:
			_build_recap()

	if service.bout_id == "":
		_status.text = "Chế độ giao lưu với NPC (%s) — hãy đăng ký giải / nhận kèo để kiếm tiền thưởng Media Day thật!" % service.opponent_name
	elif service.last_reaction != "":
		_status.text = service.last_reaction
	else:
		_status.text = "Nội dung họp báo & khẩu chiến là mô phỏng trong game."

func _opp_portrait(sz: int) -> FighterPortrait:
	if service.is_real_fighter:
		return FighterPortrait.create_for_lc(service.opponent_entry, sz, FighterPortrait.RING_BLUE, service.is_title_bout and service.tournament.title(service.promotion_id, service.opponent_entry.get("division", "")).holder == service.opponent_id)
	return FighterPortrait.create_for_npc(service.opponent_entry, sz, FighterPortrait.RING_BLUE)

func _build_hype_banner() -> void:
	var c := MobileUI.card(_content, MobileUI.GOLD if service.is_title_bout else MobileUI.ACCENT, Color(0.09, 0.08, 0.14, 0.96), 12)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	c.add_child(row)
	var me_champ: bool = service.is_real_fighter and service.tournament.title(service.promotion_id, service.opponent_entry.get("division", "")).holder == TournamentService.PLAYER
	row.add_child(FighterPortrait.create_for_player(service.data, 64 if MobileUI.is_mobile() else 54, FighterPortrait.RING_RED, me_champ))
	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var title := "%s  VS  %s%s" % [service.data.display_name, service.opponent_name, "  ★ TRANH ĐAI LC" if service.is_title_bout else ""]
	_text(mid, title, 18, MobileUI.GOLD if service.is_title_bout else Color.WHITE)
	var h_lbl := "Độ nóng trận đấu (HYPE): %d%%  ·  %s" % [service.hype, "RỰC CHÁY!" if service.hype >= 75 else ("RẤT NÓNG" if service.hype >= 50 else ("ĐANG TĂNG" if service.hype >= 30 else "BÌNH THƯỜNG"))]
	_text(mid, h_lbl, 14, MobileUI.ACCENT if service.hype >= 50 else MobileUI.INFO)
	var pb := ProgressBar.new()
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.show_percentage = false
	pb.max_value = 100.0
	pb.value = float(service.hype)
	pb.custom_minimum_size.y = MobileUI.bar_height(14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.96, 0.30, 0.14) if service.hype >= 65 else Color(0.98, 0.72, 0.22)
	fill.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("fill", fill)
	mid.add_child(pb)
	row.add_child(_opp_portrait(64 if MobileUI.is_mobile() else 54))

	if service.bout_id == "" and service.stage == "press" and service.press_index == 0:
		var pick_row := HBoxContainer.new()
		pick_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pick_row.add_theme_constant_override("separation", 8)
		c.add_child(pick_row)
		_text(pick_row, "Đổi đối thủ giao lưu:", 14, MobileUI.DIM)
		var opps := service.chat.npcs.filter(func(n): return n.role == "opponent")
		_npc_picker = OptionButton.new()
		_npc_picker.custom_minimum_size.y = MobileUI.btn_height(36)
		for o in opps:
			_npc_picker.add_item("%s (%s)" % [o.name, o.style])
			_npc_picker.set_item_metadata(_npc_picker.item_count - 1, o.id)
			if o.id == service.opponent_id:
				_npc_picker.select(_npc_picker.item_count - 1)
		_npc_picker.item_selected.connect(func(i):
			_selected_demo = str(_npc_picker.get_item_metadata(i))
			service.begin(_selected_demo)
			refresh())
		pick_row.add_child(_npc_picker)

func _build_press() -> void:
	var c := MobileUI.card(_content, MobileUI.INFO)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	c.add_child(row)
	var rep := service.chat.npc("reporter")
	row.add_child(FighterPortrait.create_for_npc(rep, 88 if MobileUI.is_mobile() else 74, Color(0.76, 0.28, 0.52)))
	var qbox := VBoxContainer.new()
	qbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(qbox)
	_text(qbox, "HỌP BÁO TRƯỚC TRẬN · CÂU %d / %d" % [service.press_index + 1, service.questions.size()], 14, MobileUI.INFO)
	_text(qbox, "Thu Hà (Phóng viên):", 15, Color(0.95, 0.72, 0.86))
	_text(qbox, "“" + service.current_question_text() + "”", 19, Color.WHITE)

	var choices: Array = service.current_question().get("choices", [])
	var ac := MobileUI.card(_content, Color(1, 1, 1, 0.14))
	_text(ac, "CHỌN CÂU TRẢ LỜI TRƯỚC ỐNG KÍNH", 15, MobileUI.GOLD)
	for i in choices.size():
		var ch: Dictionary = choices[i]
		var tone_meta: Array = TONE_LABELS.get(str(ch.get("tone", "calm")), ["ĐÁP", "default"])
		var label := "[%s] %s   (Hype %+d · Đối đầu %+d)" % [tone_meta[0], service._fill(str(ch.text)), int(ch.get("hype", 0)), int(ch.get("rivalry", 0))]
		var b := _btn(ac, label, func():
			service.answer_press(i)
			_trigger_flash(service.last_flash)
			refresh(), tone_meta[1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_build_transcript()

func _build_trashtalk() -> void:
	var rnd := service.current_talk_round()
	var c := MobileUI.card(_content, MobileUI.WARN)
	_text(c, str(rnd.get("prompt", "KHẨU CHIẾN TRỰC TIẾP")), 17, MobileUI.WARN)
	_text(c, "Hiệp %d / 3 — Mỗi câu nói đều đẩy nhiệt độ trận đấu và tác động tâm lý trước giờ G!" % (service.talk_index + 1), 14, MobileUI.DIM)

	if service.is_real_fighter:
		_text(c, "Lưu ý: đối đáp của võ sĩ LC là lời thoại thi đấu mô phỏng trung tính trong game.", 13, MobileUI.DIM)

	_build_transcript(4)

	var ac := MobileUI.card(_content, MobileUI.ACCENT)
	_text(ac, "NÓI GÌ VỚI %s?" % service.opponent_name.to_upper(), 15, MobileUI.GOLD)
	var opts: Array = rnd.get("options", [])
	for i in opts.size():
		var op: Dictionary = opts[i]
		var meta: Array = TONE_LABELS.get(str(op.get("angle", "calm")), ["ĐÁP", "default"])
		var label := "[%s] %s   (Hype %+d · Đối đầu %+d)" % [meta[0], service._fill(str(op.text)), int(op.get("hype", 0)), int(op.get("rivalry", 0))]
		var b := _btn(ac, label, func():
			service.send_trashtalk(i)
			_trigger_flash(service.last_flash)
			refresh(), meta[1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _build_faceoff() -> void:
	var stage_card := MobileUI.card(_content, MobileUI.GOLD if service.is_title_bout else MobileUI.ACCENT, Color(0.06, 0.05, 0.09, 0.98), 16)
	_text(stage_card, "CHỤP ẢNH & FACE-OFF (STAREDOWN)", 18, MobileUI.GOLD)

	var duel := HBoxContainer.new()
	duel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	duel.alignment = BoxContainer.ALIGNMENT_CENTER
	duel.add_theme_constant_override("separation", 20 if MobileUI.is_mobile() else 36)
	stage_card.add_child(duel)

	var p_sz := 124 if MobileUI.is_mobile() else 142
	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	duel.add_child(left)
	left.add_child(FighterPortrait.create_for_player(service.data, p_sz, FighterPortrait.RING_RED, false))
	_text(left, service.data.display_name, 16, Color(1.0, 0.45, 0.40)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	duel.add_child(mid)
	if service.is_title_bout:
		var div_lbl: String = str(PromotionDB.division(service.promotion_id, service.opponent_entry.get("division", "")).get("name", "LC"))
		var belt := BeltBadge.new().configure(div_lbl, "", 0, false, false)
		belt.custom_minimum_size = Vector2(180 if MobileUI.is_mobile() else 210, 74)
		mid.add_child(belt)
	else:
		var vs := _text(mid, "VS", 36, MobileUI.GOLD)
		vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hype_mid := _text(mid, "HYPE %d%%" % service.hype, 15, MobileUI.ACCENT)
	hype_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var right := VBoxContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	duel.add_child(right)
	right.add_child(_opp_portrait(p_sz))
	_text(right, service.opponent_name, 16, Color(0.45, 0.72, 1.0)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var ac := MobileUI.card(_content, MobileUI.INFO)
	_text(ac, "CHỌN THÁI ĐỘ KHI ĐỐI MẶT TRƯỚC ỐNG KÍNH", 15, MobileUI.INFO)
	for pose in service.faceoff_poses():
		var kind := "danger" if pose.id == "heated" else ("success" if pose.id == "respect" else ("primary" if pose.id == "smirk" else "info"))
		var b := _btn(ac, "%s — %s  (Hype %+d · Đối đầu %+d)" % [pose.title, pose.desc, int(pose.hype), int(pose.rivalry)], func():
			service.perform_faceoff(str(pose.id))
			_trigger_flash(service.last_flash)
			refresh(), kind)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _build_recap() -> void:
	if service.committed and service.headlines.is_empty():
		service.load_saved_recap()
	var c := MobileUI.card(_content, MobileUI.GOLD)
	_text(c, "BẢN TIN TRUYỀN THÔNG SAU MEDIA DAY", 20, MobileUI.GOLD)
	_text(c, "Hype cuối cùng: %d%%  ·  Danh tiếng +%d  ·  Đối đầu %+d" % [service.hype, maxi(0, service.fame_gain / 2 if service.bout_id != "" else service.fame_gain), service.rivalry_gain], 17, MobileUI.GOOD)
	if service.bout_id != "":
		_text(c, "Thưởng truyền thông / PPV nhận ngay: %s" % CareerService.money_text(service.bonus_money), 18, MobileUI.GOLD)
	else:
		_text(c, "Trận giao lưu NPC: không cộng tiền, chỉ cập nhật tâm lý & quan hệ.", 15, MobileUI.DIM)

	if not service.headlines.is_empty():
		var hc := MobileUI.card(_content, MobileUI.ACCENT, Color(0.11, 0.09, 0.08, 0.96))
		_text(hc, "TIÊU ĐỀ BÁO CHÍ & MẠNG XÃ HỘI", 15, MobileUI.ACCENT)
		for h in service.headlines:
			_text(hc, "• " + str(h), 16, Color.WHITE)

	if not service.mental_delta.is_empty():
		var parts: Array[String] = []
		for k in service.mental_delta:
			var v := int(service.mental_delta[k])
			if v != 0 and ChatService.MENTAL_NAMES.has(k):
				parts.append("%s %+d" % [ChatService.MENTAL_NAMES[k], v])
		if not parts.is_empty():
			var mc := MobileUI.card(_content, MobileUI.INFO)
			_text(mc, "Ảnh hưởng tâm lý trước trận: " + "  ·  ".join(parts), 15, MobileUI.INFO)

	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 10)
	actions.add_theme_constant_override("v_separation", 8)
	_content.add_child(actions)
	if service.bout_id != "":
		_btn(actions, "Sang Cân ký →", func(): weigh_requested.emit(), "primary")
		_btn(actions, "Mở Sự nghiệp / Tuần thi đấu", func(): module_requested.emit("career_week"), "info")
	else:
		_btn(actions, "Chơi lại Media Day", func():
			service.begin(_selected_demo)
			refresh(), "primary")
		_btn(actions, "Mở Giải đấu / Đăng ký trận", func(): module_requested.emit("tournament"), "success")

func _build_transcript(max_items := 6) -> void:
	if service.talk_log.is_empty():
		return
	var tc := MobileUI.card(_content, Color(1, 1, 1, 0.10), Color(0.07, 0.08, 0.11, 0.95), 10)
	_text(tc, "DIỄN BIẾN VỪA QUA", 14, MobileUI.DIM)
	var slice := service.talk_log.slice(maxi(0, service.talk_log.size() - max_items))
	for item in slice:
		var sp := str(item.speaker)
		var col := MobileUI.ACCENT if sp == "player" else (Color(0.55, 0.78, 1.0) if sp == "opp" else Color(0.95, 0.72, 0.86))
		var prefix := "Bạn: " if sp == "player" else (service.opponent_name + ": " if sp == "opp" else "")
		var txt := prefix + str(item.text)
		if str(item.badge) != "":
			txt += "   [" + str(item.badge) + "]"
		_text(tc, txt, 14, col)

func _text(parent: Node, t: String, base_size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", MobileUI.font_size(base_size))
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _btn(parent: Node, t: String, action: Callable, kind := "default", min_w := 0) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(min_w, MobileUI.btn_height(40))
	b.add_theme_font_size_override("font_size", MobileUI.font_size(14))
	MobileUI.style_button(b, kind)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
