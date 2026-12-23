extends GutTest
## Drives cars in the race scene to check that it counts driven laps and nothing
## else. Cars pass through one another, so several share the track and each test
## takes only as long as its slowest car.

const RACE_SCENE := preload("res://race/race.tscn")
const LapTest := preload("res://tests/test_laps.gd")
const CAR_SCENE := preload("res://car/car.tscn")
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
## Plenty for the slowest test. A stuck car stops the drive here.
const TIME_LIMIT := 60.0
const FINISH := 3
## How far a car is moved to skip a gate, in px.
const JUMP := 60.0


## Follows a line beside the racing line and keeps a record of the drive.
class Pilot extends Driver:
	const LOOK_AHEAD := 70.0
	const STEER_GAIN := 4.0

	var car: Car
	var line: Curve2D
	## Px to the right of the racing line.
	var lane := 0.0
	var pace := 1.0
	## 1 to drive in race direction, -1 against it.
	var direction := 1.0
	## Every crossing the gates reported, valid or not.
	var crossings: Array[int] = []
	## Way driven along the line since the start, in px. Negative going backward.
	var travelled := 0.0
	## Greatest distance from the racing line, in px, to either side.
	var farthest_left := 0.0
	var farthest_right := 0.0

	var _last_offset := -1.0

	func drive(_car: Car) -> void:
		var length := line.get_baked_length()
		var offset := line.get_closest_offset(car.position)
		if _last_offset >= 0.0:
			travelled += wrapf(offset - _last_offset, -length / 2, length / 2)
		_last_offset = offset
		var side := (line.sample_baked_with_rotation(offset).affine_inverse() * car.position).y
		farthest_left = minf(farthest_left, side)
		farthest_right = maxf(farthest_right, side)

		var ahead := line.sample_baked_with_rotation(
				fposmod(offset + LOOK_AHEAD * direction, length))
		var target := ahead * Vector2(0, lane)
		var turn := angle_difference(car.rotation, car.position.angle_to_point(target))
		car.steer = clampf(turn * STEER_GAIN, -1.0, 1.0)
		car.throttle = pace


var _race: Race
var _line: Curve2D
var _gates: Array[Gate] = []
var _pilots: Dictionary[Car, Pilot] = {}


func before_each() -> void:
	_gates.clear()
	_pilots.clear()


# Input is global, so a key left down would leak into the next test.
func after_each() -> void:
	_send_reset_key(false)


func test_lap_times_and_results_match_the_autopilot() -> void:
	await get_tree().physics_frame
	_add_race(1)
	var car: Car = _race.get_node(^"Cars/Car")
	var autopilot: LapTest.Autopilot = add_child_autofree(LapTest.Autopilot.new())
	autopilot.line = _line
	autopilot.brakes_for_hairpin = true
	car.driver = autopilot
	var totals: Array[int] = []
	var times: Array[float] = []
	_race.lap_completed.connect(func(who: Car, laps: int, time: float) -> void:
		assert_eq(who, car)
		totals.append(laps)
		times.append(time))
	var deliveries: Array[Array] = []
	_race.results_ready.connect(func(results: Array[CarResult]) -> void:
		deliveries.append(results))

	# Works out each crossing of the finish line from the car's own positions and
	# the number of ticks, without the race's clock.
	var finish := _gates[FINISH].position
	var measured: Array[float] = []
	var before := car.position
	for tick: int in roundi(TIME_LIMIT * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		var now := car.position
		if absf(now.y - finish.y) < 70.0 and before.x < finish.x and now.x >= finish.x:
			var fraction := (finish.x - before.x) / (now.x - before.x)
			# This many whole ticks had passed at the position before.
			measured.append((tick + fraction) / Engine.physics_ticks_per_second)
		before = now
		if measured.size() == 4:
			break

	assert_eq(totals, [1, 2, 3] as Array[int], "three circuits are three laps")
	assert_eq(_race.get_laps(car), 3)
	assert_eq(autopilot.lap_times.size(), 3, "laps by the autopilot's count")
	if times.size() != 3 or autopilot.lap_times.size() != 3:
		return
	for lap: int in 3:
		assert_almost_eq(times[lap], measured[lap + 1], 0.0005, "finish of lap %d" % (lap + 1))
	# The autopilot counts whole ticks. Its laps end at the start position instead
	# of the finish line, which only the first lap notices.
	for lap: int in [1, 2]:
		assert_almost_eq(times[lap] - times[lap - 1], autopilot.lap_times[lap], 1.5 / 60,
				"time of lap %d" % (lap + 1))

	assert_eq(_race.state, Race.State.RESULTS)
	assert_eq(_race.race_time, times[2], "clock stops at the finish")
	assert_eq(deliveries.size(), 1, "results come once")
	if deliveries.size() != 1:
		return
	var result: CarResult = deliveries[0][0]
	assert_eq(result.position, 1)
	assert_almost_eq(result.total_time, measured[3], 0.0005, "total time")
	assert_eq(result.lap_times.size(), 3)
	assert_almost_eq(result.lap_times[0], measured[1], 0.0005, "first lap, from the start")
	for lap: int in [1, 2]:
		assert_almost_eq(result.lap_times[lap], measured[lap + 1] - measured[lap], 0.0005,
				"result of lap %d" % (lap + 1))
	assert_almost_eq(result.lap_times[0] + result.lap_times[1] + result.lap_times[2],
			result.total_time, 0.000001, "laps add up")


func test_three_circuits_count_three_laps_for_each_car() -> void:
	var pilots := _add_race(4)
	var middle := pilots[0]
	var slow := pilots[1]
	slow.pace = 0.5
	var left := pilots[2]
	left.lane = -70.0
	var right := pilots[3]
	right.lane = 70.0
	var expected: Array[int] = [FINISH]
	for lap: int in 3:
		expected.append_array([0, 1, 2, FINISH])
	var results: Array[CarResult] = []
	_race.results_ready.connect(func(delivered: Array[CarResult]) -> void:
		results.assign(delivered))

	await _drive_until(func() -> bool: return _laps(middle) == 3)
	assert_lt(_laps(slow), 3, "cars keep separate counts")
	assert_true(await _drive_until(func() -> bool:
		return _race.state == Race.State.RESULTS), "all finished")
	for pilot: Pilot in _pilots.values():
		assert_eq(_laps(pilot), 3)
		assert_eq(pilot.crossings, expected, "every gate once per lap")
	assert_eq(middle.car.speed, 0.0, "rolled to a stop while others raced")
	assert_eq(results.map(func(result: CarResult) -> int: return result.position), [1, 2, 3, 4])
	assert_eq(results[-1].car, slow.car, "slowest comes last")
	# The middle of a car sliding along the wall is 7 px from it.
	assert_lt(left.farthest_left, -60.0, "drove along the left wall")
	assert_gt(right.farthest_right, 60.0, "drove along the right wall")


# Only the finish line may tell cars apart, not the place they start from.
func test_both_start_markers_are_equally_fast() -> void:
	_add_race(2)
	for car: Car in _pilots:
		var autopilot: LapTest.Autopilot = add_child_autofree(LapTest.Autopilot.new())
		autopilot.line = _line
		autopilot.brakes_for_hairpin = true
		car.driver = autopilot
	var first_laps: Dictionary[Car, float] = {}
	_race.lap_completed.connect(func(car: Car, laps: int, time: float) -> void:
		if laps == 1:
			first_laps[car] = time)
	var places: Array[Vector2] = []
	for car: Car in _pilots:
		places.append(car.position)
	assert_ne(places[0], places[1], "different places")

	assert_true(await _drive_until(func() -> bool: return first_laps.size() == 2))
	var times := first_laps.values()
	if times.size() == 2:
		assert_almost_eq(times[0], times[1], 0.03, "seconds for the first lap")


func test_r_restarts_the_lap_of_every_car() -> void:
	var pilots := _add_race(2)
	await _drive_until(func() -> bool:
		return _all(func(pilot: Pilot) -> bool: return pilot.crossings.has(2)))
	_send_reset_key(true)
	await _drive_until(func() -> bool:
		return _all(func(pilot: Pilot) -> bool: return pilot.crossings.count(FINISH) == 2))
	for pilot: Pilot in pilots:
		assert_eq(_laps(pilot), 0, "the cut lap does not count")
	await _drive_until(func() -> bool:
		return _all(func(pilot: Pilot) -> bool: return pilot.crossings.count(FINISH) == 3))
	for pilot: Pilot in pilots:
		assert_eq(_laps(pilot), 1, "clean circuit counts")


func test_laps_match_the_distance_driven() -> void:
	var pilot := _add_race(1)[0]
	await _drive_until(func() -> bool: return _laps(pilot) == 1)
	var start := _line.get_closest_offset(_start().origin)
	var finish := _line.get_closest_offset(_gates[FINISH].position)
	assert_almost_eq(pilot.travelled, _line.get_baked_length() + finish - start, 10.0)


func test_a_lap_with_any_checkpoint_skipped_does_not_count() -> void:
	# Each car jumps over another checkpoint, which the walls do not allow.
	var pilots := _add_race(3)
	for i: int in 3:
		var gate := _line.get_closest_offset(_gates[i].position)
		await _drive_until(func() -> bool:
			return absf(_line.get_closest_offset(pilots[i].car.position) - gate + JUMP / 2) < 6.0)
		pilots[i].car.reset_to(_line.sample_baked_with_rotation(gate + JUMP / 2))

	await _drive_until(func() -> bool:
		return _all(func(pilot: Pilot) -> bool: return pilot.crossings.count(FINISH) == 2))
	for i: int in 3:
		assert_eq(pilots[i].crossings.count(i), 0, "checkpoint %d was skipped" % i)
		assert_eq(_laps(pilots[i]), 0, "without checkpoint %d" % i)

	await _drive_until(func() -> bool:
		return _all(func(pilot: Pilot) -> bool: return pilot.crossings.count(FINISH) == 3))
	for i: int in 3:
		assert_eq(_laps(pilots[i]), 1, "clean circuit after skipping %d" % i)


func test_driving_across_the_finish_again_and_again_does_not_count() -> void:
	var pilot := _add_race(1)[0]
	var car := pilot.car
	var finish := _gates[FINISH].position.x
	for i: int in 3:
		pilot.pace = 0.5
		car.brake = 0.0
		await _drive_until(func() -> bool: return car.position.x > finish + 20)
		pilot.pace = 0.0
		car.brake = 1.0
		await _drive_until(func() -> bool: return car.position.x < finish - 20)
	assert_eq(pilot.crossings, [FINISH, FINISH, FINISH] as Array[int], "only forward crossings")
	assert_eq(_laps(pilot), 0)

	car.brake = 0.0
	pilot.pace = 1.0
	await _drive_until(func() -> bool: return pilot.crossings.count(FINISH) == 5)
	assert_eq(_laps(pilot), 1, "clean circuit counts")


func test_a_backward_circuit_does_not_count() -> void:
	var pilot := _add_race(1)[0]
	# Slow enough to turn around on the road.
	pilot.pace = 0.4
	pilot.direction = -1.0
	await _drive_until(func() -> bool: return pilot.travelled < -_line.get_baked_length() - 50.0)
	assert_eq(pilot.crossings, [] as Array[int], "no gate reported it")

	pilot.direction = 1.0
	await _drive_until(func() -> bool: return pilot.crossings.count(FINISH) == 2)
	assert_eq(pilot.crossings, [FINISH, 0, 1, 2, FINISH] as Array[int])
	assert_eq(_laps(pilot), 1, "clean circuit counts")


func test_turning_around_at_the_finish_does_not_count() -> void:
	# Passes the last checkpoint and the finish, turns back over both, and comes
	# forward again.
	var pilot := _add_race(1)[0]
	pilot.pace = 0.4
	await _drive_until(func() -> bool: return _laps(pilot) == 1)
	for i: int in 2:
		pilot.direction = -1.0
		await _drive_until(func() -> bool:
			return pilot.travelled < _line.get_baked_length() - 600.0)
		pilot.direction = 1.0
		await _drive_until(func() -> bool:
			return pilot.travelled > _line.get_baked_length() + 100.0)
	assert_eq(pilot.crossings.slice(-4), [2, FINISH, 2, FINISH] as Array[int])
	assert_eq(_laps(pilot), 1)


func test_r_is_not_a_shortcut() -> void:
	var pilot := _add_race(1)[0]
	await _drive_until(func() -> bool: return _laps(pilot) == 1)
	await _drive_until(func() -> bool: return pilot.crossings.count(2) == 2)
	_send_reset_key(true)
	await _drive_until(func() -> bool: return pilot.car.position.distance_to(_start().origin) < 5.0)
	var time := _race.race_time
	assert_gt(time, 10.0, "the clock runs on")
	await _drive_until(func() -> bool: return pilot.crossings.count(FINISH) == 3)
	assert_eq(_laps(pilot), 1, "keeps the first lap and gives no other")

	await _drive_until(func() -> bool: return pilot.crossings.count(FINISH) == 4)
	assert_eq(_laps(pilot), 2, "clean circuit counts")
	assert_gt(_race.race_time, time + 7.0)


func test_rolling_over_the_finish_after_the_race_does_not_count() -> void:
	var pilot := _add_race(1)[0]
	await _drive_until(func() -> bool:
		return pilot.crossings.has(2) and pilot.car.position.y > 560.0 \
				and pilot.car.position.x > _gates[FINISH].position.x - 30.0)
	_race.end_race()
	await _drive_until(func() -> bool: return pilot.car.speed == 0.0)
	assert_eq(pilot.crossings.count(FINISH), 2, "rolled over it")
	assert_eq(_laps(pilot), 0)


func _laps(pilot: Pilot) -> int:
	return _race.get_laps(pilot.car)


## Starts a race without a countdown, each car driven by a pilot. The first is the
## race's own car. Cars that find no marker on the track share the first one's place.
func _add_race(car_count: int) -> Array[Pilot]:
	_race = RACE_SCENE.instantiate()
	_race.countdown_seconds = 0.0
	_line = (_race.get_node(^"Track/RacingLine") as Path2D).curve
	var cars := _race.get_node(^"Cars")
	for i: int in car_count - 1:
		cars.add_child(CAR_SCENE.instantiate())
	var starts := _race.get_node(^"Track/Starts")
	while starts.get_child_count() < car_count:
		var marker := Marker2D.new()
		marker.transform = _start()
		starts.add_child(marker)
	var pilots: Array[Pilot] = []
	for car: Car in cars.get_children():
		car.stats = FIXED_STATS
		var pilot := Pilot.new()
		pilot.car = car
		pilot.line = _line
		car.add_child(pilot)
		car.driver = pilot
		_pilots[car] = pilot
		pilots.append(pilot)
	for gate: Gate in _race.get_node(^"Track/Gates").get_children():
		gate.crossed.connect(_record_crossing.bind(_gates.size()))
		_gates.append(gate)
	add_child_autofree(_race)
	return pilots


func _record_crossing(car: Car, _seconds_ago: float, gate: int) -> void:
	_pilots[car].crossings.append(gate)


func _send_reset_key(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _start() -> Transform2D:
	return (_race.get_node(^"Track/Starts/Start1") as Marker2D).transform


func _all(is_true: Callable) -> bool:
	return _pilots.values().all(is_true)


## Lets the cars drive until [param is_done] returns true or time is up, which
## fails the test.
func _drive_until(is_done: Callable) -> bool:
	for tick: int in roundi(TIME_LIMIT * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if is_done.call():
			return true
	fail_test("the cars did not get there in time")
	return false
