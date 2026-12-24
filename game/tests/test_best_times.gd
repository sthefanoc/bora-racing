extends GutTest
## Checks which races set a best time, that it survives a relaunch and what the
## results screen says about it. test_save_file.gd covers damaged files in general.

const RACE_SCENE := preload("res://race/race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const Outcome := BestTimes.Outcome
const FILE := "best_times.json"
## Values that make a file unusable. 180000 would be fine.
const BAD_TIMES: Array[String] = [
	"0", "-1", "-180000", "0.5", "180000.5", "NaN", "Infinity", "1e300", "86400001",
	'"180000"', "null", "true", "[]", "{}",
]

var _temp_dir: DirAccess
var _chosen_dir: String
var _race: Race


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_use_new_dir()


func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	# Freed here and not by GUT, because a restart replaces the race.
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


func test_only_a_better_time_replaces_the_best() -> void:
	# In order: the time, what comes of it and the best time after it.
	var runs: Array[Array] = [
		[24.5, Outcome.FIRST, 24.5],
		[25.0, Outcome.NOT_BEATEN, 24.5],
		[24.5, Outcome.NOT_BEATEN, 24.5],
		# Shown as 0:24.500 too.
		[24.4996, Outcome.NOT_BEATEN, 24.5],
		[24.499, Outcome.NEW_BEST, 24.499],
		[8.0, Outcome.NEW_BEST, 8.0],
	]
	var best := 0.0
	for run: Array in runs:
		var before := _text()
		var attempt := BestTimes.record(&"oval", run[0] as float)
		assert_eq(attempt.outcome, run[1], str(run))
		assert_eq(attempt.previous_best, best, str(run))
		best = run[2]
		assert_eq(BestTimes.get_best(&"oval"), best, str(run))
		if run[1] == Outcome.NOT_BEATEN:
			assert_eq(_text(), before, "file unchanged")


func test_every_track_has_its_own_best_time() -> void:
	BestTimes.record(&"oval", 24.5)
	assert_eq(BestTimes.get_best(&"rio"), 0.0)
	assert_eq(BestTimes.record(&"rio", 60.0).outcome, Outcome.FIRST)
	assert_eq(BestTimes.record(&"oval", 24.0).outcome, Outcome.NEW_BEST)
	assert_eq(BestTimes.get_best(&"rio"), 60.0)
	assert_eq(JSON.parse_string(_text()),
			{"version": 1.0, "best_times_msec": {"oval": 24000.0, "rio": 60000.0}})


func test_impossible_times_are_not_believed() -> void:
	for time: String in BAD_TIMES:
		_use_new_dir()
		var text := '{"version": 1, "best_times_msec": {"oval": %s}}' % time
		_write(text)
		assert_eq(BestTimes.get_best(&"oval"), 0.0, time)
		assert_eq(BestTimes.record(&"oval", 24.5).outcome, Outcome.FIRST, time)
		assert_eq(BestTimes.get_best(&"oval"), 24.5, time)
		assert_eq(_text("best_times.damaged-1.json"), text, "kept")
	for text: String in ['{"version": 1}', '{"version": 1, "best_times_msec": 3}',
			'{"version": 1, "best_times_msec": {"": 180000}}']:
		_use_new_dir()
		_write(text)
		assert_eq(BestTimes.record(&"oval", 24.5).outcome, Outcome.FIRST, text)
		assert_eq(_text("best_times.damaged-1.json"), text, "kept")


# Becomes infinity. Godot also prints a warning.
func test_a_number_too_big_to_read() -> void:
	_write('{"version": 1, "best_times_msec": {"oval": 1e999}}')
	assert_eq(BestTimes.get_best(&"oval"), 0.0)
	assert_engine_error("Exponent too high")


func test_a_damaged_file_falls_back_to_the_best_time_before() -> void:
	BestTimes.record(&"oval", 25.0)
	BestTimes.record(&"oval", 24.0)
	_write(_text().left(30))
	assert_eq(BestTimes.get_best(&"oval"), 25.0)


func test_a_time_nobody_can_drive_is_not_saved() -> void:
	for time: float in [0.0, -1.0, 1e9, INF, NAN] as Array[float]:
		assert_eq(BestTimes.record(&"oval", time).outcome, Outcome.NOT_SAVED, str(time))
	assert_eq(BestTimes.record(&"", 24.5).outcome, Outcome.NOT_SAVED, "track without an ID")
	assert_eq(_text(), "")


func test_the_game_starts_with_the_time_trial() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), RACE_SCENE.resource_path)
	await _add_race()
	var cars := _race.get_node(^"Cars").get_children()
	assert_eq(cars.size(), TimeTrial.CAR_COUNT)
	assert_eq((cars[0] as Car).stats, TimeTrial.STATS)
	assert_eq(TimeTrial.LAP_COUNT, 3)


func test_only_three_laps_follow_the_rules() -> void:
	var car: Car = autofree(CAR_SCENE.instantiate())
	for laps: int in 5:
		var result := CarResult.new(car)
		for lap: int in laps:
			result.add_lap(lap + 1.0)
		assert_eq(TimeTrial.follows_rules([result]), laps == 3, "%d laps" % laps)
	assert_false(TimeTrial.follows_rules([]))


func test_first_run_then_better_worse_and_equal() -> void:
	# Ticks before the finish, and what the screen says.
	for run: Array in [
		[60, "Your first best time!"],
		[30, "New best time! Before: 0:01.000"],
		[45, "Best time: 0:00.500"],
		[30, "Best time: 0:00.500"],
	]:
		await _add_race()
		await _finish(run[0] as int)
		assert_true(_screen().visible)
		assert_eq(_best_line(), run[1])
		_remove_race()
	assert_eq(BestTimes.get_best(&"test_oval"), 0.5)


func test_race_again_knows_the_best_time() -> void:
	await _add_race()
	await _finish(30)
	RaceRestart.restart(get_tree())
	for frame: int in 5:
		await get_tree().physics_frame
	assert_not_null(get_tree().current_scene)
	_race = get_tree().current_scene
	assert_null(_race.best_time_attempt)
	assert_false(_screen().visible)
	# The countdown.
	await _run_ticks(180)
	await _finish(60)
	assert_eq(_best_line(), "Best time: 0:00.500")


func test_a_race_that_stops_early_saves_nothing() -> void:
	for laps: int in 3:
		await _add_race()
		await _run_ticks(10)
		for lap: int in laps:
			_report_lap(_race.get_node(^"Cars/Car") as Car)
		_race.end_race()
		await _run_ticks(3)
		_assert_nothing_saved("%d laps" % laps)
		_remove_race()


# The car has its three laps, but someone stopped the race before it was over.
func test_a_race_stopped_in_the_tick_of_the_finish_saves_nothing() -> void:
	await _add_race()
	await _run_ticks(10)
	for lap: int in 3:
		_report_lap(_race.get_node(^"Cars/Car") as Car)
	_race.end_race()
	await _run_ticks(3)
	_assert_nothing_saved("stopped")


func test_races_under_other_rules_save_nothing() -> void:
	for has_second_car: bool in [true, false]:
		var race: Race = RACE_SCENE.instantiate()
		if has_second_car:
			race.get_node(^"Cars").add_child(CAR_SCENE.instantiate())
		else:
			(race.get_node(^"Cars/Car") as Car).stats = FIXED_STATS
		await _add_race(race)
		await _finish(30)
		assert_true(_screen().visible)
		_assert_nothing_saved("second car: %s" % has_second_car)
		_remove_race()


func test_a_failed_save_keeps_the_result_on_screen() -> void:
	# A folder in the way of the new file.
	DirAccess.make_dir_absolute(_temp_dir.get_current_dir().path_join("best_times.new.json"))
	await _add_race()
	await _finish(30)
	assert_true(_screen().visible)
	assert_eq(_best_line(), "Could not save your best time")
	var times: GridContainer = _screen().get_node(^"Center/Panel/Rows/Times")
	assert_true(times.visible)
	assert_eq((times.get_child(-2) as Label).text, "0:00.500")


# Whole races in Godot processes of their own, as if the game was closed in between.
func test_the_best_time_survives_a_relaunch() -> void:
	var first := _relaunch(["flat_out"])
	assert_eq(first[1], "Your first best time!")
	var better := _relaunch([])
	assert_eq(better[1], "New best time! Before: %s" % first[0])
	assert_eq(_relaunch(["flat_out"]), [first[0], "Best time: %s" % better[0]] as Array[String])
	assert_eq(_relaunch([]), [better[0], "Best time: %s" % better[0]] as Array[String], "a tie")
	assert_eq(TimeFormat.format_time(BestTimes.get_best(&"test_oval")), better[0])


## Returns the total time and the line about the best time.
func _relaunch(arguments: Array[String]) -> Array[String]:
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60",
			"--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://tests/relaunch_tool.gd", "--"] + arguments, output, true)
	for line: String in (output[0] as String).split("\n"):
		if line.begins_with("RESULT: "):
			var result: Array[String] = []
			result.assign(line.trim_prefix("RESULT: ").strip_edges().split(" | "))
			return result
	fail_test("no result in the output: %s" % output[0])
	return ["", ""]


func _assert_nothing_saved(label: String) -> void:
	assert_null(_race.best_time_attempt, label)
	assert_eq(_race.state, Race.State.RESULTS, label)
	assert_false((_screen().get_node(^"Center/Panel/Rows/BestTime") as Label).visible, label)
	assert_eq(DirAccess.get_files_at(_temp_dir.get_current_dir()).size(), 0, label)


## Lets every car finish in this tick of the race.
func _finish(ticks: int) -> void:
	await _run_ticks(ticks)
	for lap: int in Race.LAP_COUNT:
		for car: Car in _race.get_node(^"Cars").get_children():
			_report_lap(car)
	await _run_ticks(1)


func _report_lap(car: Car) -> void:
	for gate: Gate in _race.get_node(^"Track/Gates").get_children():
		gate.crossed.emit(car, 0.0)


## Adds the race the way the game does, as the current scene, which a restart needs.
func _add_race(race: Race = RACE_SCENE.instantiate()) -> void:
	await get_tree().physics_frame
	_race = race
	_race.countdown_seconds = 0.0
	get_tree().root.add_child(_race)
	get_tree().current_scene = _race


func _remove_race() -> void:
	get_tree().root.remove_child(_race)
	_race.free()


func _screen() -> CanvasLayer:
	return _race.get_node(^"ResultsScreen")


func _best_line() -> String:
	var label: Label = _screen().get_node(^"Center/Panel/Rows/BestTime")
	return label.text if label.visible else ""


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _use_new_dir() -> void:
	_temp_dir = DirAccess.create_temp("bora-test")
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())


func _write(text: String) -> void:
	var path := _temp_dir.get_current_dir().path_join(FILE)
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


func _text(file := FILE) -> String:
	var path := _temp_dir.get_current_dir().path_join(file)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
