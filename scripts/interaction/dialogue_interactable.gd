class_name DialogueInteractable
extends Interactable

## A talk prompt attached to a story NPC. Starts the NPC's dialogue tree and
## refuses to fire while another conversation or a cinematic is running.

@export var speaker_name: String = ""
@export var dialogue_id: String = ""
@export var once_only: bool = false

var npc: Node3D = null
var _used: bool = false


func setup(owner_npc: Node3D, line_id: String, name_text: String) -> void:
	npc = owner_npc
	dialogue_id = line_id
	speaker_name = name_text


func _ready() -> void:
	super._ready()
	add_to_group("dialogue_npc")
	prompt_text = "Talk"
	var body: StaticBody3D = add_interaction_shape(Vector3(1.5, 2.05, 1.5), Vector3(0.0, 1.0, 0.0))
	if body != null:
		body.collision_layer = 8
		body.collision_mask = 0


func get_prompt(_player: Node3D) -> String:
	if _used and once_only:
		return ""
	if speaker_name.is_empty():
		return "Talk"
	return "Speak with %s" % speaker_name


func can_interact(_player: Node3D) -> bool:
	if not enabled or DialogueRunner.is_active():
		return false
	if _used and once_only:
		return false
	if dialogue_id.is_empty():
		return false
	return DialogueDB.has_dialogue(dialogue_id)


func _on_interact(player: Node3D) -> void:
	if npc == null or not is_instance_valid(npc):
		return
	if npc.has_method("start_conversation"):
		var started: bool = bool(npc.call("start_conversation", player))
		if started:
			_used = true
			AudioDirector.play_ui("confirm")
		else:
			EventBus.toast_requested.emit("They have nothing more to say right now")
