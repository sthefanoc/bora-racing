class_name Traffic extends RefCounted
## Decides how a computer driver gets around the other cars: how far beside the racing line
## it should drive, and how fast at most.
##
## It decides only by the numbers in a [Sighting] of each car, and knows nothing about the
## track. The [ComputerDriver] then does the steering and braking.

## Another car starts to matter when the driver would reach it within this many
## seconds.
const SEEN_AHEAD_TIME := 1.6
## It only begins to pass a car that is slower by more than this, in px/s. Else it would
## swing out behind an equal one in every bend.
const LEAST_ADVANTAGE := 20.0
## It stops to matter when it is this far behind, in px between the bumpers.
const CLEAR_GAP := 6.0
## Room to leave beside another car, and beside a wall, in px. It never holds its place
## exactly, and hitting a wall costs more than touching a car.
const SIDE_ROOM := 8.0
const WALL_ROOM := 10.0
## With less room than this beside a car ahead the driver slows down, in px.
const TOUCH_ROOM := 2.0
## Where another car will be is guessed for up to this many seconds ahead.
const GUESS_TIME := 0.4
## How fast the car changes over to another side, in px/s.
const CHANGE_SPEED := 130.0
## The share of the brakes that it counts on to slow down behind another car.
const BRAKE_SHARE := 0.7
## Distance to a car that it cannot pass, in px between the bumpers.
const FOLLOW_GAP := 10.0
## It drives at least this fast while there is a way past, in px/s. A car that stands still
## cannot steer around anything.
const CRAWL_SPEED := 60.0

## Where to drive, as the side of the line. 0 without other cars.
var side := 0.0
## The highest speed that does not run into a car ahead, in px/s. INF if none is in the way.
var speed_limit := INF

# The side that it is changing over to.
var _goal := 0.0
# Whether there is room beside every car that matters.
var _has_way := false


## Forgets the other cars, for a car that was just put down.
func clear() -> void:
	side = 0.0
	_goal = 0.0
	speed_limit = INF


## Decides anew. Call it in each tick with [param me], the driver's own car, and all other
## cars nearby. [param slowing] is how hard the car can brake, in px/s².
func update(me: Sighting, others: Array[Sighting], slowing: float, delta: float) -> void:
	var relevant: Array[Sighting] = []
	speed_limit = INF
	for other: Sighting in others:
		if _matters(me, other):
			relevant.append(other)
		if other.gap > 0.0:
			speed_limit = minf(speed_limit, _get_speed_behind(me, other, slowing))
	_goal = _choose_side(me, relevant)
	if _has_way:
		speed_limit = maxf(speed_limit, CRAWL_SPEED)
	side = move_toward(side, _goal, CHANGE_SPEED * delta)


## Returns whether to think of [param other] at all. One that is just as fast does not matter
## while it is ahead, and none does once it is behind.
func _matters(me: Sighting, other: Sighting) -> bool:
	var length := me.half_length + other.half_length
	if other.gap < 0.0:
		return -other.gap < length + CLEAR_GAP
	var free := other.gap - length
	var faster_by := other.own_speed - other.speed
	if _goal == 0.0:
		faster_by -= LEAST_ADVANTAGE
	return free < 0.0 or free < faster_by * SEEN_AHEAD_TIME


## Returns the highest speed at which the car can still slow down behind another one, or
## INF if that one is not in the way.
func _get_speed_behind(me: Sighting, other: Sighting, slowing: float) -> float:
	var width := me.half_width + other.half_width + TOUCH_ROOM
	if absf(other.side - me.side) >= width:
		return INF
	var free := other.gap - me.half_length - other.half_length - FOLLOW_GAP
	var faster_by := signf(free) * sqrt(2.0 * BRAKE_SHARE * slowing * absf(free))
	return maxf(other.speed + faster_by, 0.0)


## Returns the side of the line with room beside every car that matters. If there is none,
## it stays where it wants to be already.
func _choose_side(me: Sighting, cars: Array[Sighting]) -> float:
	_has_way = not cars.is_empty()
	if cars.is_empty():
		return 0.0
	var left_edge := INF
	var right_edge := -INF
	# The line itself is the best place, if it is free. Otherwise just beside one of the cars.
	var choices: Array[float] = [0.0]
	for other: Sighting in cars:
		left_edge = minf(left_edge, other.left_edge - me.half_width - WALL_ROOM)
		right_edge = maxf(right_edge, other.right_edge + me.half_width + WALL_ROOM)
		var room := me.half_width + other.half_width + SIDE_ROOM
		choices.append(_guess_side(me, other) + room)
		choices.append(_guess_side(me, other) - room)
	var best := _goal
	var lowest := INF
	for choice: float in choices:
		if choice > left_edge or choice < right_edge:
			continue
		if cars.any(func(other: Sighting) -> bool:
				return _is_blocked(choice, me, other)):
			continue
		# Changing its mind costs extra, so it does not go back and forth between two
		# sides that are almost as good.
		var cost := absf(choice - me.side) + absf(choice - _goal) + 0.5 * absf(choice)
		if cost < lowest:
			lowest = cost
			best = choice
	_has_way = lowest < INF
	return best


## Returns whether [param other] is in the way of driving at the side [param choice].
func _is_blocked(choice: float, me: Sighting, other: Sighting) -> bool:
	var there := _guess_side(me, other)
	var is_beside := absf(other.gap) < me.half_length + other.half_length
	# It cannot change to the far side through a car that is right beside it.
	if is_beside and signf(choice - there) != signf(me.side - other.side):
		return true
	# A little less than for the choices themselves, because of rounding.
	return absf(choice - there) < me.half_width + other.half_width + SIDE_ROOM - 0.01


## Returns where the other car probably is when this one gets there.
func _guess_side(me: Sighting, other: Sighting) -> float:
	var closing := maxf(me.speed - other.speed, 1.0)
	return other.side + other.side_speed * clampf(other.gap / closing, 0.0, GUESS_TIME)
