extends RefCounted

const Track = preload("res://scripts/track.gd")
# 5 world units per metre (the speedometer converts units/s to km/h with 0.72).
const LENGTH := 10000.0
const START_SPEED := 92.0
const FOLLOW_GAP := 50.0
const SIDE_GAP := 51.0
const SIDE_BY_SIDE := FOLLOW_GAP - 0.01 # Margin for rounding when following at exactly 50 units.
enum Difficulty { EASY, NORMAL, HARD }
const LEVELS := [
	{"name": "Лёгкий", "pace": 0.86, "launch": 0.84, "steering": 0.93, "corner": 0.80},
	{"name": "Обычный", "pace": 0.965, "launch": 1.03, "steering": 1.0, "corner": 0.90},
	{"name": "Сложный", "pace": 0.9904, "launch": 1.40, "steering": 1.22, "corner": 0.99},
]
var distance := 0.0
var speed := START_SPEED
var lane := 3
var offset: float = Track.LANES[lane]
var top_speed: float
var acceleration: float
var turn: float
var difficulty: int

func _init(max_speed: float, accel: float, steering: float, level: int) -> void:
	difficulty = level
	var setup: Dictionary = LEVELS[level]
	top_speed = max_speed * setup.pace
	acceleration = accel * setup.launch
	turn = steering * setup.steering

func steer(delta: float, traffic: Array[Dictionary], route: int, traffic_scale: float,
		player_distance: float, player_speed: float, player_offset: float, player_lane: int) -> void:
	var lateral := turn * (0.53 if Track.icy(distance, route) else 1.0)
	var merge_time := 52.0 / lateral + 0.12
	var lookahead := 70.0 + speed * merge_time
	var other := 5 - lane
	var gap := player_distance - distance
	var closing := speed - player_speed
	var merge_gap := gap - closing * merge_time
	# Reserve the player's current lane and intended path until the pass is clear.
	var path_min := minf(player_offset, Track.LANES[player_lane]) - SIDE_GAP
	var path_max := maxf(player_offset, Track.LANES[player_lane]) + SIDE_GAP
	var clearance := 55.0 if difficulty == Difficulty.HARD else 70.0
	var near_merge := minf(gap, merge_gap) < clearance and maxf(gap, merge_gap) > -clearance
	var can_pass: bool = not (near_merge and Track.LANES[other] > path_min and Track.LANES[other] < path_max)
	var following: bool = gap > 0.0 and Track.LANES[lane] > path_min and Track.LANES[lane] < path_max
	var blocked: bool = following and gap < 85.0 + maxf(0.0, closing) * merge_time
	var nearest := INF
	var lead_speed := 0.0
	var yield_space := false
	for car in traffic:
		if car.lane < 2 or car.kind == 0:
			continue
		var ahead: float = car.at - distance
		# When running side by side, leave room for the leader to avoid a truck.
		# On hard the rival keeps the racing line when it has the lead.
		if player_lane == other and car.lane == player_lane and gap < 62.0:
			var yield_limit := 0.0 if difficulty == Difficulty.HARD else -25.0
			if gap >= yield_limit and closing < 35.0 and ahead > gap and ahead - gap < 185.0 + player_speed * 0.85:
				yield_space = true
		if car.lane == lane and ahead > 0 and ahead < lookahead:
			blocked = true
		if car.lane == other and ahead > -58.0 and ahead < lookahead:
			can_pass = false
		if ahead > 0 and ahead < nearest and absf(Track.LANES[car.lane] - offset) < 40.0:
			nearest = ahead
			lead_speed = car.motion * traffic_scale
	if blocked and can_pass and is_equal_approx(offset, Track.LANES[lane]):
		lane = other
	var target := top_speed
	if difficulty == Difficulty.HARD:
		# A limited recovery boost after losing time in traffic, never a position change.
		target *= 1.0 + 0.05 * clampf((gap - 90.0) / 120.0, 0.0, 1.0)
	if not is_equal_approx(offset, Track.LANES[lane]):
		target *= LEVELS[difficulty].corner
	elif blocked and not can_pass:
		if following:
			target = minf(target, player_speed + maxf(0.0, gap - 65.0) * 1.5)
		if nearest < lookahead:
			target = minf(target, lead_speed + maxf(0.0, nearest - 65.0) * 1.5)
	if yield_space:
		target = minf(target, maxf(75.0, player_speed - 95.0))
	offset = move_toward(offset, Track.LANES[lane], lateral * delta)
	speed = move_toward(speed, target, delta * (acceleration if speed < target else 420.0))
	# Even when boxed in, stay behind the last truck until fully alongside it.
	if nearest < INF:
		speed = minf(speed, lead_speed + maxf(0.0, nearest - 54.0) / delta)

# Resolve simultaneous swipes and sudden braking before either racer advances.
# A pair must have either a full lane or a full car length between them.
func limit_speed(delta: float, player_distance: float, player_speed: float, player_offset: float) -> float:
	if absf(offset - player_offset) >= SIDE_GAP:
		return player_speed
	var gap := player_distance - distance
	if gap > 0:
		speed = minf(speed, player_speed + maxf(0.0, gap - FOLLOW_GAP) / delta)
	else:
		player_speed = minf(player_speed, speed + maxf(0.0, -gap - FOLLOW_GAP) / delta)
	return player_speed

func position(camera: float, player_y: float, route: int) -> Vector2:
	return Vector2(Track.center(distance, route) + offset, player_y + camera - distance)

func status(camera: float) -> String:
	var meters := ceili(maxf(0, LENGTH - camera) / 5.0)
	var gap := roundi((camera - distance) / 5.0)
	var rank := "РЯДОМ" if gap == 0 else ("ВЫ ВПЕРЕДИ" if gap > 0 else "БОТ ВПЕРЕДИ") + "  %d м" % absi(gap)
	return "ФИНИШ  %d м    ·    %s" % [meters, rank]
