class_name BreakerPanel
extends Interactable

## Industrial breaker. Toggling a circuit is one of the core level verbs: kill the
## lights to cross a corridor, restore power to open a shutter, or trip the whole
## grid during the Chapter 1 chain accident.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

@export var circuit_label: String = "LIGHTING"
@export var circuit_id: String = "lighting"
@export var starts_on: bool = true
@export var hazard_locked: bool = false

var grid: ElectricityGrid = null


func configure(
	target_grid: ElectricityGrid, target_circuit: String, label: String, start_on: bool
) -> void:
	grid = target_grid
	circuit_id = target_circuit
	circuit_label = label
	starts_on = start_on


func _ready() -> void:
	super._ready()
	add_to_group("breaker_panel")
	rotation.y = 0.0
	var panel: Node3D = Props.make_emergency_electrical_panel()
	add_child(panel)
	add_interaction_shape(Vector3(0.9, 1.5, 0.5), Vector3(0.0, 1.2, -0.2))
	if grid != null and not GameState.has_world_value(interaction_id, "powered"):
		grid.set_circuit_powered(circuit_id, starts_on)


func get_prompt(_player: Node3D) -> String:
	if hazard_locked:
		return "%s — LIVE HAZARD" % circuit_label
	if grid == null:
		return "%s — NO RESPONSE" % circuit_label
	var powered: bool = grid.is_powered(circuit_id)
	return "%s: %s (switch)" % [circuit_label, "ON" if powered else "OFF"]


func _on_interact(_player: Node3D) -> void:
	if hazard_locked:
		EventBus.toast_requested.emit("The panel is live. Water is running down the conduits.")
		AudioDirector.play_ui("deny")
		return
	if grid == null:
		return
	var next_state: bool = not grid.is_powered(circuit_id)
	grid.set_circuit_powered(circuit_id, next_state)
	GameState.set_world_value(interaction_id, "powered", next_state)
	AudioDirector.play_3d("metal_clang", global_position, -6.0, 1.1, 16.0)
	AudioDirector.play_3d("electrical_buzz", global_position, -9.0, 0.9, 14.0)
	EventBus.toast_requested.emit("%s %s" % [circuit_label, "POWERED" if next_state else "CUT"])
	EventBus.story_event.emit("breaker_toggled", {"circuit": circuit_id, "powered": next_state})
	AudioDirector.emit_noise(global_position, 0.3, interaction_id)


func restore_state() -> void:
	if grid == null:
		return
	if GameState.has_world_value(interaction_id, "powered"):
		grid.set_circuit_powered(
			circuit_id, bool(GameState.get_world_value(interaction_id, "powered", starts_on))
		)
