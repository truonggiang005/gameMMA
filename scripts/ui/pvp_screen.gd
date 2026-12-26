class_name PvPScreen
extends CanvasLayer
## Phòng chờ Đấu 2 máy qua LAN / Wi-Fi / Hotspot (không cần máy chủ ngoài).
## Thiết kế theo bộ MobileUI: thẻ rõ ràng, chữ/nút to, cuộn cảm ứng mượt.

signal closed
signal module_requested(target: String)
signal host_requested(equal_stats: bool)
signal join_requested(ip: String, port: int)
signal equal_stats_toggled(on: bool)
signal start_requested
signal leave_requested

var pvp: PvPSession
var status_label: Label
var _nav_bar: ScrollContainer
var _content: VBoxContainer
var _ip_input: LineEdit
var _rooms: Array = []
var _equal_pref := true
var _status_text := ""

func _init() -> void:
	layer = 3
	visible = false

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = MobileUI.BG_DARK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	bg.add_child(root)
	MobileUI.apply_root_margins(root, get_viewport(), 14)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var title := _text(head, "ĐẤU 2 MÁY (WIFI / HOTSPOT)", 28, MobileUI.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _btn(head, "Quay lại", func(): closed.emit(), "default", 136 if MobileUI.is_mobile() else 108)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END

	_nav_bar = MobileUI.build_nav_bar(root, "pvp", func(t): module_requested.emit(t))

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

	status_label = _text(root, "", 16, MobileUI.GOLD)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func bind(p_pvp: PvPSession) -> void:
	if pvp == p_pvp:
		return
	if pvp:
		if pvp.rooms_updated.is_connected(_on_rooms_updated):
			pvp.rooms_updated.disconnect(_on_rooms_updated)
		if pvp.peer_ready.is_connected(_on_peer_changed):
			pvp.peer_ready.disconnect(_on_peer_changed)
		if pvp.peer_lost.is_connected(_on_peer_lost):
			pvp.peer_lost.disconnect(_on_peer_lost)
		if pvp.status_changed.is_connected(_on_status_changed):
			pvp.status_changed.disconnect(_on_status_changed)
	pvp = p_pvp
	if pvp:
		pvp.rooms_updated.connect(_on_rooms_updated)
		pvp.peer_ready.connect(_on_peer_changed)
		pvp.peer_lost.connect(_on_peer_lost)
		pvp.status_changed.connect(_on_status_changed)

func open(p_pvp: PvPSession, note := "") -> void:
	bind(p_pvp)
	_status_text = note
	if pvp and not pvp.is_active():
		_rooms = []
		pvp.start_discovery()
	visible = true
	refresh()

func close() -> void:
	visible = false
	if pvp and not pvp.is_active():
		pvp.stop_discovery()

func set_status(text: String) -> void:
	_status_text = text
	if status_label:
		status_label.text = text

func _on_rooms_updated(list: Array) -> void:
	_rooms = list.duplicate(true)
	if visible and pvp and not pvp.is_active():
		refresh()

func _on_peer_changed(_info: Dictionary) -> void:
	if visible:
		refresh()

func _on_peer_lost(reason: String) -> void:
	_status_text = reason
	if visible:
		if pvp and not pvp.is_active():
			pvp.start_discovery()
		refresh()

func _on_status_changed(text: String) -> void:
	_status_text = text
	if status_label:
		status_label.text = text

func refresh() -> void:
	if _content == null:
		return
	for ch in _content.get_children():
		_content.remove_child(ch)
		ch.queue_free()
	MobileUI.refresh_nav_bar(_nav_bar)
	status_label.text = _status_text
	if pvp == null:
		return
	if pvp.is_host():
		_build_host_view()
	elif pvp.is_client():
		_build_client_view()
	else:
		_build_idle_view()

func _build_idle_view() -> void:
	var tip := MobileUI.card(_content, MobileUI.INFO, Color(0.08, 0.13, 0.20, 0.96), 12)
	_text(tip, "CÁCH KẾT NỐI 2 ĐIỆN THOẠI (KHÔNG CẦN INTERNET)", 15, MobileUI.INFO)
	_text(tip, "1. Hai máy cùng bắt chung 1 mạng Wi-Fi — HOẶC Máy 1 bật Điểm phát sóng di động (Hotspot) để Máy 2 bắt vào.\n2. Máy 1 bấm TẠO PHÒNG (Góc đỏ). Máy 2 bấm VÀO PHÒNG trong danh sách bên dưới (hoặc nhập IP của Máy 1).", 14, Color(0.90, 0.93, 0.98))

	# Thẻ tạo phòng
	var host_card := MobileUI.card(_content, MobileUI.ACCENT, MobileUI.BG_CARD, 14)
	_text(host_card, "TẠO PHÒNG (MÁY 1 · GÓC ĐỎ)", 18, MobileUI.ACCENT)
	var ips := PvPSession.local_ips()
	var ip_str := ", ".join(ips) if not ips.is_empty() else "Chưa thấy IP Wi-Fi / Hotspot"
	_text(host_card, "IP máy này: %s  ·  Cổng: %d" % [ip_str, PvPSession.GAME_PORT], 15, MobileUI.GOLD)
	var eq_btn := CheckButton.new()
	eq_btn.text = "Cân bằng chỉ số 2 máy (70 / 70 — công bằng)"
	eq_btn.button_pressed = _equal_pref
	eq_btn.focus_mode = Control.FOCUS_NONE
	eq_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	eq_btn.add_theme_font_size_override("font_size", MobileUI.font_size(15))
	eq_btn.toggled.connect(func(on): _equal_pref = on)
	host_card.add_child(eq_btn)
	_btn(host_card, "TẠO PHÒNG NGAY", func(): host_requested.emit(_equal_pref), "primary")

	# Thẻ vào phòng
	var join_card := MobileUI.card(_content, MobileUI.GOOD, MobileUI.BG_CARD, 14)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	join_card.add_child(head)
	_text(head, "VÀO PHÒNG (MÁY 2 · GÓC XANH)", 18, MobileUI.GOOD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(head, "Quét lại", func():
		_rooms = []
		pvp.start_discovery()
		set_status("Đang quét phòng trong mạng LAN / Hotspot...")
		refresh(), "info", 132 if MobileUI.is_mobile() else 104)

	if _rooms.is_empty():
		_text(join_card, "Chưa thấy phòng nào tự động — chờ vài giây sau khi Máy 1 tạo phòng, hoặc nhập IP trực tiếp bên dưới.", 14, MobileUI.DIM)
	else:
		for r in _rooms:
			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_theme_constant_override("separation", 10)
			join_card.add_child(row)
			var mode_txt := "70/70" if bool(r.get("equal_stats", true)) else "Chỉ số thật"
			var lbl := _text(row, "● %s  (%s:%d)  ·  %s" % [str(r.get("host_name", "Chủ phòng")), str(r.ip), int(r.port), mode_txt], 15, Color.WHITE)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rip: String = r.ip
			var rport: int = int(r.port)
			_btn(row, "VÀO PHÒNG", func(): join_requested.emit(rip, rport), "success", 160 if MobileUI.is_mobile() else 128)

	var manual := HBoxContainer.new()
	manual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	manual.add_theme_constant_override("separation", 8)
	join_card.add_child(manual)
	var old_text := _ip_input.text if _ip_input else ""
	_ip_input = LineEdit.new()
	_ip_input.text = old_text
	_ip_input.placeholder_text = "Nhập IP máy chủ (vd: 192.168.43.1)"
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_input.custom_minimum_size.y = MobileUI.btn_height(40)
	_ip_input.add_theme_font_size_override("font_size", MobileUI.font_size(15))
	manual.add_child(_ip_input)
	_btn(manual, "Kết nối IP", func(): join_requested.emit(_ip_input.text.strip_edges(), PvPSession.GAME_PORT), "success", 165 if MobileUI.is_mobile() else 130)

func _build_host_view() -> void:
	var c := MobileUI.card(_content, MobileUI.GOOD if pvp.connected else MobileUI.ACCENT, MobileUI.BG_CARD, 16)
	_text(c, "PHÒNG CỦA BẠN (GÓC ĐỎ)", 20, MobileUI.ACCENT)
	var ips := PvPSession.local_ips()
	var ip_str := ", ".join(ips) if not ips.is_empty() else "Chưa thấy IP LAN"
	_text(c, "IP cho Máy 2 nhập nếu không tự thấy: %s" % ip_str, 16, MobileUI.GOLD)
	_text(c, "Cổng kết nối: %d" % pvp.game_port, 14, MobileUI.DIM)

	var eq_btn := CheckButton.new()
	eq_btn.text = "Cân bằng chỉ số 2 máy (70 / 70)"
	eq_btn.button_pressed = pvp.equal_stats
	eq_btn.focus_mode = Control.FOCUS_NONE
	eq_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	eq_btn.add_theme_font_size_override("font_size", MobileUI.font_size(16))
	eq_btn.toggled.connect(func(on):
		_equal_pref = on
		equal_stats_toggled.emit(on))
	c.add_child(eq_btn)

	if pvp.connected:
		var opp := str(pvp.remote_info.get("name", "Đối thủ"))
		var banner := MobileUI.card(c, MobileUI.GOOD, Color(0.08, 0.20, 0.12, 0.96), 12)
		_text(banner, "✔ ĐÃ KẾT NỐI: %s (Góc xanh)" % opp, 18, MobileUI.GOOD)
		_text(banner, "Chế độ: %s  ·  Bấm nút xanh bên dưới để lên sàn ngay." % ("Cân bằng 70/70" if pvp.equal_stats else "Dùng chỉ số sự nghiệp thật"), 14, Color.WHITE)
		_btn(c, "BẮT ĐẦU TRẬN ĐẤU", func(): start_requested.emit(), "success")
	else:
		var wait := MobileUI.card(c, MobileUI.GOLD, Color(0.16, 0.13, 0.06, 0.96), 12)
		_text(wait, "Đang chờ Máy 2 kết nối...", 17, MobileUI.GOLD)
		_text(wait, "Đảm bảo 2 máy chung Wi-Fi hoặc Máy 2 đang bắt Hotspot của máy này.", 14, MobileUI.DIM)

	_btn(c, "Huỷ phòng", func(): leave_requested.emit(), "danger")

func _build_client_view() -> void:
	var c := MobileUI.card(_content, MobileUI.GOOD if pvp.connected else MobileUI.INFO, MobileUI.BG_CARD, 16)
	_text(c, "ĐANG Ở PHÒNG (GÓC XANH)", 20, MobileUI.INFO)
	if pvp.connected:
		var host_name := str(pvp.remote_info.get("name", "Chủ phòng"))
		_text(c, "✔ Đã nối tới phòng của: %s (Góc đỏ)" % host_name, 18, MobileUI.GOOD)
		_text(c, "Chế độ trận đấu: %s" % ("Cân bằng chỉ số 70/70" if pvp.equal_stats else "Chỉ số sự nghiệp thật"), 15, MobileUI.GOLD)
		_text(c, "Chờ chủ phòng bấm BẮT ĐẦU TRẬN ĐẤU...", 16, Color.WHITE)
	else:
		_text(c, "Đang kết nối tới máy chủ...", 17, MobileUI.INFO)
	_btn(c, "Rời phòng", func(): leave_requested.emit(), "danger")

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
	b.custom_minimum_size = Vector2(min_w, MobileUI.btn_height(42))
	b.add_theme_font_size_override("font_size", MobileUI.font_size(15))
	MobileUI.style_button(b, kind)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
