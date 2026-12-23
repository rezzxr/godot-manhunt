extends Node

## Dialogue tree loader. Trees are authored in data/dialogue/dialogues.json and
## referenced from levels, story NPCs and chapter transitions by id.

const DATA_PATH: String = "res://data/dialogue/dialogues.json"

var _dialogues: Dictionary = {}


func _ready() -> void:
	load_dialogues()


func load_dialogues() -> void:
	_dialogues.clear()
	var data: Dictionary = JsonIO.read_dictionary(DATA_PATH)
	var trees: Dictionary = data.get("dialogues", {})
	for dialogue_id: Variant in trees.keys():
		var tree: Dictionary = trees[dialogue_id] as Dictionary
		if not tree.has("nodes"):
			continue
		_dialogues[str(dialogue_id)] = tree
	GameLog.info("Loaded %d dialogue trees." % _dialogues.size())


func has_dialogue(dialogue_id: String) -> bool:
	return _dialogues.has(dialogue_id)


func get_dialogue(dialogue_id: String) -> Dictionary:
	if _dialogues.has(dialogue_id):
		return (_dialogues[dialogue_id] as Dictionary).duplicate(true)
	return {}


func get_node_by_id(dialogue_id: String, node_id: String) -> Dictionary:
	var tree: Dictionary = get_dialogue(dialogue_id)
	for raw_node: Variant in tree.get("nodes", []):
		var node: Dictionary = raw_node as Dictionary
		if str(node.get("id", "")) == node_id:
			return node
	return {}


func get_start_node(dialogue_id: String) -> Dictionary:
	var tree: Dictionary = get_dialogue(dialogue_id)
	var nodes: Array = tree.get("nodes", [])
	if nodes.is_empty():
		return {}
	return nodes[0] as Dictionary


func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for dialogue_id: Variant in _dialogues.keys():
		ids.append(str(dialogue_id))
	ids.sort()
	return ids
