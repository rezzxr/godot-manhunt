class_name MusicDirector
extends Node

## Adaptive score: a low bed plus a dissonant tension layer whose level follows
## the stealth director. No melody loops, only slow harmonic beds - closer to a
## mid-2000s thriller soundtrack than to a conventional game score.

const Synth = preload("res://scripts/audio/procedural_audio.gd")

const STATE_SILENCE: String = "silence"
const STATE_MENU: String = "menu"
const STATE_EXPLORE: String = "explore"
const STATE_TENSION: String = "tension"
const STATE_FINALE: String = "finale"

const STATE_STREAMS: Dictionary = {
	STATE_MENU: "music_menu",
	STATE_EXPLORE: "music_drone",
	STATE_TENSION: "music_drone",
	STATE_FINALE: "music_finale",
}

const STATE_VOLUMES: Dictionary = {
	STATE_MENU: -16.0,
	STATE_EXPLORE: -24.0,
	STATE_TENSION: -17.0,
	STATE_FINALE: -13.0,
}

var _bed: AudioStreamPlayer
var _tension: AudioStreamPlayer
var _state: String = STATE_SILENCE
var _intensity: float = 0.0
var _fade_tween: Tween = null
var _ducked: bool = false


func _ready() -> void:
	_bed = AudioStreamPlayer.new()
	_bed.name = "MusicBed"
	_bed.bus = "Music"
	_bed.volume_db = -60.0
	add_child(_bed)
	_tension = AudioStreamPlayer.new()
	_tension.name = "MusicTension"
	_tension.bus = "Music"
	_tension.volume_db = -60.0
	_tension.stream = Synth.get_stream("music_tension") as AudioStream
	add_child(_tension)


func get_state() -> String:
	return _state


func set_state(state: String, fade_seconds: float = 3.0) -> void:
	if state == _state:
		return
	_state = state
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	if state == STATE_SILENCE:
		_fade_tween.tween_property(_bed, "volume_db", -60.0, fade_seconds)
		_fade_tween.tween_property(_tension, "volume_db", -60.0, fade_seconds)
		return
	var stream_id: String = str(STATE_STREAMS.get(state, "music_drone"))
	var stream: AudioStream = Synth.get_stream(stream_id) as AudioStream
	if _bed.stream != stream:
		_bed.stream = stream
		_bed.volume_db = -60.0
	if not _bed.playing:
		_bed.play()
	var target_db: float = float(STATE_VOLUMES.get(state, -22.0))
	if _ducked:
		target_db -= 10.0
	_fade_tween.tween_property(_bed, "volume_db", target_db, fade_seconds)
	if state == STATE_TENSION:
		if not _tension.playing:
			_tension.play()
		_fade_tween.tween_property(
			_tension, "volume_db", lerpf(-34.0, -14.0, _intensity), fade_seconds
		)
	else:
		_fade_tween.tween_property(_tension, "volume_db", -60.0, fade_seconds)


func set_intensity(value: float) -> void:
	_intensity = clampf(value, 0.0, 1.0)
	if _state != STATE_TENSION:
		return
	if not _tension.playing:
		_tension.play()
	_tension.volume_db = lerpf(-34.0, -12.0, _intensity)


func duck(ducked: bool) -> void:
	if _ducked == ducked:
		return
	_ducked = ducked
	var target_db: float = float(STATE_VOLUMES.get(_state, -24.0))
	if _ducked:
		target_db -= 10.0
	if _state != STATE_SILENCE:
		create_tween().tween_property(_bed, "volume_db", target_db, 0.8)


func stop() -> void:
	set_state(STATE_SILENCE, 1.5)
