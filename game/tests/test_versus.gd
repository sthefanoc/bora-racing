extends GutTest
## Checks the versus race: how it is set up, that starting over gives two fresh cars,
## and that it never changes a best time. test_two_players.gd covers its keys.

const VERSUS_SCENE := preload("res://race/versus.tscn")
const RACE_SCENE := preload("res://race/race.tscn")
const LapTest := preload("res://tests/test_laps.gd")
const TempFolder := preload("res://tests/temp_folder.gd")
## Longer than three laps of 8 to 9 seconds. A stuck car stops the drive here.
const TICK_LIMIT := 2400

var _temp_dir: DirAccess
var _chosen_dir: String
var _race: Race


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())


# These are global, so they would leak into the next test.
func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	_remove_race()


func test_two_players_with_the_same_car_start_on_their_own_markers() -> void:
	await _add_race(3.0)
	_assert_fresh_race()


func test_time_trial_keeps_one_car_without_a_marker() -> void:
	var trial: Race = autofree(RACE_SCENE.instantiate())
	assert_eq(trial.get_node(^"Cars").get_child_count(), 1)
	assert_null(Player.of(trial.get_node(^"Cars/Car") as Car))


func test_restart_and_race_again_give_two_fresh_cars() -> void:
	for button: NodePath in [^"PausePanel/Center/Panel/Buttons/Restart",
			^"ResultsScreen/Center/Panel/Rows/RaceAgain"]:
		await _add_race(0.0)
		for car: Car in _cars():
			car.driver = null
			car.throttle = 1.0
			car.steer = -0.2
		await _run_ticks(60)
		_report_lap(_cars()[1])
		for car: Car in _cars():
			assert_gt(car.speed, 100.0, "%s left the start" % car.name)
		var old_race := _race
		(_race.get_node(button) as Button).pressed.emit()
		await _run_ticks(3)
		_race = get_tree().current_scene as Race
		assert_not_null(_race)
		if _race == null:
			return
		assert_false(is_same(_race, old_race), "a new race")
		_assert_fresh_race()
		_remove_race()


func test_the_two_cars_bump_into_each_other() -> void:
	for rammer: int in 2:
		await _add_race(0.0)
		await _run_ticks(2)
		var cars := _cars()
		for car: Car in cars:
			car.driver = null
		var front := cars[1 - rammer]
		var start := front.global_position
		cars[rammer].reset_to(Transform2D(0.0, start - Vector2(60, 0)))
		cars[rammer].throttle = 1.0
		await _run_ticks(60)
		assert_gt(front.global_position.x, start.x + 5.0, "%s is pushed" % front.name)
		assert_gt(front.speed, 0.0, "and rolls")
		assert_gt(front.global_position.x - cars[rammer].global_position.x, 27.9, "no overlap")
		_remove_race()


func test_a_whole_race_saves_no_best_time() -> void:
	await _add_race(0.0)
	for car: Car in _cars():
		var pilot: LapTest.Autopilot = autofree(LapTest.Autopilot.new())
		pilot.line = (_race.get_node(^"Track/RacingLine") as Path2D).curve
		# Slows down for the hairpin, which is faster, so player 2 wins.
		pilot.brakes_for_hairpin = car == _cars()[1]
		car.driver = pilot
	var results := _collect_results()
	for tick: int in TICK_LIMIT:
		if _race.state == Race.State.RESULTS:
			break
		await _run_ticks(1)
	assert_eq(results.size(), 2, "both finished")
	assert_false(TimeTrial.follows_rules(results))
	_assert_nothing_saved("whole race")
	assert_eq(_temp_dir.get_files().size(), 0, "no save file")

	# The screen shows the numbers that are on the cars.
	var times: GridContainer = _race.get_node(^"ResultsScreen/Center/Panel/Rows/Times")
	assert_eq((times.get_child(6) as Label).text, "Player 2")
	assert_eq((times.get_child(11) as Label).text, "Player 1")


func test_an_existing_best_time_stays() -> void:
	# Slower than the race below, so a time trial would replace it.
	BestTimes.record(&"test_oval", 3000.0)
	var path := _temp_dir.get_current_dir().path_join("best_times.json")
	var before := FileAccess.get_file_as_string(path)
	assert_ne(before, "")
	for order: Array in [[0, 1], [1, 0]]:
		await _add_race(0.0)
		var results := _collect_results()
		await _run_ticks(600)
		for i: int in order:
			for lap: int in Race.LAP_COUNT:
				_report_lap(_cars()[i])
			await _run_ticks(2)
		assert_eq(results.size(), 2, "both finished")
		_assert_nothing_saved("finished in the order %s" % [order])
		assert_eq(FileAccess.get_file_as_string(path), before)
		_remove_race()


func test_a_race_that_only_one_player_finishes_saves_nothing() -> void:
	await _add_race(0.0)
	var results := _collect_results()
	await _run_ticks(600)
	for lap: int in Race.LAP_COUNT:
		_report_lap(_cars()[0])
	await _run_ticks(2)
	assert_eq(_race.state, Race.State.RUNNING, "waits for player 2")
	_race.end_race()
	assert_eq(results.size(), 1)
	_assert_nothing_saved("stopped early")
	assert_eq(_temp_dir.get_files().size(), 0, "no save file")


func test_a_track_with_one_start_marker_saves_nothing_either() -> void:
	var race: Race = VERSUS_SCENE.instantiate()
	race.get_node(^"Track/Starts/Start2").free()
	await _add_race(0.0, race)
	assert_push_error("Car2 stays parked")
	var results := _collect_results()
	await _run_ticks(600)
	for lap: int in Race.LAP_COUNT:
		_report_lap(_cars()[0])
	await _run_ticks(2)
	assert_eq(results.size(), 1, "without the parked car")
	_assert_nothing_saved("second car parked")
	assert_eq(_temp_dir.get_files().size(), 0, "no save file")


func _assert_fresh_race() -> void:
	var cars := _cars()
	assert_eq(cars.size(), 2)
	assert_eq(_race.state, Race.State.COUNTDOWN)
	assert_eq(_race.race_time, 0.0)
	for i: int in cars.size():
		var car := cars[i]
		var marker: Marker2D = _race.get_node("Track/Starts/Start%d" % (i + 1))
		assert_almost_eq(car.global_position, marker.global_position, Vector2(0.01, 0.01))
		assert_almost_eq(car.global_rotation, marker.global_rotation, 0.001)
		assert_eq(car.speed, 0.0)
		assert_eq(_race.get_laps(car), 0)
		assert_eq(car.stats, TimeTrial.STATS, "the starter car")
		assert_eq(Player.of(car).number, i + 1)
		assert_eq((car.driver as HumanDriver).action_prefix, "p%d" % (i + 1))
		assert_true(car.is_ancestor_of(car.driver), "its own driver")


func _assert_nothing_saved(label: String) -> void:
	assert_eq(_race.state, Race.State.RESULTS, label)
	assert_null(_race.best_time_attempt, label)
	var line: Label = _race.get_node(^"ResultsScreen/Center/Panel/Rows/BestTime")
	assert_false(line.is_visible_in_tree(), label)


# A restart loads the current scene again, which has to be below the root.
func _add_race(countdown_seconds: float, race: Race = VERSUS_SCENE.instantiate()) -> void:
	await get_tree().physics_frame
	_race = race
	_race.countdown_seconds = countdown_seconds
	get_tree().root.add_child(_race)
	get_tree().current_scene = _race


# Not left to GUT, because a restart replaces the race.
func _remove_race() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


func _cars() -> Array[Car]:
	var cars: Array[Car] = []
	cars.assign(_race.get_node(^"Cars").get_children())
	return cars


func _collect_results() -> Array[CarResult]:
	var results: Array[CarResult] = []
	_race.results_ready.connect(func(delivered: Array[CarResult]) -> void:
		results.append_array(delivered))
	return results


# Reports a lap the way the gates do.
func _report_lap(car: Car) -> void:
	for gate: Gate in _race.get_node(^"Track/Gates").get_children():
		gate.crossed.emit(car, 0.0)


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
