extends CanvasLayer
## Shows live driving values for tuning. F3 ([code]dev_overlay[/code]) toggles it.
##
## It only reads the car, so driving is the same with it on or off.

## A car found farther from its last position than its velocity explains, by this
## many px, was moved by a reset. Being pushed out of a wall takes less.
const JUMP_DISTANCE := 5.0

## The car to show. Without one, only the FPS value is filled in.
@export var car: Car

# The car and place seen on the last tick, to measure the turn rate from.
var _last_car: Car
var _last_transform: Transform2D

@onready var _values: Label = $Panel/Columns/Values


# Leaves the event unhandled, so other nodes still get it.
func _unhandled_input(event: InputEvent) -> void:
	# False for the repeats of a held key, so holding F3 does not flicker.
	if event.is_action_pressed(&"dev_overlay"):
		visible = not visible
		# The next tick may come after the next drawn frame.
		_show_values(0.0)


# process_physics_priority in the scene makes this run after the car has moved.
func _physics_process(delta: float) -> void:
	if not visible:
		_last_car = null
		return
	var current := _get_car()
	var turn_rate := 0.0
	if current != null:
		if current == _last_car:
			turn_rate = _measure_turn_rate(current, delta)
		_last_transform = current.global_transform
	_last_car = current
	_show_values(turn_rate)


## Returns the car, or null if it is unset, freed or outside the scene tree.
func _get_car() -> Car:
	return car if is_instance_valid(car) and car.is_inside_tree() else null


## Returns how fast the car turned since the last tick, in rad/s. Measured rather
## than computed from its commands, so it shows what the car really did.
func _measure_turn_rate(current: Car, delta: float) -> float:
	var moved := current.global_position.distance_to(_last_transform.origin)
	if moved > current.velocity.length() * delta + JUMP_DISTANCE:
		return 0.0
	return angle_difference(_last_transform.get_rotation(), current.global_rotation) / delta


# One line for each line of the Names label.
func _show_values(turn_rate: float) -> void:
	var lines: Array[String] = ["-", "-", "-", "-", "-", "-"]
	var current := _get_car()
	if current != null:
		lines = [
			"%d" % roundi(current.speed),
			_signed(turn_rate),
			_signed(current.steer),
			"%.2f" % current.throttle,
			"%.2f" % current.brake,
			"yes" if current.get_slide_collision_count() > 0 else "no",
		]
	lines.append("%d" % roundi(Engine.get_frames_per_second()))
	_values.text = "\n".join(lines)


func _signed(value: float) -> String:
	# Snapping first avoids "-0.00".
	return "%+.2f" % snappedf(value, 0.01)
