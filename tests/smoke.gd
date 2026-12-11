extends SceneTree

const Main = preload("res://scripts/main.gd")
const Track = preload("res://scripts/track.gd")
const Scene = preload("res://scenes/main.tscn")
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func tap_button(at: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = at
	press.pressed = true
	root.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)

func run() -> void:
	var game := Scene.instantiate() as Main
	game.save_path = "user://neon-racing-smoke-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	check(game.state == Main.State.MENU, "Main menu did not open")
	check(game.sound.music.stream.get_length() > 4.0, "Music did not synthesize")

	tap_button(Vector2(160, 517))
	check(game.state == Main.State.SETTINGS, "Settings button did not open")
	var was_enabled := game.effects_on
	tap_button(Vector2(160, 345))
	check(game.effects_on != was_enabled, "Effect toggle did not respond")
	tap_button(Vector2(160, 345))
	tap_button(Vector2(160, 423))
	tap_button(Vector2(160, 390))
	check(game.state == Main.State.RACE, "Play button did not start a race")
	tap_button(Vector2(270, 550))
	check(game.target_lane == 2, "Right-side tap did not change lanes")
	tap_button(Vector2(80, 550))
	check(game.target_lane == 1, "Left-side tap did not change lanes")
	tap_button(Vector2(320, 40))
	check(game.state == Main.State.PAUSE, "Pause button did not open")
	tap_button(Vector2(160, 307))
	check(game.state == Main.State.RACE, "Resume did not restore the race")

	game.effects_on = false
	game.sound.settings(false, false)
	game.rng.seed = 123456
	game.update_race(1.0 / 60.0)
	check(game.objects.size() >= 4, "First wave did not spawn")
	var wave_count := 0
	var last_wave := -1.0
	for tick in range(60 * 76):
		var next_coin := INF
		var steer_to := game.target_lane
		for object in game.objects:
			var ahead: float = object.at - game.distance
			if object.kind == 0 and ahead > 0.0 and ahead < next_coin:
				next_coin = ahead
				steer_to = object.lane
		if next_coin < 122.0:
			game.target_lane = steer_to
		game.update_race(1.0 / 60.0)
		if game.state != Main.State.RACE:
			check(false, "Following the coin trail crashed at tick %d" % tick)
			break
		if game.next_wave != last_wave:
			wave_count += 1
			last_wave = game.next_wave
	check(wave_count > 60 and game.coins > 100, "Endless waves and coin collection did not continue")
	check(game.speed == 355.0, "Difficulty ramp did not reach its cap")
	check(game.score > 2500, "Distance and coin score did not accumulate")

	game.objects.clear()
	game.objects.append({"at": game.distance, "lane": game.target_lane, "kind": 1, "skin": 0})
	game.player_x = Track.center(game.distance) + Track.LANES[game.target_lane]
	game.update_race(1.0 / 60.0)
	check(game.state == Main.State.CRASH and game.particles.size() >= 58, "Crash did not trigger effects")
	game._physics_process(0.71)
	check(game.state == Main.State.OVER, "Result screen did not open")
	var saved := ConfigFile.new()
	check(saved.load(game.save_path) == OK and game.score in saved.get_value("race", "scores", []),
		"Score was not persisted")
	tap_button(Vector2(160, 375))
	check(game.state == Main.State.RACE and game.coins == 0 and game.score == 0, "Retry did not reset the race")
	game.show_screen(Main.State.MENU)
	tap_button(Vector2(160, 459))
	check(game.state == Main.State.RECORDS, "Records button did not open")
	game.sound.music.stop()
	game.sound.effects.stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	game.queue_free()
	await create_timer(0.20).timeout
	await process_frame
	print("Smoke test: menu, sound settings, steering, pause, %d waves, coins, crash, records, retry" % wave_count)
	quit(1 if failed else 0)
