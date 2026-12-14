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

func pedal(side: int, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 2 if side < 0 else 1
	var size := root.get_visible_rect().size
	touch.position = Vector2(46 if side < 0 else size.x - 46, size.y * 0.82)
	touch.pressed = pressed
	root.push_input(touch, true)

func swipe(offset: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_visible_rect().size * 0.5
	touch.pressed = true
	root.push_input(touch, true)
	var drag := InputEventScreenDrag.new()
	for t in [0.5, 1.0]:
		drag.position = touch.position + offset * t
		root.push_input(drag, true)
	touch.position += offset
	touch.pressed = false
	root.push_input(touch, true)

func run() -> void:
	root.size = Vector2i(360, 640)
	var game := Scene.instantiate() as Main
	game.save_path = "user://neon-racing-smoke-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	check(game.state == Main.State.MENU, "Main menu did not open")
	check(game.sound.music.stream.get_length() > 4.0, "Music did not synthesize")

	tap_button(Vector2(245, 532))
	check(game.state == Main.State.SETTINGS, "Settings button did not open")
	var was_enabled := game.effects_on
	tap_button(Vector2(160, 345))
	check(game.effects_on != was_enabled, "Effect toggle did not respond")
	tap_button(Vector2(160, 345))
	tap_button(Vector2(160, 423))
	tap_button(Vector2(160, 390))
	check(game.state == Main.State.RACE, "Play button did not start a race")
	swipe(Vector2(0, -80))
	check(game.gear == 0, "Vertical swipe changed speed")
	pedal(1, true)
	swipe(Vector2(9, 0))
	check(game.target_lane == 2 and game.gear == 1, "Short touch changed lane")
	swipe(Vector2(-130, 4))
	for frame in range(22):
		game.update_race(1.0 / 60)
	check(game.road_offset == Track.LANES[1] and game.gear == 1 and game.speed > 92, "Single swipe did not settle")
	swipe(Vector2(-80, 0))
	swipe(Vector2(-80, 0))
	check(game.target_lane == 0, "Left boundary")
	for i in range(4):
		swipe(Vector2(90, 0))
	for frame in range(55):
		game.update_race(1.0 / 60)
	check(game.road_offset == Track.LANES[3], "Right boundary and repeated swipes")
	tap_button(Vector2(320, game.hud_top + 40))
	check(game.gear == 0, "Throttle stuck on pause")
	check(game.state == Main.State.PAUSE, "Pause button did not open")
	tap_button(Vector2(160, 307))
	check(game.state == Main.State.RACE, "Resume did not restore the race")

	game.effects_on = false
	game.sound.settings(false, false)
	game.rng.seed = 123456
	game.start_race()
	game.update_race(1.0 / 60)
	check(not game.objects.is_empty(), "Traffic spawn")
	for lane in range(4):
		var car := {"at": 400.0, "kind": 1, "lane": lane, "motion": Main.TRAFFIC_SPEED[lane]}
		var before := game.object_position(car).y
		game.distance += 50
		var shift := game.object_position(car).y - before
		check(shift > 60 if lane < 2 else shift < 40 and shift > 0, "Distant traffic direction")
		game.distance -= 50
	game.objects.clear()
	game.next_wave = 100000.0
	pedal(1, true)
	for frame in range(180):
		game.update_race(1.0 / 60)
	check(game.speed == 225, "Throttle maximum")
	for encounter in range(2):
		game.objects.append({"at": game.distance + 38, "lane": 3, "kind": 1, "skin": 0, "motion": 0.34})
		for frame in range(28):
			game.update_race(1.0 / 60)
	check(game.passes == 2 and game.pass_bonus == 225, "Close pass combo")
	pedal(1, false)
	pedal(-1, true)
	for frame in range(65):
		game.update_race(1.0 / 60)
	check(game.speed == 75, "Braking")
	game.objects.clear()
	game.objects.append({"at": game.distance, "lane": 2, "kind": 0, "skin": 0})
	game.update_race(1.0 / 60)
	check(game.coins == 1, "Coin collection")
	game.objects.append({"at": game.distance, "lane": 2, "kind": 1, "skin": 0, "motion": 0.41})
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
	tap_button(Vector2(100, 530))
	check(game.state == Main.State.RECORDS, "Records button did not open")
	game.show_screen(Main.State.MENU)
	tap_button(Vector2(160, 459))
	check(game.state == Main.State.GARAGE and game.garage.balance == 1, "Garage balance")
	tap_button(Vector2(280, 190))
	tap_button(Vector2(170, 400))
	check(game.garage.active == 0 and game.garage.balance == 1, "Insufficient coins")
	game.start_race()
	game.next_wave = 100000
	for i in range(Main.Garage.MODELS[1].price + Main.Garage.PRICES[0] - 1):
		game.objects.append({"at": game.distance, "lane": 2, "kind": 0})
		game.update_race(1.0 / 60)
	game.open_garage()
	tap_button(Vector2(280, 190))
	tap_button(Vector2(170, 400))
	tap_button(Vector2(170, 465))
	check(game.garage.balance == 0 and game.garage.active == 1, "Purchase and upgrade")
	var restored := Main.Garage.new()
	check(saved.load(game.save_path) == OK, "Save after purchase")
	restored.load_from(saved)
	check(restored.levels == [0, 1, -1, -1] and restored.active == 1 and restored.balance == 0, "Restored garage")
	check(not restored.upgrade(1) and not restored.upgrade(2), "Invalid upgrade")
	game.start_race()
	game.elapsed = 100
	game.next_wave = 1000000
	game.garage.active = 3
	game.garage.levels[3] = 3
	pedal(1, true)
	var visited := {}
	var route := []
	for wave in range(250):
		game.spawn_wave(Main.MIN_SPACING * (wave + 1))
		route.append(game.safe_lane)
		visited[game.safe_lane] = true
	for wave in range(route.size()):
		var at := Main.MIN_SPACING * (wave + 1)
		if game.target_lane != route[wave]:
			swipe(Vector2(65 * signi(route[wave] - game.target_lane), 0))
		while game.distance < at + 65 and game.state == Main.State.RACE:
			game.update_race(1.0 / 60)
		if game.state != Main.State.RACE:
			check(false, "Blocked pass at wave %d" % wave)
			break
	root.size = Vector2i(636, 1400)
	await process_frame
	check(game.bounds.size.y > 785 and game.bounds.size.x >= 359, "Tall display coverage")
	check(game.position.y + game.bounds.position.y == 0, "Road starts at top")
	check(game.hud_score.get_global_rect().position.y >= 36, "Fallback camera clearance")
	game.hud_top = Main.header_offset(108, 2.0)
	game.show_screen(Main.State.RACE)
	check(game.hud_top == 59 and game.hud_pass.get_global_rect().position.y > 54, "Camera clearance")
	check(visited.size() == 4, "All four lanes used")
	pedal(-1, true)
	check(game.gear == -1, "Brake on tall display")
	pedal(-1, false)
	check(game.gear == 0, "Cruise on tall display")
	game.sound.music.stop()
	game.sound.effects.stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	game.queue_free()
	await create_timer(0.20).timeout
	await process_frame
	print("Smoke test: menu, sound settings, swipes, pause, speed modes, traffic, close passes, coins, crash, records, retry, garage, 250 dense waves, tall display")
	quit(1 if failed else 0)
