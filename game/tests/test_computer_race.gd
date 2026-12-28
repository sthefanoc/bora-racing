extends GutTest
## Checks the race of one player against the computer: how it is set up, how it ends for
## the player, and that it saves nothing. test_race_loop.gd plays it from the start screen.
##
## The laps before the interesting moment are reported by hand, so the outcome does not
## depend on how well the computer drives.

const SCENE := preload("res://race/computer_race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const LapTest := preload("res://tests/test_laps.gd")
const COMPUTER: Player = preload("res://race/computer.tres")
const TempFolder := preload("res://tests/temp_folder.gd")
const TICK := 1.0 / 60.0
## Px per tick at the top speed of 360 px/s.
const STEP := 6.0
const FINISH_X := 430.0

var _temp_dir: DirAccess
var _chosen_dir: String
var _race: Race
var _player: Car
var _computer: Car
var _results: Array[CarResult] = []


## Drives straight on at full throttle.
class StraightDriver extends Driver:
	func drive(car: Car) -> void:
		car.steer = 0.0
		car.throttle = 1.0
		car.brake = 0.0


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())
	_results.clear()


func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null


func test_one_player_and_one_computer_with_the_same_car() -> void:
	await _add_race(3.0)
	assert_eq(_race.get_cars(), [_player, _computer] as Array[Car])
	for car: Car in _race.get_cars():
		var marker: Marker2D = _race.get_node("Track/Starts/Start%d" % (car.get_index() + 1))
		assert_almost_eq(car.global_position, marker.global_position, Vector2(0.01, 0.01))
		assert_eq(car.stats, TimeTrial.STATS, "the starter car")
		assert_true(car.is_ancestor_of(car.driver), "its own driver")
	assert_eq((_player.driver as HumanDriver).action_prefix, "p1")
	assert_eq((_computer.driver as ComputerDriver).racing_line,
			_race.get_node(^"Track/RacingLine") as Path2D)
	assert_eq((_computer.driver as ComputerDriver).gates, _race.get_node(^"Track/Gates") as Node2D)
	assert_eq(Player.get_name_of(_player), "Player 1")
	assert_eq(Player.get_name_of(_computer), "Computer")
	assert_eq(Player.of(_computer), COMPUTER)
	assert_eq((_race.get_node(^"DebugOverlay") as CanvasLayer).get(&"car"), _player)


func test_the_computer_waits_for_the_countdown_and_then_drives() -> void:
	await _add_race(0.5)
	var start := _computer.global_position
	await _run_ticks(29)
	assert_eq(_race.state, Race.State.COUNTDOWN)
	assert_eq(_computer.global_position, start)
	await _run_ticks(60)
	assert_gt(_computer.speed, 100.0)
	assert_eq(_player.speed, 0.0, "nobody presses a key")


# Both drive all three laps. The computer starts late, so the player wins.
func test_the_race_ends_as_soon_as_an_automated_player_wins() -> void:
	await _add_race()
	var pilot: LapTest.Autopilot = autofree(LapTest.Autopilot.new())
	pilot.line = (_race.get_node(^"Track/RacingLine") as Path2D).curve
	pilot.brakes_for_hairpin = true
	_player.driver = pilot
	var computer_driver := _computer.driver
	_computer.driver = null
	await _run_ticks(240)
	_computer.driver = computer_driver
	for tick: int in 1800:
		if _race.state == Race.State.RESULTS:
			break
		await _run_ticks(1)
	assert_eq(_get_result_cars(), [_player] as Array[Car], "without waiting for the computer")
	assert_eq(_race.race_time, _results[0].total_time)
	assert_between(_race.get_laps(_computer), 1, 2)
	var speed := _computer.speed
	assert_gt(speed, 0.0)
	await _run_ticks(30)
	assert_lt(_computer.speed, speed, "rolls to a stop")
	assert_eq(_results.size(), 1, "delivered once")
	_assert_nothing_saved()


# However long it takes. In versus the race would end after 30 seconds.
func test_the_player_can_always_finish_after_the_computer() -> void:
	await _add_race()
	await _run_ticks(60)
	_report_laps(_computer, 3)
	await _run_ticks(1)
	assert_true(is_inf(_race.finish_deadline), "no time limit")
	await _run_ticks(roundi(1.5 * Race.FINISH_SECONDS / TICK))
	assert_eq(_race.state, Race.State.RUNNING)
	assert_true(_player.controls_enabled)
	assert_false(_computer.controls_enabled)
	_report_laps(_player, 3)
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RESULTS)
	assert_eq(_get_result_cars(), [_computer, _player] as Array[Car])
	assert_eq(_results[0].position, 1)
	assert_eq(_results[1].position, 2)
	assert_eq(_race.race_time, _results[1].total_time)
	_assert_nothing_saved()


# Both really cross the line in the same tick, so the race must not end before the tick
# does, whoever comes first.
func test_a_close_finish_and_a_draw() -> void:
	for lead: float in [2.0, 0.0, -2.0]:
		await _add_race()
		await _run_ticks(1)
		_player.driver = autofree(StraightDriver.new())
		_put_before_finish(_player, 3.0 - lead / 2.0, 590.0)
		# On the racing line, where the computer drives straight on too.
		_put_before_finish(_computer, 3.0 + lead / 2.0, 630.0)
		await _run_ticks(4)
		assert_eq(_race.state, Race.State.RESULTS)
		assert_eq(_results.size(), 2, "lead %s px" % lead)
		if _results.size() < 2:
			return
		assert_eq(_results[0].is_draw, lead == 0.0, "lead %s px" % lead)
		if lead != 0.0:
			assert_eq(_results[0].car, _player if lead > 0.0 else _computer, "lead %s px" % lead)
		assert_eq(_race.race_time, _results[1].total_time, "clock shows the last finish")
		_assert_nothing_saved()
		_race.free()


# The computer completes an ordinary lap in the tick of the player's finish, but later.
func test_a_lap_of_the_computer_does_not_change_the_final_time() -> void:
	await _add_race()
	await _run_ticks(60)
	_report_laps(_computer, 1)
	_report_laps(_player, 3, 0.01)
	await _run_ticks(1)
	assert_almost_eq(_race.race_time, 1.0 - 0.01, 0.0001)
	assert_eq(_race.race_time, _results[0].total_time)


func test_time_runs_from_the_first_player_when_two_play() -> void:
	await _add_race(0.0, 1)
	var second := _race.get_cars()[2]
	await _run_ticks(60)
	_report_laps(_computer, 3)
	await _run_ticks(60)
	assert_true(is_inf(_race.finish_deadline))
	_report_laps(second, 3)
	await _run_ticks(1)
	assert_almost_eq(_race.finish_deadline, 2.0 + Race.FINISH_SECONDS, 0.001)
	assert_eq(_race.state, Race.State.RUNNING, "waits for player 1")
	_report_laps(_player, 3)
	await _run_ticks(1)
	assert_eq(_get_result_cars(), [_computer, second, _player] as Array[Car])


func test_a_race_among_computers_waits_for_all_of_them() -> void:
	await _add_race()
	var driver := ComputerDriver.new()
	driver.racing_line = _race.get_node(^"Track/RacingLine")
	_player.add_child(driver)
	_player.driver = driver
	await _run_ticks(60)
	_report_laps(_player, 3)
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RUNNING)
	assert_almost_eq(_race.finish_deadline, 1.0 + Race.FINISH_SECONDS, 0.001)
	_report_laps(_computer, 3)
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RESULTS)


# Car goes on without its driver too. The car then counts as a player's.
func test_a_freed_driver_does_not_break_the_race() -> void:
	await _add_race()
	_computer.driver.free()
	await _run_ticks(60)
	_report_laps(_player, 3)
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RUNNING)
	_report_laps(_computer, 3)
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RESULTS)


func _assert_nothing_saved() -> void:
	assert_null(_race.best_time_attempt)
	assert_false((_race.get_node(^"ResultsScreen/Center/Panel/Rows/BestTime") as Label)
			.is_visible_in_tree())
	assert_eq(_temp_dir.get_files().size(), 0, "no save file")


## Adds the race, with [param more_players] cars that have no driver.
func _add_race(countdown_seconds := 0.0, more_players := 0) -> void:
	await get_tree().physics_frame
	_results.clear()
	_race = SCENE.instantiate()
	_race.countdown_seconds = countdown_seconds
	for i: int in more_players:
		_race.get_node(^"Cars").add_child(CAR_SCENE.instantiate())
		var marker := Marker2D.new()
		marker.position = Vector2(300, 660)
		_race.get_node(^"Track/Starts").add_child(marker)
	add_child_autofree(_race)
	_player = _race.get_node(^"Cars/Car")
	_computer = _race.get_node(^"Cars/Car2")
	_race.results_ready.connect(func(results: Array[CarResult]) -> void:
		_results.append_array(results))


func _get_result_cars() -> Array[Car]:
	var cars: Array[Car] = []
	for result: CarResult in _results:
		cars.append(result.car)
	return cars


# Reports laps the way the gates do.
func _report_laps(car: Car, count: int, seconds_ago := 0.0) -> void:
	for lap: int in count:
		for gate: Gate in _race.get_node(^"Track/Gates").get_children():
			gate.crossed.emit(car, seconds_ago)


## Leaves the car at top speed with only the finish line to go. It crosses in the second
## tick, because a gate takes the first one after a reset for a jump, and reaches the line
## [param distance] px into it, less than STEP.
func _put_before_finish(car: Car, distance: float, y: float) -> void:
	_report_laps(car, Race.LAP_COUNT - 1)
	for gate: Gate in _race.get_node(^"Track/Gates").get_children().slice(0, -1):
		gate.crossed.emit(car, 0.0)
	car.reset_to(Transform2D(0.0, Vector2(FINISH_X - STEP - distance, y)))
	car.speed = car.stats.max_speed


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
