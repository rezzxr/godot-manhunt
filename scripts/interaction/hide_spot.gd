class_name HideSpot
extends Interactable

## A locker, a laundry bin or a nurse station recess. Entering it hides the
## player's silhouette and drops noise to zero, but a searching guard can still
## open it - hiding buys time, it does not grant invulnerability.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

@export var spot_kind: String = "locker"
@export var facing_yaw: float = 0.0

var occupant: Node3D = null
var _door_leaf: Node3D
var _door_tween: Tween


func _ready() -> void:
	super._ready()
	add_to_group("hide_spot")
	rotation.y = facing_yaw
	_build_visual()


func _build_visual() -> void:
	var steel: Material = Materials.dark_steel() if spot_kind == "locker" else Materials.old_wood()
	var accent: Material = Materials.brushed_steel()
	Props.box_piece(
		self,
		Vector3(0.86, 2.05, 0.62),
		Vector3(0.0, 1.025, 0.0),
		steel,
		Vector3.ZERO,
		true,
		"HideBody"
	)
	Props.box_piece(
		self,
		Vector3(0.80, 0.03, 0.56),
		Vector3(0.0, 1.95, 0.0),
		accent,
		Vector3.ZERO,
		true,
		"HideTop"
	)
	for vent_index: int in 4:
		Props.box_piece(
			self,
			Vector3(0.42, 0.018, 0.02),
			Vector3(0.0, 1.58 + float(vent_index) * 0.045, -0.32),
			accent,
			Vector3.ZERO,
			false,
			"VentSlot"
		)
	var pivot: Node3D = Node3D.new()
	pivot.name = "HideDoorPivot"
	pivot.position = Vector3(-0.41, 0.0, -0.32)
	add_child(pivot)
	_door_leaf = Node3D.new()
	_door_leaf.name = "HideDoor"
	_door_leaf.position = Vector3(0.41, 0.0, 0.0)
	pivot.add_child(_door_leaf)
	Props.box_piece(
		_door_leaf,
		Vector3(0.8, 1.98, 0.04),
		Vector3(0.0, 1.02, 0.0),
		steel,
		Vector3.ZERO,
		true,
		"HideDoorPanel"
	)
	Props.box_piece(
		_door_leaf,
		Vector3(0.04, 0.16, 0.06),
		Vector3(0.32, 1.05, -0.02),
		accent,
		Vector3.ZERO,
		false,
		"HideLatch"
	)
	add_interaction_shape(Vector3(0.95, 2.0, 0.8), Vector3(0.0, 1.0, -0.1))


func get_prompt(_player: Node3D) -> String:
	if occupant != null:
		return "Leave hiding place"
	return "Hide inside"


func _on_interact(player: Node3D) -> void:
	if player == null or not player.has_method("enter_hide_spot"):
		return
	if occupant == player:
		player.call("exit_hide_spot")
		_set_door_open(false)
	elif occupant == null:
		occupant = player
		player.call("enter_hide_spot", self)
		_set_door_open(true)


func release_occupant() -> void:
	if occupant != null and is_instance_valid(occupant):
		if occupant.has_method("exit_hide_spot"):
			occupant.call("exit_hide_spot")
	clear_occupant()


func clear_occupant() -> void:
	occupant = null
	_set_door_open(false)


func get_inside_position() -> Vector3:
	return global_position + global_transform.basis * Vector3(0.0, 0.05, 0.06)


func get_outside_position() -> Vector3:
	return global_position + global_transform.basis * Vector3(0.0, 0.05, -0.95)


func _set_door_open(value: bool) -> void:
	AudioDirector.play_3d("locker", global_position, -8.0, 1.0 if value else 0.92, 14.0)
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween()
	_door_tween.set_ease(Tween.EASE_OUT)
	_door_tween.set_trans(Tween.TRANS_CUBIC)
	_door_tween.tween_property(_door_leaf.get_parent(), "rotation:y", 1.25 if value else 0.0, 0.35)
	if value:
		AudioDirector.emit_noise(global_position, 0.2, interaction_id)


func is_player_hidden(player: Node3D) -> bool:
	return occupant == player


func _physics_process(_delta: float) -> void:
	if occupant == null:
		return
	if Engine.get_physics_frames() % 20 != 0:
		return
	for node: Node in get_tree().get_nodes_in_group("npc"):
		if (
			not (node is Node3D)
			or node.has_method("is_neutralized") and bool(node.call("is_neutralized"))
		):
			continue
		var npc: Node3D = node as Node3D
		if npc.global_position.distance_to(global_position) > 1.7:
			continue
		if npc.has_method("get_state_name") and str(npc.call("get_state_name")) == "search":
			if npc.has_method("notify_hide_spot_searched"):
				npc.call("notify_hide_spot_searched", self)
