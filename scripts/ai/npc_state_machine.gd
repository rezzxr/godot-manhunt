class_name NpcStateMachine
extends RefCounted

## Explicit transition table for hostile NPC behaviour. Keeping the table in one
## place makes the AI debuggable: any illegal jump is rejected and logged instead
## of silently corrupting the behaviour tree.

const STATE_IDLE: int = 0
const STATE_PATROL: int = 1
const STATE_SUSPICIOUS: int = 2
const STATE_INVESTIGATE: int = 3
const STATE_ALERT: int = 4
const STATE_SEARCH: int = 5
const STATE_RETURN: int = 6
const STATE_TALKING: int = 7
const STATE_NEUTRALIZED: int = 8

const STATE_NAMES: Dictionary = {
	STATE_IDLE: "idle",
	STATE_PATROL: "patrol",
	STATE_SUSPICIOUS: "suspicious",
	STATE_INVESTIGATE: "investigate",
	STATE_ALERT: "alert",
	STATE_SEARCH: "search",
	STATE_RETURN: "return",
	STATE_TALKING: "talking",
	STATE_NEUTRALIZED: "neutralized",
}

const TRANSITIONS: Dictionary = {
	STATE_IDLE: [STATE_PATROL, STATE_SUSPICIOUS, STATE_INVESTIGATE, STATE_ALERT, STATE_TALKING],
	STATE_PATROL:
	[STATE_IDLE, STATE_SUSPICIOUS, STATE_INVESTIGATE, STATE_ALERT, STATE_RETURN, STATE_TALKING],
	STATE_SUSPICIOUS: [STATE_PATROL, STATE_INVESTIGATE, STATE_ALERT, STATE_RETURN],
	STATE_INVESTIGATE: [STATE_SEARCH, STATE_RETURN, STATE_ALERT, STATE_PATROL],
	STATE_ALERT: [STATE_SEARCH, STATE_RETURN, STATE_NEUTRALIZED, STATE_PATROL],
	STATE_SEARCH: [STATE_ALERT, STATE_RETURN, STATE_PATROL],
	STATE_RETURN: [STATE_PATROL, STATE_IDLE, STATE_ALERT, STATE_SUSPICIOUS],
	STATE_TALKING: [STATE_IDLE, STATE_PATROL],
	STATE_NEUTRALIZED: [STATE_NEUTRALIZED],
}

var state: int = STATE_IDLE
var previous_state: int = STATE_IDLE
var transition_count: int = 0


func can_transition(to_state: int) -> bool:
	if to_state == state:
		return false
	var allowed: Array = TRANSITIONS.get(state, [])
	return allowed.has(to_state)


func transition(to_state: int, force: bool = false) -> bool:
	if to_state == state:
		return false
	if not force and not can_transition(to_state):
		GameLog.debug("Rejected NPC transition %s -> %s" % [get_state_name(), name_of(to_state)])
		return false
	previous_state = state
	state = to_state
	transition_count += 1
	return true


func is_hostile_state() -> bool:
	return state == STATE_ALERT or state == STATE_INVESTIGATE or state == STATE_SEARCH


func is_searching() -> bool:
	return state == STATE_ALERT or state == STATE_SEARCH or state == STATE_INVESTIGATE


func get_state_name() -> String:
	return name_of(state)


static func name_of(value: int) -> String:
	return str(STATE_NAMES.get(value, "idle"))


func reset() -> void:
	state = STATE_IDLE
	previous_state = STATE_IDLE
	transition_count = 0
