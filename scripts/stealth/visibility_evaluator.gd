class_name VisibilityEvaluator
extends RefCounted

## Samples the level's practical lights to estimate how exposed the player is.
## Crouching, standing still, entering shadow and switching off the flashlight all
## reduce the score; this is what NPC eyes actually use.

const SAMPLE_INTERVAL: float = 0.15


static func sample(player: Node3D, crouching: bool, speed: float, flashlight_on: bool) -> float:
	if player == null or not player.is_inside_tree():
		return 0.0
	var light_level: float = 0.0
	var sample_position: Vector3 = player.global_position + Vector3(0.0, 1.1, 0.0)
	var lights: Array[Node] = player.get_tree().get_nodes_in_group("dynamic_light")
	for raw_light: Node in lights:
		if not (raw_light is Light3D) or not raw_light.is_inside_tree():
			continue
		var light: Light3D = raw_light as Light3D
		if not light.visible:
			continue
		var contribution: float = 0.0
		if light is OmniLight3D:
			var omni: OmniLight3D = light as OmniLight3D
			var distance: float = omni.global_position.distance_to(sample_position)
			if distance < omni.omni_range:
				contribution = (1.0 - distance / omni.omni_range) * omni.light_energy * 0.9
		elif light is SpotLight3D:
			var spot: SpotLight3D = light as SpotLight3D
			var offset: Vector3 = sample_position - spot.global_position
			var distance: float = offset.length()
			if distance < spot.spot_range:
				var forward: Vector3 = -spot.global_transform.basis.z
				var angle: float = rad_to_deg(forward.angle_to(offset.normalized()))
				if angle < spot.spot_angle:
					contribution = (1.0 - distance / spot.spot_range) * spot.light_energy * 0.75
		light_level += contribution
	light_level = clampf(light_level, 0.0, 2.4)
	var ambient_floor: float = 0.22
	var exposure: float = clampf(ambient_floor + light_level, 0.0, 1.6)
	var posture_factor: float = 0.62 if crouching else 1.0
	var motion_factor: float = lerpf(0.7, 1.0, clampf(speed / 4.0, 0.0, 1.0))
	var flashlight_factor: float = 1.35 if flashlight_on else 1.0
	return clampf(exposure * posture_factor * motion_factor * flashlight_factor, 0.0, 1.8)


static func detection_rate(
	visibility: float, distance: float, field_of_view_bonus: float = 1.0
) -> float:
	var distance_factor: float = clampf(1.0 - distance / 24.0, 0.15, 1.0)
	return clampf(visibility * distance_factor * field_of_view_bonus, 0.02, 1.6)
