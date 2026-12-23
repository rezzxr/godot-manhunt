class_name Keypad
extends Interactable

## Access keypad. The player never types a random number: the code has to be
## learned from a story document first, which keeps investigation valuable.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

@export var known_code_flag: String = ""
@export var stored_code: String = "409B"
@export var access_label: String = "SECURE WING"

var linked_door: Door = null
var _status_material: StandardMaterial3D


func configure(door: Door, code_flag: String, label: String) -> void:
	linked_door = door
	known_code_flag = code_flag
	access_label = label


func _ready() -> void:
	super._ready()
	add_to_group("keypad")
	var housing: MeshInstance3D = MeshInstance3D.new()
	var housing_mesh: BoxMesh = BoxMesh.new()
	housing_mesh.size = Vector3(0.34, 0.46, 0.09)
	housing.mesh = housing_mesh
	housing.material_override = Materials.dark_steel()
	housing.position = Vector3(0.0, 1.3, 0.0)
	add_child(housing)
	for row: int in 4:
		for column: int in 3:
			Props.box_piece(
				self,
				Vector3(0.055, 0.045, 0.02),
				Vector3(-0.09 + float(column) * 0.09, 1.42 - float(row) * 0.07, -0.055),
				Materials.brushed_steel(),
				Vector3.ZERO,
				false,
				"KeyCap"
			)
	var status: MeshInstance3D = MeshInstance3D.new()
	var status_mesh: BoxMesh = BoxMesh.new()
	status_mesh.size = Vector3(0.26, 0.035, 0.015)
	status.mesh = status_mesh
	_status_material = StandardMaterial3D.new()
	_status_material.albedo_color = Color(0.15, 0.35, 0.18, 1.0)
	_status_material.emission_enabled = true
	_status_material.emission = Color(0.2, 0.9, 0.3, 1.0)
	_status_material.emission_energy_multiplier = 1.2
	status.material_override = _status_material
	status.position = Vector3(0.0, 1.47, -0.055)
	add_child(status)
	add_interaction_shape(Vector3(0.5, 0.7, 0.4), Vector3(0.0, 1.3, -0.15))
	if linked_door != null and known_code_flag != "" and StoryFlags.has_flag(known_code_flag):
		linked_door.locked = false


func get_prompt(_player: Node3D) -> String:
	if known_code_flag == "":
		return "Enter code"
	if StoryFlags.has_flag(known_code_flag):
		if linked_door != null and linked_door.locked:
			return "Key in %s" % stored_code
		return "%s — UNLOCKED" % access_label
	return "Enter code (unknown)"


func _on_interact(_player: Node3D) -> void:
	if known_code_flag == "":
		return
	if not StoryFlags.has_flag(known_code_flag):
		AudioDirector.play_ui("deny")
		EventBus.toast_requested.emit("The keypad wants four digits. You don't know them yet.")
		return
	AudioDirector.play_ui("confirm")
	AudioDirector.play_3d("camera_beep", global_position, -6.0, 1.2, 12.0)
	if _status_material != null:
		_status_material.emission = Color(0.25, 1.0, 0.35, 1.0)
	if linked_door != null:
		linked_door.locked = false
		GameState.set_world_value(linked_door.interaction_id, "locked", false)
	EventBus.toast_requested.emit("%s unlocked." % access_label)
	EventBus.story_event.emit("keypad_unlocked", {"access": access_label})
	AudioDirector.emit_noise(global_position, 0.15, interaction_id)
