class_name ComputerDriver extends Driver
## Drives a car around any track by following a line, for computer opponents.
##
## It gives the same three commands as a player and knows only the line, the car's
## stats and how the car is moving. In each tick it finds its place on the line,
## steers along the arc that leads to a point farther ahead and chooses a speed.

## It looks ahead at least this many times the radius of the car's tightest turn. With a
## closer point, a slow car beside the line would drive across it instead of joining it.
const LOOK_AHEAD_RADII := 2.0
## At speed it looks this many seconds ahead.
const LOOK_AHEAD_TIME := 0.25
## Up to this angle between the nose and the point ahead it drives at full speed.
const FULL_SPEED_ANGLE := deg_to_rad(30.0)
## From this angle on it drives at the speed of its tightest turn.
const SLOW_ANGLE := deg_to_rad(90.0)
## It brakes so hard that a speed that is too high would be gone after this time.
const BRAKE_TIME := 0.1

## How far from the last place it looks for the new one, each way along the line and in
## px. A car moves 6 px per tick, but on the inside of a bend its place moves faster.
const SEARCH_REACH := 60.0
const SEARCH_STEP := 10.0
## A car never moves farther in a tick than its velocity takes it, apart from being
## pushed out of a wall by a fraction of a px. After a longer move, which is a reset,
## the last place means nothing.
const PUSH_OUT := 1.0

## The line to follow, closed and drawn in race direction. Every track has one, called
## RacingLine. Another line on the same road works too.
@export var racing_line: Path2D

## Where the car is on the line, in px from its beginning. Read only.
var place := 0.0

# Where the car was at the last call, in global coordinates. INF before the first.
var _last_position := Vector2.INF


func drive(car: Car) -> void:
	_update_place(car)
	var ahead := maxf(LOOK_AHEAD_RADII * _get_tightest_radius(car.stats),
			LOOK_AHEAD_TIME * absf(car.speed))
	var aim := racing_line.to_global(_sample(place + ahead)) - car.global_position
	var angle := angle_difference(car.global_rotation, aim.angle())
	car.steer = _get_steer(car, angle, aim.length())
	_hold_speed(car, _get_target_speed(car.stats, angle))


## Follows the car along the line. Only the line around the last place counts: if it
## leaves the center of the road, a neighboring road's piece of it can be the closest.
func _update_place(car: Car) -> void:
	var position := car.global_position
	var longest_move := car.velocity.length() * car.get_physics_process_delta_time() + PUSH_OUT
	var local := racing_line.to_local(position)
	# The first call is a jump too, because INF is farther than any move.
	if _last_position.distance_to(position) <= longest_move:
		place = _find_place_nearby(local)
	else:
		place = racing_line.curve.get_closest_offset(local)
	_last_position = position


func _find_place_nearby(point: Vector2) -> float:
	var nearest := place
	var shortest := INF
	var offset := place - SEARCH_REACH
	var start := _sample(offset)
	while offset < place + SEARCH_REACH:
		var end := _sample(offset + SEARCH_STEP)
		var candidate := Geometry2D.get_closest_point_to_segment(point, start, end)
		var distance := candidate.distance_squared_to(point)
		if distance < shortest:
			shortest = distance
			nearest = offset + candidate.distance_to(start)
		offset += SEARCH_STEP
		start = end
	return fposmod(nearest, racing_line.curve.get_baked_length())


## Returns the point of the line at [param offset], which may lie before its beginning
## or beyond its end.
func _sample(offset: float) -> Vector2:
	var curve := racing_line.curve
	return curve.sample_baked(fposmod(offset, curve.get_baked_length()))


## Returns the steering for the arc that starts along the nose and ends at a point
## [param distance] px away, at [param angle] from the nose.
func _get_steer(car: Car, angle: float, distance: float) -> float:
	# A point behind the car needs more than the sharpest arc to one beside it.
	var bend := 2.0 * sin(clampf(angle, -PI / 2.0, PI / 2.0)) / maxf(distance, 1.0)
	var steer := clampf(bend * _get_turn_radius(car.stats, car.speed), -1.0, 1.0)
	# Rolling backward, the nose swings the other way.
	return -steer if car.speed < 0.0 else steer


## Returns the speed to drive at, in px/s. The lowest limit counts.
func _get_target_speed(stats: CarStats, angle: float) -> float:
	# BR-056 adds the limit for the bend ahead here.
	return _get_speed_for_angle(stats, angle)


## Slows down for a point far off to the side or behind, to turn on the spot.
func _get_speed_for_angle(stats: CarStats, angle: float) -> float:
	var slowdown := clampf(inverse_lerp(FULL_SPEED_ANGLE, SLOW_ANGLE, absf(angle)), 0.0, 1.0)
	return lerpf(stats.max_speed, minf(_get_tight_turn_speed(stats), stats.max_speed), slowdown)


## Sets the pedals to reach [param target] px/s and stay there.
func _hold_speed(car: Car, target: float) -> void:
	var stats := car.stats
	# A partly pressed accelerator holds that share of the top speed. Above it the car
	# coasts down, so the brake is only needed to slow down faster than that.
	car.throttle = target / stats.max_speed
	var wanted := (car.speed - target) / BRAKE_TIME
	var most := maxf(stats.brake_deceleration - stats.coast_drag, 1.0)
	car.brake = clampf((wanted - stats.coast_drag) / most, 0.0, 1.0)


## Returns the radius of the tightest turn at [param speed], in px. It is the car's own
## turning rule from docs/architecture.md, as a radius.
static func _get_turn_radius(stats: CarStats, speed: float) -> float:
	var pace := maxf(absf(speed), 1.0)
	return maxf(pace, stats.steer_full_speed) / minf(stats.steer_rate, stats.lateral_grip / pace)


## Returns the highest speed at which the car still turns as tightly as it can.
static func _get_tight_turn_speed(stats: CarStats) -> float:
	return minf(stats.steer_full_speed, stats.lateral_grip / stats.steer_rate)


static func _get_tightest_radius(stats: CarStats) -> float:
	return _get_turn_radius(stats, _get_tight_turn_speed(stats))
