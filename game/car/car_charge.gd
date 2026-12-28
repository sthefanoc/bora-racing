class_name CarCharge extends Node
## The charges a car can spend: one for a boost, and later one for a shot.
##
## It is off until [method begin], so a car on its own has none. An explosion leaves the
## charges as they are. Everything that costs a charge goes through [method spend].

## Emitted when the car gets a charge.
signal gained
## Emitted when a charge would be needed, but there is none.
signal missing

## A car cannot have more than this.
const MOST := 2

## Read only. False until [method begin].
var is_on := false
## Read only. From 0 to [constant MOST].
var amount := 0


## Returns the charge of [param of_car].
static func of(of_car: Car) -> CarCharge:
	return of_car.get_node(^"Charge")


## Lets the car collect charges. It starts without any.
func begin() -> void:
	is_on = true
	amount = 0


## Adds one charge. Returns false if the car is full or cannot have any.
func gain() -> bool:
	if not is_on or amount >= MOST:
		return false
	amount += 1
	gained.emit()
	return true


## Takes one charge. Returns false, and takes nothing, if there is none.
func spend() -> bool:
	if amount == 0:
		if is_on:
			missing.emit()
		return false
	amount -= 1
	return true
