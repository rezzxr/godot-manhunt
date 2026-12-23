extends Node

## Executes dialogue trees. The runner owns state and effects; the HUD owns the
## presentation. Player input is blocked through a story event while a tree is
## active, and choices apply personality/flag/decision effects immediately.

signal line_shown(line: Dictionary)
signal choices_shown(choices: Array)
signal dialogue_ended(dialogue_id: String)

var active_dialogue_id: String = ""
var active_node: Dictionary = {}
var context: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_active() -> bool:
	return active_dialogue_id != ""


func start(dialogue_id: String, extra_context: Dictionary = {}) -> bool:
	if is_active() or dialogue_id == "":
		return false
	if not DialogueDB.has_dialogue(dialogue_id):
		GameLog.warn("Unknown dialogue: %s" % dialogue_id)
		return false
	var start_node: Dictionary = DialogueDB.get_start_node(dialogue_id)
	if start_node.is_empty():
		return false
	active_dialogue_id = dialogue_id
	context = extra_context.duplicate(true)
	EventBus.dialogue_started.emit(dialogue_id)
	EventBus.story_event.emit("dialogue_active", {"active": true, "dialogue": dialogue_id})
	AudioDirector.duck_music(true)
	_show_node(start_node)
	return true


func _show_node(node: Dictionary) -> void:
	active_node = node
	var node_effects: Dictionary = node.get("effects", {})
	if not node_effects.is_empty():
		PittyCore.apply_effects(node_effects)
	var choices: Array = node.get("choices", [])
	line_shown.emit(node)
	(
		EventBus
		. dialogue_line
		. emit(
			{
				"dialogue": active_dialogue_id,
				"id": str(node.get("id", "")),
				"speaker": str(node.get("speaker", "")),
				"text": str(node.get("text", "")),
				"has_choices": not choices.is_empty(),
				"choices": choices,
			}
		)
	)
	if not choices.is_empty():
		choices_shown.emit(choices)
		EventBus.story_event.emit(
			"dialogue_choices", {"dialogue": active_dialogue_id, "choices": _choice_labels(choices)}
		)
	if str(node.get("speaker", "")) == "PITTY":
		AudioDirector.play_voice_cue("whisper", -10.0)


func _choice_labels(choices: Array) -> Array:
	var labels: Array = []
	for raw_choice: Variant in choices:
		var entry: Dictionary = raw_choice as Dictionary
		labels.append(str(entry.get("text", "...")))
	return labels


func advance() -> void:
	if not is_active():
		return
	var choices: Array = active_node.get("choices", [])
	if not choices.is_empty():
		return
	var next_id: String = str(active_node.get("next", ""))
	if next_id == "":
		_finish()
		return
	var next_node: Dictionary = DialogueDB.get_node_by_id(active_dialogue_id, next_id)
	if next_node.is_empty():
		_finish()
		return
	_show_node(next_node)


func choose(choice_index: int) -> void:
	if not is_active():
		return
	var choices: Array = active_node.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return
	var entry: Dictionary = choices[choice_index] as Dictionary
	var effects: Dictionary = entry.get("effects", {})
	if not effects.is_empty():
		PittyCore.apply_effects(effects)
	AudioDirector.play_ui("confirm")
	var next_id: String = str(entry.get("next", ""))
	if next_id == "":
		_finish()
		return
	var next_node: Dictionary = DialogueDB.get_node_by_id(active_dialogue_id, next_id)
	if next_node.is_empty():
		_finish()
		return
	_show_node(next_node)


func _finish() -> void:
	var finished_id: String = active_dialogue_id
	active_dialogue_id = ""
	active_node = {}
	EventBus.story_event.emit("dialogue_active", {"active": false, "dialogue": finished_id})
	EventBus.dialogue_finished.emit(finished_id)
	dialogue_ended.emit(finished_id)
	AudioDirector.duck_music(false)
	EventBus.toast_requested.emit("")
	PittyCore.on_dialogue_finished(finished_id, context)


func stop() -> void:
	if is_active():
		_finish()


func get_speaker() -> String:
	return str(active_node.get("speaker", ""))
