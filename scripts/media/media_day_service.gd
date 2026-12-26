class_name MediaDayService
extends RefCounted
## Quản lý toàn bộ luồng Media Day & Trash Talk (Họp báo, Khẩu chiến, Face-Off, Bản tin & Thưởng truyền thông).
## Không làm hỏng SaveManager cũ: trạng thái đã hoàn thành được ghi vào CareerState.seen["media:<bout_id>"].

const DATA_PATH := "res://data/media/media_day.json"
const MAX_HYPE := 100
const BONUS_MAX_BASE := 4_000_000

var data: FighterData
var career: CareerService
var tournament: TournamentService
var chat: ChatService
var def: Dictionary = {}

# Phiên Media Day hiện tại
var bout_id := ""             # rỗng = chế độ giao lưu / sparring (không cộng tiền vô hạn)
var is_title_bout := false
var is_real_fighter := false
var promotion_id := "lion"
var opponent_id := "opp_boxer"
var opponent_name := "Phạm Gia Bảo"
var opponent_style := "Tay đấm"
var opponent_personality := "hung_hang"
var opponent_entry: Dictionary = {}   # dict LC hoặc NPC

var stage := "press"          # "press" | "trashtalk" | "faceoff" | "recap"
var hype := 15
var press_index := 0
var talk_index := 0
var questions: Array = []
var talk_log: Array = []      # [{speaker: "player"|"opp"|"press", text, badge}]
var headlines: Array = []
var mental_delta := {}
var fame_gain := 0
var rivalry_gain := 0
var bonus_money := 0
var committed := false
var last_flash := 0.0
var last_reaction := ""
var chosen_pose := ""

func _init(p_data: FighterData, p_career: CareerService, p_tournament: TournamentService, p_chat: ChatService) -> void:
	data = p_data
	career = p_career
	tournament = p_tournament
	chat = p_chat
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		def = parsed
	else:
		push_error("Dữ liệu Media Day hỏng: %s" % DATA_PATH)

func is_done_for(p_bout_id: String) -> bool:
	return p_bout_id != "" and career != null and career.state.seen.has("media:" + p_bout_id)

## Khởi tạo Media Day cho trận sắp tới (nếu có) hoặc NPC giao lưu (demo_npc_id).
func begin(demo_npc_id := "") -> void:
	var nf := career.next_fight() if career != null else {}
	if not nf.is_empty() and demo_npc_id == "":
		bout_id = str(nf.bout.id)
		is_title_bout = bool(nf.bout.title)
		promotion_id = str(nf.promotion)
		opponent_id = str(nf.opponent_id)
		opponent_name = str(nf.opponent_name)
		opponent_entry = PromotionDB.fighter(promotion_id, opponent_id)
		opponent_style = SimFighter.style(opponent_entry) if not opponent_entry.is_empty() else "Cân bằng"
		is_real_fighter = true
		opponent_personality = "diem_tinh" if opponent_style in ["BJJ", "Cân bằng"] else "hung_hang"
	else:
		bout_id = ""
		is_title_bout = false
		is_real_fighter = false
		var nid := demo_npc_id if demo_npc_id != "" else "opp_wrestler"
		var npc_d := chat.npc(nid) if chat != null else {}
		if npc_d.is_empty():
			npc_d = {"id": "opp_wrestler", "name": "Trần Bá Lực", "style": "Đô vật", "personality": "hung_hang"}
		opponent_id = str(npc_d.id)
		opponent_name = str(npc_d.name)
		opponent_style = str(npc_d.get("style", "Cân bằng"))
		opponent_personality = str(npc_d.get("personality", "hung_hang"))
		opponent_entry = npc_d

	hype = 35 if is_title_bout else 18
	if is_real_fighter and career != null and career.rivalry_with(promotion_id, opponent_id) >= 40:
		hype += 15
	press_index = 0
	talk_index = 0
	talk_log.clear()
	headlines.clear()
	mental_delta.clear()
	fame_gain = 0
	rivalry_gain = 0
	bonus_money = 0
	chosen_pose = ""
	last_reaction = ""
	committed = is_done_for(bout_id)
	stage = "recap" if committed else "press"
	_pick_questions()

func _pick_questions() -> void:
	questions.clear()
	var pool: Array = def.get("press_questions", [])
	var picked_ids := {}
	if is_title_bout:
		for q in pool:
			if "title" in q.get("tags", []) and q.id == "pq_title":
				questions.append(q)
				picked_ids[q.id] = true
				break
	for tag in ["general", "striking", "grappling"]:
		for q in pool:
			if questions.size() >= 3:
				break
			if picked_ids.has(q.id):
				continue
			if tag in q.get("tags", []):
				questions.append(q)
				picked_ids[q.id] = true
	for q in pool:
		if questions.size() >= 3:
			break
		if not picked_ids.has(q.id):
			questions.append(q)
			picked_ids[q.id] = true

func _fill(t: String) -> String:
	return t.replace("{player}", data.display_name).replace("{opponent}", opponent_name).replace("{style}", opponent_style)

func current_question() -> Dictionary:
	if press_index < 0 or press_index >= questions.size():
		return {}
	return questions[press_index]

func current_question_text() -> String:
	var q := current_question()
	return _fill(str(q.get("question", "")))

func current_talk_round() -> Dictionary:
	var rounds: Array = def.get("trashtalk_rounds", [])
	if talk_index < 0 or talk_index >= rounds.size():
		return {}
	return rounds[talk_index]

func answer_press(choice_index: int) -> Dictionary:
	var q := current_question()
	if q.is_empty():
		return {"ok": false}
	var choices: Array = q.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return {"ok": false}
	var ch: Dictionary = choices[choice_index]
	var dh := int(ch.get("hype", 0))
	var df := int(ch.get("fame", 0))
	var dr := int(ch.get("rivalry", 0))
	hype = clampi(hype + dh, 0, MAX_HYPE)
	fame_gain += df
	rivalry_gain += dr
	_add_mental_delta(ch.get("mental", {}))
	headlines.append(_fill(str(ch.get("headline", ""))))
	last_reaction = _fill(str(ch.get("reaction", "")))
	last_flash = 0.85 if dh >= 16 else 0.45
	talk_log.append({"speaker": "press", "text": "Thu Hà: " + _fill(str(q.question)), "badge": ""})
	talk_log.append({"speaker": "player", "text": _fill(str(ch.text)), "badge": _badge_str(dh, dr, df)})
	talk_log.append({"speaker": "press", "text": last_reaction, "badge": ""})
	if chat != null and ch.has("reporter"):
		chat.apply_effects([{"rel": {"respect": int(ch.reporter)}}], "reporter")
	press_index += 1
	if press_index >= questions.size():
		stage = "trashtalk"
	return {"ok": true, "reaction": last_reaction, "hype": hype}

func send_trashtalk(option_index: int) -> Dictionary:
	var rnd := current_talk_round()
	if rnd.is_empty():
		return {"ok": false}
	var options: Array = rnd.get("options", [])
	if option_index < 0 or option_index >= options.size():
		return {"ok": false}
	var op: Dictionary = options[option_index]
	var dh := int(op.get("hype", 0))
	var df := int(op.get("fame", 0))
	var dr := int(op.get("rivalry", 0))
	hype = clampi(hype + dh, 0, MAX_HYPE)
	fame_gain += df
	rivalry_gain += dr
	_add_mental_delta(op.get("mental", {}))

	var player_line := _fill(str(op.text))
	var reply_key := "reply_neutral" if is_real_fighter else ("reply_hung_hang" if opponent_personality == "hung_hang" else "reply_diem_tinh")
	var opp_reply := _fill(str(op.get(reply_key, op.get("reply_neutral", ""))))
	last_reaction = "%s đáp lại: %s" % [opponent_name, opp_reply]
	last_flash = 0.75 if dh >= 16 else 0.35
	talk_log.append({"speaker": "player", "text": player_line, "badge": _badge_str(dh, dr, df)})
	talk_log.append({"speaker": "opp", "text": opp_reply, "badge": ""})

	talk_index += 1
	var rounds: Array = def.get("trashtalk_rounds", [])
	if talk_index >= rounds.size():
		stage = "faceoff"
	return {"ok": true, "reply": opp_reply, "hype": hype}

func faceoff_poses() -> Array:
	return def.get("faceoff_poses", [])

func perform_faceoff(pose_id: String) -> Dictionary:
	var spec := {}
	for p in faceoff_poses():
		if p.id == pose_id:
			spec = p
			break
	if spec.is_empty():
		return {"ok": false}
	chosen_pose = pose_id
	var dh := int(spec.get("hype", 0))
	var df := int(spec.get("fame", 0))
	var dr := int(spec.get("rivalry", 0))
	hype = clampi(hype + dh, 0, MAX_HYPE)
	fame_gain += df
	rivalry_gain += dr
	_add_mental_delta(spec.get("mental", {}))
	headlines.append(_fill(str(spec.get("headline", ""))))
	last_reaction = _fill(str(spec.get("crowd", "")))
	last_flash = 1.0 if pose_id == "heated" else 0.75
	stage = "recap"
	_commit_rewards()
	return {"ok": true, "crowd": last_reaction, "hype": hype, "bonus_money": bonus_money}

func _commit_rewards() -> void:
	if committed:
		return
	committed = true
	if bout_id != "":
		var mult := 1.6 if is_title_bout else 1.0
		bonus_money = int(round((float(hype) / 100.0) * BONUS_MAX_BASE * mult / 100_000.0)) * 100_000
		career.state.seen["media:" + bout_id] = {
			"hype": hype, "bonus": bonus_money, "fame": fame_gain, "pose": chosen_pose, "headlines": headlines.duplicate()
		}
		if bonus_money > 0:
			career.add_money(bonus_money, "Thưởng truyền thông Media Day (%d%% Hype)" % hype)
		career.add_fame(clampi(fame_gain / 2, 1, 14))
		if rivalry_gain != 0:
			career.add_rivalry(promotion_id, opponent_id, clampi(rivalry_gain / 2, -10, 25))
		for k in mental_delta:
			if ChatService.MENTAL_BASE.has(k):
				career.state.mental_mods[k] = clampi(int(career.state.mental_mods.get(k, 0)) + clampi(int(mental_delta[k]) / 2, -10, 12), -20, 20)
		career.note("Hoàn tất Media Day trận gặp %s · Hype %d%% · Thưởng %s." % [opponent_name, hype, CareerService.money_text(bonus_money)])
		career.state.emit_changed()
	else:
		# Chế độ giao lưu / Sparring: không cộng tiền vô hạn, chỉ cập nhật quan hệ/tâm lý với NPC.
		bonus_money = 0
		if chat != null:
			var eff := []
			if rivalry_gain != 0:
				eff.append({"rel": {"rivalry": clampi(rivalry_gain / 3, -8, 8)}})
			if not mental_delta.is_empty():
				var scaled := {}
				for k in mental_delta:
					scaled[k] = clampi(int(mental_delta[k]) / 2, -8, 8)
				eff.append({"mental": scaled})
			if not eff.is_empty():
				chat.apply_effects(eff, opponent_id)

func load_saved_recap() -> Dictionary:
	if bout_id != "" and career != null and career.state.seen.has("media:" + bout_id):
		var saved = career.state.seen["media:" + bout_id]
		if saved is Dictionary:
			hype = int(saved.get("hype", hype))
			bonus_money = int(saved.get("bonus", 0))
			fame_gain = int(saved.get("fame", 0))
			headlines = saved.get("headlines", [])
			return saved
	return {}

func _add_mental_delta(d: Dictionary) -> void:
	for k in d:
		mental_delta[k] = int(mental_delta.get(k, 0)) + int(d[k])

static func _badge_str(dh: int, dr: int, df: int) -> String:
	var parts: Array[String] = []
	if dh != 0:
		parts.append("Hype %+d" % dh)
	if df != 0:
		parts.append("Danh tiếng %+d" % df)
	if dr != 0:
		parts.append("Đối đầu %+d" % dr)
	return " · ".join(parts)
