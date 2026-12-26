extends SceneTree
## Chạy: godot --headless -s res://tests/rating_test.gd

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _eq(a: float, b: float) -> bool:
	return absf(a - b) < 0.001

func _all(value: float) -> FighterData:
	var d := FighterData.new()
	for id in FighterData.attribute_ids():
		d.set_attribute(id, value)
	return d

func _ratings(d: FighterData) -> Array:
	var r := [FighterRatings.striking(d), FighterRatings.grappling(d), FighterRatings.physical(d), FighterRatings.mental(d), FighterRatings.overall(d)]
	for style in FighterProfile.FightingStyle.values():
		r.append(FighterRatings.style_rating(d, style))
	return r

func _run() -> void:
	var ids := FighterData.attribute_ids()
	var tables := FighterRatings.GROUP_WEIGHTS.values() + FighterRatings.STYLE_WEIGHTS.values() + [FighterRatings.OVERALL_WEIGHTS]
	_check(tables.all(func(t): return t.values().reduce(func(a, b): return a + b) == 100), "mọi bảng trọng số có tổng 100")
	var grouped := true
	for group in FighterData.ATTRIBUTE_GROUPS:
		var expected: Array = FighterData.ATTRIBUTE_GROUPS[group].duplicate()
		var actual: Array = FighterRatings.GROUP_WEIGHTS[group].keys()
		expected.sort()
		actual.sort()
		grouped = grouped and expected == actual
	_check(grouped, "trọng số nhóm khớp đúng danh sách thuộc tính")
	_check(FighterRatings.STYLE_WEIGHTS.values().all(func(t): return t.keys().all(func(k): return k in ids)), "trọng số phong cách không có id lạ")

	for value in [1.0, 50.0, 100.0]:
		var d := _all(value)
		_check(ids.all(func(id): return d.get_attribute(id) == value) and _ratings(d).all(func(r): return _eq(r, value)), "tất cả = %d thì mọi Rating = %d" % [value, value])
		_check(FighterAnalysis.strengths(d).is_empty() and FighterAnalysis.weaknesses(d).is_empty() and FighterAnalysis.strong_groups(d).is_empty() and FighterAnalysis.weak_groups(d).is_empty(), "bằng nhau (%d): không có mạnh / yếu" % value)

	# Tính tay: 50 + nửa trọng số được nâng. recovery chưa đặt riêng nên đi theo cardio.
	var d := FighterData.new()
	d.set_attributes({"punch_power": 100, "takedown": 100, "cardio": 100, "fight_iq": 100})
	_check(_eq(FighterRatings.striking(d), 56.5) and _eq(FighterRatings.grappling(d), 57.5) and _eq(FighterRatings.physical(d), 63.0) and _eq(FighterRatings.mental(d), 61.0), "Rating từng nhóm")
	_check(_eq(FighterRatings.overall(d), 0.30 * 56.5 + 0.30 * 57.5 + 0.25 * 63.0 + 0.15 * 61.0), "Overall")
	var expected := {
		FighterProfile.FightingStyle.BOXER: 58.5,
		FighterProfile.FightingStyle.MUAY_THAI: 59.5,
		FighterProfile.FightingStyle.KICKBOXER: 60.0,
		FighterProfile.FightingStyle.WRESTLER: 64.0,
		FighterProfile.FightingStyle.BJJ: 55.0,
		FighterProfile.FightingStyle.MIXED_MARTIAL_ARTIST: 56.75,
	}
	for style in expected:
		_check(_eq(FighterRatings.style_rating(d, style), expected[style]), "phong cách %s = %.2f" % [FighterProfile.FightingStyle.keys()[style], expected[style]])

	var one := FighterData.new()
	one.set_attribute("chin", 100)
	_check(_eq(FighterRatings.physical(one), 56.5) and FighterRatings.overall(one) < 52.0, "một chỉ số không chi phối")
	_check(FighterAnalysis.strengths(one) == ["chin"] and FighterAnalysis.weaknesses(one).is_empty(), "một điểm mạnh duy nhất")

	var mixed := FighterData.new()
	mixed.set_attributes({"timing": 90, "focus": 90, "agility": 80, "balance": 80, "strength": 80, "clinch": 10})
	_check(FighterAnalysis.strengths(mixed) == ["timing", "focus", "strength", "agility", "balance"], "đồng hạng được lấy đủ")
	_check(FighterAnalysis.weaknesses(mixed) == ["clinch"], "điểm yếu")
	_check(FighterAnalysis.strengths(mixed) == FighterAnalysis.strengths(mixed), "kết quả ổn định")
	_check("physical" in FighterAnalysis.strong_groups(mixed) and "grappling" in FighterAnalysis.weak_groups(mixed), "nhóm nổi bật / hạn chế")

	var old := FighterData.make("Cũ", 70, 60, 60, 80, 60, 60)
	_check(old.get_attribute("defense") == 80.0, "defense đọc từ biến cũ")
	old.set_attribute("defense", 30)
	_check(old.defense == 30.0, "defense chỉ có một ô dữ liệu")
	var keys := ["power", "speed", "accuracy", "defense", "cardio", "chin", "wrestling", "bjj"]
	var before := keys.map(func(k): return old.get(k))
	_ratings(old)
	FighterAnalysis.strengths(old)
	FighterAnalysis.weaknesses(old)
	_check(keys.map(func(k): return old.get(k)) == before, "tính Rating không đổi chỉ số engine")
	_check(FighterRatings.style_rating(old, 99) == 1.0 and FighterRatings.group_rating(old, "x") == 1.0, "đầu vào sai không làm hỏng")
	quit(1 if failed else 0)
