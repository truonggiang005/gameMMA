extends SceneTree
## Chạy: godot --headless -s res://tests/profile_test.gd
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
	var p := d.profile
	_check(p.age == 25 and p.nationality == "Chưa rõ" and p.height == 178.0 and p.reach == 180.0, "mặc định: cá nhân, thể chất")
	_check(p.current_weight == 70.0 and p.weight_class == FighterProfile.WeightClass.LIGHTWEIGHT, "mặc định: cân nặng, hạng cân")
	_check(p.fighting_style == FighterProfile.FightingStyle.MIXED_MARTIAL_ARTIST and p.wins == 0 and p.losses == 0 and p.draws == 0, "mặc định: phong cách, thành tích")
	var ids := {}
	for i in 1000:
		ids[FighterData.new().profile.fighter_id] = true
	_check(ids.size() == 1000, "1000 fighter_id không trùng")
	var old := p.fighter_id
	p.fighter_id = "  "
	_check(p.fighter_id == old, "từ chối fighter_id rỗng")
	p.age = 5
	p.height = 999.0
	p.reach = -1.0
	p.current_weight = NAN
	p.wins = -3
	p.nationality = ""
	p.weight_class = 99
	p.fighting_style = -1
	_check(p.age == 18 and p.height == 220.0 and p.reach == 140.0 and p.current_weight == 45.0, "kéo số sai về khoảng hợp lệ")
	_check(p.wins == 0 and p.nationality == "Chưa rõ", "thành tích không âm, quốc tịch không rỗng")
	_check(p.weight_class == FighterProfile.WeightClass.LIGHTWEIGHT and p.fighting_style == FighterProfile.FightingStyle.MIXED_MARTIAL_ARTIST, "từ chối hạng cân, phong cách lạ")
	d.fighter_name = "Nguyễn Văn A"
	d.fighter_name = ""
	_check(d.display_name == "Nguyễn Văn A" and d.fighter_name == d.display_name, "fighter_name và display_name là một")
	var m := FighterData.make("B", 55, 55, 55, 50, 55, 55)
	_check(m.profile != null and m.profile != d.profile and m.power == 55.0, "make() giữ nguyên, mỗi võ sĩ một hồ sơ riêng")
	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	var expected := {"Cân bằng": 5, "Đô vật": 3, "BJJ": 4, "Tay đấm": 0}
	for style in expected:
		scene.start_fight("Dễ", style)
		_check(scene.fight.blue.data.profile.fighting_style == expected[style], "khởi tạo đối thủ " + style)
	_check(scene.fight.red.data.display_name == "Bạn" and scene.fight.red.data.wrestling == 58.0, "khởi tạo người chơi như cũ")
	scene.free()
	quit(1 if failed else 0)
