class_name SimFighter
extends RefCounted
## Chỉ số MÔ PHỎNG cho võ sĩ trong danh bạ, dùng riêng cho gameplay. Không phải dữ liệu ngoài đời thực.
## Suy ra cố định từ mã võ sĩ và thành tích nên không cần lưu.

const STYLE_NAMES := ["Cân bằng", "Đô vật", "BJJ", "Tay đấm"]

static func style(f: Dictionary) -> String:
	return STYLE_NAMES[absi(str(f.id).hash()) % STYLE_NAMES.size()]

## [power, speed, wrestling, bjj, mức ưa vật] - bảng phong cách sẵn có của đối thủ.
static func style_spec(style_name: String) -> Array:
	return load("res://scripts/systems/main.gd").STYLES[style_name]

static func make(f: Dictionary) -> FighterData:
	var rng := RandomNumberGenerator.new()
	rng.seed = str(f.id).hash()
	var spec := style_spec(style(f))
	var bonus := clampf((f.wins - f.losses) * 0.8, -5.0, 8.0)
	if f.status == "champion":
		bonus += 4.0
	elif f.rank > 0 and f.rank <= 3:
		bonus += 2.0
	var roll := func(base: float) -> float: return clampf(base + bonus + rng.randi_range(-4, 4), 35.0, 80.0)
	var data := FighterData.make(f.name, roll.call(spec[0]), roll.call(spec[1]), roll.call(50.0), roll.call(50.0), roll.call(52.0), roll.call(55.0))
	data.wrestling = roll.call(spec[2])
	data.bjj = roll.call(spec[3])
	return data
