extends GutTest
## Checks what a boost does to a car and what it costs. test_charging.gd checks where the
## charges come from.

const CAR_SCENE := preload("res://car/car.tscn")
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const TOP_SPEED := 360.0

var _normal_tick_rate := Engine.physics_ticks_per_second


## Holds the accelerator down and presses boost in the ticks in [member presses].
class BoostDriver extends Driver:
	var presses: Array[int] = []
	var throttle := 1.0
	var steer := 0.0
	var tick := 0

	func drive(car: Car) -> void:
		car.throttle = throttle
		car.steer = steer
		car.boost = tick in presses
		tick += 1


## Writes down how its parent car does after every tick.
class CarLog extends Node:
	var speeds: Array[float] = []
	var places: Array[Vector2] = []

	func _physics_process(_delta: float) -> void:
		var car: Car = get_parent()
		speeds.append(car.speed)
		places.append(car.global_position)


func after_each() -> void:
	if Engine.physics_ticks_per_second != _normal_tick_rate:
		Engine.physics_ticks_per_second = _normal_tick_rate
		# The frame in progress still uses the old tick length.
		await get_tree().process_frame
		await get_tree().process_frame


func test_the_car_has_the_approved_values() -> void:
	assert_eq(CarCharge.MOST, 2)
	assert_eq(Car.BOOST_GAIN, 0.25)
	assert_eq(Car.BOOST_SECONDS, 0.5)


# --- Charges


func test_a_charge_is_never_below_none_or_above_two() -> void:
	var charge := CarCharge.of(_add_car(0))
	watch_signals(charge)
	assert_false(charge.gain(), "still off")
	assert_false(charge.spend())
	assert_signal_not_emitted(charge, "missing", "a race without charges says nothing")
	charge.begin()
	assert_eq(charge.amount, 0, "starts with none")
	assert_false(charge.spend())
	assert_signal_emit_count(charge, "missing", 1)
	assert_eq(charge.amount, 0)
	assert_true(charge.gain())
	assert_true(charge.gain())
	assert_false(charge.gain(), "full")
	assert_eq(charge.amount, 2)
	assert_signal_emit_count(charge, "gained", 2)
	assert_true(charge.spend())
	assert_true(charge.spend())
	# Two uses in the same tick, such as a boost and a shot, cannot share a charge.
	assert_false(charge.spend())
	assert_eq(charge.amount, 0)
	assert_signal_emit_count(charge, "missing", 2)


# --- Speed


func test_a_quarter_faster_for_half_a_second_then_back_to_normal() -> void:
	var car := _add_car(1)
	var speeds := (await _drive(car, [10], 90)).speeds
	assert_almost_eq(speeds[9], TOP_SPEED, 0.01)
	for tick: int in range(10, 40):
		assert_almost_eq(speeds[tick], 1.25 * TOP_SPEED, 0.01, "tick %d" % tick)
	assert_eq(CarCharge.of(car).amount, 0)
	# It fades within a quarter of a second, without a jump.
	for tick: int in range(40, 55):
		assert_between(speeds[tick - 1] - speeds[tick], 0.0, 0.07 * TOP_SPEED + 0.01)
	for tick: int in range(55, 90):
		assert_almost_eq(speeds[tick], TOP_SPEED, 0.01, "tick %d" % tick)
	assert_eq(car.get_boost_strength(), 0.0)


func test_a_boost_gets_equally_far_at_any_tick_rate() -> void:
	for rate: int in [30, 60, 73, 144]:
		Engine.physics_ticks_per_second = rate
		await get_tree().process_frame
		await get_tree().process_frame
		var car := _add_car(1)
		var log := await _drive(car, [0], rate)
		# 0.5 s with all of it, and 0.25 s with half of it on average.
		var expected := TOP_SPEED * (1.0 + 0.25 * (0.5 + 0.125))
		assert_almost_eq(log.places[-1].x, expected, 0.5, "%d ticks per second" % rate)
		car.free()


func test_pressing_again_during_a_boost_neither_adds_to_it_nor_wastes_a_charge() -> void:
	var car := _add_car(2)
	var log := await _drive(car, range(5, 34), 34)
	assert_eq(CarCharge.of(car).amount, 1)
	assert_almost_eq(log.speeds.max() as float, 1.25 * TOP_SPEED, 0.01)
	assert_true(car.is_boosting())


func test_the_next_boost_can_follow_right_after_the_last() -> void:
	var car := _add_car(2)
	var speeds := (await _drive(car, [0, 30], 80)).speeds
	assert_eq(CarCharge.of(car).amount, 0)
	for tick: int in 60:
		assert_almost_eq(speeds[tick], 1.25 * TOP_SPEED, 0.01, "tick %d" % tick)
	assert_almost_eq(speeds[79], TOP_SPEED, 0.01)


func test_a_press_without_a_charge_or_without_speed_changes_nothing() -> void:
	var car := _add_car(0)
	var speeds := (await _drive(car, [5], 30)).speeds
	assert_almost_eq(speeds.max() as float, TOP_SPEED, 0.01)
	assert_eq(CarCharge.of(car).amount, 0)
	for speed: float in [0.0, -60.0]:
		var other := _add_car(1, speed)
		(other.driver as BoostDriver).throttle = 0.0
		await _drive(other, [0], 3)
		assert_eq(CarCharge.of(other).amount, 1, "kept at %s px/s" % speed)
		assert_false(other.is_boosting())


func test_the_pedals_work_during_a_boost() -> void:
	var plain := _add_car(1, 100.0)
	var boosted := _add_car(1, 100.0)
	var normal := (await _drive(plain, [], 20)).speeds
	var faster := (await _drive(boosted, [0], 20)).speeds
	for tick: int in 20:
		assert_almost_eq(faster[tick], 1.25 * normal[tick], 0.01, "a quarter more at any speed")


# --- What can happen meanwhile


func test_no_boost_while_the_controls_are_off() -> void:
	var car := _add_car(1)
	car.controls_enabled = false
	car.boost = true
	car.set_physics_process(true)
	await _run_ticks(3)
	assert_eq(CarCharge.of(car).amount, 1)
	assert_false(car.boost)
	assert_lt(car.speed, TOP_SPEED)


func test_a_boost_ends_when_the_finish_takes_the_controls() -> void:
	var car := _add_car(1)
	await _drive(car, [0], 5)
	car.controls_enabled = false
	car.set_physics_process(true)
	await _run_ticks(50)
	assert_eq(car.get_boost_strength(), 0.0)
	assert_between(car.speed, 0.0, TOP_SPEED)


func test_a_reset_ends_the_boost_and_keeps_the_charge() -> void:
	var car := _add_car(2)
	await _drive(car, [0], 5)
	assert_true(car.is_boosting())
	car.reset_to(Transform2D.IDENTITY)
	assert_false(car.is_boosting())
	assert_eq(car.get_boost_strength(), 0.0)
	assert_eq(CarCharge.of(car).amount, 1)
	var speeds := (await _drive(car, [], 90)).speeds
	assert_almost_eq(speeds.max() as float, TOP_SPEED, 0.01)


func test_a_wall_stops_a_boosting_car() -> void:
	for boost: Array in [[], [0]]:
		var wall := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(40, 400)
		shape.shape = rectangle
		wall.add_child(shape)
		wall.position = Vector2(120, 0)
		add_child(wall)
		var car := _add_car(1)
		var hits: Array[float] = []
		car.wall_hit.connect(func(strength: float) -> void: hits.append(strength))
		var log := await _drive(car, boost, 60)
		assert_eq(hits.size(), 1)
		# So it costs more health, by its speed alone.
		assert_almost_eq(hits[0], TOP_SPEED * (1.25 if boost else 1.0), 0.5)
		assert_lt(log.places[-1].x, 87.0, "did not get into the wall")
		assert_lt(car.speed, 0.2 * TOP_SPEED)
		car.free()
		wall.free()


func test_a_bump_cannot_push_a_car_beyond_its_top_speed_of_the_moment() -> void:
	var car := _add_car(1)
	assert_eq(car.get_top_speed(), TOP_SPEED)
	await _drive(car, [0], 5)
	assert_almost_eq(car.get_top_speed(), 1.25 * TOP_SPEED, 0.01)
	car.take_bump(Vector2(500, 0))
	assert_almost_eq(car.speed, 1.25 * TOP_SPEED, 0.01)


func test_the_flame_shows_only_a_boost() -> void:
	var car := _add_car(1)
	var flame: Node2D = car.get_node(^"BoostFlame")
	var draws: Array[int] = [0]
	flame.draw.connect(func() -> void: draws[0] += 1)
	await _drive(car, [], 5)
	draws[0] = 0
	await _drive(car, [], 5)
	assert_eq(draws[0], 0, "not drawn again without a change")
	await _drive(car, [0], 5)
	assert_gt(draws[0], 0)


## Adds a car with this many charges that stands by until [method _drive] runs it.
func _add_car(charges: int, speed := TOP_SPEED) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.stats = FIXED_STATS
	car.speed = speed
	var driver := BoostDriver.new()
	car.add_child(driver)
	car.driver = driver
	add_child(car)
	autofree(car)
	car.set_physics_process(false)
	if charges > 0:
		CarCharge.of(car).begin()
		for i: int in charges:
			CarCharge.of(car).gain()
	return car


## Drives for [param ticks], pressing boost in the ones in [param presses].
func _drive(car: Car, presses: Array, ticks: int) -> CarLog:
	var driver: BoostDriver = car.driver
	driver.presses.assign(presses)
	driver.tick = 0
	await get_tree().physics_frame
	var log := CarLog.new()
	car.add_child(log)
	car.set_physics_process(true)
	await _run_ticks(ticks)
	car.set_physics_process(false)
	log.set_physics_process(false)
	return log


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
