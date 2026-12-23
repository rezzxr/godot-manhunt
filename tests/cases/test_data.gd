extends RefCounted

## Content-level invariants: every record the story references exists and is
## internally consistent. These run before any scene is loaded.


static func run() -> Array:
	var checks: Array = []
	var json: Dictionary = JsonIO.read_dictionary("res://data/documents/index.json")
	checks.append(_check("document index present", not json.is_empty()))
	var documents: Array = json.get("documents", [])
	checks.append(_check("33 documents indexed", documents.size() == 33, str(documents.size())))
	var titles: int = 0
	for filename: Variant in documents:
		var document: Dictionary = JsonIO.read_dictionary("res://data/documents/%s" % str(filename))
		if not document.is_empty() and str(document.get("title", "")) != "":
			titles += 1
	checks.append(
		_check(
			"every document has a title",
			titles == documents.size(),
			"%d/%d" % [titles, documents.size()]
		)
	)

	var chapters: Dictionary = JsonIO.read_dictionary("res://data/story/chapters.json")
	checks.append(_check("8 chapters", (chapters.get("chapters", []) as Array).size() == 8))
	var endings: Dictionary = JsonIO.read_dictionary("res://data/story/endings.json")
	checks.append(_check("3 endings", (endings.get("endings", []) as Array).size() == 3))

	var dialogue_data: Dictionary = JsonIO.read_dictionary("res://data/dialogue/dialogues.json")
	var dialogues: Dictionary = dialogue_data.get("dialogues", {})
	checks.append(_check("13 dialogue trees", dialogues.size() == 13, str(dialogues.size())))
	var starts_ok: bool = true
	for dialogue_id: Variant in dialogues.keys():
		var dialogue: Dictionary = dialogues[dialogue_id] as Dictionary
		var has_start: bool = false
		for node: Variant in dialogue.get("nodes", []):
			if str((node as Dictionary).get("id", "")) == "start":
				has_start = true
		if not has_start:
			starts_ok = false
	checks.append(_check("every dialogue has a start node", starts_ok))

	var pitty: Dictionary = JsonIO.read_dictionary("res://data/dialogue/pitty_lines.json")
	var tags: Dictionary = {}
	for line: Variant in pitty.get("lines", []):
		tags[str((line as Dictionary).get("tag", ""))] = true
	checks.append(_check("46 pitty tags", tags.size() == 46, str(tags.size())))

	var items: Dictionary = JsonIO.read_dictionary("res://data/items/items.json")
	checks.append(_check("18 items", (items.get("items", []) as Array).size() == 18))
	return checks


static func _check(name: String, ok: bool, message: String = "") -> Dictionary:
	return {"name": name, "ok": ok, "message": message}
