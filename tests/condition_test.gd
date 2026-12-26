extends SceneTree
## Chạy: godot --headless -s res://tests/condition_test.gd
## Vài cảnh báo (WARNING) là chủ ý: test cố tình nhập dữ liệu sai.

const S := FighterCondition.Status

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _eq(a: float, b: float) -> bool:
	return absf(a - b) < 0.001

func _with_recovery(value: float) -> FighterData:
	var d := FighterData.new()
	d.set_attribute("recovery", value)
	return d

func _run() -> void:
	var d := FighterData.new()
	var c := d.body_condition
	_check(c.get_energy() == 100.0 and c.get_fatigue() == 0.0 and c.get_injuries().is_empty(), "mặc định")
	_check(c.get_condition_status() == S.EXCELLENT and c.get_physical_condition() == 100.0, "mặc định: Excellent, 100")
	_check(FighterData.new().body_condition != c, "mỗi võ sĩ một thể trạng riêng")

	c.set_energy(500)
	c.set_fatigue(-5)
	_check(c.get_energy() == 100.0 and c.get_fatigue() == 0.0, "giới hạn trên / dưới")
	c.set_energy(-1)
	c.set_fatigue(500)
	_check(c.get_energy() == 0.0 and c.get_fatigue() == 100.0 and c.get_physical_condition() == 0.0, "giới hạn dưới / trên")
	c.set_energy(NAN)
	c.apply_exertion(-50, 0)
	c.rest(-1)
	c.rest(INF)
	_check(c.get_energy() == 0.0 and c.get_fatigue() == 100.0, "từ chối NaN, số âm, vô hạn")

	c.set_energy(50)
	c.set_fatigue(40)
	_check(_eq(c.get_physical_condition(), 54.0), "công thức Physical Condition")

	var cases := [[85, 15, S.EXCELLENT], [84, 15, S.GOOD], [70, 30, S.GOOD], [69, 30, S.NORMAL], [100, 31, S.NORMAL], [40, 0, S.TIRED], [100, 60, S.TIRED], [20, 0, S.EXHAUSTED], [100, 80, S.EXHAUSTED]]
	var all_ok := true
	for k in cases:
		c.set_energy(k[0])
		c.set_fatigue(k[1])
		all_ok = all_ok and c.get_condition_status() == k[2]
	_check(all_ok, "ngưỡng Condition Status")

	c.set_energy(100)
	c.set_fatigue(0)
	c.apply_exertion(60, 50)
	_check(c.get_energy() == 40.0 and c.get_fatigue() == 50.0, "hoạt động làm giảm Energy, tăng Fatigue")
	c.rest()
	_check(c.get_energy() == 80.0 and c.get_fatigue() == 30.0, "nghỉ 1 ngày: Energy tăng, Fatigue giảm")

	var results := []
	for value in [1.0, 50.0, 100.0]:
		var f := _with_recovery(value)
		f.body_condition.apply_exertion(100, 100)
		var hurt := f.body_condition.add_injury("Bầm sườn", FighterInjury.Type.BRUISE, FighterInjury.Severity.MINOR, FighterInjury.Area.RIB, 10)
		f.body_condition.rest()
		results.append([f.body_condition.get_energy(), f.body_condition.get_fatigue(), hurt.remaining_recovery_time])
	_check(results[0][0] < results[1][0] and results[1][0] < results[2][0] and results[0][1] > results[1][1] and results[1][1] > results[2][1] and results[0][2] > results[1][2] and results[1][2] > results[2][2], "Recovery càng cao hồi càng nhanh")
	var old := FighterData.make("Cũ", 55, 55, 55, 50, 80, 55)
	_check(old.body_condition.get_recovery() == 80.0, "dữ liệu cũ: recovery đi theo cardio")

	var f := FighterData.new()
	var body := f.body_condition
	var a := body.add_injury("Rách mí", FighterInjury.Type.CUT, FighterInjury.Severity.MINOR, FighterInjury.Area.FACE)
	var b := body.add_injury("Lật cổ chân", FighterInjury.Type.SPRAIN, FighterInjury.Severity.MODERATE, FighterInjury.Area.FOOT)
	_check(a.injury_id != b.injury_id and body.get_active_injuries().size() == 2 and a.remaining_recovery_time == 7.0 and b.remaining_recovery_time == 21.0, "nhiều chấn thương, thời gian riêng")
	_check(body.get_condition_status() == S.INJURED and _eq(body.get_physical_condition(), 83.0), "Injured và trừ điểm")
	body.set_energy(10)
	_check(body.get_condition_status() == S.INJURED and body.get_fatigue_status() == S.EXHAUSTED, "Injured ưu tiên hơn mệt mỏi")
	body.set_energy(100)
	body.update_injury_recovery(3.5)
	_check(_eq(a.recovery_progress, 50.0) and not a.is_recovered and b.remaining_recovery_time == 17.5, "hồi phục theo tiến trình")
	body.update_injury_recovery(3.5)
	_check(a.is_recovered and body.get_active_injuries() == [b] and body.get_injuries().size() == 2 and _eq(body.get_physical_condition(), 88.0), "đã khỏi thì hết ảnh hưởng")
	body.update_injury_recovery(1000)
	_check(body.get_condition_status() == S.EXCELLENT and b.remaining_recovery_time == 0.0 and b.recovery_progress == 100.0, "khỏi hết")
	_check(body.remove_injury(a.injury_id) and not body.remove_injury(a.injury_id) and body.get_injuries().size() == 1, "xóa chấn thương")
	_check(body.add_injury("", 0, 0, 0) == null and body.add_injury("x", 99, 0, 0) == null and body.add_injury("x", 0, 9, 0) == null and body.add_injury("x", 0, 0, 99) == null and body.add_injury("x", 0, 0, 0, 0.0) == null and body.get_injuries().size() == 1, "từ chối chấn thương sai")
	for i in 3:
		body.add_injury("Gãy tay", FighterInjury.Type.FRACTURE, FighterInjury.Severity.SEVERE, FighterInjury.Area.ARM)
	_check(_eq(body.get_physical_condition(), 50.0), "tổng điểm trừ tối đa 50")

	# Combat Engine phải cho cùng kết quả dù thể trạng rất tệ.
	var damage := []
	for bad in [false, true]:
		var x := _fighter()
		var y := _fighter()
		if bad:
			for fighter in [x, y]:
				fighter.data.body_condition.apply_exertion(100, 100)
				fighter.data.body_condition.add_injury("Gãy tay", FighterInjury.Type.FRACTURE, FighterInjury.Severity.SEVERE, FighterInjury.Area.ARM)
		var fm := FightManager.new(x, y)
		x.position = Vector3(0, 0, 0.5)
		y.position = Vector3(0, 0, -0.5)
		x.attack("cross")
		for i in 90:
			fm.tick(1.0 / 60.0)
		damage.append([x.total_damage, x.stamina, y.head_hp])
		x.free()
		y.free()
	_check(damage[0][0] > 0.0 and damage[0] == damage[1], "thể trạng không ảnh hưởng Combat Engine")

	var lone := FighterData.new()
	var ref: WeakRef = weakref(lone)
	lone = null
	_check(ref.get_ref() == null, "không rò rỉ do vòng tham chiếu")
	quit(1 if failed else 0)

func _fighter() -> Fighter:
	var f := Fighter.new()
	root.add_child(f)
	f.setup(FighterData.make("T", 55, 55, 55, 50, 55, 55), Color.RED)
	return f
