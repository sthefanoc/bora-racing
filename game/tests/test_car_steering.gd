extends GutTest
## Checks how steering turns the car, by measuring the path it drives.

const CAR_SCENE := preload("res://car/car.tscn")
# Expected numbers below belong to these stats, so tuning the starter car does not
# change them.
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const TOLERANCE := 0.02
const RADIUS_TOLERANCE := 0.05

var _normal_tick_rate := Engine.physics_ticks_per_second


## Writes down where its parent car is after every physics tick.
class PathLog extends Node:
	var points: Array[Vector2] = []
	var headings: Array[float] = []

	func _physics_process(_delta: float) -> void:
		var car := get_parent() as Car
		points.append(car.global_position)
		headings.append(car.rotation)


func after_each() -> void:
	if Engine.physics_ticks_per_second != _normal_tick_rate:
		Engine.physics_ticks_per_second = _normal_tick_rate
		# The frame in progress still uses the old tick length.
		await get_tree().process_frame
		await get_tree().process_frame


## Adds a car at the origin, facing +X, that stands by until [method _drive].
func _add_car(start_speed: float) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.stats = FIXED_STATS
	car.speed = start_speed
	# These cars share one place, so they have to drive through each other.
	car.remove_from_group(&"cars")
	add_child_autofree(car)
	car.set_physics_process(false)
	return car


## Runs the car for a time with the commands it has, and returns its path.
func _drive(car: Car, seconds: float) -> PathLog:
	# Start and end between ticks, so that the car runs for exactly this long.
	await get_tree().physics_frame
	car.set_physics_process(true)
	var path := PathLog.new()
	car.add_child(path)
	for tick in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
	car.set_physics_process(false)
	path.set_physics_process(false)
	return path


## Drives a little over half a circle at a steady forward speed and returns its
## radius. The point of a circle farthest from the start is one diameter away.
func _measure_radius(at_speed: float, steer: float, stats: CarStats = FIXED_STATS) -> float:
	var car := _add_car(at_speed)
	car.stats = stats
	car.steer = steer
	# This share of full throttle holds the speed.
	car.throttle = at_speed / car.stats.max_speed
	var path := await _drive(car, 2.0)
	assert_almost_eq(car.speed, at_speed, 0.01, "steady speed")
	var diameter := 0.0
	for point in path.points:
		diameter = maxf(diameter, point.length())
	# Coming back means that it passed the far side.
	assert_lt(path.points[-1].length(), diameter, "drove more than half a circle")
	return diameter / 2.0


## Returns how far a car turns in half a second, in radians.
func _turn_in_half_a_second(start_speed: float, steer: float) -> float:
	var car := _add_car(start_speed)
	car.steer = steer
	car.throttle = maxf(start_speed, 0.0) / car.stats.max_speed
	car.brake = maxf(-start_speed, 0.0) / car.stats.reverse_speed
	await _drive(car, 0.5)
	return car.rotation


func _assert_close(got: float, expected: float, text: String, share := TOLERANCE) -> void:
	assert_almost_eq(got, expected, absf(expected) * share, text)


func test_turn_radius_grows_with_speed() -> void:
	_assert_close(await _measure_radius(150.0, 1.0), 43.0, "at 150 px/s", RADIUS_TOLERANCE)
	_assert_close(await _measure_radius(360.0, 1.0), 185.0, "at 360 px/s", RADIUS_TOLERANCE)


func test_left_and_right_mirror_each_other() -> void:
	var right := _add_car(360.0)
	var left := _add_car(360.0)
	right.steer = 1.0
	left.steer = -1.0
	await _drive(right, 0.5)
	await _drive(left, 0.5)
	assert_gt(right.rotation, 0.0, "right is clockwise")
	assert_gt(right.position.y, 0.0, "right is down on screen when facing +X")
	assert_almost_eq(left.rotation, -right.rotation, 0.0001)
	assert_almost_eq(left.position, right.position * Vector2(1, -1), Vector2(0.01, 0.01))


func test_backing_up_reverses_steering() -> void:
	# At 100 px/s in either direction the car turns at the full 3.5 rad/s.
	_assert_close(await _turn_in_half_a_second(100.0, 1.0), 1.75, "forward, right")
	_assert_close(await _turn_in_half_a_second(-100.0, 1.0), -1.75, "backward, right")
	_assert_close(await _turn_in_half_a_second(-100.0, -1.0), 1.75, "backward, left")


func test_parked_car_does_not_turn() -> void:
	for steer: float in [1.0, -1.0]:
		var car := _add_car(0.0)
		car.steer = steer
		await _drive(car, 0.5)
		# Exact on purpose. Not a number would fail this too.
		assert_eq(car.rotation, 0.0)
		assert_eq(car.position, Vector2.ZERO)


func test_braking_through_zero_into_reverse_keeps_real_numbers() -> void:
	var car := _add_car(80.0)
	car.steer = 1.0
	car.brake = 1.0
	var path := await _drive(car, 0.5)
	assert_lt(car.speed, 0.0, "ended up reversing")
	for tick in path.points.size():
		assert_true(is_finite(path.headings[tick]) and path.points[tick].is_finite(), "tick %d" % tick)


func test_steering_builds_up_from_rest() -> void:
	var car := _add_car(0.0)
	car.steer = 1.0
	car.throttle = 1.0
	# Up to 96 px/s, just below steer_full_speed. There, turn rate and speed grow
	# together, so every pixel driven turns the car by steer_rate / steer_full_speed.
	var path := await _drive(car, 0.4)
	var distance := path.points[0].length()
	for tick in range(1, path.points.size()):
		distance += path.points[tick].distance_to(path.points[tick - 1])
	_assert_close(car.rotation, distance * 3.5 / 100.0, "turn for the distance driven")


func test_car_travels_along_its_nose_while_turning() -> void:
	var car := _add_car(150.0)
	car.steer = 1.0
	car.throttle = 150.0 / 360.0
	var path := await _drive(car, 0.5)
	for tick in range(1, path.points.size()):
		var direction := (path.points[tick] - path.points[tick - 1]).angle()
		assert_almost_eq(angle_difference(direction, path.headings[tick]), 0.0, 0.001, "tick %d" % tick)


func test_steer_is_proportional_and_limited() -> void:
	var full := await _turn_in_half_a_second(150.0, 1.0)
	_assert_close(await _turn_in_half_a_second(150.0, 0.5), full / 2.0, "half steer")
	assert_eq(await _turn_in_half_a_second(150.0, 5.0), full, "steer 5 counts as 1")
	assert_eq(await _turn_in_half_a_second(150.0, -5.0), -full, "steer -5 counts as -1")


func test_turning_does_not_depend_on_the_tick_rate() -> void:
	Engine.physics_ticks_per_second = 120
	_assert_close(await _measure_radius(360.0, 1.0), 185.0, "at 360 px/s", RADIUS_TOLERANCE)


func test_all_steering_numbers_come_from_stats() -> void:
	# Every number differs from the fixed stats.
	var stats := CarStats.new()
	stats.max_speed = 400.0
	stats.acceleration = 100.0
	stats.coast_drag = 100.0
	stats.steer_rate = 5.0
	stats.steer_full_speed = 200.0
	stats.lateral_grip = 1200.0
	# Below steer_full_speed: 100 / (5 * 100 / 200).
	_assert_close(await _measure_radius(100.0, 1.0, stats), 40.0, "steer_full_speed")
	# Full steering, before grip takes over at 240 px/s: 220 / 5.
	_assert_close(await _measure_radius(220.0, 1.0, stats), 44.0, "steer_rate")
	# Limited by grip: 400 * 400 / 1200.
	_assert_close(await _measure_radius(400.0, 1.0, stats), 133.3, "lateral_grip")


func test_steering_is_no_stronger_when_reversing_fast() -> void:
	var car := _add_car(-150.0)
	car.stats = car.stats.duplicate()
	car.stats.reverse_speed = 150.0
	car.steer = 1.0
	car.brake = 1.0
	await _drive(car, 0.5)
	_assert_close(car.rotation, -1.75, "still 3.5 rad/s")
