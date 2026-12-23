class_name PlayerStealth
extends Node

## Player-side stealth state: visibility sampling, noise scaling and hiding.
## NPC perception pulls get_visibility(); the HUD pulls get_exposure_label().

@export var sample_interval: float = 0.15

var hidden: bool = false
var visibility: float = 0.0
var noise_scale: float = 1.0
var hide_spot: HideSpot = null

var _player: Node3D
var _condition: PlayerCondition
var _sample_timer: float = 0.0
var _last_speed: float = 0.0


func setup(player_node: Node3D, condition_node: PlayerCondition) -> void:
	_player = player_node
	_condition = condition_node


func _process(delta: float) -> void:
	if _player == null:
		return
	_sample_timer -= delta
	if _sample_timer > 0.0:
		return
	_sample_timer = sample_interval
	var crouching: bool = _player.crouch_amount > 0.6
	var flashlight_on: bool = _player.flashlight_on
	var moving_speed: float = _last_speed
	if _player is CharacterBody3D:
		var body: CharacterBody3D = _player as CharacterBody3D
		moving_speed = MathUtils.flat(body.velocity).length()
	if hidden:
		visibility = 0.03
	else:
		visibility = VisibilityEvaluator.sample(_player, crouching, moving_speed, flashlight_on)
	noise_scale = 0.35 if crouching else 1.0
	if hidden:
		noise_scale *= 0.1


func get_visibility() -> float:
	return visibility


func is_hidden() -> bool:
	return hidden


func set_hidden(value: bool, spot: HideSpot = null) -> void:
	hidden = value
	hide_spot = spot if value else null
	if hidden:
		visibility = 0.03
	if _condition != null:
		_condition.reduce_panic(12.0)


func get_exposure_label() -> String:
	if hidden:
		return "HIDDEN"
	if visibility < 0.35:
		return "SHADOW"
	if visibility < 0.8:
		return "EXPOSED"
	return "LIT"
