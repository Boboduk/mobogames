extends RefCounted

const Track = preload("res://scripts/track.gd")
# 5 world units per metre (the speedometer converts units/s to km/h with 0.72).
const LENGTH := 10000.0
const START_SPEED := 92.0
var distance := 0.0
var speed := START_SPEED
var lane := 3
var offset: float = Track.LANES[lane]
var top_speed: float
var acceleration: float
var turn: float

func _init(max_speed: float, accel: float, steering: float) -> void:
	top_speed = max_speed * 0.97
	acceleration = accel * 1.06
	turn = steering

# The rival reads the same moving traffic as the player. The two racing
# cars are non-contact so the rival cannot box the player into an obstacle.
func steer(delta: float, traffic: Array[Dictionary], route: int) -> void:
	var icy := Track.icy(distance, route)
	var lateral := turn * (0.53 if icy else 1.0)
	var lookahead := 65.0 + speed * (52.0 / lateral + 0.10)
	var other := 5 - lane
	var blocked := false
	var can_pass := true
	for car in traffic:
		if car.kind == 0:
			continue
		var gap: float = car.at - distance
		if car.lane == lane and gap > 0 and gap < lookahead:
			blocked = true
		if car.lane == other and gap > -58.0 and gap < lookahead:
			can_pass = false
	if blocked and can_pass:
		lane = other
	var target := top_speed
	if blocked and not can_pass:
		target = 50.0
	elif not is_equal_approx(offset, Track.LANES[lane]):
		target *= 0.88
	offset = move_toward(offset, Track.LANES[lane], lateral * delta)
	speed = move_toward(speed, target, delta * (acceleration if speed < target else 260.0))

func position(camera: float, player_y: float, route: int) -> Vector2:
	return Vector2(Track.center(distance, route) + offset, player_y + camera - distance)

func status(camera: float) -> String:
	var meters := ceili(maxf(0, LENGTH - camera) / 5.0)
	var gap := roundi((camera - distance) / 5.0)
	var rank := "РЯДОМ" if gap == 0 else ("ВЫ ВПЕРЕДИ" if gap > 0 else "БОТ ВПЕРЕДИ") + "  %d м" % absi(gap)
	return "ФИНИШ  %d м    ·    %s" % [meters, rank]
