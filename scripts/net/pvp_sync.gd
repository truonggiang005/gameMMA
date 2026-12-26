class_name PvPSync
extends RefCounted
## Đóng gói / giải gói dữ liệu trận đấu PvP LAN giữa 2 máy (chỉ JSON thuần, an toàn tuyệt đối).
## Host (Góc đỏ) là máy chủ quyết định sát thương, va chạm và kết quả.
## Client (Góc xanh) nhận snapshot và trình diễn qua CombatAnimator sẵn có.

const BASE_STATS := ["power", "speed", "accuracy", "defense", "cardio", "chin", "wrestling", "bjj"]

static func fighter_to_dict(data: FighterData, look := "a") -> Dictionary:
	var stats := {}
	for k in BASE_STATS:
		stats[k] = roundf(float(data.get(k)) * 10.0) / 10.0
	return {
		"name": data.display_name,
		"stats": stats,
		"look": look,
	}

static func fighter_from_dict(info: Dictionary, force_70 := false) -> FighterData:
	var d := FighterData.new()
	d.display_name = str(info.get("name", "Võ sĩ"))
	var stats: Dictionary = info.get("stats", {})
	for k in BASE_STATS:
		d.set(k, 70.0 if force_70 else clampf(float(stats.get(k, 70.0)), 1.0, 100.0))
	return d

static func move_id_of(f: Fighter) -> String:
	if f == null or f.move == null:
		return ""
	for id in f.moves:
		if f.moves[id] == f.move or f.moves[id].title == f.move.title:
			return str(id)
	return ""

static func _r(v: float, p := 100.0) -> float:
	return roundf(v * p) / p

static func _snap_fighter(f: Fighter) -> Dictionary:
	return {
		"p": [_r(f.position.x), _r(f.position.y), _r(f.position.z)],
		"y": _r(f.rotation.y, 1000.0),
		"s": int(f.state),
		"st": _r(f.state_time, 1000.0),
		"mv": move_id_of(f),
		"hh": f.has_hit,
		"bl": f.blocking,
		"wb": f.want_block,
		"ds": _r(f.dodge_side),
		"mi": [_r(f.move_input.x), _r(f.move_input.y)],
		"run": f.running,
		"hd": _r(f.head_hp, 10.0),
		"bd": _r(f.body_hp, 10.0),
		"lg": _r(f.leg_hp, 10.0),
		"sp": _r(f.stamina, 10.0),
		"sn": _r(f.stun, 10.0),
		"kd": f.knockdowns_round,
		"tl": f.total_landed,
		"tt": f.total_thrown,
		"td": _r(f.total_damage, 10.0),
	}

static func capture(fm: FightManager) -> Dictionary:
	var g := fm.grapple
	var act := {}
	if not g.action.is_empty():
		act = {
			"k": str(g.action.kind),
			"ar": g.action.actor == fm.red,
			"t": _r(float(g.action.t), 1000.0),
			"lk": bool(g.action.locked),
		}
	return {
		"ph": int(fm.phase),
		"rn": fm.round_number,
		"mr": fm.max_rounds,
		"tl": _r(fm.time_left, 100.0),
		"sc": [fm.score[0], fm.score[1]],
		"tm": _r(fm._timer, 100.0),
		"r": _snap_fighter(fm.red),
		"b": _snap_fighter(fm.blue),
		"g": {
			"m": int(g.mode),
			"p": int(g.pos),
			"tr": g.top == fm.red,
			"gg": _r(g.gauge, 10.0),
			"st": _r(g.sub_time, 100.0),
			"sn": g.sub_name,
			"an": [_r(g.anchor.x), _r(g.anchor.y), _r(g.anchor.z)],
			"yw": _r(g.yaw, 1000.0),
			"a": act,
		},
	}

static func _apply_fighter(f: Fighter, d: Dictionary) -> void:
	var p_arr: Array = d.get("p", [0.0, 0.0, 0.0])
	var target_pos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
	# Khớp ngay khi dịch chuyển xa (đầu hiệp / knockdown / takedown), nội suy khi lệch nhỏ.
	if f.position.distance_to(target_pos) > 0.65:
		f.position = target_pos
	else:
		f.position = f.position.lerp(target_pos, 0.65)
	f.rotation.y = lerp_angle(f.rotation.y, float(d.get("y", 0.0)), 0.75)
	f.state = int(d.get("s", 0)) as Fighter.State
	f.state_time = float(d.get("st", 0.0))
	var mv := str(d.get("mv", ""))
	if mv != "" and f.moves.has(mv):
		f.move = f.moves[mv]
	elif f.state != Fighter.State.ATTACK:
		f.move = null
	f.has_hit = bool(d.get("hh", false))
	f.blocking = bool(d.get("bl", false))
	f.want_block = bool(d.get("wb", false))
	f.dodge_side = float(d.get("ds", 0.0))
	var mi: Array = d.get("mi", [0.0, 0.0])
	f.move_input = Vector2(float(mi[0]), float(mi[1]))
	f.running = bool(d.get("run", false))
	f.head_hp = float(d.get("hd", 100.0))
	f.body_hp = float(d.get("bd", 100.0))
	f.leg_hp = float(d.get("lg", 100.0))
	f.stamina = float(d.get("sp", 100.0))
	f.stun = float(d.get("sn", 0.0))
	f.knockdowns_round = int(d.get("kd", 0))
	f.total_landed = int(d.get("tl", 0))
	f.total_thrown = int(d.get("tt", 0))
	f.total_damage = float(d.get("td", 0.0))

static func apply_snapshot(fm: FightManager, snap: Dictionary) -> void:
	if fm == null or snap.is_empty():
		return
	fm.phase = int(snap.get("ph", 0)) as FightManager.Phase
	fm.round_number = int(snap.get("rn", 1))
	fm.max_rounds = int(snap.get("mr", FightManager.ROUNDS))
	fm.time_left = float(snap.get("tl", FightManager.ROUND_TIME))
	var sc: Array = snap.get("sc", [0, 0])
	fm.score = [int(sc[0]), int(sc[1])]
	fm._timer = float(snap.get("tm", 0.0))
	_apply_fighter(fm.red, snap.get("r", {}))
	_apply_fighter(fm.blue, snap.get("b", {}))

	var g := fm.grapple
	var gd: Dictionary = snap.get("g", {})
	var old_mode := g.mode
	var old_pos := g.pos
	g.mode = int(gd.get("m", 0)) as Grappling.Mode
	g.pos = int(gd.get("p", 0)) as Grappling.Pos
	var top_red := bool(gd.get("tr", true))
	g.top = fm.red if top_red else fm.blue
	g.bottom = fm.blue if top_red else fm.red
	g.gauge = float(gd.get("gg", 0.0))
	g.sub_time = float(gd.get("st", 0.0))
	g.sub_name = str(gd.get("sn", ""))
	var an: Array = gd.get("an", [0.0, 0.0, 0.0])
	g.anchor = Vector3(float(an[0]), float(an[1]), float(an[2]))
	g.yaw = float(gd.get("yw", 0.0))
	var ad: Dictionary = gd.get("a", {})
	if ad.is_empty():
		g.action = {}
	else:
		g.action = {
			"kind": str(ad.get("k", "")),
			"actor": fm.red if bool(ad.get("ar", true)) else fm.blue,
			"t": float(ad.get("t", 0.0)),
			"locked": bool(ad.get("lk", false)),
		}
	if old_mode != g.mode or old_pos != g.pos:
		if g.mode != Grappling.Mode.NONE:
			g._apply_poses()
		else:
			fm.red.pose = {}
			fm.blue.pose = {}
