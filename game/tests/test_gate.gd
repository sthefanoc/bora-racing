extends GutTest
## Drives cars across one gate at the origin. Race direction is +X.

const CAR_SCENE := preload("res://car/car.tscn")
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const TICK := 1.0 / 60.0


## Writes down the ticks in which its car moves.
class TickLog extends Driver:
	var ticks: Array[int] = []

	func drive(_car: Car) -> void:
		ticks.append(Engine.get_physics_frames())


var _gate: Gate
## One entry per crossing.
var _cars: Array[Car] = []
var _seconds_ago: Array[float] = []


func before_each() -> void:
	_cars.clear()
	_seconds_ago.clear()
	_gate = Gate.new()
	add_child_autofree(_gate)
	_gate.crossed.connect(func(car: Car, seconds_ago: float) -> void:
		_cars.append(car)
		_seconds_ago.append(seconds_ago))


func test_forward_crossing_counts_once_at_any_speed() -> void:
	# From 0.1 px to the full 6 px per tick, starting at uneven distances.
	for speed: float in [6.0, 47.0, 180.0, 360.0]:
		for start: float in [-3.0, -3.7, -6.0]:
			_cars.clear()
			var car := _add_car(Vector2(start, 0), 0.0, speed)
			await wait_physics_frames(ceili(-start / speed * 60) + 10)
			assert_eq(_cars, [car] as Array[Car], "%s px/s from %s" % [speed, start])
			car.free()
			_replace_gate()


func test_backward_crossings_do_not_count() -> void:
	_add_car(Vector2(20, 0), PI, 360.0)
	_add_car(Vector2(20, 30), PI, 20.0)
	# Facing race direction, but rolling backward.
	_add_car(Vector2(20, -30), 0.0, -100.0)
	await wait_physics_frames(90)
	for car: Car in _gate._last_positions:
		assert_lt(car.position.x, 0.0, "crossed")
	assert_eq(_cars.size(), 0)


func test_reversing_across_in_race_direction_counts() -> void:
	var car := _add_car(Vector2(-20, 0), PI, -100.0)
	await wait_physics_frames(30)
	assert_gt(car.position.x, 0.0, "crossed")
	assert_eq(_cars, [car] as Array[Car])


func test_touching_the_line_without_crossing_does_not_count() -> void:
	# The nose is over the line, but the center turns back before it.
	var car := _add_car(Vector2(-15, 0), 0.0, 60.0)
	await wait_physics_frames(12)
	assert_between(car.position.x, -14.0, -1.0, "nose over the line")
	_hold_speed(car, -60.0)
	await wait_physics_frames(30)
	# The same from the other side, which would have been a backward crossing.
	car.reset_to(Transform2D(PI, Vector2(15, 0)))
	_hold_speed(car, 60.0)
	await wait_physics_frames(12)
	assert_between(car.position.x, 1.0, 14.0, "nose over the line")
	_hold_speed(car, -60.0)
	await wait_physics_frames(30)
	assert_eq(_cars.size(), 0)


func test_turning_around_on_the_line() -> void:
	# Comes in backward, turns around on the line and leaves the way it came. Its
	# center went across and came back, so only the way back is reported.
	var car := _add_car(Vector2(10, -20), PI, 100.0)
	car.steer = -1.0
	var lowest := INF
	for tick: int in 120:
		await get_tree().physics_frame
		lowest = minf(lowest, car.position.x)
		if car.position.x > 25.0:
			break
	assert_lt(lowest, 0.0, "got across")
	assert_gt(car.position.x, 25.0, "came back")
	assert_eq(_cars.size(), 1, "one forward crossing for one backward crossing")


func test_stopping_exactly_on_the_line_counts_once() -> void:
	assert_eq(_gate.get_crossing(Vector2(-6, 0), Vector2.ZERO), 1.0, "arriving")
	assert_eq(_gate.get_crossing(Vector2.ZERO, Vector2.ZERO), -1.0, "standing")
	assert_eq(_gate.get_crossing(Vector2.ZERO, Vector2(6, 0)), -1.0, "driving on")
	assert_eq(_gate.get_crossing(Vector2.ZERO, Vector2(-6, 0)), -1.0, "backing off")


func test_the_line_ends_at_its_width() -> void:
	for side: float in [-1.0, 1.0]:
		assert_almost_eq(_gate.get_crossing(Vector2(-3, 69 * side), Vector2(3, 69 * side)), 0.5, 0.001)
		assert_eq(_gate.get_crossing(Vector2(-3, 71 * side), Vector2(3, 71 * side)), -1.0)


func test_gate_can_be_placed_and_turned() -> void:
	_gate.transform = Transform2D(PI / 2, Vector2(500, 300))
	assert_almost_eq(_gate.get_crossing(Vector2(550, 299), Vector2(550, 303)), 0.25, 0.001)
	assert_eq(_gate.get_crossing(Vector2(550, 303), Vector2(550, 299)), -1.0)


func test_resets_never_count_as_crossings() -> void:
	var car := _add_car(Vector2(-60, 0), 0.0, 0.0)
	# Across the line in race direction, onto it, and away from it.
	for x: float in [60.0, -60.0, 0.0, 100.0, -100.0, 4.0, -4.0, 0.0, -40.0]:
		car.reset_to(Transform2D(0, Vector2(x, 0)))
		await wait_physics_frames(2)
	assert_eq(_cars.size(), 0)
	# The same while driving, as when a player holds the accelerator through R.
	for i: int in 3:
		_hold_speed(car, 360.0)
		await wait_physics_frames(2)
		car.reset_to(Transform2D(0, Vector2(10, 0)))
		await wait_physics_frames(2)
		car.reset_to(Transform2D(0, Vector2(-40, 0)))
	assert_eq(_cars.size(), 0)
	# The gate still works from the new place.
	_hold_speed(car, 360.0)
	await wait_physics_frames(20)
	assert_eq(_cars, [car] as Array[Car])


func test_crossing_time_within_a_tick() -> void:
	# The first car needs 0.5 ticks to the line and the second 0.25.
	var late := _add_car(Vector2(-3, 0), 0.0, 360.0)
	var early := _add_car(Vector2(-1.5, 20), 0.0, 360.0)
	await wait_physics_frames(3)
	assert_eq(_cars, [late, early] as Array[Car])
	assert_almost_eq(_seconds_ago[0], 0.5 * TICK, 0.0001)
	assert_almost_eq(_seconds_ago[1], 0.75 * TICK, 0.0001)


func test_crossing_is_reported_in_the_tick_it_happens() -> void:
	# The gate comes before the car in the tree, but must run after it.
	var car := _add_car(Vector2(-3, 0), 0.0, 360.0)
	var moves: TickLog = autofree(TickLog.new())
	car.driver = moves
	var crossing_ticks: Array[int] = []
	_gate.crossed.connect(func(_car: Car, _seconds_ago: float) -> void:
		crossing_ticks.append(Engine.get_physics_frames()))
	await wait_physics_frames(3)
	assert_eq(crossing_ticks, [moves.ticks[0]] as Array[int], "the first move crosses")


# The old gate still holds a freed car, so tests that remove cars need a new one.
func _replace_gate() -> void:
	_gate.free()
	before_each()


## Adds a car that drives at a steady speed.
func _add_car(at: Vector2, angle: float, speed: float) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.stats = FIXED_STATS
	car.position = at
	car.rotation = angle
	_hold_speed(car, speed)
	add_child_autofree(car)
	_gate.watch(car)
	return car


## Sets the speed, and the pedals that keep it.
func _hold_speed(car: Car, speed: float) -> void:
	car.speed = speed
	car.throttle = maxf(speed, 0.0) / FIXED_STATS.max_speed
	car.brake = maxf(-speed, 0.0) / FIXED_STATS.reverse_speed
