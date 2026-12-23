extends Node

## Item catalogue loaded from data/items/items.json. The same data drives inventory
## entries, world pickup visuals and objective checks.

const DATA_PATH: String = "res://data/items/items.json"

const FALLBACK_ITEMS: Array[Dictionary] = [
	{
		"id": "unknown_item",
		"display_name": "Unidentified Item",
		"category": "misc",
		"description": "You cannot make sense of it.",
		"stackable": true,
		"shape": "box",
		"color": "888888",
		"usable": false,
	}
]

var _items: Dictionary = {}


func _ready() -> void:
	load_items()


func load_items() -> void:
	_items.clear()
	var data: Dictionary = JsonIO.read_dictionary(DATA_PATH)
	var entries: Array = data.get("items", [])
	if entries.is_empty():
		entries = FALLBACK_ITEMS
	for raw_entry: Variant in entries:
		if not (raw_entry is Dictionary):
			continue
		var entry: Dictionary = raw_entry as Dictionary
		var item_id: String = str(entry.get("id", ""))
		if item_id == "":
			continue
		_items[item_id] = entry
	if _items.is_empty():
		for fallback: Dictionary in FALLBACK_ITEMS:
			_items[str(fallback["id"])] = fallback


func get_item(item_id: String) -> Dictionary:
	if _items.has(item_id):
		return (_items[item_id] as Dictionary).duplicate(true)
	return {
		"id": item_id,
		"display_name": item_id.capitalize(),
		"category": "misc",
		"description": "",
		"stackable": true,
		"shape": "box",
		"color": "888888",
		"usable": false,
	}


func display_name(item_id: String) -> String:
	return str(get_item(item_id).get("display_name", item_id.capitalize()))


func description(item_id: String) -> String:
	return str(get_item(item_id).get("description", ""))


func has_item(item_id: String) -> bool:
	return _items.has(item_id)


func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for item_id: Variant in _items.keys():
		ids.append(str(item_id))
	ids.sort()
	return ids


func is_usable(item_id: String) -> bool:
	return bool(get_item(item_id).get("usable", false))
