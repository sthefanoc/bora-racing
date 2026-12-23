extends GutTest
## Checks how the pedals change a car's speed and how that speed moves it.

const CAR_SCENE := preload("res://car/car.tscn")
# Expected numbers below belong to these stats, so tuning the starter car does not
# change them.
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const TOLERANCE := 0.02

var _normal_tick_rate := Engine.physics_ticks_per_second


## Writes down the speed of its parent car after every physics tick.
class SpeedLog extends Node:
	var speeds: Array[float] = []

	func _physics_process(_delta: float) -> void:
		speeds.append((get_parent() as Car).speed)


## Holds the accelerator down.
class FullThrottle extends Driver:
	func drive(car: Car) -> void:
		car.throttle = 1.0


func after_each() -> void:
	if Engine.physics_ticks_per_second != _normal_tick_rate:
		Engine.physics_ticks_per_second = _normal_tick_rate
		# The frame in progress still uses the old tick length.
		await get_tree().process_frame
		await get_tree().process_frame


## Adds a car that stands by until [method _hold] runs it.
func _add_car(start_speed := 0.0, parent: Node = self) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.stats = FIXED_STATS
	car.speed = start_speed
	parent.add_child(car)
	autofree(car)
	car.set_physics_process(false)
	return car


## Runs the car for a time with these pedals and returns its speed after each tick.
func _hold(car: Car, throttle: float, brake: float, seconds: float) -> Array[float]:
	# Start and end between ticks, so that the car runs for exactly this long.
	await get_tree().physics_frame
	car.set_physics_process(true)
	car.throttle = throttle
	car.brake = brake
	var speed_log := SpeedLog.new()
	car.add_child(speed_log)
	for tick in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
	car.set_physics_process(false)
	var speeds := speed_log.speeds
	speed_log.free()
	return speeds


## Returns the time at which [param speeds] first reached [param wanted].
func _seconds_to(wanted: float, speeds: Array[float]) -> float:
	# Rounding can leave the speed a hair short, one tick before it is exact.
	var index := speeds.find_custom(func(speed: float) -> bool: return absf(speed - wanted) < 0.001)
	assert_ne(index, -1, "reaches %s px/s" % wanted)
	return float(index + 1) / Engine.physics_ticks_per_second


func _assert_close(got: float, expected: float, text: String) -> void:
	assert_almost_eq(got, expected, absf(expected) * TOLERANCE, text)


func test_throttle_reaches_top_speed_in_time_and_stays_there() -> void:
	var speeds := await _hold(_add_car(), 1.0, 0.0, 2.0)
	_assert_close(_seconds_to(360.0, speeds), 1.5, "seconds to top speed")
	assert_eq(speeds.max(), 360.0, "never faster")
	assert_eq(speeds.back(), 360.0, "holds top speed")


func test_coasting_stops_exactly_at_zero_from_both_directions() -> void:
	# 101 px/s does not divide evenly into ticks, so a careless stop would miss 0.
	for start_speed: float in [101.0, -101.0]:
		var speeds := await _hold(_add_car(start_speed), 0.0, 0.0, 0.7)
		_assert_close(speeds[14], start_speed - signf(start_speed) * 50.0, "after 0.25 s")
		var stopped := speeds.find(0.0)
		assert_between(stopped, 29, 31, "tick at which it stops")
		assert_eq(speeds.slice(stopped).count(0.0), speeds.size() - stopped, "stays at 0")


func test_brake_stops_then_reverses_up_to_the_limit() -> void:
	var speeds := await _hold(_add_car(360.0), 0.0, 1.0, 1.5)
	_assert_close(_seconds_to(0.0, speeds), 0.75, "seconds to stop")
	_assert_close(_seconds_to(-100.0, speeds), 0.75 + 100.0 / 240.0, "seconds to full reverse")
	assert_eq(speeds.min(), -100.0, "never faster backward")
	assert_eq(speeds.back(), -100.0, "holds reverse speed")


func test_throttle_brings_a_reversing_car_forward_at_the_normal_rate() -> void:
	var speeds := await _hold(_add_car(-100.0), 1.0, 0.0, 1.0)
	_assert_close(speeds.back(), 140.0, "speed after 1 s at 240 px/s²")


func test_brake_wins_when_both_pedals_are_held() -> void:
	var speeds := await _hold(_add_car(360.0), 1.0, 1.0, 1.5)
	_assert_close(_seconds_to(0.0, speeds), 0.75, "seconds to stop")
	assert_eq(speeds.back(), -100.0, "then reverses")


func test_partly_pressed_pedals_ask_for_part_of_the_top_speed() -> void:
	var car := _add_car()
	assert_eq((await _hold(car, 0.5, 0.0, 1.0)).back(), 180.0, "half throttle from rest")
	car.speed = 360.0
	var speeds := await _hold(car, 0.5, 0.0, 1.1)
	_assert_close(speeds[29], 260.0, "slows at coast_drag")
	assert_eq(speeds.back(), 180.0, "half throttle from top speed")
	car.speed = 0.0
	assert_eq((await _hold(car, 0.0, 0.5, 0.5)).back(), -50.0, "half brake from rest")
	car.speed = -100.0
	speeds = await _hold(car, 0.0, 0.5, 0.5)
	_assert_close(speeds[5], -80.0, "slows at coast_drag")
	assert_eq(speeds.back(), -50.0, "half brake from full reverse")


func test_light_braking_is_between_coasting_and_full_braking() -> void:
	var speeds := await _hold(_add_car(360.0), 0.0, 0.5, 0.5)
	_assert_close(speeds.back(), 360.0 - 340.0 * 0.5, "half brake slows at 340 px/s²")


func test_commands_out_of_range_count_as_the_nearest_limit() -> void:
	var car := _add_car(300.0)
	assert_eq((await _hold(car, 5.0, -5.0, 0.5)).back(), 360.0, "throttle 5, brake -5")
	assert_eq(car.throttle, 5.0, "the command itself is left alone")
	var speeds := await _hold(car, -5.0, 5.0, 1.5)
	_assert_close(_seconds_to(0.0, speeds), 0.75, "brake 5 stops no faster than 1")
	assert_eq(speeds.back(), -100.0, "brake 5 reverses no faster than 1")
	assert_eq((await _hold(car, -5.0, 0.0, 1.0)).back(), 0.0, "throttle -5 is coasting")


func test_car_moves_along_its_nose_at_its_speed() -> void:
	var parent := Node2D.new()
	parent.rotation = PI / 6
	add_child_autofree(parent)
	for command: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
		var car := _add_car(360.0 * command.x - 100.0 * command.y, parent)
		car.global_transform = Transform2D(PI / 3, Vector2(100, 50))
		await _hold(car, command.x, command.y, 0.5)
		var expected := Vector2.from_angle(PI / 3) * car.speed * 0.5
		var moved := car.global_position - Vector2(100, 50)
		assert_almost_eq(moved, expected, Vector2.ONE * expected.length() * TOLERANCE)


func test_driver_commands_count_in_the_same_tick() -> void:
	var car := _add_car()
	var driver := FullThrottle.new()
	add_child_autofree(driver)
	car.driver = driver
	var speeds := await _hold(car, 0.0, 0.0, 0.1)
	assert_gt(speeds[0], 0.0)


func test_result_does_not_depend_on_the_tick_rate() -> void:
	Engine.physics_ticks_per_second = 120
	var car := _add_car()
	var speeds := await _hold(car, 1.0, 0.0, 2.0)
	_assert_close(_seconds_to(360.0, speeds), 1.5, "seconds to top speed")
	# 270 px while speeding up for 1.5 s, then 180 px at top speed.
	_assert_close(car.global_position.x, 450.0, "distance")


func test_all_pedal_numbers_come_from_stats() -> void:
	var car := _add_car()
	# Every number differs from the fixed stats and from the others.
	var stats := CarStats.new()
	stats.max_speed = 200.0
	stats.reverse_speed = 60.0
	stats.acceleration = 400.0
	stats.reverse_acceleration = 120.0
	stats.coast_drag = 80.0
	stats.brake_deceleration = 800.0
	car.stats = stats
	var speeds := await _hold(car, 1.0, 0.0, 0.7)
	_assert_close(_seconds_to(200.0, speeds), 0.5, "acceleration")
	assert_eq(speeds.back(), 200.0, "max_speed")
	car.speed = 200.0
	_assert_close((await _hold(car, 0.0, 0.0, 0.5)).back(), 160.0, "coast_drag")
	car.speed = 200.0
	speeds = await _hold(car, 0.0, 1.0, 1.0)
	_assert_close(_seconds_to(0.0, speeds), 0.25, "brake_deceleration")
	_assert_close(_seconds_to(-60.0, speeds), 0.75, "reverse_acceleration")
	assert_eq(speeds.back(), -60.0, "reverse_speed")
