extends Node

## JSON save/load for six slots (0 = autosave, 1-5 manual). Captures chapter,
## level, player transform, world object state, flags, inventory, documents,
## objectives and the Pitty personality state.

const SAVE_DIR: String = "user://saves/"
const AUTOSAVE_SLOT: int = 0
const MANUAL_SLOT_COUNT: int = 5
const SAVE_VERSION: int = 3

var current_slot: int = AUTOSAVE_SLOT
var pending_transform: Dictionary = {}
var pending_spawn_id: String = "saved"


func _ready() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func save_game(slot: int, is_auto: bool = false) -> bool:
	if GameState.level_id == "":
		return false
	var payload: Dictionary = {
		"save_version": SAVE_VERSION,
		"timestamp": Time.get_datetime_string_from_system(),
		"unix_time": int(Time.get_unix_time_from_system()),
		"is_auto": is_auto,
		"chapter": GameState.chapter,
		"level_id": GameState.level_id,
		"level_display": LevelRegistry.get_display_name(GameState.level_id),
		"difficulty": GameState.difficulty,
		"play_time": GameState.play_time,
		"game_state": GameState.to_dict(),
		"story_flags": StoryFlags.to_dict(),
		"inventory": InventorySystem.to_dict(),
		"documents": DocumentDB.to_dict(),
		"objectives": ObjectiveTracker.to_dict(),
		"pitty": PittyCore.to_dict(),
	}
	var path: String = _slot_path(slot)
	if not JsonIO.write_dictionary(path, payload):
		EventBus.toast_requested.emit("Save failed.")
		return false
	current_slot = slot
	EventBus.game_saved.emit(slot, is_auto)
	EventBus.toast_requested.emit("Progress saved." if not is_auto else "Checkpoint reached.")
	return true


func autosave() -> bool:
	return save_game(AUTOSAVE_SLOT, true)


func load_game(slot: int) -> bool:
	var data: Dictionary = read_slot(slot)
	if data.is_empty():
		EventBus.toast_requested.emit("That save slot is empty.")
		return false
	if int(data.get("save_version", 0)) > SAVE_VERSION:
		EventBus.toast_requested.emit("Save was created by a newer version.")
		return false
	GameState.from_dict(data.get("game_state", {}))
	StoryFlags.from_dict(data.get("story_flags", {}))
	InventorySystem.from_dict(data.get("inventory", {}))
	DocumentDB.from_dict(data.get("documents", {}))
	ObjectiveTracker.from_dict(data.get("objectives", {}))
	PittyCore.from_dict(data.get("pitty", {}))
	current_slot = slot
	var level_id: String = str(data.get("level_id", LevelRegistry.FIRST_LEVEL))
	if level_id == "" or not LevelRegistry.has_level(level_id):
		level_id = LevelRegistry.FIRST_LEVEL
	GameState.level_id = level_id
	GameState.difficulty = int(data.get("difficulty", GameState.difficulty))
	GameState.play_time = float(data.get("play_time", 0.0))
	pending_transform = (data.get("game_state", {}) as Dictionary).get("player", {}) as Dictionary
	pending_spawn_id = "saved"
	EventBus.game_loaded.emit(slot)
	ChapterDirector.go_to_level(level_id, "saved")
	return true


func read_slot(slot: int) -> Dictionary:
	var path: String = _slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	return JsonIO.read_dictionary(path)


func get_save_info(slot: int) -> Dictionary:
	var data: Dictionary = read_slot(slot)
	if data.is_empty():
		return {}
	var display: String = str(data.get("level_display", ""))
	if display == "":
		display = LevelRegistry.get_display_name(str(data.get("level_id", "")))
	return {
		"slot": slot,
		"exists": true,
		"chapter": int(data.get("chapter", 1)),
		"level_id": str(data.get("level_id", "")),
		"level_display": display,
		"timestamp": str(data.get("timestamp", "")),
		"play_time": float(data.get("play_time", 0.0)),
		"is_auto": bool(data.get("is_auto", false)),
		"documents":
		int(((data.get("documents", {}) as Dictionary).get("found", {}) as Dictionary).size()),
	}


func list_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for slot: int in range(0, MANUAL_SLOT_COUNT + 1):
		var info: Dictionary = get_save_info(slot)
		if info.is_empty():
			slots.append({"slot": slot, "exists": false})
		else:
			slots.append(info)
	return slots


func has_saves() -> bool:
	for slot: int in range(0, MANUAL_SLOT_COUNT + 1):
		if FileAccess.file_exists(_slot_path(slot)):
			return true
	return false


func latest_slot() -> int:
	var best_slot: int = -1
	var best_time: int = -1
	for slot: int in range(0, MANUAL_SLOT_COUNT + 1):
		var data: Dictionary = read_slot(slot)
		if data.is_empty():
			continue
		var timestamp: int = int(data.get("unix_time", 0))
		if timestamp > best_time:
			best_time = timestamp
			best_slot = slot
	return best_slot


func continue_latest() -> bool:
	var slot: int = latest_slot()
	if slot < 0:
		return false
	return load_game(slot)


func delete_slot(slot: int) -> void:
	var path: String = _slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
		EventBus.toast_requested.emit("Slot %d cleared." % slot)


func get_autosave_info() -> Dictionary:
	var info: Dictionary = get_save_info(AUTOSAVE_SLOT)
	return info


func _slot_path(slot: int) -> String:
	return "%sslot_%d.json" % [SAVE_DIR, clampi(slot, 0, MANUAL_SLOT_COUNT)]
