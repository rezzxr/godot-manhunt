class_name AmbienceController
extends Node

## Layer-based ambience. Three looping players are crossfaded whenever the
## level changes its acoustic profile, so rain, ventilation and mains hum can
## coexist without a hard cut.

const Synth = preload("res://scripts/audio/procedural_audio.gd")

const PLAYER_COUNT: int = 3
const SILENT_DB: float = -60.0

const PROFILES: Dictionary = {
	"silence": {"layers": []},
	"asylum_yard":
	{
		"layers":
		[
			{"stream": "rain", "db": -7.0, "pitch": 1.0},
			{"stream": "wind", "db": -12.0, "pitch": 0.92},
			{"stream": "city_rumble", "db": -24.0, "pitch": 0.8},
		],
	},
	"asylum_interior":
	{
		"layers":
		[
			{"stream": "hospital_hum", "db": -14.0, "pitch": 1.0},
			{"stream": "ventilation", "db": -17.0, "pitch": 1.0},
			{"stream": "rain", "db": -26.0, "pitch": 1.0},
		],
	},
	"asylum_basement":
	{
		"layers":
		[
			{"stream": "generator", "db": -14.0, "pitch": 0.9},
			{"stream": "ventilation", "db": -15.0, "pitch": 0.8},
			{"stream": "electrical_buzz", "db": -24.0, "pitch": 1.0},
		],
	},
	"asylum_ward":
	{
		"layers":
		[
			{"stream": "hospital_hum", "db": -17.0, "pitch": 0.94},
			{"stream": "ventilation", "db": -20.0, "pitch": 1.0},
			{"stream": "electrical_buzz", "db": -28.0, "pitch": 1.0},
		],
	},
	"city_industrial":
	{
		"layers":
		[
			{"stream": "rain", "db": -6.0, "pitch": 1.0},
			{"stream": "city_rumble", "db": -13.0, "pitch": 1.0},
			{"stream": "wind", "db": -19.0, "pitch": 0.85},
		],
	},
	"city_alley":
	{
		"layers":
		[
			{"stream": "rain", "db": -10.0, "pitch": 0.95},
			{"stream": "wind", "db": -14.0, "pitch": 1.0},
			{"stream": "electrical_buzz", "db": -30.0, "pitch": 1.0},
		],
	},
	"ost_arcues":
	{
		"layers":
		[
			{"stream": "server_hum", "db": -13.0, "pitch": 1.0},
			{"stream": "ventilation", "db": -19.0, "pitch": 1.0},
			{"stream": "hospital_hum", "db": -26.0, "pitch": 1.0},
		],
	},
	"ost_archive":
	{
		"layers":
		[
			{"stream": "server_hum", "db": -18.0, "pitch": 0.85},
			{"stream": "ventilation", "db": -21.0, "pitch": 0.9},
			{"stream": "electrical_buzz", "db": -29.0, "pitch": 1.0},
		],
	},
	"vijuda_lab":
	{
		"layers":
		[
			{"stream": "server_hum", "db": -11.0, "pitch": 0.72},
			{"stream": "hospital_hum", "db": -19.0, "pitch": 0.8},
			{"stream": "generator", "db": -25.0, "pitch": 1.0},
		],
	},
	"storm_finale":
	{
		"layers":
		[
			{"stream": "rain", "db": -5.0, "pitch": 0.92},
			{"stream": "wind", "db": -9.0, "pitch": 0.78},
			{"stream": "city_rumble", "db": -18.0, "pitch": 0.7},
		],
	},
}

var _players: Array[AudioStreamPlayer] = []
var _current_profile: String = "silence"
var _fade_tween: Tween = null


func _ready() -> void:
	for index: int in PLAYER_COUNT:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "AmbienceLayer%d" % index
		player.bus = "Ambience"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)


func get_profile() -> String:
	return _current_profile


func set_profile(profile_name: String, fade_seconds: float = 2.5) -> void:
	if profile_name == _current_profile:
		return
	var profile: Dictionary = PROFILES.get(profile_name, PROFILES["silence"]) as Dictionary
	var layers: Array = profile.get("layers", [])
	_current_profile = profile_name
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	for index: int in PLAYER_COUNT:
		var player: AudioStreamPlayer = _players[index]
		if index >= layers.size():
			_fade_tween.tween_property(player, "volume_db", SILENT_DB, fade_seconds)
			continue
		var layer: Dictionary = layers[index] as Dictionary
		var stream_id: String = str(layer.get("stream", ""))
		var target_db: float = float(layer.get("db", -12.0))
		var pitch: float = float(layer.get("pitch", 1.0))
		var stream: AudioStream = Synth.get_stream(stream_id) as AudioStream
		if player.stream != stream:
			player.stream = stream
			player.volume_db = SILENT_DB
		player.pitch_scale = pitch
		if not player.playing:
			player.play()
		_fade_tween.tween_property(player, "volume_db", target_db, fade_seconds)


func stop_all(fade_seconds: float = 1.5) -> void:
	set_profile("silence", fade_seconds)
