extends GutTest
## Plays the game from launch to a second race the way a player does: once it is
## open, everything happens through the keyboard. Other tests cover each part.

## Longer than the countdown and three laps. A stuck car stops the drive here.
const TICK_LIMIT := 3000
const LapTest := preload("res://tests/test_laps.gd")

var _temp_dir: DirAccess
var _chosen_dir: String
var _race: Race
var _held: Array[Key] = []


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = DirAccess.create_temp("bora-test")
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
	get_tree().change_scene_to_file(
			ProjectSettings.get_setting("application/run/main_scene") as String)
	await _run_ticks(3)
	assert_is(get_tree().current_scene, StartScreen)
	# One press is all it takes to reach the time trial.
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


## Drives from the countdown until the results open and returns the total time they
## show.
##
## The autopilot only decides. Its commands become key presses, and the player's own
## driver writes what it reads from the keys over them before the car moves.
func _race_to_the_results(brakes_for_hairpin: bool) -> String:
	var states: Array[Race.State] = []
	_race.state_changed.connect(func(state: Race.State) -> void: states.append(state))
	var results: Array[CarResult] = []
	_race.results_ready.connect(func(delivered: Array[CarResult]) -> void:
		results.append_array(delivered))
	var car: Car = _race.get_node(^"Cars/Car")
	assert_is(car.driver, HumanDriver)
	var pilot: LapTest.Autopilot = autofree(LapTest.Autopilot.new())
	pilot.line = (_race.get_node(^"Track/RacingLine") as Path2D).curve
	pilot.brakes_for_hairpin = brakes_for_hairpin

	for tick: int in TICK_LIMIT:
		await get_tree().physics_frame
		if _screen().visible:
			break
		pilot.drive(car)
		var keys: Array[Key] = [KEY_S if car.brake > 0.0 else KEY_W]
		if absf(car.steer) > 0.2:
			keys.append(KEY_D if car.steer > 0.0 else KEY_A)
		_hold(keys)
	_hold([])

	assert_true(_screen().visible, "results are open")
	assert_eq(states, [Race.State.RUNNING, Race.State.RESULTS] as Array[Race.State])
	assert_eq(results.size(), 1)
	if results.size() != 1:
		return ""
	assert_eq(results[0].lap_times.size(), 3)
	var total: Label = _screen().get_node(^"Center/Panel/Rows/Times").get_child(-2)
	assert_eq(total.text, TimeFormat.format_time(results[0].total_time))
	return total.text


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
