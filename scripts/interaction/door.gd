class_name Door
extends Interactable

## Hinged door with a real moving leaf, persistent state, a locked variant, and
## an AI assist so patrolling guards can pass through without teleporting.
## The collider is a dedicated blocker that disables itself when the door opens.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

const KIND_WOOD: String = "wood"
const KIND_STEEL: String = "steel"
const KIND_GLASS: String = "glass"
const KIND_CELL: String = "cell"

@export var door_kind: String = KIND_WOOD
@export var locked: bool = false
@export var required_flag: String = ""
@export var required_item_id: String = ""
@export var locked_message: String = "It won't move. The lock is jammed."
@export var open_angle_degrees: float = 96.0
@export var ai_opens: bool = true

var is_open: bool = false
var frame_yaw: float = 0.0

var _pivot: Node3D
var _leaf: Node3D
var _blocker: StaticBody3D
var _blocker_shape: CollisionShape3D
var _opening: bool = false
var _leaf_material: StandardMaterial3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func configure(
	kind: String, yaw: float, door_id: String, start_locked: bool = false, flag: String = ""
) -> void:
	door_kind = kind
	frame_yaw = yaw
	interaction_id = door_id
	persist_key = door_id
	locked = start_locked
	required_flag = flag


func _ready() -> void:
	super._ready()
	add_to_group("door")
	_rng.seed = hash(interaction_id)
	_build_door()
	_restore_state()


func _build_door() -> void:
	rotation.y = frame_yaw
	_leaf_material = _leaf_material_for_kind()
	var frame_material: Material = Materials.dark_steel()
	NodeUtils.free_children(self)
	var jambs: Node3D = Node3D.new()
	jambs.name = "Frame"
	add_child(jambs)
	Props.box_piece(
		jambs,
		Vector3(0.09, 2.22, 0.16),
		Vector3(-0.49, 1.11, 0.0),
		frame_material,
		Vector3.ZERO,
		true
	)
	Props.box_piece(
		jambs,
		Vector3(0.09, 2.22, 0.16),
		Vector3(0.49, 1.11, 0.0),
		frame_material,
		Vector3.ZERO,
		true
	)
	Props.box_piece(
		jambs, Vector3(1.06, 0.1, 0.18), Vector3(0.0, 2.24, 0.0), frame_material, Vector3.ZERO, true
	)

	_pivot = Node3D.new()
	_pivot.name = "HingePivot"
	_pivot.position = Vector3(-0.46, 0.0, 0.0)
	add_child(_pivot)
	_leaf = Node3D.new()
	_leaf.name = "Leaf"
	_leaf.position = Vector3(0.45, 0.0, 0.0)
	_pivot.add_child(_leaf)
	Props.box_piece(
		_leaf,
		Vector3(0.9, 2.1, 0.055),
		Vector3(0.0, 1.05, 0.0),
		_leaf_material,
		Vector3.ZERO,
		true,
		"DoorLeafPanel"
	)
	Props.box_piece(
		_leaf,
		Vector3(0.9, 0.09, 0.075),
		Vector3(0.0, 0.09, 0.0),
		frame_material,
		Vector3.ZERO,
		true,
		"DoorKickPlate"
	)
	Props.box_piece(
		_leaf,
		Vector3(0.9, 0.06, 0.075),
		Vector3(0.0, 2.02, 0.0),
		frame_material,
		Vector3.ZERO,
		true,
		"DoorTopRail"
	)
	var handle_material: Material = Materials.brushed_steel()
	Props.box_piece(
		_leaf,
		Vector3(0.05, 0.05, 0.16),
		Vector3(0.36, 1.02, 0.0),
		handle_material,
		Vector3.ZERO,
		false,
		"DoorHandle"
	)
	if door_kind == KIND_GLASS:
		var glass: MeshInstance3D = MeshInstance3D.new()
		var glass_mesh: BoxMesh = BoxMesh.new()
		glass_mesh.size = Vector3(0.64, 0.95, 0.02)
		glass.mesh = glass_mesh
		glass.material_override = Materials.dirty_glass()
		glass.position = Vector3(0.0, 1.45, 0.0)
		_leaf.add_child(glass)

	var blocker_body: StaticBody3D = StaticBody3D.new()
	blocker_body.name = "DoorBlocker"
	blocker_body.collision_layer = 1
	blocker_body.collision_mask = 0
	_blocker_shape = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.94, 2.15, 0.14)
	_blocker_shape.shape = box
	_blocker_shape.position = Vector3(0.0, 1.08, 0.0)
	blocker_body.add_child(_blocker_shape)
	add_child(blocker_body)
	_blocker = blocker_body
	add_interaction_shape(Vector3(0.98, 2.2, 0.5), Vector3(0.0, 1.1, 0.0))


func _leaf_material_for_kind() -> StandardMaterial3D:
	match door_kind:
		KIND_STEEL:
			return Materials.rusted_metal()
		KIND_GLASS:
			return Materials.dark_steel()
		KIND_CELL:
			return Materials.chipped_paint()
		_:
			return Materials.old_wood()


func get_prompt(player: Node3D) -> String:
	if locked and not _can_unlock(player):
		if required_item_id != "":
			return "LOCKED — need %s" % required_item_id.capitalize()
		if required_flag != "":
			return "LOCKED — %s" % required_flag.replace("_", " ").to_upper()
		return "LOCKED"
	return "Close door" if is_open else "Open door"


func _can_unlock(_player: Node3D) -> bool:
	if required_item_id != "" and not InventorySystem.has_item(required_item_id):
		return false
	if required_flag != "" and not StoryFlags.has_flag(required_flag):
		return false
	return true


func _on_interact(player: Node3D) -> void:
	if _opening:
		return
	if locked:
		if _can_unlock(player):
			locked = false
			GameState.set_world_value(interaction_id, "locked", false)
			EventBus.toast_requested.emit("The lock gives way.")
			AudioDirector.play_3d("door_locked", global_position, -4.0, 1.1, 18.0)
		else:
			AudioDirector.play_3d("door_locked", global_position, -3.0, 0.9, 18.0)
			EventBus.toast_requested.emit(locked_message)
			AudioDirector.emit_noise(global_position, 0.25, interaction_id)
			return
	_set_open(not is_open, true)


func _set_open(value: bool, by_player: bool) -> void:
	is_open = value
	_opening = true
	GameState.set_world_value(interaction_id, "open", is_open)
	if by_player:
		AudioDirector.play_3d("door_open", global_position, -5.0, _rng.randf_range(0.9, 1.1), 20.0)
		AudioDirector.emit_noise(global_position, 0.42 if not is_open else 0.34, interaction_id)
	var target_angle: float = deg_to_rad(open_angle_degrees) if is_open else 0.0
	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_pivot, "rotation:y", -target_angle, 0.65)
	tween.finished.connect(_on_swing_finished)
	_blocker.collision_layer = 0 if is_open else 1


func _on_swing_finished() -> void:
	_opening = false
	AudioDirector.play_3d("door_close", global_position, -12.0, 1.05, 14.0)


func _restore_state() -> void:
	if GameState.has_world_value(interaction_id, "open"):
		is_open = bool(GameState.get_world_value(interaction_id, "open", false))
	if GameState.has_world_value(interaction_id, "locked"):
		locked = bool(GameState.get_world_value(interaction_id, "locked", locked))
	_pivot.rotation.y = -deg_to_rad(open_angle_degrees) if is_open else 0.0
	_blocker.collision_layer = 0 if is_open else 1


func force_open() -> void:
	if is_open:
		return
	locked = false
	_set_open(true, false)


func ai_open() -> void:
	if locked or is_open or not ai_opens or _opening:
		return
	_set_open(true, false)


func is_blocking() -> bool:
	return not is_open


func _physics_process(_delta: float) -> void:
	if not ai_opens or is_open or locked:
		return
	if Engine.get_physics_frames() % 15 != 0:
		return
	for node: Node in get_tree().get_nodes_in_group("npc"):
		if node is Node3D:
			var npc: Node3D = node as Node3D
			if npc.global_position.distance_to(global_position) < 1.9:
				ai_open()
				return
