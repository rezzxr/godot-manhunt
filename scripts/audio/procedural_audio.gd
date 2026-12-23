class_name ProceduralAudio
extends RefCounted

## Original, fully procedural audio. Every stream is synthesised once at runtime
## (16-bit mono) and cached, so the project ships without third-party samples.
## The palette is deliberately 2006-era: muffled rain, mains hum, tape hiss,
## metal impacts, ventilation and low drones.

const MIX_RATE: int = 22050
const CACHE_LIMIT: int = 48

const KNOWN_STREAMS: Array[String] = [
	"rain",
	"wind",
	"hospital_hum",
	"ventilation",
	"electrical_buzz",
	"generator",
	"city_rumble",
	"server_hum",
	"thunder",
	"heartbeat",
	"breath",
	"footstep_concrete",
	"footstep_tile",
	"footstep_metal",
	"footstep_water",
	"footstep_gravel",
	"door_open",
	"door_close",
	"door_locked",
	"metal_clang",
	"locker",
	"drawer",
	"pickup",
	"paper",
	"glass_break",
	"body_fall",
	"whoosh",
	"impact_flesh",
	"takedown",
	"cloth",
	"ui_click",
	"ui_hover",
	"ui_confirm",
	"ui_deny",
	"whisper",
	"stinger_low",
	"stinger_high",
	"alarm",
	"radio_static",
	"camera_beep",
	"music_drone",
	"music_tension",
	"music_finale",
	"music_menu",
]

static var _cache: Dictionary = {}


static func get_stream(stream_id: String) -> AudioStreamWAV:
	if _cache.has(stream_id):
		return _cache[stream_id] as AudioStreamWAV
	var built: AudioStreamWAV = _build(stream_id)
	if _cache.size() >= CACHE_LIMIT:
		_cache.clear()
	_cache[stream_id] = built
	return built


static func has_stream(stream_id: String) -> bool:
	return KNOWN_STREAMS.has(stream_id)


static func _build(stream_id: String) -> AudioStreamWAV:
	match stream_id:
		"rain":
			return _finish(_rain(4.0, 1.0), true)
		"wind":
			return _finish(_wind(6.0, 0.9), true)
		"hospital_hum":
			return _finish(_hum(3.0, 52.0, 0.10), true)
		"ventilation":
			return _finish(_ventilation(4.0), true)
		"electrical_buzz":
			return _finish(_buzz(2.0), true)
		"generator":
			return _finish(_generator(4.0), true)
		"city_rumble":
			return _finish(_city_rumble(6.0), true)
		"server_hum":
			return _finish(_hum(3.0, 118.0, 0.07), true)
		"thunder":
			return _finish(_thunder(4.5), false)
		"heartbeat":
			return _finish(_heartbeat(1.4), true)
		"breath":
			return _finish(_breath(2.0), false)
		"footstep_concrete":
			return _finish(_step(0.22, 0.45, 0.28), false)
		"footstep_tile":
			return _finish(_step(0.18, 0.6, 0.18), false)
		"footstep_metal":
			return _finish(_step_metal(0.45), false)
		"footstep_water":
			return _finish(_step_water(0.32), false)
		"footstep_gravel":
			return _finish(_step(0.20, 0.8, 0.32), false)
		"door_open":
			return _finish(_creak(0.9, 120.0, 240.0), false)
		"door_close":
			return _finish(_impact(0.35, 90.0, 0.55), false)
		"door_locked":
			return _finish(_impact(0.25, 160.0, 0.4), false)
		"metal_clang":
			return _finish(_clang(0.9), false)
		"locker":
			return _finish(_clang(0.45), false)
		"drawer":
			return _finish(_slide(0.45), false)
		"pickup":
			return _finish(_click_tone(0.16, 420.0, 0.22), false)
		"paper":
			return _finish(_paper(0.55), false)
		"glass_break":
			return _finish(_glass(1.1), false)
		"body_fall":
			return _finish(_impact(0.6, 55.0, 0.6), false)
		"whoosh":
			return _finish(_whoosh(0.38), false)
		"impact_flesh":
			return _finish(_flesh(0.3), false)
		"takedown":
			return _finish(_takedown(1.0), false)
		"cloth":
			return _finish(_whoosh(0.55), false)
		"ui_click":
			return _finish(_click_tone(0.07, 880.0, 0.14), false)
		"ui_hover":
			return _finish(_click_tone(0.045, 1320.0, 0.06), false)
		"ui_confirm":
			return _finish(_confirm(), false)
		"ui_deny":
			return _finish(_deny(), false)
		"whisper":
			return _finish(_whisper(2.4), false)
		"stinger_low":
			return _finish(_stinger(2.8, 92.0, 38.0), false)
		"stinger_high":
			return _finish(_stinger(1.6, 720.0, 210.0), false)
		"alarm":
			return _finish(_alarm(2.0), true)
		"radio_static":
			return _finish(_radio(1.8), false)
		"camera_beep":
			return _finish(_click_tone(0.12, 2100.0, 0.1), false)
		"music_drone":
			return _finish(_chord(16.0, [55.0, 82.5, 110.0, 164.8], 0.05, 0.22), true)
		"music_tension":
			return _finish(_chord(8.0, [58.3, 87.4, 116.5, 174.6], 0.055, 0.9), true)
		"music_finale":
			return _finish(_chord(16.0, [49.0, 73.4, 98.0, 146.8], 0.045, 0.16), true)
		"music_menu":
			return _finish(_chord(14.0, [41.2, 61.7, 82.4, 123.5], 0.04, 0.3), true)
		_:
			return _finish(_click_tone(0.08, 440.0, 0.1), false)


static func _finish(samples: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for index: int in samples.size():
		var value: int = int(clampf(samples[index], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(index * 2, value)
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


static func _make_rng(seed_value: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func _new_buffer(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(int(seconds * MIX_RATE))
	samples.fill(0.0)
	return samples


static func _rain(seconds: float, strength: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(9127)
	var filtered: float = 0.0
	var low: float = 0.0
	for index: int in samples.size():
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.32
		low += (filtered - low) * 0.02
		var drops: float = 0.0
		if rng.randf() < 0.0016:
			drops = (rng.randf() * 2.0 - 1.0) * 0.5
		samples[index] = ((filtered - low * 0.8) * 0.30 + drops) * strength
	return samples


static func _wind(seconds: float, strength: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(4412)
	var brown: float = 0.0
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		brown = clampf(brown + white * 0.02, -1.0, 1.0) * 0.9994
		filtered += (brown - filtered) * 0.08
		var swell: float = 0.6 + 0.4 * sin(time * 0.7) * sin(time * 0.23 + 1.3)
		samples[index] = filtered * swell * 0.55 * strength
	return samples


static func _hum(seconds: float, base_frequency: float, amplitude: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(2201)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var value: float = sin(TAU * base_frequency * time) * 0.6
		value += sin(TAU * base_frequency * 2.0 * time) * 0.25
		value += sin(TAU * base_frequency * 3.0 * time + 0.4) * 0.12
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.3
		value += filtered * 0.08
		samples[index] = value * amplitude
	return samples


static func _ventilation(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(7731)
	var filtered: float = 0.0
	var slow: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.18
		slow = lerpf(slow, 0.5 + 0.5 * sin(time * TAU * 0.22), 0.002)
		samples[index] = filtered * (0.10 + slow * 0.06)
	return samples


static func _buzz(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(3319)
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var pulse: float = 0.5 + 0.5 * signf(sin(TAU * 120.0 * time))
		var value: float = sin(TAU * 120.0 * time) * 0.06
		value += pulse * (rng.randf() * 2.0 - 1.0) * 0.02
		if rng.randf() < 0.0006:
			value += (rng.randf() * 2.0 - 1.0) * 0.4
		samples[index] = value
	return samples


static func _generator(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(6612)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.05
		var value: float = sin(TAU * 38.0 * time) * 0.16
		value += sin(TAU * 76.0 * time + 0.2) * 0.08
		value += filtered * 0.22
		samples[index] = value
	return samples


static func _city_rumble(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(5510)
	var filtered: float = 0.0
	for index: int in samples.size():
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.012
		samples[index] = filtered * 0.5
	return samples


static func _thunder(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(9911)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.04
		var envelope: float = exp(-time * 1.05) * clampf(time * 6.0, 0.0, 1.0)
		var rumble: float = sin(TAU * 31.0 * time) * 0.35 * envelope
		samples[index] = (filtered * 0.85 + rumble) * envelope
	return samples


static func _heartbeat(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var value: float = 0.0
		value += _thump(time, 0.02, 0.16, 58.0, 0.9)
		value += _thump(time, 0.24, 0.14, 46.0, 0.65)
		samples[index] = value
	return samples


static func _thump(
	time: float, start: float, length: float, frequency: float, amplitude: float
) -> float:
	var local: float = time - start
	if local < 0.0 or local > length:
		return 0.0
	var envelope: float = exp(-local * 14.0) * clampf(local / 0.02, 0.0, 1.0)
	return sin(TAU * frequency * local) * envelope * amplitude


static func _breath(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(2841)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.35
		var inhale: float = clampf(sin(time * PI * 0.9), 0.0, 1.0)
		var envelope: float = pow(inhale, 2.0) * (0.55 + 0.45 * sin(time * 3.0))
		samples[index] = filtered * envelope * 0.22
	return samples


static func _step(seconds: float, noise_amount: float, low_amount: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(1422)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.4
		var envelope: float = exp(-time * 26.0)
		var value: float = filtered * noise_amount * envelope
		value += sin(TAU * 72.0 * time) * low_amount * envelope * 1.4
		samples[index] = value
	return samples


static func _step_metal(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(8134)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.5
		var envelope: float = exp(-time * 16.0)
		var ring: float = sin(TAU * 620.0 * time) * 0.18 + sin(TAU * 940.0 * time) * 0.10
		samples[index] = filtered * 0.4 * envelope + ring * envelope
	return samples


static func _step_water(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(4457)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.22
		var envelope: float = exp(-time * 12.0) * clampf(time * 40.0, 0.0, 1.0)
		samples[index] = filtered * envelope * 0.7
	return samples


static func _creak(
	seconds: float, start_frequency: float, end_frequency: float
) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(3141)
	var phase: float = 0.0
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var progress: float = time / seconds
		var frequency: float = lerpf(start_frequency, end_frequency, progress)
		frequency *= 1.0 + sin(time * 27.0) * 0.08
		phase += TAU * frequency / float(MIX_RATE)
		var saw: float = fposmod(phase / TAU, 1.0) * 2.0 - 1.0
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.25
		var envelope: float = sin(progress * PI)
		samples[index] = (saw * 0.16 + filtered * 0.06) * envelope
	return samples


static func _impact(seconds: float, frequency: float, amplitude: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(6211)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.18
		var envelope: float = exp(-time * 18.0)
		var body: float = sin(TAU * frequency * time) * 0.5
		samples[index] = (body + filtered * 0.8) * envelope * amplitude
	return samples


static func _clang(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(7113)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.6
		var envelope: float = exp(-time * 5.5)
		var ring: float = (
			sin(TAU * 412.0 * time) * 0.14
			+ sin(TAU * 733.0 * time) * 0.09
			+ sin(TAU * 1187.0 * time) * 0.05
		)
		samples[index] = (filtered * 0.35 + ring) * envelope
	return samples


static func _slide(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(9110)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.12
		var envelope: float = sin(clampf(time / seconds, 0.0, 1.0) * PI)
		samples[index] = filtered * envelope * 0.55
	return samples


static func _paper(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(1203)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.7
		var rustle: float = 0.5 + 0.5 * sin(time * 34.0 + sin(time * 9.0) * 2.0)
		var envelope: float = 1.0 - absf(time / seconds * 2.0 - 1.0)
		samples[index] = filtered * rustle * envelope * 0.22
	return samples


static func _glass(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(3131)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.75
		var envelope: float = exp(-time * 7.0)
		var value: float = filtered * 0.45 * envelope
		for harmonic: int in 5:
			var frequency: float = 1400.0 + float(harmonic) * 970.0
			value += sin(TAU * frequency * time) * 0.045 * exp(-time * (3.0 + harmonic))
		samples[index] = value
	return samples


static func _click_tone(seconds: float, frequency: float, amplitude: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var envelope: float = exp(-time * 32.0)
		samples[index] = sin(TAU * frequency * time) * envelope * amplitude
	return samples


static func _confirm() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(0.35)
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var first: float = sin(TAU * 660.0 * time) * exp(-time * 18.0)
		var second_time: float = time - 0.12
		var second: float = 0.0
		if second_time > 0.0:
			second = sin(TAU * 990.0 * second_time) * exp(-second_time * 14.0) * 0.7
		samples[index] = (first + second) * 0.18
	return samples


static func _deny() -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(0.4)
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var frequency: float = 300.0 - time * 220.0
		samples[index] = sin(TAU * frequency * time) * exp(-time * 9.0) * 0.16
	return samples


static func _whisper(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(8080)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.32
		var step: float = fposmod(time * 4.2, 1.0)
		var envelope: float = pow(maxf(1.0 - step, 0.0), 1.6)
		var total_envelope: float = sin(clampf(time / seconds, 0.0, 1.0) * PI)
		samples[index] = filtered * envelope * total_envelope * 0.20
	return samples


static func _stinger(
	seconds: float, start_frequency: float, end_frequency: float
) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var phase: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var progress: float = time / seconds
		var frequency: float = lerpf(start_frequency, end_frequency, pow(progress, 0.7))
		phase += TAU * frequency / float(MIX_RATE)
		var envelope: float = sin(clampf(progress * 1.3, 0.0, 1.0) * PI)
		var value: float = sin(phase) * 0.25
		value += sin(phase * 1.503) * 0.12
		value += sin(phase * 0.497) * 0.10
		samples[index] = value * envelope
	return samples


static func _alarm(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var gate: float = 1.0 if fposmod(time, 0.5) < 0.32 else 0.0
		var frequency: float = 720.0 if fposmod(time, 1.0) < 0.5 else 560.0
		samples[index] = sin(TAU * frequency * time) * gate * 0.08
	return samples


static func _radio(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(5015)
	var filtered: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		filtered += (white - filtered) * 0.45
		var squelch: float = 1.0 if sin(time * 2.2) > 0.4 else 0.25
		var tail: float = clampf(1.0 - time / seconds, 0.0, 1.0)
		samples[index] = filtered * squelch * tail * 0.12
	return samples


static func _chord(
	seconds: float, frequencies: Array, amplitude: float, tremolo: float
) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var count: int = frequencies.size()
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var value: float = 0.0
		for voice_index: int in count:
			var frequency: float = float(frequencies[voice_index])
			var detune: float = 1.0 + float(voice_index) * 0.0015
			value += sin(TAU * frequency * detune * time) / float(count)
			value += sin(TAU * frequency * 0.5 * detune * time) * 0.18 / float(count)
		var modulation: float = 1.0 - tremolo * 0.25 * (0.5 + 0.5 * sin(time * 0.8))
		samples[index] = value * amplitude * modulation
	return samples


static func _whoosh(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(4471)
	var low: float = 0.0
	var band: float = 0.0
	for index: int in samples.size():
		var t: float = float(index) / float(samples.size())
		var white: float = rng.randf() * 2.0 - 1.0
		var sweep: float = lerpf(0.24, 0.06, t)
		low += (white - low) * sweep
		band += (low - band) * 0.16
		var envelope: float = sin(PI * pow(t, 0.65))
		samples[index] = band * envelope * 0.75
	return samples


static func _flesh(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(6623)
	var low: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		low += (white - low) * 0.045
		var envelope: float = exp(-time * 22.0)
		var thump: float = sin(TAU * 74.0 * time) * exp(-time * 12.0)
		var slap: float = low * envelope * 1.4
		samples[index] = (thump * 0.42 + slap * 0.5) * 0.9
	return samples


static func _takedown(seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _new_buffer(seconds)
	var rng: RandomNumberGenerator = _make_rng(8812)
	var low: float = 0.0
	var drag: float = 0.0
	for index: int in samples.size():
		var time: float = float(index) / float(MIX_RATE)
		var t: float = time / seconds
		var white: float = rng.randf() * 2.0 - 1.0
		drag += (white - drag) * 0.09
		low += (white - low) * 0.035
		var scuffle: float = drag * sin(PI * clampf(t * 1.4, 0.0, 1.0)) * (1.0 - t) * 0.32
		var impact_time: float = maxf(time - 0.32, 0.0)
		var thud: float = sin(TAU * 62.0 * impact_time) * exp(-impact_time * 11.0)
		var body: float = low * exp(-impact_time * 6.0) * 0.55
		samples[index] = scuffle + (thud * 0.34 + body * 0.4) * (1.0 if time > 0.32 else 0.0)
	return samples
