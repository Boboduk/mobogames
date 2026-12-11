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
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = Vector2(135, 600)
	touch.pressed = true
	root.push_input(touch, true)
	var pedal := touch.duplicate() as InputEventScreenTouch
	pedal.index = 1
	pedal.position = Vector2(315, 600)
	root.push_input(pedal, true)
	for frame in range(12):
		game.update_race(1.0 / 60)
	check(game.road_offset > 12 and game.speed > 150, "Steering and throttle together")
	touch.pressed = false
	pedal.pressed = false
	root.push_input(touch, true)
	root.push_input(pedal, true)
	check(game.held.is_empty(), "Touch release")
	tap_button(Vector2(320, 40))
	check(game.state == Main.State.PAUSE, "Pause button did not open")
	tap_button(Vector2(160, 307))
	check(game.state == Main.State.RACE, "Resume did not restore the race")

	game.effects_on = false
	game.sound.settings(false, false)
	game.rng.seed = 123456
	game.start_race()
	game.update_race(1.0 / 60)
	check(not game.objects.is_empty(), "Traffic spawn")
	game.objects.clear()
	game.next_wave = 100000.0
	game.held[1] = 3
	for frame in range(180):
		game.update_race(1.0 / 60)
	check(game.speed == 420, "Throttle maximum")
	game.road_offset = 32
	game.steering_velocity = 0
	for encounter in range(2):
		game.objects.append({"at": game.distance + 38, "lane": 1, "kind": 1, "skin": 0, "motion": 66})
		for frame in range(20):
			game.update_race(1.0 / 60)
	check(game.passes == 2 and game.pass_bonus == 225, "Close pass combo")
	game.held[1] = 2
	for frame in range(65):
		game.update_race(1.0 / 60)
	check(game.speed == 95, "Braking")
	game.road_offset = 0
	game.objects.clear()
	game.objects.append({"at": game.distance, "lane": 1, "kind": 0, "skin": 0})
	game.update_race(1.0 / 60)
	check(game.coins == 1, "Coin collection")
	game.objects.append({"at": game.distance, "lane": 1, "kind": 1, "skin": 0})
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
	print("Smoke test: menu, sound settings, steering, pause, pedals, traffic, close passes, coins, crash, records, retry")
	quit(1 if failed else 0)
