class_name Car extends CharacterBody2D
## A car that takes its commands from a [Driver]. Its nose points toward +X.

## Handling numbers, shared with every car that uses the same file. Read only.
@export var stats: CarStats
## Writes the commands below at the start of each physics tick. Without a driver
## they keep their values, so tests can set them directly.
@export var driver: Driver

## Steering command, from -1 (full left) to 1 (full right).
var steer := 0.0
## Accelerator command, from 0 (released) to 1 (full).
var throttle := 0.0
## Brake command, from 0 (released) to 1 (full).
var brake := 0.0
## Signed speed along the nose, in px/s. Negative when reversing.
var speed := 0.0


func _physics_process(_delta: float) -> void:
	if driver:
		driver.drive(self)


## Places the car at [param t], in global coordinates, and stops it. The car must
## be in the scene tree. Commands are left alone.
func reset_to(t: Transform2D) -> void:
	global_transform = t
	speed = 0.0
	velocity = Vector2.ZERO
	# Without this the car is drawn sliding from its old position.
	reset_physics_interpolation()
