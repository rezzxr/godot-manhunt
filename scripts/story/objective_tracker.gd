extends Node

## Objective system. Levels add objectives by id; anything can report progress.
## The HUD renders the active list and the current headline objective.

const STATUS_ACTIVE: int = 0
const STATUS_COMPLETE: int = 1
const STATUS_FAILED: int = 2

var objectives: Dictionary = {}
var _order: Array[String] = []


func add_objective(
	objective_id: String,
	title: String,
	description: String = "",
	target: int = 1,
	optional: bool = false
) -> void:
	if objective_id == "":
		return
	if objectives.has(objective_id):
		return
	objectives[objective_id] = {
		"id": objective_id,
		"title": title,
		"description": description,
		"current": 0,
		"target": maxi(target, 1),
		"status": STATUS_ACTIVE,
		"optional": optional,
	}
	_order.append(objective_id)
	EventBus.objective_added.emit(objective_id)
	EventBus.story_event.emit("objective_added", {"id": objective_id, "title": title})


func has_objective(objective_id: String) -> bool:
	return objectives.has(objective_id)


func get_objective(objective_id: String) -> Dictionary:
	if objectives.has(objective_id):
		return (objectives[objective_id] as Dictionary).duplicate(true)
	return {}


func set_progress(objective_id: String, current: int) -> void:
	if not objectives.has(objective_id):
		return
	var objective: Dictionary = objectives[objective_id]
	if int(objective["status"]) != STATUS_ACTIVE:
		return
	var target: int = int(objective["target"])
	objective["current"] = clampi(current, 0, target)
	objectives[objective_id] = objective
	EventBus.objective_progress.emit(objective_id, int(objective["current"]), target)
	if int(objective["current"]) >= target:
		complete(objective_id)


func increment(objective_id: String, amount: int = 1) -> void:
	if not objectives.has(objective_id):
		return
	var objective: Dictionary = objectives[objective_id]
	set_progress(objective_id, int(objective["current"]) + amount)


func complete(objective_id: String) -> void:
	if not objectives.has(objective_id):
		return
	var objective: Dictionary = objectives[objective_id]
	if int(objective["status"]) == STATUS_COMPLETE:
		return
	objective["status"] = STATUS_COMPLETE
	objective["current"] = int(objective["target"])
	objectives[objective_id] = objective
	EventBus.objective_completed.emit(objective_id)
	EventBus.toast_requested.emit("OBJECTIVE COMPLETE: %s" % str(objective["title"]))
	PittyCore.request_comment("objective_complete")
	StoryFlags.add_counter("objectives_completed", 1)


func fail(objective_id: String) -> void:
	if not objectives.has(objective_id):
		return
	var objective: Dictionary = objectives[objective_id]
	objective["status"] = STATUS_FAILED
	objectives[objective_id] = objective
	EventBus.objective_failed.emit(objective_id)


func is_complete(objective_id: String) -> bool:
	return int(get_objective(objective_id).get("status", STATUS_ACTIVE)) == STATUS_COMPLETE


func is_active(objective_id: String) -> bool:
	return int(get_objective(objective_id).get("status", STATUS_ACTIVE)) == STATUS_ACTIVE


func get_active_objectives() -> Array[Dictionary]:
	var active: Array[Dictionary] = []
	for objective_id: String in _order:
		if (
			objectives.has(objective_id)
			and int((objectives[objective_id] as Dictionary)["status"]) == STATUS_ACTIVE
		):
			active.append((objectives[objective_id] as Dictionary).duplicate(true))
	return active


func get_all_objectives() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for objective_id: String in _order:
		if objectives.has(objective_id):
			all.append((objectives[objective_id] as Dictionary).duplicate(true))
	return all


func get_headline() -> String:
	var active: Array[Dictionary] = get_active_objectives()
	if active.is_empty():
		return ""
	var first: Dictionary = active[0]
	var line: String = str(first.get("title", ""))
	if int(first.get("target", 1)) > 1:
		line += "  (%d/%d)" % [int(first["current"]), int(first["target"])]
	return line


func get_completed_count() -> int:
	var total: int = 0
	for objective_id: String in objectives.keys():
		if int((objectives[objective_id] as Dictionary)["status"]) == STATUS_COMPLETE:
			total += 1
	return total


func clear_all() -> void:
	objectives.clear()
	_order.clear()


func reset() -> void:
	clear_all()


func to_dict() -> Dictionary:
	return {"objectives": objectives.duplicate(true), "order": _order.duplicate()}


func from_dict(data: Dictionary) -> void:
	clear_all()
	var stored: Dictionary = data.get("objectives", {})
	for objective_id: Variant in stored.keys():
		objectives[str(objective_id)] = (stored[objective_id] as Dictionary).duplicate(true)
	for raw_id: Variant in data.get("order", []):
		_order.append(str(raw_id))
