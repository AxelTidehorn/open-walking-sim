# A gallery print tucked under the driver's sun visor. Only its filename belongs to the profile.
extends RefCounted

const Journeys := preload("res://journeys.gd")
const PHOTOS := "user://photos"
static var path := "user://visor.json"


static func _read() -> Dictionary:
	if not FileAccess.file_exists(path): return {photo = ""}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary: return {}
	if json.data.get("v") != 1.0 or not json.data.get("photo") is String: return {}
	return json.data


static func selected() -> String:
	var file: String = _read().get("photo", "")
	if file != file.get_file() or not file.ends_with(".png"): return ""
	var full := PHOTOS.path_join(file)
	return full if FileAccess.file_exists(full) else ""


static func set_photo(file: String) -> bool:
	if file != "" and (file.get_base_dir() != PHOTOS or not file.ends_with(".png") or not FileAccess.file_exists(file)): return false
	if _read().is_empty(): return false  # leave a damaged or newer file alone
	return Journeys.write(path, {v = 1, photo = file.get_file()})
