extends BlueprintLevel

## Ch07 Rizor - built from the level blueprint and the
## shared LevelBuilder/NavBuilder pipeline. Area-specific logic lives below.

const LEVEL_ID: String = "ch07_rizor"


func get_level_id() -> String:
	return LEVEL_ID


func on_dialogue_finished(dialogue_id: String) -> void:
	if dialogue_id == "ch07_rizor":
		finish_objective("ch07_talk_rizor")
		StoryFlags.set_flag("rizor_confronted")
