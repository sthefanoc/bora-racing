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


func _physics_process(delta: float) -> void:
	if driver:
		driver.drive(self)
	speed = _next_speed(delta)
	# Turn with the new speed and before setting velocity, so the car both turns
	# and moves at the same speed, and always travels along its nose.
	rotation += _turn_rate() * delta
	velocity = Vector2.from_angle(global_rotation) * speed
	# This applies delta itself, so velocity stays in px/s.
	move_and_slide()


## Places the car at [param t], in global coordinates, and stops it. The car must
## be in the scene tree. Commands are left alone.
func reset_to(t: Transform2D) -> void:
	global_transform = t
	speed = 0.0
	velocity = Vector2.ZERO
	# Without this the car is drawn sliding from its old position.
	reset_physics_interpolation()


## Returns the speed after [param delta] seconds with the current pedals.
##
## A partly pressed pedal asks for that share of the top speed. Brake wins over
## throttle, and has to stop the car before it can reverse.
func _next_speed(delta: float) -> float:
	# Clamped here, where they are used, so drivers can write any number.
	var throttle_amount := clampf(throttle, 0.0, 1.0)
	var brake_amount := clampf(brake, 0.0, 1.0)

	# With no pedal held, or one held too lightly for this speed, the car coasts.
	var target := 0.0
	var rate := stats.coast_drag
	if brake_amount > 0.0 and speed > 0.0:
		# Starts from coast_drag so a light touch never slows less than coasting.
		rate = lerpf(stats.coast_drag, stats.brake_deceleration, brake_amount)
	elif brake_amount > 0.0:
		target = -stats.reverse_speed * brake_amount
		if speed > target:
			rate = stats.reverse_acceleration
	elif throttle_amount > 0.0:
		target = stats.max_speed * throttle_amount
		# Also applies while still rolling backward, so the car passes through
		# zero at one steady rate.
		if speed < target:
			rate = stats.acceleration
	# move_toward stops exactly at the target, so speed never overshoots it.
	return move_toward(speed, target, rate * delta)


## Returns how fast the car turns now, in rad/s. Positive is clockwise on screen.
func _turn_rate() -> float:
	# A parked car does not turn. This also keeps speed out of the division below.
	if speed == 0.0:
		return 0.0
	# Sideways acceleration is speed * turn rate, so grip allows less at high speed.
	var fastest := minf(stats.steer_rate, stats.lateral_grip / absf(speed))
	# Steering builds up as the car gets moving. In reverse this is negative, which
	# swings the nose the other way, like a real car backing up.
	var strength := clampf(speed / stats.steer_full_speed, -1.0, 1.0)
	return clampf(steer, -1.0, 1.0) * fastest * strength
