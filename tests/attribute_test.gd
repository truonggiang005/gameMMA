extends SceneTree
## Chạy: godot --headless -s res://tests/attribute_test.gd
## Vài cảnh báo (WARNING) là chủ ý: test cố tình nhập dữ liệu sai.

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _run() -> void:
	var d := FighterData.new()
	var ids := FighterData.attribute_ids()
	var unique := {}
	for id in ids:
		unique[id] = true
	_check(ids.size() == 31 and unique.size() == 31, "đủ 31 thuộc tính, không trùng id")
	_check(ids.all(func(id): return d.get_attribute(id) == 50.0), "mặc định 50")
	_check(d.get_attribute_group("mental").size() == 6, "đọc theo nhóm")

	var old := FighterData.make("Cũ", 60, 62, 64, 50, 66, 68)
	old.wrestling = 72
	old.bjj = 75
	_check(old.get_attribute("punch_power") == 60.0 and old.get_attribute("kick_speed") == 62.0 and old.get_attribute("takedown") == 72.0 and old.get_attribute("submission_defense") == 75.0 and old.get_attribute("recovery") == 66.0, "dữ liệu cũ: thuộc tính tách nhỏ đi theo chỉ số gốc")

	old.set_attribute("submission", 80)
	_check(old.bjj == 80.0, "submission và bjj là một")
	old.set_attribute("punch_power", 90)
	_check(old.get_attribute("punch_power") == 90.0 and old.power == 60.0 and old.get_attribute("kick_power") == 60.0, "đặt riêng không đổi chỉ số engine")

	d.set_attributes({"timing": 0, "focus": 500, "chin": -5, "strength": NAN})
	_check(d.get_attribute("timing") == 1.0 and d.get_attribute("focus") == 100.0 and d.chin == 1.0 and d.get_attribute("strength") == 50.0, "giới hạn 1-100")
	d.power = 1000.0
	_check(d.power == 100.0, "biến cũ cũng bị giới hạn")
	_check(not d.set_attribute("khong_co", 10) and not d.set_attribute("focus", "cao") and d.get_attribute("focus") == 100.0, "từ chối id và kiểu sai")

	var other := FighterData.new()
	_check(other.get_attribute("focus") == 50.0, "mỗi võ sĩ một bộ dữ liệu riêng")
	quit(1 if failed else 0)
