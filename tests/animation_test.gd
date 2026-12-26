extends SceneTree
## Chạy: godot --headless -s res://tests/animation_test.gd
## Cho AI đấu với lớp hoạt ảnh bật, đo: giá trị lỗi, giật khung, trượt chân, xuyên đầu,
## và xác nhận hoạt ảnh không làm đổi kết quả trận.

const STEP := 1.0 / 60.0
var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _fight(seed_v: int, with_anim: bool, stats: Dictionary) -> String:
	var fs: Array[Fighter] = []
	for i in 2:
		var f := Fighter.new()
		f.visuals = false
		root.add_child(f)
		f.setup(FighterData.make("F%d" % i, 55, 55, 55, 50, 55, 55), Color.RED)
		fs.append(f)
	var fm := FightManager.new(fs[0], fs[1])
	var ais := []
	for i in 2:
		var ai := OpponentAI.new(fs[i], "Thường", seed_v + i * 7919 + 1)
		ai.fm = fm
		ai.grapple_pref = [0.45, 0.25][i]
		ais.append(ai)
	var done := []
	fm.finished.connect(func(w, m): done.append([w, m]))
	var anim: CombatAnimator = null
	if with_anim:
		anim = CombatAnimator.new()
		root.add_child(anim)
		anim.bind(fm)
	var prev := {}
	var steps := 0
	var tail := 180   # chạy thêm sau khi trận dừng để diễn tap out / KO
	while tail > 0 and steps < 30000:
		if fm.phase == FightManager.Phase.FIGHT:
			for ai in ais:
				ai.tick(STEP)
		if done.is_empty() or anim:
			if done.is_empty():
				fm.tick(STEP)
			elif anim == null:
				break
		if anim:
			var before := Time.get_ticks_usec()
			anim.advance(STEP)
			stats.usec += Time.get_ticks_usec() - before
			stats.frames += 1
			_measure(anim, fm, fs, prev, stats)
		if not done.is_empty():
			tail -= 1
			if not anim:
				break
		steps += 1
	var out := "-"
	if not done.is_empty():
		var w: Fighter = done[0][0]
		out = "%s %s %.4f/%.4f %d/%d %s %s" % ["-" if w == null else w.data.display_name, done[0][1], fs[0].total_damage, fs[1].total_damage, fs[0].total_landed, fs[1].total_landed, fs[0].position, fs[1].position]
	if anim:
		anim.free()
	for f in fs:
		f.free()
	return out

func _measure(anim: CombatAnimator, fm: FightManager, fs: Array[Fighter], prev: Dictionary, stats: Dictionary) -> void:
	for f in fs:
		var a = anim.actors[f]
		var p: Dictionary = a.out
		for k in RigPose.POINTS:
			if not (p[k] as Vector3).is_finite():
				stats.bad += 1
		var kind: String = anim._info.get("kind", "stand")
		var calm: bool = fm.phase == FightManager.Phase.FIGHT and kind == "stand" and f.state == Fighter.State.IDLE and a.trans.is_empty() and a.down_t < 0.0 and anim._flash.is_empty()
		if prev.has(f):
			var last: Dictionary = prev[f]
			# Giật: thân người nhảy quá 25 cm trong một khung hình (không tính lúc engine đặt lại vị trí).
			if fm.phase == FightManager.Phase.FIGHT and last.phase == FightManager.Phase.FIGHT:
				var jump: float = (p.hip as Vector3).distance_to(last.hip)
				stats.max_jump = maxf(stats.max_jump, jump)
				if jump > 0.25:
					stats.pops += 1
			# Trượt chân: bàn chân đang chạm sàn ở cả hai khung mà vẫn dịch ngang.
			if calm and last.calm:
				for k in ["lfoot", "rfoot"]:
					var now: Vector3 = p[k]
					var was: Vector3 = last[k]
					if now.y < 0.0801 and was.y < 0.0801:
						stats.planted += 1
						if Vector2(now.x - was.x, now.z - was.z).length() > 0.008:
							stats.slid += 1
		if kind == "stand" and a.down_t < 0.0:
			var foe: Dictionary = anim.actors[f.opponent].out
			var skull: Vector3 = (foe.head as Vector3) + ((foe.head as Vector3) - (foe.hip as Vector3)).normalized() * 0.06
			for k in ["lhand", "rhand", "lfoot", "rfoot"]:
				stats.limbs += 1
				if (p[k] as Vector3).distance_to(skull) < 0.09:
					stats.inside += 1
		prev[f] = {"hip": p.hip, "lfoot": p.lfoot, "rfoot": p.rfoot, "calm": calm, "phase": fm.phase}
	stats.kinds[anim._info.get("kind", "stand")] = true

func _run() -> void:
	var stats := {"usec": 0, "frames": 0, "bad": 0, "pops": 0, "max_jump": 0.0, "planted": 0, "slid": 0, "limbs": 0, "inside": 0, "kinds": {}}
	var same := 0
	var total := 12
	var methods := {}
	for s in total:
		var plain := _fight(s * 311 + 5, false, stats)
		var shown := _fight(s * 311 + 5, true, stats)
		if plain == shown:
			same += 1
		else:
			print("     khác nhau ở seed ", s, "\n     ", plain, "\n     ", shown)
		methods[shown.get_slice(" ", 1)] = methods.get(shown.get_slice(" ", 1), 0) + 1
	print("Cách kết thúc: ", methods, "  cảnh đã qua: ", stats.kinds.keys())
	print("Khung: %d, trung bình %.3f ms/khung cho cả hai võ sĩ" % [stats.frames, stats.usec / 1000.0 / stats.frames])
	print("Bước nhảy thân lớn nhất %.3f m, số lần > 0.25 m: %d" % [stats.max_jump, stats.pops])
	print("Chân chạm sàn: %d mẫu, trượt %d (%.3f%%)" % [stats.planted, stats.slid, 100.0 * stats.slid / maxi(1, stats.planted)])
	print("Tay/chân lọt vào đầu đối thủ: %d / %d (%.4f%%)" % [stats.inside, stats.limbs, 100.0 * stats.inside / maxi(1, stats.limbs)])
	_check(same == total, "hoạt ảnh không đổi kết quả trận (%d/%d trận giống hệt)" % [same, total])
	_check(stats.bad == 0, "không có toạ độ lỗi (NaN/inf)")
	_check(stats.pops == 0, "không có khung hình nào thân người nhảy quá 25 cm")
	_check(float(stats.slid) / maxi(1, stats.planted) < 0.005, "chân trụ không trượt (< 0,5%)")
	_check(float(stats.inside) / maxi(1, stats.limbs) < 0.001, "tay chân không lọt vào đầu khi đánh đứng")
	_check(stats.usec / 1000.0 / stats.frames < 2.0, "chi phí hoạt ảnh dưới 2 ms/khung")
	quit(1 if failed else 0)
