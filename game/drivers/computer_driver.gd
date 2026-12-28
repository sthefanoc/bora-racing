class_name ComputerDriver extends Driver
## Drives a car around any track by following a line, for computer opponents.
##
## It gives the same three commands as a player and knows only the line, the car's
## stats and how the car is moving. In each tick it finds its place on the line,
## steers along the arc that leads to a point farther ahead and chooses a speed, with the
## bends in mind that it still has to brake for.
##
## A car that gets nowhere reverses, and if that does not help it is put back on the road.

## It looks ahead at least this many times the radius of the car's tightest turn. With a
## closer point, a slow car beside the line would drive across it instead of joining it.
const LOOK_AHEAD_RADII := 2.0
## At speed it looks this many seconds ahead. More cuts corners more, which is faster
## until the car touches the wall on the inside.
const LOOK_AHEAD_TIME := 0.38
## Up to this angle between the nose and the point ahead it drives at full speed.
const FULL_SPEED_ANGLE := deg_to_rad(30.0)
## From this angle on it drives at the speed of its tightest turn.
const SLOW_ANGLE := deg_to_rad(90.0)
## It brakes so hard that it has the right speed for where it will be after this time.
const BRAKE_TIME := 0.1
## The distance that it looks ahead is divided into this many steps to measure bends.
const BEND_STEPS := 8
## The least that counts for [member cornering]. Code can set less than the inspector
## allows, and with 0 the car would never drive off.
const LEAST_CORNERING := 0.1

## How far from the last place it looks for the new one, each way along the line and in
## px. A car moves 6 px per tick, but on the inside of a bend its place moves faster.
const SEARCH_REACH := 60.0
const SEARCH_STEP := 10.0
## A car never moves farther in a tick than its velocity takes it, apart from being
## pushed out of a wall by a fraction of a px. After a longer move, which is a reset,
## the last place means nothing.
const PUSH_OUT := 1.0

## After getting nowhere for this many seconds, the car reverses. See [Headway]. A car that
## accelerates by 30 px/s² or less needs longer for the first 20 px, so it would never get
## going. For such a car, raise this.
const PATIENCE := 1.0
## How long it reverses, in seconds. It picks a new time for each try, so that two cars
## that block each other do not do the same forever.
const SHORTEST_REVERSE := 0.4
const LONGEST_REVERSE := 0.9
## After reversing it drives this many px beside the line, on a random side, until it has
## come this many px farther. Two cars that meet nose to nose get past each other that way.
const ASIDE := 35.0
const ASIDE_WAY := 150.0
## If reversing did not get it past the place where it got stuck, it is put back on the
## road, but not before this many seconds have passed since then.
const RESET_TIME := 3.0
## It is put back this far before the gate it passed last, in px. If it stood right on the
## line and the gate has not counted it yet, it still gets the chance to pass.
const GATE_DISTANCE := 20.0
## If another car is in the way there, it tries this many places, each this many px
## farther back.
const SPOT_COUNT := 10
const SPOT_STEP := 40.0
## A place is free if no car gets there within this many seconds.
const CLEAR_TIME := 1.0

## It looks at the cars up to this far away, in px.
const SIGHT := 600.0
## It steers by up to this many px more to the side while it is not yet where it should be.
## Aiming at a point ahead alone would let it cut corners into the car beside it.
const MOST_CORRECTION := 20.0
## In a bend, driving outside of the line counts only this much, from 0 to 1. The bend is wider
## there, but it takes time to get out there, and with the full speed for it the car would run
## into the wall.
const OUTSIDE_SHARE := 0.5
## For this it looks at where the car will be to the side in this many seconds. Else it would
## swing past the place, and into the wall if that is near.
const SWING_TIME := 0.2

@export_group("Skill")
## Speed in bends, as a share of the highest one at which the car can still follow them.
## Above 1 changes little on a wide road, but on a narrow one the car hits the wall.
@export_range(0.5, 1.5, 0.05) var cornering := 1.0
## How late it brakes: the share of the brakes that it plans to use. The closer to 1, the
## later, and the less is left to correct a mistake.
@export_range(0.1, 1.0, 0.05) var braking := 0.9
@export_group("")

## The line to follow, closed and drawn in race direction. Every track has one, called
## RacingLine. Another line on the same road works too.
@export var racing_line: Path2D
## The track's Gates. A stuck car is put back at the one it passed last. Without them, it
## is put back on the line where it is.
@export var gates: Node2D
## The same number gives the same driving, as long as the other cars also drive the same. Give
## each driver in a race another one, or two that block each other make the same moves
## forever. 0 makes every drive a little different.
@export var random_seed := 0:
	set(value):
		random_seed = value
		if value == 0:
			_random.randomize()
		else:
			_random.seed = value

## Where the car is on the line, in px from its beginning. Read only.
var place := 0.0

# Where the car was at the last call, in global coordinates. INF before the first.
var _last_position := Vector2.INF

# How far the car has come since it was last put down, in px along the line. Driving the
# wrong way takes some off again.
var _way := 0.0
# How it gets on since it was put down, and since it last stopped reversing.
var _overall := Headway.new()
var _attempt := Headway.new()
# Whether reversing has been tried since the car got stuck.
var _has_reversed := false
# Seconds left to reverse.
var _reverse_left := 0.0
# Seconds that the car then still needs to come to a stop and roll forward again. Not
# read from its speed, because another car could be pushing it backward all the time.
var _roll_left := 0.0
# How far beside the line it drives, in px, and up to which _way.
var _aside := 0.0
var _aside_until := -INF
# Where it drives now, in px to the left of the line.
var _side := 0.0
var _traffic := Traffic.new()
var _random := RandomNumberGenerator.new()


func drive(car: Car) -> void:
	_update_place(car)
	_get_unstuck(car)
	var ahead := maxf(LOOK_AHEAD_RADII * _get_turn_radius(car.stats, 0.0),
			LOOK_AHEAD_TIME * absf(car.speed))
	var fastest := INF
	if _way < _aside_until:
		# Getting unstuck may take a push, so it does not make way for others.
		_side = _aside
	else:
		fastest = _avoid_others(car, ahead)
	var target := _sample(place + ahead)
	if _side != 0.0:
		target += _side * _sample_direction(place + ahead).orthogonal()
	var aim := racing_line.to_global(target) - car.global_position
	var angle := angle_difference(car.global_rotation, aim.angle())
	car.steer = _get_steer(car, angle, aim.length())
	if _reverse_left > 0.0:
		car.throttle = 0.0
		car.brake = 1.0
	else:
		fastest = minf(fastest, _get_speed_for_angle(car.stats, angle))
		_hold_speed(car, minf(fastest, _get_speed_for_bends(car, place, ahead)))


## Sets [member _side] so that the car gets around the others. Returns the highest speed, in
## px/s, that does not run into one ahead.
func _avoid_others(car: Car, ahead: float) -> float:
	var others: Array[Sighting] = []
	# A car that drives through the others does not have to avoid them.
	if car.is_in_group(&"cars"):
		others = _look_around(car, ahead)
	var me := Sighting.of(car, racing_line, place)
	_traffic.update(me, others, car.stats.brake_deceleration, car.get_physics_process_delta_time())
	_side = _traffic.side
	if _side != 0.0:
		var soon := me.side + me.side_speed * SWING_TIME
		_side += clampf(_side - soon, -MOST_CORRECTION, MOST_CORRECTION)
	return _traffic.speed_limit


## Follows the car along the line. Only the line around the last place counts: if it
## leaves the center of the road, a neighboring road's piece of it can be the closest.
func _update_place(car: Car) -> void:
	var position := car.global_position
	var longest_move := car.velocity.length() * car.get_physics_process_delta_time() + PUSH_OUT
	var local := racing_line.to_local(position)
	# The first call is a jump too, because INF is farther than any move.
	if _last_position.distance_to(position) <= longest_move:
		var half := racing_line.curve.get_baked_length() / 2.0
		var last_place := place
		place = _find_place_nearby(local)
		_way += wrapf(place - last_place, -half, half)
	else:
		_begin_at(racing_line.curve.get_closest_offset(local))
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


## Forgets everything about the way so far, for a car that was just put down.
func _begin_at(offset: float) -> void:
	place = offset
	_way = 0.0
	_reverse_left = 0.0
	_roll_left = 0.0
	_aside_until = -INF
	_traffic.clear()
	_overall.begin()
	_attempt.begin()


## Notices when the car is stuck, and then lets it reverse or puts it back.
func _get_unstuck(car: Car) -> void:
	var delta := car.get_physics_process_delta_time()
	var direction := racing_line.global_rotation + _sample_direction(place).angle()
	var off_course := absf(angle_difference(car.global_rotation, direction))
	_overall.update(_way, off_course, delta)
	if _overall.idle_for == 0.0:
		_has_reversed = false
	if _reverse_left > 0.0:
		_reverse_left -= delta
		_roll_left = maxf(-car.speed, 0.0) / maxf(car.stats.acceleration, 1.0)
		_attempt.begin()
		return
	if _roll_left > 0.0:
		_roll_left -= delta
		return
	_attempt.update(_way, off_course, delta)
	if _attempt.idle_for < PATIENCE:
		return
	if _has_reversed:
		if _overall.idle_for < RESET_TIME or _put_back(car):
			return
	_has_reversed = true
	_aside = ASIDE if _random.randf() < 0.5 else -ASIDE
	_aside_until = _way + ASIDE_WAY
	_reverse_left = _random.randf_range(SHORTEST_REVERSE, LONGEST_REVERSE)


## Puts the car on the line at the gate it passed last, facing forward. Returns false if
## other cars are in the way everywhere.
func _put_back(car: Car) -> bool:
	var curve := racing_line.curve
	for i: int in SPOT_COUNT:
		var offset := fposmod(
				place - _get_way_back() - i * SPOT_STEP, curve.get_baked_length())
		if _is_free(offset, car):
			car.reset_to(
					racing_line.global_transform * curve.sample_baked_with_rotation(offset))
			_begin_at(offset)
			return true
	return false


## Returns how far back along the line to put the car, in px.
##
## Never forward, and never behind a gate that it has not passed since it was last put
## down, for example on the grid. So it gains nothing, and the gate it has to pass next is
## still ahead. That is why this does not have to ask the race.
func _get_way_back() -> float:
	if gates == null:
		return 0.0
	var curve := racing_line.curve
	var way_back := INF
	for gate: Node2D in gates.get_children():
		var offset := curve.get_closest_offset(racing_line.to_local(gate.global_position))
		way_back = minf(
				way_back, fposmod(place - offset, curve.get_baked_length()) + GATE_DISTANCE)
	return clampf(_way, 0.0, way_back)


## Returns whether [param car] would touch no other car at the place [param offset] on the
## line, also not one that is just coming along the road.
func _is_free(offset: float, car: Car) -> bool:
	for other: Car in car.get_tree().get_nodes_in_group(&"cars"):
		if other == car:
			continue
		var seen := Sighting.of(other, racing_line, offset)
		var room := (car.get_half_size() + other.get_half_size()).length()
		var gap_later := seen.gap + seen.speed * CLEAR_TIME
		var is_there := (minf(seen.gap, gap_later) < room and maxf(seen.gap, gap_later) > -room)
		if is_there and absf(seen.side) < room:
			return false
	return true


## Returns all other cars nearby. [param ahead] is how far it looks ahead, in px.
func _look_around(car: Car, ahead: float) -> Array[Sighting]:
	var stats := car.stats
	var seen: Array[Sighting] = []
	for other: Car in car.get_tree().get_nodes_in_group(&"cars"):
		if other == car or other.global_position.distance_to(car.global_position) > SIGHT:
			continue
		var sighting := Sighting.of(other, racing_line, place)
		sighting.find_edges(racing_line)
		# As fast as it can get until there, if the bends allow it.
		var gaining := 2.0 * stats.acceleration * maxf(sighting.gap, 0.0)
		sighting.own_speed = minf(sqrt(car.speed * car.speed + gaining), stats.max_speed)
		if sighting.gap > 0.0 and sighting.speed < sighting.own_speed:
			sighting.own_speed = minf(
					sighting.own_speed, _get_speed_for_bends(car, sighting.place, ahead))
		seen.append(sighting)
	return seen


## Returns the point of the line at [param offset], which may lie before its beginning
## or beyond its end.
func _sample(offset: float) -> Vector2:
	var curve := racing_line.curve
	return curve.sample_baked(fposmod(offset, curve.get_baked_length()))


## Returns the direction of the line at [param offset], see [method _sample].
func _sample_direction(offset: float) -> Vector2:
	var curve := racing_line.curve
	return curve.sample_baked_with_rotation(fposmod(offset, curve.get_baked_length())).x


## Returns the steering for the arc that starts along the nose and ends at a point
## [param distance] px away, at [param angle] from the nose.
func _get_steer(car: Car, angle: float, distance: float) -> float:
	# A point behind the car needs more than the sharpest arc to one beside it.
	var bend := 2.0 * sin(clampf(angle, -PI / 2.0, PI / 2.0)) / maxf(distance, 1.0)
	var steer := clampf(bend * _get_turn_radius(car.stats, car.speed), -1.0, 1.0)
	# Rolling backward, the nose swings the other way.
	return -steer if car.speed < 0.0 else steer


## Slows down for a point far off to the side or behind, to turn on the spot.
func _get_speed_for_angle(stats: CarStats, angle: float) -> float:
	var slowdown := clampf(inverse_lerp(FULL_SPEED_ANGLE, SLOW_ANGLE, absf(angle)), 0.0, 1.0)
	return lerpf(stats.max_speed, minf(stats.get_tightest_turn_speed(), stats.max_speed), slowdown)


## Returns the highest speed, in px/s, that the car may have [constant BRAKE_TIME] after it
## was at the place [param from] and still slow down in time for every bend ahead.
##
## Steering toward a point [param look_ahead] px away cuts corners, so the car drives a
## gentler bend than the line. The bend is therefore averaged over the same distance.
func _get_speed_for_bends(car: Car, from: float, look_ahead: float) -> float:
	var stats := car.stats
	var speed := maxf(car.speed, 0.0)
	# At least 1, for a car without brakes or a driver who does not use them.
	var slowing := maxf(braking * stats.brake_deceleration, 1.0)
	var rolling := speed * BRAKE_TIME
	# What lies beyond the way to a standstill can wait. The line is closed, so one lap is
	# always enough, even for a car that hardly brakes.
	var reach := minf(rolling + speed * speed / (2.0 * slowing),
			racing_line.curve.get_baked_length())

	var step := look_ahead / BEND_STEPS
	var fastest := stats.max_speed
	var turns: Array[float] = []
	var turned := 0.0
	var end := from - look_ahead / 2.0
	var direction := _sample_direction(end)
	# Each turn adds the next step of the line, and drops the first one again.
	while end <= from + reach + look_ahead / 2.0:
		end += step
		var next := _sample_direction(end)
		turns.append(direction.angle_to(next))
		turned += turns[-1]
		direction = next
		if turns.size() < BEND_STEPS:
			continue
		var room := maxf(end - look_ahead / 2.0 - from - rolling, 0.0)
		var limit := (maxf(cornering, LEAST_CORNERING)
				* stats.get_bend_speed(_get_bend_beside(turned / look_ahead)))
		fastest = minf(fastest, sqrt(limit * limit + 2.0 * slowing * room))
		turned -= turns[turns.size() - BEND_STEPS]
	return fastest


## Returns how tight a bend of the line is for a car that drives [member _side] px beside it:
## tighter on the inside, wider on the outside. [param bend] is positive to the right.
func _get_bend_beside(bend: float) -> float:
	var outside := bend * _side
	if outside > 0.0:
		outside *= OUTSIDE_SHARE
	return absf(bend) / maxf(1.0 + outside, 0.3)


## Sets the pedals to reach [param target] px/s and stay there.
func _hold_speed(car: Car, target: float) -> void:
	var stats := car.stats
	# A partly pressed accelerator holds that share of the top speed. Above it the car
	# coasts down, so the brake is only needed to slow down faster than that.
	car.throttle = target / stats.max_speed
	var wanted := (car.speed - target) / BRAKE_TIME
	var most := maxf(stats.brake_deceleration - stats.coast_drag, 1.0)
	car.brake = clampf((wanted - stats.coast_drag) / most, 0.0, 1.0)


## Returns the radius of the tightest turn at [param speed], in px.
static func _get_turn_radius(stats: CarStats, speed: float) -> float:
	# A parked car cannot turn, so this uses how it turns once it rolls.
	var pace := maxf(absf(speed), 1.0)
	return pace / stats.get_turn_rate(pace, 1.0)


## Tells for how long a car has been getting nowhere.
##
## Speed does not tell: a car can spin its wheels against a wall or drive in circles. So
## this looks at how far it gets along the line, and at how far it has turned toward race
## direction, because a car that turns around drives backward for a while.
class Headway:
	## The car gets somewhere when it comes this many px farther than ever before, ...
	const LEAST_WAY := 20.0
	## ... or this much closer to race direction.
	const LEAST_TURN := deg_to_rad(15.0)

	## Seconds since the car last got somewhere.
	var idle_for := 0.0

	# NAN before the first update.
	var _farthest := NAN
	var _closest := NAN

	func begin() -> void:
		_farthest = NAN

	## [param way] is how far the car has come, in px along the line, and
	## [param off_course] the angle between its nose and the race direction.
	func update(way: float, off_course: float, delta: float) -> void:
		var is_farther := is_nan(_farthest) or way >= _farthest + LEAST_WAY
		if is_farther or off_course <= _closest - LEAST_TURN:
			_farthest = way if is_farther else _farthest
			_closest = off_course
			idle_for = 0.0
		else:
			idle_for += delta
