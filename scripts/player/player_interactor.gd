class_name PlayerInteractor
extends RayCast3D

## Interaction ray from the camera. Finds Interactable ancestors, publishes the
## prompt to the HUD and calls interact() on E. Also gates interaction while the
## player is locked by dialogue, a cinematic or death.

@export var reach: float = 2.7

var player: PlayerController
var focused: Interactable = null
var _last_prompt: String = ""


func _ready() -> void:
	target_position = Vector3(0.0, 0.0, -reach)
	collision_mask = 1 | 4 | 8
	enabled = true
	collide_with_areas = false
	collide_with_bodies = true
	player = get_tree().get_first_node_in_group("player") as PlayerController


func _physics_process(_delta: float) -> void:
	if not enabled:
		return
	force_raycast_update()
	var collider: Object = get_collider()
	var candidate: Interactable = _find_interactable(collider)
	if candidate != focused:
		focused = candidate
		_publish_prompt()
	elif candidate != null and candidate.get_prompt(player) != _last_prompt:
		_publish_prompt()
	if focused == null and _last_prompt != "":
		_last_prompt = ""
		EventBus.interaction_focus_changed.emit("", false)


func _publish_prompt() -> void:
	if focused == null or not is_instance_valid(focused):
		_last_prompt = ""
		EventBus.interaction_focus_changed.emit("", false)
		return
	var available: bool = focused.can_interact(player)
	_last_prompt = focused.get_prompt(player)
	EventBus.interaction_focus_changed.emit(_last_prompt, available)


func get_player() -> Node3D:
	if player == null or not is_instance_valid(player):
		var node: Node = get_tree().get_first_node_in_group("player")
		if node is Node3D:
			player = node as Node3D
	return player


func try_interact() -> bool:
	if get_player() == null or player.input_locked or player.is_dead_state():
		return false
	if DialogueRunner.is_active():
		return false
	if focused == null or not is_instance_valid(focused):
		return false
	if not focused.can_interact(player):
		AudioDirector.play_ui("deny")
		EventBus.toast_requested.emit(focused.get_prompt(player))
		return false
	focused.interact(player)
	return true


func _find_interactable(collider: Object) -> Interactable:
	if collider == null:
		return null
	var node: Node = collider as Node
	var depth: int = 0
	while node != null and depth < 8:
		if node is Interactable:
			var interactable: Interactable = node as Interactable
			if interactable.enabled:
				return interactable
			return null
		node = node.get_parent()
		depth += 1
	return null
