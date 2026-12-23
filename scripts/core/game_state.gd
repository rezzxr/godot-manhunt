extends Node

## Run-scoped state that is not owned by a single level: chapter, difficulty,
## world object persistence and player references used by the save system.

signal chapter_changed(chapter: int)
signal world_state_changed(object_id: String)

const SAVE_VERSION: int = 3

var chapter: int = 1
var level_id: String = ""
var difficulty: int = 1
var play_time: float = 0.0
var world_state: Dictionary = {}
var decisions: Dictionary = {}
var new_game_started_at: int = 0
var player: Node3D = null
var last_spawn_id: String = "start"

var _accumulating: bool = false


func _process(delta: float) -> void:
	if _accumulating and not get_tree().paused:
		play_time += delta


func begin_new_game(difficulty_index: int = 1) -> void:
	chapter = 1
	level_id = ""
	difficulty = difficulty_index
	play_time = 0.0
	world_state.clear()
	decisions.clear()
	new_game_started_at = int(Time.get_unix_time_from_system())
	last_spawn_id = "start"
	player = null
	StoryFlags.reset()
	_accumulating = true
	chapter_changed.emit(chapter)
	EventBus.story_event.emit("new_game_started", {"chapter": chapter})


func difficulty_awareness_scale() -> float:
	return [0.75, 1.0, 1.25][clampi(difficulty, 0, 2)]


func difficulty_damage_scale() -> float:
	return [0.65, 1.0, 1.4][clampi(difficulty, 0, 2)]


func difficulty_pitty_cooldown_scale() -> float:
	return [0.7, 1.0, 1.35][clampi(difficulty, 0, 2)]


func register_player(node: Node3D) -> void:
	player = node


func set_chapter(next_chapter: int) -> void:
	chapter = clampi(next_chapter, 1, 8)
	chapter_changed.emit(chapter)


func set_world_value(object_id: String, key: String, value: Variant) -> void:
	var bucket: Dictionary = world_state.get(object_id, {})
	bucket[key] = value
	world_state[object_id] = bucket
	world_state_changed.emit(object_id)


func get_world_value(object_id: String, key: String, fallback: Variant = null) -> Variant:
	var bucket: Dictionary = world_state.get(object_id, {})
	return bucket.get(key, fallback)


func has_world_value(object_id: String, key: String) -> bool:
	var bucket: Dictionary = world_state.get(object_id, {})
	return bucket.has(key)


## Key decisions feed the ending manager. Values are usually small integers.
func record_decision(decision_id: String, value: Variant = true) -> void:
	decisions[decision_id] = value
	EventBus.story_event.emit("decision_recorded", {"id": decision_id, "value": value})


func get_decision(decision_id: String, fallback: Variant = false) -> Variant:
	return decisions.get(decision_id, fallback)


func format_play_time() -> String:
	var total_seconds: int = int(play_time)
	var hours: int = total_seconds / 3600
	var minutes: int = (total_seconds % 3600) / 60
	var seconds: int = total_seconds % 60
	return "%02d:%02d:%02d" % [hours, minutes, seconds]


func to_dict() -> Dictionary:
	var player_transform: Dictionary = {}
	if player != null and is_instance_valid(player):
		player_transform = {
			"position":
			[player.global_position.x, player.global_position.y, player.global_position.z],
			"yaw": player.rotation.y,
		}
	return {
		"save_version": SAVE_VERSION,
		"chapter": chapter,
		"level_id": level_id,
		"difficulty": difficulty,
		"play_time": play_time,
		"world_state": world_state.duplicate(true),
		"decisions": decisions.duplicate(true),
		"spawn_id": last_spawn_id,
		"player": player_transform,
	}


func from_dict(data: Dictionary) -> void:
	chapter = maxi(int(data.get("chapter", 1)), 1)
	level_id = str(data.get("level_id", ""))
	difficulty = clampi(int(data.get("difficulty", 1)), 0, 3)
	play_time = float(data.get("play_time", 0.0))
	world_state = (data.get("world_state", {}) as Dictionary).duplicate(true)
	decisions = (data.get("decisions", {}) as Dictionary).duplicate(true)
	last_spawn_id = str(data.get("spawn_id", "start"))
	player = null
	_accumulating = true
	chapter_changed.emit(chapter)
