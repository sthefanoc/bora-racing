class_name HumanDriver extends Driver
## Drives a car from the Input Map. Keys and controllers are bound to the
## actions there, so this script never names one.

## Selects the player's actions: "p1" reads p1_accelerate, p1_brake, p1_left,
## p1_right and p1_boost.
@export var action_prefix := "p1"


## Copies the current strength of the player's actions to [param car]. Each press of
## boost counts once, however long it is held.
func drive(car: Car) -> void:
	car.steer = Input.get_axis(action_prefix + "_left", action_prefix + "_right")
	car.throttle = Input.get_action_strength(action_prefix + "_accelerate")
	car.brake = Input.get_action_strength(action_prefix + "_brake")
	car.boost = Input.is_action_just_pressed(action_prefix + "_boost")
