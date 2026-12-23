class_name WeatherSystem
extends Node3D

## Storm system used on the yard, the industrial district and the finale plaza:
## GPU rain, wind drift, lightning flashes feeding the environment sky, and
## scheduled thunder. Amounts scale with the graphics preset.

var intensity: float = 1.0
var _rain: GPUParticles3D
var _lightning: DirectionalLight3D
var _timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _environment: EnvironmentController


func _ready() -> void:
	_rng.randomize()
	_timer = _rng.randf_range(6.0, 16.0)
	_build_rain()
	_build_lightning()
	apply_quality(SettingsManager.graphics_quality)


func configure(storm_intensity: float, environment_controller: EnvironmentController) -> void:
	intensity = clampf(storm_intensity, 0.0, 1.5)
	_environment = environment_controller
	if _rain != null:
		apply_quality(SettingsManager.graphics_quality)


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "RainVolume"
	_rain.amount = 2400
	_rain.lifetime = 1.8
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-45.0, -12.0, -45.0), Vector3(90.0, 34.0, 90.0))
	_rain.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(34.0, 2.0, 34.0)
	process.direction = Vector3(0.16, -1.0, 0.08)
	process.spread = 4.0
	process.initial_velocity_min = 17.0
	process.initial_velocity_max = 26.0
	process.gravity = Vector3(1.4, -11.0, 0.6)
	process.scale_min = 0.55
	process.scale_max = 1.35
	process.color = Color(0.72, 0.82, 0.88, 0.34)
	_rain.process_material = process
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.028, 0.85)
	var rain_material: StandardMaterial3D = StandardMaterial3D.new()
	rain_material.resource_name = "RainStreak"
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rain_material.vertex_color_use_as_albedo = true
	rain_material.albedo_color = Color(0.70, 0.80, 0.88, 0.36)
	rain_material.disable_receive_shadows = true
	quad.material = rain_material
	_rain.draw_pass_1 = quad
	add_child(_rain)
	_rain.position = Vector3(0.0, 14.0, 0.0)


func _build_lightning() -> void:
	_lightning = DirectionalLight3D.new()
	_lightning.name = "LightningFlash"
	_lightning.light_color = Color(0.72, 0.82, 1.0, 1.0)
	_lightning.light_energy = 0.0
	_lightning.shadow_enabled = false
	_lightning.rotation_degrees = Vector3(-52.0, 34.0, 0.0)
	_lightning.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_lightning)


func apply_quality(index: int) -> void:
	if _rain == null:
		return
	var scale: float = SettingsManager.get_particle_scale() * intensity
	_rain.amount = maxi(int(2400.0 * scale), 300)
	_rain.emitting = intensity > 0.05
	if _lightning != null:
		_lightning.shadow_enabled = index >= QualityPresets.ULTRA


func _process(delta: float) -> void:
	if intensity <= 0.05:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = _rng.randf_range(9.0, 26.0)
	_strike()


func _strike() -> void:
	var strength: float = _rng.randf_range(0.4, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(_lightning, "light_energy", 4.5 * strength, 0.05)
	tween.tween_property(_lightning, "light_energy", 0.4 * strength, 0.09)
	tween.tween_property(_lightning, "light_energy", 2.6 * strength, 0.05)
	tween.tween_property(_lightning, "light_energy", 0.0, 0.55)
	if _environment != null:
		_environment.flash_lightning(strength)
	var delay: float = _rng.randf_range(0.6, 2.4)
	var timer: SceneTreeTimer = get_tree().create_timer(delay)
	timer.timeout.connect(_play_thunder.bind(strength))


func _play_thunder(strength: float) -> void:
	AudioDirector.play_2d("thunder", -8.0 + strength * 4.0, _rng.randf_range(0.8, 1.05))
