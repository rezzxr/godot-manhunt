extends Node

## Central audio authority. Owns buses, a 3D SFX pool, UI/voice/stinger players,
## the ambience mix and the adaptive score. All sounds are synthesised in
## procedural_audio.gd; nothing is sampled from an existing game.

const Synth = preload("res://scripts/audio/procedural_audio.gd")
const Ambience = preload("res://scripts/audio/ambience_controller.gd")
const Music = preload("res://scripts/audio/music_director.gd")

const BUS_NAMES: Array[String] = ["Music", "Ambience", "SFX", "Voice"]
const POOL_SIZE: int = 14

const SURFACE_STREAMS: Dictionary = {
	"concrete": "footstep_concrete",
	"tile": "footstep_tile",
	"metal": "footstep_metal",
	"water": "footstep_water",
	"gravel": "footstep_gravel",
	"carpet": "footstep_concrete",
	"wood": "footstep_concrete",
	"asphalt": "footstep_gravel",
}

var ambience: AmbienceController
var music: MusicDirector

var _pool: Array[AudioStreamPlayer3D] = []
var _pool_cursor: int = 0
var _ui_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _stinger_player: AudioStreamPlayer
var _heartbeat_player: AudioStreamPlayer
var _heartbeat_target: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _thunder_enabled: bool = false
var _thunder_timer: float = 14.0


func _ready() -> void:
	_rng.randomize()
	_ensure_buses()
	_create_pool()
	ambience = Ambience.new()
	ambience.name = "AmbienceController"
	add_child(ambience)
	music = Music.new()
	music.name = "MusicDirector"
	add_child(music)
	EventBus.detection_changed.connect(_on_detection_changed)
	EventBus.power_state_changed.connect(_on_power_state_changed)
	set_music_state("explore")


func _process(delta: float) -> void:
	if _heartbeat_player.playing:
		_heartbeat_player.volume_db = lerpf(
			_heartbeat_player.volume_db, _heartbeat_target, delta * 2.5
		)
	if not _thunder_enabled:
		return
	_thunder_timer -= delta
	if _thunder_timer <= 0.0:
		_thunder_timer = _rng.randf_range(16.0, 38.0)
		play_2d("thunder", -4.0)


func _ensure_buses() -> void:
	for bus_name: String in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		var index: int = AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")


func _create_pool() -> void:
	for index: int in POOL_SIZE:
		var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		player.name = "Sfx3D_%02d" % index
		player.bus = "SFX"
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.max_distance = 48.0
		player.unit_size = 6.0
		player.max_db = 3.0
		player.top_level = true
		add_child(player)
		_pool.append(player)
	_ui_player = AudioStreamPlayer.new()
	_ui_player.name = "UiPlayer"
	_ui_player.bus = "SFX"
	add_child(_ui_player)
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoicePlayer"
	_voice_player.bus = "Voice"
	add_child(_voice_player)
	_stinger_player = AudioStreamPlayer.new()
	_stinger_player.name = "StingerPlayer"
	_stinger_player.bus = "Music"
	add_child(_stinger_player)
	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.name = "HeartbeatPlayer"
	_heartbeat_player.bus = "SFX"
	_heartbeat_player.stream = Synth.get_stream("heartbeat") as AudioStream
	_heartbeat_player.volume_db = -60.0
	add_child(_heartbeat_player)


func _next_player() -> AudioStreamPlayer3D:
	for offset: int in POOL_SIZE:
		var index: int = (_pool_cursor + offset) % POOL_SIZE
		var player: AudioStreamPlayer3D = _pool[index]
		if not player.playing:
			_pool_cursor = (index + 1) % POOL_SIZE
			return player
	var fallback: AudioStreamPlayer3D = _pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % POOL_SIZE
	return fallback


func play_3d(
	stream_id: String,
	world_position: Vector3,
	volume_db: float = 0.0,
	pitch: float = 1.0,
	max_distance: float = 40.0
) -> void:
	var stream: AudioStream = Synth.get_stream(stream_id) as AudioStream
	if stream == null:
		return
	var player: AudioStreamPlayer3D = _next_player()
	player.stream = stream
	player.global_position = world_position
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch, 0.4, 2.4)
	player.max_distance = max_distance
	player.play()


func play_2d(stream_id: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = Synth.get_stream(stream_id) as AudioStream
	if stream == null:
		return
	_stinger_player.stream = stream
	_stinger_player.volume_db = volume_db
	_stinger_player.pitch_scale = clampf(pitch, 0.4, 2.4)
	_stinger_player.play()


func play_ui(kind: String = "click") -> void:
	var stream_id: String = "ui_" + kind
	var stream: AudioStream = Synth.get_stream(stream_id) as AudioStream
	_ui_player.stream = stream
	_ui_player.volume_db = -6.0
	_ui_player.pitch_scale = _rng.randf_range(0.97, 1.03)
	_ui_player.play()


func play_voice_cue(stream_id: String = "whisper", volume_db: float = -4.0) -> void:
	var stream: AudioStream = Synth.get_stream(stream_id) as AudioStream
	_voice_player.stream = stream
	_voice_player.volume_db = volume_db
	_voice_player.pitch_scale = 1.0
	_voice_player.play()


func play_stinger(stream_id: String) -> void:
	play_2d(stream_id, -5.0)


func play_footstep(surface: String, world_position: Vector3, loudness: float) -> void:
	var stream_id: String = str(SURFACE_STREAMS.get(surface, "footstep_concrete"))
	var volume: float = linear_to_db(clampf(loudness, 0.05, 1.0)) - 4.0
	play_3d(stream_id, world_position, volume, _rng.randf_range(0.9, 1.08), 24.0)


func emit_noise(world_position: Vector3, loudness: float, source_id: String) -> void:
	EventBus.noise_emitted.emit(world_position, clampf(loudness, 0.0, 1.0), source_id)


func set_ambience(profile: String, fade_seconds: float = 2.5) -> void:
	ambience.set_profile(profile, fade_seconds)


func set_music_state(state: String, fade_seconds: float = 3.0) -> void:
	music.set_state(state, fade_seconds)


func set_tension(intensity: float) -> void:
	music.set_intensity(intensity)


func duck_music(ducked: bool) -> void:
	music.duck(ducked)


func enable_thunder(enabled: bool) -> void:
	_thunder_enabled = enabled
	_thunder_timer = _rng.randf_range(8.0, 20.0)


func set_heartbeat(active: bool, target_db: float = -14.0) -> void:
	if active:
		_heartbeat_target = target_db
		if not _heartbeat_player.playing:
			_heartbeat_player.volume_db = -40.0
			_heartbeat_player.play()
	else:
		_heartbeat_target = -60.0
		_heartbeat_player.stop()


func _on_detection_changed(value: float, threat_state: int) -> void:
	set_tension(clampf(value, 0.0, 1.0))
	if threat_state >= 2:
		set_heartbeat(true, lerpf(-22.0, -8.0, clampf(value, 0.0, 1.0)))
	elif threat_state == 0:
		set_heartbeat(false)


func _on_power_state_changed(_grid_id: String, powered: bool) -> void:
	if not powered:
		play_2d("electrical_buzz", -18.0, 0.7)
