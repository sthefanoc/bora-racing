extends GutTest
## Checks what the results screen shows, that nobody leaves it by accident, and that
## it works with only the keyboard and with the mouse.

const RACE_SCENE := preload("res://race/race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const LapTest := preload("res://tests/test_laps.gd")
const TICK := 1.0 / 60.0
## Plenty for three laps of 8 to 9 seconds. A stuck car stops the drive here.
const TIME_LIMIT := 40.0
## The guard is over after this many ticks, and not yet two before its end.
const GUARD_TICKS := 32
const ACCEPT_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
## Player 2 drives with the arrow keys.
const FOCUS_KEYS: Array[Key] = [KEY_UP, KEY_DOWN, KEY_TAB]

var _race: Race
var _car: Car
var _held: Array[Key] = []


# GUT's own window lies on top of everything and would catch the clicks.
func before_all() -> void:
	(gut.get_parent() as CanvasLayer).hide()


func after_all() -> void:
	(gut.get_parent() as CanvasLayer).show()


# These are global, so they would leak into the next test.
func after_each() -> void:
	for key: Key in _held.duplicate():
		_release(key)
	get_tree().paused = false
	# Freed here and not by GUT, because a restart replaces the race.
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


func test_opens_once_when_the_race_ends() -> void:
	await _add_race()
	var opened: Array[bool] = []
	_screen().visibility_changed.connect(func() -> void: opened.append(_screen().visible))
	for lap: int in 3:
		await _run_ticks(60)
		assert_false(_screen().visible, "after %d laps" % lap)
		assert_eq(_focused(), "")
		_report_lap()
	await _run_ticks(1)
	assert_true(_screen().visible)
	assert_eq(_focused(), "RaceAgain")
	assert_eq(_rows(), [
		["Lap 1", "0:01.000", "best lap"],
		["Lap 2", "0:01.000", "best lap"],
		["Lap 3", "0:01.000", "best lap"],
		["Total", "0:03.000", ""],
	])
	await _run_ticks(120)
	assert_eq(opened, [true] as Array[bool])


func test_each_time_is_rounded_on_its_own() -> void:
	await _add_race()
	_show([_make_result(_car, 1, [8.7024, 7.8764, 7.8772])])
	assert_eq(_rows(), [
		["Lap 1", "0:08.702", ""],
		["Lap 2", "0:07.876", "best lap"],
		["Lap 3", "0:07.877", ""],
		# One more than the laps above add up to.
		["Total", "0:24.456", ""],
	])


func test_laps_that_look_the_same_are_marked_alike() -> void:
	await _add_race()
	_show([_make_result(_car, 1, [8.7, 7.8764, 7.8761])])
	assert_eq(_rows().map(func(row: Array) -> String: return row[2]),
			["", "best lap", "best lap", ""])


func test_several_cars_are_listed_winner_first() -> void:
	await _add_race()
	var results: Array[CarResult] = []
	for i: int in 3:
		var car: Car = autofree(CAR_SCENE.instantiate())
		car.name = "Car%d" % (i + 1)
		results.append(_make_result(car, [1, 1, 3][i] as int, [8.0 + i, 7.0, 9.0]))
	_show(results)
	assert_eq(_rows(), [
		["", "1. Car1", "", "1. Car2", "", "3. Car3", ""],
		["Lap 1", "0:08.000", "", "0:09.000", "", "0:10.000", ""],
		["Lap 2", "0:07.000", "best lap", "0:07.000", "best lap", "0:07.000", "best lap"],
		["Lap 3", "0:09.000", "", "0:09.000", "", "0:09.000", ""],
		["Total", "0:24.000", "", "0:25.000", "", "0:26.000", ""],
	])


func test_a_race_without_finishers_still_offers_the_buttons() -> void:
	await _add_race()
	await _run_ticks(10)
	_race.end_race()
	assert_true(_screen().visible)
	assert_false(_times().visible)
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	await _expect_new_race()


func test_keys_held_across_the_finish_press_nothing() -> void:
	for key: Key in ACCEPT_KEYS + FOCUS_KEYS + [KEY_W] as Array[Key]:
		await _add_race()
		_press(key)
		await _finish()
		for tick: int in GUARD_TICKS + 30:
			_send_key(key, true, true)
			await _run_ticks(1)
		_release(key)
		_assert_still_open(OS.get_keycode_string(key))
		_remove_race()


func test_presses_right_after_the_finish_do_nothing() -> void:
	await _add_race()
	await _finish()
	for tick: int in GUARD_TICKS - 4:
		for key: Key in ACCEPT_KEYS + FOCUS_KEYS:
			_tap(key)
			# Here, because two keys could move the focus away and back.
			_assert_still_open("%s, tick %d" % [OS.get_keycode_string(key), tick])
		_send_key(KEY_TAB, true, false, true)
		_send_key(KEY_TAB, false, false, true)
		_click(_button("RaceAgain").get_global_rect().get_center())
		_assert_still_open("tick %d" % tick)
		await _run_ticks(1)
	# Pressed just in time to be ignored, and released when buttons work again.
	_press(KEY_ENTER)
	_send_mouse_button(_button("RaceAgain").get_global_rect().get_center(), true)
	await _run_ticks(10)
	_release(KEY_ENTER)
	_send_mouse_button(_button("RaceAgain").get_global_rect().get_center(), false)
	_assert_still_open("late release")
	# The same click works now, so it was the guard that stopped the others.
	_click(_button("RaceAgain").get_global_rect().get_center())
	await _expect_new_race()


func test_enter_and_space_race_again() -> void:
	for key: Key in ACCEPT_KEYS:
		await _add_race()
		await _finish()
		await _run_ticks(GUARD_TICKS)
		_tap(key)
		await _expect_new_race()
		_remove_race()


func test_clicking_race_again() -> void:
	await _add_race()
	await _finish()
	await _run_ticks(GUARD_TICKS)
	_click(_button("RaceAgain").get_global_rect().get_center())
	await _expect_new_race()


func test_clicking_beside_the_buttons_changes_nothing() -> void:
	await _add_race()
	await _finish()
	await _run_ticks(GUARD_TICKS)
	# Behind the screen, so it gets only what nothing else takes.
	var ground := Control.new()
	ground.size = _race.get_viewport_rect().size
	_race.add_child(ground)
	var beside := _record_presses(ground)
	_click(Vector2(100, 100))
	assert_eq(beside, [Vector2(100, 100)] as Array[Vector2], "the click arrived")
	var on_panel := _record_presses(_screen().get_node(^"Center/Panel") as Control)
	var times := _times().get_global_rect().get_center()
	_click(times)
	assert_eq(on_panel, [times] as Array[Vector2], "the click arrived")
	_assert_still_open("click")


func test_arrows_and_tab_move_between_the_buttons_and_driving_keys_do_not() -> void:
	await _add_race()
	await _finish()
	await _run_ticks(GUARD_TICKS)
	for key: Key in FOCUS_KEYS:
		for expected: String in ["Quit", "RaceAgain"]:
			_tap(key)
			assert_eq(_focused(), expected, OS.get_keycode_string(key))
	for key: Key in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		_tap(key)
		_assert_still_open(OS.get_keycode_string(key))


func test_focus_comes_back_after_a_pause() -> void:
	await _add_race()
	await _finish()
	await _run_ticks(GUARD_TICKS)
	for key: Key in [KEY_ESCAPE, KEY_ENTER]:
		_tap(KEY_ESCAPE)
		assert_true(get_tree().paused)
		assert_eq(_focused(), "Resume")
		await _run_ticks(3)
		_tap(key)
		assert_false(get_tree().paused)
		_assert_still_open("resumed with %s" % OS.get_keycode_string(key))
	_tap(KEY_ENTER)
	await _expect_new_race()


func test_a_pause_does_not_use_up_the_guard() -> void:
	await _add_race()
	await _finish()
	_tap(KEY_ESCAPE)
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_false(get_tree().paused, "the guard is not for the pause panel")
	_tap(KEY_ENTER)
	_assert_still_open("guarded after the pause")


func test_pausing_before_the_finish_gives_the_results_no_focus() -> void:
	await _add_race()
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	assert_eq(_focused(), "")
	assert_false(_screen().visible)


func test_clicks_do_not_go_through_the_pause_panel() -> void:
	await _add_race()
	await _finish()
	await _run_ticks(GUARD_TICKS)
	var pause_panel: Control = _race.get_node(^"PausePanel/Center/Panel")
	_tap(KEY_ESCAPE)
	await _run_ticks(2)
	var caught := _record_presses(_race.get_node(^"PausePanel/Dim") as Control)
	for button: String in ["RaceAgain", "Quit"]:
		var pressed: Array[bool] = []
		if button == "Quit":
			# A press would end the test run.
			_button(button).pressed.disconnect(get_tree().quit)
		_button(button).pressed.connect(func() -> void: pressed.append(true))
		var place := _button(button).get_global_rect().get_center()
		assert_false(pause_panel.get_global_rect().has_point(place), "beside the pause panel")
		_click(place)
		assert_eq(pressed, [] as Array[bool], button)
		assert_eq(caught.pop_back(), place, "the pause panel caught the click")
		assert_eq(_focused(), "Resume")
	assert_true(get_tree().paused)
	assert_eq(get_tree().current_scene, _race)


func test_restarting_twice_at_once_gives_one_new_race() -> void:
	await _add_race()
	await _finish()
	# An error from the second call would fail this test.
	RaceRestart.restart(get_tree())
	RaceRestart.restart(get_tree())
	await _expect_new_race()


# The old race still delivers its results at the end of that tick, outside the tree.
func test_restarting_in_the_tick_of_the_finish_opens_nothing() -> void:
	await _add_race()
	await _run_ticks(1)
	var opened: Array[bool] = []
	_screen().visibility_changed.connect(func() -> void: opened.append(true))
	var delivered: Array[bool] = []
	_race.results_ready.connect(func(_results: Array[CarResult]) -> void: delivered.append(true))
	_race.lap_completed.connect(func(_who: Car, laps: int, _time: float) -> void:
		if laps == Race.LAP_COUNT:
			RaceRestart.restart(get_tree()))
	for lap: int in Race.LAP_COUNT:
		_report_lap()
	await _expect_new_race()
	assert_eq(delivered, [true] as Array[bool])
	assert_eq(opened, [] as Array[bool])


# Pressing it would end the test run.
func test_quit_closes_the_game() -> void:
	await _add_race()
	assert_true(_button("Quit").pressed.is_connected(get_tree().quit))


# The whole loop with the real car, and the layout once it has stopped.
func test_after_a_driven_race_the_car_stays_in_view() -> void:
	await _add_race()
	var pilot: LapTest.Autopilot = add_child_autofree(LapTest.Autopilot.new())
	pilot.line = (_race.get_node(^"Track/RacingLine") as Path2D).curve
	pilot.brakes_for_hairpin = true
	_car.driver = pilot
	var results: Array[CarResult] = []
	_race.results_ready.connect(func(delivered: Array[CarResult]) -> void:
		results.assign(delivered))
	for tick: int in roundi(TIME_LIMIT * Engine.physics_ticks_per_second):
		await _run_ticks(1)
		if not results.is_empty():
			break
	assert_eq(results.size(), 1, "finished")
	if results.is_empty():
		return
	await _run_ticks(120)
	assert_eq(_car.speed, 0.0)
	assert_eq(_rows()[3][1], TimeFormat.format_time(results[0].total_time))
	assert_eq(_rows()[3][1], (_race.get_node(^"HUD/RaceTime") as Label).text, "same as the HUD")

	var panel := (_screen().get_node(^"Center/Panel") as Control).get_global_rect()
	assert_true(_race.get_viewport_rect().encloses(panel), "on screen: %s" % panel)
	assert_false(panel.grow(20.0).has_point(_car.global_position), "car at %s" % _car.position)
	# Labels must not stick out from behind it.
	for path: NodePath in [^"RaceTime", ^"Player1/Lap", ^"Player1/LastLap"]:
		var label: Label = _race.get_node(^"HUD").get_node(path)
		assert_true(panel.encloses(label.get_global_rect()), "covers %s" % path)


## Lets the only car finish. The screen has just opened when this returns.
func _finish() -> void:
	# Laps count from the first tick of the race.
	await _run_ticks(1)
	for lap: int in Race.LAP_COUNT:
		_report_lap()
	await _run_ticks(1)
	_assert_still_open("just finished")


func _report_lap() -> void:
	for gate: Gate in _race.get_node(^"Track/Gates").get_children():
		gate.crossed.emit(_car, 0.0)


func _show(results: Array[CarResult]) -> void:
	_race.results_ready.emit(results)


func _make_result(car: Car, position: int, lap_times: Array[float]) -> CarResult:
	var result := CarResult.new(car)
	result.position = position
	for time: float in lap_times:
		result.add_lap(result.total_time + time)
	return result


func _assert_still_open(when: String) -> void:
	assert_eq(get_tree().current_scene, _race, "no restart: %s" % when)
	assert_true(_race.is_inside_tree() and _screen().visible, "open: %s" % when)
	assert_eq(_focused(), "RaceAgain", when)


func _expect_new_race() -> void:
	var old_race := _race
	for frame: int in 5:
		await get_tree().physics_frame
		var scene := get_tree().current_scene as Race
		if scene != null and scene != old_race:
			_use_race(scene)
			assert_eq(_race.state, Race.State.COUNTDOWN)
			assert_between(_race.countdown_left, 3.0 - 2 * TICK, 3.0, "the whole countdown")
			assert_eq(_race.get_laps(_car), 0)
			assert_false(_screen().visible)
			assert_eq(_focused(), "")
			return
	fail_test("no new race")


## Adds the race the way the game does, as the current scene, which a restart
## needs. Its first tick comes right after this.
func _add_race() -> void:
	await get_tree().physics_frame
	var race: Race = RACE_SCENE.instantiate()
	race.countdown_seconds = 0.0
	get_tree().root.add_child(race)
	get_tree().current_scene = race
	_use_race(race)


func _remove_race() -> void:
	get_tree().root.remove_child(_race)
	_race.free()


func _use_race(race: Race) -> void:
	_race = race
	_car = race.get_node(^"Cars/Car")


func _screen() -> CanvasLayer:
	return _race.get_node(^"ResultsScreen")


func _times() -> GridContainer:
	return _screen().get_node(^"Center/Panel/Rows/Times")


func _button(button: String) -> Button:
	return _screen().get_node(^"Center/Panel/Rows").get_node(button)


## Returns the texts of the table, one array per row.
func _rows() -> Array[Array]:
	var rows: Array[Array] = []
	for cell: Label in _times().get_children():
		if cell.get_index() % _times().columns == 0:
			rows.append([])
		rows[-1].append(cell.text)
	return rows


## Returns the name of the button with the keyboard focus, or "".
func _focused() -> String:
	var control := get_tree().root.gui_get_focus_owner()
	return String(control.name) if control != null else ""


# Lets exactly this many physics ticks pass, in simulated time.
func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _tap(key: Key) -> void:
	_press(key)
	_release(key)


func _press(key: Key) -> void:
	_held.append(key)
	_send_key(key, true)


func _release(key: Key) -> void:
	_held.erase(key)
	_send_key(key, false)


# Real key events carry both codes: ours are bound by position, Godot's own ui_
# actions by label.
func _send_key(key: Key, pressed: bool, echo := false, shift := false) -> void:
	var event := InputEventKey.new()
	event.shift_pressed = shift
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click(place: Vector2) -> void:
	_send_mouse_button(place, true)
	_send_mouse_button(place, false)


# In the game's own coordinates, because the window has another size without a screen.
func _send_mouse_button(place: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = place
	event.global_position = place
	event.pressed = pressed
	get_tree().root.push_input(event, true)


## Returns a list that gets the place of every mouse press [param control] receives.
## It proves that a click which should change nothing did arrive.
func _record_presses(control: Control) -> Array[Vector2]:
	var places: Array[Vector2] = []
	control.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed:
			places.append(control.get_global_transform_with_canvas() * click.position))
	return places
