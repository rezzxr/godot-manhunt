class_name BlueprintLevel
extends LevelBase

## Level runtime driven by a JSON blueprint: map rows, guards, documents, items,
## switches, exits, triggers and gates. Area scripts extend this and only add the
## special logic that cannot be expressed as data.

var blueprint: Dictionary = {}
var _trigger_configs: Dictionary = {}
var _switch_configs: Dictionary = {}
var _switch_states: Dictionary = {}
var _gate_satisfied: bool = false


func _ready() -> void:
	blueprint = LevelBlueprint.get_level(get_level_id())
	super._ready()


func get_map_rows() -> Array[String]:
	var rows: Array[String] = []
	for row: Variant in blueprint.get("map", []):
		rows.append(str(row))
	return rows


func get_zone_rows() -> Array[String]:
	var rows: Array[String] = []
	for row: Variant in blueprint.get("zones", []):
		rows.append(str(row))
	return rows


func get_theme() -> String:
	return str(blueprint.get("theme", "asylum"))


func is_indoor_level() -> bool:
	return bool(blueprint.get("indoor", true))


func get_spawn_yaw() -> float:
	return float(blueprint.get("spawn_yaw", 0.0))


func get_guard_setup() -> Array[Dictionary]:
	var setup: Array[Dictionary] = []
	for raw_entry: Variant in blueprint.get("guards", []):
		if not (raw_entry is Dictionary):
			continue
		var entry: Dictionary = (raw_entry as Dictionary).duplicate(true)
		entry["cell"] = LevelBlueprint.to_cell(entry.get("cell", []))
		var route: Array[Vector2i] = LevelBlueprint.to_route(entry.get("route", []))
		entry["route"] = route
		setup.append(entry)
	return setup


func get_character_setup() -> Array[Dictionary]:
	var setup: Array[Dictionary] = []
	for raw_entry: Variant in blueprint.get("characters", []):
		if not (raw_entry is Dictionary):
			continue
		var entry: Dictionary = (raw_entry as Dictionary).duplicate(true)
		entry["cell"] = LevelBlueprint.to_cell(entry.get("cell", []))
		setup.append(entry)
	return setup


func configure_level() -> void:
	for raw_objective: Variant in blueprint.get("objectives", []):
		if not (raw_objective is Dictionary):
			continue
		var objective: Dictionary = raw_objective as Dictionary
		ObjectiveTracker.add_objective(
			str(objective.get("id", "")),
			str(objective.get("title", "")),
			str(objective.get("description", "")),
			1,
			bool(objective.get("optional", false))
		)
	for raw_document: Variant in blueprint.get("documents", []):
		if not (raw_document is Dictionary):
			continue
		var document: Dictionary = raw_document as Dictionary
		add_document(
			LevelBlueprint.to_cell(document.get("cell", [])),
			str(document.get("id", "")),
			float(document.get("height", 0.95)),
			float(document.get("yaw", 0.0))
		)
	for raw_item: Variant in blueprint.get("items", []):
		if not (raw_item is Dictionary):
			continue
		var item: Dictionary = raw_item as Dictionary
		add_item(
			LevelBlueprint.to_cell(item.get("cell", [])),
			str(item.get("id", "")),
			int(item.get("amount", 1)),
			float(item.get("height", 0.15))
		)
	if GameState.difficulty == 0:
		var spawn_cells: Array[Vector2i] = builder.cells_with("P")
		if not spawn_cells.is_empty():
			add_item(spawn_cells[0], "bandage", 1, 0.2)
	for raw_switch: Variant in blueprint.get("switches", []):
		if not (raw_switch is Dictionary):
			continue
		var switch_data: Dictionary = raw_switch as Dictionary
		var switch_id: String = str(switch_data.get("id", ""))
		var lever: StorySwitch = add_switch(
			LevelBlueprint.to_cell(switch_data.get("cell", [])),
			switch_id,
			str(switch_data.get("label", switch_id.to_upper())),
			bool(switch_data.get("starts_on", false)),
			str(switch_data.get("requires_flag", "")),
			float(switch_data.get("yaw", 0.0))
		)
		if switch_data.has("requires_item"):
			lever.set("requires_item", str(switch_data.get("requires_item", "")))
		if switch_data.has("one_shot"):
			lever.one_shot = bool(switch_data.get("one_shot", false))
		_switch_configs[switch_id] = switch_data
		_switch_states[switch_id] = bool(switch_data.get("starts_on", false))
	for raw_exit: Variant in blueprint.get("exits", []):
		if not (raw_exit is Dictionary):
			continue
		var exit_data: Dictionary = raw_exit as Dictionary
		var exit_node: LevelExit = add_exit(
			LevelBlueprint.to_cell(exit_data.get("cell", [])),
			str(exit_data.get("target", "")),
			bool(exit_data.get("completes_chapter", false)),
			str(exit_data.get("prompt", "")),
			str(exit_data.get("required_flag", "")),
			str(exit_data.get("sign", "EXIT")),
			float(exit_data.get("yaw", 0.0))
		)
		exit_node.complete_objective = str(exit_data.get("complete_objective", ""))
	for raw_trigger: Variant in blueprint.get("triggers", []):
		if not (raw_trigger is Dictionary):
			continue
		var trigger_data: Dictionary = raw_trigger as Dictionary
		var trigger_id: String = str(trigger_data.get("id", ""))
		var size_data: Variant = trigger_data.get("size", [3.2, 2.6, 3.2])
		var trigger_size: Vector3 = Vector3(3.2, 2.6, 3.2)
		if size_data is Array and (size_data as Array).size() >= 3:
			var packed: Array = size_data as Array
			trigger_size = Vector3(float(packed[0]), float(packed[1]), float(packed[2]))
		add_trigger(
			LevelBlueprint.to_cell(trigger_data.get("cell", [])),
			trigger_id,
			trigger_size,
			bool(trigger_data.get("once", true))
		)
		_trigger_configs[trigger_id] = trigger_data
	for raw_checkpoint: Variant in blueprint.get("checkpoints", []):
		if not (raw_checkpoint is Dictionary):
			continue
		var checkpoint: Dictionary = raw_checkpoint as Dictionary
		add_checkpoint(
			LevelBlueprint.to_cell(checkpoint.get("cell", [])),
			str(checkpoint.get("id", "checkpoint"))
		)
	EventBus.document_found.connect(_on_document_collected)
	EventBus.dialogue_finished.connect(_on_dialogue_ended)
	configure_extra()
	_check_gate()


func configure_extra() -> void:
	pass


func on_blueprint_trigger(_trigger_id: String, _config: Dictionary) -> void:
	pass


func on_blueprint_switch(_switch_id: String, _state: bool, _config: Dictionary) -> void:
	pass


func on_blueprint_document(_document_id: String) -> void:
	pass


func _on_dialogue_ended(dialogue_id: String) -> void:
	on_dialogue_finished(dialogue_id)


func on_dialogue_finished(_dialogue_id: String) -> void:
	pass


func on_trigger(trigger_id: String) -> void:
	var config: Dictionary = _trigger_configs.get(trigger_id, {}) as Dictionary
	var dialogue: String = str(config.get("dialogue", ""))
	if not dialogue.is_empty():
		start_dialogue(dialogue, str(config.get("dialogue_flag", "")))
	var objective: String = str(config.get("objective", ""))
	if not objective.is_empty():
		finish_objective(objective)
	var flag: String = str(config.get("set_flag", ""))
	if not flag.is_empty():
		StoryFlags.set_flag(flag)
	var pitty_tag: String = str(config.get("pitty", ""))
	if not pitty_tag.is_empty():
		PittyCore.request_comment(pitty_tag)
	if bool(config.get("autosave", false)):
		SaveManager.autosave()
	on_blueprint_trigger(trigger_id, config)


func on_switch(switch_id: String, state: bool) -> void:
	var config: Dictionary = _switch_configs.get(switch_id, {}) as Dictionary
	_switch_states[switch_id] = state
	if state:
		var on_flag: String = str(config.get("on_true_flag", ""))
		if not on_flag.is_empty():
			StoryFlags.set_flag(on_flag)
	else:
		var off_flag: String = str(config.get("on_false_flag", ""))
		if not off_flag.is_empty():
			StoryFlags.set_flag(off_flag)
	var objective: String = str(config.get("objective", ""))
	if not objective.is_empty() and state:
		finish_objective(objective)
	var dialogue: String = str(config.get("dialogue", ""))
	if not dialogue.is_empty() and state:
		start_dialogue(dialogue, str(config.get("dialogue_flag", "")))
	_check_gate()
	on_blueprint_switch(switch_id, state, config)


func _on_document_collected(document_id: String) -> void:
	var objective_map: Dictionary = blueprint.get("document_objectives", {}) as Dictionary
	if objective_map.has(document_id):
		finish_objective(str(objective_map[document_id]))
	var pitty_tag: String = ""
	var config: Dictionary = blueprint.get("document_comments", {}) as Dictionary
	if config.has(document_id):
		pitty_tag = str(config.get(document_id, ""))
	if not pitty_tag.is_empty():
		PittyCore.request_comment(pitty_tag)
	_check_gate()
	on_blueprint_document(document_id)


func _check_gate() -> void:
	if _gate_satisfied:
		return
	var gate: Dictionary = blueprint.get("gate", {}) as Dictionary
	if gate.is_empty():
		return
	var flag: String = str(gate.get("flag", ""))
	if flag.is_empty():
		return
	if StoryFlags.has_flag(flag):
		_gate_satisfied = true
		return
	for raw_document: Variant in gate.get("documents", []):
		if not DocumentDB.has_document(str(raw_document)):
			return
	for raw_switch: Variant in gate.get("switches", []):
		if not (raw_switch is Dictionary):
			return
		var switch_data: Dictionary = raw_switch as Dictionary
		var switch_id: String = str(switch_data.get("id", ""))
		var required_state: bool = bool(switch_data.get("state", false))
		if bool(_switch_states.get(switch_id, false)) != required_state:
			return
	_gate_satisfied = true
	StoryFlags.set_flag(flag)
	var objective: String = str(gate.get("objective", ""))
	if not objective.is_empty():
		finish_objective(objective)
	var toast: String = str(gate.get("toast", ""))
	if not toast.is_empty():
		EventBus.toast_requested.emit(toast)
	AudioDirector.play_ui("confirm")
	EventBus.story_event.emit("level_gate_open", {"level": get_level_id(), "flag": flag})


func is_gate_open() -> bool:
	var gate: Dictionary = blueprint.get("gate", {}) as Dictionary
	if gate.is_empty():
		return true
	return StoryFlags.has_flag(str(gate.get("flag", "")))


func get_switch_state(switch_id: String) -> bool:
	return bool(_switch_states.get(switch_id, false))
