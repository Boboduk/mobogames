extends Node2D

const Track = preload("res://scripts/track.gd")
const Pixels = preload("res://scripts/pixels.gd")
const Sound = preload("res://scripts/sound.gd")
const SAVE := "user://neon-racing.cfg"
var save_path := SAVE
const MINT := Color("#55ffe1")
const GOLD := Color("#ffda79")
const WHITE := Color("#f0f3ff")
const MUTED := Color("#a3b1cf")
const PINK := Color("#ff699c")

enum State { GARAGE, MENU, RACE, CRASH, OVER, RECORDS, SETTINGS, PAUSE }
var state := State.MENU
var sound := Sound.new()
var rng := RandomNumberGenerator.new()
const Garage = preload("res://scripts/garage.gd")
var garage := Garage.new()
var previews: Array[ImageTexture] = []
var browsing := 0
var bounds := Rect2(0, 0, 360, 640)
var player_y := 465.0
var steering_id := -2
var steering_origin := Vector2.ZERO
var stick := 0.0
var safe_lane := 1
var player: ImageTexture
var rivals: Array[ImageTexture] = []
var coin_sprite: ImageTexture
var cone_sprite: ImageTexture
var blast_sprite: ImageTexture
var overlay := Control.new()
var hud_score: Label
var hud_coins: Label
var hud_speed: Label
var records: Array[int] = []
var music_on := true
var effects_on := true

var distance := 0.0
var attract_distance := 0.0
var elapsed := 0.0
var speed := 92.0
var next_wave := 540.0
var road_offset := 0.0
var steering_velocity := 0.0
var held := {}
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
		Pixels.car("#55ffe1", "#22b2a7", "#206c87"),
		Pixels.car("#ffed94", "#ffae25", "#b25128", 1),
		Pixels.car("#bae5ff", "#439dff", "#4040aa", 2),
		Pixels.car("#ffb8d7", "#fe407c", "#982762", 3),
	]
	rivals = [
		Pixels.car("#ff84af", "#db4078", "#8a356e"),
		Pixels.car("#c6a9ff", "#8859e5", "#543b91"),
		Pixels.car("#ffdd79", "#ed945a", "#a45256"),
	]
	coin_sprite = Pixels.sprite(Pixels.COIN, {
		"O": "#633e4b", "H": "#fff0a5", "Y": "#fff0a5", "B": "#ffca62", "L": "#e68c50",
	})
	cone_sprite = Pixels.sprite(Pixels.CONE, {
		"O": "#161629", "H": "#ff9f70", "L": "#df536e", "Y": "#fff0a5",
	})
	blast_sprite = Pixels.sprite(Pixels.BLAST, {"R": "#ff537c", "Y": "#ffad59", "H": "#fff3b0"})
	add_child(sound)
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

func layout() -> void:
	var size := get_viewport_rect().size
	position = ((size - Vector2(360, 640)) * 0.5).floor()
	bounds = Rect2(-position, size)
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
		State.RECORDS, State.SETTINGS, State.OVER, State.GARAGE:
			show_screen(State.MENU)

func load_settings() -> void:
	var save := ConfigFile.new()
	if save.load(save_path) != OK:
		return
	garage.load_from(save)
	music_on = bool(save.get_value("sound", "music", true))
	effects_on = bool(save.get_value("sound", "effects", true))
	var saved_scores = save.get_value("race", "scores", [])
	if saved_scores is Array:
		for value in saved_scores:
			if value is int and value > 0:
				records.append(value)
	records.sort()
	records.reverse()
	if records.size() > 5:
		records.resize(5)

func save_settings() -> void:
	var save := ConfigFile.new()
	garage.store(save)
	save.set_value("sound", "music", music_on)
	save.set_value("sound", "effects", effects_on)
	save.set_value("race", "scores", records)
	var result := save.save(save_path)
	if result != OK:
		push_warning("Не удалось сохранить рекорды и звук (%s)" % result)

func start_race() -> void:
	distance = 0.0
	elapsed = 0.0
	speed = 92.0
	safe_lane = 1
	next_wave = 300.0
	road_offset = 0.0
	steering_velocity = 0.0
	pass_bonus = 0
	passes = 0
	combo = 0
	combo_time = 0.0
	player_x = Track.center(0.0)
	coins = 0
	score = 0
	dust_time = 0.0
	new_record = false
	objects.clear()
	particles.clear()
	show_screen(State.RACE)

func update_pad(id: int, screen: Vector2, pressed: bool) -> void:
	var point := to_local(screen)
	if not pressed:
		held.erase(id)
		if id == steering_id:
			steering_id = -2
			stick = 0.0
		return
	if id == steering_id:
		stick = clampf((point.x - steering_origin.x) / 38.0, -1.0, 1.0)
	elif held.has(id):
		held[id] = 3 if point.y < player_y else 2
	elif point.y >= bounds.position.y + 90:
		if point.x < 180 and steering_id == -2:
			steering_id = id
			steering_origin = point
		elif point.x >= 180:
			held[id] = 3 if point.y < player_y else 2

func _input(event: InputEvent) -> void:
	if state != State.RACE:
		return
	if event is InputEventScreenTouch:
		update_pad(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventScreenDrag:
		update_pad(event.index, event.position, true)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			update_pad(-1, event.position, event.pressed)
		elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			update_pad(-1, event.position, true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if state == State.RACE:
		update_race(delta)
	elif state == State.CRASH:
		update_particles(delta)
		crash_time += delta
		if crash_time >= 0.7:
			show_screen(State.OVER)
	elif state == State.MENU:
		attract_distance += 41.0 * delta
	queue_redraw()

func update_race(delta: float) -> void:
	elapsed += delta
	var gas := held.values().has(3) or Input.is_action_pressed("ui_up")
	var brake := held.values().has(2) or Input.is_action_pressed("ui_down")
	var model: Dictionary = Garage.MODELS[garage.active]
	var pace: float = model.cruise
	if brake:
		pace = 75.0
	elif gas:
		pace = garage.max_speed(garage.active)
	speed = move_toward(speed, pace, delta * (330.0 if brake else garage.acceleration(garage.active)))
	distance += speed * delta
	var axis := clampf(stick + Input.get_axis("ui_left", "ui_right"), -1, 1)
	steering_velocity = move_toward(steering_velocity, axis * model.turn, 2100.0 * delta)
	road_offset = clampf(road_offset + steering_velocity * delta, -Track.LIMIT, Track.LIMIT)
	player_x = Track.center(distance) + road_offset
	combo_time = maxf(0.0, combo_time - delta)
	if combo_time == 0:
		combo = 0
	score = int(distance / 10.0) + coins * 25 + pass_bonus
	while next_wave - distance < player_y - bounds.position.y + 110.0:
		spawn_wave(next_wave)
		next_wave += lerpf(365, 215, density()) + rng.randf_range(0, 20)
	dust_time -= delta
	if dust_time <= 0.0:
		dust_time = 0.055
		burst(Vector2(player_x, player_y + 16), 2, Color("#7487a1"), 24.0, 0.24)
	update_particles(delta)
	for i in range(objects.size() - 1, -1, -1):
		var object := objects[i]
		var point := object_position(object)
		var gap := absf(point.x - player_x)
		if object.kind == 1 and absf(point.y - player_y) < 15 and gap >= 28 and gap < 39 and speed >= 195:
			object.close = true
		if object.kind == 1 and object.get("close", false) and point.y > player_y + 32:
			object.close = false
			combo = mini(combo + 1, 5)
			combo_time = 4.0
			passes += 1
			pass_bonus += 75 * combo
			score += 75 * combo
			burst(point, 8, MINT, 55, 0.32)
		if point.y > bounds.end.y + 30:
			objects.remove_at(i)
		elif absf(point.x - player_x) < (28.0 if object.kind == 1 else 21.0):
			var collision_depth := 30.0 if object.kind == 1 else 18.0
			if absf(point.y - player_y) < collision_depth:
				if object.kind != 0:
					finish_race()
					return
				coins += 1
				garage.balance += 1
				save_settings()
				score += 25
				sound.play_effect(false, effects_on)
				burst(point, 11, GOLD, 85.0, 0.38)
				objects.remove_at(i)
	hud_pass.text = "ОБГОН ×%d" % combo if combo > 0 else "ОБГОНЫ  %d" % passes
	hud_score.text = "%05d" % score
	hud_coins.text = "◆  %02d" % coins
	hud_speed.text = "%03d КМ/Ч" % int(speed * 0.72)

func density() -> float:
	return clampf(elapsed / 90.0, 0.0, 1.0)

func spawn_wave(at: float) -> void:
	# Leave a corridor reachable with at most one lane change per encounter.
	var choices := [1] if safe_lane != 1 else [0, 2]
	if rng.randf() < 0.7:
		safe_lane = choices[rng.randi_range(0, choices.size() - 1)]
	var first := (safe_lane + rng.randi_range(1, 2)) % 3
	for lane in range(3):
		if lane == safe_lane:
			if rng.randf() < 0.78:
				objects.append({"at": at, "lane": lane, "kind": 0})
		elif lane == first or rng.randf() < density() * 0.88:
			var kind := 2 if rng.randf() < 0.10 else 1
			var motion: float = [-0.30, 0.24, 0.34][lane]
			objects.append({"at": at, "lane": lane, "kind": kind,
				"skin": rng.randi_range(0, 2), "motion": motion if kind == 1 else 0.0})

func object_position(object: Dictionary) -> Vector2:
	# Anchor traffic to its crossing distance so braking cannot merge waves.
	var ahead: float = object.at - distance
	var relative := ahead - float(object.get("motion", 0)) * clampf(ahead, -130, 130)
	return Vector2(Track.center(distance + relative) + Track.LANES[object.lane], player_y - relative)

func finish_race() -> void:
	new_record = records.is_empty() or score > records[0]
	if score > 0:
		records.append(score)
		records.sort()
		records.reverse()
		if records.size() > 5:
			records.resize(5)
		save_settings()
	crash_time = 0.0
	burst(Vector2(player_x, player_y), 34, PINK, 155.0, 0.65)
	burst(Vector2(player_x, player_y), 24, GOLD, 115.0, 0.53)
	sound.play_effect(true, effects_on)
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
	var racing := state in [State.RACE, State.CRASH, State.OVER, State.PAUSE]
	Track.paint(self, distance if racing else attract_distance, bounds, player_y)
	if not racing:
		draw_rect(bounds, Color("#0c1022b5"))
		if state == State.MENU:
			paint_showcase()
		return
	for object in objects:
		var point := object_position(object)
		if point.y < bounds.position.y - 24 or point.y > bounds.end.y + 24:
			continue
		match object.kind:
			0:
				var spin := 0.45 + 0.55 * absf(sin(elapsed * 10.0 + object.at / 70.0))
				paint_sprite(coin_sprite, point, 2.0, spin)
			1:
				if object.get("motion", 0) < 0:
					draw_set_transform(point, PI)
					paint_sprite(rivals[object.skin], Vector2.ZERO, 2.4)
					draw_set_transform(Vector2.ZERO)
				else:
					paint_sprite(rivals[object.skin], point, 2.4)
			2:
				paint_sprite(cone_sprite, point, 2.5)
	for particle in particles:
		var color: Color = particle.color
		color.a = particle.life / particle.max_life
		draw_rect(Rect2(particle.position.round(), Vector2.ONE * particle.size), color)
	if state in [State.RACE, State.PAUSE]:
		var point := Vector2(player_x, player_y)
		draw_rect(Rect2(point + Vector2(-14, -11), Vector2(28, 32)), Color("#101426aa"))
		draw_set_transform(point, steering_velocity / 1200.0)
		paint_sprite(player, Vector2.ZERO, 2.5)
		if held.values().has(2) or Input.is_action_pressed("ui_down"):
			for x in [-12, 8]:
				draw_rect(Rect2(x, 12, 4, 3), Color("#ff486d"))
		draw_set_transform(Vector2.ZERO)
	elif state == State.CRASH and crash_time < 0.42:
		paint_sprite(blast_sprite, Vector2(player_x, player_y), 2.7 + 7.0 * crash_time)
	if state == State.RACE:
		draw_rect(Rect2(bounds.position, Vector2(bounds.size.x, 85)), Color("#0d1426dc"))
		var center := Vector2(55, player_y + 65)
		draw_circle(center, 46, Color("#10223cab"))
		draw_arc(center, 45, 0, TAU, 48, Color("#9fc1ddaa"), 1.5, true)
		draw_line(center - Vector2(34, 0), center + Vector2(34, 0), MUTED, 2)
		draw_circle(center + Vector2(stick * 32, 0), 16, MINT, true, -1, true)
		for pedal in [2, 3]:
			var y := player_y + (47 if pedal == 2 else -47)
			var color := PINK if pedal == 2 else MINT
			draw_circle(Vector2(312, y), 38, Color("#11243ee0"))
			draw_circle(Vector2(312, y), 37, color, false, 5 if held.values().has(pedal) else 1, true)

func paint_showcase() -> void:
	draw_rect(Rect2(25, 167, 310, 168), Color("#0a1222"))
	draw_rect(Rect2(31, 173, 298, 156), Color("#26324c"))
	for y in range(177, 324, 15):
		draw_rect(Rect2(34, y, 292, 1), Color("#303e59"))
	for x in [57, 300]:
		draw_rect(Rect2(x, 173, 4, 156), PINK)
	for y in range(178, 318, 24):
		draw_rect(Rect2(119, y, 2, 11), Color("#657297"))
		draw_rect(Rect2(239, y, 2, 11), Color("#657297"))
	paint_sprite(rivals[0], Vector2(90, 224), 2.4)
	paint_sprite(rivals[1], Vector2(270, 284), 2.4)
	paint_sprite(coin_sprite, Vector2(270, 209), 2.0)
	paint_sprite(player, Vector2(180, 251), 5.5)
	draw_rect(Rect2(25, 167, 18, 3), MINT)
	draw_rect(Rect2(317, 332, 18, 3), MINT)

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
	style.set_border_width_all(1)
	style.border_width_bottom = 3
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
	held.clear()
	steering_id = -2
	stick = 0
	state = next
	overlay.position.y = bounds.position.y if state == State.RACE else 0.0
	for control in overlay.get_children():
		overlay.remove_child(control)
		control.queue_free()
	match state:
		State.MENU:
			var heading := title_label("Yodascar", Rect2(15, 58, 330, 84), 62)
			var logo := FontVariation.new()
			logo.base_font = ThemeDB.fallback_font
			logo.variation_embolden = 1.05
			logo.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.15, 1), Vector2.ZERO)
			heading.add_theme_font_override("font", logo)
			title_label("%s   ·   %d монет" % [Garage.MODELS[garage.active].name, garage.balance],
				Rect2(15, 132, 330, 26), 16, GOLD)
			action("▶   ИГРАТЬ", Rect2(30, 360, 300, 58), start_race, true)
			action("ТАБЛИЦА РЕКОРДОВ", Rect2(30, 435, 300, 48), show_screen.bind(State.RECORDS))
			action("НАСТРОЙКИ ЗВУКА", Rect2(30, 495, 300, 48), show_screen.bind(State.SETTINGS))
			action("ГАРАЖ", Rect2(30, 555, 300, 49), open_garage)
		State.GARAGE:
			draw_garage()
		State.RACE:
			title_label("ОЧКИ", Rect2(16, 9, 110, 22), 13, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
			hud_score = title_label("%05d" % score, Rect2(16, 30, 112, 33), 28, WHITE, HORIZONTAL_ALIGNMENT_LEFT)
			hud_coins = title_label("◆  %02d" % coins, Rect2(121, 34, 69, 25), 17, GOLD)
			hud_speed = title_label("%03d КМ/Ч" % int(speed * 0.72), Rect2(191, 34, 95, 25), 15, MINT)
			action("Ⅱ", Rect2(302, 22, 42, 40), show_screen.bind(State.PAUSE))
			hud_pass = title_label("ОБГОНЫ  %d" % passes, Rect2(130, 9, 146, 22), 13, MINT)
			var baseline := player_y - bounds.position.y
			title_label("ГАЗ", Rect2(272, baseline - 65, 80, 36), 16, MINT)
			title_label("ТОРМОЗ", Rect2(272, baseline + 29, 80, 36), 13, PINK)
			title_label("Рулите пальцем слева", Rect2(10, bounds.size.y - 58, 340, 28), 15)
		State.OVER:
			card(157, 326)
			title_label("АВАРИЯ", Rect2(30, 175, 300, 55), 42, PINK)
			var caption := "НОВЫЙ РЕКОРД" if new_record else "ОЧКИ"
			title_label(caption, Rect2(30, 231, 300, 24), 14, GOLD)
			title_label(str(score), Rect2(30, 253, 300, 50), 42)
			title_label("Монеты  %d   ·   Рекорд  %d" % [coins, records[0] if not records.is_empty() else 0],
				Rect2(30, 307, 300, 24), 15, MUTED)
			action("ЗАНОВО", Rect2(45, 349, 270, 49), start_race, true)
			action("ГЛАВНОЕ МЕНЮ", Rect2(45, 413, 270, 46), show_screen.bind(State.MENU))
		State.RECORDS:
			card(122, 392)
			title_label("РЕКОРДЫ", Rect2(30, 145, 300, 52), 37)
			for i in range(5):
				var top := 211 + i * 44
				block(Rect2(44, top, 272, 35), Color("#1b2942"))
				title_label("%02d" % (i + 1), Rect2(56, top, 40, 35), 16, MINT,
					HORIZONTAL_ALIGNMENT_LEFT)
				var result := str(records[i]) if i < records.size() else "—"
				title_label(result, Rect2(95, top, 206, 35), 19, WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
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
	preview.texture = previews[browsing]
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.position = Vector2(138, 150)
	preview.size = Vector2(84, 105)
	overlay.add_child(preview)
	action("◀", Rect2(42, 170, 56, 58), change_model.bind(-1))
	action("▶", Rect2(262, 170, 56, 58), change_model.bind(1))
	title_label(model.name, Rect2(32, 264, 296, 40), 28, MINT)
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
