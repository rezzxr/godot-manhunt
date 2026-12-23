class_name DocumentPickup
extends Interactable

## A document lying in the world: clipboard, file folder or taped page. Reading it
## adds it to the archive and opens the reader UI.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

@export var document_id: String = ""
@export var pickup_kind: String = "paper"

var _visual: Node3D


func _ready() -> void:
	super._ready()
	add_to_group("document_pickup")
	if persist_key.is_empty():
		persist_key = "document_" + document_id
	_build_visual()


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "DocumentVisual"
	add_child(_visual)
	var paper: Material = Materials.aged_paper()
	if pickup_kind == "clipboard":
		Props.box_piece(
			_visual,
			Vector3(0.34, 0.02, 0.46),
			Vector3(0.0, 0.0, 0.0),
			Materials.dark_steel(),
			Vector3.ZERO,
			true,
			"Clipboard"
		)
		Props.box_piece(
			_visual,
			Vector3(0.3, 0.01, 0.4),
			Vector3(0.0, 0.015, 0.0),
			paper,
			Vector3.ZERO,
			false,
			"ClipboardPaper"
		)
	else:
		Props.box_piece(
			_visual,
			Vector3(0.32, 0.008, 0.44),
			Vector3(0.0, 0.0, 0.0),
			paper,
			Vector3(0.02, 0.0, 0.03),
			false,
			"PaperStack"
		)
		Props.box_piece(
			_visual,
			Vector3(0.30, 0.006, 0.42),
			Vector3(0.03, 0.012, -0.02),
			paper,
			Vector3(-0.02, 0.15, 0.0),
			false,
			"PaperStack2"
		)
	var marker: StandardMaterial3D = StandardMaterial3D.new()
	marker.albedo_color = Color(0.95, 0.88, 0.62, 1.0)
	marker.emission_enabled = true
	marker.emission = Color(0.95, 0.82, 0.45, 1.0)
	marker.emission_energy_multiplier = 0.6
	Props.box_piece(
		_visual,
		Vector3(0.34, 0.012, 0.02),
		Vector3(0.0, 0.02, -0.2),
		marker,
		Vector3.ZERO,
		false,
		"PaperMarker"
	)
	rotation.y = 0.0
	add_interaction_shape(Vector3(0.6, 0.5, 0.7), Vector3(0.0, 0.15, 0.0))


func get_prompt(_player: Node3D) -> String:
	var title: String = DocumentDB.get_title(document_id)
	if title.is_empty():
		title = "document"
	if DocumentDB.has_document(document_id):
		return "Read: %s" % title
	return "Take: %s" % title


func can_interact(_player: Node3D) -> bool:
	return not document_id.is_empty()


func _on_interact(_player: Node3D) -> void:
	if not DocumentDB.has_document(document_id):
		DocumentDB.collect_document(document_id)
		EventBus.toast_requested.emit("Document filed: %s" % DocumentDB.get_title(document_id))
	AudioDirector.play_3d("paper", global_position, -6.0, 1.0, 12.0)
	DocumentDB.open_document(document_id)
