class_name ElectricityGrid
extends Node

## Circuit model for the asylum basement, the city substation and the Ost Arcues
## server wing. Lights and powered props register on a named circuit; the level
## can cut power to create darkness, or restore it to make a route safe again.

signal circuit_changed(circuit_id: String, powered: bool)

const MASTER_CIRCUIT: String = "master"

var grid_id: String = "grid"
var _circuits: Dictionary = {}
var _master_powered: bool = true


func _ready() -> void:
	add_to_group("electricity_grid")


func register_light(circuit_id: String, light: Node) -> void:
	if light == null:
		return
	var circuit: Dictionary = _circuits.get(circuit_id, {"lights": [], "powered": true})
	var lights: Array = circuit["lights"]
	lights.append(light)
	circuit["lights"] = lights
	_circuits[circuit_id] = circuit
	if light is Light3D:
		var typed_light: Light3D = light as Light3D
		typed_light.visible = _master_powered and bool(circuit["powered"])


func register_circuit(circuit_id: String, powered: bool = true) -> void:
	var circuit: Dictionary = _circuits.get(circuit_id, {"lights": [], "powered": powered})
	circuit["powered"] = powered
	_circuits[circuit_id] = circuit


func is_powered(circuit_id: String) -> bool:
	if not _master_powered:
		return false
	var circuit: Dictionary = _circuits.get(circuit_id, {})
	return bool(circuit.get("powered", true))


func is_master_powered() -> bool:
	return _master_powered


func set_circuit_powered(circuit_id: String, powered: bool) -> void:
	var circuit: Dictionary = _circuits.get(circuit_id, {"lights": [], "powered": true})
	circuit["powered"] = powered
	_circuits[circuit_id] = circuit
	_apply_circuit(circuit_id)
	EventBus.power_state_changed.emit("%s:%s" % [grid_id, circuit_id], powered and _master_powered)
	circuit_changed.emit(circuit_id, powered)


func toggle_circuit(circuit_id: String) -> bool:
	var next_state: bool = not bool(_circuits.get(circuit_id, {}).get("powered", true))
	set_circuit_powered(circuit_id, next_state)
	return next_state


func set_master_power(powered: bool) -> void:
	_master_powered = powered
	for circuit_id: String in _circuits.keys():
		_apply_circuit(circuit_id)
	EventBus.power_state_changed.emit("%s:%s" % [grid_id, MASTER_CIRCUIT], powered)


func _apply_circuit(circuit_id: String) -> void:
	var circuit: Dictionary = _circuits.get(circuit_id, {})
	var allowed: bool = _master_powered and bool(circuit.get("powered", true))
	for entry: Variant in circuit.get("lights", []):
		if entry is Light3D and is_instance_valid(entry):
			var light: Light3D = entry as Light3D
			light.visible = allowed
		elif entry is Node and is_instance_valid(entry):
			var node: Node = entry as Node
			if node.has_method("set_instance_powered"):
				node.call("set_instance_powered", allowed)


func circuit_count() -> int:
	return _circuits.size()


func get_circuit_ids() -> Array[String]:
	var ids: Array[String] = []
	for circuit_id: Variant in _circuits.keys():
		ids.append(str(circuit_id))
	return ids
