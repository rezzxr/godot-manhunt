extends Node

## The Pitty Influence System. Tracks how much of Lenny's behaviour is driven by
## the donor matrix, keeps his identity balance, and selects contextual internal
## commentary. Pitty is deliberately not omniscient: he only reacts to tags the
## game feeds him, and each line can fire once.

signal personality_changed(balance: float, influence: float, trust: float)

const LINES_PATH: String = "res://data/dialogue/pitty_lines.json"
const COMMENT_COOLDOWN: float = 8.0

var influence: float = 12.0
var balance: float = 84.0
var trust: float = 0.0

var _lines_by_tag: Dictionary = {}
var _used_lines: Dictionary = {}
var _cooldown: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_comment_time: float = -100.0


func _ready() -> void:
	_rng.randomize()
	load_lines()
	EventBus.player_spotted.connect(_on_player_spotted)
	EventBus.player_lost.connect(_on_player_lost)
	EventBus.npc_neutralized.connect(_on_npc_neutralized)
	EventBus.noise_emitted.connect(_on_noise_emitted)
	EventBus.player_stamina_changed.connect(_on_stamina_changed)
	EventBus.document_found.connect(_on_document_found)
	EventBus.chapter_started.connect(_on_chapter_started)
	EventBus.player_condition_changed.connect(_on_condition_changed)


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


func load_lines() -> void:
	_lines_by_tag.clear()
	var data: Dictionary = JsonIO.read_dictionary(LINES_PATH)
	for raw_line: Variant in data.get("lines", []):
		var line: Dictionary = raw_line as Dictionary
		var tag: String = str(line.get("tag", ""))
		if tag == "":
			continue
		var bucket: Array = _lines_by_tag.get(tag, [])
		bucket.append(line)
		_lines_by_tag[tag] = bucket


func request_comment(tag: String, context: Dictionary = {}, force: bool = false) -> bool:
	if tag == "":
		return false
	if not force and _cooldown > 0.0:
		return false
	var candidates: Array = []
	for raw_line: Variant in _lines_by_tag.get(tag, []):
		var line: Dictionary = raw_line as Dictionary
		var line_id: String = str(line.get("id", ""))
		if bool(line.get("once", false)) and _used_lines.has(line_id):
			continue
		var min_chapter: int = int(line.get("min_chapter", 1))
		var max_chapter: int = int(line.get("max_chapter", 8))
		if GameState.chapter < min_chapter or GameState.chapter > max_chapter:
			continue
		var condition: Dictionary = line.get("condition", {})
		if not condition.is_empty() and not StoryFlags.check(condition):
			continue
		candidates.append({"line": line, "weight": float(line.get("weight", 1.0))})
	if candidates.is_empty():
		return false
	var picked: Variant = MathUtils.weighted_pick(candidates, _rng)
	if picked == null:
		return false
	var chosen: Dictionary = picked as Dictionary
	var chosen_line: Dictionary = chosen.get("line", {})
	var chosen_id: String = str(chosen_line.get("id", ""))
	if bool(chosen_line.get("once", false)):
		_used_lines[chosen_id] = true
	_cooldown = COMMENT_COOLDOWN * GameState.difficulty_pitty_cooldown_scale()
	_last_comment_time = Time.get_ticks_msec() / 1000.0
	var payload: Dictionary = {
		"id": chosen_id,
		"tag": tag,
		"speaker": "PITTY",
		"text": str(chosen_line.get("text", "")),
		"context": context,
	}
	EventBus.pitty_spoke.emit(payload)
	AudioDirector.play_voice_cue("whisper", -9.0)
	return true


func apply_effects(effects: Dictionary) -> void:
	if effects.has("influence"):
		influence = clampf(influence + float(effects["influence"]), 0.0, 100.0)
	if effects.has("balance"):
		balance = clampf(balance + float(effects["balance"]), 0.0, 100.0)
	if effects.has("trust"):
		trust = clampf(trust + float(effects["trust"]), -100.0, 100.0)
	for raw_flag: Variant in effects.get("flags", []):
		StoryFlags.set_flag(str(raw_flag))
	var decision: String = str(effects.get("decision", ""))
	if decision != "":
		GameState.record_decision(decision, true)
	var toast: String = str(effects.get("toast", ""))
	if toast != "":
		EventBus.toast_requested.emit(toast)
	var story_event: String = str(effects.get("event", ""))
	if story_event != "":
		EventBus.story_event.emit(story_event, effects)
	personality_changed.emit(balance, influence, trust)
	EventBus.personality_changed.emit(balance, influence)
	StoryFlags.set_counter("influence", int(round(influence)))
	StoryFlags.set_counter("balance", int(round(balance)))
	StoryFlags.set_counter("trust", int(round(trust)))


func shift(stat: String, delta: float) -> void:
	apply_effects({stat: delta})


func add_trust(delta: float) -> void:
	trust = clampf(trust + delta, -100.0, 100.0)
	personality_changed.emit(balance, influence, trust)


func get_tier() -> String:
	if influence >= 65.0:
		return "PITTY DOMINANT"
	if influence >= 40.0:
		return "BLURRING"
	if balance >= 70.0:
		return "STABLE"
	return "FRACTURED"


func get_control_modifier() -> float:
	## Small passive bonuses when Pitty is trusted: faster takedowns, steadier aim.
	return clampf((influence - 30.0) / 70.0, 0.0, 1.0)


func is_pitty_dominant() -> bool:
	return influence >= 65.0


func on_dialogue_finished(dialogue_id: String, _context: Dictionary) -> void:
	match dialogue_id:
		"ch02_blackout":
			request_comment("blackout_control", {}, true)
		"ch08_final_choice":
			EventBus.story_event.emit("final_choice_made", {"ending": compute_final_direction()})


func compute_final_direction() -> String:
	var final_decision: String = ""
	for decision_id: String in ["final_choice_lenny", "final_choice_pitty", "final_choice_mercer"]:
		if bool(GameState.get_decision(decision_id, false)):
			final_decision = decision_id
			break
	match final_decision:
		"final_choice_pitty":
			return "PITTY"
		"final_choice_mercer":
			return "MERCER"
		"final_choice_lenny":
			return "LENNY"
		_:
			pass
	if influence > balance + 10.0:
		return "PITTY"
	if absf(influence - balance) <= 15.0 and trust >= 10.0:
		return "MERCER"
	return "LENNY"


func _on_player_spotted(_npc_id: String) -> void:
	request_comment("spotted")


func _on_player_lost(_npc_id: String) -> void:
	request_comment("lost")


func _on_npc_neutralized(_npc_id: String) -> void:
	request_comment("takedown")


func _on_noise_emitted(_position: Vector3, loudness: float, _source: String) -> void:
	if loudness > 0.4 and _rng.randf() < 0.35:
		request_comment("noise")


func _on_stamina_changed(current: float, maximum: float) -> void:
	if maximum > 0.0 and current / maximum < 0.2:
		request_comment("low_stamina")


func _on_document_found(_document_id: String) -> void:
	if _rng.randf() < 0.4:
		request_comment("first_document")


func _on_chapter_started(_chapter: int, _title: String) -> void:
	request_comment("chapter_start", {}, true)


func _on_condition_changed(snapshot: Dictionary) -> void:
	if float(snapshot.get("panic", 0.0)) > 80.0:
		request_comment("detection_high")


func reset() -> void:
	influence = 12.0
	balance = 84.0
	trust = 0.0
	_used_lines.clear()
	_cooldown = 0.0
	personality_changed.emit(balance, influence, trust)


func to_dict() -> Dictionary:
	return {
		"influence": influence,
		"balance": balance,
		"trust": trust,
		"used_lines": _used_lines.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	influence = clampf(float(data.get("influence", 12.0)), 0.0, 100.0)
	balance = clampf(float(data.get("balance", 84.0)), 0.0, 100.0)
	trust = clampf(float(data.get("trust", 0.0)), -100.0, 100.0)
	_used_lines = (data.get("used_lines", {}) as Dictionary).duplicate(true)
	personality_changed.emit(balance, influence, trust)
	EventBus.personality_changed.emit(balance, influence)
