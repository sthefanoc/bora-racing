class_name Driver extends Node
## Decides what a car should do. Extend it for human, AI and test drivers.


## Called by [param _car] at the start of each of its physics ticks. Override it
## to write [member Car.steer], [member Car.throttle] and [member Car.brake],
## and [member Car.boost] if it uses charges.
func drive(_car: Car) -> void:
	pass
