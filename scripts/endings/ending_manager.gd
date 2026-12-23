extends Node

## Computes the ending from the whole run: identity balance, Pitty influence and
## trust, evidence preserved, key decisions and character relationships. The
## final-chapter choice steers the result but never single-handedly overrides an
## inconsistent run.

const ENDINGS_PATH: String = "res://data/story/endings.json"

const ENDING_LENNY: String = "LENNY"
const ENDING_PITTY: String = "PITTY"
const ENDING_MERCER: String = "MERCER"

const ENDING_SCENES: Dictionary = {
	ENDING_LENNY: "res://scenes/endings/ending_lenny.tscn",
	ENDING_PITTY: "res://scenes/endings/ending_pitty.tscn",
	ENDING_MERCER: "res://scenes/endings/ending_mercer.tscn",
}

var endings: Dictionary = {}
var active_ending_id: String = ""


func _ready() -> void:
	load_endings()


func load_endings() -> void:
	endings.clear()
	var data: Dictionary = JsonIO.read_dictionary(ENDINGS_PATH)
	for raw_ending: Variant in data.get("endings", []):
		var ending: Dictionary = raw_ending as Dictionary
		var ending_id: String = str(ending.get("id", ""))
		if ending_id != "":
			endings[ending_id] = ending
	if endings.is_empty():
		GameLog.warn("Ending data missing; using fallback ending.")


func get_ending(ending_id: String) -> Dictionary:
	if endings.has(ending_id):
		return (endings[ending_id] as Dictionary).duplicate(true)
	return {
		"id": ending_id,
		"title": "MERCER SYNDROME",
		"subtitle": "The record ends here.",
		"paragraphs": ["The record ends here."],
	}


func get_active_ending() -> Dictionary:
	return get_ending(active_ending_id if active_ending_id != "" else ENDING_MERCER)


func compute_ending() -> String:
	var balance: float = PittyCore.balance
	var influence: float = PittyCore.influence
	var trust: float = PittyCore.trust
	var evidence: float = DocumentDB.get_evidence_ratio()
	var lenny_decisions: int = _count_true(
		[
			"accepted_responsibility",
			"shared_responsibility",
			"lenny_alone",
			"rizer_refused",
			"chen_deal"
		]
	)
	var pitty_decisions: int = _count_true(
		["trust_pitty_ch05", "blamed_pitty", "final_gave_control", "ignored_blackout"]
	)
	var final_choice: String = ""
	for decision_id: String in ["final_choice_lenny", "final_choice_pitty", "final_choice_mercer"]:
		if bool(GameState.get_decision(decision_id, false)):
			final_choice = decision_id.replace("final_choice_", "").to_upper()
			break
	if final_choice == ENDING_PITTY:
		if influence >= 42.0 or balance <= 40.0:
			return ENDING_PITTY
	if final_choice == ENDING_MERCER:
		if trust >= 5.0 and evidence >= 0.35 and balance >= 30.0:
			return ENDING_MERCER
	if final_choice == ENDING_LENNY:
		if balance >= 35.0:
			return ENDING_LENNY
	var lenny_score: float = (
		balance + evidence * 34.0 + float(lenny_decisions) * 3.5 - influence * 0.28
	)
	var pitty_score: float = influence + (100.0 - balance) * 0.55 + float(pitty_decisions) * 4.0
	var mercer_score: float = minf(balance, influence) + trust * 0.7 + evidence * 30.0
	if trust >= 12.0 and absf(balance - influence) <= 22.0 and evidence >= 0.4:
		mercer_score += 18.0
	if lenny_score >= pitty_score and lenny_score >= mercer_score:
		return ENDING_LENNY
	if pitty_score >= mercer_score:
		return ENDING_PITTY
	return ENDING_MERCER


func resolve_ending(forced_ending_id: String = "") -> void:
	var ending_id: String = forced_ending_id
	if ending_id == "":
		ending_id = compute_ending()
	active_ending_id = ending_id
	EventBus.ending_computed.emit(ending_id)
	(
		EventBus
		. story_event
		. emit(
			"ending_resolved",
			{
				"ending": ending_id,
				"balance": PittyCore.balance,
				"influence": PittyCore.influence,
				"evidence": DocumentDB.get_evidence_ratio(),
			}
		)
	)
	var scene_path: String = str(ENDING_SCENES.get(ending_id, ENDING_SCENES[ENDING_MERCER]))
	AudioDirector.set_music_state("finale", 1.5)
	SceneRouter.change_scene(scene_path, "MERCER SYNDROME", "Ending - %s" % ending_id)


func get_ending_summary(ending_id: String) -> String:
	var ending: Dictionary = get_ending(ending_id)
	return str(ending.get("subtitle", ""))


func _count_true(decision_ids: Array) -> int:
	var total: int = 0
	for decision_id: Variant in decision_ids:
		var key: String = str(decision_id)
		if bool(GameState.get_decision(key, false)) or StoryFlags.has_flag(key):
			total += 1
	return total
