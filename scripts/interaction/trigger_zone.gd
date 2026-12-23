class_name TriggerZone
extends Area3D

## Invisible narrative trigger. Levels use it for first-entry beats, ambushes,
## Pitty interjections and chain accidents. Fires once by default.

signal triggered(zone: TriggerZone, body: Node3D)

@export var zone_id: String = "trigger"
@export var one_shot: bool = true
@export var required_flag: String = ""

var _fired: bool = false


func configure(id_value: String, size: Vector3, offset: Vector3 = Vector3.ZERO) -> void:
	zone_id = id_value
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset
	add_child(shape)


func _ready() -> void:
	add_to_group("trigger_zone")
	body_entered.connect(_on_body_entered)
	if GameState.has_world_value(zone_id, "fired"):
		_fired = true


func _on_body_entered(body: Node3D) -> void:
	if _fired or not body.is_in_group("player"):
		return
	if required_flag != "" and not StoryFlags.has_flag(required_flag):
		return
	if one_shot:
		_fired = true
		GameState.set_world_value(zone_id, "fired", true)
	triggered.emit(self, body)


func reset() -> void:
	_fired = false
