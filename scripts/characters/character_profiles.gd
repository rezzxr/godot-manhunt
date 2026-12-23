class_name CharacterProfiles
extends RefCounted

## Appearance and body data for every human in the game. The procedural rig reads
## these dictionaries; when real character meshes are available the same profiles
## keep the gameplay heights, weapon offsets and vest details consistent.

const LENNY: String = "lenny"
const GUARD: String = "guard"
const GUARD_SENIOR: String = "guard_senior"
const RIZOR: String = "rizor"
const CHEN: String = "chen"
const PATIENT: String = "patient"
const ORDERLY: String = "orderly"

const PROFILES: Dictionary = {
	LENNY:
	{
		"display_name": "LENNY",
		"height": 1.78,
		"build": 1.0,
		"skin": Color(0.62, 0.48, 0.39, 1.0),
		"hair": Color(0.16, 0.13, 0.11, 1.0),
		"shirt": Color(0.34, 0.37, 0.38, 1.0),
		"trousers": Color(0.18, 0.20, 0.23, 1.0),
		"shoes": Color(0.09, 0.08, 0.07, 1.0),
		"coat": Color(0.62, 0.63, 0.58, 1.0),
		"has_coat": true,
		"has_vest": false,
		"has_cap": false,
		"has_glasses": false,
		"hair_color_secondary": Color(0.24, 0.20, 0.17, 1.0),
		"voice_pitch": 1.0,
	},
	GUARD:
	{
		"display_name": "PRIVATE SECURITY",
		"height": 1.84,
		"build": 1.12,
		"skin": Color(0.56, 0.43, 0.35, 1.0),
		"hair": Color(0.10, 0.09, 0.08, 1.0),
		"shirt": Color(0.15, 0.19, 0.24, 1.0),
		"trousers": Color(0.11, 0.13, 0.16, 1.0),
		"shoes": Color(0.05, 0.05, 0.05, 1.0),
		"coat": Color(0.10, 0.12, 0.14, 1.0),
		"has_coat": false,
		"has_vest": true,
		"has_cap": true,
		"has_glasses": false,
		"hair_color_secondary": Color(0.15, 0.14, 0.12, 1.0),
		"voice_pitch": 0.88,
	},
	GUARD_SENIOR:
	{
		"display_name": "SECURITY LEAD",
		"height": 1.87,
		"build": 1.16,
		"skin": Color(0.48, 0.36, 0.29, 1.0),
		"hair": Color(0.32, 0.31, 0.28, 1.0),
		"shirt": Color(0.12, 0.16, 0.20, 1.0),
		"trousers": Color(0.10, 0.11, 0.14, 1.0),
		"shoes": Color(0.04, 0.04, 0.04, 1.0),
		"coat": Color(0.08, 0.09, 0.11, 1.0),
		"has_coat": false,
		"has_vest": true,
		"has_cap": true,
		"has_glasses": false,
		"hair_color_secondary": Color(0.28, 0.26, 0.23, 1.0),
		"voice_pitch": 0.8,
	},
	RIZOR:
	{
		"display_name": "DR. RIZOR",
		"height": 1.80,
		"build": 0.96,
		"skin": Color(0.68, 0.56, 0.48, 1.0),
		"hair": Color(0.62, 0.60, 0.56, 1.0),
		"shirt": Color(0.17, 0.17, 0.19, 1.0),
		"trousers": Color(0.13, 0.13, 0.15, 1.0),
		"shoes": Color(0.06, 0.05, 0.05, 1.0),
		"coat": Color(0.78, 0.78, 0.74, 1.0),
		"has_coat": true,
		"has_vest": false,
		"has_cap": false,
		"has_glasses": false,
		"hair_color_secondary": Color(0.55, 0.53, 0.50, 1.0),
		"voice_pitch": 0.92,
	},
	CHEN:
	{
		"display_name": "DR. CHEN",
		"height": 1.70,
		"build": 0.92,
		"skin": Color(0.70, 0.58, 0.47, 1.0),
		"hair": Color(0.08, 0.07, 0.07, 1.0),
		"shirt": Color(0.20, 0.34, 0.33, 1.0),
		"trousers": Color(0.16, 0.19, 0.22, 1.0),
		"shoes": Color(0.07, 0.06, 0.06, 1.0),
		"coat": Color(0.80, 0.80, 0.77, 1.0),
		"has_coat": true,
		"has_vest": false,
		"has_cap": false,
		"has_glasses": true,
		"hair_color_secondary": Color(0.12, 0.11, 0.10, 1.0),
		"voice_pitch": 1.05,
	},
	PATIENT:
	{
		"display_name": "PATIENT",
		"height": 1.72,
		"build": 0.88,
		"skin": Color(0.60, 0.51, 0.45, 1.0),
		"hair": Color(0.24, 0.20, 0.17, 1.0),
		"shirt": Color(0.52, 0.53, 0.48, 1.0),
		"trousers": Color(0.42, 0.44, 0.41, 1.0),
		"shoes": Color(0.14, 0.13, 0.12, 1.0),
		"coat": Color(0.52, 0.53, 0.48, 1.0),
		"has_coat": false,
		"has_vest": false,
		"has_cap": false,
		"has_glasses": false,
		"hair_color_secondary": Color(0.30, 0.26, 0.22, 1.0),
		"voice_pitch": 1.1,
	},
	ORDERLY:
	{
		"display_name": "ORDERLY",
		"height": 1.75,
		"build": 1.02,
		"skin": Color(0.58, 0.47, 0.39, 1.0),
		"hair": Color(0.15, 0.12, 0.1, 1.0),
		"shirt": Color(0.32, 0.39, 0.36, 1.0),
		"trousers": Color(0.24, 0.26, 0.26, 1.0),
		"shoes": Color(0.08, 0.08, 0.07, 1.0),
		"coat": Color(0.45, 0.51, 0.47, 1.0),
		"has_coat": true,
		"has_vest": false,
		"has_cap": false,
		"has_glasses": false,
		"hair_color_secondary": Color(0.2, 0.17, 0.14, 1.0),
		"voice_pitch": 1.0,
	},
}


static func get_profile(profile_id: String) -> Dictionary:
	var key: String = profile_id if PROFILES.has(profile_id) else LENNY
	return (PROFILES[key] as Dictionary).duplicate(true)


static func display_name(profile_id: String) -> String:
	var profile: Dictionary = get_profile(profile_id)
	return str(profile.get("display_name", "UNKNOWN"))


static func height(profile_id: String) -> float:
	return float(get_profile(profile_id).get("height", 1.78))


static func build(profile_id: String) -> float:
	return float(get_profile(profile_id).get("build", 1.0))
