class_name Interactable
extends Node3D

## Shared contract for every usable object. The player's interaction ray finds
## an ancestor in the "interactable" group and calls these methods, so doors,
## documents, breakers, hide spots and level exits stay completely decoupled.

signal interaction_used(player: Node3D)

@export var interaction_id: String = ""
@export var prompt_text: String = "Use"
@export var enabled: bool = true
@export var noise_loudness: float = 0.0
@export var persist_key: String = ""

var _used_once: bool = false


func _ready() -> void:
	add_to_group("interactable")
	if interaction_id == "":
		interaction_id = "%s_%d" % [name, get_instance_id()]
	if persist_key != "":
		enabled = not GameState.has_world_value(persist_key, "used")


func get_prompt(_player: Node3D) -> String:
	return prompt_text


func can_interact(_player: Node3D) -> bool:
	return enabled and is_inside_tree()


func interact(player: Node3D) -> void:
	if not can_interact(player):
		AudioDirector.play_ui("deny")
		return
	_on_interact(player)
	_used_once = true
	interaction_used.emit(player)
	if interaction_id != "":
		EventBus.interactable_used.emit(interaction_id)
	if noise_loudness > 0.0:
		AudioDirector.emit_noise(global_position, noise_loudness, interaction_id)


func _on_interact(_player: Node3D) -> void:
	# Default feedback for decorative inspectors; subclasses replace this.
	AudioDirector.play_ui("click")


func mark_persisted() -> void:
	if persist_key != "":
		GameState.set_world_value(persist_key, "used", true)


func focus_state(player: Node3D) -> Dictionary:
	return {"prompt": get_prompt(player), "available": can_interact(player)}


func add_interaction_shape(size: Vector3, offset: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "InteractionBody"
	body.collision_layer = 8
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset
	body.add_child(shape)
	add_child(body)
	return body
