class_name CharacterAnimator
extends Node

## Gameplay-driven animation state machine on top of HumanoidRig. Owns footstep
## cadence, surface queries, action layering and the hidden/downed switches.

const IDLE: String = "idle"
const WALK: String = "walk"
const RUN: String = "run"
const CROUCH: String = "crouch"

@export var use_footsteps: bool = true
@export var footstep_noise_scale: float = 1.0

var rig: HumanoidRig
var actor: CharacterBody3D
var state_name: String = IDLE

var _distance_accumulator: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _hidden: bool = false


func _ready() -> void:
	_rng.randomize()


func setup(rig_node: HumanoidRig, actor_node: CharacterBody3D) -> void:
	rig = rig_node
	actor = actor_node


func update_locomotion(
	delta: float,
	speed: float,
	max_speed: float,
	crouching: bool,
	grounded: bool,
	look_direction: Vector3 = Vector3.ZERO
) -> void:
	if rig == null:
		return
	rig.set_locomotion(speed, max_speed, crouching, grounded)
	if look_direction.length_squared() > 0.01:
		rig.set_look_direction(look_direction, 0.7)
	var ratio: float = clampf(speed / maxf(max_speed, 0.1), 0.0, 1.0)
	if crouching:
		state_name = CROUCH
	elif ratio > 0.55:
		state_name = RUN
	elif ratio > 0.05:
		state_name = WALK
	else:
		state_name = IDLE
	if not use_footsteps or not grounded or _hidden:
		return
	_distance_accumulator += speed * delta
	var stride: float = lerpf(0.78, 1.15, ratio) if not crouching else 0.62
	if _distance_accumulator < stride:
		return
	_distance_accumulator = 0.0
	_emit_step(ratio, crouching)


func _emit_step(ratio: float, crouching: bool) -> void:
	if actor == null:
		return
	var surface: String = _surface_under_actor()
	var loudness: float = 0.12 if crouching else lerpf(0.32, 0.85, ratio)
	loudness *= footstep_noise_scale
	AudioDirector.play_footstep(surface, actor.global_position, loudness * 0.85)
	if loudness > 0.1:
		EventBus.noise_emitted.emit(actor.global_position, clampf(loudness, 0.05, 1.0), actor.name)


func _surface_under_actor() -> String:
	var level: Node = get_tree().get_first_node_in_group("gameplay_level")
	if level != null and level.has_method("get_surface_at"):
		return str(level.call("get_surface_at", actor.global_position))
	return "concrete"


func play_action(action_name: String, duration: float = 0.6) -> void:
	if rig != null:
		rig.play_action(action_name, duration)


func set_hidden(value: bool) -> void:
	_hidden = value
	if rig != null:
		rig.set_body_visible(not value)


func set_look_target(direction: Vector3) -> void:
	if rig != null:
		rig.set_look_direction(direction, 1.0)


func set_down(value: bool, fall_direction: Vector3 = Vector3.ZERO) -> void:
	if rig != null:
		rig.set_downed(value, fall_direction)
