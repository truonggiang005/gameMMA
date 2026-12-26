class_name TournamentScreen
extends CanvasLayer
## Giao diện giải đấu. Không giữ dữ liệu game: đọc từ PromotionDB và TournamentService.

signal closed
signal fight_requested(bout_id: String, level: String)
signal weigh_requested
signal prep_requested(bout_id: String)
signal media_day_requested
signal module_requested(target: String)

const BG := Color(0.04, 0.03, 0.03)
const RED := Color(0.86, 0.16, 0.14)
const ACCENT := Color(0.96, 0.46, 0.12)
const DIM := Color(0.68, 0.66, 0.65)
const GOLD := Color(0.98, 0.78, 0.3)
const TABS := ["Tổng quan", "Giải đấu", "Thẻ đấu", "Bảng xếp hạng", "Danh bạ võ sĩ", "Đai vô địch"]
const EVENT_STATUS := {"upcoming": "Sắp diễn ra", "live": "Đang diễn ra", "done": "Đã kết thúc", "cancelled": "Đã huỷ"}
const COMP_STATUS := {"active": "Đang diễn ra", "done": "Đã kết thúc", "cancelled": "Đã bỏ"}

var service: TournamentService
var tabs: TabContainer
var message: Label
var promotion_id := "lion"
var division_id := ""
var event_id := ""          # rỗng = sự kiện kế tiếp của giải đang diễn ra
var busy := false
var level := "Thường"
var _pages: Array[VBoxContainer] = []
var _search: LineEdit
var _filter_division: OptionButton
var _filter_nation: OptionButton
var _filter_status: OptionButton
var _list: VBoxContainer
var _detail: VBoxContainer
var _nav_bar: ScrollContainer
var _confirm_cancel := false

func _init() -> void:
	layer = 2
	visible = false

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	bg.add_child(root)
	MobileUI.apply_root_margins(root, get_viewport(), 14)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	_text(head, "GIẢI ĐẤU", 30, RED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "Quay lại", func(): closed.emit())
	_nav_bar = MobileUI.build_nav_bar(root, "tournament", func(t): module_requested.emit(t))
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_color_override("font_selected_color", ACCENT)
	root.add_child(tabs)
	for title in TABS:
		var scroll := ScrollContainer.new()
		scroll.name = title
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		MobileUI.enable_touch_scroll(scroll, "vertical")
		var page := VBoxContainer.new()
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 10)
		scroll.add_child(page)
		_pages.append(page)
	message = _text(root, "", 17, ACCENT)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_directory(_pages[4])

func open(p_service: TournamentService) -> void:
	service = p_service
	if division_id == "":
		division_id = _default_division()
	message.text = ""
	event_id = ""
	_confirm_cancel = false
	visible = true
	refresh()

func close() -> void:
	visible = false

func _default_division() -> String:
	var divisions: Array = PromotionDB.promotion(promotion_id).divisions
	for d in divisions:
		if service.eligibility(promotion_id, d.id).is_empty():
			return d.id
	return divisions[0].id

func refresh() -> void:
	for i in [0, 1, 2, 3, 5]:
		_clear(_pages[i])
	_overview(_pages[0])
	_competitions(_pages[1])
	_card(_pages[2])
	_rankings(_pages[3])
	_fill_list()
	_titles_page(_pages[5])
	MobileUI.refresh_nav_bar(_nav_bar)

func _division_name(id: String) -> String:
	return PromotionDB.division(promotion_id, id).get("name", PromotionDB.UNKNOWN)

func _name(fid: String) -> String:
	return "Chưa có" if fid == "" else service.name_of(promotion_id, fid)

func _record_text(fid: String) -> String:
	var r := service.record_of(promotion_id, fid)
	return "%d-%d-%d" % [r.w, r.l, r.d]

func _real_champion(did: String) -> String:
	for f in PromotionDB.search(promotion_id, "", did, "", "champion"):
		return f.name
	return "Chưa xác định"

# ---------- Tổng quan ----------

func _overview(page: VBoxContainer) -> void:
	var promo := PromotionDB.promotion(promotion_id)
	var source := PromotionDB.source(promotion_id)
	_title(page, "%s · %s" % [promo.name, promo.country])
	_wrap(page, promo.note, 16, DIM)
	_wrap(page, "Nguồn dữ liệu võ sĩ: %s\n%s (chép ngày %s, %d võ sĩ)" % [source.name, source.url, source.retrieved, PromotionDB.fighters(promotion_id).size()], 15, DIM)
	_title(page, "Các hạng cân và nhà vô địch")
	var grid := _grid(page, 4)
	for h in ["Hạng cân", "Giới hạn", "Vô địch trong game", "Vô địch ngoài đời (theo nguồn)"]:
		_text(grid, h, 15, ACCENT)
	for d in promo.divisions:
		_text(grid, d.name, 17)
		_text(grid, "trên %.0f đến %.0f kg" % [d.min_kg, d.max_kg], 17, DIM)
		var g_holder := str(service.title(promotion_id, d.id).holder)
		var g_row := HBoxContainer.new()
		g_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g_row.add_theme_constant_override("separation", 8)
		grid.add_child(g_row)
		if g_holder != "":
			g_row.add_child(FighterPortrait.create_for_corner(promotion_id, g_holder, service.data, true, 40, FighterPortrait.RING_GOLD))
		_text(g_row, _name(g_holder), 17, GOLD)
		var real_entry := {}
		for rf in PromotionDB.search(promotion_id, "", d.id, "", "champion"):
			real_entry = rf
			break
		var r_row := HBoxContainer.new()
		r_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_row.add_theme_constant_override("separation", 8)
		grid.add_child(r_row)
		if not real_entry.is_empty():
			r_row.add_child(FighterPortrait.create_for_lc(real_entry, 40, FighterPortrait.RING_GOLD, true))
		_text(r_row, str(real_entry.get("name", "Chưa xác định")), 17)
	MobileUI.style_button(_button(_row(page), "Mở trang Đai vô địch LC →", func(): tabs.current_tab = 5), "primary")
	_title(page, "Sự kiện sắp diễn ra")
	var upcoming := service.state.events.filter(func(e): return e.status in ["upcoming", "live"])
	if upcoming.is_empty():
		_text(page, "Chưa có sự kiện. Vào trang Giải đấu để đăng ký.", 17, DIM)
	for e in upcoming:
		_text(page, "Ngày %d · %s · %s · %s" % [e.day, e.code, e.name, e.venue], 16)

# ---------- Giải đấu ----------

func _competitions(page: VBoxContainer) -> void:
	var info_card := MobileUI.card(page, MobileUI.ACCENT)
	_wrap(info_card, "Hôm nay: ngày %d · Cân nặng %.1f kg · Thành tích %s" % [service.today(), service.data.profile.current_weight, _record_text(TournamentService.PLAYER)], 18)
	_wrap(info_card, "Luồng chơi giải: 1. Đăng ký giải → 2. Xem Thẻ đấu → 3. Cân ký → 4. Vào trận!", 15, MobileUI.INFO)
	var active := service.active_competition()
	if active.is_empty():
		var rc := MobileUI.card(page)
		_title(rc, "Đăng ký thi đấu")
		var row := _row(rc)
		_text(row, "Hạng cân:", 17)
		_division_picker(row)
		var reasons := service.eligibility(promotion_id, division_id)
		var actions := _row(rc)
		MobileUI.style_button(_button(actions, "Tạo mùa giải", func(): _register(service.create_season(promotion_id, division_id))), "primary")
		for size in TournamentService.CUP_SIZES:
			MobileUI.style_button(_button(actions, "Loại trực tiếp %d võ sĩ" % size, func(): _register(service.create_cup(promotion_id, division_id, size))), "info")
		if reasons.is_empty():
			_text(rc, "✔ Đủ điều kiện đăng ký.", 16, Color(0.4, 0.85, 0.45))
		for reason in reasons:
			_wrap(rc, "✘ " + reason, 16, RED)
			if "cân" in reason.to_lower():
				MobileUI.style_button(_button(_row(rc), "Đi ép cân / Cân ký →", func(): weigh_requested.emit()), "primary")
	else:
		_competition(page, active, true)
	for kind in [["season", "Danh sách mùa giải"], ["cup", "Danh sách giải loại trực tiếp"], ["single", "Các trận theo lời mời"]]:
		_title(page, kind[1])
		var list := service.state.competitions.filter(func(c): return c.kind == kind[0] and c.status != "active")
		if list.is_empty():
			_text(page, "Chưa có giải nào kết thúc.", 15, DIM)
		list.reverse()
		for comp in list:
			_competition(page, comp, false)

func _register(result: Dictionary) -> void:
	if result.ok:
		message.text = "Đã đăng ký: %s. Xem lịch ở trang Thẻ đấu." % result.competition.name
		event_id = ""
	else:
		message.text = " ".join(result.errors)
	refresh.call_deferred()

func _competition(page: VBoxContainer, comp: Dictionary, is_active: bool) -> void:
	_title(page, comp.name)
	var line := COMP_STATUS[comp.status] as String
	if comp.champion != "":
		line += " · %s: %s" % ["Đứng đầu mùa giải" if comp.kind == "season" else "Vô địch giải", _name(comp.champion)]
	_text(page, line, 16, GOLD if comp.champion != "" else DIM)
	if comp.kind == "season":
		var grid := _grid(page, 6)
		for h in ["Hạng", "Võ sĩ", "Thắng-Thua-Hoà", "Điểm", "Chênh sát thương", ""]:
			_text(grid, h, 14, ACCENT)
		var rank := 1
		for row in service.standings(comp):
			var me: bool = row.id == TournamentService.PLAYER
			for cell in [str(rank), _name(row.id), "%d-%d-%d" % [row.w, row.l, row.d], str(row.pts), "%+d" % row.diff, "◀ bạn" if me else ""]:
				_text(grid, cell, 16, ACCENT if me else Color.WHITE)
			rank += 1
	for id in comp.events:
		var e := service.event(id)
		_text(page, "%s · ngày %d · %s" % [e.name, e.day, EVENT_STATUS[e.status]], 15, DIM)
		for b in e.bouts:
			_text(page, "      " + _bout_line(b), 16)
	if is_active:
		var actions := _row(page)
		_button(actions, "Xem Thẻ đấu", func():
			event_id = ""
			tabs.current_tab = 2)
		_button(actions, "Xác nhận bỏ giải" if _confirm_cancel else "Bỏ giải", func():
			if busy:
				return
			if _confirm_cancel:
				service.cancel(comp.id)
				message.text = "Đã bỏ giải."
			_confirm_cancel = not _confirm_cancel
			refresh.call_deferred())

func _bout_line(b: Dictionary) -> String:
	var text := "%s  vs  %s" % [_name(b.red), _name(b.blue)]
	if b.result.is_empty():
		return text + "   (chưa đấu)"
	var r: Dictionary = b.result
	text += "   →  %s, %s" % ["Hoà" if r.winner == "" else _name(r.winner) + " thắng", r.method]
	if r.tiebreak:
		text += " · %s đi tiếp (xét sát thương)" % _name(r.advance)
	return text

# ---------- Thẻ đấu ----------

func _shown_event() -> Dictionary:
	if event_id != "":
		return service.event(event_id)
	var next := service.next_event(service.active_competition())
	if not next.is_empty():
		return next
	return service.state.events.back() if not service.state.events.is_empty() else {}

func _card(page: VBoxContainer) -> void:
	var e := _shown_event()
	if e.is_empty():
		_text(page, "Chưa có thẻ đấu nào.", 17, DIM)
		return
	var row := _row(page)
	_text(row, "Sự kiện:", 16)
	var picker := OptionButton.new()
	for item in service.state.events:
		picker.add_item("%s · ngày %d · %s" % [item.code, item.day, EVENT_STATUS[item.status]])
		if item.id == e.id:
			picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(i):
		event_id = service.state.events[i].id
		refresh.call_deferred())
	row.add_child(picker)
	_title(page, e.name)
	_text(page, "Mã %s · %s · Ngày %d · %s · %s" % [e.code, PromotionDB.promotion(e.promotion).name, e.day, e.venue, EVENT_STATUS[e.status]], 16, DIM)
	for i in e.bouts.size():
		var b: Dictionary = e.bouts[i]
		var tag: String = "TRẬN CHÍNH" if i == 0 else ("TRẬN ĐỒNG CHÍNH" if i == 1 else "TRẬN PHỤ")
		_text(page, "%s · %s · %s · %d hiệp × %d phút%s" % [tag, TournamentService.BOUT_TYPES[b.type], _division_name(b.division), b.rounds, b.round_seconds / 60, "  ★ ĐAI" if b.title else ""], 15, GOLD if b.title else ACCENT)
		if b.title:
			var belt_row := HBoxContainer.new()
			belt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			belt_row.alignment = BoxContainer.ALIGNMENT_CENTER
			page.add_child(belt_row)
			var belt := BeltBadge.new().configure(_division_name(b.division), "", 0, false, false)
			belt.custom_minimum_size = Vector2(240, 80)
			belt_row.add_child(belt)
		var corners := _grid(page, 1 if MobileUI.is_mobile() else 2)
		var holder := str(service.title(e.promotion, b.division).holder)
		for side in [["Góc đỏ", b.red, RED], ["Góc xanh", b.blue, Color(0.35, 0.55, 0.95)]]:
			var fid: String = side[1]
			var box := MobileUI.card(corners, side[2])
			var hrow := HBoxContainer.new()
			hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hrow.add_theme_constant_override("separation", 12)
			box.add_child(hrow)
			hrow.add_child(FighterPortrait.create_for_corner(e.promotion, fid, service.data, fid == holder, 74 if MobileUI.is_mobile() else 64, side[2]))
			var meta := VBoxContainer.new()
			meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hrow.add_child(meta)
			_text(meta, "%s: %s" % [side[0], _name(fid)], 20, side[2])
			var info := "Trong game %s" % _record_text(fid)
			var f := PromotionDB.fighter(e.promotion, fid)
			if not f.is_empty():
				info += " · Ngoài đời %d-%d-%d · %s" % [f.wins, f.losses, f.draws, PromotionDB.country(f.nationality)]
			_wrap(meta, info, 15, DIM)
		if not b.result.is_empty():
			_text(page, "Kết quả: " + _bout_line(b), 16)
	if e.status in ["upcoming", "live"] and service.active_competition().get("id", "") == e.competition:
		_event_actions(page, e)

func _event_actions(page: VBoxContainer, e: Dictionary) -> void:
	var ac := MobileUI.card(page, MobileUI.ACCENT)
	var actions := _row(ac)
	if service.next_event(service.active_competition()).id != e.id:
		_text(actions, "Sự kiện này chưa tới lượt.", 16, DIM)
		return
	if service.today() < e.day:
		MobileUI.style_button(_button(actions, "Nghỉ đến ngày thi đấu (%d ngày)" % (e.day - service.today()), func():
			service.wait_until(e.day)
			message.text = "Đã tới ngày %d." % service.today()
			refresh.call_deferred()), "info")
	var mine := service.player_bout(e)
	if not mine.is_empty():
		var errs := service.check_player_bout(mine.id)
		var weighed := service.weighed_in(mine.id)
		_wrap(ac, "Trạng thái trận của bạn: " + ("✔ Sẵn sàng vào trận!" if errs.is_empty() else "✘ " + " ".join(errs)), 16, MobileUI.GOOD if errs.is_empty() else RED)
		MobileUI.style_button(_button(actions, "Chuẩn bị với huấn luyện viên", func():
			if not busy:
				prep_requested.emit(mine.id)), "default")
		MobileUI.style_button(_button(actions, "Họp báo & Trash Talk", func():
			if not busy:
				media_day_requested.emit()), "info")
		MobileUI.style_button(_button(actions, "✔ Đã cân ký" if weighed else "Cân ký chính thức", func():
			if not busy:
				weigh_requested.emit()), "success" if weighed else "primary")
		var options := OptionButton.new()
		options.custom_minimum_size.y = MobileUI.btn_height(36)
		for name_ in OpponentAI.LEVELS:
			options.add_item(name_)
			if name_ == level:
				options.select(options.item_count - 1)
		options.item_selected.connect(func(i): level = options.get_item_text(i))
		actions.add_child(options)
		MobileUI.style_button(_button(actions, "Vào trận", func():
			if busy:
				return
			var errors := service.check_player_bout(mine.id)
			if errors.is_empty():
				fight_requested.emit(mine.id, level)
			else:
				message.text = " ".join(errors)), "success" if errs.is_empty() else "default")
		_wrap(ac, "Chỉ số của đối thủ là chỉ số mô phỏng cho game.", 14, DIM)
	if e.bouts.any(func(b): return b.result.is_empty() and not TournamentService.PLAYER in [b.red, b.blue]):
		_button(actions, "Mô phỏng các trận còn lại", func(): _simulate(e.id))

## Mỗi khung hình một trận để giao diện không đứng.
func _simulate(id: String) -> void:
	if busy:
		return
	if service.today() < service.event(id).day:
		message.text = "Chưa tới ngày thi đấu."
		return
	busy = true
	message.text = "Đang mô phỏng bằng Combat Engine…"
	await get_tree().process_frame
	var count := 0
	while service.simulate_next_bout(id, self):
		count += 1
		await get_tree().process_frame
	busy = false
	event_id = id
	message.text = "Đã mô phỏng %d trận." % count
	refresh()

# ---------- Bảng xếp hạng ----------

func _rankings(page: VBoxContainer) -> void:
	var row := _row(page)
	_text(row, "Hạng cân:", 17)
	_division_picker(row)
	var t := service.title(promotion_id, division_id)
	_title(page, "Đai vô địch trong game")
	_text(page, "Đương kim vô địch: %s" % _name(t.holder), 19, GOLD)
	for i in range(t.reigns.size() - 1, -1, -1):
		var reign: Dictionary = t.reigns[i]
		_text(page, "%s · từ ngày %d%s · giữ đai %d ngày · bảo vệ %d lần" % [_name(reign.holder), reign.from_day, "" if reign.to_day < 0 else " đến ngày %d" % reign.to_day, service.days_held(reign), reign.defenses], 16)
	_title(page, "Xếp hạng trong game")
	var rows := service.ranking(promotion_id, division_id)
	if rows.is_empty():
		_text(page, "Chưa có trận nào ở hạng này.", 16, DIM)
	else:
		var grid := _grid(page, 4)
		for h in ["Hạng", "Võ sĩ", "Thắng-Thua-Hoà", "Điểm"]:
			_text(grid, h, 14, ACCENT)
		for i in rows.size():
			var r: Dictionary = rows[i]
			for cell in [str(i + 1), _name(r.id), "%d-%d-%d" % [r.w, r.l, r.d], str(r.pts)]:
				_text(grid, cell, 16, ACCENT if r.id == TournamentService.PLAYER else Color.WHITE)
	_title(page, "Ngoài đời thực (theo nguồn, cập nhật %s)" % PromotionDB.source(promotion_id).ranking_date)
	_text(page, "Nhà vô địch: %s" % _real_champion(division_id), 17)
	var ranked := PromotionDB.search(promotion_id, "", division_id).filter(func(f): return f.rank > 0)
	ranked.sort_custom(func(a, b): return a.rank < b.rank)
	for f in ranked:
		_text(page, "%d. %s   %d-%d-%d" % [f.rank, f.name, f.wins, f.losses, f.draws], 16)

func _division_picker(parent: Node) -> void:
	var divisions: Array = PromotionDB.promotion(promotion_id).divisions
	var picker := OptionButton.new()
	for d in divisions:
		picker.add_item(d.name)
		if d.id == division_id:
			picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(i):
		division_id = divisions[i].id
		refresh.call_deferred())
	parent.add_child(picker)

# ---------- Danh bạ võ sĩ ----------

func _build_directory(page: VBoxContainer) -> void:
	var filters := _row(page)
	_search = LineEdit.new()
	_search.placeholder_text = "Tìm theo tên…"
	_search.custom_minimum_size.x = 240
	_search.text_changed.connect(func(_t): _fill_list())
	filters.add_child(_search)
	_filter_division = _filter(filters, "Mọi hạng cân", PromotionDB.promotion(promotion_id).divisions.map(func(d): return [d.id, d.name]))
	var codes := {}
	for f in PromotionDB.fighters(promotion_id):
		if f.nationality != "":
			codes[f.nationality] = PromotionDB.country(f.nationality)
	var nations := codes.keys().map(func(c): return [c, codes[c]])
	nations.sort_custom(func(a, b): return PromotionDB.fold(a[1]) < PromotionDB.fold(b[1]))
	_filter_nation = _filter(filters, "Mọi quốc tịch", nations)
	_filter_status = _filter(filters, "Mọi trạng thái", PromotionDB.STATUS_NAMES.keys().map(func(k): return [k, PromotionDB.STATUS_NAMES[k]]))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	page.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.0
	scroll.custom_minimum_size = Vector2(300, 320) if MobileUI.is_mobile() else Vector2(470, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	MobileUI.enable_touch_scroll(scroll, "vertical")
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.size_flags_stretch_ratio = 1.15
	body.add_child(_detail)

func _filter(parent: Node, all_label: String, items: Array) -> OptionButton:
	var o := OptionButton.new()
	o.add_item(all_label)
	o.set_item_metadata(0, "")
	for item in items:
		o.add_item(item[1])
		o.set_item_metadata(o.item_count - 1, item[0])
	o.item_selected.connect(func(_i): _fill_list())
	parent.add_child(o)
	return o

func filtered() -> Array:
	return PromotionDB.search(promotion_id, _search.text, _filter_division.get_selected_metadata(), _filter_nation.get_selected_metadata(), _filter_status.get_selected_metadata())

func _fill_list() -> void:
	_clear(_list)
	var found := filtered()
	_text(_list, "%d võ sĩ" % found.size(), 14, DIM)
	for f in found:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		_list.add_child(row)
		var g_champ: bool = service.title(promotion_id, f.division).holder == f.id
		row.add_child(FighterPortrait.create_for_lc(f, 46 if MobileUI.is_mobile() else 40, FighterPortrait.RING_DIM, g_champ))
		var b := _button(row, "%s%s · %s · %d-%d-%d" % ["★ " if f.champion else "", f.name, _division_name(f.division), f.wins, f.losses, f.draws], func(): show_fighter(f.id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true

func show_fighter(fid: String) -> void:
	var f := PromotionDB.fighter(promotion_id, fid)
	_clear(_detail)
	if f.is_empty():
		return
	var unknown := PromotionDB.UNKNOWN
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 14)
	_detail.add_child(head)
	var g_champ: bool = service.title(promotion_id, f.division).holder == f.id
	var p := FighterPortrait.create_for_lc(f, 112 if MobileUI.is_mobile() else 96, FighterPortrait.RING_GOLD if g_champ or f.champion else FighterPortrait.RING_RED, g_champ)
	head.add_child(p)
	var hmeta := VBoxContainer.new()
	hmeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hmeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hmeta)
	_text(hmeta, f.name, 24, ACCENT)
	_wrap(hmeta, "%s · %s" % [_division_name(f.division), PromotionDB.country(f.nationality)], 16, GOLD if (g_champ or f.champion) else DIM)
	_wrap(hmeta, "Ảnh chân dung thật (tuỳ chỉnh)" if p.is_custom_photo() else "Ảnh chân dung minh hoạ trong game (có thể đặt ảnh riêng tại assets/portraits/fighters/%s.png)" % f.id, 12, DIM)
	_title(_detail, "Dữ liệu ngoài đời thực")
	for line in [
		"Quốc tịch: " + PromotionDB.country(f.nationality),
		"Giới tính: " + {"nam": "Nam", "nu": "Nữ"}.get(f.gender, unknown),
		"Hạng cân: " + _division_name(f.division),
		"Thành tích: %d thắng · %d thua · %d hoà" % [f.wins, f.losses, f.draws],
		"Trạng thái: " + PromotionDB.STATUS_NAMES[f.status],
		"Đai vô địch: " + ("Đang giữ đai" if f.champion else (f.title_note if f.title_note != "" else "Chưa xác định")),
		"Tuổi, chiều cao, sải tay, phong cách: " + unknown,
	]:
		_wrap(_detail, line, 16)
	_wrap(_detail, "Lịch sử thi đấu: " + ("\n• " + "\n• ".join(f.history) if f.history else unknown), 15)
	_wrap(_detail, "Nguồn (không chính thức): %s · chép ngày %s" % [f.url, PromotionDB.source(promotion_id).retrieved], 13, DIM)
	_title(_detail, "Trong save game")
	_text(_detail, "Thành tích: " + _record_text(f.id), 16)
	for h in service.state.history.filter(func(h): return f.id in [h.red, h.blue]):
		_wrap(_detail, "Ngày %d · %s vs %s · %s" % [h.day, _name(h.red), _name(h.blue), h.method], 14)
	_title(_detail, "Chỉ số mô phỏng (không phải số liệu thật)")
	var sim := SimFighter.make(f)
	_wrap(_detail, "Lối đánh %s · Tổng thể %.0f · Sức mạnh %.0f · Tốc độ %.0f · Vật %.0f · Nhu thuật %.0f" % [SimFighter.style(f), FighterRatings.overall(sim), sim.power, sim.speed, sim.wrestling, sim.bjj], 15, DIM)

# ---------- Đai vô địch (Championship Belts) ----------

func _titles_page(page: VBoxContainer) -> void:
	var banner := MobileUI.card(page, GOLD, Color(0.12, 0.09, 0.04, 0.96), 14)
	_title(banner, "HỆ THỐNG ĐAI VÔ ĐỊCH LION CHAMPIONSHIP (5 HIỆP)")
	_wrap(banner, "Thắng trận tranh đai 5 hiệp để đeo đai vàng LC. Khi đã giữ đai, bạn có thể bảo vệ đai bất cứ lúc nào khi đủ cân và thể trạng.", 15, Color(0.95, 0.90, 0.78))
	var stats := service.all_title_stats(promotion_id)
	var my_gender := service.data.profile.gender
	for entry in stats:
		var d: Dictionary = entry.division
		var holder: String = entry.holder
		var is_me := holder == TournamentService.PLAYER
		var real_c: Dictionary = entry.real_champion
		var tc := MobileUI.card(page, GOLD if (holder != "" or not real_c.is_empty()) else Color(1, 1, 1, 0.14), MobileUI.BG_CARD, 12)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_theme_constant_override("separation", 14)
		tc.add_child(top)

		var belt := BeltBadge.new().configure(d.name, _name(holder), int(entry.defenses), holder == "", is_me)
		belt.custom_minimum_size = Vector2(210 if MobileUI.is_mobile() else 230, 78)
		top.add_child(belt)

		var info := VBoxContainer.new()
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(info)
		_text(info, "HẠNG %s  (%.0f–%.0f kg)" % [str(d.name).to_upper(), float(d.min_kg), float(d.max_kg)], 19, GOLD)
		if holder != "":
			_wrap(info, "Trong game: %s%s · giữ %d ngày · bảo vệ %d lần" % [_name(holder), " (BẠN)" if is_me else "", int(entry.days_held), int(entry.defenses)], 16, MobileUI.GOOD if is_me else Color.WHITE)
		else:
			_wrap(info, "Trong game: Đai đang trống", 16, MobileUI.DIM)
		if not real_c.is_empty():
			_wrap(info, "Ngoài đời (nguồn tham khảo): %s (%d-%d-%d)" % [real_c.name, real_c.wins, real_c.losses, real_c.draws], 14, DIM)

		if holder != "":
			top.add_child(FighterPortrait.create_for_corner(promotion_id, holder, service.data, true, 64 if MobileUI.is_mobile() else 58, FighterPortrait.RING_GOLD))
		elif not real_c.is_empty():
			top.add_child(FighterPortrait.create_for_lc(real_c, 64 if MobileUI.is_mobile() else 58, FighterPortrait.RING_GOLD, true))

		# Lịch sử triều đại (nếu có)
		var reigns: Array = entry.reigns
		if not reigns.is_empty():
			var hist_parts: Array[String] = []
			for i in range(reigns.size() - 1, maxi(-1, reigns.size() - 4), -1):
				var rn: Dictionary = reigns[i]
				hist_parts.append("%s (ngày %d%s, %d lần BV)" % [_name(rn.holder), int(rn.from_day), "" if int(rn.to_day) < 0 else "–%d" % int(rn.to_day), int(rn.defenses)])
			_wrap(tc, "Triều đại: " + " · ".join(hist_parts), 13, DIM)

		# Nút tranh đai / bảo vệ đai trực tiếp cho đúng giới tính
		if d.gender == my_gender:
			var chk := service.can_challenge_title(promotion_id, d.id)
			var btn_row := _row(tc)
			var mode_lbl := "BẢO VỆ ĐAI (5 hiệp)" if chk.mode == "defense" else ("THÁCH ĐẤU %s (5 hiệp)" % _name(chk.opponent) if chk.mode == "challenge" else "TRANH ĐAI TRỐNG (5 hiệp)")
			var b := _button(btn_row, mode_lbl, func():
				var res := service.create_title_bout(promotion_id, d.id)
				if res.ok:
					event_id = ""
					message.text = "Đã xếp lịch: %s! Vào Media Day, Cân ký rồi Thượng đài 5 hiệp!" % res.competition.name
					tabs.current_tab = 2
				else:
					message.text = " ".join(res.errors)
				refresh.call_deferred())
			MobileUI.style_button(b, "success" if chk.ok else "default")
			b.disabled = not chk.ok
			if not chk.ok:
				_wrap(tc, "Chưa mở khoá: " + " ".join(chk.reasons), 14, RED)
			elif not service.next_player_bout().is_empty():
				_button(btn_row, "Họp báo trận đang chờ", func(): media_day_requested.emit())

# ---------- Thành phần giao diện ----------

static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _text(parent: Node, text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", MobileUI.font_size(size))
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _wrap(parent: Node, text: String, size: int, color := Color.WHITE) -> void:
	var l := _text(parent, text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _title(parent: Node, text: String) -> void:
	_text(parent, text.to_upper(), 19, ACCENT)

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150 if MobileUI.is_mobile() else 130, MobileUI.btn_height(36))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _row(parent: Node) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 10)
	parent.add_child(row)
	return row

func _grid(parent: Node, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 8)
	parent.add_child(g)
	return g
