extends GutTest
## Drives and uses the menus with synthetic controllers. Real ones are only tested by
## hand, see the controller test in docs/playtests/README.md.

const RACE_SCENE := preload("res://race/race.tscn")
const COMPUTER_SCENE := preload("res://race/computer_race.tscn")
const VERSUS_SCENE := preload("res://race/versus.tscn")
## The results screen ignores new presses for this many ticks after opening.
const GUARD_TICKS := 32
const NOT_A_GAMEPAD := 9
const NOTE_HINT := "\nIf it is back but does not drive, choose Menu"

var _race: Race
var _connected: Array[int] = []
var _held_keys: Array[Key] = []


func before_each() -> void:
	# A real controller on this computer must not take part.
	for device: int in Input.get_connected_joypads():
		Input.joy_connection_changed.emit(device, false)
	# Godot does not know the synthetic ones.
	Controllers.current.is_gamepad = func(device: int) -> bool: return device != NOT_A_GAMEPAD


# Input, the assignment and the current scene are global, so they would leak.
func after_each() -> void:
	for key: Key in _held_keys.duplicate():
		_send_key(key, false)
	for device: int in _connected.duplicate():
		_center(device)
		_unplug(device)
	Controllers.current.is_gamepad = Input.is_joy_known
	ControlSettings.set_single_controller_player(1)
	# Also forgets that the players used a controller.
	for key: Key in [KEY_W, KEY_UP]:
		_send_key(key, true)
		_send_key(key, false)
	_close()


# --- Which controller drives which player


func test_one_controller_drives_only_player_1() -> void:
	await _open(VERSUS_SCENE)
	_plug_in(0)
	_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_push(0, JOY_AXIS_LEFT_X, -1.0)
	assert_eq(_all_commands(), [[-1.0, 1.0, 0.0], [0.0, 0.0, 0.0]])
	_send_key(KEY_UP, true)
	_send_key(KEY_RIGHT, true)
	assert_eq(_all_commands(), [[-1.0, 1.0, 0.0], [1.0, 1.0, 0.0]], "player 2 has the keys")


func test_two_controllers_drive_one_player_each() -> void:
	await _open(VERSUS_SCENE)
	# Numbers with a gap, and the higher one first.
	_plug_in(3)
	_plug_in(1)
	_push(3, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_push(1, JOY_AXIS_TRIGGER_LEFT, 1.0)
	_push(1, JOY_AXIS_LEFT_X, 1.0)
	assert_eq(_all_commands(), [[0.0, 1.0, 0.0], [1.0, 0.0, 1.0]])


func test_a_third_controller_drives_nobody() -> void:
	await _open(VERSUS_SCENE)
	for device: int in 3:
		_plug_in(device)
	_push(2, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_button(2, JOY_BUTTON_DPAD_LEFT, true)
	assert_eq(_all_commands(), [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]])


func test_a_controller_comes_back_with_another_number() -> void:
	await _open(VERSUS_SCENE)
	_plug_in(0)
	_plug_in(1)
	for lost: int in 2:
		_unplug(lost)
		_plug_in(lost + 5)
		_push(lost + 5, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		var expected := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
		expected[lost][1] = 1.0
		assert_eq(_all_commands(), expected, "player %d" % (lost + 1))
		_center(lost + 5)


func test_being_reported_twice_changes_nothing() -> void:
	await _open(VERSUS_SCENE)
	_plug_in(0)
	_plug_in(0)
	assert_false(Controllers.current.has_controller(2))


func test_the_only_controller_left_becomes_player_1s_on_the_start_screen() -> void:
	_plug_in(0)
	_plug_in(1)
	await _open(VERSUS_SCENE)
	_push(1, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_send_key(KEY_LEFT, true)
	_unplug(0)
	assert_eq(_all_commands(), [[0.0, 0.0, 0.0], [-1.0, 1.0, 0.0]], "not during a race")
	await _open_start_screen()
	assert_eq(_shown_controls(), ["W A S D or controller", "Arrow keys"])
	assert_eq(Input.get_action_strength(&"p2_accelerate"), 0.0, "player 2 does not drive on")
	assert_eq(Input.get_action_strength(&"p2_left"), 1.0, "but keeps the key that is down")
	_push(1, JOY_AXIS_TRIGGER_RIGHT, 0.9)
	assert_gt(Input.get_action_strength(&"p1_accelerate"), 0.0)
	assert_eq(Input.get_action_strength(&"p2_accelerate"), 0.0)


func test_a_device_that_is_no_gamepad_belongs_to_nobody() -> void:
	await _open_start_screen()
	_plug_in(NOT_A_GAMEPAD)
	assert_eq(_shown_controls(), ["W A S D", "Arrow keys"])
	_plug_in(0)
	assert_eq(_shown_controls(), ["W A S D or controller", "Arrow keys"])
	_unplug(NOT_A_GAMEPAD)
	assert_eq(_shown_controls(), ["W A S D or controller", "Arrow keys"])
	assert_eq(Controllers.current.is_gamepad.call(NOT_A_GAMEPAD), false)


func test_player_2_can_have_the_only_controller() -> void:
	_plug_in(0)
	ControlSettings.set_single_controller_player(2)
	await _open_start_screen()
	assert_eq(_shown_controls(), ["W A S D", "Arrow keys or controller"])
	_tap_button(0, JOY_BUTTON_DPAD_DOWN)
	_tap_button(0, JOY_BUTTON_DPAD_DOWN)
	_tap_button(0, JOY_BUTTON_DPAD_RIGHT)
	_tap_button(0, JOY_BUTTON_A)
	await _expect_race()
	_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_send_key(KEY_S, true)
	assert_eq(_all_commands(), [[0.0, 0.0, 1.0], [0.0, 1.0, 0.0]])
	_unplug(0)
	assert_eq(_note(), "Player 2's controller disconnected" + NOTE_HINT)
	_plug_in(3)
	assert_eq(_note(), "", "it is player 2's again")
	_plug_in(0)
	_push(0, JOY_AXIS_LEFT_X, 1.0)
	_push(3, JOY_AXIS_LEFT_X, -1.0)
	assert_eq(_all_commands(), [[1.0, 0.0, 1.0], [-1.0, 0.0, 0.0]], "a second one is player 1's")


# Whatever the players chose for versus. Otherwise it would drive nothing.
func test_the_only_controller_drives_whoever_plays_alone() -> void:
	ControlSettings.set_single_controller_player(2)
	_plug_in(0)
	for mode: String in [StartScreen.RACE_PATH, StartScreen.TIME_TRIAL_PATH]:
		await _open_start_screen()
		assert_eq(_shown_controls(), ["W A S D", "Arrow keys or controller"])
		_tap_button(0, JOY_BUTTON_DPAD_DOWN)
		if mode == StartScreen.TIME_TRIAL_PATH:
			_tap_button(0, JOY_BUTTON_DPAD_DOWN)
		_tap_button(0, JOY_BUTTON_A)
		await _expect_race()
		assert_eq(_race.scene_file_path, mode)
		_unplug(0)
		assert_eq(_note(), "Player 1's controller disconnected" + NOTE_HINT, "A counted as using it")
		_plug_in(0)
		assert_eq(_note(), "")
		_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		assert_eq(_all_commands()[0], [0.0, 1.0, 0.0])
		_push(0, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _open_start_screen()
	assert_eq(_shown_controls(), ["W A S D", "Arrow keys or controller"])


func test_the_start_screen_keeps_the_order_of_the_players() -> void:
	_plug_in(0)
	_plug_in(1)
	_unplug(0)
	_plug_in(2)
	await _open_start_screen()
	assert_eq(_shown_controls(), ["W A S D or controller", "Arrow keys or controller"])
	_push(2, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	assert_eq(Input.get_action_strength(&"p1_accelerate"), 1.0)
	assert_eq(Input.get_action_strength(&"p2_accelerate"), 0.0)


func test_the_start_screen_shows_a_controller_as_soon_as_it_connects() -> void:
	await _open_start_screen()
	assert_eq(_shown_controls(), ["W A S D", "Arrow keys"])
	_plug_in(4)
	assert_eq(_shown_controls(), ["W A S D or controller", "Arrow keys"])
	_unplug(4)
	assert_eq(_shown_controls(), ["W A S D", "Arrow keys"])


# --- Driving


func test_each_control_sets_its_command() -> void:
	await _open(RACE_SCENE)
	_plug_in(0)
	for case: Array in [
		[JOY_AXIS_TRIGGER_RIGHT, 1.0, [0.0, 1.0, 0.0]],
		[JOY_AXIS_TRIGGER_LEFT, 1.0, [0.0, 0.0, 1.0]],
		[JOY_AXIS_LEFT_X, -1.0, [-1.0, 0.0, 0.0]],
		[JOY_AXIS_LEFT_X, 1.0, [1.0, 0.0, 0.0]],
		[JOY_AXIS_LEFT_Y, -1.0, [0.0, 0.0, 0.0]],
		[JOY_AXIS_LEFT_Y, 1.0, [0.0, 0.0, 0.0]],
		[JOY_AXIS_RIGHT_X, 1.0, [0.0, 0.0, 0.0]],
	]:
		_push(0, case[0] as JoyAxis, case[1] as float)
		assert_eq(_all_commands(), [case[2]], "axis %d at %.0f" % [case[0], case[1]])
		_push(0, case[0] as JoyAxis, 0.0)
		assert_eq(_all_commands(), [[0.0, 0.0, 0.0]], "axis %d let go" % case[0])
	for case: Array in [[JOY_BUTTON_DPAD_LEFT, -1.0], [JOY_BUTTON_DPAD_RIGHT, 1.0]]:
		_button(0, case[0] as JoyButton, true)
		assert_eq(_all_commands(), [[case[1], 0.0, 0.0]], "button %d" % case[0])
		_button(0, case[0] as JoyButton, false)
		assert_eq(_all_commands(), [[0.0, 0.0, 0.0]], "button %d let go" % case[0])


func test_sticks_and_triggers_are_analog_beyond_the_dead_zone() -> void:
	await _open(VERSUS_SCENE)
	# The dead zone is 0.2, and the rest is spread over the whole range.
	for case: Array in [[0.19, 0.0], [0.4, 0.25], [0.6, 0.5], [0.8, 0.75], [1.0, 1.0]]:
		for device: int in 2:
			_plug_in(device)
			for side: float in [-1.0, 1.0]:
				_push(device, JOY_AXIS_LEFT_X, side * case[0])
				for axis: JoyAxis in [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_TRIGGER_LEFT]:
					_push(device, axis, case[0] as float)
				var commands: Array = _all_commands()[device]
				var expected := [side * case[1], case[1], case[1]]
				for i: int in 3:
					assert_almost_eq(commands[i] as float, expected[i] as float, 0.0001,
							"player %d pushed to %.2f" % [device + 1, side * case[0]])


func test_a_drifting_stick_does_not_affect_the_keys() -> void:
	await _open(RACE_SCENE)
	_plug_in(0)
	_send_key(KEY_W, true)
	_send_key(KEY_A, true)
	for drift: float in [0.0, 0.05, -0.05, 0.19, -0.19, 0.0]:
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			_push(0, axis, drift)
		for axis: JoyAxis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			_push(0, axis, absf(drift))
		assert_eq(_all_commands(), [[-1.0, 1.0, 0.0]], "drift %.2f" % drift)
	assert_false(Controllers.current.is_in_use(1))


# Same drive with keys and with a controller at full tilt, and with both at once.
func test_full_tilt_drives_exactly_like_the_keys() -> void:
	var drives: Array[Array] = []
	for with: String in ["keys", "controller", "both"]:
		await _open(RACE_SCENE)
		if with != "keys":
			_plug_in(0)
			_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		if with != "controller":
			_send_key(KEY_W, true)
		await _run_ticks(60)
		if with != "keys":
			_push(0, JOY_AXIS_LEFT_X, -1.0)
		if with != "controller":
			_send_key(KEY_A, true)
		await _run_ticks(20)
		drives.append([_car().global_transform, _car().speed])
		for key: Key in _held_keys.duplicate():
			_send_key(key, false)
		if with != "keys":
			_center(0)
			_unplug(0)
	assert_gt(drives[0][1], 200.0, "really drove")
	assert_eq(drives[1], drives[0], "controller")
	assert_eq(drives[2], drives[0], "both at once")


# --- Menus


# Between physics ticks, where real input arrives. During one, Godot itself does not
# move the focus with a stick, which would hide a push that counts twice.
func test_the_stick_moves_the_focus_one_step_per_push() -> void:
	_plug_in(0)
	await _open_start_screen()
	for expected: String in ["Race", "TimeTrial", "Controls", "Career"]:
		# Trembling around the limit is still one push.
		for value: float in [0.3, 0.5, 0.7, 0.55, 0.62, 1.0, 0.58, 0.61, 0.45, 0.65]:
			await get_tree().process_frame
			_push(0, JOY_AXIS_LEFT_Y, value)
		assert_eq(_focused(), expected)
		_push(0, JOY_AXIS_LEFT_Y, 0.1)
	_push(0, JOY_AXIS_LEFT_Y, -1.0)
	assert_eq(_focused(), "Controls", "up")
	_push(0, JOY_AXIS_LEFT_Y, 0.0)
	_push(0, JOY_AXIS_LEFT_X, 0.8)
	assert_eq(_focused(), "Quit", "right")
	_push(0, JOY_AXIS_LEFT_X, 0.0)
	_push(0, JOY_AXIS_LEFT_X, -0.59)
	assert_eq(_focused(), "Quit", "not far enough")
	_push(0, JOY_AXIS_LEFT_X, -0.8)
	assert_eq(_focused(), "Controls", "left")
	_push(0, JOY_AXIS_LEFT_Y, -0.9)
	assert_eq(_focused(), "Controls", "still the same push")
	_push(0, JOY_AXIS_LEFT_X, 0.0)
	_push(0, JOY_AXIS_LEFT_Y, 0.0)
	_push(0, JOY_AXIS_LEFT_X, 0.8)
	assert_eq(_focused(), "Quit", "right")


func test_any_controller_moves_the_focus_with_the_d_pad() -> void:
	await _open_start_screen()
	for device: int in 3:
		_plug_in(device)
		_tap_button(device, JOY_BUTTON_DPAD_DOWN)
		if device == 0:
			assert_eq(_focused(), "Race")
			_tap_button(device, JOY_BUTTON_DPAD_DOWN)
		assert_eq(_focused(), "TimeTrial")
		_tap_button(device, JOY_BUTTON_DPAD_RIGHT)
		assert_eq(_focused(), "Versus")
		_tap_button(device, JOY_BUTTON_DPAD_UP)
		assert_eq(_focused(), "Level")
		_tap_button(device, JOY_BUTTON_DPAD_LEFT)
		assert_eq(_focused(), "Race")


func test_other_controls_do_nothing_on_the_start_screen() -> void:
	_plug_in(0)
	await _open_start_screen()
	for button: JoyButton in [JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START,
			JOY_BUTTON_BACK, JOY_BUTTON_DPAD_LEFT]:
		_tap_button(0, button)
	for axis: JoyAxis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_RIGHT]:
		_push(0, axis, 1.0)
	await _run_ticks(3)
	assert_is(get_tree().current_scene, StartScreen)
	assert_eq(_focused(), "Career")
	assert_false(get_tree().paused)


func test_a_whole_visit_with_only_the_controller() -> void:
	_plug_in(0)
	await _open_start_screen()
	_tap_button(0, JOY_BUTTON_DPAD_DOWN)
	_tap_button(0, JOY_BUTTON_DPAD_DOWN)
	_tap_button(0, JOY_BUTTON_DPAD_RIGHT)
	_tap_button(0, JOY_BUTTON_A)
	await _expect_race()
	assert_eq(_race.scene_file_path, StartScreen.VERSUS_PATH)
	_tap_button(0, JOY_BUTTON_START)
	assert_true(get_tree().paused)
	_tap_button(0, JOY_BUTTON_START)
	assert_false(get_tree().paused, "Start resumes")
	_tap_button(0, JOY_BUTTON_START)
	_tap_button(0, JOY_BUTTON_B)
	assert_false(get_tree().paused, "B resumes")
	_tap_button(0, JOY_BUTTON_B)
	assert_false(get_tree().paused, "B does not pause")
	_tap_button(0, JOY_BUTTON_START)
	_tap_button(0, JOY_BUTTON_A)
	assert_false(get_tree().paused, "A presses Resume")
	_tap_button(0, JOY_BUTTON_START)
	_push(0, JOY_AXIS_LEFT_Y, -1.0)
	assert_eq(_focused(), "Menu")
	_tap_button(0, JOY_BUTTON_A)
	await _run_ticks(3)
	assert_is(get_tree().current_scene, StartScreen)


func test_controls_held_across_the_finish_do_nothing() -> void:
	_plug_in(0)
	await _open(RACE_SCENE)
	_push(0, JOY_AXIS_LEFT_Y, 0.8)
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN]:
		_button(0, button, true)
	await _finish()
	for tick: int in GUARD_TICKS + 10:
		# A steering thumb is never still.
		await get_tree().process_frame
		_push(0, JOY_AXIS_LEFT_Y, [0.8, 0.45, 0.7, 1.0][tick % 4] as float)
		await _run_ticks(1)
		assert_eq(_focused(), "RaceAgain", "tick %d" % tick)
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN]:
		_button(0, button, false)
	await _run_ticks(3)
	assert_eq(get_tree().current_scene, _race, "A let go")
	assert_eq(_focused(), "RaceAgain")
	_push(0, JOY_AXIS_LEFT_Y, 0.0)
	_push(0, JOY_AXIS_LEFT_Y, 0.8)
	assert_eq(_focused(), "Menu", "a new push works")


func test_presses_right_after_the_finish_do_nothing() -> void:
	_plug_in(0)
	await _open(RACE_SCENE)
	await _finish()
	for tick: int in GUARD_TICKS - 4:
		_tap_button(0, JOY_BUTTON_A)
		_tap_button(0, JOY_BUTTON_DPAD_DOWN)
		assert_eq(_focused(), "RaceAgain", "d-pad, tick %d" % tick)
		_push(0, JOY_AXIS_LEFT_Y, 1.0)
		assert_eq(_focused(), "RaceAgain", "stick, tick %d" % tick)
		_push(0, JOY_AXIS_LEFT_Y, 0.0)
		await _run_ticks(1)
	assert_eq(get_tree().current_scene, _race)
	await _run_ticks(8)
	_tap_button(0, JOY_BUTTON_A)
	await _expect_race()


# Both players still drive when the results open, and then either may answer.
func test_two_controllers_in_the_versus_results() -> void:
	for answering: int in 2:
		_plug_in(0)
		_plug_in(1)
		await _open(VERSUS_SCENE)
		for device: int in 2:
			_push(device, JOY_AXIS_TRIGGER_RIGHT, 1.0)
			_push(device, JOY_AXIS_LEFT_Y, 0.9)
			_button(device, JOY_BUTTON_A, true)
		await _run_ticks(1)
		for car: Car in _race.get_cars():
			_report_laps(car)
		await _run_ticks(1)
		for tick: int in GUARD_TICKS:
			await get_tree().process_frame
			for device: int in 2:
				_push(device, JOY_AXIS_LEFT_Y, 0.8 if tick % 2 == 0 else 1.0)
			assert_eq(_focused(), "RaceAgain", "tick %d" % tick)
			await _run_ticks(1)
		for device: int in 2:
			_button(device, JOY_BUTTON_A, false)
			_push(device, JOY_AXIS_LEFT_Y, 0.0)
		await _run_ticks(3)
		assert_eq(get_tree().current_scene, _race, "A let go")

		_push(answering, JOY_AXIS_LEFT_Y, 1.0)
		assert_eq(_focused(), "Menu", "stick")
		_tap_button(answering, JOY_BUTTON_DPAD_UP)
		assert_eq(_focused(), "RaceAgain", "d-pad")
		# The triggers are still down.
		_tap_button(answering, JOY_BUTTON_A)
		await _expect_race()
		if _race == null:
			return
		assert_eq(_race.scene_file_path, StartScreen.VERSUS_PATH)
		for device: int in 2:
			_center(device)
			_unplug(device)


func test_controls_held_through_a_scene_change_do_nothing() -> void:
	_plug_in(0)
	await _open(RACE_SCENE)
	_push(0, JOY_AXIS_LEFT_Y, 1.0)
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_START, JOY_BUTTON_DPAD_DOWN]:
		_button(0, button, true)
	await _open_start_screen()
	_push(0, JOY_AXIS_LEFT_Y, 0.9)
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_START, JOY_BUTTON_DPAD_DOWN]:
		_button(0, button, false)
	await _run_ticks(3)
	assert_is(get_tree().current_scene, StartScreen)
	assert_eq(_focused(), "Career")


func test_a_stick_held_while_pausing_does_not_move_the_focus() -> void:
	_plug_in(0)
	await _open(RACE_SCENE)
	for axis: JoyAxis in [JOY_AXIS_LEFT_Y, JOY_AXIS_LEFT_X]:
		for value: float in [0.8, -0.8]:
			_push(0, axis, value)
			_tap_button(0, JOY_BUTTON_START)
			for tick: int in 4:
				await get_tree().process_frame
				_push(0, axis, value * [1.0, 0.6, 0.9, 1.2][tick])
				assert_eq(_focused(), "Resume", "axis %d at %.1f" % [axis, value])
			_push(0, axis, 0.0)
			_push(0, JOY_AXIS_LEFT_Y, 0.8)
			assert_eq(_focused(), "Restart", "a new push works")
			_push(0, JOY_AXIS_LEFT_Y, 0.0)
			_tap_button(0, JOY_BUTTON_START)


func test_a_stick_pushed_during_the_pause_does_not_move_the_results() -> void:
	_plug_in(0)
	await _open(RACE_SCENE)
	await _finish()
	await _run_ticks(GUARD_TICKS)
	_tap_button(0, JOY_BUTTON_START)
	_push(0, JOY_AXIS_LEFT_Y, 1.0)
	assert_eq(_focused(), "Restart")
	_tap_button(0, JOY_BUTTON_B)
	assert_false(get_tree().paused)
	_push(0, JOY_AXIS_LEFT_Y, 0.95)
	assert_eq(_focused(), "RaceAgain")


# --- Unplugging


func test_unplugging_pauses_says_why_and_lets_go() -> void:
	for scene: PackedScene in [RACE_SCENE, COMPUTER_SCENE, VERSUS_SCENE]:
		await _open(scene)
		_plug_in(0)
		_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		_button(0, JOY_BUTTON_DPAD_LEFT, true)
		await _run_ticks(5)
		_unplug(0)
		assert_true(get_tree().paused)
		assert_eq(_note(), "Player 1's controller disconnected" + NOTE_HINT)
		assert_eq(_focused(), "Resume")
		_plug_in(1)
		assert_true(get_tree().paused, "the player resumes")
		assert_eq(_note(), "")
		_tap_button(1, JOY_BUTTON_A)
		assert_false(get_tree().paused)
		await _run_ticks(2)
		assert_eq(_all_commands()[0], [0.0, 0.0, 0.0], "the lost controller let go")
		_push(1, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await _run_ticks(2)
		assert_eq(_all_commands()[0], [0.0, 1.0, 0.0], "the new one drives")
		_center(1)
		_unplug(1)


func test_unplugging_during_the_countdown_pauses() -> void:
	await _open(RACE_SCENE, 3.0)
	_plug_in(0)
	_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_unplug(0)
	assert_true(get_tree().paused)


func test_both_players_lose_their_controllers() -> void:
	await _open(VERSUS_SCENE)
	for device: int in 2:
		_plug_in(device)
		_push(device, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_unplug(1)
	assert_eq(_note(), "Player 2's controller disconnected" + NOTE_HINT)
	_tap_key(KEY_DOWN)
	_unplug(0)
	assert_eq(_note(), "Player 2's controller disconnected\nPlayer 1's controller disconnected"
			+ NOTE_HINT)
	assert_eq(_focused(), "Restart", "an open panel keeps the focus")
	# They can go on with the keys, and the next pause is an ordinary one.
	_tap_key(KEY_ESCAPE)
	assert_false(get_tree().paused)
	_tap_key(KEY_ESCAPE)
	assert_eq(_note(), "")


func test_a_controller_that_nobody_drives_with_does_not_pause() -> void:
	await _open(RACE_SCENE)
	_plug_in(0)
	_plug_in(1)
	_unplug(0)
	assert_false(get_tree().paused, "never used")
	_plug_in(0)
	_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_push(0, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_send_key(KEY_W, true)
	_unplug(0)
	assert_false(get_tree().paused, "went on with the keys")
	assert_eq(_all_commands(), [[0.0, 1.0, 0.0]], "W stays down")
	_tap_button(1, JOY_BUTTON_X)
	_unplug(1)
	assert_false(get_tree().paused, "player 2 is not in this race")


func test_starting_a_race_with_the_controller_counts_as_using_it() -> void:
	_plug_in(0)
	await _open_start_screen()
	_tap_button(0, JOY_BUTTON_DPAD_DOWN)
	_tap_button(0, JOY_BUTTON_A)
	await _expect_race()
	_unplug(0)
	assert_true(get_tree().paused)


func test_unplugging_after_the_finish_does_not_pause() -> void:
	await _open(VERSUS_SCENE)
	_plug_in(0)
	_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _run_ticks(1)
	_report_laps(_car())
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RUNNING, "player 2 is still driving")
	_unplug(0)
	assert_false(get_tree().paused)


func test_unplugging_while_the_race_restarts_is_harmless() -> void:
	await _open(RACE_SCENE)
	_plug_in(0)
	_push(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	RaceRestart.restart(get_tree())
	_unplug(0)
	await _expect_race()
	assert_false(get_tree().paused)


# --- Helpers


# Godot also clears its own state of a real controller before it sends the signal.
func _plug_in(device: int) -> void:
	if device not in _connected:
		_connected.append(device)
	Input.joy_connection_changed.emit(device, true)


func _unplug(device: int) -> void:
	_connected.erase(device)
	Input.joy_connection_changed.emit(device, false)


func _push(device: int, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	_send(event)


func _button(device: int, button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = pressed
	_send(event)


func _tap_button(device: int, button: JoyButton) -> void:
	_button(device, button, true)
	_button(device, button, false)


func _center(device: int) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y,
			JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if Input.get_joy_axis(device, axis) != 0.0:
			_push(device, axis, 0.0)
	for button: JoyButton in JOY_BUTTON_SDL_MAX:
		if Input.is_joy_button_pressed(device, button):
			_button(device, button, false)


# Real key events carry both codes: ours are bound by position, Godot's own ui_
# actions by label.
func _send_key(key: Key, pressed: bool) -> void:
	if pressed:
		_held_keys.append(key)
	else:
		_held_keys.erase(key)
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	_send(event)


func _tap_key(key: Key) -> void:
	_send_key(key, true)
	_send_key(key, false)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Adds the race the way the game does, as the current scene. Its first tick comes
## right after this.
func _open(scene: PackedScene, countdown_seconds := 0.0) -> void:
	_close()
	await get_tree().physics_frame
	_race = scene.instantiate()
	_race.countdown_seconds = countdown_seconds
	get_tree().root.add_child(_race)
	get_tree().current_scene = _race


func _open_start_screen() -> void:
	_close()
	get_tree().change_scene_to_file(StartScreen.PATH)
	await _run_ticks(3)
	assert_is(get_tree().current_scene, StartScreen)
	assert_eq(_focused(), "Career")


func _close() -> void:
	# Belongs to the tree, and unplugging a controller may have paused it.
	get_tree().paused = false
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


func _expect_race() -> void:
	await _run_ticks(3)
	var scene := get_tree().current_scene as Race
	assert_not_null(scene, "a race")
	assert_false(is_same(scene, _race), "a new one")
	_race = scene


func _finish() -> void:
	await _run_ticks(1)
	_report_laps(_car())
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RESULTS)


# Reports laps the way the gates do.
func _report_laps(car: Car) -> void:
	for lap: int in Race.LAP_COUNT:
		for gate: Gate in _race.get_node(^"Track/Gates").get_children():
			gate.crossed.emit(car, 0.0)


func _car() -> Car:
	return _race.get_node(^"Cars/Car")


## Returns steer, throttle and brake of every car.
func _all_commands() -> Array:
	var all: Array = []
	for car: Car in _race.get_node(^"Cars").get_children():
		car.driver.drive(car)
		all.append([car.steer, car.throttle, car.brake])
	return all


## Returns why the pause panel opened, or "" if it does not say.
func _note() -> String:
	var note: Label = _race.get_node(^"PausePanel/Center/Panel/Buttons/Note")
	return note.text if note.is_visible_in_tree() else ""


## Returns what the start screen says about the controls of each player.
func _shown_controls() -> Array[String]:
	var keys := get_tree().current_scene.get_node(^"Center/Panel/Rows/Keys")
	return [(keys.get_node(^"Player1Keys") as Label).text,
			(keys.get_node(^"Player2Keys") as Label).text]


## Returns the name of the button with the focus, or "".
func _focused() -> String:
	var control := get_tree().root.gui_get_focus_owner()
	return String(control.name) if control != null else ""


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
