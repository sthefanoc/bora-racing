extends GutTest
## Plays each mode from launch to a second race the way players do: once the game is
## open, everything happens through the keyboard. Other tests cover each part.

## How long a car that has to lose stands still at the start, in seconds.
const HANDICAP := 3.0
## Longer than the countdown, the handicap and three laps. A stuck car stops the drive here.
const TICK_LIMIT := 3000
const LapTest := preload("res://tests/test_laps.gd")
const TempFolder := preload("res://tests/temp_folder.gd")
## The keys of each player: accelerate, brake, left and right.
const PLAYER_KEYS: Array[Array] = [
	[KEY_W, KEY_S, KEY_A, KEY_D],
	[KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT],
]

var _temp_dir: DirAccess
var _chosen_dir: String
var _race: Race
var _held: Array[Key] = []


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())


# These are global, so they would leak into the next test.
func after_each() -> void:
	_hold([])
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	# Freed here and not by GUT, because Race again replaces the race.
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


func test_two_races_from_launch_with_only_the_keyboard() -> void:
	await _launch()
	for i: int in 2:
		_hold([KEY_DOWN])
		_hold([])
	_hold([KEY_ENTER])
	_hold([])
	await _expect_new_race()
	assert_eq(BestTimes.get_best(&"test_oval"), 0.0, "nothing saved yet")

	# Holding W through the hairpin is slower, so the second race is a new best.
	var first := await _race_to_the_results(false)
	assert_eq(_best_line(), "Your first best time!")
	assert_eq(_saved_time(), first)

	# The screen ignores presses for the first half second.
	await _run_ticks(32)
	_hold([KEY_ENTER])
	_hold([])
	await _expect_new_race()

	var second := await _race_to_the_results(true)
	assert_eq(_best_line(), "New best time! Before: %s" % first)
	assert_eq(_saved_time(), second)


# Whoever stands still at the start loses, however well the computer drives.
func test_winning_and_losing_against_the_computer_with_only_the_keyboard() -> void:
	await _launch()
	_hold([KEY_DOWN])
	_hold([])
	_hold([KEY_ENTER])
	_hold([])
	await _expect_new_race()

	for wins: bool in [true, false]:
		assert_eq(_race.scene_file_path, StartScreen.RACE_PATH)
		var cars := _race.get_cars()
		var results := await _drive_to_the_results([true], cars[1 if wins else 0])
		var names := results.map(func(result: CarResult) -> String:
			return Player.get_name_of(result.car))
		assert_eq(names, ["Player 1"] if wins else ["Computer", "Player 1"])
		var rows := _screen().get_node(^"Center/Panel/Rows")
		assert_eq((rows.get_node(^"Title") as Label).text,
				"Player 1 wins!" if wins else "Computer wins!")
		var cells := rows.get_node(^"Times").get_children()
		assert_eq((cells[11] as Label).text, "Computer" if wins else "Player 1")
		assert_eq((cells[13] as Label).text, "Still racing" if wins
				else TimeFormat.format_time(results[1].total_time))
		await _run_ticks(32)
		if wins:
			# One press is all it takes, with a driving key still down.
			_hold([KEY_W, KEY_ENTER])
			_hold([KEY_W])
			await _expect_new_race()

	_hold([])
	_hold([KEY_DOWN])
	_hold([])
	_hold([KEY_ENTER])
	_hold([])
	await _run_ticks(3)
	assert_is(get_tree().current_scene, StartScreen)
	assert_eq(_temp_dir.get_files().size(), 0, "the race saves nothing")


func test_two_versus_races_from_launch_with_only_the_keyboard() -> void:
	await _launch()
	for key: Key in [KEY_DOWN, KEY_DOWN, KEY_RIGHT]:
		_hold([key])
		_hold([])
	_hold([KEY_ENTER])
	_hold([])
	await _expect_new_race()

	# Whoever slows down for the hairpin is faster.
	for winner: int in [2, 1]:
		assert_eq(_race.scene_file_path, StartScreen.VERSUS_PATH)
		var results := await _drive_to_the_results([winner == 1, winner == 2])
		assert_eq(results.map(func(result: CarResult) -> int:
			return Player.of(result.car).number), [winner, 3 - winner])
		var rows := _screen().get_node(^"Center/Panel/Rows")
		assert_eq((rows.get_node(^"Title") as Label).text, "Player %d wins!" % winner)
		var cells := rows.get_node(^"Times").get_children()
		for i: int in results.size():
			assert_eq((cells[5 * i + 8] as Label).text,
					TimeFormat.format_time(results[i].total_time))
		await _run_ticks(32)
		if winner == 2:
			# One press is all it takes, with the driving keys of both still down.
			_hold([KEY_W, KEY_UP, KEY_ENTER])
			_hold([KEY_W, KEY_UP])
			await _expect_new_race()

	_hold([])
	_hold([KEY_DOWN])
	_hold([])
	_hold([KEY_ENTER])
	_hold([])
	await _run_ticks(3)
	assert_is(get_tree().current_scene, StartScreen)
	assert_eq(_temp_dir.get_files().size(), 0, "versus saves nothing")


func _launch() -> void:
	get_tree().change_scene_to_file(
			ProjectSettings.get_setting("application/run/main_scene") as String)
	await _run_ticks(3)
	assert_is(get_tree().current_scene, StartScreen)


## Drives the time trial until the results open and returns the total time they show.
func _race_to_the_results(brakes_for_hairpin: bool) -> String:
	var results := await _drive_to_the_results([brakes_for_hairpin])
	_hold([])
	assert_eq(results.size(), 1)
	if results.size() != 1:
		return ""
	var total: Label = _screen().get_node(^"Center/Panel/Rows/Times").get_child(-2)
	assert_eq(total.text, TimeFormat.format_time(results[0].total_time))
	return total.text


## Drives the players' cars from the countdown until the results open and returns them.
## The last keys stay down. [param brakes_for_hairpin] has one entry per player. The car
## [param late] stands still for the first [constant HANDICAP] seconds.
##
## The autopilots only decide. Their commands become key presses, and each player's own
## driver writes what it reads from the keys over them before the car moves.
func _drive_to_the_results(brakes_for_hairpin: Array[bool], late: Car = null) -> Array[CarResult]:
	var states: Array[Race.State] = []
	_race.state_changed.connect(func(state: Race.State) -> void: states.append(state))
	var results: Array[CarResult] = []
	_race.results_ready.connect(func(delivered: Array[CarResult]) -> void:
		results.append_array(delivered))
	var cars := _race.get_cars()
	cars.assign(cars.filter(func(car: Car) -> bool: return car.driver is HumanDriver))
	assert_eq(cars.size(), brakes_for_hairpin.size())
	var late_driver := late.driver if late != null else null
	var pilots: Array[LapTest.Autopilot] = []
	for i: int in cars.size():
		var pilot: LapTest.Autopilot = autofree(LapTest.Autopilot.new())
		pilot.line = (_race.get_node(^"Track/RacingLine") as Path2D).curve
		pilot.brakes_for_hairpin = brakes_for_hairpin[i]
		pilots.append(pilot)

	for tick: int in TICK_LIMIT:
		await get_tree().physics_frame
		if _screen().visible:
			break
		if late != null:
			late.driver = late_driver if _race.race_time > HANDICAP else null
			late.throttle = 0.0
		var keys: Array[Key] = []
		for i: int in cars.size():
			if cars[i].driver == null:
				continue
			pilots[i].drive(cars[i])
			keys.append(PLAYER_KEYS[i][1 if cars[i].brake > 0.0 else 0])
			if absf(cars[i].steer) > 0.2:
				keys.append(PLAYER_KEYS[i][3 if cars[i].steer > 0.0 else 2])
		_hold(keys)

	assert_true(_screen().visible, "results are open")
	assert_eq(states, [Race.State.RUNNING, Race.State.RESULTS] as Array[Race.State])
	for result: CarResult in results:
		assert_eq(result.lap_times.size(), 3)
	return results


func _expect_new_race() -> void:
	var old_race := _race
	for frame: int in 5:
		await get_tree().physics_frame
		var scene := get_tree().current_scene as Race
		if scene != null and scene != old_race:
			_race = scene
			assert_eq(_race.state, Race.State.COUNTDOWN)
			assert_false(_screen().visible)
			return
	fail_test("no new race")


func _screen() -> CanvasLayer:
	return _race.get_node(^"ResultsScreen")


func _best_line() -> String:
	return (_screen().get_node(^"Center/Panel/Rows/BestTime") as Label).text


func _saved_time() -> String:
	return TimeFormat.format_time(BestTimes.get_best(&"test_oval"))


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## Presses and releases keys until exactly [param keys] are down.
func _hold(keys: Array[Key]) -> void:
	for key: Key in _held:
		if key not in keys:
			_send_key(key, false)
	for key: Key in keys:
		if key not in _held:
			_send_key(key, true)
	_held = keys


# Real key events carry both codes: ours are bound by position, Godot's own ui_
# actions by label.
func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
