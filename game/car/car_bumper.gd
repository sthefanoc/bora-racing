extends Node
## Makes its car and the others bump into each other instead of driving through.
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

@export var car: Car


func _physics_process(delta: float) -> void:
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
		if contact != null:
			_exchange_speed(contact, delta)
			_move_apart(contact, delta)


## Lets both cars give up the same share of the speed at which they drive into each
## other, like two objects of equal weight that do not bounce.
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
