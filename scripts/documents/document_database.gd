extends Node

## Loads every ViJuda document from data/documents, tracks what the player has
## found and read, applies narrative flags and exposes the evidence score used by
## the ending manager. Each document carries its own evidence weight.

signal document_opened(document_id: String)
signal document_closed(document_id: String)

const INDEX_PATH: String = "res://data/documents/index.json"
const DOCUMENT_DIR: String = "res://data/documents/"

const FALLBACK_DOCUMENT: Dictionary = {
	"id": "unknown_document",
	"title": "Illegible Page",
	"chapter": 0,
	"type": "note",
	"author": "unclear",
	"date": "",
	"location": "",
	"evidence_weight": 0,
	"flags": [],
	"pitty_tag": "",
	"summary": "The ink has run. You cannot read it.",
	"text": "The ink has run. You cannot read it.",
}

var documents: Dictionary = {}
var found: Dictionary = {}
var read: Dictionary = {}
var current_document_id: String = ""


func _ready() -> void:
	load_database()


func load_database() -> void:
	documents.clear()
	var index: Dictionary = JsonIO.read_dictionary(INDEX_PATH)
	var file_names: Array = index.get("documents", [])
	for raw_name: Variant in file_names:
		var file_name: String = str(raw_name)
		if file_name == "":
			continue
		var data: Dictionary = JsonIO.read_dictionary(DOCUMENT_DIR + file_name)
		if data.is_empty():
			continue
		var document_id: String = str(data.get("id", ""))
		if document_id == "":
			continue
		documents[document_id] = data
	if documents.is_empty():
		documents[str(FALLBACK_DOCUMENT["id"])] = FALLBACK_DOCUMENT.duplicate(true)
	GameLog.info("Loaded %d documents." % documents.size())


func get_document(document_id: String) -> Dictionary:
	if documents.has(document_id):
		return (documents[document_id] as Dictionary).duplicate(true)
	return FALLBACK_DOCUMENT.duplicate(true)


func get_title(document_id: String) -> String:
	return str(get_document(document_id).get("title", "Untitled"))


func has_document(document_id: String) -> bool:
	return found.has(document_id)


func has_read(document_id: String) -> bool:
	return read.has(document_id)


func collect_document(document_id: String) -> bool:
	if document_id == "" or has_document(document_id):
		return false
	var document: Dictionary = get_document(document_id)
	found[document_id] = true
	read[document_id] = true
	for raw_flag: Variant in document.get("flags", []):
		var flag_name: String = str(raw_flag)
		if flag_name != "":
			StoryFlags.set_flag(flag_name)
	StoryFlags.add_counter("documents_found", 1)
	current_document_id = document_id
	EventBus.document_found.emit(document_id)
	EventBus.document_read.emit(document_id)
	EventBus.toast_requested.emit("Document acquired: %s" % str(document.get("title", "")))
	document_opened.emit(document_id)
	var pitty_tag: String = str(document.get("pitty_tag", ""))
	if pitty_tag != "":
		PittyCore.request_comment(pitty_tag, {"document": document_id})
	AudioDirector.play_ui("confirm")
	return true


func mark_read(document_id: String) -> void:
	if not has_document(document_id):
		return
	read[document_id] = true


func get_found_ids() -> Array[String]:
	var ids: Array[String] = []
	for key: Variant in found.keys():
		ids.append(str(key))
	ids.sort()
	return ids


func get_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for document_id: String in get_found_ids():
		var document: Dictionary = get_document(document_id)
		document["is_read"] = has_read(document_id)
		entries.append(document)
	return entries


func get_chapter_documents(chapter: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for key: Variant in documents.keys():
		var document: Dictionary = get_document(str(key))
		if int(document.get("chapter", 0)) == chapter:
			entries.append(document)
	return entries


func get_evidence_score() -> int:
	var total: int = 0
	for document_id: String in get_found_ids():
		total += int(get_document(document_id).get("evidence_weight", 0))
	for item_id: String in InventorySystem.get_evidence_items():
		total += 1
	return total


func get_total_evidence_score() -> int:
	var total: int = 0
	for key: Variant in documents.keys():
		total += int(get_document(str(key)).get("evidence_weight", 0))
	total += 4
	return maxi(total, 1)


func get_evidence_ratio() -> float:
	return clampf(float(get_evidence_score()) / float(get_total_evidence_score()), 0.0, 1.0)


func get_chapter_evidence_ratio(chapter: int) -> float:
	var maximum: int = 0
	var collected: int = 0
	for raw_document: Variant in get_chapter_documents(chapter):
		var document: Dictionary = raw_document as Dictionary
		var weight: int = int(document.get("evidence_weight", 1))
		maximum += weight
		if has_document(str(document.get("id", ""))):
			collected += weight
	if maximum <= 0:
		return 0.0
	return clampf(float(collected) / float(maximum), 0.0, 1.0)


func open_document(document_id: String) -> void:
	if not has_document(document_id):
		return
	current_document_id = document_id
	document_opened.emit(document_id)


func close_document() -> void:
	if current_document_id == "":
		return
	var closed_id: String = current_document_id
	current_document_id = ""
	mark_read(closed_id)
	document_closed.emit(closed_id)


func reset() -> void:
	found.clear()
	read.clear()
	current_document_id = ""


func to_dict() -> Dictionary:
	return {"found": found.duplicate(true), "read": read.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	found = (data.get("found", {}) as Dictionary).duplicate(true)
	read = (data.get("read", {}) as Dictionary).duplicate(true)
	current_document_id = ""
