class_name TournamentService
extends RefCounted
## Luật của giải đấu. Đây là NƠI DUY NHẤT thay đổi TournamentState.
## Kết quả trận luôn đến từ Combat Engine (trận của người chơi, hoặc BoutSimulator).

const PLAYER := "player"
const SEASON_SIZE := 6
const CUP_SIZES := [4, 8]
const EVENT_GAP := 7        # ngày giữa hai sự kiện
const FIRST_GAP := 3
const ROUNDS_NORMAL := 3
const ROUNDS_TITLE := 5
const WIN_POINTS := 3
const DRAW_POINTS := 1
const FIGHT_ENERGY := 35.0  # cái giá của một trận, đi qua FighterCondition
const FIGHT_FATIGUE := 30.0
const BOUT_TYPES := {"league": "Trận tính điểm", "title": "Tranh đai vô địch", "defense": "Bảo vệ đai", "quarter": "Tứ kết", "semi": "Bán kết", "final": "Chung kết", "single": "Trận theo lời mời"}

var data: FighterData
var state: TournamentState

func _init(p_data: FighterData) -> void:
	data = p_data
	state = data.tournament

func today() -> int:
	return int(data.training.day)

func name_of(pid: String, fid: String) -> String:
	if fid == PLAYER:
		return data.display_name
	return PromotionDB.fighter(pid, fid).get("name", "Võ sĩ không còn trong dữ liệu")

# ---------- Điều kiện thi đấu ----------

## Danh sách lý do không được thi đấu ở hạng này; rỗng = đủ điều kiện.
func eligibility(pid: String, did: String, weighed_in := false) -> Array[String]:
	var reasons: Array[String] = []
	var d := PromotionDB.division(pid, did)
	if d.is_empty():
		reasons.append("Hạng cân không tồn tại.")
		return reasons
	if d.gender != data.profile.gender:
		reasons.append("Hạng %s không dành cho giới tính của võ sĩ." % d.name)
	# Dùng chính bộ kiểm tra của FighterWeight với giới hạn riêng của tổ chức.
	var w := data.body_weight
	var check := w.validate({data.profile.weight_class: float(d.max_kg)})
	# weighed_in: đã đạt cân ký chính thức thì cân sau hồi phục không còn bị xét.
	if not weighed_in and not check.eligible:
		reasons.append("Cân nặng %.1f kg vượt giới hạn %.0f kg (thừa %.1f kg)." % [w.current(), d.max_kg, check.over_by])
	# Ranh giới thuộc hạng nhẹ hơn: phải TRÊN mức dưới và không quá mức trên.
	if not weighed_in and w.current() <= float(d.min_kg) + 0.001:
		reasons.append("Cân nặng %.1f kg chưa vượt mức dưới %.0f kg của hạng." % [w.current(), d.min_kg])
	if not weighed_in and w.has_target() and (w.target() > float(d.max_kg) + 0.001 or w.target() <= float(d.min_kg) + 0.001):
		reasons.append("Cân nặng mục tiêu %.1f kg nằm ngoài hạng %s." % [w.target(), d.name])
	var condition := data.body_condition
	if condition.get_active_injuries().any(func(i): return i.severity >= FighterInjury.Severity.MODERATE):
		reasons.append("Đang chấn thương từ mức trung bình trở lên.")
	if condition.get_fatigue_status() == FighterCondition.Status.EXHAUSTED:
		reasons.append("Võ sĩ đang kiệt sức, cần nghỉ ngơi.")
	return reasons

# ---------- Truy vấn ----------

func competition(id: String) -> Dictionary:
	for c in state.competitions:
		if c.id == id:
			return c
	return {}

## Mỗi lúc chỉ một giải đang diễn ra, nên không ai bị xếp hai lịch cùng lúc.
func active_competition() -> Dictionary:
	for c in state.competitions:
		if c.status == "active":
			return c
	return {}

func event(id: String) -> Dictionary:
	for e in state.events:
		if e.id == id:
			return e
	return {}

func next_event(comp: Dictionary) -> Dictionary:
	for id in comp.get("events", []):
		var e := event(id)
		if e.status in ["upcoming", "live"]:
			return e
	return {}

func find_bout(bout_id: String) -> Array:
	for e in state.events:
		for b in e.bouts:
			if b.id == bout_id:
				return [e, b]
	return []

func player_bout(e: Dictionary) -> Dictionary:
	for b in e.get("bouts", []):
		if PLAYER in [b.red, b.blue] and b.result.is_empty():
			return b
	return {}

func record_of(pid: String, fid: String) -> Dictionary:
	if fid == PLAYER:
		return {"w": data.profile.wins, "l": data.profile.losses, "d": data.profile.draws}
	return state.records.get("%s/%s" % [pid, fid], {"w": 0, "l": 0, "d": 0})

func title(pid: String, did: String) -> Dictionary:
	return state.titles.get("%s/%s" % [pid, did], {"holder": "", "reigns": []})

func days_held(reign: Dictionary) -> int:
	return (today() if reign.to_day < 0 else int(reign.to_day)) - int(reign.from_day)

## Ứng viên số 1 trong hạng cân (bỏ qua người đang giữ đai).
func title_contender(pid: String, did: String, exclude_id := "") -> String:
	var pool := pick_opponents(pid, did, 12)
	for fid in pool:
		if fid != exclude_id and fid != PLAYER:
			return fid
	return ""

## Kiểm tra điều kiện thách đấu / tranh đai trống / bảo vệ đai 5 hiệp trực tiếp.
func can_challenge_title(pid: String, did: String) -> Dictionary:
	var t := title(pid, did)
	var holder: String = str(t.holder)
	var mode := "vacant" if holder == "" else ("defense" if holder == PLAYER else "challenge")
	var opponent := holder if mode == "challenge" else title_contender(pid, did, holder)
	var reasons: Array[String] = eligibility(pid, did)
	if not active_competition().is_empty():
		reasons.append("Đang có một giải hoặc trận chưa kết thúc.")
	if opponent == "":
		reasons.append("Chưa có đối thủ phù hợp ở hạng cân này.")
	var wins := int(data.profile.wins)
	var fame := int(data.career.fame)
	var place := 0
	var table := ranking(pid, did)
	for i in table.size():
		if table[i].id == PLAYER:
			place = i + 1
	if mode == "vacant" and wins < 1 and fame < 15:
		reasons.append("Tranh đai trống cần ít nhất 1 trận thắng trong sự nghiệp hoặc danh tiếng ≥ 15 (hiện %d thắng, %d danh tiếng)." % [wins, fame])
	elif mode == "challenge" and wins < 2 and (place == 0 or place > 3) and fame < 25:
		reasons.append("Thách đấu nhà vô địch cần ≥ 2 trận thắng, Top 3 xếp hạng hạng cân, hoặc danh tiếng ≥ 25.")
	return {
		"ok": reasons.is_empty(),
		"mode": mode,
		"holder": holder,
		"opponent": opponent,
		"rank_place": place,
		"reasons": reasons,
	}

## Xếp lịch trận Tranh đai / Bảo vệ đai 5 hiệp (kết thúc qua _advance giống trận đơn).
func create_title_bout(pid: String, did: String, fight_day := -1) -> Dictionary:
	var check := can_challenge_title(pid, did)
	if not check.ok:
		return {"ok": false, "errors": check.reasons}
	var d := PromotionDB.division(pid, did)
	var is_defense: bool = check.mode == "defense"
	var bout_type := "defense" if is_defense else "title"
	var day := fight_day if fight_day > 0 else (today() + FIRST_GAP)
	state.serial += 1
	var comp := {
		"id": "C%d" % state.serial, "kind": "single", "promotion": pid, "division": did, "size": 2,
		"name": "%s · %s" % ["Bảo vệ đai vô địch" if is_defense else "Tranh đai vô địch", d.name],
		"status": "active", "stage": 0, "participants": [PLAYER, check.opponent], "events": [], "table": {}, "champion": "",
	}
	state.competitions.append(comp)
	_new_event(comp, [[check.opponent, PLAYER] if check.mode == "challenge" else [PLAYER, check.opponent]], bout_type, day)
	state.emit_changed()
	return {"ok": true, "errors": [], "competition": comp, "mode": check.mode, "opponent": check.opponent}

## Tổng hợp đai vô địch của toàn bộ các hạng cân trong tổ chức.
func all_title_stats(pid: String) -> Array:
	var out: Array = []
	for d in PromotionDB.promotion(pid).get("divisions", []):
		var t := title(pid, d.id)
		var real_champ := {}
		for f in PromotionDB.search(pid, "", d.id, "", "champion"):
			real_champ = f
			break
		var defenses := 0
		var held_days := 0
		if t.holder != "" and not t.reigns.is_empty():
			defenses = int(t.reigns.back().defenses)
			held_days = days_held(t.reigns.back())
		out.append({
			"division": d,
			"holder": str(t.holder),
			"reigns": t.reigns,
			"defenses": defenses,
			"days_held": held_days,
			"real_champion": real_champ,
		})
	return out

## [{id, w, l, d, pts, diff}] xếp theo điểm, số trận thắng, chênh lệch sát thương.
static func sorted_table(table: Dictionary, order: Array = []) -> Array:
	var rows := []
	for fid in table:
		var row: Dictionary = table[fid].duplicate()
		row["id"] = fid
		rows.append(row)
	rows.sort_custom(func(a, b):
		for key in ["pts", "w", "diff"]:
			if a[key] != b[key]:
				return a[key] > b[key]
		var x := order.find(a.id)
		var y := order.find(b.id)
		return x < y if x != y else str(a.id) < str(b.id))
	return rows

func ranking(pid: String, did: String) -> Array:
	return sorted_table(state.rankings.get("%s/%s" % [pid, did], {}))

func standings(comp: Dictionary) -> Array:
	return sorted_table(comp.table, comp.participants)

# ---------- Tạo giải ----------

## Đối thủ ưu tiên: đương kim vô địch trong game, rồi thứ hạng trong game, rồi nguồn ngoài đời.
func pick_opponents(pid: String, did: String, count: int) -> Array:
	var pool := PromotionDB.search(pid, "", did).map(func(f): return f.id)
	var real := func(fid: String) -> float:
		var f := PromotionDB.fighter(pid, fid)
		return (0.0 if f.champion else (float(f.rank) if f.rank > 0 else 100.0)) - (f.wins - f.losses) * 0.001
	var in_game := ranking(pid, did).map(func(r): return r.id)
	var holder: String = title(pid, did).holder
	pool.sort_custom(func(a, b):
		if (a == holder) != (b == holder):
			return a == holder
		var x := in_game.find(a)
		var y := in_game.find(b)
		if x != y:
			return x >= 0 and (y < 0 or x < y)
		if real.call(a) != real.call(b):
			return real.call(a) < real.call(b)
		return a < b)
	return pool.slice(0, count)

func _new_competition(pid: String, did: String, kind: String, size: int) -> Dictionary:
	var errors := eligibility(pid, did)
	if not active_competition().is_empty():
		errors.append("Đang có một giải chưa kết thúc.")
	var opponents := pick_opponents(pid, did, size - 1)
	if opponents.size() < size - 1:
		errors.append("Hạng cân này chưa đủ %d võ sĩ trong dữ liệu." % (size - 1))
	if not errors.is_empty():
		return {"ok": false, "errors": errors}
	var number := state.competitions.filter(func(c): return c.kind == kind and c.promotion == pid).size() + 1
	var d := PromotionDB.division(pid, did)
	state.serial += 1
	var comp := {
		"id": "C%d" % state.serial, "kind": kind, "promotion": pid, "division": did, "size": size,
		"name": "%s %d · %s" % ["Mùa giải" if kind == "season" else "Giải loại trực tiếp %d võ sĩ" % size, number, d.name],
		"status": "active", "stage": 0, "participants": opponents + [PLAYER], "events": [], "table": {}, "champion": "",
	}
	state.competitions.append(comp)
	return {"ok": true, "errors": [], "competition": comp}

## Một trận đơn theo lời mời thi đấu của Career Mode (cùng cân ký, xếp hạng, lịch sử như giải).
func create_single(pid: String, did: String, opponent: String, day: int) -> Dictionary:
	var errors: Array[String] = eligibility(pid, did, true)
	var d := PromotionDB.division(pid, did)
	if not active_competition().is_empty():
		errors.append("Đang có một giải chưa kết thúc.")
	if PromotionDB.fighter(pid, opponent).is_empty():
		errors.append("Không tìm thấy đối thủ.")
	if not d.is_empty() and data.profile.current_weight > float(d.max_kg) * (1.0 + CareerConfig.OFFER_MAX_CUT):
		errors.append("Cân nặng quá xa giới hạn %.0f kg của hạng." % d.max_kg)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}
	state.serial += 1
	var comp := {
		"id": "C%d" % state.serial, "kind": "single", "promotion": pid, "division": did, "size": 2,
		"name": "Trận theo lời mời · %s" % d.name, "status": "active", "stage": 0,
		"participants": [PLAYER, opponent], "events": [], "table": {}, "champion": "",
	}
	state.competitions.append(comp)
	_new_event(comp, [[PLAYER, opponent]], "single", day)
	state.emit_changed()
	return {"ok": true, "errors": errors, "competition": comp}

## Vòng tròn một lượt: mỗi võ sĩ gặp mọi người đúng một lần, sau đó là trận tranh đai.
func create_season(pid: String, did: String) -> Dictionary:
	var result := _new_competition(pid, did, "season", SEASON_SIZE)
	if not result.ok:
		return result
	var comp: Dictionary = result.competition
	for fid in comp.participants:
		comp.table[fid] = {"w": 0, "l": 0, "d": 0, "pts": 0, "diff": 0}
	var circle: Array = comp.participants.duplicate()
	for round_index in circle.size() - 1:
		var pairs := []
		for i in circle.size() / 2:
			pairs.append([circle[i], circle[circle.size() - 1 - i]])
		_new_event(comp, pairs, "league", today() + FIRST_GAP + round_index * EVENT_GAP)
		circle.insert(1, circle.pop_back())
	state.emit_changed()
	return result

func create_cup(pid: String, did: String, size: int) -> Dictionary:
	if not size in CUP_SIZES:
		return {"ok": false, "errors": ["Chỉ hỗ trợ giải 4 hoặc 8 võ sĩ."] as Array[String]}
	var result := _new_competition(pid, did, "cup", size)
	if not result.ok:
		return result
	var comp: Dictionary = result.competition
	# Hạt giống 1 gặp hạt giống cuối; hai hạt giống đầu chỉ có thể gặp nhau ở chung kết.
	var order: Array = [1, 4, 2, 3] if size == 4 else [1, 8, 4, 5, 2, 7, 3, 6]
	var pairs := []
	for i in range(0, size, 2):
		pairs.append([comp.participants[order[i] - 1], comp.participants[order[i + 1] - 1]])
	_new_event(comp, pairs, _stage_type(pairs.size()), today() + FIRST_GAP)
	state.emit_changed()
	return result

static func _stage_type(bouts: int) -> String:
	return "final" if bouts == 1 else ("semi" if bouts == 2 else "quarter")

func _new_event(comp: Dictionary, pairs: Array, type: String, day: int) -> void:
	state.serial += 1
	var promo := PromotionDB.promotion(comp.promotion)
	var number := state.events.filter(func(e): return e.promotion == comp.promotion).size() + 1
	var title_bout := type in ["title", "defense"]
	var bouts := []
	for i in pairs.size():
		state.serial += 1
		bouts.append({
			"id": "B%d" % state.serial, "red": pairs[i][0], "blue": pairs[i][1], "division": comp.division,
			"type": type, "title": title_bout, "rounds": ROUNDS_TITLE if title_bout else ROUNDS_NORMAL,
			"round_seconds": int(FightManager.ROUND_TIME), "result": {},
		})
	# Trận chính đứng đầu: trận có người chơi, sau đó theo thứ tự hạt giống.
	bouts.sort_custom(func(a, b): return int(PLAYER in [a.red, a.blue]) > int(PLAYER in [b.red, b.blue]))
	var e := {
		"id": "E%d" % state.serial, "code": "%s-G%02d" % [promo.code, number], "promotion": comp.promotion,
		"name": "%s – Sự kiện %d: %s" % [promo.name, number, BOUT_TYPES[type]], "competition": comp.id,
		"day": day, "venue": promo.venues[(number - 1) % promo.venues.size()], "status": "upcoming", "bouts": bouts,
	}
	state.events.append(e)
	comp.events.append(e.id)

## Huỷ giải (người chơi bỏ cuộc). Các trận đã đấu vẫn được giữ.
func cancel(comp_id: String) -> void:
	var comp := competition(comp_id)
	if comp.get("status", "") != "active":
		return
	comp.status = "cancelled"
	for id in comp.events:
		var e := event(id)
		if e.status != "done":
			e.status = "cancelled"
	state.emit_changed()

# ---------- Thi đấu ----------

## Chờ tới ngày bằng cơ chế nghỉ sẵn có (hồi phục và tính ngày như màn Tập luyện).
func wait_until(day: int) -> void:
	while today() < day:
		data.training.rest()

## Lỗi ngăn người chơi đấu trận này ngay bây giờ.
func check_player_bout(bout_id: String) -> Array[String]:
	var found := find_bout(bout_id)
	var errors: Array[String] = []
	if found.is_empty() or not found[1].result.is_empty() or not PLAYER in [found[1].red, found[1].blue]:
		errors.append("Không có trận chờ đấu.")
		return errors
	var comp := competition(found[0].competition)
	if comp.status != "active" or next_event(comp).get("id", "") != found[0].id:
		errors.append("Trận này chưa tới lượt hoặc giải đã dừng.")
	if today() < found[0].day:
		errors.append("Chưa tới ngày thi đấu (ngày %d)." % found[0].day)
	errors.append_array(eligibility(comp.promotion, found[1].division, weighed_in(bout_id)))
	return errors

# ---------- Cân ký chính thức ----------

const WEIGH_IN_DAYS_BEFORE := 1
const REGAIN_RATIO := 0.5      # phần cân đã ép được lấy lại khi hồi phục
const REGAIN_MAX_KG := 2.5
const RECOVER_ENERGY := 25.0
const RECOVER_FATIGUE := 20.0

## Trận kế tiếp của người chơi trong giải đang diễn ra; rỗng nếu không có.
func next_player_bout() -> Dictionary:
	var comp := active_competition()
	if comp.is_empty():
		return {}
	var e := next_event(comp)
	var b := player_bout(e)
	return {} if b.is_empty() else {"event": e, "bout": b, "promotion": comp.promotion}

func weigh_record(bout_id: String) -> Dictionary:
	var found := find_bout(bout_id)
	return {} if found.is_empty() else found[1].get("weigh_in", {})

func weighed_in(bout_id: String) -> bool:
	return bool(weigh_record(bout_id).get("passed", false))

## Ghi kết quả cân ký. Trượt cân: chỉ ghi lần cân, được cân lại; không đổi thành tích hay xếp hạng.
func official_weigh_in(bout_id: String) -> Dictionary:
	var next := next_player_bout()
	if next.is_empty() or next.bout.id != bout_id:
		return {"ok": false, "reason": "Không có trận chờ cân ký."}
	if today() < int(next.event.day) - WEIGH_IN_DAYS_BEFORE:
		return {"ok": false, "reason": "Cân ký mở từ ngày %d." % (int(next.event.day) - WEIGH_IN_DAYS_BEFORE)}
	if weighed_in(bout_id):
		return {"ok": false, "reason": "Đã đạt cân, kết quả đã được ghi."}
	var d := PromotionDB.division(next.promotion, next.bout.division)
	var kg := data.body_weight.current()
	var passed := kg <= float(d.max_kg) + 0.001 and kg > float(d.min_kg) + 0.001
	var record: Dictionary = next.bout.get("weigh_in", {"attempts": [], "recovered": false})
	record.merge({"day": today(), "weight": kg, "limit": float(d.max_kg), "min": float(d.min_kg), "passed": passed}, true)
	record.attempts.append({"day": today(), "weight": kg})
	next.bout["weigh_in"] = record
	state.emit_changed()
	return {"ok": true, "passed": passed, "record": record}

## Hồi phục sau cân ký, một lần mỗi trận. Cơ chế game, đi qua Weight và Condition System.
func recover_after_weigh_in(bout_id: String) -> Dictionary:
	var record := weigh_record(bout_id)
	if not weighed_in(bout_id):
		return {"ok": false, "reason": "Cần đạt cân trước khi hồi phục."}
	if record.recovered:
		return {"ok": false, "reason": "Đã hồi phục cho trận này."}
	record.recovered = true
	var w := data.body_weight
	var cut := maxf(0.0, w.start_weight() - float(record.weight)) if w.has_target() else 0.0
	var kg := minf(cut * REGAIN_RATIO, REGAIN_MAX_KG)
	var c := data.body_condition
	var energy := c.get_energy()
	var fatigue := c.get_fatigue()
	if kg > 0.001:
		w.change(kg, "Hồi phục sau cân ký")
		data.training.water_debt = maxf(0.0, data.training.water_debt - kg)
	c.recover_energy(RECOVER_ENERGY)
	c.reduce_fatigue(RECOVER_FATIGUE)
	state.emit_changed()
	return {"ok": true, "regained": kg, "energy": c.get_energy() - energy, "fatigue": fatigue - c.get_fatigue()}

## Mô phỏng MỘT trận không có người chơi. Trả về false nếu không còn trận nào như vậy.
func simulate_next_bout(event_id: String, host: Node) -> bool:
	var e := event(event_id)
	if e.is_empty() or not e.status in ["upcoming", "live"] or today() < e.day:
		return false
	for b in e.bouts:
		if not b.result.is_empty() or PLAYER in [b.red, b.blue]:
			continue
		var red := PromotionDB.fighter(e.promotion, b.red)
		var blue := PromotionDB.fighter(e.promotion, b.blue)
		if red.is_empty() or blue.is_empty():
			return false
		var out := BoutSimulator.run(host, SimFighter.make(red), SimFighter.make(blue),
			SimFighter.style_spec(SimFighter.style(red))[4], SimFighter.style_spec(SimFighter.style(blue))[4],
			b.rounds, ("%s|%s|%d" % [b.red, b.blue, today()]).hash())
		if out.is_empty():
			return false
		var winner: String = "" if out.winner == "" else b[out.winner]
		return record_result(b.id, winner, out.method, out.damage)
	return false

func simulate_event(event_id: String, host: Node) -> int:
	var count := 0
	while simulate_next_bout(event_id, host):
		count += 1
	return count

## winner_id rỗng = hoà. damage = [đỏ, xanh] do Combat Engine đo. Mỗi trận chỉ ghi một lần.
func record_result(bout_id: String, winner_id: String, method: String, damage: Array) -> bool:
	var found := find_bout(bout_id)
	if found.is_empty():
		return false
	var e: Dictionary = found[0]
	var b: Dictionary = found[1]
	var comp := competition(e.competition)
	if not b.result.is_empty() or comp.status != "active" or not winner_id in ["", b.red, b.blue]:
		return false
	var pid: String = e.promotion
	var advance := winner_id
	var tiebreak := false
	if advance == "" and comp.kind == "cup":
		# Hoà trong loại trực tiếp: đi tiếp nhờ gây nhiều sát thương hơn, bằng nhau thì hạt giống cao hơn.
		tiebreak = true
		if not is_equal_approx(damage[0], damage[1]):
			advance = b.red if damage[0] > damage[1] else b.blue
		else:
			advance = b.red if comp.participants.find(b.red) < comp.participants.find(b.blue) else b.blue
	b.result = {"winner": winner_id, "method": method, "advance": advance, "tiebreak": tiebreak, "day": today()}
	var key := "%s/%s" % [pid, b.division]
	if not state.rankings.has(key):
		state.rankings[key] = {}
	for i in 2:
		var fid: String = [b.red, b.blue][i]
		var outcome := "d" if winner_id == "" else ("w" if fid == winner_id else "l")
		var diff := roundi(damage[i] - damage[1 - i])
		_add_record(pid, fid, outcome)
		if not state.rankings[key].has(fid):
			state.rankings[key][fid] = {"w": 0, "l": 0, "d": 0, "pts": 0, "diff": 0}
		_add_row(state.rankings[key][fid], outcome, diff)
		if b.type == "league":
			_add_row(comp.table[fid], outcome, diff)
	if b.title:
		_update_title(key, b, winner_id)
	state.history.append({"bout": b.id, "event": e.code, "competition": comp.id, "promotion": pid, "division": b.division,
		"red": b.red, "blue": b.blue, "winner": winner_id, "method": method, "title": b.title, "day": today()})
	if PLAYER in [b.red, b.blue]:
		data.body_condition.apply_exertion(FIGHT_ENERGY, FIGHT_FATIGUE)
		data.profile.emit_changed()
	e.status = "live"
	if e.bouts.all(func(x): return not x.result.is_empty()):
		e.status = "done"
		_advance(comp)
	state.emit_changed()
	if PLAYER in [b.red, b.blue]:
		var foe: String = b.blue if b.red == PLAYER else b.red
		state.bout_recorded.emit({"bout": bout_id, "promotion": pid, "opponent": foe, "opponent_name": name_of(pid, foe),
			"outcome": "d" if winner_id == "" else ("w" if winner_id == PLAYER else "l"), "method": method, "title": b.title})
	return true

func _add_record(pid: String, fid: String, outcome: String) -> void:
	if fid == PLAYER:
		match outcome:
			"w": data.profile.wins += 1
			"l": data.profile.losses += 1
			"d": data.profile.draws += 1
		return
	var key := "%s/%s" % [pid, fid]
	if not state.records.has(key):
		state.records[key] = {"w": 0, "l": 0, "d": 0}
	state.records[key][outcome] += 1

static func _add_row(row: Dictionary, outcome: String, diff: int) -> void:
	row[outcome] += 1
	row.pts += WIN_POINTS if outcome == "w" else (DRAW_POINTS if outcome == "d" else 0)
	row.diff += diff

## Đai chỉ đổi chủ qua trận tranh đai. Hoà: người đang giữ vẫn giữ (tính một lần bảo vệ); đai trống thì vẫn trống.
func _update_title(key: String, b: Dictionary, winner_id: String) -> void:
	if not state.titles.has(key):
		state.titles[key] = {"holder": "", "reigns": []}
	var t: Dictionary = state.titles[key]
	var holder: String = t.holder
	if holder != "" and holder in [b.red, b.blue] and winner_id in ["", holder]:
		t.reigns.back().defenses += 1
		return
	if winner_id == "":
		return
	if holder != "":
		t.reigns.back().to_day = today()
	t.holder = winner_id
	t.reigns.append({"holder": winner_id, "from_day": today(), "to_day": -1, "defenses": 0, "bout": b.id})

func _advance(comp: Dictionary) -> void:
	var last := event(comp.events.back())
	if comp.kind == "single":
		comp.status = "done"
		return
	if comp.kind == "cup":
		if last.bouts.size() == 1:
			comp.champion = last.bouts[0].result.advance
			comp.status = "done"
			return
		# Giữ đúng nhánh đấu: thắng của cặp 1 gặp thắng của cặp 2, cặp 3 gặp cặp 4.
		var bracket: Array = last.bouts.duplicate()
		bracket.sort_custom(func(a, c): return _serial_of(a.id) < _serial_of(c.id))
		var pairs := []
		for i in range(0, bracket.size(), 2):
			pairs.append([bracket[i].result.advance, bracket[i + 1].result.advance])
		comp.stage += 1
		_new_event(comp, pairs, _stage_type(pairs.size()), today() + EVENT_GAP)
		return
	if comp.events.any(func(id): return event(id).status != "done"):
		return
	var table := standings(comp)
	if last.bouts[0].type == "league":
		var holder: String = title(comp.promotion, comp.division).holder
		var contenders := table.map(func(r): return r.id).filter(func(id): return id != holder)
		var pair := [contenders[0], contenders[1]] if holder == "" else [holder, contenders[0]]
		_new_event(comp, [pair], "title" if holder == "" else "defense", today() + EVENT_GAP)
		return
	comp.champion = table[0].id
	comp.status = "done"

static func _serial_of(id: String) -> int:
	return int(id.substr(1))
