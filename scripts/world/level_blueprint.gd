class_name LevelBlueprint
extends RefCounted

## Data access for level blueprints (ASCII maps + spawn tables + story wiring).
## Stored as JSON so the map editor script and the game read the same source.

const PATH: String = "res://data/chapters/level_blueprints.json"

static var _cache: Dictionary = {}
static var _loaded: bool = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var data: Dictionary = JsonIO.read_dictionary(PATH)
	if data.is_empty():
		GameLog.error("Level blueprints missing at %s" % PATH)
		return
	var levels: Variant = data.get("levels", {})
	if levels is Dictionary:
		_cache = (levels as Dictionary).duplicate(true)


static func has_level(level_id: String) -> bool:
	_ensure_loaded()
	return _cache.has(level_id)


static func get_level(level_id: String) -> Dictionary:
	_ensure_loaded()
	if not _cache.has(level_id):
		GameLog.error("No blueprint for level %s" % level_id)
		return {}
	return (_cache[level_id] as Dictionary).duplicate(true)


static func get_all() -> Dictionary:
	_ensure_loaded()
	return _cache.duplicate(true)


static func get_count() -> int:
	_ensure_loaded()
	return _cache.size()


static func to_cell(value: Variant) -> Vector2i:
	if value is Array:
		var packed: Array = value as Array
		if packed.size() >= 2:
			return Vector2i(int(packed[0]), int(packed[1]))
	return Vector2i(-1, -1)


static func to_route(value: Variant) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	if value is Array:
		for point: Variant in value as Array:
			var cell: Vector2i = to_cell(point)
			if cell.x >= 0:
				route.append(cell)
	return route
