extends Node

## Player inventory with stack support, quest/evidence separation and save hooks.
## Uses the data-driven item catalogue; nothing is hardcoded in the UI.

signal inventory_changed
signal item_used(item_id: String)

var items: Dictionary = {}


func reset() -> void:
	items.clear()
	inventory_changed.emit()


func add_item(item_id: String, amount: int = 1) -> void:
	if item_id == "" or amount <= 0:
		return
	var item: Dictionary = ItemDatabase.get_item(item_id)
	var stackable: bool = bool(item.get("stackable", true))
	var current: int = int(items.get(item_id, 0))
	items[item_id] = (current + amount) if stackable else maxi(current, 1)
	inventory_changed.emit()
	EventBus.item_added.emit(item_id, amount)


func remove_item(item_id: String, amount: int = 1) -> bool:
	if not has_item(item_id):
		return false
	var current: int = int(items.get(item_id, 0))
	var next: int = current - amount
	if next <= 0:
		items.erase(item_id)
	else:
		items[item_id] = next
	inventory_changed.emit()
	EventBus.item_removed.emit(item_id, amount)
	return true


func has_item(item_id: String) -> bool:
	return int(items.get(item_id, 0)) > 0


func count(item_id: String) -> int:
	return int(items.get(item_id, 0))


func use_item(item_id: String) -> bool:
	if not has_item(item_id):
		return false
	if not ItemDatabase.is_usable(item_id):
		EventBus.toast_requested.emit("You can't use that here.")
		return false
	match item_id:
		"bandage", "painkiller":
			var player: Node = GameState.player
			if (
				player != null
				and is_instance_valid(player)
				and player.has_method("apply_medical_item")
			):
				player.call("apply_medical_item", item_id)
				remove_item(item_id, 1)
				item_used.emit(item_id)
				return true
			return false
		"battery":
			var owner_player: Node = GameState.player
			if owner_player != null and owner_player.has_method("recharge_flashlight"):
				if bool(owner_player.call("recharge_flashlight")):
					remove_item(item_id, 1)
					item_used.emit(item_id)
					return true
			EventBus.toast_requested.emit("The flashlight is already charged.")
			return false
		_:
			EventBus.toast_requested.emit("Nothing to use it on.")
			return false


func get_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var ids: Array = items.keys()
	ids.sort()
	for item_id: Variant in ids:
		var id_value: String = str(item_id)
		var item: Dictionary = ItemDatabase.get_item(id_value)
		item["count"] = int(items[item_id])
		entries.append(item)
	return entries


func get_evidence_items() -> Array[String]:
	var evidence: Array[String] = []
	for item_id: Variant in items.keys():
		var item: Dictionary = ItemDatabase.get_item(str(item_id))
		if str(item.get("category", "")) == "evidence":
			evidence.append(str(item_id))
	return evidence


func to_dict() -> Dictionary:
	return {"items": items.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	items = (data.get("items", {}) as Dictionary).duplicate(true)
	inventory_changed.emit()
