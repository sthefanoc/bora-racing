extends Node
## Makes its car and the others bump into each other instead of driving through, and takes
## speed away for each hit.
##
## Its process_physics_priority in car.tscn makes this run after every car has moved
## and before the gates look. Both cars of a pair are handled in one go, so it does
## not matter which of them moved first.
##
## Cars are found through the group [code]cars[/code]. One that is taken out of it
## drives through the others.

## How quickly touching cars take over each other's speed, per second. After 0.1
## seconds a bit over half of the difference is gone, so a short touch costs little.
const SPEED_EXCHANGE_RATE := 8.0
## Whoever drives into another car loses this many times the speed at which it did, but
## not more than a wall would take. A hit from behind has to cost this much: with less, a
## driver who brakes too late gains by using the car ahead as a brake.
const DRIVE_IN_LOSS := 3.0
## A car that is hit straight in the side loses this share of what the other one lost.
## Below 1, ramming costs more than being rammed. Only if both drive into each other can the
## faster one lose a little less, because the wall limit depends on the angle of each car.
const SIDE_LOSS := 0.5
## Cars that have not driven into each other for this long, in seconds, can have a new hit.
## Until then they only exchange speed, so that one contact costs once. A reset of one of
## them ends the contact at once.
const CLEAR_TIME := 0.2

@export var car: Car

var _time := 0.0
# When this car and another one last drove into each other, by the other's instance ID.
var _last_drive_in: Dictionary[int, float] = {}
# How often the two of them had been reset by then.
var _last_resets: Dictionary[int, int] = {}


func _physics_process(delta: float) -> void:
	_time += delta
	if not car.is_in_group(&"cars"):
		return
	var cars := get_tree().get_nodes_in_group(&"cars")
	# Only the cars after this one, so that each pair is handled once.
	for i: int in range(cars.find(car) + 1, cars.size()):
		var other: Car = cars[i]
		# A car that the race has parked takes no part.
		if not other.can_process():
			continue
		var contact := CarContact.find(car, other)
		if contact == null:
			continue
		var is_new_hit := _is_new_hit(contact)
		if is_new_hit:
			_take_speed(contact)
		else:
			_exchange_speed(contact, delta)
		_move_apart(contact, delta)
		# Last, so that a listener can safely call reset_to().
		if is_new_hit:
			car.car_hit.emit(contact)
			other.car_hit.emit(contact)
		elif contact.get_closing_speed() > 0.0:
			car.car_pushed.emit(contact)
			other.car_pushed.emit(contact)


func _is_new_hit(contact: CarContact) -> bool:
	if contact.get_closing_speed() <= 0.0:
		return false
	var other := contact.car_b.get_instance_id()
	var resets := contact.car_a.reset_count + contact.car_b.reset_count
	var is_new: bool = _time - _last_drive_in.get(other, -INF) > CLEAR_TIME \
			or resets != _last_resets.get(other, resets)
	_last_drive_in[other] = _time
	_last_resets[other] = resets
	return is_new


## Takes away what a new hit costs each car.
func _take_speed(contact: CarContact) -> void:
	var a := contact.car_a
	var b := contact.car_b
	var loss_a := _get_drive_in_loss(contact, a)
	var loss_b := _get_drive_in_loss(contact, b)
	a.lose_speed(loss_a + SIDE_LOSS * contact.get_side_share(a) * loss_b)
	b.lose_speed(loss_b + SIDE_LOSS * contact.get_side_share(b) * loss_a)


## Returns what [param hitting] loses for driving into the other car, in px/s.
func _get_drive_in_loss(contact: CarContact, hitting: Car) -> float:
	var most := maxf(absf(hitting.speed) - hitting.get_cap_against(contact.normal), 0.0)
	return minf(DRIVE_IN_LOSS * contact.get_drive_in_speed(hitting), most)


## While cars stay in contact, lets both give up the same share of the speed at which they
## drive into each other, like two objects of equal weight that do not bounce.
func _exchange_speed(contact: CarContact, delta: float) -> void:
	var closing := contact.get_closing_speed()
	if closing <= 0.0:
		return
	# Written this way, the result hardly depends on the number of ticks per second.
	var change := contact.normal * closing / 2.0 * (1.0 - exp(-SPEED_EXCHANGE_RATE * delta))
	contact.car_a.take_bump(-change)
	contact.car_b.take_bump(change)


## Moves each car by half of the overlap. If a wall is in the way of one, the other
## car makes up for it.
func _move_apart(contact: CarContact, delta: float) -> void:
	var half := contact.overlap / 2.0
	var missing_a := half - _push(contact.car_a, -contact.normal, half)
	var missing_b := half - _push(contact.car_b, contact.normal, half)
	_push(contact.car_a, -contact.normal, missing_b)
	_push(contact.car_b, contact.normal, missing_a)
	for pushed: Car in [contact.car_a, contact.car_b]:
		# How the car really moved. Gates take a longer move for a reset.
		pushed.velocity = (pushed.global_position - pushed.tick_start) / delta


## Pushes a car, sliding along walls, and returns how far it got in
## [param direction].
func _push(pushed: Car, direction: Vector2, distance: float) -> float:
	if distance <= 0.0:
		return 0.0
	var from := pushed.global_position
	var wall := pushed.move_and_collide(direction * distance)
	if wall != null:
		pushed.move_and_collide(wall.get_remainder().slide(wall.get_normal()))
	return (pushed.global_position - from).dot(direction)
