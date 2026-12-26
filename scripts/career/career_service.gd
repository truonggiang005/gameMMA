class_name CareerService
extends RefCounted
## Luật của Career Mode: lịch, lời mời, hợp đồng, tiền, danh tiếng, sự kiện, hậu trận.
## Nối các hệ thống sẵn có; không giữ bản sao dữ liệu của chúng.

## Kênh sự kiện chung: day_passed, offer_received, fight_scheduled, fight_week_started,
## fight_finished, contract_signed, injury, injury_healed, rivalry_up, event_added.
signal career_event(type: String, payload: Dictionary)

var data: FighterData
var state: CareerState
var tournament: TournamentService
var chat: ChatService
var events_def: Array = []
var _injured: Array = []

func _init(p_data: FighterData, p_tournament: TournamentService, p_chat: ChatService) -> void:
	data = p_data
	state = data.career
	tournament = p_tournament
	chat = p_chat
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/career/events.json"))
	if parsed is Array:
		events_def = parsed
	else:
		push_error("Dữ liệu sự kiện sự nghiệp hỏng.")
	data.body_condition.rested.connect(_on_day_passed)
	data.tournament.bout_recorded.connect(_on_bout_recorded)
	_injured = data.body_condition.get_active_injuries().map(func(i): return i.injury_id)

func today() -> int:
	return GameCalendar.today(data)

func note(text: String) -> void:
	state.log.append({"day": today(), "text": text})
	while state.log.size() > CareerConfig.LOG_LIMIT:
		state.log.pop_front()

func _emit(type: String, payload := {}) -> void:
	career_event.emit(type, payload)
	state.emit_changed()

# ---------- Thời gian ----------

## Một ngày trôi qua (bất kể người chơi nghỉ ở màn hình nào).
func _on_day_passed(_days: float) -> void:
	_emit("day_passed", {"day": today()})
	var active: Array = data.body_condition.get_active_injuries().map(func(i): return i.injury_id)
	for injury in data.body_condition.get_injuries():
		if injury.injury_id in _injured and injury.is_recovered:
			note("Đã khỏi chấn thương: %s." % injury.injury_name)
			_emit("injury_healed", {"id": injury.injury_id})
	_injured = active
	sync()

## Cập nhật mọi thứ phụ thuộc ngày. Gọi lại nhiều lần trong cùng ngày không sinh trùng.
func sync() -> void:
	var day := today()
	state.inbox = state.inbox.filter(func(e): return int(e.expires) >= day)
	if not state.offer.is_empty() and day > int(state.offer.expires):
		note("Lời mời gặp %s đã hết hạn." % state.offer.opponent_name)
		state.offer = {}
		state.next_offer_day = day + CareerConfig.OFFER_RETRY_DAYS
	if not state.contract.is_empty() and (day > int(state.contract.expires) or int(state.contract.bouts_left) <= 0):
		note("Hợp đồng đã kết thúc.")
		state.contract = {}
	_check_missed()
	_make_contract_offer()
	_make_offer()
	_check_fight_week()
	_make_daily_event()
	state.emit_changed()

func _check_missed() -> void:
	var next := tournament.next_player_bout()
	if next.is_empty():
		return
	var comp := tournament.active_competition()
	if comp.kind == "single" and today() > int(next.event.day) + CareerConfig.MISSED_GRACE_DAYS:
		tournament.cancel(comp.id)
		add_fame(-8)
		_relation("manager", {"trust": -5})
		state.prep = {}
		state.mental_mods = {}
		state.next_offer_day = today() + CareerConfig.OFFER_RETRY_DAYS
		note("Bạn bỏ lỡ ngày thi đấu: trận bị huỷ, mất uy tín.")

# ---------- Trận kế tiếp và Fight Week ----------

## {} hoặc {bout, event, promotion, opponent_id, opponent_name, day, days_left, fight_week}
func next_fight() -> Dictionary:
	var next := tournament.next_player_bout()
	if next.is_empty():
		return {}
	var b: Dictionary = next.bout
	var foe: String = b.blue if b.red == TournamentService.PLAYER else b.red
	var left := int(next.event.day) - today()
	return {"bout": b, "event": next.event, "promotion": next.promotion, "opponent_id": foe,
		"opponent_name": tournament.name_of(next.promotion, foe), "day": int(next.event.day),
		"days_left": left, "fight_week": left <= CareerConfig.FIGHT_WEEK_DAYS}

func _check_fight_week() -> void:
	var f := next_fight()
	if f.is_empty() or not f.fight_week or state.seen.has("fw:" + f.bout.id):
		return
	state.seen["fw:" + f.bout.id] = true
	note("Bắt đầu Fight Week: còn %d ngày đến trận gặp %s." % [maxi(0, f.days_left), f.opponent_name])
	for def in events_def:
		if def.type == "fight_week":
			_push(def, f)
	_emit("fight_week_started", {"bout": f.bout.id})

## Phần chuẩn bị của đúng trận kế tiếp; tự làm mới khi sang trận khác.
func prep() -> Dictionary:
	var f := next_fight()
	if f.is_empty():
		return {}
	if state.prep.get("bout_id", "") != f.bout.id:
		state.prep = {"bout_id": f.bout.id, "opponent": f.opponent_name, "tactic": "balanced", "tempo": "normal", "auto": false, "scouted": false}
	return state.prep

func set_plan(tactic: String, tempo: String, auto: bool) -> bool:
	var p := prep()
	if p.is_empty() or not tactic in chat.available_tactics() or not Tactics.TEMPOS.has(tempo):
		return false
	p.tactic = tactic
	p.tempo = tempo
	p.auto = auto
	var fight: Dictionary = data.chat.fight
	if fight.get("status", "") == "pre" and fight.get("opponent_name", "") == p.opponent:
		fight.plan = {"tactic": tactic, "tempo": tempo, "auto": auto}
	state.emit_changed()
	return true

## Phân tích đối thủ: một lần mỗi trận, tăng tập trung.
func scout() -> Dictionary:
	var p := prep()
	var f := next_fight()
	if p.is_empty():
		return {"ok": false, "reason": "Chưa có trận nào."}
	var entry := PromotionDB.fighter(f.promotion, f.opponent_id)
	var foe := SimFighter.make(entry)
	var style := SimFighter.style(entry)
	var advice: String = {"Đô vật": "anti_wrestling", "BJJ": "striking", "Tay đấm": "distance", "Cân bằng": "balanced"}[style]
	if not p.scouted:
		p.scouted = true
		_mental({"focus": 6, "confidence": 2})
		note("Đã phân tích đối thủ %s (%s)." % [f.opponent_name, style])
		state.emit_changed()
	var rows := []
	for pair in [["Sức mạnh", "power"], ["Tốc độ", "speed"], ["Chính xác", "accuracy"], ["Phòng thủ", "defense"], ["Thể lực", "cardio"], ["Chịu đòn", "chin"], ["Vật", "wrestling"], ["Nhu thuật", "bjj"]]:
		rows.append([pair[0], roundi(data.get(pair[1])), roundi(foe.get(pair[1]))])
	# Huấn luyện viên chỉ đưa lời khuyên khi đủ tin tưởng.
	var coach := int(chat.relation("coach").trust)
	return {"ok": true, "style": style, "rows": rows, "advice": advice if coach >= 55 else "", "trust": coach}

# ---------- Lời mời và hợp đồng ----------

## Hạng cân phù hợp với võ sĩ hiện tại; rỗng nếu không có.
func offer_division(pid := "lion") -> Dictionary:
	var kg := data.profile.current_weight
	for d in PromotionDB.promotion(pid).get("divisions", []):
		if d.gender == data.profile.gender and kg <= float(d.max_kg) * (1.0 + CareerConfig.OFFER_MAX_CUT):
			return d
	return {}

func purse_for(bonus := 1.0) -> int:
	var base: int = int(state.contract.purse) if not state.contract.is_empty() else CareerConfig.BASE_PURSE
	return int(round(base * (1.0 + state.fame / 100.0) * bonus / 100000.0)) * 100000

func _make_offer() -> void:
	if not state.offer.is_empty() or today() < state.next_offer_day or not tournament.active_competition().is_empty():
		return
	var d := offer_division()
	if d.is_empty():
		return
	var pool := tournament.pick_opponents("lion", d.id, 24)
	if pool.is_empty():
		return
	# Người chơi càng nổi tiếng càng được ghép với đối thủ thứ hạng cao hơn.
	var spread := mini(pool.size(), 4)
	var from := clampi(pool.size() - spread - state.fame / 8, 0, pool.size() - spread)
	state.serial += 1
	var fid: String = pool[from + absi(("%s|%d" % [data.profile.fighter_id, state.serial]).hash()) % spread]
	state.offer = {"promotion": "lion", "division": d.id, "opponent": fid, "opponent_name": tournament.name_of("lion", fid),
		"fight_day": today() + CareerConfig.OFFER_NOTICE_DAYS, "expires": today() + CareerConfig.OFFER_VALID_DAYS, "purse": purse_for()}
	note("Lời mời thi đấu: gặp %s hạng %s." % [state.offer.opponent_name, d.name])
	_emit("offer_received", state.offer)

func accept_offer() -> Dictionary:
	if state.offer.is_empty():
		return {"ok": false, "errors": ["Không có lời mời nào."]}
	var o := state.offer
	# Ngày đấu giữ khoảng chuẩn bị đầy đủ kể cả khi nhận muộn.
	var day := maxi(int(o.fight_day), today() + CareerConfig.FIGHT_WEEK_DAYS)
	var result := tournament.create_single(o.promotion, o.division, o.opponent, day)
	if not result.ok:
		return result
	state.offer = {}
	var f := next_fight()
	note("Đã nhận trận gặp %s vào ngày %d." % [f.opponent_name, day])
	_emit("fight_scheduled", {"bout": f.bout.id, "day": day})
	prep()
	_check_fight_week()
	return result

func decline_offer() -> void:
	if state.offer.is_empty():
		return
	note("Đã từ chối trận gặp %s." % state.offer.opponent_name)
	state.offer = {}
	state.next_offer_day = today() + CareerConfig.OFFER_RETRY_DAYS
	_relation("manager", {"trust": -2})
	state.emit_changed()

func _make_contract_offer() -> void:
	if state.contract.is_empty() and state.contract_offer.is_empty():
		state.contract_offer = {"promotion": "lion", "purse": CareerConfig.BASE_PURSE + 1_000_000 + state.fame * 50_000,
			"bouts": CareerConfig.CONTRACT_BOUTS, "days": CareerConfig.CONTRACT_DAYS, "negotiated": false}

func can_negotiate() -> bool:
	return not state.contract_offer.is_empty() and not state.contract_offer.negotiated

func negotiate() -> Dictionary:
	if not can_negotiate():
		return {"ok": false, "text": "Không thể đàm phán thêm."}
	state.contract_offer.negotiated = true
	var good: bool = state.fame >= CareerConfig.NEGOTIATE_FAME or int(chat.relation("manager").trust) >= CareerConfig.NEGOTIATE_TRUST
	if good:
		state.contract_offer.purse = int(state.contract_offer.purse * CareerConfig.NEGOTIATE_RAISE)
	state.emit_changed()
	return {"ok": good, "text": "Đàm phán thành công: tăng 20%." if good else "Ban tổ chức giữ nguyên mức cũ (cần danh tiếng %d hoặc quản lý tin tưởng %d)." % [CareerConfig.NEGOTIATE_FAME, CareerConfig.NEGOTIATE_TRUST]}

func sign_contract() -> bool:
	if state.contract_offer.is_empty():
		return false
	var o := state.contract_offer
	state.contract = {"promotion": o.promotion, "purse": o.purse, "bouts_left": o.bouts, "expires": today() + int(o.days), "signed": today()}
	state.contract_offer = {}
	if not state.offer.is_empty():
		state.offer.purse = purse_for()
	note("Đã ký hợp đồng %d trận, %s mỗi trận." % [state.contract.bouts_left, money_text(state.contract.purse)])
	_emit("contract_signed", state.contract)
	return true

# ---------- Tiền, danh tiếng, quan hệ ----------

static func money_text(amount: int) -> String:
	return "%.1f triệu đ" % (amount / 1_000_000.0)

func add_money(amount: int, reason: String) -> void:
	if amount == 0:
		return
	state.money = maxi(0, state.money + amount)
	state.ledger.append({"day": today(), "amount": amount, "reason": reason})
	while state.ledger.size() > CareerConfig.LEDGER_LIMIT:
		state.ledger.pop_front()

func add_fame(amount: int) -> void:
	state.fame = clampi(state.fame + amount, 0, 100)

func rivalry_with(pid: String, fid: String) -> int:
	return int(state.rivalries.get("%s/%s" % [pid, fid], 0))

func add_rivalry(pid: String, fid: String, amount: int) -> void:
	var key := "%s/%s" % [pid, fid]
	var before := int(state.rivalries.get(key, 0))
	state.rivalries[key] = clampi(before + amount, 0, 100)
	if before < 40 and state.rivalries[key] >= 40:
		note("Đối đầu với %s đã thành thù địch." % tournament.name_of(pid, fid))
		_emit("rivalry_up", {"key": key})

func _relation(npc_id: String, stats: Dictionary) -> void:
	chat.apply_effects([{"rel": stats}], npc_id)

func _mental(deltas: Dictionary) -> void:
	for key in deltas:
		if ChatService.MENTAL_BASE.has(key):
			state.mental_mods[key] = clampi(int(state.mental_mods.get(key, 0)) + int(deltas[key]), -20, 20)

# ---------- Sinh hoạt ----------

func schedule_today() -> Array:
	return CareerConfig.PLANS.get(state.plan, CareerConfig.PLANS.balanced)[1][GameCalendar.weekday(today())]

## Tập đúng bài trong lịch tuần, đi qua Training System (cùng giới hạn và chấn thương).
func train_scheduled() -> Dictionary:
	var slot := schedule_today()
	if slot.is_empty():
		return {"ok": false, "reason": "Hôm nay là ngày nghỉ theo lịch."}
	if state.daily.get("scheduled", 0) == today():
		return {"ok": false, "reason": "Đã tập bài theo lịch hôm nay."}
	var result := data.training.perform(slot[0], slot[1], 60)
	if result.ok:
		state.daily["scheduled"] = today()
		state.emit_changed()
	return result

func end_day() -> void:
	data.training.rest()

## Kết thúc nhiều ngày, dừng lại khi có việc cần người chơi quyết định.
func skip_days(limit: int) -> int:
	var count := 0
	while count < limit:
		var f := next_fight()
		if not f.is_empty() and f.days_left <= 0:
			break
		var before := [state.inbox.size(), state.offer.is_empty(), not f.is_empty() and f.fight_week]
		end_day()
		count += 1
		var g := next_fight()
		if state.inbox.size() > before[0] or (before[1] and not state.offer.is_empty()) or (not before[2] and not g.is_empty() and g.fight_week):
			break
	return count

func physio() -> Dictionary:
	if data.body_condition.get_active_injuries().is_empty():
		return {"ok": false, "text": "Không có chấn thương cần trị liệu."}
	if state.daily.get("physio", 0) == today():
		return {"ok": false, "text": "Hôm nay đã trị liệu."}
	if state.money < CareerConfig.PHYSIO_COST:
		return {"ok": false, "text": "Không đủ tiền."}
	add_money(-CareerConfig.PHYSIO_COST, "Trị liệu chấn thương")
	state.daily["physio"] = today()
	data.body_condition.update_injury_recovery(2.0)
	state.emit_changed()
	return {"ok": true, "text": "Trị liệu xong: chấn thương hồi thêm 2 ngày."}

# ---------- Sự kiện ----------

func _matches(c: Dictionary) -> bool:
	if state.fame < int(c.get("min_fame", 0)):
		return false
	if state.money < int(c.get("min_money", 0)):
		return false
	if data.body_condition.get_fatigue() < float(c.get("min_fatigue", 0)):
		return false
	if c.has("min_coach_trust") and int(chat.relation("coach").trust) < int(c.min_coach_trust):
		return false
	return true

func _make_daily_event() -> void:
	var day := today()
	if (state.last_event_day > 0 and day - state.last_event_day < CareerConfig.EVENT_EVERY_DAYS) or state.inbox.size() >= 4:
		return
	var waiting: Array = state.inbox.map(func(e): return e.id)
	var pool := events_def.filter(func(d): return d.type == "daily" and not d.id in waiting and _matches(d.get("conditions", {})))
	if pool.is_empty():
		return
	state.last_event_day = day
	_push(pool[absi(("%s|%d" % [data.profile.fighter_id, day]).hash()) % pool.size()], next_fight())

func _push(def: Dictionary, f: Dictionary) -> void:
	state.serial += 1
	var who: String = f.get("opponent_name", "đối thủ")
	var expires := today() + int(def.get("days", 3))
	if not f.is_empty() and def.type == "fight_week":
		expires = maxi(today(), f.day)
	state.inbox.append({"key": "V%d" % state.serial, "id": def.id, "day": today(), "expires": expires,
		"title": def.title.replace("{opponent}", who), "text": def.text.replace("{opponent}", who),
		"promotion": f.get("promotion", ""), "opponent": f.get("opponent_id", "")})
	while state.inbox.size() > CareerConfig.INBOX_LIMIT:
		state.inbox.pop_front()
	_emit("event_added", {"id": def.id})

func definition(id: String) -> Dictionary:
	for d in events_def:
		if d.id == id:
			return d
	return {}

## Áp dụng lựa chọn: mọi hiệu ứng do GDScript kiểm soát, danh sách loại hiệu ứng cố định.
func choose(key: String, index: int) -> Dictionary:
	var found := state.inbox.filter(func(e): return e.key == key)
	if found.is_empty():
		return {"ok": false, "text": "Sự kiện không còn."}
	var item: Dictionary = found[0]
	var choices: Array = definition(item.id).get("choices", [])
	if index < 0 or index >= choices.size():
		return {"ok": false, "text": "Lựa chọn không hợp lệ."}
	var choice: Dictionary = choices[index]
	var effects: Dictionary = choice.get("effects", {})
	var cost := -int(effects.get("money", 0))
	if cost > state.money:
		return {"ok": false, "text": "Không đủ tiền."}
	state.inbox.erase(item)
	add_money(int(effects.get("money", 0)), item.title)
	add_fame(int(effects.get("fame", 0)))
	for npc_id in effects.get("rel", {}):
		_relation(npc_id, effects.rel[npc_id])
	if effects.has("rivalry") and item.opponent != "":
		add_rivalry(item.promotion, item.opponent, int(effects.rivalry))
	_mental(effects.get("mental", {}))
	var c := data.body_condition
	var energy := float(effects.get("energy", 0))
	var fatigue := float(effects.get("fatigue", 0))
	if energy != 0.0:
		c.set_energy(c.get_energy() + energy)
	if fatigue != 0.0:
		c.set_fatigue(c.get_fatigue() + fatigue)
	note("%s: %s" % [item.title, choice.text])
	state.emit_changed()
	return {"ok": true, "text": choice.get("result", "")}

# ---------- Hậu trận ----------

## Được TournamentService phát cho MỌI trận của người chơi được ghi nhận.
func _on_bout_recorded(info: Dictionary) -> void:
	var outcome: String = info.outcome
	var title: bool = info.title
	var factor := float(CareerConfig.TITLE_PURSE_FACTOR if title else 1)
	var purse := purse_for(factor)
	add_money(purse, "Thù lao trận gặp %s" % info.opponent_name)
	if outcome == "w":
		add_money(purse, "Thưởng thắng trận")
	add_fame({"w": 6, "d": 1, "l": -2}[outcome] + (10 if title and outcome == "w" else 0))
	if not state.contract.is_empty() and state.contract.promotion == info.promotion:
		state.contract.bouts_left = int(state.contract.bouts_left) - 1
	add_rivalry(info.promotion, info.opponent, 15 if rivalry_with(info.promotion, info.opponent) > 0 else 8)
	_relation("coach", {"trust": 3 if outcome == "w" else -2, "respect": 2})
	_relation("manager", {"trust": 2 if outcome == "w" else 0})
	state.prep = {}
	state.mental_mods = {}
	state.inbox = state.inbox.filter(func(e): return definition(e.id).get("type", "") != "fight_week")
	state.next_offer_day = today() + CareerConfig.OFFER_RETRY_DAYS
	var names := {"w": "Thắng", "l": "Thua", "d": "Hoà"}
	note("%s trước %s (%s). Nhận %s." % [names[outcome], info.opponent_name, info.method, money_text(purse * (2 if outcome == "w" else 1))])
	for def in events_def:
		if def.type == "post" and outcome in def.get("outcomes", []):
			_push(def, {"opponent_name": info.opponent_name, "opponent_id": info.opponent, "promotion": info.promotion})
	_emit("fight_finished", info)

## Chấn thương suy ra từ máu còn lại mà Combat Engine đo được (không ngẫu nhiên).
func apply_fight_injuries(hp: Dictionary, lost_by_ko: bool) -> Array[String]:
	var c := data.body_condition
	var added: Array[String] = []
	var add := func(n: String, type: int, severity: int, area: int) -> void:
		if c.add_injury(n, type, severity, area):
			added.append(n)
	if lost_by_ko:
		add.call("Chấn động não", FighterInjury.Type.CONCUSSION, FighterInjury.Severity.MODERATE, FighterInjury.Area.HEAD)
		state.next_offer_day = today() + CareerConfig.KO_SUSPENSION_DAYS
		note("Bị knock-out: tạm nghỉ thi đấu %d ngày." % CareerConfig.KO_SUSPENSION_DAYS)
	for zone in [["head_hp", "Rách mặt", FighterInjury.Type.CUT, FighterInjury.Area.FACE],
			["body_hp", "Bầm sườn", FighterInjury.Type.BRUISE, FighterInjury.Area.RIB],
			["leg_hp", "Bong gân chân", FighterInjury.Type.SPRAIN, FighterInjury.Area.LEG]]:
		var left := float(hp.get(zone[0], 100.0))
		if left < 45.0:
			var severity := FighterInjury.Severity.MODERATE if left <= 20.0 else FighterInjury.Severity.MINOR
			add.call(zone[1], zone[2], severity, zone[3])
	if not added.is_empty():
		note("Chấn thương sau trận: %s." % ", ".join(added))
		_injured = c.get_active_injuries().map(func(i): return i.injury_id)
		_emit("injury", {"names": added})
	return added
