class_name LightingRig
extends RefCounted

## Factory for the practical lights of every level. Each fixture keeps a real
## light source (no fake emissive-only rooms), is registered for the performance
## governor, and can flicker through LightFlicker.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

const GROUP_LIGHT: String = "dynamic_light"


static func ceiling_light(
	parent: Node3D,
	world_position: Vector3,
	energy: float = 1.5,
	light_range: float = 7.5,
	color: Color = Color(0.82, 0.90, 0.86, 1.0),
	flicker: String = "steady",
	shadow: bool = true
) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "CeilingLight"
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.3
	light.shadow_enabled = shadow and SettingsManager.graphics_quality >= QualityPresets.MEDIUM
	light.shadow_bias = 0.06
	light.distance_fade_enabled = true
	light.distance_fade_begin = 28.0
	light.distance_fade_length = 10.0
	light.add_to_group(GROUP_LIGHT)
	parent.add_child(light)
	light.global_position = world_position
	var fixture: Node3D = Props.make_ceiling_fixture(1.15, 0.34)
	fixture.name = "FixtureHousing"
	parent.add_child(fixture)
	fixture.global_position = world_position + Vector3(0.0, 0.12, 0.0)
	if flicker != LightFlicker.STYLE_STEADY:
		LightFlicker.attach(light, flicker, int(world_position.x * 31.0 + world_position.z * 7.0))
	return light


static func wall_light(
	parent: Node3D,
	world_position: Vector3,
	facing_rotation_y: float,
	energy: float = 1.0,
	color: Color = Color(0.95, 0.72, 0.48, 1.0),
	flicker: String = "flicker"
) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "WallLight"
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 5.2
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	light.add_to_group(GROUP_LIGHT)
	parent.add_child(light)
	light.global_position = world_position
	light.rotation.y = facing_rotation_y
	var fixture: Node3D = Props.make_wall_fixture(0.46, 0.24)
	parent.add_child(fixture)
	fixture.global_position = (
		world_position
		+ Vector3(0.0, 0.28, 0.0)
		+ Vector3(sin(facing_rotation_y), 0.0, cos(facing_rotation_y)) * 0.12
	)
	fixture.rotation.y = facing_rotation_y
	if flicker != LightFlicker.STYLE_STEADY:
		LightFlicker.attach(light, flicker)
	return light


static func emergency_light(
	parent: Node3D, world_position: Vector3, rotation_y: float = 0.0
) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "EmergencyLight"
	light.light_color = Color(1.0, 0.22, 0.14, 1.0)
	light.light_energy = 0.9
	light.omni_range = 4.4
	light.omni_attenuation = 1.9
	light.shadow_enabled = false
	light.add_to_group(GROUP_LIGHT)
	parent.add_child(light)
	light.global_position = world_position
	light.rotation.y = rotation_y
	var housing: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.22, 0.30, 0.16)
	housing.mesh = mesh
	housing.material_override = Materials.red_emergency_light_glass()
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(housing)
	housing.global_position = world_position + Vector3(0.0, 0.2, 0.0)
	LightFlicker.attach(light, LightFlicker.STYLE_EMERGENCY)
	return light


static func spotlight(
	parent: Node3D,
	world_position: Vector3,
	target_position: Vector3,
	energy: float = 6.0,
	angle_degrees: float = 42.0,
	color: Color = Color(0.92, 0.94, 0.88, 1.0),
	shadow: bool = true
) -> SpotLight3D:
	var light: SpotLight3D = SpotLight3D.new()
	light.name = "FloodSpot"
	light.light_color = color
	light.light_energy = energy
	light.spot_range = 24.0
	light.spot_angle = angle_degrees
	light.spot_angle_attenuation = 1.4
	light.spot_attenuation = 1.2
	light.shadow_enabled = shadow and SettingsManager.graphics_quality >= QualityPresets.HIGH
	light.add_to_group(GROUP_LIGHT)
	parent.add_child(light)
	light.global_position = world_position
	var flat_direction: Vector3 = target_position - world_position
	if Vector3(flat_direction.x, 0.0, flat_direction.z).length_squared() > 0.0001:
		light.look_at(target_position, Vector3.UP)
	return light


static func outdoor_lamp_post(
	parent: Node3D, world_position: Vector3, yaw: float = 0.0
) -> OmniLight3D:
	var post: Node3D = Props.make_street_floodlight(6.8)
	post.rotation.y = yaw
	parent.add_child(post)
	post.global_position = world_position
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "StreetPool"
	light.light_color = Color(0.72, 0.82, 0.88, 1.0)
	light.light_energy = 3.2
	light.omni_range = 13.0
	light.omni_attenuation = 1.15
	light.shadow_enabled = SettingsManager.graphics_quality >= QualityPresets.HIGH
	light.add_to_group(GROUP_LIGHT)
	parent.add_child(light)
	light.global_position = world_position + Vector3(0.0, 6.4, 0.0)
	LightFlicker.attach(light, LightFlicker.STYLE_STORM)
	return light


static func set_shadows_enabled(light: Light3D, enabled: bool) -> void:
	if light != null:
		light.shadow_enabled = enabled
