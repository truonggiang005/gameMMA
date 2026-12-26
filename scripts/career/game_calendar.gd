class_name GameCalendar
extends RefCounted
## Lịch chung của cả game. KHÔNG có bộ đếm riêng: ngày hiện tại là FighterTraining.day,
## và ngày chỉ trôi khi FighterCondition.rest() chạy. Ở đây chỉ quy đổi và định dạng.

const DAYS_PER_WEEK := 7
const DAYS_PER_MONTH := 30
const WEEKDAYS := ["Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy", "Chủ Nhật"]

static func today(data: FighterData) -> int:
	return int(data.training.day)

static func week(day: int) -> int:
	return (day - 1) / DAYS_PER_WEEK + 1

static func month(day: int) -> int:
	return (day - 1) / DAYS_PER_MONTH + 1

static func weekday(day: int) -> int:
	return (day - 1) % DAYS_PER_WEEK

static func label(day: int) -> String:
	return "Ngày %d · %s, tuần %d · tháng %d" % [day, WEEKDAYS[weekday(day)], week(day), month(day)]
