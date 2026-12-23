extends RefCounted

## Character profile table used by HumanoidRig and NpcGuard.


static func run() -> Array:
	var checks: Array = []
	var required: Array[String] = [
		"lenny", "guard", "guard_senior", "rizor", "chen", "patient", "orderly"
	]
	for profile_id: String in required:
		var profile: Dictionary = CharacterProfiles.get_profile(profile_id)
		checks.append(_check("profile %s exists" % profile_id, not profile.is_empty()))
		checks.append(
			_check("profile %s has height" % profile_id, float(profile.get("height", 0.0)) > 1.4)
		)
		checks.append(
			_check("profile %s has a name" % profile_id, str(profile.get("display_name", "")) != "")
		)
	checks.append(
		_check("unknown profile falls back", not CharacterProfiles.get_profile("nobody").is_empty())
	)
	return checks


static func _check(name: String, ok: bool, message: String = "") -> Dictionary:
	return {"name": name, "ok": ok, "message": message}
