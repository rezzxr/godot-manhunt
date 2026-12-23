class_name InspectObject
extends Interactable

## A non-collectible story prop: a cracked window, a triage board, a pool of
## water under a live conduit. Interacting gives one authored observation, and
## can raise a flag or unlock a Pitty comment.

@export var message: String = "Nothing you can use."
@export var flag_on_inspect: String = ""
@export var pitty_tag: String = ""


func configure(note: String, flag: String = "", tag: String = "") -> void:
	message = note
	flag_on_inspect = flag
	pitty_tag = tag
	prompt_text = "Inspect"


func _ready() -> void:
	super._ready()
	add_to_group("inspect_object")
	add_interaction_shape(Vector3(1.0, 1.6, 0.7), Vector3(0.0, 0.9, 0.0))


func _on_interact(_player: Node3D) -> void:
	EventBus.toast_requested.emit(message)
	AudioDirector.play_3d("paper", global_position, -12.0, 1.0, 10.0)
	if flag_on_inspect != "":
		StoryFlags.set_flag(flag_on_inspect)
	if pitty_tag != "":
		PittyCore.request_comment(pitty_tag, {"source": interaction_id})
