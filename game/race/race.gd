extends Node2D
## Runs a race. For now it only puts the car on the start position, and back
## there when [code]dev_reset[/code] (R) is pressed.

@onready var _start: Marker2D = $Track/Starts/Start1
@onready var _car: Car = $Cars/Car


func _ready() -> void:
	_reset_car()


# In the physics step, which is when the car may be moved safely. A parent runs
# before its children, so the car drives on from the start in this same tick.
func _physics_process(_delta: float) -> void:
	# True for one tick per press, so holding the key does not pin the car.
	if Input.is_action_just_pressed(&"dev_reset"):
		_reset_car()


func _reset_car() -> void:
	_car.reset_to(_start.global_transform)
