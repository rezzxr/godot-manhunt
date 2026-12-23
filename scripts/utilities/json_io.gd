class_name JsonIO
extends RefCounted

## Defensive JSON reading. Every data file is optional at runtime: if a file is
## missing the caller receives a default value instead of a hard crash.


static func read_dictionary(path: String) -> Dictionary:
	var value: Variant = read_value(path, {})
	if value is Dictionary:
		return value as Dictionary
	GameLog.warn("Expected a JSON object in %s" % path)
	return {}


static func read_array(path: String) -> Array:
	var value: Variant = read_value(path, [])
	if value is Array:
		return value as Array
	GameLog.warn("Expected a JSON array in %s" % path)
	return []


static func read_value(path: String, fallback: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		GameLog.warn("Missing data file: %s" % path)
		return fallback
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		GameLog.warn("Cannot open data file: %s" % path)
		return fallback
	var text: String = file.get_as_text()
	file.close()
	var parsed: JSON = JSON.new()
	if parsed.parse(text) != OK:
		GameLog.error(
			(
				"JSON error in %s at line %d: %s"
				% [path, parsed.get_error_line(), parsed.get_error_message()]
			)
		)
		return fallback
	return parsed.data


static func write_dictionary(path: String, data: Dictionary) -> bool:
	var directory: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(directory):
		DirAccess.make_dir_recursive_absolute(directory)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		GameLog.error("Cannot write %s" % path)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true
