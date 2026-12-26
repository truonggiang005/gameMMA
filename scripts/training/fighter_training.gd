class_name FighterTraining
extends Resource
## Tập luyện của một võ sĩ: kiểm tra điều kiện, thực hiện buổi tập, lịch sử, tiến độ.
## Chỉ số nằm trong FighterData, thể trạng trong FighterCondition, cân nặng trong FighterWeight:
## ở đây không lưu bản sao. Game chưa có lịch, nên "ngày" tăng mỗi khi võ sĩ nghỉ ngơi.

var day := 1.0
var history: Array[Dictionary] = []
## Đánh giá tổng thể ngay trước buổi tập đầu tiên (0 = chưa tập).
var start_overall := 0.0
## kg nước mất do tập, chưa được bù.
var water_debt := 0.0
## Loại hồi phục nhanh đã dùng trong ngày.
var quick_used: Array = []
var rng := RandomNumberGenerator.new()
var _owner: WeakRef

func _init(owner: FighterData = null) -> void:
	rng.randomize()
	if owner:
		_owner = weakref(owner)
		owner.body_condition.rested.connect(_on_rested)

func _data() -> FighterData:
	return _owner.get_ref()

# ---------- Điều kiện ----------

func sessions_today() -> int:
	return history.filter(func(h): return int(h.day) == int(day)).size()

## {"reason": lý do không được tập ("" = được), "notes": [lưu ý]}
func check(exercise_id: String, intensity: int, minutes: int) -> Dictionary:
	var e := TrainingConfig.exercise(exercise_id)
	if e.is_empty() or not intensity in TrainingConfig.Intensity.values() or not TrainingConfig.DURATIONS.has(minutes):
		return {"reason": "Buổi tập không hợp lệ.", "notes": []}
	var injury := injury_check(e, intensity)
	if injury.reason != "":
		return injury
	var c := _data().body_condition
	var reason := ""
	if sessions_today() >= TrainingConfig.MAX_SESSIONS_PER_DAY:
		reason = "Đã tập đủ %d buổi hôm nay. Hãy nghỉ ngơi để sang ngày mới." % TrainingConfig.MAX_SESSIONS_PER_DAY
	elif c.get_fatigue() >= TrainingConfig.MAX_FATIGUE_TO_TRAIN:
		reason = "Võ sĩ quá mệt mỏi, cần nghỉ ngơi."
	elif c.get_energy() < energy_cost(exercise_id, intensity, minutes):
		reason = "Không đủ năng lượng. Hãy giảm cường độ, thời lượng hoặc nghỉ ngơi."
	return {"reason": reason, "notes": injury.notes}

## Chấn thương trúng vùng chịu tải: nhẹ thì chỉ được tập Nhẹ, từ trung bình thì cấm.
## Chấn động não cấm mọi bài có vùng đầu. Chấn thương nặng ở bất kỳ đâu cấm cường độ Cao.
func injury_check(e: Dictionary, intensity: int) -> Dictionary:
	var notes := []
	for injury in _data().body_condition.get_active_injuries():
		var hit: bool = injury.affected_area in e.areas
		var concussed: bool = injury.injury_type == FighterInjury.Type.CONCUSSION
		if concussed and FighterInjury.Area.HEAD in e.areas:
			return {"reason": "Cấm tập: đang bị chấn động não (%s)." % injury.injury_name, "notes": []}
		if hit and injury.severity != FighterInjury.Severity.MINOR:
			return {"reason": "Cấm tập: bài này tác động vào vùng đang chấn thương (%s)." % injury.injury_name, "notes": []}
		if (hit or concussed) and intensity != TrainingConfig.Intensity.LIGHT:
			return {"reason": "Do %s, bài này chỉ được tập ở cường độ Nhẹ." % injury.injury_name, "notes": []}
		if injury.severity == FighterInjury.Severity.SEVERE and intensity == TrainingConfig.Intensity.HIGH:
			return {"reason": "Đang có chấn thương nặng (%s): không được tập cường độ Cao." % injury.injury_name, "notes": []}
		if hit:
			notes.append("Tập nhẹ, chú ý vùng chấn thương: %s." % injury.injury_name)
	return {"reason": "", "notes": notes}

# ---------- Công thức ----------

func energy_cost(exercise_id: String, intensity: int, minutes: int) -> float:
	return TrainingConfig.exercise(exercise_id).energy * TrainingConfig.INTENSITY[intensity][1] * TrainingConfig.DURATIONS[minutes][1]

func fatigue_gain(exercise_id: String, intensity: int, minutes: int) -> float:
	var stacking := 1.0 + _data().body_condition.get_fatigue() / TrainingConfig.FATIGUE_STACKING
	return TrainingConfig.exercise(exercise_id).fatigue * TrainingConfig.INTENSITY[intensity][2] * TrainingConfig.DURATIONS[minutes][1] * stacking

func weight_loss(exercise_id: String, intensity: int, minutes: int) -> float:
	var kg: float = TrainingConfig.exercise(exercise_id).sweat * TrainingConfig.INTENSITY[intensity][1] * TrainingConfig.DURATIONS[minutes][1]
	return minf(kg, _data().profile.current_weight - FighterProfile.MIN_WEIGHT_KG)

static func level_factor(value: float) -> float:
	return minf(TrainingConfig.MAX_LEVEL_FACTOR, pow(maxf(0.0, FighterData.MAX_STAT - value) / 50.0, TrainingConfig.LEVEL_EXPONENT))

func repeat_factor(exercise_id: String) -> float:
	var count := history.filter(func(h): return h.exercise == exercise_id and int(day) - int(h.day) < TrainingConfig.REPEAT_WINDOW).size()
	return 1.0 / (1.0 + TrainingConfig.REPEAT_PENALTY * count)

## Mức tăng trung bình (chưa tính ngẫu nhiên) {chỉ số: điểm}.
func expected_gain(exercise_id: String, intensity: int, minutes: int) -> Dictionary:
	var data := _data()
	var common: float = TrainingConfig.BASE_GAIN * TrainingConfig.GROWTH_RATE * TrainingConfig.INTENSITY[intensity][0] * TrainingConfig.DURATIONS[minutes][0] * TrainingConfig.READINESS[data.body_condition.get_fatigue_status()] * repeat_factor(exercise_id)
	var result := {}
	var weights: Dictionary = TrainingConfig.exercise(exercise_id).attributes
	for id in weights:
		var value := data.get_attribute(id)
		result[id] = minf(common * weights[id] * level_factor(value), FighterData.MAX_STAT - value)
	return result

# ---------- Buổi tập ----------

## Trả về {"ok": false, "reason"} hoặc {"ok": true, "entry", "warnings"}.
func perform(exercise_id: String, intensity: int, minutes: int) -> Dictionary:
	var status := check(exercise_id, intensity, minutes)
	if status.reason != "":
		return {"ok": false, "reason": status.reason}
	var data := _data()
	var c := data.body_condition
	var e := TrainingConfig.exercise(exercise_id)
	var energy := energy_cost(exercise_id, intensity, minutes)
	var fatigue := fatigue_gain(exercise_id, intensity, minutes)
	var kg := weight_loss(exercise_id, intensity, minutes)
	var planned := expected_gain(exercise_id, intensity, minutes)
	var second_hard := intensity == TrainingConfig.Intensity.HIGH and history.any(func(h): return int(h.day) == int(day) and int(h.intensity) == TrainingConfig.Intensity.HIGH)
	if history.is_empty():
		start_overall = FighterRatings.overall(data)

	var gains := {}
	for id in planned:
		var before := data.get_attribute(id)
		var spread := rng.randf_range(1.0 - TrainingConfig.RANDOM_SPREAD, 1.0 + TrainingConfig.RANDOM_SPREAD)
		var after := minf(FighterData.MAX_STAT, before + planned[id] * spread)
		if after > before:
			data.pin_dependents(id)
			data.set_attribute(id, after)
			gains[id] = data.get_attribute(id) - before

	var fatigue_before := c.get_fatigue()
	c.apply_exertion(energy, fatigue)
	var warnings := []
	if c.get_fatigue() >= TrainingConfig.OVERLOAD_FATIGUE or second_hard:
		c.add_strain(TrainingConfig.OVERLOAD_STRAIN)
		warnings.append("Tập quá nhiều: tốc độ hồi phục đang bị chậm lại.")
	if c.get_fatigue() >= TrainingConfig.OVERLOAD_FATIGUE or c.get_energy() <= TrainingConfig.OVERLOAD_ENERGY:
		warnings.append("CẢNH BÁO: võ sĩ đang quá tải, hãy nghỉ ngơi.")
	warnings.append_array(status.notes)

	var lost := 0.0
	if kg > 0.001:
		lost = -data.body_weight.change(-kg, "Tập luyện: %s" % e.name)
		water_debt += lost

	var entry := {
		"exercise": exercise_id, "name": e.name, "discipline": e.discipline,
		"intensity": intensity, "minutes": minutes, "day": int(day),
		"time": Time.get_datetime_string_from_system(false, true),
		"gains": gains, "energy": energy, "fatigue": c.get_fatigue() - fatigue_before, "weight": -lost,
	}
	history.append(entry)
	emit_changed()
	return {"ok": true, "entry": entry, "warnings": warnings}

# ---------- Nghỉ ngơi ----------

## Nghỉ một ngày bằng cơ chế sẵn có của FighterCondition.
func rest() -> void:
	_data().body_condition.rest(1.0)

func _on_rested(days: float) -> void:
	var previous := int(day)
	day += days
	if int(day) > previous:
		quick_used.clear()
	var back := minf(water_debt, TrainingConfig.WATER_PER_DAY * days)
	if back > 0.001:
		_data().body_weight.change(back, "Bù nước khi nghỉ ngơi")
		water_debt -= back
	emit_changed()

## Nút hồi phục nhanh: mỗi loại một lần mỗi ngày, tránh hồi vô hạn để tập tiếp.
func use_quick_recovery(kind: String) -> bool:
	if kind in quick_used:
		return false
	quick_used.append(kind)
	emit_changed()
	return true

# ---------- Tiến độ (tính từ lịch sử, không lưu riêng) ----------

func progress() -> Dictionary:
	var minutes := 0
	var by_discipline := {}
	var gains := {}
	for h in history:
		minutes += int(h.minutes)
		by_discipline[h.discipline] = by_discipline.get(h.discipline, 0) + 1
		for id in h.gains:
			gains[id] = gains.get(id, 0.0) + h.gains[id]
	var favorite := ""
	for d in by_discipline:
		if favorite == "" or by_discipline[d] > by_discipline[favorite]:
			favorite = d
	var now := FighterRatings.overall(_data())
	return {"sessions": history.size(), "minutes": minutes, "by_discipline": by_discipline, "favorite": favorite, "gains": gains, "overall": now, "overall_gain": now - start_overall if start_overall > 0.0 else 0.0}

# ---------- Lưu / tải ----------

func to_dict() -> Dictionary:
	return {"day": day, "history": history, "start_overall": start_overall, "water_debt": water_debt, "quick_used": quick_used}

func from_dict(d: Dictionary) -> void:
	day = maxf(1.0, float(d.get("day", 1.0)))
	start_overall = float(d.get("start_overall", 0.0))
	water_debt = maxf(0.0, float(d.get("water_debt", 0.0)))
	quick_used = d.get("quick_used", []).duplicate()
	history.clear()
	for h in d.get("history", []):
		if h is Dictionary and h.has_all(["exercise", "name", "discipline", "intensity", "minutes", "day", "time", "gains", "energy", "fatigue"]):
			var entry: Dictionary = h.duplicate(true)
			# JSON đọc mọi số thành float.
			for key in ["intensity", "minutes", "day"]:
				entry[key] = int(entry[key])
			history.append(entry)
	emit_changed()
