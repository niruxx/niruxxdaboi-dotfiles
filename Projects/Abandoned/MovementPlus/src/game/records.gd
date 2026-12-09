class_name Records
extends RefCounted
## Personal best times per map and mode, saved to user://records.cfg.

const PATH := "user://records.cfg"


static func best(map_path: String, mode: String) -> float:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return 0.0
	return file.get_value(map_path, mode, 0.0)


## Saves the time if it beats the stored best. Returns the previous best (0 if none).
static func submit(map_path: String, mode: String, seconds: float) -> float:
	var file := ConfigFile.new()
	file.load(PATH)
	var previous: float = file.get_value(map_path, mode, 0.0)
	if previous <= 0.0 or seconds < previous:
		file.set_value(map_path, mode, seconds)
		file.save(PATH)
	return previous


static func format_time(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	return "%02d:%06.3f" % [minutes, seconds - minutes * 60.0]
