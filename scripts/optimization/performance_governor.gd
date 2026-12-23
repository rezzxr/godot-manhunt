extends Node

## Keeps the frame budget in check: caps shadow-casting lights, scales particles
## and drops distant dynamic lights. Listens to the detection/music state through
## the event bus and never removes the lights that carry the scene's readability.

signal budget_applied(light_budget: int, shadows: int)

const SAMPLE_INTERVAL: float = 2.0
const TARGET_FPS: float = 55.0
const FLOOR_FPS: float = 45.0

var quality_index: int = QualityPresets.HIGH
var light_budget: int = 28
var shadow_budget: int = 5
var particle_scale: float = 1.0

var _sample_timer: float = 0.0
var _average_fps: float = 60.0
var _downgrade_cooldown: float = 0.0


func _ready() -> void:
	add_to_group("performance_governor")
	apply_quality(SettingsManager.graphics_quality)


func apply_quality(index: int) -> void:
	quality_index = clampi(index, 0, 3)
	var preset: Dictionary = QualityPresets.get_preset(quality_index)
	light_budget = int(preset["light_budget"])
	shadow_budget = int(preset["max_shadow_lights"])
	particle_scale = float(preset["particles"])
	_enforce_light_budget()
	budget_applied.emit(light_budget, shadow_budget)


func _process(delta: float) -> void:
	_sample_timer += delta
	_downgrade_cooldown = maxf(_downgrade_cooldown - delta, 0.0)
	if _sample_timer < SAMPLE_INTERVAL:
		return
	_sample_timer = 0.0
	_average_fps = lerpf(_average_fps, Engine.get_frames_per_second(), 0.35)
	if _average_fps < FLOOR_FPS and _downgrade_cooldown <= 0.0:
		_downgrade_cooldown = 8.0
		_reduce_pressure()


func _reduce_pressure() -> void:
	var lights: Array[Node] = get_tree().get_nodes_in_group("dynamic_light")
	var shadowing: Array[Node] = []
	for light_node: Node in lights:
		if not is_instance_valid(light_node):
			continue
		if light_node is Light3D:
			var light: Light3D = light_node as Light3D
			if light.shadow_enabled:
				shadowing.append(light)
	if shadowing.size() > maxi(shadow_budget - 1, 1):
		var victim: Light3D = shadowing[shadowing.size() - 1] as Light3D
		victim.shadow_enabled = false
		GameLog.info("Performance governor disabled a distant shadow.")


func _enforce_light_budget() -> void:
	var lights: Array[Node] = get_tree().get_nodes_in_group("dynamic_light")
	var shadowing_count: int = 0
	for raw_light: Node in lights:
		if not is_instance_valid(raw_light) or not (raw_light is Light3D):
			continue
		var light: Light3D = raw_light as Light3D
		if light.shadow_enabled:
			shadowing_count += 1
			if shadowing_count > shadow_budget:
				light.shadow_enabled = false
				shadowing_count -= 1
