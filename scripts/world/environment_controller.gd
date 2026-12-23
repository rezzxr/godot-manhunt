class_name EnvironmentController
extends WorldEnvironment

## Builds the atmospheric environment in code: storm sky, fog layers, SSAO,
## filmic tonemapping and a restrained grade. Quality presets toggle the
## expensive parts without touching the readable parts of the image.

const THEME_ASYLUM: String = "asylum"
const THEME_CITY: String = "city"
const THEME_LAB: String = "lab"
const THEME_BASEMENT: String = "basement"
const THEME_FINALE: String = "finale"

var theme: String = THEME_ASYLUM
var indoor: bool = true
var base_brightness: float = 1.0

var _sky_material: ProceduralSkyMaterial
var _environments: Array[Environment] = []


func _ready() -> void:
	add_to_group("environment_provider")
	build_environment()


func configure(theme_name: String, is_indoor: bool) -> void:
	theme = theme_name
	indoor = is_indoor
	if is_inside_tree():
		build_environment()


func build_environment() -> void:
	var new_environment: Environment = Environment.new()
	new_environment.resource_name = "MercerEnvironment_%s" % theme
	_sky_material = ProceduralSkyMaterial.new()
	_sky_material.sky_top_color = Color(0.012, 0.019, 0.026, 1.0)
	_sky_material.sky_horizon_color = Color(0.055, 0.075, 0.088, 1.0)
	_sky_material.ground_bottom_color = Color(0.008, 0.010, 0.012, 1.0)
	_sky_material.ground_horizon_color = Color(0.045, 0.055, 0.062, 1.0)
	_sky_material.sky_curve = 0.18
	_sky_material.ground_curve = 0.12
	_sky_material.sun_angle_max = 12.0
	_sky_material.sky_energy_multiplier = 0.55
	_sky_material.use_debanding = true
	var sky: Sky = Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	new_environment.sky = sky

	new_environment.background_mode = Environment.BG_SKY
	new_environment.background_energy_multiplier = 0.65 if not indoor else 0.35
	new_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	new_environment.ambient_light_sky_contribution = 0.55
	new_environment.ambient_light_color = Color(0.30, 0.36, 0.40, 1.0)
	new_environment.ambient_light_energy = 0.75 if indoor else 0.95
	new_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	new_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	new_environment.tonemap_exposure = 1.15
	new_environment.tonemap_white = 6.0

	new_environment.ssao_enabled = true
	new_environment.ssao_radius = 1.35
	new_environment.ssao_intensity = 2.1
	new_environment.ssao_power = 1.55
	new_environment.ssao_detail = 0.6
	new_environment.ssao_horizon = 0.06
	new_environment.ssao_sharpness = 0.9
	new_environment.ssao_light_affect = 0.18
	new_environment.ssao_ao_channel_affect = 0.35

	new_environment.ssil_enabled = false
	new_environment.sdfgi_enabled = false

	new_environment.glow_enabled = true
	new_environment.glow_intensity = 0.42
	new_environment.glow_strength = 1.05
	new_environment.glow_bloom = 0.06
	new_environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	new_environment.glow_hdr_threshold = 1.05
	new_environment.glow_hdr_scale = 1.6

	new_environment.fog_enabled = true
	new_environment.fog_light_color = Color(0.16, 0.21, 0.24, 1.0)
	new_environment.fog_light_energy = 0.6
	new_environment.fog_sun_scatter = 0.18
	new_environment.fog_density = 0.010 if indoor else 0.016
	new_environment.fog_aerial_perspective = 0.25
	new_environment.fog_sky_affect = 0.15
	new_environment.fog_height = 3.0
	new_environment.fog_height_density = 0.06

	new_environment.volumetric_fog_enabled = true
	new_environment.volumetric_fog_density = 0.012 if indoor else 0.008
	new_environment.volumetric_fog_albedo = Color(0.42, 0.48, 0.50, 1.0)
	new_environment.volumetric_fog_emission = Color(0.012, 0.020, 0.022, 1.0)
	new_environment.volumetric_fog_emission_energy = 0.2
	new_environment.volumetric_fog_gi_inject = 0.0
	new_environment.volumetric_fog_anisotropy = 0.25
	new_environment.volumetric_fog_length = 56.0
	new_environment.volumetric_fog_detail_spread = 2.2
	new_environment.volumetric_fog_ambient_inject = 0.2
	new_environment.volumetric_fog_sky_affect = 0.12
	new_environment.volumetric_fog_temporal_reprojection_enabled = true
	new_environment.volumetric_fog_temporal_reprojection_amount = 0.85

	new_environment.adjustment_enabled = true
	new_environment.adjustment_brightness = 1.0
	new_environment.adjustment_contrast = 1.12
	new_environment.adjustment_saturation = 0.86

	_apply_theme(new_environment)
	environment = new_environment
	_environments = [new_environment]
	apply_quality(SettingsManager.graphics_quality)
	apply_brightness(SettingsManager.brightness)


func _apply_theme(target: Environment) -> void:
	match theme:
		THEME_CITY:
			target.ambient_light_color = Color(0.24, 0.31, 0.38, 1.0)
			target.ambient_light_energy = 0.9
			target.fog_light_color = Color(0.14, 0.19, 0.25, 1.0)
			target.fog_density = 0.012 if indoor else 0.019
			target.adjustment_saturation = 0.8
		THEME_LAB:
			target.ambient_light_color = Color(0.28, 0.36, 0.38, 1.0)
			target.ambient_light_energy = 0.62
			target.fog_light_color = Color(0.15, 0.22, 0.23, 1.0)
			target.adjustment_contrast = 1.16
		THEME_BASEMENT:
			target.ambient_light_color = Color(0.20, 0.24, 0.23, 1.0)
			target.ambient_light_energy = 0.5
			target.fog_density = 0.018
			target.fog_light_color = Color(0.12, 0.16, 0.16, 1.0)
		THEME_FINALE:
			target.ambient_light_color = Color(0.22, 0.28, 0.34, 1.0)
			target.fog_light_color = Color(0.17, 0.23, 0.28, 1.0)
			target.volumetric_fog_emission = Color(0.02, 0.035, 0.04, 1.0)
			target.adjustment_saturation = 0.9
		_:
			pass


func apply_quality(index: int) -> void:
	if environment == null:
		return
	QualityPresets.apply_to_environment(environment, index)
	var preset: Dictionary = QualityPresets.get_preset(index)
	environment.fog_density = (
		(0.010 if indoor else 0.016)
		if bool(preset["volumetric_fog"])
		else (0.014 if indoor else 0.022)
	)
	environment.ssao_radius = 1.35 if index >= QualityPresets.HIGH else 1.7
	environment.glow_intensity = 0.42 if index >= QualityPresets.MEDIUM else 0.3
	environment.volumetric_fog_length = 56.0 if index >= QualityPresets.ULTRA else 42.0


func apply_brightness(value: float) -> void:
	base_brightness = clampf(value, 0.5, 1.8)
	if environment == null:
		return
	environment.adjustment_brightness = base_brightness


func set_fog_density(density: float) -> void:
	if environment != null:
		environment.fog_density = clampf(density, 0.0, 0.1)


func set_ambient_energy(value: float) -> void:
	if environment != null:
		environment.ambient_light_energy = maxf(value, 0.05)


func flash_lightning(intensity: float = 1.0) -> void:
	if _sky_material == null:
		return
	var tween: Tween = create_tween()
	_sky_material.sky_energy_multiplier = 0.55
	tween.tween_property(_sky_material, "sky_energy_multiplier", 0.55 + 2.4 * intensity, 0.06)
	tween.tween_property(_sky_material, "sky_energy_multiplier", 1.4 * intensity, 0.08)
	tween.tween_property(_sky_material, "sky_energy_multiplier", 0.55, 0.55)
