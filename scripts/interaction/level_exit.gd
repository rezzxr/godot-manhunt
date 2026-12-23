class_name LevelExit
extends Interactable

## Exit point between levels / chapters. Builds its own door frame and sign so a
## level script only has to name the cell and the destination.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

@export var target_level: String = ""
@export var target_spawn_id: String = "start"
@export var completes_chapter: bool = false
@export var required_flag: String = ""
@export var exit_prompt: String = "Move on"
@export var exit_sign_text: String = "EXIT"
@export var complete_objective: String = ""

var _used: bool = false


func _ready() -> void:
	super._ready()
	add_to_group("level_exit")
	if persist_key.is_empty():
		persist_key = "exit_%s_%s" % [target_level, name]
	_build_visual()
	AudioDirector.play_3d(
		"electrical_buzz", global_position + Vector3(0.0, 2.2, 0.0), -26.0, 1.4, 6.0
	)


func _build_visual() -> void:
	var frame: Material = Materials.dark_steel()
	var sign_material: Material = Materials.terminal_glow()
	Props.box_piece(
		self,
		Vector3(0.16, 2.5, 0.2),
		Vector3(-0.95, 1.25, 0.0),
		frame,
		Vector3.ZERO,
		true,
		"ExitFrameL"
	)
	Props.box_piece(
		self,
		Vector3(0.16, 2.5, 0.2),
		Vector3(0.95, 1.25, 0.0),
		frame,
		Vector3.ZERO,
		true,
		"ExitFrameR"
	)
	Props.box_piece(
		self,
		Vector3(2.1, 0.18, 0.2),
		Vector3(0.0, 2.55, 0.0),
		frame,
		Vector3.ZERO,
		true,
		"ExitFrameT"
	)
	Props.box_piece(
		self,
		Vector3(1.76, 0.42, 0.06),
		Vector3(0.0, 2.18, -0.1),
		sign_material,
		Vector3.ZERO,
		false,
		"ExitSign"
	)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "ExitGlow"
	light.light_color = Color(0.35, 1.0, 0.62, 1.0)
	light.light_energy = 0.85
	light.omni_range = 3.6
	light.shadow_enabled = false
	light.add_to_group("dynamic_light")
	add_child(light)
	light.position = Vector3(0.0, 2.1, -0.25)
	add_interaction_shape(Vector3(1.9, 2.3, 1.2), Vector3(0.0, 1.15, 0.0))


func get_prompt(_player: Node3D) -> String:
	if not _is_unlocked():
		return "Locked. %s" % required_flag.replace("_", " ")
	return exit_prompt


func can_interact(_player: Node3D) -> bool:
	return not _used and _is_unlocked() and not target_level.is_empty()


func _is_unlocked() -> bool:
	if required_flag.is_empty():
		return true
	return StoryFlags.has_flag(required_flag)


func _on_interact(player: Node3D) -> void:
	if _used:
		return
	_used = true
	if player is PlayerController:
		(player as PlayerController).set_input_locked(true)
	AudioDirector.play_ui("confirm")
	if not complete_objective.is_empty():
		ObjectiveTracker.complete(complete_objective)
	SaveManager.autosave()
	if completes_chapter:
		ChapterDirector.complete_chapter(target_level)
	else:
		ChapterDirector.go_to_level(target_level, target_spawn_id)
