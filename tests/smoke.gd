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
	check(game.sound.music.stream.get_length() > 100.0 and game.sound.music.stream.loop, "Long looping soundtrack")

	tap_button(Vector2(245, 532))
	check(game.state == Main.State.SETTINGS, "Settings button did not open")
	var was_enabled := game.effects_on
	tap_button(Vector2(160, 345))
	check(game.effects_on != was_enabled, "Effect toggle did not respond")
	tap_button(Vector2(160, 345))
	tap_button(Vector2(160, 423))
	tap_button(Vector2(160, 357))
	check(game.state == Main.State.RACE, "Play button did not start a race")
	check(game.objects.size() >= 4 and game.objects.all(func(o): return o.kind == Main.Kind.COIN), "Starting coins")
	game.objects.clear()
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
	check(game.objects.any(func(o): return o.kind != Main.Kind.COIN), "Traffic spawn")
	game.objects.clear()
	game.next_wave = 100000.0
	for lane in range(4):
		game.objects.append({"at": 2000.0, "kind": 1 if lane % 2 else 3, "lane": lane, "motion": Main.TRAFFIC_SPEED[lane]})
	var previous_flow := 1.0
	for mode in [1, -1, 0]:
		if mode != 0:
			pedal(mode, true)
		var before := game.objects.duplicate(true)
		var total := 0.0
		for frame in range(60):
			game.update_race(1.0 / 60)
			total += game.traffic_scale() / 60.0
		check(game.traffic_scale() > previous_flow, "Flow did not accelerate with time")
		previous_flow = game.traffic_scale()
		for lane in range(4):
			var car := game.objects[lane]
			check(absf(car.at - before[lane].at - Main.TRAFFIC_SPEED[lane] * total) < 0.01, "Traffic speed follows pedal")
			check(is_equal_approx(game.player_y + game.distance - game.object_position(car).y, car.at), "Camera projection")
		if mode != 0:
			pedal(mode, false)
	game.elapsed = 500
	check(is_equal_approx(game.traffic_scale(), Main.MAX_TRAFFIC_SCALE), "Flow speed cap")
	game.objects.clear()
	game.next_wave = 100000.0
	pedal(1, true)
	for frame in range(180):
		game.update_race(1.0 / 60)
	check(game.speed == 225, "Throttle maximum")
	for encounter in range(2):
		game.objects.append({"at": game.distance + 38, "lane": 3, "kind": 1, "skin": 0, "motion": 54.0})
		for frame in range(28):
			game.update_race(1.0 / 60)
	check(game.passes == 2 and game.pass_bonus == 225, "Close pass combo")
	pedal(1, false)
	pedal(-1, true)
	for frame in range(65):
		game.update_race(1.0 / 60)
	check(game.speed == 75, "Braking")
	game.objects.clear()
	game.effects_on = true
	game.objects.append({"at": game.distance + 26, "lane": 2, "kind": 0, "skin": 0})
	game.update_race(1.0 / 60)
	check(game.coins == 1 and game.sound.pickup.playing, "Pickup audio on first contact")
	game.effects_on = false
	game.sound.settings(false, false)
	check(not game.sound.pickup.playing, "Mute pickup")
	game.objects.append({"at": game.distance, "lane": 2, "kind": 1, "skin": 0, "motion": 54.0})
	game.update_race(1.0 / 60.0)
	check(game.state == Main.State.CRASH and game.particles.size() >= 58, "Crash did not trigger effects")
	game._physics_process(0.71)
	check(game.state == Main.State.OVER, "Result screen did not open")
	var saved := ConfigFile.new()
	check(saved.load(game.save_path) == OK and game.score in saved.get_value("race", "scores", []),
		"Score was not persisted")
	var coast_score := game.score
	check(game.best_score(0) == coast_score and game.best_score(1) == 0, "Score stored against wrong map")
	game.garage.active_map = 1
	for value in [7, 1, 4, 6, 8, 2, 5]:
		game.score = value
		game.record_score()
	game.garage.active_map = 0
	game.save_settings()
	game.map_records.clear()
	game.load_settings()
	check(game.best_score(0) == coast_score and game.map_records[1] == [8, 7, 6, 5, 4], "Separate map rankings after reload")
	tap_button(Vector2(160, 375))
	check(game.state == Main.State.RACE and game.coins == 0 and game.score == 0, "Retry did not reset the race")
	game.show_screen(Main.State.MENU)
	tap_button(Vector2(100, 530))
	check(game.state == Main.State.RECORDS and game.board_route == 0, "Records button did not open")
	tap_button(Vector2(61, 160))
	check(game.board_route == -1, "Combined board unavailable")
	tap_button(Vector2(61, 160))
	check(game.board_route == Track.NIGHT, "Developer board visible to ordinary player")
	game.show_screen(Main.State.MENU)
	tap_button(Vector2(160, 459))
	check(game.state == Main.State.GARAGE and game.garage.balance == 1, "Garage balance")
	tap_button(Vector2(280, 190))
	tap_button(Vector2(170, 400))
	check(game.garage.active == 0 and game.garage.balance == 1, "Insufficient coins")
	game.start_race()
	game.objects.clear()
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
	check(restored.levels == [0, 1, -1, -1, -1, -1, -1] and restored.active == 1 and restored.balance == 0, "Restored garage")
	check(not restored.upgrade(1) and not restored.upgrade(2), "Invalid upgrade")
	game.show_screen(Main.State.MENU)
	tap_button(Vector2(160, 595))
	tap_button(Vector2(313, 300))
	tap_button(Vector2(160, 465))
	check(game.state == Main.State.MAPS and not game.garage.unlocked[1], "Map price guard")
	game.garage.balance = 200
	game.show_screen(Main.State.MAPS)
	tap_button(Vector2(160, 465))
	check(game.state == Main.State.MENU and game.garage.active_map == 1, "Map selection")
	check(saved.load(game.save_path) == OK, "Save after map unlock")
	restored.load_from(saved)
	check(restored.active_map == 1 and restored.balance == 0, "Restored map balance")
	check(restored.select_map(0) and restored.select_map(1), "Free replay of purchased map")
	var old := ConfigFile.new()
	old.set_value("garage", "balance", 123)
	old.set_value("garage", "Apex", 2)
	old.set_value("garage", "active", 3)
	var legacy := Main.Garage.new()
	legacy.load_from(old)
	check(legacy.balance == 123 and legacy.active == 3 and legacy.levels[3] == 2, "Old garage")
	check(legacy.active_map == 0 and not legacy.unlocked[1], "Old map defaults")
	check(not legacy.select_map(Track.CASUAL), "Hidden map should require developer shortcut")
	game.open_maps()
	game.browse_map(-1)
	game.browse_map(-1)
	check(game.route_preview == 3, "Hidden map visible before unlock")
	game.show_screen(Main.State.MENU)
	for i in range(4):
		tap_button(Vector2(160, 62))
	check(game.state == Main.State.MENU, "Early developer unlock")
	tap_button(Vector2(160, 62))
	check(game.state == Main.State.LOGIN and game.password.secret, "Password gate")
	game.password.text = "wrong"
	tap_button(Vector2(232, 252))
	check(game.state == Main.State.LOGIN and not game.developer and game.password.text.is_empty(), "Invalid login accepted")
	check(not game.garage.unlocked[Track.CASUAL], "Developer map leaked")
	old.set_value("maps", "4", true)
	old.set_value("maps", "active", 4)
	legacy.load_from(old)
	check(not legacy.unlocked[Track.CASUAL] and legacy.active_map == 0, "Old shortcut bypasses login")
	var key := OS.get_environment("YODASCAR_TEST_PASSWORD")
	if not key.is_empty():
		var before := FileAccess.get_sha256(game.save_path)
		game.password.text = key
		tap_button(Vector2(232, 252))
		check(game.developer and game.state == Main.State.MENU, "Successful login")
		check(game.garage.unlocked.all(func(v): return v) and game.garage.levels.all(func(l): return l == 3), "Full developer garage")
		game.garage.balance = 444
		game.records.append(77777)
		game.save_settings()
		check(FileAccess.get_sha256(game.save_path) == before, "Developer overwrote player data")
		tap_button(Vector2(170, 127))
		check(not game.developer and game.garage.balance == 0 and game.garage.active == 1 and game.garage.active_map == 1, "Restore player after logout")
		check(not game.garage.unlocked[Track.CASUAL] and not game.records.has(77777), "Leaked developer progress")
	game.garage.active_map = Track.CASUAL
	game.start_race()
	game.objects.clear()
	game.score = 99999
	var casual_at := 1000.0
	for i in range(80):
		var spacing := game.traffic_spacing()
		check(spacing >= 1100, "Casual map traffic too frequent")
		casual_at = game.spawn_wave(casual_at + spacing)
	check(game.objects.size() == 80 and game.objects.all(func(o): return o.kind == 1), "Casual traffic")

	game.garage.active_map = 0
	game.start_race()
	game.objects.clear()
	game.next_wave = 100000
	for frame in range(60):
		game.update_race(1.0 / 60)
	check(game.score == int(game.distance / 10.0), "Normal distance points")
	var normal_distance := game.distance
	game.target_lane = 0
	game.road_offset = Track.LANES[0]
	for frame in range(60):
		game.update_race(1.0 / 60)
	check(game.score == int((5 * game.distance - 4 * normal_distance) / 10.0) and game.score_label.text.contains("×5"), "Oncoming multiplier")
	game.start_race()
	check(game.oncoming_distance == 0.0, "Bonus reset")
	game.objects.clear()
	game.next_wave = 100000
	game.spawn_coins(0, Main.MIN_SPACING)
	check(game.objects.size() >= 4, "More coins between dense groups")
	game.objects.clear()
	game.objects.append({"kind": Main.Kind.CONE, "lane": 0, "motion": 0.0, "at": 200.0})
	check(not game.lane_clear(0, 490.0, -88.0), "Vehicle can overlap a cone")
	check(game.lane_clear(3, 490.0, 54.0) and game.lane_clear(0, 1100.0, -88.0), "Clear lane rejected")
	game.objects.clear()
	game.objects.append({"kind": Main.Kind.TRUCK, "lane": 2, "motion": 54.0, "at": 45.0, "skin": 0})
	game.update_race(1.0 / 60)
	check(game.state == Main.State.CRASH, "Long truck hitbox")
	game.garage.active_map = 0
	game.start_race()
	game.elapsed = 500
	check(game.density() == 0, "Traffic ramped with time")
	var counts := []
	var gaps := []
	for points in [0, 1100, 2200]:
		game.score = points
		game.objects.clear()
		var total := 0.0
		var offsets := {}
		game.distance = 0.0
		var crossing := 600.0
		var trucks := 0
		var sizes := {}
		var spawned := 0
		for i in range(100):
			var spacing := game.traffic_spacing()
			# Keep the spawn horizon 600 units ahead at a constant 250 units/s.
			game.distance += spacing
			for i_old in range(game.objects.size() - 1, -1, -1):
				var existing := game.objects[i_old]
				existing.at += existing.motion * spacing / 250.0
				if existing.at < game.distance - 230:
					game.objects.remove_at(i_old)
			var previous := game.objects.size()
			crossing = game.spawn_wave(crossing + spacing)
			var count := game.objects.size() - previous
			spawned += count
			sizes[count] = true
			check(count >= 1 and count <= 3, "Missing or blocked traffic group")
			for j in range(previous, game.objects.size()):
				var o := game.objects[j]
				if o.kind == Main.Kind.TRUCK:
					trucks += 1
				check(absf(o.at - crossing) <= 64.0, "Obstacle outside group")
				if o.lane >= 2:
					for other in game.objects.slice(0, j):
						if other.lane >= 2:
							check(absf(o.at - other.at) >= 220, "No room to change lanes")
			offsets[roundi(game.objects.back().at - crossing)] = true
			total += spacing
		check(trucks > 0 and (points == 0 or sizes.size() == 3), "Varied group sizes and trucks")
		check(offsets.size() > 15, "Predictable crossing positions")
		counts.append(spawned)
		gaps.append(total / 100.0)
	check(counts[0] == 100 and counts[1] > 130 and counts[1] < 220 and counts[2] > 180 and counts[2] > counts[1], "Traffic count by score")
	check(gaps[0] > gaps[1] and gaps[1] > gaps[2], "Traffic spacing by score")
	print("100 groups at 0/1100/2200 points: ", counts, " vehicles and cones. Average gaps: ", gaps)

	for map_id in range(Main.Garage.MAPS.size()):
		check(Track.icy(800, map_id) == (map_id == Track.WINTER), "Ice outside winter map")
	game.garage.active_map = Track.WINTER
	game.start_race()
	game.objects.clear()
	game.next_wave = 100000
	game.distance = 600
	game.update_race(1.0 / 60)
	check(game.hint.text == "ВПЕРЕДИ ЛЁД", "Ice warning")
	game.distance = 800
	game.speed = 220
	pedal(-1, true)
	swipe(Vector2(-80, 0))
	for frame in range(14):
		game.update_race(1.0 / 60)
	check(game.hint.text == "ЛЁД" and game.speed > 198 and game.road_offset > 0, "Reduced traction on ice")
	for frame in range(20):
		game.update_race(1.0 / 60)
	check(game.road_offset == Track.LANES[1], "Swipe did not settle on ice")
	game.distance = 1150
	game.speed = 220
	swipe(Vector2(80, 0))
	for frame in range(14):
		game.update_race(1.0 / 60)
	check(game.speed < 150 and game.road_offset == Track.LANES[2], "Dry traction after ice")
	pedal(-1, false)
	game.show_screen(Main.State.MENU)
	tap_button(Vector2(170, 415))
	check(game.state == Main.State.DIFFICULTY, "Difficulty selection")
	tap_button(Vector2(160, 416))
	check(game.bot != null and game.state == Main.State.RACE and game.bot.difficulty == 2, "Hard sprint")
	check(game.traffic_scale() == 1.0, "Flow speed reset")
	swipe(Vector2(80, 0))
	check(game.target_lane == 2, "Swipe into adjacent rival")
	game.objects.clear()
	game.next_wave = 100000
	game.objects.append({"kind": 3, "lane": 3, "motion": 54.0, "at": 90.0, "skin": 0})
	game.update_race(1.0 / 60)
	check(game.bot.lane == 3 and game.bot.offset == 78, "Bot tried to merge through player")
	game.distance = 250.0
	game.update_race(1.0 / 60)
	check(game.bot.lane == 2 and game.bot.offset < 78, "Bot failed to pass after lane cleared")
	var paused_at := game.bot.distance
	game.show_screen(Main.State.PAUSE)
	game._physics_process(1.0)
	check(game.bot.distance == paused_at, "Bot moved while paused")
	game.show_screen(Main.State.RACE)
	game.bot.distance = Main.Sprint.LENGTH - 1
	game.update_race(1.0 / 60)
	check(game.state == Main.State.OVER and game.result == "БОТ ПОБЕДИЛ", "Bot finish")
	tap_button(Vector2(150, 375))
	check(game.bot != null and game.bot.distance == 0 and game.distance == 0 and game.bot.difficulty == 2, "Retry sprint")
	game.distance = Main.Sprint.LENGTH - 1
	game.update_race(1.0 / 60)
	check(game.result == "ПОБЕДА" and game.state == Main.State.OVER and game.distance == Main.Sprint.LENGTH, "Player finish")
	game.show_screen(Main.State.MENU)
	tap_button(Vector2(160, 357))
	check(game.bot == null, "Sprint state leaked into endless")
	# Follow a braking player with the passing lane occupied, then pass cleanly.
	game.garage.active = 6
	game.garage.levels[6] = 3
	game.start_race(true)
	game.objects.clear()
	game.next_wave = 100000
	game.distance = 100.0
	game.road_offset = Track.LANES[3]
	game.target_lane = 3
	game.speed = 120
	game.bot.speed = 420
	game.objects.append({"kind": 3, "lane": 2, "motion": 54.0, "at": 125.0, "skin": 0})
	pedal(-1, true)
	for frame in range(45):
		game.update_race(1.0 / 60)
		check(game.distance - game.bot.distance >= 49.99, "Rival ran into braking player")
	game.objects.clear()
	for frame in range(100):
		game.update_race(1.0 / 60)
		var rival := game.bot.position(game.distance, game.player_y, game.garage.active_map)
		check(absf(rival.y - game.player_y) >= 46 or absf(rival.x - game.player_x) >= 35, "Rival passed through player")
	check(game.bot.distance > game.distance and game.bot.lane == 2, "Bot never passed")
	pedal(-1, false)
	game.start_race(true)
	game.objects.clear()
	game.next_wave = 100000
	game.bot.lane = 2
	game.bot.offset = Track.LANES[2]
	game.bot.distance = 65.0
	game.speed = 425
	for frame in range(15):
		game.update_race(1.0 / 60)
		check(game.bot.distance - game.distance >= 49.99, "Player ran through rival")
	var finishing_gaps := []
	for level in range(3):
		game.show_screen(Main.State.DIFFICULTY)
		tap_button(Vector2(158, 238 + 91 * level))
		check(game.bot.difficulty == level, "Difficulty button")
		game.objects.clear()
		game.next_wave = 100000
		pedal(1, true)
		for frame in range(3600):
			game.update_race(1.0 / 60)
			if game.state != Main.State.RACE:
				break
		finishing_gaps.append(game.distance - game.bot.distance)
	check(finishing_gaps[0] > finishing_gaps[1] and finishing_gaps[1] > finishing_gaps[2] and finishing_gaps[2] > 0, "Difficulty balance")
	print("Fully upgraded Viper, clear road, finish gaps (m): ", finishing_gaps.map(func(gap): return gap / 5.0))
	game.difficulty = Main.Sprint.Difficulty.NORMAL
	var changes := 0
	for run_id in range(28):
		var map_id := run_id % 4
		var model := run_id / 4
		game.garage.active = model
		game.garage.levels[model] = 3
		game.garage.active_map = map_id
		game.start_race(true)
		game.pass_bonus = 4000
		pedal(1, true)
		# Drive the whole sprint using only visible right-lane traffic.
		for frame in range(3600):
			var move := false
			var free := true
			for o in game.objects:
				if o.kind == Main.Kind.COIN or o.lane < 2:
					continue
				var ahead: float = o.at - game.distance
				var look := 245.0 if map_id == Track.WINTER else 155.0
				if o.lane == game.target_lane and ahead > 0 and ahead < look:
					move = true
				if o.lane != game.target_lane and ahead > -58 and ahead < look:
					free = false
			if move and free:
				swipe(Vector2(65 if game.target_lane == 2 else -65, 0))
				changes += 1
			game.update_race(1.0 / 60)
			var rival := game.bot.position(game.distance, game.player_y, map_id)
			check(absf(rival.y - game.player_y) >= 46 or absf(rival.x - game.player_x) >= 35, "Racers overlap")
			if game.state != Main.State.RACE:
				break
		check(game.result == "ПОБЕДА", "Unreachable sprint finish, map %d model %d: %s" % [map_id, model, game.result])
	check(changes > 30, "Insufficient overtakes")
	game.start_race()
	root.size = Vector2i(636, 1400)
	await process_frame
	check(game.bounds.size.y > 785 and game.bounds.size.x >= 359, "Tall display coverage")
	check(game.position.y + game.bounds.position.y == 0, "Road starts at top")
	check(game.hud_score.get_global_rect().position.y >= 36, "Fallback camera clearance")
	game.hud_top = Main.header_offset(108, 2.0)
	game.show_screen(Main.State.RACE)
	check(game.hud_top == 59 and game.hud_pass.get_global_rect().position.y > 54, "Camera clearance")
	pedal(-1, true)
	check(game.gear == -1, "Brake on tall display")
	pedal(-1, false)
	check(game.gear == 0, "Cruise on tall display")
	game.sound.music.stop()
	game.sound.pickup.stop()
	game.sound.impact.stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	game.queue_free()
	await create_timer(0.20).timeout
	await process_frame
	print("Smoke test: menu, sound settings, swipes, pause, speed modes, traffic, close passes, coins, crash, records, retry, garage, developer login, trucks, oncoming multiplier, winter grip, score density, time-based traffic, difficulty, separation, map leaderboards, 28 full sprints, tall display")
	quit(1 if failed else 0)
