extends BlueprintLevel

## Ch08 Mercer - built from the level blueprint and the
## shared LevelBuilder/NavBuilder pipeline. Area-specific logic lives below.

const LEVEL_ID: String = "ch08_mercer"

var _final_dialogue_started: bool = false


func get_level_id() -> String:
	return LEVEL_ID


func on_blueprint_switch(switch_id: String, state: bool, _config: Dictionary) -> void:
	if switch_id == "purge_console" and state and not _final_dialogue_started:
		_final_dialogue_started = true
		finish_objective("ch08_reach_console")
		start_dialogue("ch08_final_choice", "final_choice_started")


func on_dialogue_finished(dialogue_id: String) -> void:
	if dialogue_id == "ch08_final_choice":
		finish_objective("ch08_final_choice")
		StoryFlags.set_flag("final_choice_made")
		ChapterDirector.request_ending()
