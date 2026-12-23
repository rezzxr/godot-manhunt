class_name LightFlicker
extends Node

## Per-fixture behaviour: steady, unstable tube, dying ballast, emergency pulse.
## Never fully blacks out a room for long - the light always returns, which keeps
## the level readable while still feeling electrical and cheap.

const STYLE_STEADY: String = "steady"
const STYLE_FLICKER: String = "flicker"
const STYLE_DYING: String = "dying"
const STYLE_EMERGENCY: String = "emergency"
const STYLE_STORM: String = "storm"

var light: Light3D
var style: String = STYLE_FLICKER
var base_energy: float = 1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _phase: float = 0.0
var _event_timer: float = 0.0
var _flicker_curve: float = 1.0
var _buzz_timer: float = 3.0


static func attach(
	target: Light3D, flicker_style: String = STYLE_STEADY, seed_value: int = 0
) -> LightFlicker:
	if target == null:
		return null
	var controller: LightFlicker = LightFlicker.new()
	controller.name = "Flicker"
	controller.light = target
	controller.style = flicker_style
	controller.base_energy = target.light_energy
	controller._rng.seed = seed_value if seed_value != 0 else int(target.get_instance_id())
	controller._phase = controller._rng.randf() * TAU
	controller._event_timer = controller._rng.randf_range(2.0, 9.0)
	target.add_child(controller)
	return controller


func _ready() -> void:
	set_process(style != STYLE_STEADY)


func _process(delta: float) -> void:
	if light == null or not is_instance_valid(light) or not light.visible:
		return
	_phase += delta
	_event_timer -= delta
	_buzz_timer -= delta
	match style:
		STYLE_FLICKER:
			_flicker(delta, 0.16, 0.18)
		STYLE_DYING:
			_flicker(delta, 0.55, 0.06)
		STYLE_STORM:
			_flicker(delta, 0.35, 0.10)
		STYLE_EMERGENCY:
			_pulse()
		_:
			light.light_energy = base_energy
	if _event_timer <= 0.0:
		_event_timer = _rng.randf_range(3.5, 12.0)
		if style != STYLE_STEADY:
			_flicker_curve = _rng.randf_range(0.05, 0.35)
	if _buzz_timer <= 0.0 and style != STYLE_STEADY:
		_buzz_timer = _rng.randf_range(6.0, 18.0)
		if light.is_inside_tree():
			AudioDirector.play_3d(
				"electrical_buzz", light.global_position, -26.0, _rng.randf_range(0.85, 1.15), 12.0
			)


func _flicker(delta: float, depth: float, _sputter_seconds: float) -> void:
	var wobble: float = 0.5 + 0.5 * sin(_phase * 11.0 + sin(_phase * 3.7) * 2.4)
	_flicker_curve = move_toward(_flicker_curve, 1.0, delta * 1.8)
	var gate: float = 1.0
	if _flicker_curve < 0.5:
		var sputter: float = sin(_phase * 47.0) * sin(_phase * 13.0)
		gate = 1.0 if sputter > -0.2 else 0.25
	light.light_energy = base_energy * lerpf(1.0, 0.35 + wobble * 0.4, depth) * gate


func _pulse() -> void:
	var pulse: float = 0.55 + 0.45 * sin(_phase * 2.6)
	light.light_energy = base_energy * pulse


func restore() -> void:
	_flicker_curve = 1.0
	if light != null and is_instance_valid(light):
		light.light_energy = base_energy
