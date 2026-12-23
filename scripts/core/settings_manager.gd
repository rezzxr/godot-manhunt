extends Node

## Persistent player settings. Graphics, audio, controls and accessibility values
## are stored in user://settings.cfg and applied to the live viewport/scene.

signal settings_changed
signal graphics_changed(quality_index: int)

const SETTINGS_PATH: String = "user://settings.cfg"

const GRAPHICS_SECTION: String = "graphics"
const AUDIO_SECTION: String = "audio"
const CONTROLS_SECTION: String = "controls"
const INTERFACE_SECTION: String = "interface"

var graphics_quality: int = QualityPresets.HIGH
var window_mode: int = 0
var vsync_enabled: bool = true
var fps_limit: int = 0
var render_scale: float = 1.0
var mouse_sensitivity: float = 0.0024
var invert_y: bool = false
var camera_shake: float = 0.65
var master_volume: float = 0.9
var music_volume: float = 0.65
var ambience_volume: float = 0.8
var sfx_volume: float = 0.85
var voice_volume: float = 1.0
var subtitles_enabled: bool = true
var subtitle_scale: float = 1.0
var hud_scale: float = 1.0
var detection_meter_enabled: bool = true
var brightness: float = 1.0


func _ready() -> void:
	InputActions.ensure_actions()
	load_settings()
	apply_all()


func load_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		apply_defaults()
		return
	graphics_quality = clampi(
		int(config.get_value(GRAPHICS_SECTION, "quality", graphics_quality)), 0, 3
	)
	window_mode = clampi(int(config.get_value(GRAPHICS_SECTION, "window_mode", window_mode)), 0, 2)
	vsync_enabled = bool(config.get_value(GRAPHICS_SECTION, "vsync", vsync_enabled))
	fps_limit = maxi(int(config.get_value(GRAPHICS_SECTION, "fps_limit", fps_limit)), 0)
	render_scale = clampf(
		float(config.get_value(GRAPHICS_SECTION, "render_scale", render_scale)), 0.5, 1.0
	)
	brightness = clampf(
		float(config.get_value(GRAPHICS_SECTION, "brightness", brightness)), 0.6, 1.6
	)
	master_volume = clampf(
		float(config.get_value(AUDIO_SECTION, "master", master_volume)), 0.0, 1.0
	)
	music_volume = clampf(float(config.get_value(AUDIO_SECTION, "music", music_volume)), 0.0, 1.0)
	ambience_volume = clampf(
		float(config.get_value(AUDIO_SECTION, "ambience", ambience_volume)), 0.0, 1.0
	)
	sfx_volume = clampf(float(config.get_value(AUDIO_SECTION, "sfx", sfx_volume)), 0.0, 1.0)
	voice_volume = clampf(float(config.get_value(AUDIO_SECTION, "voice", voice_volume)), 0.0, 1.0)
	mouse_sensitivity = clampf(
		float(config.get_value(CONTROLS_SECTION, "sensitivity", mouse_sensitivity)), 0.0006, 0.008
	)
	invert_y = bool(config.get_value(CONTROLS_SECTION, "invert_y", invert_y))
	camera_shake = clampf(
		float(config.get_value(CONTROLS_SECTION, "shake", camera_shake)), 0.0, 1.5
	)
	subtitles_enabled = bool(config.get_value(INTERFACE_SECTION, "subtitles", subtitles_enabled))
	subtitle_scale = clampf(
		float(config.get_value(INTERFACE_SECTION, "subtitle_scale", subtitle_scale)), 0.75, 1.75
	)
	hud_scale = clampf(
		float(config.get_value(INTERFACE_SECTION, "hud_scale", hud_scale)), 0.75, 1.5
	)
	detection_meter_enabled = bool(
		config.get_value(INTERFACE_SECTION, "detection_meter", detection_meter_enabled)
	)


func apply_defaults() -> void:
	graphics_quality = QualityPresets.HIGH
	window_mode = 0
	vsync_enabled = true
	fps_limit = 0
	render_scale = 1.0
	brightness = 1.0
	mouse_sensitivity = 0.0024
	invert_y = false
	camera_shake = 0.65
	master_volume = 0.9
	music_volume = 0.65
	ambience_volume = 0.8
	sfx_volume = 0.85
	voice_volume = 1.0
	subtitles_enabled = true
	subtitle_scale = 1.0
	hud_scale = 1.0
	detection_meter_enabled = true


func save_settings() -> bool:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(GRAPHICS_SECTION, "quality", graphics_quality)
	config.set_value(GRAPHICS_SECTION, "window_mode", window_mode)
	config.set_value(GRAPHICS_SECTION, "vsync", vsync_enabled)
	config.set_value(GRAPHICS_SECTION, "fps_limit", fps_limit)
	config.set_value(GRAPHICS_SECTION, "render_scale", render_scale)
	config.set_value(GRAPHICS_SECTION, "brightness", brightness)
	config.set_value(AUDIO_SECTION, "master", master_volume)
	config.set_value(AUDIO_SECTION, "music", music_volume)
	config.set_value(AUDIO_SECTION, "ambience", ambience_volume)
	config.set_value(AUDIO_SECTION, "sfx", sfx_volume)
	config.set_value(AUDIO_SECTION, "voice", voice_volume)
	config.set_value(CONTROLS_SECTION, "sensitivity", mouse_sensitivity)
	config.set_value(CONTROLS_SECTION, "invert_y", invert_y)
	config.set_value(CONTROLS_SECTION, "shake", camera_shake)
	config.set_value(INTERFACE_SECTION, "subtitles", subtitles_enabled)
	config.set_value(INTERFACE_SECTION, "subtitle_scale", subtitle_scale)
	config.set_value(INTERFACE_SECTION, "hud_scale", hud_scale)
	config.set_value(INTERFACE_SECTION, "detection_meter", detection_meter_enabled)
	return config.save(SETTINGS_PATH) == OK


func apply_all() -> void:
	_apply_window()
	_apply_graphics()
	_apply_audio()
	settings_changed.emit()


func _apply_window() -> void:
	match window_mode:
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)
	Engine.max_fps = fps_limit if fps_limit > 0 else 0


func _apply_graphics() -> void:
	var viewport: Viewport = get_viewport()
	if viewport != null:
		QualityPresets.apply_to_viewport(viewport, graphics_quality)
		viewport.scaling_3d_scale = render_scale
	for environment_node: Node in get_tree().get_nodes_in_group("environment_provider"):
		if environment_node.has_method("apply_quality"):
			environment_node.call("apply_quality", graphics_quality)
	for governor: Node in get_tree().get_nodes_in_group("performance_governor"):
		if governor.has_method("apply_quality"):
			governor.call("apply_quality", graphics_quality)
	graphics_changed.emit(graphics_quality)


func _apply_audio() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("Ambience", ambience_volume)
	_set_bus_volume("SFX", sfx_volume)
	_set_bus_volume("Voice", voice_volume)


func _set_bus_volume(bus_name: String, linear_volume: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var db: float = -80.0 if linear_volume <= 0.001 else linear_to_db(linear_volume)
	AudioServer.set_bus_volume_db(index, db)
	AudioServer.set_bus_mute(index, linear_volume <= 0.001)


func get_light_budget() -> int:
	return int(QualityPresets.get_preset(graphics_quality)["light_budget"])


func get_particle_scale() -> float:
	return float(QualityPresets.get_preset(graphics_quality)["particles"])


func set_quality(index: int) -> void:
	graphics_quality = clampi(index, 0, 3)
	_apply_graphics()
	save_settings()
	settings_changed.emit()


func set_volume(kind: String, value: float) -> void:
	match kind:
		"master":
			master_volume = clampf(value, 0.0, 1.0)
		"music":
			music_volume = clampf(value, 0.0, 1.0)
		"ambience":
			ambience_volume = clampf(value, 0.0, 1.0)
		"sfx":
			sfx_volume = clampf(value, 0.0, 1.0)
		"voice":
			voice_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	save_settings()
