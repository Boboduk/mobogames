extends Node

const RATE := 22050
var music := AudioStreamPlayer.new()
var pickup := AudioStreamPlayer.new()
var impact := AudioStreamPlayer.new()

func _ready() -> void:
	add_child(music)
	add_child(pickup)
	add_child(impact)
	music.volume_db = -16
	music.stream = preload("res://assets/overdrive.ogg")
	pickup.volume_db = -8
	pickup.max_polyphony = 4
	pickup.stream = make_effect(false)
	impact.volume_db = -10
	impact.stream = make_effect(true)

func settings(music_on: bool, effects_on: bool) -> void:
	if music_on and not music.playing:
		music.play()
	elif not music_on:
		music.stop()
	if not effects_on:
		pickup.stop()
		impact.stop()

func square(hz: float, t: float, duty: float) -> float:
	return 1.0 if fposmod(hz * t, 1.0) < duty else -1.0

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
		var wave := square(1320.0 if t < 0.025 else 1760.0, t, 0.25)
		if is_crash:
			wave = rng.randf_range(-0.74, 0.74) + square(64.0, t, 0.5) * 0.26
		samples.encode_s16(i * 2, int(wave * decay * 24500))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	return stream
