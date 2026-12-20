extends RefCounted
## Story keys stay independent from the UI and from saved progress.

const PATH = "res://data/strings.json"

static func read() -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		return parsed
	push_error("无法读取原稿 " + PATH)
	return {}
