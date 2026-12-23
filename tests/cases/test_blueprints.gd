extends RefCounted

## Blueprint geometry and wiring. Mirrors the runtime validator so a bad cell
## fails in CI instead of in a playtest.

const SOLID: String = "#W"
const BLOCKING: String = "TRBSMKCAGHXIEVN"


static func run() -> Array:
	var checks: Array = []
	var levels: Dictionary = LevelBlueprint.get_all()
	checks.append(_check("11 level blueprints", levels.size() == 11, str(levels.size())))
	var registry: Dictionary = LevelRegistry.LEVELS
	checks.append(_check("11 registered levels", registry.size() == 11, str(registry.size())))
	var documents: Dictionary = {}
	for filename: Variant in JsonIO.read_dictionary("res://data/documents/index.json").get(
		"documents", []
	):
		documents[str(filename).replace(".json", "")] = true
	var dialogue_tags: Dictionary = {}
	for line: Variant in JsonIO.read_dictionary("res://data/dialogue/pitty_lines.json").get(
		"lines", []
	):
		dialogue_tags[str((line as Dictionary).get("tag", ""))] = true

	var shapes_ok: bool = true
	var spawns_ok: bool = true
	var documents_ok: bool = true
	var reachable_ok: bool = true
	var exits_ok: bool = true
	var tags_ok: bool = true
	for level_id: Variant in levels.keys():
		var level: Dictionary = levels[level_id] as Dictionary
		checks.append(_check("%s registered" % level_id, registry.has(level_id)))
		var rows: Array = level.get("map", [])
		var width: int = str(rows[0]).length() if not rows.is_empty() else 0
		var spawn_count: int = 0
		for row_value: Variant in rows:
			var row: String = str(row_value)
			if row.length() != width:
				shapes_ok = false
			spawn_count += row.count("P")
		if spawn_count != 1:
			spawns_ok = false
		var start: Vector2i = Vector2i(-1, -1)
		for y: int in rows.size():
			var spawn_column: int = str(rows[y]).find("P")
			if spawn_column >= 0:
				start = Vector2i(spawn_column, y)
		var reachable: Dictionary = _reachable(rows, start)
		for document: Variant in level.get("documents", []):
			var cell: Array = (document as Dictionary).get("cell", []) as Array
			if cell.size() >= 2 and not reachable.has(Vector2i(int(cell[0]), int(cell[1]))):
				reachable_ok = false
		for document: Variant in level.get("documents", []):
			var document_id: String = str((document as Dictionary).get("id", ""))
			if not documents.has(document_id):
				documents_ok = false
			var cell: Array = (document as Dictionary).get("cell", []) as Array
			if not _walkable(rows, cell):
				documents_ok = false
		for exit_data: Variant in level.get("exits", []):
			var target: String = str((exit_data as Dictionary).get("target", ""))
			if not levels.has(target):
				exits_ok = false
		for document_id: Variant in (level.get("document_comments", {}) as Dictionary).keys():
			var tag: String = str((level.get("document_comments", {}) as Dictionary)[document_id])
			if not dialogue_tags.has(tag):
				tags_ok = false
	checks.append(_check("maps are rectangular", shapes_ok))
	checks.append(_check("exactly one spawn per map", spawns_ok))
	checks.append(_check("documents exist and are reachable", documents_ok))
	checks.append(_check("documents reachable on foot", reachable_ok))
	checks.append(_check("exit targets exist", exits_ok))
	checks.append(_check("document pitty tags exist", tags_ok))
	checks.append(_check("first level is ch01_yard", LevelRegistry.FIRST_LEVEL == "ch01_yard"))
	return checks


static func _walkable(rows: Array, cell: Array) -> bool:
	if cell.size() < 2:
		return false
	var x: int = int(cell[0])
	var y: int = int(cell[1])
	if y < 0 or y >= rows.size():
		return false
	var row: String = str(rows[y])
	if x < 0 or x >= row.length():
		return false
	var symbol: String = row.substr(x, 1)
	return not SOLID.contains(symbol) and not BLOCKING.contains(symbol)


static func _reachable(rows: Array, start: Vector2i) -> Dictionary:
	var seen: Dictionary = {}
	if start.x < 0 or rows.is_empty():
		return seen
	var height: int = rows.size()
	var width: int = str(rows[0]).length()
	var queue: Array[Vector2i] = [start]
	seen[start] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for offset: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var next_cell: Vector2i = cell + offset
			if next_cell.x < 0 or next_cell.y < 0 or next_cell.x >= width or next_cell.y >= height:
				continue
			if seen.has(next_cell):
				continue
			var symbol: String = str(rows[next_cell.y]).substr(next_cell.x, 1)
			if SOLID.contains(symbol) or BLOCKING.contains(symbol):
				continue
			seen[next_cell] = true
			queue.append(next_cell)
	return seen


static func _check(name: String, ok: bool, message: String = "") -> Dictionary:
	return {"name": name, "ok": ok, "message": message}
