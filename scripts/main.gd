extends Node2D

const Track = preload("res://scripts/track.gd")
const Pixels = preload("res://scripts/pixels.gd")
const Sprint = preload("res://scripts/sprint.gd")
const Sound = preload("res://scripts/sound.gd")
enum Kind { COIN, CAR, CONE, TRUCK }
const CONTACT_DEPTH := [26.0, 30.0, 18.0, 46.0]
const SAVE := "user://neon-racing.cfg"
var save_path := SAVE
const MINT := Color("#6bf5da")
const GOLD := Color("#ffda79")
const WHITE := Color("#f0f3ff")
const MUTED := Color("#a3b1cf")
const PINK := Color("#ff795f")

enum State { MAPS, GARAGE, MENU, RACE, CRASH, OVER, RECORDS, SETTINGS, PAUSE, LOGIN, DIFFICULTY }
var state := State.MENU
var sound := Sound.new()
var rng := RandomNumberGenerator.new()
const Garage = preload("res://scripts/garage.gd")
var garage := Garage.new()
var previews: Array[ImageTexture] = []
var browsing := 0
var route_preview := 0
const PASSWORD_HASH := "79b74d4f4ed30f9b40b1615b2bc307e52e4466ef21347ef876682721c84c0b17"
var developer := false
var password: LineEdit
var login_message: Label
var logo_taps := 0
var last_logo_tap := 0
var bounds := Rect2(0, 0, 360, 640)
var player_y := 465.0
var hud_top := 36.0
# Signed world units per second, independent of throttle and braking.
const TRAFFIC_SPEED := [-88.0, -72.0, 54.0, 54.0]
const MAX_TRAFFIC_SCALE := 1.33 # Keep following traffic below the player's minimum speed.
const TRAFFIC_RAMP_SECONDS := 60.0
const ONCOMING_MULTIPLIER := 5
const MIN_SPACING := 290.0
const FULL_TRAFFIC_SCORE := 2200.0
var swipes := {}
var target_lane := Track.START
var lane_warning_until := 0.0
var pedals := {}
var gear: int:
	get:
		if pedals.values().has(-1) or Input.is_action_pressed("ui_down"):
			return -1
		if pedals.values().has(1) or Input.is_action_pressed("ui_up"):
			return 1
		return 0
var hud_gear: Label
var hint: Label
var player: ImageTexture
var rivals: Array[ImageTexture] = []
var trucks: Array[ImageTexture] = []
var coin_sprite: ImageTexture
var cone_sprite: ImageTexture
var blast_sprite: ImageTexture
var night := preload("res://scripts/night.gd").new()
var hud_art := Node2D.new()
var overlay := Control.new()
var score_label: Label
var hud_score: Label
var hud_coins: Label
var hud_speed: Label
var records: Array[int] = []
var map_records := {}
var board_route := -1
var difficulty := Sprint.Difficulty.NORMAL
var bot: Sprint
var bot_sprite: ImageTexture
var sprint_hud: Label
var result := ""
var music_on := true
var effects_on := true

var distance := 0.0
var elapsed := 0.0
var speed := 92.0
var next_wave := 540.0
var road_offset := 0.0
var steering_velocity := 0.0
var oncoming_distance := 0.0
var pass_bonus := 0
var passes := 0
var combo := 0
var combo_time := 0.0
var hud_pass: Label
var player_x := 180.0
var coins := 0
var score := 0
var new_record := false
var crash_time := 0.0
var dust_time := 0.0
var objects: Array[Dictionary] = []
var particles: Array[Dictionary] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.randomize()
	previews = [
		Pixels.car("#6bf5da", "#22b2a7", "#206c87"),
		Pixels.car("#ffed94", "#ffae25", "#b25128", 1),
		Pixels.car("#bae5ff", "#439dff", "#4040aa", 2),
		Pixels.car("#ffb8d7", "#fe407c", "#982762", 3),
		Pixels.car("#ffde94", "#ee7336", "#9d3f27", 4),
		Pixels.car("#dcff86", "#8ade32", "#417338", 5),
		Pixels.car("#ff806d", "#e12232", "#942041", 6),
	]
	rivals = [
		Pixels.car("#ff84af", "#db4078", "#8a356e"),
		Pixels.car("#c6a9ff", "#8859e5", "#543b91"),
		Pixels.car("#ffdd79", "#ed945a", "#a45256", 2),
		Pixels.car("#cfe1ff", "#708ab2", "#474e6e", 4),
		Pixels.car("#fdf890", "#d4bd39", "#98651d", 5),
		Pixels.car("#b1caff", "#4866d2", "#394698", 6),
	]
	bot_sprite = Pixels.car("#fff8cf", "#ff6139", "#b21f55", 3)
	trucks = [
		Pixels.truck("#e73a50", "#a9c1db", "#5e7b9d"),
		Pixels.truck("#3576ec", "#ffc655", "#cc642b"),
		Pixels.truck("#ffac1e", "#69dece", "#217389"),
	]
	coin_sprite = Pixels.sprite(Pixels.COIN, {
		"O": "#633e4b", "H": "#fff0a5", "Y": "#fff0a5", "B": "#ffca62", "L": "#e68c50",
	})
	cone_sprite = Pixels.sprite(Pixels.CONE, {
		"O": "#161629", "H": "#ff9f70", "L": "#df536e", "Y": "#fff0a5",
	})
	blast_sprite = Pixels.sprite(Pixels.BLAST, {"R": "#ff537c", "Y": "#ffad59", "H": "#fff3b0"})
	add_child(sound)
	add_child(night)
	add_child(hud_art)
	hud_art.draw.connect(draw_hud)
	add_child(overlay)
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	overlay.size = Vector2(360, 640)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_settings()
	player = previews[garage.active]
	get_viewport().size_changed.connect(layout)
	layout()
	sound.settings(music_on, effects_on)
	show_screen(State.MENU)

static func header_offset(inset_pixels: float, scale_y: float) -> float:
	return maxf(36.0, ceilf(inset_pixels / scale_y) + 5.0)

func layout() -> void:
	var size := get_viewport_rect().size
	position = ((size - Vector2(360, 640)) * 0.5).floor()
	bounds = Rect2(-position, size)
	if OS.has_feature("android"):
		var inset := DisplayServer.get_display_safe_area().position.y
		for cutout in DisplayServer.get_display_cutouts():
			if cutout.position.y <= inset + 8:
				inset = maxi(inset, cutout.end.y)
		hud_top = header_offset(inset, get_viewport().get_screen_transform().get_scale().y)
	player_y = bounds.position.y + size.y * 0.72
	show_screen(state)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and state == State.RACE:
		show_screen(State.PAUSE)
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

func go_back() -> void:
	match state:
		State.RACE:
			show_screen(State.PAUSE)
		State.PAUSE:
			show_screen(State.RACE)
		State.RECORDS, State.SETTINGS, State.OVER, State.GARAGE, State.MAPS, State.LOGIN, State.DIFFICULTY:
			show_screen(State.MENU)

func load_settings() -> void:
	music_on = true
	effects_on = true
	var save := ConfigFile.new()
	if save.load(save_path) != OK:
		return
	garage.load_from(save)
	music_on = bool(save.get_value("sound", "music", true))
	effects_on = bool(save.get_value("sound", "effects", true))
	records = read_scores(save.get_value("race", "scores", []))
	for route in range(Garage.MAPS.size()):
		map_records[route] = read_scores(save.get_value("map_scores", str(route), []))

func read_scores(saved_scores: Variant) -> Array[int]:
	var scores: Array[int] = []
	if saved_scores is Array:
		for value in saved_scores:
			if value is int and value > 0:
				scores.append(value)
	scores.sort()
	scores.reverse()
	if scores.size() > 5:
		scores.resize(5)
	return scores

func save_settings() -> void:
	if developer:
		return
	var save := ConfigFile.new()
	garage.store(save)
	save.set_value("sound", "music", music_on)
	save.set_value("sound", "effects", effects_on)
	save.set_value("race", "scores", records)
	for route in map_records:
		save.set_value("map_scores", str(route), map_records[route])
	var err := save.save(save_path)
	if err != OK:
		push_warning("Не удалось сохранить рекорды и звук (%s)" % err)

func start_race(duel := false) -> void:
	distance = 0.0
	elapsed = 0.0
	speed = 92.0
	bot = Sprint.new(garage.max_speed(garage.active), garage.acceleration(garage.active), Garage.MODELS[garage.active].turn, difficulty) if duel else null
	result = ""
	target_lane = Track.START
	lane_warning_until = 0.0
	next_wave = rng.randf_range(750, 1100) if garage.active_map == Track.CASUAL else rng.randf_range(380, 560)
	road_offset = Track.LANES[target_lane]
	steering_velocity = 0.0
	oncoming_distance = 0.0
	pass_bonus = 0
	passes = 0
	combo = 0
	combo_time = 0.0
	player_x = Track.center(0.0, garage.active_map) + road_offset
	coins = 0
	score = 0
	dust_time = 0.0
	new_record = false
	objects.clear()
	spawn_coins(0.0, next_wave)
	particles.clear()
	show_screen(State.RACE)

func change_lane(direction: int) -> void:
	var next := clampi(target_lane + direction, 0, Track.LANES.size() - 1)
	if bot and absf(bot.distance - distance) < Sprint.SIDE_BY_SIDE:
		if absf(Track.LANES[next] - bot.offset) < Sprint.SIDE_GAP:
			lane_warning_until = elapsed + 0.55
			return
	target_lane = next
	lane_warning_until = 0.0

func pedal_center(side: int) -> Vector2:
	var x := bounds.position.x + 46 if side < 0 else bounds.end.x - 46
	return Vector2(x, bounds.size.y * 0.82)

func swipe(id: int, point: Vector2, start: bool, end: bool) -> void:
	if pedals.has(id):
		if end:
			pedals.erase(id)
		return
	if start and point.y > hud_top + (108 if bot else 79):
		for side in [-1, 1]:
			if point.distance_to(pedal_center(side)) <= 43:
				pedals[id] = side
				return
		swipes[id] = point
	if not swipes.has(id):
		return
	var movement: Vector2 = point - swipes[id]
	if maxf(absf(movement.x), absf(movement.y)) < 24:
		if end:
			swipes.erase(id)
		return
	swipes.erase(id)
	if absf(movement.x) > absf(movement.y):
		change_lane(signi(int(movement.x)))

func _input(event: InputEvent) -> void:
	if state != State.RACE:
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			swipes.erase(event.index)
			pedals.erase(event.index)
		else:
			swipe(event.index, event.position, event.pressed, not event.pressed)
	elif event is InputEventScreenDrag:
		swipe(event.index, event.position, false, false)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			swipe(-1, event.position, event.pressed, not event.pressed)
		elif event is InputEventMouseMotion:
			swipe(-1, event.position, false, false)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()
	elif state == State.RACE:
		if event.is_action_pressed("ui_left"):
			change_lane(-1)
		elif event.is_action_pressed("ui_right"):
			change_lane(1)

func _physics_process(delta: float) -> void:
	if state == State.RACE:
		update_race(delta)
	elif state == State.CRASH:
		update_particles(delta)
		crash_time += delta
		if crash_time >= 0.7:
			show_screen(State.OVER)
	queue_redraw()

func update_race(delta: float) -> void:
	var gas := gear == 1
	var brake := gear == -1
	var model: Dictionary = Garage.MODELS[garage.active]
	var pace: float = model.cruise + 40.0 * density()
	if brake:
		pace = 75.0
	elif gas:
		pace = garage.max_speed(garage.active)
	var rate := 330.0 if brake else garage.acceleration(garage.active)
	if Track.icy(distance, garage.active_map) and speed > pace:
		rate = minf(rate, 84.0 if brake else 48.0)
	speed = move_toward(speed, pace, delta * rate)
	var previous_offset := road_offset
	var on_ice := Track.icy(distance + speed * delta, garage.active_map)
	var remaining: float = Track.LANES[target_lane] - road_offset
	var turn_speed: float = signf(remaining) * model.turn
	if on_ice:
		# Loss of grip delays changes of direction, but a swipe still settles in one lane.
		turn_speed = move_toward(steering_velocity, turn_speed * 0.53, 950.0 * delta)
	var step := turn_speed * delta
	if is_zero_approx(remaining) or (signf(step) == signf(remaining) and absf(step) >= absf(remaining)):
		road_offset = Track.LANES[target_lane]
		steering_velocity = 0.0
	else:
		road_offset = clampf(road_offset + step, Track.LANES.front(), Track.LANES.back())
		steering_velocity = turn_speed
	if bot:
		var old_bot_offset := bot.offset
		bot.steer(delta, objects, garage.active_map, traffic_scale(), distance, speed, road_offset, target_lane)
		if absf(distance - bot.distance) < Sprint.SIDE_BY_SIDE and absf(road_offset - bot.offset) < Sprint.SIDE_GAP:
			# Both moved towards the same lane during this frame. Cancel the merge.
			road_offset = previous_offset
			steering_velocity = 0.0
			bot.offset = old_bot_offset
			# Return both racers to lane centres on their own side of the gap.
			var player_left := road_offset < bot.offset
			var lane_width: float = Track.LANES[1] - Track.LANES[0]
			var from_left: float = (road_offset - Track.LANES[0]) / lane_width
			target_lane = floori(from_left) if player_left else ceili(from_left)
			bot.lane = 3 if player_left and bot.offset > Track.LANES[2] else 2
			lane_warning_until = elapsed + 0.55
		speed = bot.limit_speed(delta, distance, speed, road_offset)
		# Compare finish times inside the frame, including a photo finish.
		var finish_time := (Sprint.LENGTH - distance) / speed
		var rival_time := (Sprint.LENGTH - bot.distance) / bot.speed
		if minf(finish_time, rival_time) <= delta:
			result = "ПОБЕДА" if finish_time <= rival_time else "БОТ ПОБЕДИЛ"
			delta = minf(finish_time, rival_time)
		bot.distance += bot.speed * delta
	elapsed += delta
	var flow := traffic_scale()
	# Integrate each car in road coordinates. Only the camera follows the player.
	for object in objects:
		if object.kind in [Kind.CAR, Kind.TRUCK]:
			object.at += object.motion * flow * delta
	distance += speed * delta
	player_x = Track.center(distance, garage.active_map) + road_offset
	combo_time = maxf(0.0, combo_time - delta)
	if combo_time == 0:
		combo = 0
	var oncoming := road_offset < 0
	if oncoming:
		oncoming_distance += speed * delta
	score_label.text = "ВСТРЕЧКА ×%d" % ONCOMING_MULTIPLIER if oncoming else "ОЧКИ"
	hud_score.modulate = GOLD if oncoming else WHITE
	score_label.modulate = GOLD if oncoming else MUTED
	score = int((distance + (ONCOMING_MULTIPLIER - 1) * oncoming_distance) / 10.0) + coins * 25 + pass_bonus
	# Generate beyond the leader so the bot sees the same traffic first when ahead.
	var horizon := player_y - bounds.position.y + 120.0
	var leader := maxf(bot.distance, distance) if bot else distance
	while next_wave - leader < horizon:
		var crossing := spawn_wave(next_wave)
		var spacing := traffic_spacing()
		spawn_coins(crossing, spacing)
		next_wave = crossing + spacing
	dust_time -= delta
	if dust_time <= 0.0:
		dust_time = 0.055
		burst(Vector2(player_x, player_y + 16), 2, Color("#7487a1"), 24.0, 0.24)
	update_particles(delta)
	for i in range(objects.size() - 1, -1, -1):
		var object := objects[i]
		var point := object_position(object)
		var gap := absf(point.x - player_x)
		var vehicle: bool = object.kind in [Kind.CAR, Kind.TRUCK]
		var collision_depth: float = CONTACT_DEPTH[object.kind]
		if vehicle and absf(point.y - player_y) < 15 and gap >= 28 and gap < 56 and speed >= 195:
			object.close = true
		if vehicle and object.get("close", false) and point.y > player_y + collision_depth + 2:
			object.close = false
			combo = mini(combo + 1, 5)
			combo_time = 4.0
			passes += 1
			pass_bonus += 75 * combo
			score += 75 * combo
			burst(point, 8, MINT, 55, 0.32)
		if point.y > bounds.end.y + 36 and (not bot or object.at < bot.distance - 65.0):
			objects.remove_at(i)
		elif gap < (28.0 if vehicle else 21.0):
			if absf(point.y - player_y) < collision_depth:
				if object.kind != Kind.COIN:
					result = "АВАРИЯ"
					finish_race()
					return
				if effects_on:
					sound.pickup.play()
				coins += 1
				garage.balance += 1
				save_settings()
				score += 25
				burst(point, 11, GOLD, 85.0, 0.38)
				objects.remove_at(i)
	if bot:
		sprint_hud.text = bot.status(distance)
		if not result.is_empty():
			record_score()
			show_screen(State.OVER)
			return
	var ice_ahead := Track.icy(distance + 260.0, garage.active_map)
	hint.visible = on_ice or ice_ahead or elapsed < 6
	hint.text = "ЛЁД" if on_ice else ("ВПЕРЕДИ ЛЁД" if ice_ahead else "←  СВАЙП  →")
	hint.modulate = Color("#84eaff") if on_ice or ice_ahead else WHITE
	if elapsed < lane_warning_until and not on_ice and not ice_ahead:
		hint.visible = true
		hint.text = "ЗАНЯТО"
		hint.modulate = GOLD
	hud_gear.text = ["ЗАМЕДЛИТЬ", "КРУИЗ", "ГАЗ"][gear + 1]
	hud_gear.modulate = [PINK, WHITE, MINT][gear + 1]
	hud_pass.text = "ОБГОН ×%d" % combo if combo > 0 else "ОБГОНЫ  %d" % passes
	hud_score.text = "%05d" % score
	hud_coins.text = "◆  %02d" % coins
	hud_speed.text = "%03d КМ/Ч" % int(speed * 0.72)

func traffic_scale() -> float:
	return lerpf(1.0, MAX_TRAFFIC_SCALE, clampf(elapsed / TRAFFIC_RAMP_SECONDS, 0.0, 1.0))

func density() -> float:
	if garage.active_map == Track.CASUAL:
		return 0.0
	return clampf(score / FULL_TRAFFIC_SCORE, 0.0, 1.0)

func traffic_spacing() -> float:
	if garage.active_map == Track.CASUAL:
		return rng.randf_range(1100, 1700)
	var level := density()
	return rng.randf_range(lerpf(390, MIN_SPACING, level), lerpf(610, 375, level))

func spawn_coins(crossing: float, spacing: float) -> void:
	# Coin trails are fixed to the road, independently of moving traffic.
	var clusters := maxi(1, floori(spacing / 450))
	for index in range(clusters):
		var mid := crossing + (index + 0.5) * spacing / clusters
		var first := rng.randi_range(0, 3)
		var second := (first + rng.randi_range(1, 3)) % 4
		for lane in [first, second]:
			var count := 3 if spacing / clusters >= 360 and rng.randf() < 0.65 else 2
			for i in range(count):
				var at := mid + (i - (count - 1) * 0.5) * 48.0
				objects.append({"at": at, "lane": lane, "kind": Kind.COIN})

func lane_clear(lane: int, at: float, motion: float) -> bool:
	# Leave a path through the two right lanes even if the player changes
	# speed. Vehicles on that side accelerate together and keep their gaps.
	for old in objects:
		if old.kind == Kind.COIN:
			continue
		if lane >= 2 and old.lane >= 2:
			var required := 330.0 if garage.active_map == Track.WINTER else 220.0
			if absf(at - old.at) < required:
				return false
		elif old.lane == lane:
			# Don't let a moving vehicle run through a stationary cone before
			# both racers have passed it, even at minimum cruise speed.
			var rear := minf(distance, bot.distance) if bot else distance
			var lifetime := maxf(0.0, (old.at - rear + bounds.size.y * 0.3 + 50.0) / (75.0 - old.motion))
			if at - old.at + minf(0.0, motion - old.motion) * MAX_TRAFFIC_SCALE * lifetime < 84.0:
				return false
	return true

func spawn_wave(at: float) -> float:
	var level := density()
	var lanes := [0, 1, 2, 3]
	var count := 1
	if rng.randf() < level * 0.86:
		count += 1
	if rng.randf() < level * 0.62:
		count += 1
	var spawned := 0
	var has_truck := false
	while spawned < count and not lanes.is_empty():
		var lane: int = lanes.pop_at(rng.randi_range(0, lanes.size() - 1))
		var kind := Kind.CAR
		if lane < 2 and spawned > 0 and rng.randf() < 0.12:
			kind = Kind.CONE
		elif not has_truck and garage.active_map != Track.CASUAL and rng.randf() < 0.12 + level * 0.12:
			kind = Kind.TRUCK
		var motion: float = 0.0 if kind == Kind.CONE else TRAFFIC_SPEED[lane]
		var world := at + rng.randf_range(-64, 64)
		if not lane_clear(lane, world, motion):
			continue
		var skins := trucks.size() if kind == Kind.TRUCK else rivals.size()
		objects.append({"at": world, "lane": lane, "kind": kind, "motion": motion,
			"skin": rng.randi_range(0, skins - 1)})
		has_truck = has_truck or kind == Kind.TRUCK
		spawned += 1
	return at

func object_position(object: Dictionary) -> Vector2:
	return Vector2(Track.center(object.at, garage.active_map) + Track.LANES[object.lane], player_y + distance - object.at)

func record_score() -> void:
	var local: Array = map_records.get(garage.active_map, [])
	new_record = score > 0 and (local.is_empty() or score > local[0])
	if score <= 0:
		return
	for board in [records, local]:
		board.append(score)
		board.sort()
		board.reverse()
		if board.size() > 5:
			board.resize(5)
	map_records[garage.active_map] = local
	save_settings()

func finish_race() -> void:
	record_score()
	crash_time = 0.0
	burst(Vector2(player_x, player_y), 34, PINK, 155.0, 0.65)
	burst(Vector2(player_x, player_y), 24, GOLD, 115.0, 0.53)
	if effects_on:
		sound.impact.play()
	show_screen(State.CRASH)

func burst(point: Vector2, count: int, color: Color, strength: float, duration: float) -> void:
	for i in range(count):
		var lifetime := rng.randf_range(duration * 0.45, duration)
		particles.append({
			"position": point + Vector2(rng.randf_range(-6, 6), 0),
			"velocity": Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(strength * 0.2, strength),
			"life": lifetime, "max_life": lifetime, "color": color, "size": rng.randi_range(2, 5),
		})

func update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var particle := particles[i]
		particle.life -= delta
		if particle.life <= 0.0:
			particles.remove_at(i)
		else:
			particle.position += (particle.velocity + Vector2(0, 36)) * delta

func paint_sprite(texture: Texture2D, point: Vector2, scale_px: float, stretch_x := 1.0) -> void:
	var size_px := texture.get_size() * Vector2(scale_px * stretch_x, scale_px)
	draw_texture_rect(texture, Rect2((point - size_px / 2.0).round(), size_px), false)

func _draw() -> void:
	hud_art.queue_redraw()
	var racing := state in [State.RACE, State.CRASH, State.OVER, State.PAUSE]
	night.visible = (racing and garage.active_map == Track.NIGHT) or (state == State.MAPS and route_preview == Track.NIGHT)
	if state == State.MAPS:
		Track.paint(self, 590 if route_preview == Track.WINTER else 0, bounds, player_y, route_preview)
		if route_preview == Track.NIGHT:
			night.begin(self, bounds, player_y)
			var preview_pos := Vector2(Track.center(player_y - 385, route_preview) + 26, 385)
			paint_sprite(player, preview_pos, 2.5)
			night.source(preview_pos, 355, 16)
			night.apply_lights()
		return
	if not racing:
		paint_showcase()
		return
	Track.paint(self, distance, bounds, player_y, garage.active_map)
	var dark := garage.active_map == Track.NIGHT
	if dark:
		night.begin(self, bounds, distance + player_y)
		night.source(Vector2(player_x, player_y), 385, 16)
		if bot:
			night.source(bot.position(distance, player_y, garage.active_map), 210, 16)
	if bot:
		var finish_y := player_y + distance - Sprint.LENGTH
		if finish_y > bounds.position.y - 20:
			for row in range(2):
				for col in range(26):
					var x := Track.center(Sprint.LENGTH, garage.active_map) - 104 + col * 8
					draw_rect(Rect2(x, finish_y - 8 + row * 8, 8, 8), WHITE if (row + col) % 2 else Color.BLACK)
	# Coins sit on the road and can pass behind moving traffic.
	for object in objects:
		if object.kind == Kind.COIN and object.at - distance < player_y - bounds.position.y + 16:
			var spin := 0.45 + 0.55 * absf(sin(elapsed * 10.0 + object.at / 70.0))
			paint_sprite(coin_sprite, object_position(object), 2.0, spin)
	for object in objects:
		if object.kind == Kind.COIN:
			continue
		var point := object_position(object)
		if dark and object.kind != Kind.CONE and point.y >= bounds.position.y - 170 and point.y <= bounds.end.y + 170:
			night.source(point, -158 if object.motion < 0 else 158, 30 if object.kind == Kind.TRUCK else 16)
		if point.y < bounds.position.y - 36 or point.y > bounds.end.y + 36:
			continue
		match object.kind:
			Kind.CAR, Kind.TRUCK:
				var sprite: ImageTexture = trucks[object.skin] if object.kind == Kind.TRUCK else rivals[object.skin]
				if object.get("motion", 0) < 0:
					draw_set_transform(point, PI)
					paint_sprite(sprite, Vector2.ZERO, 2.4)
					draw_set_transform(Vector2.ZERO)
				else:
					paint_sprite(sprite, point, 2.4)
			Kind.CONE:
				paint_sprite(cone_sprite, point, 2.5)
	for particle in particles:
		var color: Color = particle.color
		color.a = particle.life / particle.max_life
		draw_rect(Rect2(particle.position.round(), Vector2.ONE * particle.size), color)
	if bot:
		var rival := bot.position(distance, player_y, garage.active_map)
		if rival.y >= bounds.position.y - 25 and rival.y <= bounds.end.y + 48:
			draw_rect(Rect2(rival + Vector2(-14, -11), Vector2(28, 32)), Color("#101426aa"))
			paint_sprite(bot_sprite, rival, 2.5)
			var below := rival.y > player_y and rival.y - player_y < 78 and absf(rival.x - player_x) < 40
			var label_y := 27 if below else -45
			draw_rect(Rect2(rival + Vector2(-17, label_y), Vector2(34, 18)), Color("#641c39"))
			draw_string(ThemeDB.fallback_font, rival + Vector2(-17, label_y + 14), "БОТ", HORIZONTAL_ALIGNMENT_CENTER, 34, 12, WHITE)
			var arrow := 27 if below else -27
			draw_colored_polygon(PackedVector2Array([rival + Vector2(-5, arrow), rival + Vector2(5, arrow), rival + Vector2(0, arrow * 0.8)]), PINK)
	if state in [State.RACE, State.PAUSE] or (state == State.OVER and result != "АВАРИЯ"):
		var point := Vector2(player_x, player_y)
		draw_rect(Rect2(point + Vector2(-14, -11), Vector2(28, 32)), Color("#101426aa"))
		draw_set_transform(point, steering_velocity / 1200.0)
		paint_sprite(player, Vector2.ZERO, 2.5)
		if gear == -1:
			for x in [-12, 8]:
				draw_rect(Rect2(x, 12, 4, 3), Color("#ff486d"))
		draw_set_transform(Vector2.ZERO)
	elif state == State.CRASH and crash_time < 0.42:
		paint_sprite(blast_sprite, Vector2(player_x, player_y), 2.7 + 7.0 * crash_time)
	if dark:
		night.apply_lights()

func draw_hud() -> void:
	if state not in [State.RACE, State.CRASH, State.OVER, State.PAUSE]:
		return
	if state == State.RACE:
		hud_art.draw_rect(Rect2(bounds.position, Vector2(bounds.size.x, hud_top + (108 if bot else 79))), Color("#10162bf4"))
		for bar in range(24):
			var color := MINT if bar < speed / garage.max_speed(garage.active) * 24 else Color("#374562")
			hud_art.draw_rect(Rect2(15 + bar * 11, bounds.position.y + hud_top + 68, 9, 3), color)
		hud_art.draw_rect(Rect2(104, bounds.end.y - 68, 152, 47), Color("#111831ec"))
		for i in range(4):
			var color := MINT if i == target_lane else Color("#5d6882")
			hud_art.draw_rect(Rect2(129 + i * 26, bounds.end.y - 33, 22, 4), color)
		for side in [-1, 1]:
			var center := pedal_center(side) + Vector2(0, bounds.position.y)
			var color := PINK if side < 0 else MINT
			hud_art.draw_circle(center, 39, Color("#0e1933ed"), true, -1, true)
			if gear == side:
				hud_art.draw_circle(center, 38, Color(color, 0.32), true, -1, true)
			hud_art.draw_circle(center, 38, color, false, 4 if gear == side else 2, true)
		if hint.visible:
			hud_art.draw_rect(Rect2(104, bounds.end.y - 109, 152, 33), Color("#111831ed"))
	else:
		hud_art.draw_rect(bounds, Color("#080c2066"))

func paint_showcase() -> void:
	draw_rect(bounds, Color("#0c1128"))
	var horizon := 245
	var top := floori(bounds.position.y)
	for y in range(top, horizon, 4):
		var t := float(y - top) / (horizon - top)
		var color := Color("#302361").lerp(Color("#fb557e"), t)
		draw_rect(Rect2(bounds.position.x, y, bounds.size.x, 4), color)
	for y in range(-65, 66, 3):
		if y > 0 and y % 12 == 0:
			continue
		var radius := floorf(sqrt(65 * 65 - y * y))
		draw_rect(Rect2(180 - radius, 200 + y, radius * 2, 3), Color("#ffdf86"))
	for i in range(floori(bounds.position.x / 16), ceili(bounds.end.x / 16)):
		var height := 12 + posmod(i * i * 13 + 19, 53)
		draw_rect(Rect2(i * 16, horizon - height, 16, height), Color("#422858"))
		for y in range(horizon - height + 5, horizon, 9):
			draw_rect(Rect2(i * 16 + 4, y, 4, 2), Color("#e57985"))
	for x in [18, 328]:
		draw_set_transform(Vector2(x, 184), 0, Vector2(3, 3))
		Track.palm(self, Vector2.ZERO, true)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(bounds.position.x, horizon, bounds.size.x, 84), Color("#242346"))
	for x in range(-180, 541, 38):
		draw_line(Vector2(180 + (x - 180) * 0.36, horizon), Vector2(x, 329), Color("#633577"), 1)
	for y in [248, 254, 265, 281, 302, 328]:
		draw_rect(Rect2(bounds.position.x, y, bounds.size.x, 1), Color("#8f438b"))
	if state == State.MENU:
		draw_set_transform(Vector2(180, 242), -0.22)
		draw_rect(Rect2(-45, -49, 98, 120), Color("#101528b9"))
		paint_sprite(player, Vector2.ZERO, 8)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_rect(bounds, Color("#0b102580"))

func title_label(value: String, rect: Rect2, font_size: int, color: Color = WHITE,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	overlay.add_child(label)
	return label

func block(rect: Rect2, color: Color) -> void:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = color
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(panel)

func button_style(background: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = edge
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.border_width_bottom = 2
	style.shadow_color = Color("#070c19")
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 3)
	return style

func action(value: String, rect: Rect2, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = value
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17)
	var ink := Color("#122638") if primary else WHITE
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(key, ink)
	if primary:
		button.add_theme_stylebox_override("normal", button_style(MINT, Color("#29bca9")))
		button.add_theme_stylebox_override("hover", button_style(Color("#9affec"), MINT))
		button.add_theme_stylebox_override("pressed", button_style(Color("#32d5c0"), Color("#1c9a8b")))
	else:
		button.add_theme_stylebox_override("normal", button_style(Color("#17223a"), Color("#465776")))
		button.add_theme_stylebox_override("hover", button_style(Color("#263651"), MUTED))
		button.add_theme_stylebox_override("pressed", button_style(Color("#111929"), Color("#465776")))
	button.add_theme_stylebox_override("disabled", button_style(Color("#152035"), Color("#354360")))
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.pressed.connect(callback)
	overlay.add_child(button)
	return button

func card(y: int, height: int) -> void:
	block(Rect2(24, y, 312, height), Color("#10192bfa"))
	block(Rect2(24, y, 312, 2), Color("#495d7c"))
	block(Rect2(24, y, 32, 2), MINT)

func show_screen(next: State) -> void:
	swipes.clear()
	pedals.clear()
	state = next
	overlay.position.y = bounds.position.y if state == State.RACE else 0.0
	for control in overlay.get_children():
		overlay.remove_child(control)
		control.queue_free()
	match state:
		State.MENU:
			var heading := title_label("Yodascar", Rect2(15, 24, 330, 84), 62)
			var logo := FontVariation.new()
			logo.base_font = ThemeDB.fallback_font
			logo.variation_embolden = 1.05
			logo.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.15, 1), Vector2.ZERO)
			heading.add_theme_font_override("font", logo)
			if developer:
				action("РАЗРАБОТЧИК   ·   ВЫЙТИ", Rect2(46, 105, 268, 43), logout)
			else:
				heading.mouse_filter = Control.MOUSE_FILTER_STOP
				heading.gui_input.connect(logo_input)
				title_label("%s   ·   %d монет" % [Garage.MODELS[garage.active].name, garage.balance],
					Rect2(15, 102, 330, 26), 16, WHITE)
			action("ИГРАТЬ", Rect2(30, 332, 300, 53), start_race, true)
			action("СПРИНТ С БОТОМ  ·  2 КМ", Rect2(30, 395, 300, 46), show_screen.bind(State.DIFFICULTY))
			action("РЕКОРДЫ", Rect2(30, 508, 145, 52), open_records)
			action("ЗВУК", Rect2(185, 508, 145, 52), show_screen.bind(State.SETTINGS))
			action("ГАРАЖ", Rect2(30, 451, 300, 46), open_garage)
			action("КАРТЫ   ·   %s" % Garage.MAPS[garage.active_map].name, Rect2(30, 575, 300, 46), open_maps)
		State.DIFFICULTY:
			draw_difficulty()
		State.LOGIN:
			draw_login()
		State.MAPS:
			draw_maps()
		State.GARAGE:
			draw_garage()
		State.RACE:
			score_label = title_label("ОЧКИ", Rect2(16, hud_top + 9, 110, 22), 13, WHITE, HORIZONTAL_ALIGNMENT_LEFT)
			hud_score = title_label("%05d" % score, Rect2(16, hud_top + 30, 112, 33), 28, WHITE, HORIZONTAL_ALIGNMENT_LEFT)
			hud_coins = title_label("◆  %02d" % coins, Rect2(121, hud_top + 34, 69, 25), 17, GOLD)
			hud_speed = title_label("%03d КМ/Ч" % int(speed * 0.72), Rect2(191, hud_top + 34, 95, 25), 15, MINT)
			action("Ⅱ", Rect2(302, hud_top + 22, 42, 40), show_screen.bind(State.PAUSE))
			hud_pass = title_label("ОБГОНЫ  %d" % passes, Rect2(130, hud_top + 9, 146, 22), 13, MINT)
			if bot:
				sprint_hud = title_label(bot.status(distance), Rect2(8, hud_top + 78, 344, 26), 14, GOLD)
			hud_gear = title_label("", Rect2(104, bounds.size.y - 65, 152, 25), 14)
			for side in [-1, 1]:
				var rect := Rect2(pedal_center(side) - Vector2(40, 18), Vector2(80, 36))
				title_label("ЗАМЕДЛИТЬ" if side < 0 else "ГАЗ", rect, 11 if side < 0 else 17, PINK if side < 0 else MINT)
			hint = title_label("←  СВАЙП  →", Rect2(104, bounds.size.y - 109, 152, 33), 15)
		State.OVER:
			card(157, 326)
			var won := result == "ПОБЕДА"
			title_label(result, Rect2(30, 166, 300, 50), 33, MINT if won else PINK)
			var mode: String = Sprint.LEVELS[difficulty].name if bot else "Заезд"
			title_label("%s  ·  %d м  ·  %.1f с" % [mode, roundi(distance / 5.0), elapsed],
				Rect2(30, 210, 300, 22), 14, MUTED)
			var caption := "НОВЫЙ РЕКОРД" if new_record else "ОЧКИ"
			title_label(caption, Rect2(30, 231, 300, 24), 14, GOLD)
			title_label(str(score), Rect2(30, 253, 300, 50), 42)
			title_label("Монеты  %d   ·   Рекорд  %d" % [coins, best_score(garage.active_map)],
				Rect2(30, 307, 300, 24), 15, MUTED)
			action("ЗАНОВО", Rect2(45, 349, 270, 49), start_race.bind(bot != null), true)
			action("ГЛАВНОЕ МЕНЮ", Rect2(45, 413, 270, 46), show_screen.bind(State.MENU))
		State.RECORDS:
			card(75, 448)
			title_label("РЕКОРДЫ", Rect2(30, 89, 300, 46), 32)
			var board: Array = records if board_route < 0 else map_records.get(board_route, [])
			var route_name: String = "Все карты" if board_route < 0 else Garage.MAPS[board_route].name
			action("←", Rect2(39, 145, 44, 44), browse_records.bind(-1))
			action("→", Rect2(277, 145, 44, 44), browse_records.bind(1))
			title_label(route_name, Rect2(83, 145, 194, 44), 17, GOLD)
			for i in range(5):
				var top := 211 + i * 44
				block(Rect2(44, top, 272, 35), Color("#1b2942"))
				title_label("%02d" % (i + 1), Rect2(56, top, 40, 35), 16, MINT,
					HORIZONTAL_ALIGNMENT_LEFT)
				var value := str(board[i]) if i < board.size() else "—"
				title_label(value, Rect2(95, top, 206, 35), 19, WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
			action("НАЗАД", Rect2(44, 451, 272, 44), show_screen.bind(State.MENU))
		State.SETTINGS:
			card(164, 311)
			title_label("ЗВУК", Rect2(30, 182, 300, 55), 38)
			action("МУЗЫКА   %s" % ("ВКЛ" if music_on else "ВЫКЛ"), Rect2(44, 254, 272, 50), toggle_sound.bind(true))
			action("ЭФФЕКТЫ   %s" % ("ВКЛ" if effects_on else "ВЫКЛ"), Rect2(44, 319, 272, 50), toggle_sound.bind(false))
			action("НАЗАД", Rect2(44, 402, 272, 47), show_screen.bind(State.MENU))
		State.PAUSE:
			card(199, 224)
			title_label("ПАУЗА", Rect2(30, 216, 300, 54), 38)
			action("ПРОДОЛЖИТЬ", Rect2(44, 282, 272, 48), show_screen.bind(State.RACE), true)
			action("ГЛАВНОЕ МЕНЮ", Rect2(44, 351, 272, 45), show_screen.bind(State.MENU))
	queue_redraw()

func draw_difficulty() -> void:
	card(72, 496)
	title_label("СПРИНТ  ·  2 КМ", Rect2(30, 89, 300, 42), 30)
	title_label(Garage.MAPS[garage.active_map].name, Rect2(30, 133, 300, 28), 17, GOLD)
	title_label("Выберите сложность бота", Rect2(30, 170, 300, 28), 17, WHITE)
	var details := ["Плавный разгон", "Уверенные обгоны", "Быстрый старт и резкие манёвры"]
	for i in range(Sprint.LEVELS.size()):
		var y := 214 + i * 91
		action(Sprint.LEVELS[i].name.to_upper(), Rect2(45, y, 270, 47), launch_sprint.bind(i), i == difficulty)
		title_label(details[i], Rect2(32, y + 49, 296, 28), 14, MUTED)
	action("НАЗАД", Rect2(45, 500, 270, 45), show_screen.bind(State.MENU))

func launch_sprint(level: int) -> void:
	difficulty = level
	start_race(true)

func logo_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var now := Time.get_ticks_msec()
	logo_taps = logo_taps + 1 if now - last_logo_tap < 1000 else 1
	last_logo_tap = now
	if logo_taps == 5 and not developer:
		logo_taps = 0
		show_screen(State.LOGIN)

func draw_login() -> void:
	card(48, 260)
	title_label("Вход разработчика", Rect2(32, 63, 296, 42), 25)
	password = LineEdit.new()
	password.position = Vector2(43, 120)
	password.size = Vector2(274, 50)
	password.placeholder_text = "Пароль"
	password.secret = true
	password.max_length = 64
	password.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	password.add_theme_font_size_override("font_size", 18)
	password.text_submitted.connect(func(_value): login())
	overlay.add_child(password)
	login_message = title_label("Прогресс игрока сохранится", Rect2(32, 178, 296, 32), 15, MUTED)
	action("НАЗАД", Rect2(43, 231, 128, 50), show_screen.bind(State.MENU))
	action("ВОЙТИ", Rect2(187, 231, 130, 50), login, true)

func login() -> void:
	var valid := password.text.strip_edges().sha256_text() == PASSWORD_HASH
	password.clear()
	if not valid:
		login_message.text = "Неверный пароль"
		login_message.add_theme_color_override("font_color", PINK)
		return
	developer = true
	garage = Garage.new()
	garage.unlock_all()
	garage.active_map = Track.CASUAL
	records.clear()
	map_records.clear()
	player = previews[garage.active]
	show_screen(State.MENU)

func logout() -> void:
	developer = false
	garage = Garage.new()
	records.clear()
	map_records.clear()
	load_settings()
	sound.settings(music_on, effects_on)
	player = previews[garage.active]
	show_screen(State.MENU)

func best_score(route: int) -> int:
	var board: Array = map_records.get(route, [])
	return 0 if board.is_empty() else board[0]

func open_records() -> void:
	board_route = garage.active_map
	show_screen(State.RECORDS)

func browse_records(direction: int) -> void:
	var count := Garage.MAPS.size() if developer else Track.CASUAL
	board_route = posmod(board_route + 1 + direction, count + 1) - 1
	show_screen(State.RECORDS)

func open_maps() -> void:
	route_preview = garage.active_map
	show_screen(State.MAPS)

func browse_map(step: int) -> void:
	var count := Garage.MAPS.size() if developer else Track.CASUAL
	route_preview = posmod(route_preview + step, count)
	show_screen(State.MAPS)

func choose_map() -> void:
	if garage.select_map(route_preview):
		save_settings()
		show_screen(State.MENU)

func draw_maps() -> void:
	var route: Dictionary = Garage.MAPS[route_preview]
	card(50, 129)
	title_label("Рекорд  %d" % best_score(route_preview), Rect2(30, 139, 300, 29), 16, MINT)
	title_label(route.name, Rect2(30, 60, 300, 46), 26)
	title_label("Баланс   ◆ %d" % garage.balance, Rect2(30, 107, 300, 34), 18, GOLD)
	action("←", Rect2(16, 275, 56, 58), browse_map.bind(-1))
	action("→", Rect2(288, 275, 56, 58), browse_map.bind(1))
	card(420, 166)
	var owned: bool = garage.unlocked[route_preview]
	var caption := "ВЫБРАТЬ" if owned else "ОТКРЫТЬ   ◆ %d" % route.price
	if garage.active_map == route_preview:
		caption = "ВЫБРАНО"
	var buy := action(caption, Rect2(42, 443, 276, 52), choose_map, true)
	buy.disabled = garage.active_map == route_preview or (not owned and garage.balance < route.price)
	action("НАЗАД", Rect2(42, 514, 276, 48), show_screen.bind(State.MENU))

func open_garage() -> void:
	browsing = garage.active
	show_screen(State.GARAGE)

func change_model(step: int) -> void:
	browsing = posmod(browsing + step, previews.size())
	show_screen(State.GARAGE)

func purchase(upgrading: bool) -> void:
	var success := garage.upgrade(browsing) if upgrading else garage.select(browsing)
	if success:
		player = previews[garage.active]
		save_settings()
		show_screen(State.GARAGE)

func draw_garage() -> void:
	var model: Dictionary = Garage.MODELS[browsing]
	var level: int = garage.levels[browsing]
	card(43, 555)
	title_label("ГАРАЖ", Rect2(30, 55, 300, 48), 32)
	title_label("Баланс   ◆ %d" % garage.balance, Rect2(30, 105, 300, 28), 18, GOLD)
	var preview := TextureRect.new()
	block(Rect2(106, 142, 148, 122), Color("#242a48"))
	for i in range(6):
		block(Rect2(110, 150 + 19 * i, 140, 1), Color("#46446d"))
	block(Rect2(107, 260, 146, 3), MINT)
	preview.texture = previews[browsing]
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.position = Vector2(138, 150)
	preview.size = Vector2(84, 105)
	overlay.add_child(preview)
	action("←", Rect2(42, 170, 56, 58), change_model.bind(-1))
	action("→", Rect2(262, 170, 56, 58), change_model.bind(1))
	var types := ["Хэтчбек", "Купе", "Седан", "Спорткар", "Пикап", "Багги", "Болид"]
	title_label("%s  ·  %s" % [model.name, types[browsing]], Rect2(32, 264, 296, 40), 22, MINT)
	title_label("Макс. скорость   %d км/ч" % int(garage.max_speed(browsing) * 0.72),
		Rect2(32, 310, 296, 28), 17)
	title_label("Разгон   %d км/ч за секунду" % int(garage.acceleration(browsing) * 0.72),
		Rect2(32, 338, 296, 28), 15, MUTED)
	var selected := browsing == garage.active
	var caption := "ВЫБРАНО" if selected else "ВЫБРАТЬ"
	if level < 0:
		caption = "КУПИТЬ   ◆ %d" % model.price
	var choose := action(caption, Rect2(42, 382, 276, 48), purchase.bind(false), true)
	choose.disabled = selected or (level < 0 and garage.balance < model.price)
	if level >= 0 and level < Garage.PRICES.size():
		var price: int = Garage.PRICES[level]
		var improve := action("УЛУЧШИТЬ %d/3   ◆ %d" % [level, price],
			Rect2(42, 442, 276, 48), purchase.bind(true))
		improve.disabled = garage.balance < price
		var gain := int((garage.max_speed(browsing) + 15) * 0.72) - int(garage.max_speed(browsing) * 0.72)
		title_label("+%d км/ч и быстрее разгон" % gain, Rect2(32, 494, 296, 28), 14, MUTED)
	else:
		var hint := "Максимальный уровень" if level >= 0 else "Собирайте монеты на трассе"
		title_label(hint, Rect2(32, 450, 296, 42), 16, GOLD)
	action("НАЗАД", Rect2(42, 530, 276, 48), show_screen.bind(State.MENU))

func toggle_sound(music_setting: bool) -> void:
	if music_setting:
		music_on = not music_on
	else:
		effects_on = not effects_on
	sound.settings(music_on, effects_on)
	save_settings()
	show_screen(State.SETTINGS)
