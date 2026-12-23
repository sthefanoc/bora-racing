extends Node2D
## Runs a race. For now it only puts the car on the start position.

@onready var _start: Marker2D = $Track/Starts/Start1
@onready var _car: Car = $Cars/Car


func _ready() -> void:
	_car.reset_to(_start.global_transform)
