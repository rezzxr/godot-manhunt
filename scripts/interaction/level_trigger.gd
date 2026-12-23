class_name LevelTrigger
extends Area3D

## Invisible story trigger. Levels use it for dialogue cues, checkpoints and
## scripted moments. Masked to the player layer only.

signal triggered(trigger_id: String)

@export var trigger_id: String = "trigger"
@export var once: bool = true
@export var trigger_size: Vector3 = Vector3(3.2, 2.6, 3.2)

var _consumed: bool = false


func _ready() -> void:
	monitoring = true
	collision_layer = 0
	collision_mask = 2
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = trigger_size
	shape.shape = box
	shape.position = Vector3(0.0, trigger_size.y * 0.5, 0.0)
	add_child(shape)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _consumed:
		return
	if not (body is PlayerController):
		return
	_consumed = true
	triggered.emit(trigger_id)
	EventBus.story_event.emit("level_trigger", {"id": trigger_id})
	if once:
		monitoring = false


func reset_trigger() -> void:
	_consumed = false
	monitoring = true
