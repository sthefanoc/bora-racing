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
## Once a car was slower by that much, the driver stays out beside its path for up to this
## many seconds, even while both are equally fast. So it is not stuck behind a player who
## only loses time in bends: it can brake later beside the player for the next one.
const MEMORY_TIME := 4.0
## But only up to this distance, in px between the bumpers. Farther back it takes the line.
const STAY_OUT_GAP := 70.0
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
## cannot steer around anything. A car that is slower than this may also stay where it is,
## while a faster one will probably come back to the line.
const CRAWL_SPEED := 60.0

## Where to drive, as the side of the line. 0 without other cars.
var side := 0.0
## The highest speed that does not run into a car ahead, in px/s. INF if none is in the way.
var speed_limit := INF

# The side that it is changing over to.
var _goal := 0.0
# For how many more seconds it remembers that a car was slower, by the car's ID.
var _slower_cars: Dictionary[int, float] = {}
# Whether there is room beside every car that matters.
var _has_way := false


## Forgets the other cars, for a car that was just put down.
func clear() -> void:
	side = 0.0
	_goal = 0.0
	_slower_cars.clear()
	speed_limit = INF


## Decides anew. Call it in each tick with [param me], the driver's own car, and all other
## cars nearby. [param slowing] is how hard the car can brake, in px/s².
func update(me: Sighting, others: Array[Sighting], slowing: float, delta: float) -> void:
	var relevant: Array[Sighting] = []
	speed_limit = INF
	for id: int in _slower_cars:
		_slower_cars[id] -= delta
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
## while it is ahead, unless it was slower a moment ago, and none does once it is behind.
func _matters(me: Sighting, other: Sighting) -> bool:
	var length := me.half_length + other.half_length
	if other.gap < 0.0:
		return -other.gap < length + CLEAR_GAP
	var free := other.gap - length
	var faster_by := other.own_speed - other.speed
	var advantage := faster_by - LEAST_ADVANTAGE
	if advantage > 0.0 and free < advantage * SEEN_AHEAD_TIME:
		_slower_cars[other.id] = MEMORY_TIME
	# While it is already passing, a smaller advantage is enough.
	if free < 0.0 or free < (faster_by if _goal != 0.0 else advantage) * SEEN_AHEAD_TIME:
		return true
	return free < STAY_OUT_GAP and _slower_cars.get(other.id, 0.0) > 0.0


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
		var path := _guess_path(me, other)
		choices.append(path.y + room)
		choices.append(path.x - room)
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
	var path := _guess_path(me, other)
	var is_beside := absf(other.gap) < me.half_length + other.half_length
	# It cannot change to the far side through a car that is right beside it.
	if is_beside and signf(choice - other.side) != signf(me.side - other.side):
		return true
	# A little less than for the choices themselves, because of rounding.
	var room := me.half_width + other.half_width + SIDE_ROOM - 0.01
	return choice > path.x - room and choice < path.y + room


## Returns between which sides the other car probably is when this one gets there: x is the
## right one and y the left one.
func _guess_path(me: Sighting, other: Sighting) -> Vector2:
	if other.gap > 0.0 and other.speed > CRAWL_SPEED:
		# Cars swing to the side for a bend and then come back to the line. The gap that this
		# leaves there closes again, so going for it would end behind the other car.
		return Vector2(minf(other.side, 0.0), maxf(other.side, 0.0))
	var closing := maxf(me.speed - other.speed, 1.0)
	var there := other.side + other.side_speed * clampf(other.gap / closing, 0.0, GUESS_TIME)
	return Vector2(there, there)
