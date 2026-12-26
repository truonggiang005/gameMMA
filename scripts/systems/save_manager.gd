class_name SaveManager
extends RefCounted
## Lưu / tải một võ sĩ dưới dạng JSON: hồ sơ, chỉ số, thể trạng, cân nặng, tập luyện.

const DEFAULT_PATH := "user://fighter_save.json"
const VERSION := 2   # 2: thêm dữ liệu Career Mode

enum Result { OK, MISSING, CORRUPT, NEWER }

## Ghi ra file tạm rồi đổi tên, để mất điện giữa chừng không hỏng bản cũ.
static func save_fighter(data: FighterData, path := DEFAULT_PATH) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		push_warning("Không ghi được file lưu: %s" % path)
		return false
	file.store_string(JSON.stringify({"version": VERSION, "fighter": data.to_dict()}, "\t", true, true))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

## Nạp vào đúng đối tượng đang dùng. File hỏng được sao sang *.corrupt trước khi bị ghi đè.
static func load_fighter(data: FighterData, path := DEFAULT_PATH) -> Result:
	if not FileAccess.file_exists(path):
		return Result.MISSING
	var json := JSON.new()
	var valid := json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary and json.data.get("fighter") is Dictionary
	if not valid:
		push_warning("File lưu bị hỏng, đã sao lưu sang %s.corrupt" % path)
		DirAccess.copy_absolute(path, path + ".corrupt")
		return Result.CORRUPT
	if int(json.data.get("version", 0)) > VERSION:
		push_warning("File lưu thuộc phiên bản game mới hơn, không ghi đè.")
		return Result.NEWER
	# Save cũ: giữ một bản sao trước khi bị ghi theo định dạng mới.
	if int(json.data.get("version", 0)) < 2 and not FileAccess.file_exists(path + ".v1.bak"):
		DirAccess.copy_absolute(path, path + ".v1.bak")
	data.from_dict(json.data.fighter)
	return Result.OK
