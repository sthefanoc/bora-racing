extends GutTest
## Changes keys on the controls screen, saves and loads them, and checks that no change
## and no file can leave the game without working controls.

const TempFolder := preload("res://tests/temp_folder.gd")
const SCREEN := StartScreen.CONTROLS_PATH
const DEFAULTS: Array[Key] = [
	KEY_W, KEY_S, KEY_A, KEY_D, KEY_Q, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_COMMA,
]
const HINT := "Choose a key to change it"
## The screen ignores clicks and presses for this many ticks after opening.
const GUARD_TICKS := 32

var _temp_dir: DirAccess
var _chosen_dir: String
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
	Controllers.current.is_gamepad = func(_device: int) -> bool: return true


# The Input Map and the settings are global, so they would leak into other tests.
func after_each() -> void:
	for key: Key in _held.duplicate():
		_send_key(key, false)
	Input.joy_connection_changed.emit(0, false)
	Controllers.current.is_gamepad = Input.is_joy_known
	ControlSettings.reset()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	get_tree().paused = false
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


# --- The screen


func test_opens_from_the_start_screen_and_goes_back() -> void:
	for way: String in ["button", "escape", "b"]:
		await _open(StartScreen.PATH)
		for i: int in 3:
			_tap(KEY_DOWN)
		_tap(KEY_ENTER)
		await _expect_scene(SCREEN)
		assert_eq(_shown_keys(), DEFAULTS.map(OS.get_keycode_string))
		assert_eq(_message(), HINT)
		assert_eq(_focused(), "Player1Accelerate")
		match way:
			"button":
				_tap(KEY_UP)
				assert_eq(_focused(), "Back")
				_tap(KEY_ENTER)
			"escape":
				_tap(KEY_ESCAPE)
			"b":
				_tap_button(JOY_BUTTON_B)
		await _expect_scene(StartScreen.PATH)
	assert_eq(_temp_dir.get_files().size(), 0, "looking saves nothing")


func test_arrows_reach_every_button() -> void:
	await _open(SCREEN)
	for expected: String in ["Player1Brake", "Player1Left", "Player1Right", "Player1Boost", "Player", "Reset",
			"Back", "Player1Accelerate"]:
		_tap(KEY_DOWN)
		assert_eq(_focused(), expected)
	for expected: String in ["Back", "Reset", "Player", "Player1Boost", "Player1Right", "Player1Left",
			"Player1Brake", "Player1Accelerate"]:
		_tap(KEY_UP)
		assert_eq(_focused(), expected)
	for expected: String in ["Player2Accelerate", "Player1Accelerate"]:
		for key: Key in [KEY_RIGHT, KEY_LEFT]:
			_tap(key)
			assert_eq(_focused(), "Player2Accelerate" if key == KEY_RIGHT else "Player1Accelerate")
	_tap(KEY_RIGHT)
	_tap(KEY_UP)
	assert_eq(_focused(), "Back")
	_tap(KEY_DOWN)
	_tap(KEY_RIGHT)
	for expected: String in ["Player2Brake", "Player2Left", "Player2Right", "Player2Boost", "Player"]:
		_tap(KEY_DOWN)
		assert_eq(_focused(), expected)


func test_a_new_key_works_at_once() -> void:
	await _open(SCREEN)
	_tap(KEY_ENTER)
	assert_eq(_shown_keys()[0], "...")
	assert_eq(_message(), "New key for Player 1: Accelerate. Esc cancels")
	_tap(KEY_T)
	assert_eq(_shown_keys()[0], "T")
	assert_eq(_message(), "Player 1: Accelerate is now T")
	_expect_keys([KEY_T, KEY_S, KEY_A, KEY_D, KEY_Q, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_COMMA])
	_tap(KEY_W)
	assert_eq(_message(), "Player 1: Accelerate is now T", "waits no longer")


func test_a_used_key_is_swapped_and_nothing_stays_pressed() -> void:
	await _open(SCREEN)
	# Player 1's own key, then one of player 2.
	_tap(KEY_ENTER)
	_tap(KEY_A)
	assert_eq(_message(), "Swapped with Player 1: Left")
	_expect_keys([KEY_A, KEY_S, KEY_W, KEY_D, KEY_Q, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_COMMA])
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	_tap(KEY_UP)
	assert_eq(_focused(), "Player1Brake", "the arrow key did not move the focus")
	assert_eq(_message(), "Swapped with Player 2: Accelerate")
	_expect_keys([KEY_A, KEY_UP, KEY_W, KEY_D, KEY_Q, KEY_S, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_COMMA])
	_tap(KEY_ENTER)
	_tap(KEY_UP)
	assert_eq(_shown_keys()[1], "Up", "the same key again changes nothing")
	_expect_keys([KEY_A, KEY_UP, KEY_W, KEY_D, KEY_Q, KEY_S, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_COMMA])


func test_a_held_key_does_not_drive_on_after_it_changes() -> void:
	await _open(SCREEN)
	_send_key(KEY_W, true)
	assert_true(Input.is_action_pressed(&"p1_accelerate"))
	ControlSettings.change_key(&"p1_accelerate", KEY_T)
	_send_key(KEY_W, false)
	assert_false(Input.is_action_pressed(&"p1_accelerate"))


func test_keys_the_game_needs_are_refused_and_explained() -> void:
	await _open(SCREEN)
	_tap(KEY_ENTER)
	for key: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_R, KEY_F3]:
		_tap(key)
		assert_eq(_message(), "The game needs %s. Press another" % OS.get_keycode_string(key))
		assert_eq(_shown_keys()[0], "...", "still waits")
	assert_false(ControlSettings.is_allowed(KEY_UNKNOWN))
	for key: Key in [KEY_META, KEY_CTRL, KEY_CAPSLOCK]:
		_tap(key)
		assert_eq(_message(), "%s cannot be used. Press another" % OS.get_keycode_string(key))
	_tap(KEY_NONE)
	assert_eq(_message(), "This key cannot be used. Press another")
	_tap(KEY_T)
	assert_eq(_shown_keys()[0], "T")


func test_cancelling_keeps_the_key() -> void:
	await _open(SCREEN)
	for cancel: Callable in [_tap.bind(KEY_ESCAPE), _tap_button.bind(JOY_BUTTON_B),
			_click.bind(Vector2(20, 20))]:
		_tap(KEY_ENTER)
		assert_eq(_shown_keys()[0], "...")
		cancel.call()
		await _run_ticks(3)
		assert_eq(_scene_path(), SCREEN, "does not leave the screen")
		assert_eq(_message(), HINT)
		_tap(KEY_T)
		assert_eq(ControlSettings.get_key(&"p1_accelerate"), KEY_W)


func test_works_with_the_mouse() -> void:
	await _open(SCREEN)
	_click(_button("Player2Left").get_global_rect().get_center())
	assert_eq(_shown_keys()[7], "...")
	_click(_button("Player2Right").get_global_rect().get_center())
	assert_eq(_shown_keys().slice(7, 9), ["Left", "..."], "another button")
	_tap(KEY_J)
	assert_eq(_shown_keys()[8], "J")
	_click(_button("Reset").get_global_rect().get_center())
	assert_eq(_shown_keys(), DEFAULTS.map(OS.get_keycode_string))
	_click(_button("Back").get_global_rect().get_center())
	await _expect_scene(StartScreen.PATH)


func test_works_with_a_controller() -> void:
	Input.joy_connection_changed.emit(0, true)
	await _open(SCREEN)
	_push_stick(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(_focused(), "Player2Accelerate")
	_tap_button(JOY_BUTTON_A)
	assert_eq(_shown_keys()[5], "...")
	_push_stick(JOY_AXIS_LEFT_Y, 1.0)
	assert_eq(_focused(), "Player2Accelerate", "the stick does nothing while it waits")
	_tap(KEY_I)
	assert_eq(_shown_keys()[5], "I")
	# The controller still drives.
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_TRIGGER_RIGHT
	event.axis_value = 1.0
	_send(event)
	assert_eq(Input.get_action_strength(&"p1_accelerate"), 1.0)


func test_choosing_who_gets_the_only_controller() -> void:
	Input.joy_connection_changed.emit(0, true)
	await _open(SCREEN)
	assert_eq(_button("Player").text, "Player 1")
	for player: int in [2, 1, 2]:
		_click(_button("Player").get_global_rect().get_center())
		assert_eq(_button("Player").text, "Player %d" % player)
		assert_eq(_message(), "In the time trial it is always for player 1")
		assert_true(Controllers.current.has_controller(player))
		assert_false(Controllers.current.has_controller(3 - player))
	_relaunch()
	assert_eq(ControlSettings.single_controller_player, 2, "remembered")


func test_reset_is_saved_and_gives_the_controller_back() -> void:
	Input.joy_connection_changed.emit(0, true)
	ControlSettings.change_key(&"p1_left", KEY_J)
	ControlSettings.set_single_controller_player(2)
	ControlSettings.save()
	await _open(SCREEN)
	_click(_button("Reset").get_global_rect().get_center())
	assert_eq(_message(), "Everything is back to the defaults")
	assert_eq(_button("Player").text, "Player 1")
	assert_true(Controllers.current.has_controller(1))
	assert_false(Controllers.current.has_controller(2))
	_relaunch()
	_expect_keys(DEFAULTS)
	assert_eq(ControlSettings.single_controller_player, 1)


# The second press or click lands on the controls screen, where it must not start
# changing a key.
func test_double_presses_on_controls_do_nothing_more() -> void:
	for with: String in ["mouse", "Enter", "Space", "A"]:
		await _open(StartScreen.PATH)
		var place := _button("Controls").get_global_rect().get_center()
		var press: Callable = {
			"mouse": _click.bind(place),
			"Enter": _tap.bind(KEY_ENTER),
			"Space": _tap.bind(KEY_SPACE),
			"A": _tap_button.bind(JOY_BUTTON_A),
		}[with]
		_button("Controls").grab_focus()
		press.call()
		await _expect_scene(SCREEN, false)
		for tick: int in 20:
			press.call()
			await _run_ticks(1)
			assert_eq(_message(), HINT, "%s, tick %d" % [with, tick])
		assert_eq(_scene_path(), SCREEN)
		# The same press works now, so it was the guard that stopped the others.
		await _run_ticks(GUARD_TICKS)
		press.call()
		assert_ne(_message(), HINT, with)


# The second click of a double click lands on the next scene.
func test_double_clicks_cannot_quit_the_game() -> void:
	await _open(SCREEN)
	var back := _button("Back").get_global_rect()
	await _open(StartScreen.PATH)
	assert_false(_button("Quit").get_global_rect().intersects(back))


func test_the_start_screen_shows_the_keys() -> void:
	await _open(StartScreen.PATH)
	assert_eq(_start_keys(), ["W A S D", "Arrow keys"])
	ControlSettings.change_key(&"p1_left", KEY_LEFT)
	ControlSettings.change_key(&"p2_brake", KEY_PERIOD)
	await _open(StartScreen.PATH)
	assert_eq(_start_keys(), ["W Left S D", "Up A Period Right"])


func test_names_are_those_of_the_players_layout() -> void:
	var default := ControlSettings.get_label
	# A French keyboard, and a key without a name.
	ControlSettings.get_label = func(key: Key) -> Key:
		return {KEY_W: KEY_Z, KEY_A: KEY_Q, KEY_Q: KEY_A, KEY_D: KEY_NONE,
				KEY_KP_MULTIPLY: KEY_ASTERISK}.get(key, key)
	await _open(StartScreen.PATH)
	assert_eq(_start_keys(), ["Z Q S D", "Arrow keys"])
	await _open(SCREEN)
	assert_eq(_shown_keys().slice(0, 5), ["Z", "S", "Q", "D", "A"])
	assert_eq(ControlSettings.get_key_name(KEY_KP_MULTIPLY), "Kp Multiply")
	ControlSettings.get_label = default


func test_the_start_screen_still_works_with_any_keys() -> void:
	# Every arrow key drives player 1.
	for i: int in 4:
		ControlSettings.change_key(ControlSettings.ACTIONS[0][i] as StringName, DEFAULTS[5 + i])
	await _open(StartScreen.PATH)
	_tap(KEY_DOWN)
	_tap(KEY_DOWN)
	assert_eq(_focused(), "TimeTrial")
	_tap(KEY_UP)
	_tap(KEY_ENTER)
	await _expect_scene(StartScreen.RACE_PATH)
	_tap(KEY_ESCAPE)
	assert_true(get_tree().paused)


# --- Saving


func test_settings_survive_a_relaunch() -> void:
	ControlSettings.change_key(&"p1_left", KEY_LEFT)
	ControlSettings.change_key(&"p2_accelerate", KEY_SHIFT)
	ControlSettings.set_single_controller_player(2)
	assert_true(ControlSettings.save())
	_relaunch()
	_expect_keys([KEY_W, KEY_S, KEY_LEFT, KEY_D, KEY_Q, KEY_SHIFT, KEY_DOWN, KEY_A, KEY_RIGHT, KEY_COMMA])
	assert_eq(ControlSettings.single_controller_player, 2)
	ControlSettings.reset()
	ControlSettings.save()
	_relaunch()
	_expect_keys(DEFAULTS)
	assert_eq(ControlSettings.single_controller_player, 1)


# In a Godot process of its own, whose first scene is the start screen.
func test_a_fresh_game_has_the_saved_keys() -> void:
	ControlSettings.change_key(&"p1_left", KEY_J)
	ControlSettings.save()
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "-s", "res://tests/controls_tool.gd"], output)
	assert_string_contains(str(output[0]), "KEYS: W J S D | Arrow keys")


func test_bad_files_give_the_defaults_and_change_nothing() -> void:
	BestTimes.record(&"test_oval", 25.0)
	var good := _keys_json(DEFAULTS)
	for text: String in [
		"", "{", "[]", "null", '{"version": 1}', _file(good, "3"), _file(good, "0"),
		_file(good, "1.5"), _file(good, '"1"'), _file(good, "null"), _file("[]"), _file("{}"),
		_file(_keys_json(DEFAULTS.slice(0, 8))),
		_file(good.replace("83", "87")), _file(good.replace("81", "87")),
		_file(good.replace("81", "null")), _file(good.replace("81", str(KEY_ESCAPE))),
		_file(good.replace("87", "88.5")), _file(good.replace("87", '"W"')),
		_file(good.replace("87", "null")), _file(good.replace("87", "0")),
		_file(good.replace("87", "-87")), _file(good.replace("87", "1e30")),
		_file(good.replace("87", str(KEY_ESCAPE))), _file(good.replace("87", str(KEY_CTRL))),
		_file(good.replace("87", str(KEY_W | KEY_MASK_SHIFT))),
		_file(good.replace("87", "12345")),
		_file(good, "2", "2"),
	]:
		_write(text)
		ControlSettings.change_key(&"p1_left", KEY_J)
		_relaunch()
		_expect_keys(DEFAULTS, text)
		assert_eq(ControlSettings.single_controller_player, 1, text)
		assert_eq(_read(), text, "the file is left alone")
	assert_eq(BestTimes.get_best(&"test_oval"), 25.0)


func test_the_test_file_itself_is_good() -> void:
	var keys: Array[Key] = [
		KEY_T, KEY_S, KEY_A, KEY_D, KEY_Q, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_COMMA,
	]
	_write(_file(_keys_json(keys), "2"))
	_relaunch()
	_expect_keys(keys)
	assert_eq(ControlSettings.single_controller_player, 2)


# These files are from before there was a boost. Whatever keys they hold, all of them stay,
# and boost gets the key that the same swaps on the screen would have left for it.
func test_a_file_without_boost_keeps_its_keys_and_gets_free_ones() -> void:
	# The eight old keys in their old order, then the two for boost.
	for keys: Array in [
		[KEY_W, KEY_S, KEY_A, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q, KEY_COMMA],
		[KEY_T, KEY_S, KEY_A, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q, KEY_COMMA],
		# Q was already in use, so the key that its action had before is free.
		[KEY_W, KEY_S, KEY_Q, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_COMMA],
		# And if that is in use too, the one after it.
		[KEY_A, KEY_S, KEY_Q, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_COMMA],
		[KEY_COMMA, KEY_S, KEY_A, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_Q, KEY_RIGHT, KEY_W],
		# Both boost keys in use, each by the other player.
		[KEY_W, KEY_COMMA, KEY_A, KEY_D, KEY_Q, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_S],
	]:
		var old: Dictionary = {}
		var actions: Array = ControlSettings.ACTIONS[0].slice(0, 4) \
				+ ControlSettings.ACTIONS[1].slice(0, 4)
		for i: int in 8:
			old[actions[i]] = keys[i]
		var text := _file(JSON.stringify(old), "2")
		_write(text)
		_relaunch()
		var expected: Array[Key] = []
		expected.assign(keys.slice(0, 4) + [keys[8]] + keys.slice(4, 8) + [keys[9]])
		_expect_keys(expected, text)
		assert_eq(ControlSettings.single_controller_player, 2)
		assert_eq(_read(), text, "reading changes no file")
		assert_true(ControlSettings.save())
		_relaunch()
		_expect_keys(expected, "saved again")


func test_a_new_boost_key_works_and_survives_a_relaunch() -> void:
	await _open(SCREEN)
	_button("Player2Boost").grab_focus()
	_tap(KEY_ENTER)
	assert_eq(_message(), "New key for Player 2: Boost. Esc cancels")
	_tap(KEY_Q)
	assert_eq(_message(), "Swapped with Player 1: Boost")
	var expected := DEFAULTS.duplicate()
	expected[4] = KEY_COMMA
	expected[9] = KEY_Q
	_expect_keys(expected)
	_relaunch()
	_expect_keys(expected)


func test_the_screen_fits_into_the_window() -> void:
	await _open(SCREEN)
	var panel: Control = get_tree().current_scene.get_node(^"Center/Panel")
	var view := Rect2(Vector2.ZERO, panel.get_viewport_rect().size)
	assert_true(view.grow(-20.0).encloses(panel.get_global_rect()), str(panel.get_global_rect()))


func test_a_newer_file_is_kept_and_the_screen_says_so() -> void:
	var newer := _file(_keys_json(DEFAULTS), "1", "2")
	_write(newer)
	_relaunch()
	await _open(SCREEN)
	_tap(KEY_ENTER)
	_tap(KEY_T)
	assert_eq(_message(), "Could not save. This lasts until you close the game")
	assert_eq(ControlSettings.get_key(&"p1_accelerate"), KEY_T)
	assert_eq(_read(), newer)


# --- Helpers


func _relaunch() -> void:
	ControlSettings.load_saved()


## Checks that each key presses its action and no other, and that all are let go.
func _expect_keys(keys: Array[Key], text := "") -> void:
	var actions: Array = ControlSettings.ACTIONS[0] + ControlSettings.ACTIONS[1]
	assert_eq(actions.map(ControlSettings.get_key), keys, text)
	for i: int in keys.size():
		var event := InputEventKey.new()
		event.physical_keycode = keys[i]
		event.pressed = true
		var pressed := actions.filter(func(action: StringName) -> bool:
			return event.is_action_pressed(action))
		assert_eq(pressed, [actions[i]], "%s %s" % [OS.get_keycode_string(keys[i]), text])
		assert_false(Input.is_action_pressed(actions[i] as StringName), "%s stuck" % actions[i])


func _keys_json(keys: Array) -> String:
	var values: Dictionary = {}
	var actions: Array = ControlSettings.ACTIONS[0] + ControlSettings.ACTIONS[1]
	for i: int in keys.size():
		values[actions[i]] = keys[i]
	return JSON.stringify(values)


func _file(keys: String, player := "1", version := "1") -> String:
	return '{"keys": %s, "single_controller_player": %s, "version": %s}' % [keys, player, version]


func _get_path() -> String:
	return _temp_dir.get_current_dir().path_join("controls.json")


func _write(text: String) -> void:
	FileAccess.open(_get_path(), FileAccess.WRITE).store_string(text)


func _read() -> String:
	return FileAccess.get_file_as_string(_get_path())


func _open(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await _expect_scene(path)


func _expect_scene(path: String, wait_for_guard := true) -> void:
	await _run_ticks(3)
	assert_eq(_scene_path(), path)
	# Buttons get their place in the first frame.
	await get_tree().process_frame
	if wait_for_guard and path == SCREEN:
		await _run_ticks(GUARD_TICKS)


func _scene_path() -> String:
	return get_tree().current_scene.scene_file_path


func _button(button: String) -> Button:
	return get_tree().current_scene.find_child(button) as Button


func _shown_keys() -> Array:
	var texts: Array = []
	for player: int in [1, 2]:
		for action: String in ["Accelerate", "Brake", "Left", "Right", "Boost"]:
			texts.append(_button("Player%d%s" % [player, action]).text)
	return texts


func _message() -> String:
	return (get_tree().current_scene.find_child("Message") as Label).text


func _start_keys() -> Array:
	return [1, 2].map(func(player: int) -> String:
		return (get_tree().current_scene.find_child("Player%dKeys" % player) as Label).text)


func _focused() -> String:
	var control := get_tree().root.gui_get_focus_owner()
	return String(control.name) if control != null else ""


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _tap(key: Key) -> void:
	_send_key(key, true)
	_send_key(key, false)


# Real key events carry both codes: ours are bound by position, Godot's own ui_
# actions by label.
func _send_key(key: Key, pressed: bool) -> void:
	if pressed:
		_held.append(key)
	else:
		_held.erase(key)
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	_send(event)


func _tap_button(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		_send(event)


func _push_stick(axis: JoyAxis, value: float) -> void:
	for position: float in [value, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = position
		_send(event)


func _send(event: InputEvent) -> void:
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
