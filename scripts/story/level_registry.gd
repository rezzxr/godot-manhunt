class_name LevelRegistry
extends RefCounted

## Central level table. ChapterDirector uses it for transitions, the save system
## for readable slot information, and the level scenes read their own ambience
## and music from it so the data never drifts between files.

const LEVELS: Dictionary = {
	"ch01_yard":
	{
		"scene": "res://scenes/hospital/ch01_yard.tscn",
		"chapter": 1,
		"title": "SORTING POINT",
		"subtitle": "St. Jude Asylum - Overflow Yard",
		"ambience": "asylum_yard",
		"music": "explore",
		"environment": "asylum",
		"indoor": false,
	},
	"ch01_intake":
	{
		"scene": "res://scenes/hospital/ch01_intake.tscn",
		"chapter": 1,
		"title": "SORTING POINT",
		"subtitle": "St. Jude Asylum - Ground Floor",
		"ambience": "asylum_interior",
		"music": "tension",
		"environment": "asylum",
		"indoor": true,
	},
	"ch01_escape":
	{
		"scene": "res://scenes/hospital/ch01_escape.tscn",
		"chapter": 1,
		"title": "SORTING POINT",
		"subtitle": "St. Jude Asylum - East Wing",
		"ambience": "asylum_ward",
		"music": "tension",
		"environment": "asylum",
		"indoor": true,
	},
	"ch02_industrial":
	{
		"scene": "res://scenes/mercer_city/ch02_industrial.tscn",
		"chapter": 2,
		"title": "DRAINS AND INDUSTRIAL DISTRICT",
		"subtitle": "Mercer City - Sector 4 Freight Yard",
		"ambience": "city_industrial",
		"music": "tension",
		"environment": "city",
		"indoor": false,
	},
	"ch02_dispatch":
	{
		"scene": "res://scenes/mercer_city/ch02_dispatch.tscn",
		"chapter": 2,
		"title": "DRAINS AND INDUSTRIAL DISTRICT",
		"subtitle": "Mercer City - Warehouse Dispatch",
		"ambience": "city_alley",
		"music": "tension",
		"environment": "city",
		"indoor": true,
	},
	"ch03_arcues":
	{
		"scene": "res://scenes/ost_arcues/ch03_arcues.tscn",
		"chapter": 3,
		"title": "THE OST ARCUES ARCHIVE",
		"subtitle": "Ost Arcues - East Wing Archive",
		"ambience": "ost_arcues",
		"music": "explore",
		"environment": "lab",
		"indoor": true,
	},
	"ch04_vijuda":
	{
		"scene": "res://scenes/ost_arcues/ch04_vijuda.tscn",
		"chapter": 4,
		"title": "PROJECT VIJUDA",
		"subtitle": "Ost Arcues - Sealed Stack",
		"ambience": "vijuda_lab",
		"music": "tension",
		"environment": "lab",
		"indoor": true,
	},
	"ch05_quarantine":
	{
		"scene": "res://scenes/mercer_city/ch05_quarantine.tscn",
		"chapter": 5,
		"title": "THE QUARANTINE",
		"subtitle": "Mercer City - Quarantine Perimeter",
		"ambience": "storm_finale",
		"music": "tension",
		"environment": "city",
		"indoor": false,
	},
	"ch06_trial_ward":
	{
		"scene": "res://scenes/ost_arcues/ch06_trial_ward.tscn",
		"chapter": 6,
		"title": "THE ORIGINAL ERROR",
		"subtitle": "Ost Arcues - Trial Ward B",
		"ambience": "ost_archive",
		"music": "explore",
		"environment": "lab",
		"indoor": true,
	},
	"ch07_rizor":
	{
		"scene": "res://scenes/ost_arcues/ch07_rizor.tscn",
		"chapter": 7,
		"title": "RIZOR'S DECISION",
		"subtitle": "Ost Arcues - Curator's Annex",
		"ambience": "vijuda_lab",
		"music": "tension",
		"environment": "finale",
		"indoor": true,
	},
	"ch08_mercer":
	{
		"scene": "res://scenes/ost_arcues/ch08_mercer.tscn",
		"chapter": 8,
		"title": "MERCER SYNDROME",
		"subtitle": "Ost Arcues - Annex B Incinerator",
		"ambience": "storm_finale",
		"music": "finale",
		"environment": "finale",
		"indoor": true,
	},
}

const FIRST_LEVEL: String = "ch01_yard"
const MAIN_MENU_SCENE: String = "res://scenes/menus/main_menu.tscn"


static func has_level(level_id: String) -> bool:
	return LEVELS.has(level_id)


static func get_level(level_id: String) -> Dictionary:
	if LEVELS.has(level_id):
		return (LEVELS[level_id] as Dictionary).duplicate(true)
	return {}


static func get_scene_path(level_id: String) -> String:
	return str(get_level(level_id).get("scene", ""))


static func get_chapter(level_id: String) -> int:
	return int(get_level(level_id).get("chapter", 1))


static func get_display_name(level_id: String) -> String:
	var meta: Dictionary = get_level(level_id)
	return "%s - %s" % [str(meta.get("title", level_id)), str(meta.get("subtitle", ""))]


static func get_levels_for_chapter(chapter: int) -> Array[String]:
	var levels: Array[String] = []
	for level_id: Variant in LEVELS.keys():
		if int((LEVELS[level_id] as Dictionary).get("chapter", 0)) == chapter:
			levels.append(str(level_id))
	levels.sort()
	return levels


static func get_next_level(level_id: String) -> String:
	var chapter: int = get_chapter(level_id)
	var chapter_levels: Array[String] = get_levels_for_chapter(chapter)
	var index: int = chapter_levels.find(level_id)
	if index >= 0 and index + 1 < chapter_levels.size():
		return chapter_levels[index + 1]
	return ""
