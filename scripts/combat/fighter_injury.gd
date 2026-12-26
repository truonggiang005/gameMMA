class_name FighterInjury
extends Resource
## Một chấn thương. Thời gian tính bằng ngày (của một người có Recovery = 50).

enum Type { BRUISE, CUT, SPRAIN, STRAIN, FRACTURE, CONCUSSION, OTHER }
enum Severity { MINOR, MODERATE, SEVERE }
enum Area { HEAD, FACE, NECK, SHOULDER, ARM, HAND, RIB, BACK, KNEE, LEG, FOOT }

const DEFAULT_DAYS := {Severity.MINOR: 7.0, Severity.MODERATE: 21.0, Severity.SEVERE: 60.0}

var injury_id := ""
var injury_name := ""
var injury_type := Type.OTHER
var severity := Severity.MINOR
var affected_area := Area.HEAD
var total_recovery_time := 7.0
var remaining_recovery_time := 7.0:
	set(value):
		remaining_recovery_time = clampf(value, 0.0, total_recovery_time)
## 0-100, suy ra từ thời gian còn lại nên không bao giờ lệch.
var recovery_progress: float:
	get:
		return 100.0 * (1.0 - remaining_recovery_time / total_recovery_time)
var is_recovered: bool:
	get:
		return remaining_recovery_time <= 0.0

## Trả về null nếu dữ liệu không hợp lệ. days < 0: dùng thời gian mặc định theo mức độ.
static func make(p_name: String, p_type: int, p_severity: int, p_area: int, days := -1.0) -> FighterInjury:
	if p_name.strip_edges().is_empty() or not p_type in Type.values() or not p_severity in Severity.values() or not p_area in Area.values() or is_nan(days) or is_inf(days) or days == 0.0:
		push_warning("Dữ liệu chấn thương không hợp lệ: '%s'" % p_name)
		return null
	var injury := FighterInjury.new()
	injury.injury_id = "INJ-" + Crypto.new().generate_random_bytes(8).hex_encode()
	injury.injury_name = p_name.strip_edges()
	injury.injury_type = p_type as Type
	injury.severity = p_severity as Severity
	injury.affected_area = p_area as Area
	injury.total_recovery_time = days if days > 0.0 else DEFAULT_DAYS[p_severity]
	injury.remaining_recovery_time = injury.total_recovery_time
	return injury

func to_dict() -> Dictionary:
	return {"id": injury_id, "name": injury_name, "type": injury_type, "severity": severity, "area": affected_area, "total": total_recovery_time, "remaining": remaining_recovery_time}

static func from_dict(d: Dictionary) -> FighterInjury:
	var injury := make(str(d.get("name", "")), int(d.get("type", -1)), int(d.get("severity", -1)), int(d.get("area", -1)), float(d.get("total", -1.0)))
	if injury:
		injury.injury_id = str(d.get("id", injury.injury_id))
		injury.remaining_recovery_time = float(d.get("remaining", injury.total_recovery_time))
	return injury
