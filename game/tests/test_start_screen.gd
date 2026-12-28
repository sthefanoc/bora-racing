extends GutTest
## Checks every way between the start screen and the modes with only the
## keyboard, and that nothing is left over after going back and forth.

const TempFolder := preload("res://tests/temp_folder.gd")
const RACE := StartScreen.RACE_PATH
const TIME_TRIAL := StartScreen.TIME_TRIAL_PATH
const VERSUS := StartScreen.VERSUS_PATH
const MODES: Array[String] = [RACE, TIME_TRIAL, VERSUS]
const MODE_BUTTONS: Array[String] = ["Race", "TimeTrial", "Versus"]
## All buttons in the order of Tab. Career has a row of its own, the others are in pairs.
const BUTTONS: Array[String] = [
	"Career", "Race", "Level", "TimeTrial", "Versus", "Controls", "Quit",
]
const ACCEPT_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
const TICK := 1.0 / 60.0
## The results screen ignores new presses for this many ticks after opening.
const GUARD_TICKS := 32

var _temp_dir: DirAccess
var _chosen_dir: String
var _race: Race
var _held: Array[Key] = []


# GUT's own window lies on top of everything and would catch the clicks.
func before_all() -> void:
	(gut.get_parent() as CanvasLayer).hide()


func after_all() -> void:
	(gut.get_parent() as CanvasLayer).show()


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())
	get_tree().change_scene_to_file(StartScreen.PATH)
	await _expect_start_screen()


# These are global, so they would leak into the next test.
func after_each() -> void:
	for key: Key in _held.duplicate():
		_release(key)
	get_tree().paused = false
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	DifficultySettings.load_saved()
	# Freed here and not by GUT, because the scenes replace each other.
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


func test_two_key_presses_start_a_race_against_the_computer() -> void:
	for key: Key in ACCEPT_KEYS:
		_tap(KEY_DOWN)
		_press(key)
		await _run_ticks(3)
		assert_is(get_tree().current_scene, StartScreen, "waits until the key is up again")
		_release(key)
		await _expect_race(RACE)
		StartScreen.open(get_tree())
		await _expect_start_screen()


func test_tab_goes_through_all_buttons_row_by_row() -> void:
	for expected: String in BUTTONS.slice(1) + BUTTONS.slice(0, 1):
		_tap(KEY_TAB)
		assert_eq(_focused(), expected)


# Left and right stay in the row, up and down in the column, around its ends.
func test_arrows_move_in_a_grid() -> void:
	for i: int in BUTTONS.size():
		var left := i - 1 + i % 2
		var targets: Dictionary[Key, int] = {
			KEY_LEFT: left,
			KEY_RIGHT: left + 1,
			KEY_UP: maxi(i - 2, 0),
			KEY_DOWN: i + 2 if i < 5 else 0,
		}
		if i == 0:
			targets = {KEY_LEFT: 0, KEY_RIGHT: 0, KEY_UP: 5, KEY_DOWN: 1}
		for key: Key in targets:
			_start_button(BUTTONS[i]).grab_focus()
			_tap(key)
			assert_eq(_focused(), BUTTONS[targets[key]],
					"%s from %s" % [OS.get_keycode_string(key), BUTTONS[i]])


func test_other_keys_do_nothing_here() -> void:
	for key: Key in [KEY_LEFT, KEY_W, KEY_A, KEY_S, KEY_D, KEY_R, KEY_F3, KEY_ESCAPE]:
		_tap(key)
		await _run_ticks(2)
		assert_is(get_tree().current_scene, StartScreen, OS.get_keycode_string(key))
		assert_eq(_focused(), "Career", OS.get_keycode_string(key))
		assert_false(get_tree().paused, OS.get_keycode_string(key))


# With the keyboard from the choice to the race and its results, and back.
func test_choosing_a_level_for_the_race() -> void:
	assert_eq(_start_button("Level").text, "Level: Normal")
	_tap(KEY_DOWN)
	_tap(KEY_RIGHT)
	for expected: String in ["Hard", "Easy", "Normal", "Hard"]:
		var place := _start_button("Level").get_global_rect()
		_tap(KEY_ENTER)
		assert_eq(_start_button("Level").text, "Level: %s" % expected)
		assert_eq(_focused(), "Level", "stays, to go on")
		await get_tree().process_frame
		assert_eq(_start_button("Level").get_global_rect(), place, "the menu does not jump")
	_tap(KEY_LEFT)
	_tap(KEY_ENTER)
	await _expect_race(RACE)
	assert_eq((_race.get_node(^"ComputerSkill") as ComputerSkill).level.title, "Hard")
	await _run_until_running()
	await _finish()
	assert_eq((_race.get_node(^"ResultsScreen/Center/Panel/Rows/Level") as Label).text,
			"Level: Hard")
	await _leave_from_results()
	# As after a relaunch.
	DifficultySettings.load_saved()
	StartScreen.open(get_tree())
	await _expect_start_screen()
	assert_eq(_start_button("Level").text, "Level: Hard")
	_click(_start_button("Level").get_global_rect().get_center())
	assert_eq(_start_button("Level").text, "Level: Easy")


# Pressing it would end the test run.
func test_quit_closes_the_game() -> void:
	assert_true(_start_button("Quit").pressed.is_connected(get_tree().quit))


func test_shows_the_keys_of_both_players_in_their_colors() -> void:
	var keys := get_tree().current_scene.get_node(^"Center/Panel/Rows/Keys")
	var texts: Array[String] = []
	for label: Label in keys.get_children():
		texts.append(label.text)
	assert_eq(texts, ["Player 1", "W A S D", "Player 2", "Arrow keys", "Pause", "Esc"]
			as Array[String])
	for i: int in 2:
		var player: Player = load("res://race/player_%d.tres" % (i + 1))
		assert_eq((keys.get_child(2 * i) as Label).modulate, player.color)


func test_menu_in_the_pause_panel_from_every_state() -> void:
	for mode: String in MODES:
		for state: Race.State in [Race.State.COUNTDOWN, Race.State.RUNNING, Race.State.RESULTS]:
			await _start(mode)
			if state != Race.State.COUNTDOWN:
				await _run_until_running()
			if state == Race.State.RESULTS:
				await _finish()
			assert_eq(_race.state, state)
			await _leave_from_pause()


# Start, pause, restart, finish, race again, finish and leave.
func test_a_whole_visit_to_each_mode() -> void:
	var best := 0.0
	for mode: String in MODES:
		await _start(mode)
		await _run_until_running()
		_tap(KEY_ESCAPE)
		_tap(KEY_DOWN)
		assert_eq(_focused(), "Restart")
		_tap(KEY_ENTER)
		await _expect_race(mode)

		await _run_until_running()
		await _finish()
		await _run_ticks(GUARD_TICKS)
		assert_eq(_focused(), "RaceAgain")
		_tap(KEY_ENTER)
		await _expect_race(mode)

		await _run_until_running()
		await _finish()
		await _leave_from_results()
		if mode == TIME_TRIAL:
			best = BestTimes.get_best(&"test_oval")
			assert_gt(best, 0.0, "the time trial saves")
		assert_eq(BestTimes.get_best(&"test_oval"), best, "other modes change nothing")


func test_other_modes_from_the_start_screen_save_nothing() -> void:
	for mode: String in [RACE, VERSUS]:
		await _start(mode)
		await _run_until_running()
		await _finish()
		assert_null(_race.best_time_attempt)
		await _leave_from_results()
	assert_eq(_temp_dir.get_files().size(), 0, "no save file")


func test_going_back_and_forth_leaves_nothing_behind() -> void:
	var counts: Array[int] = []
	for round: int in 6:
		for mode: String in MODES:
			await _start(mode)
			await _run_until_running()
			if round % 2 == 0:
				await _leave_from_pause()
			else:
				await _finish()
				await _leave_from_results()
		counts.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	# The first rounds may still fill caches.
	assert_eq(counts[-1], counts[1], "nodes after each round: %s" % [counts])


# Repeats of a held key must not move the focus or press a button.
func test_keys_held_from_the_race_do_nothing_on_the_start_screen() -> void:
	for key: Key in ACCEPT_KEYS + [KEY_UP, KEY_DOWN, KEY_TAB, KEY_W, KEY_R, KEY_ESCAPE] as Array[Key]:
		var text := OS.get_keycode_string(key)
		await _start(TIME_TRIAL)
		await _run_ticks(2)
		_press(key)
		# Without the keyboard, because the button would need the key that is down.
		StartScreen.open(get_tree())
		await _expect_start_screen()
		for i: int in 5:
			_send_key(key, true, true)
			await _run_ticks(1)
			assert_eq(_focused(), "Career", "%s still held" % text)
		_release(key)
		await _run_ticks(3)
		assert_is(get_tree().current_scene, StartScreen, "%s let go" % text)
		assert_eq(_focused(), "Career", "%s let go" % text)


func test_menu_keys_held_from_the_start_screen_do_nothing_in_the_race() -> void:
	for key: Key in [KEY_ESCAPE, KEY_F3, KEY_SPACE, KEY_R] as Array[Key]:
		var text := OS.get_keycode_string(key)
		_tap(KEY_DOWN)
		_press(key)
		_tap(KEY_ENTER)
		await _expect_race(RACE)
		var car: Car = _race.get_node(^"Cars/Car")
		car.driver = null
		await _run_until_running()
		car.throttle = 1.0
		for i: int in 30:
			_send_key(key, true, true)
			await _run_ticks(1)
			if get_tree().paused or _is_open("PausePanel") or _is_open("DebugOverlay"):
				fail_test("%s opened something" % text)
				return
		assert_gt(car.speed, 100.0, "%s does not reset or pause" % text)
		_release(key)
		await _run_ticks(2)
		assert_false(get_tree().paused, text)
		assert_false(_is_open("PausePanel") or _is_open("DebugOverlay"), text)
		StartScreen.open(get_tree())
		await _expect_start_screen()


# Choosing versus takes the arrow keys, which then drive player 2. Someone who still
# holds one after the countdown means it, as with a key held through a restart.
func test_driving_keys_from_the_start_screen_count_only_while_they_are_down() -> void:
	for held: bool in [true, false]:
		_tap(KEY_DOWN)
		_tap(KEY_RIGHT)
		_press(KEY_DOWN)
		_tap(KEY_ENTER)
		await _expect_race(VERSUS)
		var car: Car = _race.get_node(^"Cars/Car2")
		await _run_ticks(60)
		assert_eq(car.brake, 0.0, "nothing during the countdown")
		if not held:
			_release(KEY_DOWN)
		await _run_until_running()
		assert_eq(car.brake, 1.0 if held else 0.0, "Down held: %s" % held)
		if held:
			_release(KEY_DOWN)
			await _run_ticks(1)
			assert_eq(car.brake, 0.0, "not stuck")
		StartScreen.open(get_tree())
		await _expect_start_screen()


func test_driving_keys_released_on_the_start_screen_are_not_stuck() -> void:
	await _start(VERSUS)
	await _run_until_running()
	for key: Key in [KEY_W, KEY_UP]:
		_press(key)
	await _run_ticks(10)
	await _leave_from_pause()
	for key: Key in [KEY_W, KEY_UP]:
		_release(key)
	await _start(VERSUS)
	await _run_until_running()
	await _run_ticks(10)
	for car: Car in _cars():
		assert_eq(car.throttle, 0.0, car.name)
		assert_eq(car.speed, 0.0, car.name)


func test_choosing_twice_at_once_opens_one_scene() -> void:
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	await _expect_race(RACE)
	# An error from the second call would fail this test.
	StartScreen.open(get_tree())
	StartScreen.open(get_tree())
	RaceRestart.restart(get_tree())
	await _expect_start_screen()
	assert_eq(get_tree().root.get_children().filter(func(node: Node) -> bool:
		return node is StartScreen or node is Race).size(), 1)
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), orphans,
			"no scene is left outside the tree")


func test_clicking_the_modes() -> void:
	for button: String in MODE_BUTTONS:
		_click(_start_button(button).get_global_rect().get_center())
		await _expect_race(MODES[MODE_BUTTONS.find(button)])
		StartScreen.open(get_tree())
		await _expect_start_screen()


# The second click of a double click lands on the start screen, where no button may
# be in the same place, least of all Quit.
func test_double_clicking_menu_presses_nothing_on_the_start_screen() -> void:
	for mode: String in MODES:
		for path: String in ["PausePanel/Center/Panel/Buttons/Menu",
				"ResultsScreen/Center/Panel/Rows/Menu"]:
			await _start(mode)
			await _run_until_running()
			if path.begins_with("Pause"):
				_tap(KEY_ESCAPE)
			else:
				await _finish()
				await _run_ticks(GUARD_TICKS)
			await get_tree().process_frame
			var area := (_race.get_node(path) as Button).get_global_rect()
			_click(area.get_center())
			await _expect_start_screen()
			for button: String in BUTTONS:
				assert_false(_start_button(button).get_global_rect().intersects(area),
						"%s is where %s was" % [button, path])
			_click(area.get_center())
			await _run_ticks(2)
			assert_is(get_tree().current_scene, StartScreen, path)


## Chooses [param mode] on the start screen with the keyboard.
func _start(mode: String) -> void:
	assert_eq(_focused(), "Career")
	_tap(KEY_DOWN)
	if mode != RACE:
		_tap(KEY_DOWN)
	if mode == VERSUS:
		_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	await _expect_race(mode)


func _leave_from_pause() -> void:
	_tap(KEY_ESCAPE)
	assert_true(get_tree().paused)
	_tap(KEY_UP)
	assert_eq(_focused(), "Menu")
	_tap(KEY_ENTER)
	await _expect_start_screen()


func _leave_from_results() -> void:
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_DOWN)
	assert_eq(_focused(), "Menu")
	_tap(KEY_ENTER)
	await _expect_start_screen()


func _expect_start_screen() -> void:
	for frame: int in 5:
		await get_tree().physics_frame
		if get_tree().current_scene is StartScreen:
			break
	assert_is(get_tree().current_scene, StartScreen)
	assert_false(get_tree().paused)
	assert_eq(_focused(), "Career")
	assert_false(is_instance_valid(_race), "the race is gone")
	# Buttons get their place in the first frame.
	await get_tree().process_frame


## Waits for a fresh race of [param mode] and leaves it in [member _race].
func _expect_race(mode: String) -> void:
	var old_race := _race
	for frame: int in 5:
		await get_tree().physics_frame
		var scene := get_tree().current_scene as Race
		if scene != null and scene != old_race:
			break
	_race = get_tree().current_scene as Race
	assert_not_null(_race)
	if _race == null:
		return
	assert_eq(_race.scene_file_path, mode)
	assert_false(get_tree().paused)
	assert_eq(_focused(), "")
	assert_eq(_race.state, Race.State.COUNTDOWN)
	assert_between(_race.countdown_left, 3.0 - 2 * TICK, 3.0, "the whole countdown")
	assert_eq(_race.race_time, 0.0)
	var cars := _cars()
	assert_eq(cars.size(), 1 if mode == TIME_TRIAL else 2)
	for car: Car in cars:
		var marker: Marker2D = _race.get_node("Track/Starts/Start%d" % (car.get_index() + 1))
		assert_almost_eq(car.global_position, marker.global_position, Vector2(0.01, 0.01))
		assert_eq(car.speed, 0.0)
		assert_eq(car.stats, TimeTrial.STATS, "the starter car")
		assert_eq(_race.get_laps(car), 0)


func _run_until_running() -> void:
	await _run_ticks(roundi(_race.countdown_left / TICK) + 2)
	assert_eq(_race.state, Race.State.RUNNING)


## Reports three laps of every car the way the gates do.
func _finish() -> void:
	for car: Car in _cars():
		for lap: int in Race.LAP_COUNT:
			for gate: Gate in _race.get_node(^"Track/Gates").get_children():
				gate.crossed.emit(car, 0.0)
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RESULTS)


func _cars() -> Array[Car]:
	var cars: Array[Car] = []
	cars.assign(_race.get_node(^"Cars").get_children())
	return cars


func _is_open(layer: String) -> bool:
	return (_race.get_node(layer) as CanvasLayer).visible


func _start_button(button: String) -> Button:
	return get_tree().current_scene.get_node(^"Center/Panel/Rows").find_child(button)


## Returns the name of the button with the keyboard focus, or "".
func _focused() -> String:
	var control := get_tree().root.gui_get_focus_owner()
	return String(control.name) if control != null else ""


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
func _send_key(key: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# In the game's own coordinates, because the window has another size without a screen.
func _click(place: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = place
		event.global_position = place
		event.pressed = pressed
		get_tree().root.push_input(event, true)
