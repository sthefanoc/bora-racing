class_name CarContact extends RefCounted
## Two cars that touched during the last physics tick: who drove into whom, and
## where each one was hit. Every rule about collisions between cars starts here.

## Part of a car.
enum Part { FRONT, REAR, LEFT, RIGHT }

## Gaps that close this close together count as closing at the same time.
const TIE_TOLERANCE := 0.0001

var car_a: Car
var car_b: Car
## Direction from [member car_a] to [member car_b] across the touching sides. It has
## length 1.
var normal: Vector2
## How far the cars have to be moved apart along [member normal], in px.
var overlap: float

# As in get_approach(). Kept from the moment of the hit, because a hit changes the speeds.
var _approach_a: float
var _approach_b: float


## Returns the contact between two cars that have both moved in this tick, or null
## if they did not touch.
##
## Looks along the whole way of the tick. At full speed two cars can approach by
## 12 px in one tick, almost the width of a car, so where they end up does not tell
## which sides met.
static func find(a: Car, b: Car) -> CarContact:
	var from := b.tick_start - a.tick_start
	var to := b.global_position - a.global_position
	var half_a := a.get_half_size()
	var half_b := b.get_half_size()
	if from.length() > half_a.length() + half_b.length() + from.distance_to(to):
		return null

	# Two rectangles are apart if there is a gap in the direction of one of their
	# sides. They meet when the last of the four gaps closes, and that direction is
	# the normal. Turning within the tick is left out: it moves a corner by 1 px.
	var frame_a := a.global_transform
	var frame_b := b.global_transform
	var contact := CarContact.new()
	contact.car_a = a
	contact.car_b = b
	var last_closing := -INF
	var last_direction := Vector2.ZERO
	var first_opening := INF
	for side: Vector2 in [frame_a.x, frame_a.y, frame_b.x, frame_b.y]:
		var direction := side if from.dot(side) >= 0.0 else -side
		var reach := _get_reach(frame_a, half_a, direction) + _get_reach(frame_b, half_b, direction)
		var gap_from := from.dot(direction) - reach
		var gap_to := to.dot(direction) - reach
		if gap_from >= 0.0 and gap_to >= 0.0:
			return null
		# As a share of the tick, from 0 to 1. A gap that was closed from the start,
		# after a turn or a reset, counts below 0: the shallowest is the way out.
		var closing := gap_from
		if gap_from > 0.0:
			closing = gap_from / (gap_from - gap_to)
		elif gap_to > 0.0:
			first_opening = minf(first_opening, gap_from / (gap_from - gap_to))
		var is_tie := absf(closing - last_closing) < TIE_TOLERANCE
		# Opposite directions tie when a reset puts both centers on one spot.
		if is_tie and contact.normal.dot(direction) > -0.5:
			# Mirrored cars, for example corner to corner. Taking either direction would
			# favor one car by its place in the scene tree, so go halfway between.
			contact.normal += direction
			contact.overlap = maxf(contact.overlap, -gap_to)
		elif closing > last_closing:
			last_closing = closing
			last_direction = direction
			contact.normal = direction
			contact.overlap = -gap_to
	# They passed by each other, or have already moved apart.
	if last_closing > first_opening or contact.overlap <= 0.0:
		return null
	contact.normal = contact.normal.normalized()
	# Halfway between two directions, the way out is longer. Otherwise this is 1.
	contact.overlap /= contact.normal.dot(last_direction)
	contact._approach_a = _get_travel(a).dot(contact.normal)
	contact._approach_b = -_get_travel(b).dot(contact.normal)
	return contact


## Returns the car that [param car] touched.
func get_other(car: Car) -> Car:
	return car_b if car == car_a else car_a


## Returns how fast [param car] drove toward the other car, in px/s. Negative if it
## drove away. The car with the higher value drove into the other one.
func get_approach(car: Car) -> float:
	return _approach_a if car == car_a else _approach_b


## Returns how hard the hit is: how fast the cars drove into each other, in px/s. Not
## above 0 if they only touch.
func get_closing_speed() -> float:
	return _approach_a + _approach_b


## Returns the part of [method get_closing_speed] that comes from [param car], from 0 up.
## If the other car drives away, only what [param car] is faster counts.
func get_drive_in_speed(car: Car) -> float:
	return clampf(get_approach(car), 0.0, maxf(get_closing_speed(), 0.0))


## Returns how much [param car] was hit in the side: 1 is straight in the side, 0 straight
## in the front or the rear.
func get_side_share(car: Car) -> float:
	return absf(normal.dot(car.global_transform.y))


## Returns where [param car] was hit, which is the side that faces the other car.
func get_hit_part(car: Car) -> Part:
	var direction := _get_direction_from(car).rotated(-car.global_rotation)
	if absf(direction.x) >= absf(direction.y):
		return Part.FRONT if direction.x > 0.0 else Part.REAR
	return Part.RIGHT if direction.y > 0.0 else Part.LEFT


func _get_direction_from(car: Car) -> Vector2:
	return normal if car == car_a else -normal


static func _get_travel(car: Car) -> Vector2:
	return Vector2.from_angle(car.global_rotation) * car.speed


## Returns how far a rectangle reaches from its center in a direction.
static func _get_reach(frame: Transform2D, half: Vector2, direction: Vector2) -> float:
	return half.x * absf(frame.x.dot(direction)) + half.y * absf(frame.y.dot(direction))
