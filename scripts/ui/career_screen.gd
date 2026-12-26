class_name CareerScreen
extends TrainingScreen
## Trung tâm sự nghiệp. Giao diện Mobile dạng thẻ rõ ràng + khung chỉ dẫn "Việc tiếp theo"
## và thanh điều hướng đủ 8 module để người chơi không phải đoán.

signal navigate(target: String)

const CTABS := ["Tổng quan", "Lịch & kế hoạch", "Sự kiện", "Tuần thi đấu", "Hợp đồng & tài chính"]
const GOOD := Color(0.45, 0.82, 0.5)

var career: CareerService
var level := "Thường"
var _head: VBoxContainer
var _confirm_new := false

func setup(service: CareerService) -> void:
	career = service
	data = service.data
	career.state.changed.connect(_queue_refresh)
	data.training.changed.connect(_queue_refresh)

func _ready() -> void:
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
	_text(head, "TRUNG TÂM SỰ NGHIỆP", 30, ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(head, "Quay lại", func(): closed.emit())
	_nav_bar = MobileUI.build_nav_bar(root, "career", func(t):
		if t == "career_events":
			tabs.current_tab = 2
		elif t == "career_week":
			tabs.current_tab = 3
		else:
			navigate.emit(t))
	_head = VBoxContainer.new()
	root.add_child(_head)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	for title in CTABS:
		var scroll := ScrollContainer.new()
		scroll.name = title
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		MobileUI.enable_touch_scroll(scroll, "vertical")
		var page := VBoxContainer.new()
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 10)
		scroll.add_child(page)
		_pages.append(page)
	message = _text(root, "", 18, ACCENT)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func open_screen(tab_index := -1) -> void:
	_confirm_new = false
	message.text = ""
	visible = true
	if tab_index >= 0 and tabs:
		tabs.current_tab = clampi(tab_index, 0, tabs.get_tab_count() - 1)
	career.sync()
	refresh()

func close() -> void:
	visible = false

func _process(_delta: float) -> void:
	pass

func refresh() -> void:
	_queued = false
	if not visible:
		return
	for box in [_head] + _pages:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_header()
	_overview_tab(_pages[0])
	_plan_tab(_pages[1])
	_events_tab(_pages[2])
	_week_tab(_pages[3])
	_money_tab(_pages[4])
	var s := career.state
	var nf := career.next_fight()
	tabs.set_tab_title(0, ("● " if not s.offer.is_empty() else "") + "Tổng quan")
	tabs.set_tab_title(2, ("● " if not s.inbox.is_empty() else "") + "Sự kiện (%d)" % s.inbox.size())
	tabs.set_tab_title(3, ("● " if (not nf.is_empty() and (bool(nf.fight_week) or int(nf.days_left) <= 0)) else "") + "Tuần thi đấu")
	tabs.set_tab_title(4, ("● " if not s.contract_offer.is_empty() else "") + "Hợp đồng & tài chính")
	MobileUI.refresh_nav_bar(_nav_bar)

func _say(text: String) -> void:
	message.text = text
	_queue_refresh()

func _go_local_or_emit(target: String) -> void:
	if target == "career_events":
		tabs.current_tab = 2
	elif target == "career_week":
		tabs.current_tab = 3
	elif target == "career":
		tabs.current_tab = 0
	else:
		navigate.emit(target)

func _header() -> void:
	var c := data.body_condition
	var s := career.state
	var p := data.profile
	var hc := MobileUI.card(_head, Color(1, 1, 1, 0.12), Color(0.08, 0.09, 0.13, 0.96), 10)
	_wrap(hc, "%s  ·  %s  ·  %d-%d-%d  ·  %s  ·  Danh tiếng %d" % [GameCalendar.label(career.today()), data.display_name, p.wins, p.losses, p.draws, CareerService.money_text(s.money), s.fame], 17)
	_wrap(hc, "Năng lượng %.0f  ·  Mệt mỏi %.0f  ·  Cân %.1f kg  ·  %s" % [c.get_energy(), c.get_fatigue(), p.current_weight, STATUS[c.get_condition_status()][0]], 16, DIM)

func _fight_line() -> String:
	var f := career.next_fight()
	if f.is_empty():
		return "Chưa có lịch thi đấu."
	var when := "hôm nay" if f.days_left == 0 else ("còn %d ngày" % f.days_left if f.days_left > 0 else "đã quá hạn %d ngày" % -f.days_left)
	return "Gặp %s · %s · ngày %d (%s)" % [f.opponent_name, TournamentService.BOUT_TYPES[f.bout.type], f.day, when]

# ---------- Tổng quan ----------

func _overview_tab(page: VBoxContainer) -> void:
	var s := career.state
	var c := data.body_condition

	# Thẻ hướng dẫn "Việc nên làm tiếp theo" — luôn chỉ rõ bước tiếp theo!
	var guide := MobileUI.next_step_info(career)
	var border_c := MobileUI.GOOD if guide.kind == "success" else (MobileUI.WARN if guide.kind == "danger" else (MobileUI.INFO if guide.kind == "info" else MobileUI.ACCENT))
	var gc := MobileUI.card(page, border_c)
	_title(gc, "VIỆC NÊN LÀM TIẾP THEO")
	MobileUI.build_loop_strip(gc, int(guide.step))
	_wrap(gc, guide.title, 20, border_c)
	_wrap(gc, guide.desc, 16, DIM)
	var g_row := _row(gc)
	_styled_btn(g_row, guide.btn, guide.kind, func(): _go_local_or_emit(guide.target))

	# Lời mời thi đấu (ưu tiên nổi bật).
	if not s.offer.is_empty():
		var oc := MobileUI.card(page, MobileUI.GOLD)
		_title(oc, "Lời mời thi đấu")
		var d := PromotionDB.division(s.offer.promotion, s.offer.division)
		var r := career.tournament.record_of(s.offer.promotion, s.offer.opponent)
		_wrap(oc, "%s (trong game %d-%d-%d) · hạng %s (≤ %.0f kg) · ngày %d · thù lao %s (thắng x2) · hết hạn sau ngày %d" % [s.offer.opponent_name, r.w, r.l, r.d, d.name, d.max_kg, s.offer.fight_day, CareerService.money_text(s.offer.purse), s.offer.expires], 17)
		var row := _row(oc)
		_styled_btn(row, "Nhận lời", "success", func():
			var result := career.accept_offer()
			_say("Đã xếp lịch thi đấu." if result.ok else " ".join(result.errors)))
		_styled_btn(row, "Từ chối", "danger", func():
			career.decline_offer()
			_say("Đã từ chối."))

	# Trận kế tiếp & trạng thái nhanh.
	var fc := MobileUI.card(page)
	_title(fc, "Trận kế tiếp & Thứ hạng")
	_wrap(fc, _fight_line(), 18, GOOD if not career.next_fight().is_empty() else DIM)
	var div := career.offer_division()
	if not div.is_empty():
		var table := career.tournament.ranking("lion", div.id)
		var place := 0
		for i in table.size():
			if table[i].id == TournamentService.PLAYER:
				place = i + 1
		_text(fc, "Hạng %s: %s" % [div.name, "hạng %d/%d" % [place, table.size()] if place else "chưa được xếp hạng"], 16)
	if not s.contract_offer.is_empty():
		_wrap(fc, "Có đề nghị hợp đồng mới đang chờ ký!", 16, ACCENT)
		_styled_btn(_row(fc), "Mở Hợp đồng & tài chính", "info", func(): tabs.current_tab = 4)
	if not s.inbox.is_empty():
		_wrap(fc, "Có %d sự kiện đang chờ bạn quyết định." % s.inbox.size(), 16, ACCENT)
		_styled_btn(_row(fc), "Mở Sự kiện (%d)" % s.inbox.size(), "primary", func(): tabs.current_tab = 2)

	# Chấn thương.
	var injuries := c.get_active_injuries().map(func(i): return "%s (%s, còn %.1f ngày)" % [i.injury_name, SEVERITY[i.severity], i.remaining_recovery_time])
	if not injuries.is_empty():
		var ic := MobileUI.card(page, MobileUI.WARN)
		_title(ic, "Chấn thương đang hoạt động")
		_wrap(ic, ", ".join(injuries), 16, WARN)
		_styled_btn(_row(ic), "Trị liệu (%s)" % CareerService.money_text(CareerConfig.PHYSIO_COST), "success", func(): _say(career.physio().text))

	# Lối tắt tới tất cả module liên quan.
	var nc := MobileUI.card(page)
	_title(nc, "Đi nhanh tới các khu vực")
	var nav := _row(nc)
	for item in [["Hồ sơ & cân nặng", "profile"], ["Tập luyện", "training"], ["Giải đấu", "tournament"], ["Cân ký", "weigh"], ["Trò chuyện", "chat"], ["Cài đặt Mobile", "settings"]]:
		_styled_btn(nav, item[0], "default", func(): navigate.emit(item[1]))

	# Thông báo gần đây.
	var lc := MobileUI.card(page)
	_title(lc, "Thông báo gần đây")
	if s.log.is_empty():
		_text(lc, "Chưa có thông báo.", 15, DIM)
	for i in range(s.log.size() - 1, maxi(-1, s.log.size() - 13), -1):
		_wrap(lc, "Ngày %d · %s" % [s.log[i].day, s.log[i].text], 15)

	# Sự nghiệp mới (khu vực nguy hiểm).
	var dc := MobileUI.card(page, MobileUI.WARN)
	_title(dc, "Sự nghiệp mới")
	_wrap(dc, "Tạo lại võ sĩ mới với bộ chỉ số 70 (bản cũ được tự động sao lưu).", 15, DIM)
	_styled_btn(_row(dc), "Xác nhận xoá và chơi lại" if _confirm_new else "Tạo sự nghiệp mới", "danger", func():
		if _confirm_new:
			_confirm_new = false
			get_parent().new_career()
			career.sync()
			_say("Đã tạo sự nghiệp mới. Bản cũ được sao lưu.")
		else:
			_confirm_new = true
			_say("Bấm lần nữa để xoá sự nghiệp hiện tại."))

# ---------- Lịch và kế hoạch ----------

func _plan_tab(page: VBoxContainer) -> void:
	var s := career.state
	var pc := MobileUI.card(page)
	_title(pc, "Mục tiêu tập luyện tuần")
	var goals := _row(pc)
	for id in CareerConfig.PLANS:
		_toggle(goals, CareerConfig.PLANS[id][0], id == s.plan, func():
			s.plan = id
			s.emit_changed()
			_say("Đã đổi lịch tuần."))
	var row := _row(pc)
	_styled_btn(row, "Tập theo lịch hôm nay", "primary", func():
		var r := career.train_scheduled()
		_say("Đã tập: năng lượng -%.0f, mệt mỏi +%.0f, cân %.2f kg. %s" % [r.entry.energy, r.entry.fatigue, r.entry.weight, " ".join(r.warnings)] if r.ok else r.reason))
	_styled_btn(row, "Kết thúc ngày (nghỉ)", "success", func():
		career.end_day()
		_say("Sang " + GameCalendar.label(career.today())))
	_styled_btn(row, "Tua đến việc tiếp theo", "info", func():
		var n := career.skip_days(7)
		_say("Đã trôi qua %d ngày." % n if n else "Hôm nay là ngày thi đấu."))
	_styled_btn(row, "Mở màn Tập luyện riêng →", "default", func(): navigate.emit("training"))
	_wrap(pc, "Muốn tự chọn bài, cường độ và thời lượng khác, mở màn Tập luyện. Tối đa %d buổi/ngày." % TrainingConfig.MAX_SESSIONS_PER_DAY, 15, DIM)

	var wc := MobileUI.card(page)
	_title(wc, "Lịch tuần %d" % GameCalendar.week(career.today()))
	var grid := _grid(wc, 2)
	var first := career.today() - GameCalendar.weekday(career.today())
	for i in 7:
		var slot: Array = CareerConfig.PLANS[s.plan][1][i]
		var now := first + i == career.today()
		_text(grid, "%s%s (ngày %d)" % ["▶ " if now else "", GameCalendar.WEEKDAYS[i], first + i], 16, ACCENT if now else Color.WHITE)
		_text(grid, "Nghỉ" if slot.is_empty() else "%s · %s · 60 phút" % [TrainingConfig.exercise(slot[0]).name, TrainingConfig.INTENSITY_NAMES[slot[1]]], 16)

# ---------- Sự kiện ----------

func _events_tab(page: VBoxContainer) -> void:
	if career.state.inbox.is_empty():
		var empty := MobileUI.card(page)
		_text(empty, "Không có sự kiện nào đang chờ.", 18, DIM)
		_styled_btn(_row(empty), "Về Tổng quan", "info", func(): tabs.current_tab = 0)
		return
	for item in career.state.inbox:
		var ec := MobileUI.card(page, MobileUI.ACCENT)
		_title(ec, item.title)
		_wrap(ec, "%s (hết hạn sau ngày %d)" % [item.text, item.expires], 17)
		var choices: Array = career.definition(item.id).get("choices", [])
		var row := _row(ec)
		for i in choices.size():
			_styled_btn(row, choices[i].text, "primary" if i == 0 else "default", func():
				var r := career.choose(item.key, i)
				_say(r.text))

# ---------- Tuần thi đấu ----------

func _week_tab(page: VBoxContainer) -> void:
	var f := career.next_fight()
	if f.is_empty():
		var ec := MobileUI.card(page)
		_wrap(ec, "Chưa có trận thi đấu nào. Hãy nhận lời mời ở Tổng quan hoặc đăng ký giải đấu.", 18, DIM)
		_styled_btn(_row(ec), "Đăng ký Giải đấu →", "primary", func(): navigate.emit("tournament"))
		return

	var fc := MobileUI.card(page, MobileUI.GOOD)
	_wrap(fc, _fight_line(), 20, GOOD)
	if not f.fight_week:
		_wrap(fc, "Tuần thi đấu bắt đầu khi còn %d ngày. Bạn vẫn có thể chuẩn bị trước ngay bây giờ." % CareerConfig.FIGHT_WEEK_DAYS, 15, DIM)

	# Checklist 4 bước rõ ràng để biết chính xác còn thiếu bước nào trước khi vào trận!
	var p := career.prep()
	var weighed := career.tournament.weighed_in(f.bout.id)
	var faced: bool = data.chat.fight.get("used", {}).has("face_off") and data.chat.fight.get("opponent_name", "") == f.opponent_name
	var d := PromotionDB.division(f.promotion, f.bout.division)
	var errors := career.tournament.check_player_bout(f.bout.id)

	var cc := MobileUI.card(page, MobileUI.ACCENT)
	_title(cc, "Danh sách chuẩn bị trước trận")
	for step in [
		[p.scouted, "1. Phân tích đối thủ", "Phân tích ngay", _scout, "info"],
		[data.career.seen.has("media:" + f.bout.id), "2. Media Day & Trash Talk", "Mở Media Day", func(): navigate.emit("media"), "primary"],
		[weighed, "3. Cân ký (%.1f kg / %.0f kg)" % [data.profile.current_weight, d.max_kg], "Đi Cân ký", func(): navigate.emit("weigh"), "primary"],
		[faced, "4. Đối mặt đối thủ", "Đi Đối mặt", func(): navigate.emit("weigh"), "default"],
	]:
		var sr := _row(cc)
		_text(sr, ("✔ " if step[0] else "✘ ") + step[1], 17, GOOD if step[0] else WARN).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_styled_btn(sr, step[2], "success" if step[0] else step[4], step[3])

	var btn_row := _row(cc)
	_styled_btn(btn_row, "Bàn với huấn luyện viên", "default", func(): navigate.emit("prep"))
	_styled_btn(btn_row, "Kết thúc ngày", "success", func():
		career.end_day()
		_say("Sang " + GameCalendar.label(career.today())))

	# Kế hoạch chiến thuật & nút VÀO TRẬN nổi bật.
	var pl := MobileUI.card(page)
	_title(pl, "4. Fight Plan & Vào trận")
	var ids := career.chat.available_tactics()
	var tempos := Tactics.TEMPOS.keys()
	var row := _row(pl)
	var tactic := _options(row, ids.map(func(id): return Tactics.title(id)), maxi(0, ids.find(p.tactic)))
	var tempo := _options(row, tempos.map(func(id): return Tactics.TEMPOS[id][0]), tempos.find(p.tempo))
	var auto := _options(row, ["Tự điều khiển", "Đánh theo chỉ đạo"], 1 if p.auto else 0)
	for picker in [tactic, tempo, auto]:
		picker.item_selected.connect(func(_i): career.set_plan(ids[tactic.selected], tempos[tempo.selected], auto.selected == 1))
	var fight_row := _row(pl)
	var levels: Array = OpponentAI.LEVELS.keys()
	var pick := _options(fight_row, levels, levels.find(level))
	pick.item_selected.connect(func(i): level = levels[i])
	var go_btn := _styled_btn(fight_row, "VÀO TRẬN NGAY", "success" if errors.is_empty() else "primary", func(): navigate.emit("fight"))
	go_btn.custom_minimum_size.x = 240
	if not errors.is_empty():
		_wrap(pl, "⚠ Chưa thể vào trận vì: " + " ".join(errors), 16, WARN)

	var rc := MobileUI.card(page)
	_title(rc, "Nếu đấu ngay bây giờ")
	var ready := FightReadiness.build(data)
	var parts := []
	for pair in [["Sức mạnh", "power"], ["Tốc độ", "speed"], ["Phòng thủ", "defense"], ["Thể lực", "cardio"], ["Vật", "wrestling"], ["Nhu thuật", "bjj"]]:
		parts.append("%s %.0f" % [pair[0], ready.stats[pair[1]]])
	_wrap(rc, " · ".join(parts), 17)
	for n in ready.notes:
		_wrap(rc, "⚠ " + n, 16, WARN)
	_wrap(rc, "Chỉ số đối thủ là chỉ số mô phỏng cho game.", 14, DIM)

func _scout() -> void:
	var r := career.scout()
	if not r.ok:
		_say(r.reason)
		return
	var lines := []
	for row in r.rows:
		lines.append("%s %d/%d" % row)
	var advice: String = "Thầy đề nghị: %s." % Tactics.title(r.advice) if r.advice != "" else "Thầy chưa đủ tin tưởng để chia sẻ kế hoạch riêng."
	_say("Phong cách %s. Bạn/đối thủ: %s. %s" % [r.style, ", ".join(lines), advice])

# ---------- Hợp đồng và tài chính ----------

func _money_tab(page: VBoxContainer) -> void:
	var s := career.state
	var hc := MobileUI.card(page)
	_title(hc, "Hợp đồng hiện tại")
	if s.contract.is_empty():
		_text(hc, "Chưa có hợp đồng.", 17, DIM)
	else:
		_wrap(hc, "%s · %s mỗi trận · còn %d trận · hết hạn ngày %d" % [PromotionDB.promotion(s.contract.promotion).name, CareerService.money_text(s.contract.purse), s.contract.bouts_left, s.contract.expires], 17)
	if not s.contract_offer.is_empty():
		var oc := MobileUI.card(page, MobileUI.GOLD)
		_title(oc, "Đề nghị hợp đồng mới")
		_wrap(oc, "%s · %s mỗi trận · %d trận trong %d ngày" % [PromotionDB.promotion(s.contract_offer.promotion).name, CareerService.money_text(s.contract_offer.purse), s.contract_offer.bouts, s.contract_offer.days], 17)
		var row := _row(oc)
		_styled_btn(row, "Ký hợp đồng", "success", func():
			career.sign_contract()
			_say("Đã ký hợp đồng."))
		if career.can_negotiate():
			_styled_btn(row, "Đàm phán thêm", "info", func(): _say(career.negotiate().text))
	var fc := MobileUI.card(page)
	_title(fc, "Tài chính: " + CareerService.money_text(s.money))
	if s.ledger.is_empty():
		_text(fc, "Chưa có giao dịch nào.", 16, DIM)
	for i in range(s.ledger.size() - 1, maxi(-1, s.ledger.size() - 21), -1):
		var h: Dictionary = s.ledger[i]
		_text(fc, "Ngày %d · %+.1f triệu · %s" % [h.day, h.amount / 1_000_000.0, h.reason], 16, GOOD if h.amount > 0 else WARN)
