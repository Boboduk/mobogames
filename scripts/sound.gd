extends Node

const RATE := 22050
var music := AudioStreamPlayer.new()
var effects := AudioStreamPlayer.new()
var coin: AudioStreamWAV
var crash: AudioStreamWAV

func _ready() -> void:
	add_child(music)
	add_child(effects)
	music.volume_db = -14
	effects.volume_db = -10
	music.stream = make_music()
	coin = make_effect(false)
	crash = make_effect(true)

func settings(music_on: bool, effects_on: bool) -> void:
	if music_on and not music.playing:
		music.play()
	elif not music_on:
		music.stop()
	effects.stream_paused = not effects_on

func play_effect(is_crash: bool, enabled: bool) -> void:
	if enabled:
		effects.stream = crash if is_crash else coin
		effects.play()

func stream_from(samples: PackedByteArray, looping: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size() / 2
	return stream

func square(hz: float, t: float, duty: float) -> float:
	return 1.0 if fposmod(hz * t, 1.0) < duty else -1.0

func make_music() -> AudioStreamWAV:
	var melody := [76, 0, 79, 81, 0, 79, 74, 0, 72, 0, 76, 79, 0, 76, 71, 0,
		74, 0, 77, 81, 0, 77, 72, 0, 71, 74, 76, 0, 74, 71, 67, 0]
	var bass := [45, 41, 38, 43]
	var beat_samples := 3308
	var samples := PackedByteArray()
	samples.resize(melody.size() * beat_samples * 2)
	for step in range(melody.size()):
		var lead := 440.0 * pow(2.0, (melody[step] - 69) / 12.0)
		var low := 440.0 * pow(2.0, (bass[step >> 3] - 69) / 12.0)
		for j in range(beat_samples):
			var t := float(j) / RATE
			var envelope := minf(t * 400.0, 1.0) * maxf(0.0, 1.0 - t * 7.0)
			var sample := square(low, t, 0.5) * 0.15
			if melody[step] != 0:
				sample += square(lead, t, 0.28) * 0.17
			if step % 4 == 0:
				sample += sin(TAU * (95.0 - 180.0 * t) * t) * exp(-35.0 * t) * 0.38
			samples.encode_s16((step * beat_samples + j) * 2, int(sample * envelope * 32767))
	return stream_from(samples, true)

func make_effect(is_crash: bool) -> AudioStreamWAV:
	var duration := 0.42 if is_crash else 0.16
	var count := int(duration * RATE)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 131
	for i in range(count):
		var t := float(i) / RATE
		var decay := pow(1.0 - t / duration, 2.0)
		var wave := square(880.0 if t < 0.056 else 1320.0, t, 0.25)
		if is_crash:
			wave = rng.randf_range(-0.74, 0.74) + square(64.0, t, 0.5) * 0.26
		samples.encode_s16(i * 2, int(wave * decay * 24500))
	return stream_from(samples, false)
