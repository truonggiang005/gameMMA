class_name FighterAnalysis
extends RefCounted
## Điểm mạnh / yếu, so với chính mặt bằng của võ sĩ đó. Chỉ đọc dữ liệu.

## Thuộc tính phải lệch khỏi trung bình ít nhất chừng này mới được tính.
const ATTRIBUTE_MARGIN := 5.0
const GROUP_MARGIN := 3.0
## Số mục lấy ra; các mục bằng điểm mục cuối cũng được lấy, nên có thể nhiều hơn.
const TOP_COUNT := 3

## Trả về id thuộc tính, mạnh nhất đứng đầu. Rỗng nếu không có gì nổi bật.
static func strengths(data: FighterData) -> Array:
	return _pick(_attribute_values(data), 1.0)

## Trả về id thuộc tính, yếu nhất đứng đầu.
static func weaknesses(data: FighterData) -> Array:
	return _pick(_attribute_values(data), -1.0)

static func strong_groups(data: FighterData) -> Array:
	return _outliers(_group_values(data), 1.0, GROUP_MARGIN)

static func weak_groups(data: FighterData) -> Array:
	return _outliers(_group_values(data), -1.0, GROUP_MARGIN)

static func _attribute_values(data: FighterData) -> Dictionary:
	var values := {}
	for id in FighterData.attribute_ids():
		values[id] = data.get_attribute(id)
	return values

static func _group_values(data: FighterData) -> Dictionary:
	var values := {}
	for group in FighterRatings.GROUP_WEIGHTS:
		values[group] = FighterRatings.group_rating(data, group)
	return values

## direction: 1 = cao hơn trung bình, -1 = thấp hơn.
## Sắp theo độ lệch; bằng nhau thì giữ thứ tự khai báo để kết quả luôn ổn định.
static func _outliers(values: Dictionary, direction: float, margin: float) -> Array:
	var mean := 0.0
	for v in values.values():
		mean += v / values.size()
	var keys := values.keys()
	var found := keys.filter(func(k): return (values[k] - mean) * direction >= margin)
	found.sort_custom(func(a, b):
		if values[a] == values[b]:
			return keys.find(a) < keys.find(b)
		return (values[a] - values[b]) * direction > 0.0)
	return found

static func _pick(values: Dictionary, direction: float) -> Array:
	var found := _outliers(values, direction, ATTRIBUTE_MARGIN)
	if found.size() <= TOP_COUNT:
		return found
	var cutoff: float = values[found[TOP_COUNT - 1]]
	return found.filter(func(k): return (values[k] - cutoff) * direction >= 0.0)
