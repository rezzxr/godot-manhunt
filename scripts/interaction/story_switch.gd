class_name StorySwitch
extends Interactable

## Wall-mounted lever / valve / purge control. Levels listen for the switch id and
## script their own consequence; the switch only owns its state and presentation.

signal switched(switch_id: String, state: bool)

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

@export var switch_id: String = "switch"
@export var label: String = "SERVICE SWITCH"
@export var starts_on: bool = false
@export var requires_flag: String = ""
@export var requires_item: String = ""
@export var one_shot: bool = false

var state: bool = false
var _handle: Node3D
var _lamp: OmniLight3D


func _ready() -> void:
	super._ready()
	add_to_group("story_switch")
	if persist_key.is_empty():
		persist_key = "switch_" + switch_id
	var stored: Variant = GameState.get_world_value(persist_key, null)
	state = bool(stored) if stored != null else starts_on
	_build_visual()


func _build_visual() -> void:
	var plate: Material = Materials.dark_steel()
	var accent: Material = Materials.brushed_steel()
	Props.box_piece(
		self,
		Vector3(0.52, 0.68, 0.18),
		Vector3(0.0, 1.32, 0.0),
		plate,
		Vector3.ZERO,
		true,
		"SwitchPlate"
	)
	Props.box_piece(
		self,
		Vector3(0.42, 0.06, 0.02),
		Vector3(0.0, 1.58, -0.1),
		accent,
		Vector3.ZERO,
		false,
		"SwitchLabel"
	)
	_handle = Node3D.new()
	_handle.name = "SwitchHandle"
	_handle.position = Vector3(0.0, 1.3, -0.14)
	add_child(_handle)
	Props.box_piece(
		_handle,
		Vector3(0.06, 0.26, 0.06),
		Vector3(0.0, -0.08, 0.0),
		accent,
		Vector3.ZERO,
		true,
		"SwitchLever"
	)
	_handle.rotation.x = -0.6 if state else 0.6
	_lamp = OmniLight3D.new()
	_lamp.name = "SwitchLamp"
	_lamp.light_color = Color(0.35, 1.0, 0.5, 1.0) if state else Color(1.0, 0.35, 0.2, 1.0)
	_lamp.light_energy = 0.5
	_lamp.omni_range = 2.4
	_lamp.shadow_enabled = false
	_lamp.add_to_group("dynamic_light")
	add_child(_lamp)
	_lamp.position = Vector3(0.0, 1.55, -0.16)
	add_interaction_shape(Vector3(0.7, 0.9, 0.6), Vector3(0.0, 1.32, 0.0))


func get_prompt(_player: Node3D) -> String:
	if not requires_flag.is_empty() and not StoryFlags.has_flag(requires_flag):
		return "%s (locked)" % label
	if not requires_item.is_empty() and not InventorySystem.has_item(requires_item):
		return "%s (needs %s)" % [label, requires_item.replace("_", " ")]
	var state_text: String = "ON" if state else "OFF"
	return "%s [%s] - switch" % [label, state_text]


func can_interact(_player: Node3D) -> bool:
	if not requires_flag.is_empty() and not StoryFlags.has_flag(requires_flag):
		return false
	if not requires_item.is_empty() and not InventorySystem.has_item(requires_item):
		return false
	return true


func _on_interact(_player: Node3D) -> void:
	if one_shot and state:
		EventBus.toast_requested.emit("The control has already been thrown")
		return
	state = not state
	GameState.set_world_value(persist_key, state)
	_handle.rotation.x = -0.6 if state else 0.6
	if _lamp != null:
		_lamp.light_color = Color(0.35, 1.0, 0.5, 1.0) if state else Color(1.0, 0.35, 0.2, 1.0)
	AudioDirector.play_3d("metal_clang", global_position + Vector3(0.0, 1.2, 0.0), -3.0, 0.9, 16.0)
	AudioDirector.play_3d("electrical_buzz", global_position, -10.0, 1.3, 8.0)
	EventBus.noise_emitted.emit(global_position, 0.35, switch_id)
	EventBus.story_event.emit("switch_used", {"id": switch_id, "state": state})
	switched.emit(switch_id, state)
	EventBus.toast_requested.emit("%s %s" % [label, "engaged" if state else "disengaged"])
