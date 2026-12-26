class_name ChatScreen
extends CanvasLayer
## Giao diện Chat & Talk dùng chung cho mọi giai đoạn. Không giữ dữ liệu game: mọi thứ đọc từ ChatService.

signal closed
signal start_requested(level: String)
signal corner_confirmed
signal module_requested(target: String)

const ACCENT := Color(0.93, 0.36, 0.16)

var service: ChatService
var npc_id := "coach"
var in_corner := false
var input: LineEdit
var _title: Label
var _mental: Label
var _list: VBoxContainer
var _list_scroll: ScrollContainer
var _header: HBoxContainer
var _corner: VBoxContainer
var _scroll: ScrollContainer
var _messages: VBoxContainer
var _status: Label
var _options: HFlowContainer
var _send_button: Button
var _footer: HBoxContainer
var _back: Button
var _nav_bar: Control
var _tactic: OptionButton
var _auto := false
var _errors := {}   # npc_id -> lỗi AI gần nhất
var _settings: PanelContainer
var _provider: OptionButton
var _fields := {}
var _ai_status: Label

func _init() -> void:
	layer = 3
	visible = false

func _ready() -> void:
	var mobile := MobileUI.is_mobile()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.08, 0.98)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	bg.add_child(root)
	MobileUI.apply_root_margins(root, get_viewport(), 14)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	root.add_child(head)
	_title = _text(head, "", 26, ACCENT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ai_status = _text(head, "", 14, Color(0.7, 0.7, 0.75))
	_ai_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_button(head, "Cài đặt AI", toggle_settings)
	_back = _button(head, "Quay lại", func(): closed.emit())
	_nav_bar = MobileUI.build_nav_bar(root, "chat", func(t): module_requested.emit(t))
	_build_settings(root)
	_mental = _text(root, "", 15, Color(0.7, 0.8, 0.95))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)
	_list_scroll = ScrollContainer.new()
	_list_scroll.custom_minimum_size = Vector2(300 if mobile else 270, 0)
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_list_scroll)
	MobileUI.enable_touch_scroll(_list_scroll, "vertical")
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(_list)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(panel)
	_header = HBoxContainer.new()
	panel.add_child(_header)
	_corner = VBoxContainer.new()
	panel.add_child(_corner)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_scroll)
	MobileUI.enable_touch_scroll(_scroll, "vertical")
	_messages = VBoxContainer.new()
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_messages)
	_status = _text(panel, "", 14, Color(0.9, 0.75, 0.3))
	_options = HFlowContainer.new()
	panel.add_child(_options)
	var row := HBoxContainer.new()
	panel.add_child(row)
	input = LineEdit.new()
	input.placeholder_text = "Nhập tin nhắn..."
	input.max_length = 500
	input.custom_minimum_size.y = MobileUI.btn_height(38)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.text_submitted.connect(func(_t): send())
	row.add_child(input)
	_send_button = MobileUI.style_button(_button(row, "Gửi", send), "primary")
	_footer = HBoxContainer.new()
	root.add_child(_footer)

func open(p_service: ChatService, p_npc := "") -> void:
	service = p_service
	in_corner = false
	if p_npc != "":
		npc_id = p_npc
	visible = true
	render()

func open_corner(p_service: ChatService) -> void:
	service = p_service
	in_corner = true
	npc_id = "coach"
	_auto = service.state.fight.plan.auto
	visible = true
	_tactic = null
	render()

func close() -> void:
	# Ô nhập đang ẩn không được giữ bàn phím trong trận.
	if input:
		input.release_focus()
	visible = false
	in_corner = false

func select(id: String) -> void:
	npc_id = id
	render()

func send() -> void:
	var text := input.text.strip_edges()
	if text == "" or service.pending != "":
		return
	input.clear()
	_send(npc_id, text)

func _send(id: String, text: String) -> void:
	_errors.erase(id)
	# Vẽ lại sau khi tin của người chơi đã vào lịch sử, trong lúc chờ AI.
	render.call_deferred()
	var result: Dictionary = await service.send_free(id, text)
	if not result.ok:
		_errors[id] = result.error
	if visible:
		render()

# ---------- Cài đặt nhà cung cấp AI ----------

const PROVIDER_IDS := ["off", "anthropic", "openai_compatible"]

func _build_settings(root: VBoxContainer) -> void:
	_settings = PanelContainer.new()
	_settings.visible = false
	root.add_child(_settings)
	var grid := GridContainer.new()
	grid.columns = 2
	_settings.add_child(grid)
	_text(grid, "Nhà cung cấp", 15).autowrap_mode = TextServer.AUTOWRAP_OFF
	_provider = OptionButton.new()
	for title in ["Tắt (ngoại tuyến)", "Anthropic", "Tương thích OpenAI"]:
		_provider.add_item(title)
	grid.add_child(_provider)
	for spec in [["url", "Địa chỉ API (https)"], ["model", "Tên mô hình"], ["api_key_env", "Biến môi trường chứa khoá"], ["api_key", "Hoặc nhập khoá (lưu trên máy)"]]:
		_text(grid, spec[1], 15).autowrap_mode = TextServer.AUTOWRAP_OFF
		var field := LineEdit.new()
		field.custom_minimum_size.x = 320 if MobileUI.is_mobile() else 520
		field.custom_minimum_size.y = MobileUI.btn_height(36)
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.secret = spec[0] == "api_key"
		grid.add_child(field)
		_fields[spec[0]] = field
	_button(grid, "Lưu cài đặt", save_settings)

func toggle_settings() -> void:
	if not service or not service.client:
		return
	_settings.visible = not _settings.visible
	if _settings.visible:
		_provider.select(maxi(0, PROVIDER_IDS.find(str(service.client.config.provider))))
		for key in _fields:
			_fields[key].text = str(service.client.config[key])

## path rỗng: chỉ áp dụng cho phiên này (dùng khi test).
func save_settings(path := AIChatClient.CONFIG_PATH) -> void:
	service.client.config.provider = PROVIDER_IDS[_provider.selected]
	for key in _fields:
		service.client.config[key] = _fields[key].text.strip_edges()
	var saved := path == "" or service.client.save_config(path)
	_settings.visible = false
	_errors.clear()
	render()
	if not saved:
		_status.text = "Không ghi được file cấu hình."
	elif _provider.selected != 0 and not service.ai_ready():
		_status.text = "Cấu hình chưa đủ: cần địa chỉ https, tên mô hình (và khoá với Anthropic)."

func interview() -> void:
	var id := npc_id
	_errors.erase(id)
	render.call_deferred()
	var result: Dictionary = await service.ask_opening(id)
	if not result.ok:
		_errors[id] = result.error
	if visible:
		render()

# ---------- Vẽ ----------

func render() -> void:
	if not service or not visible:
		return
	var phase := service.phase()
	_title.text = "GÓC ĐÀI - nghỉ giữa hiệp" if in_corner else "TRÒ CHUYỆN - %s" % ChatService.PHASE_NAMES[phase]
	_back.visible = not in_corner
	if _nav_bar:
		_nav_bar.visible = not in_corner
		if not in_corner:
			MobileUI.refresh_nav_bar(_nav_bar)
	_mental.text = service.mental_text()
	_mental.visible = _mental.text != ""
	for box in [_list, _header, _corner, _messages, _options, _footer]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_list_scroll.visible = not in_corner
	_render_list()
	_render_header()
	if in_corner:
		_render_corner()
	_render_messages()
	_render_options()
	_render_footer(phase)
	_send_button.disabled = service.pending != ""
	if service.pending == npc_id:
		_status.text = "%s đang phản hồi..." % service.npc(npc_id).name
	elif _errors.has(npc_id):
		_status.text = "%s Đang ở chế độ ngoại tuyến (câu soạn sẵn, không phải AI)." % _errors[npc_id]
	else:
		_status.text = ""
	_ai_status.text = "AI: đang bật" if service.ai_ready() else "AI: ngoại tuyến"
	_scroll_to_end()

func _render_list() -> void:
	for n in service.npcs:
		var row := HBoxContainer.new()
		_list.add_child(row)
		_avatar(row, n)
		var mark := "  (sắp đấu)" if n.id == service.current_opponent() and service.phase() != "normal" else ""
		var b := _button(row, "%s\n%s%s" % [n.name, n.role_name, mark], select.bind(n.id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = n.id == npc_id

func _render_header() -> void:
	var n := service.npc(npc_id)
	var rel := service.relation(npc_id)
	_avatar(_header, n)
	var line := "%s - %s\nThân thiết %d · Tin tưởng %d · Tôn trọng %d" % [n.name, n.role_name, rel.relationship, rel.trust, rel.respect]
	if rel.has("rivalry"):
		line += " · Đối đầu %d" % rel.rivalry
	var fight_id: String = service.state.fight.get("id", "")
	var unlocked := service.state.events.filter(func(e): return e.fight_id == fight_id).map(func(e): return service.event_title(e.id))
	if service.phase() != "normal" and not unlocked.is_empty():
		line += "\nSự kiện đã mở: " + ", ".join(unlocked)
	_text(_header, line, 15).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _render_messages() -> void:
	for m in service.state.messages(npc_id):
		var mine: bool = m.from == "player"
		var bubble := PanelContainer.new()
		bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.35, 0.17, 0.1) if mine else Color(0.14, 0.15, 0.2)
		if m.kind == "fight":
			style.border_width_left = 4
			style.border_color = ACCENT
		style.set_content_margin_all(8)
		style.set_corner_radius_all(8)
		bubble.add_theme_stylebox_override("panel", style)
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
		var box := VBoxContainer.new()
		bubble.add_child(box)
		var meta := "%s · Ngày %d, %s" % ["Bạn" if mine else str(service.npc(npc_id).name), int(m.day), str(m.time).substr(11, 5)]
		if m.kind == "fight":
			meta += " · Liên quan trận đấu"
		if m.source == "fallback":
			meta += " · Ngoại tuyến: câu soạn sẵn, không phải AI"
		_text(box, meta, 12, Color(0.65, 0.65, 0.7))
		var msg_lbl := _text(box, str(m.text), 16)
		msg_lbl.custom_minimum_size.x = 260 if MobileUI.is_mobile() else 520
		_messages.add_child(bubble)

func _render_options() -> void:
	if not service.active.is_empty() and service.active.npc == npc_id:
		for c in service.choices():
			_button(_options, c.text, func():
				service.choose(c.index)
				render())
		return
	for d in service.available_dialogues(npc_id):
		_button(_options, "Chủ đề: " + d.title, func():
			service.start_dialogue(npc_id, d.id)
			render())
	if not service.proposal.is_empty() and service.proposal.npc == npc_id:
		_button(_options, "Áp dụng đề xuất: " + Tactics.title(service.proposal.tactic), func():
			service.resolve_proposal(true)
			render())
		_button(_options, "Bỏ qua đề xuất", func():
			service.resolve_proposal(false)
			render())
	if service.ai_ready() and service.pending == "":
		var role: String = service.npc(npc_id).role
		_button(_options, "Nhận phỏng vấn" if role == "media" else "Để họ mở lời", interview)
	for s in service.suggestions:
		_button(_options, "Gợi ý: " + s, func(): input.text = s)

func _render_corner() -> void:
	if service.corner.is_empty():
		return
	var advice: Array = service.corner.advice
	var ids := service.available_tactics()
	var previous: String = advice[0]
	if _tactic != null and is_instance_valid(_tactic):
		previous = _tactic.get_item_metadata(_tactic.selected)
	var row := HFlowContainer.new()
	_corner.add_child(row)
	_text(row, "Lời khuyên:", 15).autowrap_mode = TextServer.AUTOWRAP_OFF
	for id in advice:
		_button(row, Tactics.title(id), func(): _pick_tactic(id)).tooltip_text = Tactics.TACTICS[id].desc
	_text(row, "  Chiến thuật hiệp sau:", 15).autowrap_mode = TextServer.AUTOWRAP_OFF
	_tactic = OptionButton.new()
	_tactic.focus_mode = Control.FOCUS_NONE
	for id in ids:
		_tactic.add_item(Tactics.title(id))
		_tactic.set_item_metadata(_tactic.item_count - 1, id)
	row.add_child(_tactic)
	_pick_tactic(previous)
	var ask := HFlowContainer.new()
	_corner.add_child(ask)
	for topic in [["defense", "Hỏi về phòng thủ"], ["attack", "Hỏi về tấn công"], ["wrestling", "Hỏi về vật"]]:
		_button(ask, topic[1], func():
			service.ask_focus(topic[0])
			render())
	var auto := CheckButton.new()
	auto.focus_mode = Control.FOCUS_NONE
	auto.text = "Đánh theo chỉ đạo (võ sĩ tự đánh; phím T để đổi)"
	auto.button_pressed = _auto
	auto.toggled.connect(func(on): _auto = on)
	_corner.add_child(auto)
	var confirm := HFlowContainer.new()
	_corner.add_child(confirm)
	for spec in [["follow", "Làm theo lời khuyên"], ["keep", "Giữ nguyên chiến thuật"], ["own", "Đề xuất chiến thuật đã chọn"], ["disagree", "Không đồng ý với thầy"]]:
		_button(confirm, spec[1], func(): confirm_corner(spec[0]))

func _pick_tactic(id: String) -> void:
	for i in _tactic.item_count:
		if _tactic.get_item_metadata(i) == id:
			_tactic.select(i)

func confirm_corner(choice: String) -> void:
	var tactic: String = _tactic.get_item_metadata(_tactic.selected)
	if choice == "follow" and not tactic in service.corner.advice:
		tactic = service.corner.advice[0]
	if service.confirm_corner(choice, tactic, _auto):
		corner_confirmed.emit()

func _render_footer(phase: String) -> void:
	if in_corner or phase != "pre":
		return
	var plan: Dictionary = service.state.fight.plan
	_text(_footer, "Kế hoạch: %s · Nhịp độ: %s" % [Tactics.title(plan.tactic), Tactics.TEMPOS[plan.tempo][0]], 16, ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var auto := CheckButton.new()
	auto.focus_mode = Control.FOCUS_NONE
	auto.text = "Đánh theo chỉ đạo"
	auto.button_pressed = plan.auto
	auto.toggled.connect(func(on): service.set_auto(on))
	_footer.add_child(auto)
	for level in OpponentAI.LEVELS:
		_button(_footer, "Bắt đầu: " + level, func(): start_requested.emit(level))

func _scroll_to_end() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

func _avatar(parent: Node, n: Dictionary) -> void:
	var side := 54 if MobileUI.is_mobile() else 46
	var p := FighterPortrait.create_for_npc(n, side)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(p)

func _text(parent: Node, text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", MobileUI.font_size(size))
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110 if MobileUI.is_mobile() else 90, MobileUI.btn_height(36))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(action)
	parent.add_child(b)
	return b
