extends GutTest
## Checks how a race ends: who wins, when the results come and what they say.
##
## Most tests report the first laps by hand through the gates, and let the cars
## drive only the last few px. Whole races are in test_race_laps.gd.

const RACE_SCENE := preload("res://race/race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const TICK := 1.0 / 60.0
## Px per tick of a car at its top speed of 360 px/s.
const STEP := 6.0
const FINISH_X := 430.0

var _race: Race
var _cars: Array[Car] = []
var _gates: Array[Gate] = []
## What the race delivered, one entry per delivery.
var _deliveries: Array[Array] = []


func before_each() -> void:
	_cars.clear()
	_gates.clear()
	_deliveries.clear()


func test_one_car_ends_the_race_with_its_third_lap() -> void:
	await _add_race(1)
	await _run_ticks(29)
	for lap: int in 2:
		_report_lap(_cars[0])
		await _run_ticks(30)
	assert_eq(_race.state, Race.State.RUNNING, "after two laps")
	assert_eq(_deliveries.size(), 0)
	_report_lap(_cars[0], 0.01)
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RESULTS)

	var result := _get_results()[0]
	assert_eq(result.car, _cars[0])
	assert_eq(result.position, 1)
	assert_false(result.is_draw)
	assert_almost_eq(result.total_time, 1.5 - 0.01, 0.0001)
	assert_eq(result.lap_times.size(), 3)
	for lap: int in 3:
		assert_almost_eq(result.lap_times[lap], [0.5, 0.5, 0.49][lap] as float, 0.0001)
	assert_eq(_race.race_time, result.total_time, "clock shows the finish")
	await _run_ticks(120)
	assert_eq(_race.race_time, result.total_time, "and stands still")
	assert_eq(_deliveries.size(), 1, "delivered once")


func test_the_race_is_over_before_the_next_frame() -> void:
	await _add_race(1)
	_put_before_finish(_cars[0], 3.0)
	var ended_on := [-1, -1]
	_race.lap_completed.connect(func(_car: Car, laps: int, _time: float) -> void:
		if laps == Race.LAP_COUNT:
			ended_on[0] = Engine.get_physics_frames())
	_race.results_ready.connect(func(_results: Array[CarResult]) -> void:
		ended_on[1] = Engine.get_physics_frames())
	await _run_ticks(3)
	assert_gt(ended_on[0], 0, "finished")
	assert_eq(ended_on[1], ended_on[0], "ended in the tick of the finish")


func test_last_lap_then_state_then_results() -> void:
	await _add_race(1)
	var events: Array[String] = []
	_race.lap_completed.connect(func(_car: Car, laps: int, _time: float) -> void:
		assert_eq(_race.state, Race.State.RUNNING, "not over before the tick is")
		events.append("lap %d" % laps))
	_race.state_changed.connect(func(_state: Race.State) -> void: events.append("state"))
	_race.results_ready.connect(func(_results: Array[CarResult]) -> void:
		assert_eq(_race.state, Race.State.RESULTS)
		events.append("results"))
	_report_laps(_cars[0], 3)
	await _run_ticks(2)
	assert_eq(events, ["lap 1", "lap 2", "lap 3", "state", "results"] as Array[String])


# Both cross within one tick, 2 px apart, in both orders of the nodes.
func test_closer_car_wins_within_one_tick() -> void:
	for winner: int in 2:
		await _add_race(2)
		_put_before_finish(_cars[winner], 1.0)
		_put_before_finish(_cars[1 - winner], 3.0)
		var ticks := await _drive_to_the_end()
		assert_eq(ticks[0], ticks[1], "same tick")
		var results := _get_results()
		assert_eq(results.size(), 2, "both have a result")
		if results.size() != 2:
			return
		assert_eq(results[0].car, _cars[winner], "winner is car %d" % winner)
		assert_eq([results[0].position, results[1].position], [1, 2])
		assert_false(results[0].is_draw or results[1].is_draw)
		assert_almost_eq(results[1].total_time - results[0].total_time, 2.0 / 360.0, 0.00001)
		assert_eq(_race.race_time, results[1].total_time, "clock shows the last finish")
		_remove_race()


func test_side_by_side_is_a_draw() -> void:
	for first: int in 2:
		await _add_race(2)
		_put_before_finish(_cars[first], 2.5)
		_put_before_finish(_cars[1 - first], 2.5)
		await _drive_to_the_end()
		var results := _get_results()
		assert_eq(results.size(), 2)
		for result: CarResult in results:
			assert_eq(result.position, 1)
			assert_true(result.is_draw)
		_remove_race()


func test_three_cars_in_one_tick() -> void:
	await _add_race(3)
	_put_before_finish(_cars[0], 5.0)
	_put_before_finish(_cars[1], 1.0)
	_put_before_finish(_cars[2], 1.0)
	var ticks := await _drive_to_the_end()
	assert_eq(ticks, [ticks[0], ticks[0], ticks[0]] as Array[int], "same tick")
	var results := _get_results()
	assert_eq(results.size(), 3)
	if results.size() != 3:
		return
	assert_eq(results.map(func(r: CarResult) -> int: return r.position), [1, 1, 3])
	assert_eq(results.map(func(r: CarResult) -> bool: return r.is_draw), [true, true, false])
	assert_eq(results[2].car, _cars[0])


func test_race_waits_for_every_car() -> void:
	await _add_race(2)
	await _run_ticks(30)
	_report_laps(_cars[1], 3)
	await _run_ticks(60)
	assert_eq(_race.state, Race.State.RUNNING, "one is still racing")
	assert_almost_eq(_race.race_time, 91 * TICK, 0.0001, "clock runs on")
	assert_eq(_deliveries.size(), 0)
	_report_laps(_cars[0], 3, 0.005)
	await _run_ticks(1)
	var results := _get_results()
	assert_eq(results.map(func(r: CarResult) -> Car: return r.car), [_cars[1], _cars[0]])
	assert_almost_eq(results[0].total_time, 31 * TICK, 0.0001, "keeps its own time")
	assert_almost_eq(_race.race_time, 91 * TICK - 0.005, 0.0001)


func test_the_race_ends_when_time_is_up_after_the_first_finish() -> void:
	await _add_race(3)
	assert_eq(_race.finish_deadline, INF)
	await _run_ticks(29)
	_report_laps(_cars[1], 3, 0.01)
	assert_almost_eq(_race.finish_deadline, 30.5 - 0.01, 0.0001)
	await _run_ticks(300)
	# A later finish does not give the last car more time.
	_report_laps(_cars[2], 3)
	await _run_ticks(1499)
	assert_eq(_race.state, Race.State.RUNNING, "one tick to go")
	await _run_ticks(1)
	var results := _get_results()
	assert_eq(_race.state, Race.State.RESULTS)
	assert_eq(results.map(func(r: CarResult) -> Car: return r.car), [_cars[1], _cars[2]])
	assert_eq(_race.race_time, _race.finish_deadline, "clock shows the limit")
	assert_false(_cars[0].controls_enabled)
	# What the results screen can use for a car that did not finish.
	assert_true(_cars[0] in _race.get_cars())
	assert_eq(_race.get_lap_times(_cars[0]), [] as Array[float])


func test_a_finish_in_the_tick_when_time_is_up_still_counts() -> void:
	await _add_race(2)
	_report_laps(_cars[1], 3, 0.01)
	await _run_ticks(1798)
	# It crosses in the second tick from now, the one in which time is up.
	_put_before_finish(_cars[0], 1.0)
	assert_eq(_race.state, Race.State.RUNNING)
	await _run_ticks(2)
	assert_eq(_race.state, Race.State.RESULTS)
	var results := _get_results()
	assert_eq(results.size(), 2)
	if results.size() == 2:
		assert_eq(_race.race_time, results[1].total_time, "clock shows the last finish")


# The earlier of two finishes in one tick can be reported last.
func test_time_counts_from_the_winner() -> void:
	await _add_race(3)
	_report_laps(_cars[0], 3, 0.002)
	_report_laps(_cars[1], 3, 0.012)
	assert_almost_eq(_race.finish_deadline, TICK - 0.012 + 30.0, 0.0001)
	assert_eq(_race.get_finished().map(func(r: CarResult) -> Car: return r.car),
			[_cars[1], _cars[0]])


func test_a_pause_does_not_use_up_the_time_limit() -> void:
	await _add_race(2)
	_report_laps(_cars[1], 3)
	get_tree().paused = true
	await _run_ticks(2000)
	get_tree().paused = false
	assert_eq(_race.state, Race.State.RUNNING)
	await _run_ticks(1790)
	assert_eq(_race.state, Race.State.RUNNING)
	await _run_ticks(15)
	assert_eq(_race.state, Race.State.RESULTS)


func test_a_finished_car_coasts_while_the_others_race() -> void:
	await _add_race(2)
	_put_before_finish(_cars[0], 2.0)
	_cars[1].throttle = 0.5
	await _run_ticks(3)
	assert_eq(_race.get_laps(_cars[0]), 3)
	var speed := _cars[0].speed
	_cars[0].throttle = 1.0
	_cars[0].steer = 1.0
	await _run_ticks(1)
	assert_almost_eq(_cars[0].speed, speed - FIXED_STATS.coast_drag * TICK, 0.001, "slows gently")
	assert_almost_eq(_cars[0].rotation, 0.0, 0.0001, "ignores the wheel")
	await _run_ticks(120)
	assert_eq(_cars[0].speed, 0.0, "stopped")
	assert_almost_eq(_cars[1].speed, 180.0, 0.001, "the other drives on")
	assert_eq(_race.state, Race.State.RUNNING)


func test_a_finished_car_collects_no_more_laps() -> void:
	await _add_race(2)
	var laps: Array[int] = []
	_race.lap_completed.connect(func(_car: Car, total: int, _time: float) -> void:
		laps.append(total))
	_report_laps(_cars[0], 3)
	await _run_ticks(30)
	_report_laps(_cars[0], 3)
	assert_eq(laps, [1, 2, 3] as Array[int])
	assert_eq(_race.get_laps(_cars[0]), 3)
	_report_laps(_cars[1], 3)
	await _run_ticks(1)
	var result := _get_results()[0]
	assert_eq(result.car, _cars[0])
	assert_eq(result.lap_times.size(), 3)
	assert_almost_eq(result.total_time, TICK, 0.0001)


func test_a_race_ended_early_lists_only_finished_cars() -> void:
	await _add_race(2)
	_report_laps(_cars[0], 2)
	_report_laps(_cars[1], 3)
	await _run_ticks(29)
	_race.end_race()
	_race.end_race()
	var results := _get_results()
	assert_eq(results.size(), 1)
	assert_eq(results[0].car, _cars[1])
	assert_almost_eq(_race.race_time, 30 * TICK, 0.0001, "clock stops where it was")
	_report_laps(_cars[0], 1)
	await _run_ticks(2)
	assert_eq(_deliveries.size(), 1, "delivered once")


# For tests that count ticks: one tick of the race has run when this returns.
func _add_race(car_count: int) -> void:
	before_each()
	await get_tree().physics_frame
	_race = RACE_SCENE.instantiate()
	_race.countdown_seconds = 0.0
	var cars := _race.get_node(^"Cars")
	(cars.get_child(0) as Car).driver = null
	for i: int in car_count - 1:
		cars.add_child(CAR_SCENE.instantiate())
	var starts := _race.get_node(^"Track/Starts")
	while starts.get_child_count() < car_count:
		var marker := Marker2D.new()
		marker.position = Vector2(400, 595)
		starts.add_child(marker)
	add_child_autofree(_race)
	for car: Car in cars.get_children():
		car.stats = FIXED_STATS
		_cars.append(car)
	for gate: Gate in _race.get_node(^"Track/Gates").get_children():
		_gates.append(gate)
	_race.results_ready.connect(func(results: Array[CarResult]) -> void:
		_deliveries.append(results))
	await _run_ticks(1)


# Two races must not run at once.
func _remove_race() -> void:
	_race.free()


# The one delivery there should be.
func _get_results() -> Array[CarResult]:
	assert_eq(_deliveries.size(), 1, "deliveries")
	if _deliveries.size() != 1:
		return []
	return _deliveries[0]


func _report_lap(car: Car, seconds_ago := 0.0) -> void:
	for gate: Gate in _gates:
		gate.crossed.emit(car, seconds_ago)


func _report_laps(car: Car, count: int, seconds_ago := 0.0) -> void:
	for lap: int in count:
		_report_lap(car, seconds_ago)


## Leaves the car at top speed with only the finish line to go. It crosses in the
## second tick, because a gate takes the first one after a reset for a jump. In
## that tick it reaches the line after [param distance] px, less than STEP.
func _put_before_finish(car: Car, distance: float) -> void:
	_report_laps(car, Race.LAP_COUNT - 1)
	for gate: Gate in _gates.slice(0, -1):
		gate.crossed.emit(car, 0.0)
	car.reset_to(Transform2D(0.0, Vector2(FINISH_X - STEP - distance, car.position.y)))
	car.speed = FIXED_STATS.max_speed
	car.throttle = 1.0


## Returns the tick in which each car finished.
func _drive_to_the_end() -> Array[int]:
	var ticks: Array[int] = []
	_race.lap_completed.connect(func(_car: Car, _laps: int, _time: float) -> void:
		ticks.append(Engine.get_physics_frames()))
	await _run_ticks(4)
	assert_eq(ticks.size(), _cars.size(), "all finished")
	return ticks


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
