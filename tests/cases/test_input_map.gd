extends RefCounted

## Input map completeness: every gameplay action must exist after bootstrap.


static func run() -> Array:
	var checks: Array = []
	InputActions.ensure_actions()
	var missing: Array[String] = []
	for action: Variant in InputActions.KEY_BINDINGS.keys():
		if not InputMap.has_action(str(action)):
			missing.append(str(action))
	for action: Variant in InputActions.MOUSE_BINDINGS.keys():
		if not InputMap.has_action(str(action)):
			missing.append(str(action))
	checks.append(_check("all input actions registered", missing.is_empty(), ", ".join(missing)))
	for action: String in [
		"move_forward", "interact", "pause", "quicksave", "quickload", "documents"
	]:
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		checks.append(_check("%s has a binding" % action, not events.is_empty()))
	return checks


static func _check(name: String, ok: bool, message: String = "") -> Dictionary:
	return {"name": name, "ok": ok, "message": message}
