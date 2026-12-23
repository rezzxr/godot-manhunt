extends Node

## In-engine smoke test for every level. Unlike the headless data tests this
## actually builds the geometry, bakes navigation and spawns the player, so run
## it in the editor or with:
##
##   godot --headless --path . res://tests/smoke/level_smoke.tscn
##
## Missing documents, broken gates or a level script that throws will surface
## here instead of during a playthrough.

var _failures: int = 0


func _ready() -> void:
	await get_tree().process_frame
	GameState.begin_new_game(1)
	for level_id: String in LevelRegistry.LEVELS.keys():
		await _test_level(level_id)
	print("SMOKE: %d failures" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_level(level_id: String) -> void:
	var path: String = LevelRegistry.get_scene_path(level_id)
	if path.is_empty() or not ResourceLoader.exists(path):
		_fail("missing scene for %s" % level_id)
		return
	var packed: PackedScene = load(path) as PackedScene
	var level: Node = packed.instantiate()
	add_child(level)
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	if get_tree().get_first_node_in_group("gameplay_level") == null:
		_fail("%s did not join gameplay_level" % level_id)
	if get_tree().get_first_node_in_group("player") == null:
		_fail("%s spawned no player" % level_id)
	if level.get("guards") == null or (level.get("guards") as Array).is_empty():
		_fail("%s spawned no guards" % level_id)
	var objectives: Array = ObjectiveTracker.get_all_objectives()
	if objectives.is_empty():
		_fail("%s announced no objectives" % level_id)
	level.queue_free()
	await get_tree().process_frame


func _fail(message: String) -> void:
	_failures += 1
	printerr("SMOKE FAIL: " + message)
