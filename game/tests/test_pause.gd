extends GutTest
## Checks that Escape freezes and continues the race in every state, that the pause
## panel works with only the keyboard, and that Restart leaves nothing behind.

const RACE_SCENE := preload("res://race/race.tscn")
const TICK := 1.0 / 60.0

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
	# Freed here and not by GUT, because a restart replaces the race. Removing it
	# first also unsets it as the current scene.
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


func test_race_starts_unpaused_with_the_panel_hidden() -> void:
	await _add_race()
	assert_false(_panel().visible)
	assert_false(get_tree().paused)


func test_escape_freezes_the_countdown() -> void:
	await _add_race(0.5)
	_press(KEY_W)
	await _run_ticks(15)
	await _pause_for_a_second()
	assert_eq(_race.state, Race.State.COUNTDOWN)
	assert_almost_eq(_race.countdown_left, 0.25, 0.0001)
	await _run_ticks(15)
	assert_eq(_race.state, Race.State.COUNTDOWN, "not a tick too early")
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RUNNING, "still starts on time")
	assert_gt(_car.speed, 0.0, "W was held all the time")


func test_escape_freezes_the_drive_and_the_clock() -> void:
	# Bends into the outer wall, so the drive also has a wall contact to keep.
	var without_pause := await _drive_into_wall(0)
	_release(KEY_W)
	_release(KEY_D)
	_remove_race()
	for pause_at: int in [40, 90, 120]:
		var with_pause := await _drive_into_wall(pause_at)
		assert_eq(with_pause, without_pause, "paused after %d ticks" % pause_at)
		_release(KEY_W)
		_release(KEY_D)
		_remove_race()


func test_escape_freezes_the_results() -> void:
	await _add_race()
	_press(KEY_W)
	await _run_ticks(60)
	_race.end_race()
	await _run_ticks(1)
	var speed := _car.speed
	var time := _race.race_time
	assert_gt(speed, 100.0, "still rolling")
	await _pause_for_a_second()
	assert_eq(_car.speed, speed)
	await _run_ticks(120)
	assert_eq(_car.speed, 0.0, "rolled to a stop after the pause")
	assert_eq(_race.state, Race.State.RESULTS)
	assert_eq(_race.race_time, time)


func test_holding_escape_pauses_once() -> void:
	await _add_race()
	_press(KEY_ESCAPE)
	for i: int in 10:
		_send_key(KEY_ESCAPE, true, true)
		await _run_ticks(1)
		assert_true(_panel().visible)
	_release(KEY_ESCAPE)
	assert_true(get_tree().paused, "letting go does not resume")


func test_panel_opens_with_focus_on_resume_every_time() -> void:
	await _add_race()
	for i: int in 2:
		_tap(KEY_ESCAPE)
		assert_eq(_focused(), "Resume")
		_tap(KEY_DOWN)
		assert_eq(_focused(), "Restart")
		_tap(KEY_ESCAPE)
		assert_eq(_focused(), "", "no hidden button keeps the focus")


func test_arrows_and_tab_go_around_the_buttons() -> void:
	await _add_race()
	# Something behind the panel that could take the focus, like a results button.
	for y: float in [0.0, 690.0]:
		var other := Button.new()
		other.text = "other"
		other.position = Vector2(640, y)
		_race.add_child(other)
	_tap(KEY_ESCAPE)
	for key: Key in [KEY_DOWN, KEY_TAB]:
		for expected: String in ["Restart", "Quit", "Resume"]:
			_tap(key)
			assert_eq(_focused(), expected)
	for expected: String in ["Quit", "Restart", "Resume"]:
		_tap(KEY_UP)
		assert_eq(_focused(), expected)
	for key: Key in [KEY_LEFT, KEY_RIGHT]:
		_tap(key)
		assert_eq(_focused(), "Resume")


func test_keys_held_from_the_race_do_not_move_the_focus() -> void:
	await _add_race()
	for key: Key in [KEY_UP, KEY_DOWN, KEY_TAB]:
		var text := OS.get_keycode_string(key)
		_press(key)
		_tap(KEY_ESCAPE)
		for i: int in 5:
			_send_key(key, true, true)
			await _run_ticks(1)
			assert_eq(_focused(), "Resume", "%s still held" % text)
		_release(key)
		assert_eq(_focused(), "Resume", "%s let go" % text)
		_tap(key)
		assert_ne(_focused(), "Resume", "%s pressed again" % text)
		_tap(KEY_ESCAPE)


func test_holding_an_arrow_key_moves_the_focus_once() -> void:
	await _add_race()
	_tap(KEY_ESCAPE)
	_press(KEY_DOWN)
	for i: int in 5:
		_send_key(KEY_DOWN, true, true)
		assert_eq(_focused(), "Restart")


func test_closed_menus_leave_key_repeats_alone() -> void:
	await _add_race()
	var listener := Control.new()
	listener.focus_mode = Control.FOCUS_ALL
	_race.add_child(listener)
	listener.grab_focus()
	var repeats: Array[bool] = []
	listener.gui_input.connect(func(event: InputEvent) -> void: repeats.append(event.is_echo()))
	_press(KEY_W)
	_send_key(KEY_W, true, true)
	assert_eq(repeats, [false, true] as Array[bool])


func test_game_keys_do_nothing_while_paused() -> void:
	await _add_race()
	_press(KEY_W)
	await _run_ticks(30)
	_release(KEY_W)
	var before := _car.global_transform
	_tap(KEY_ESCAPE)
	for key: Key in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_R, KEY_F3]:
		_press(key)
		_send_key(key, true, true)
		await _run_ticks(2)
		_release(key)
		assert_eq(_focused(), "Resume", OS.get_keycode_string(key))
		assert_true(get_tree().paused, OS.get_keycode_string(key))
	assert_eq(_car.global_transform, before)
	assert_false((_race.get_node(^"DebugOverlay") as CanvasLayer).visible)

	_tap(KEY_ESCAPE)
	await _run_ticks(1)
	assert_gt(_car.global_position.x, before.origin.x, "R did not wait for the resume")


func test_enter_and_space_press_the_focused_button() -> void:
	await _add_race()
	for key: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_tap(KEY_ESCAPE)
		_tap(key)
		assert_false(get_tree().paused, OS.get_keycode_string(key))
		assert_false(_panel().visible, OS.get_keycode_string(key))


func test_a_button_needs_a_whole_key_press_on_the_open_panel() -> void:
	await _add_race()
	_press(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_send_key(KEY_ENTER, true, true)
	_release(KEY_ENTER)
	assert_true(get_tree().paused, "Enter was already down when the panel opened")

	_tap(KEY_DOWN)
	_press(KEY_ENTER)
	_tap(KEY_ESCAPE)
	_release(KEY_ENTER)
	await _run_ticks(2)
	assert_eq(get_tree().current_scene, _race, "Escape took back the Restart")
	assert_false(get_tree().paused)


func test_keys_changed_during_the_pause_count_after_it() -> void:
	await _add_race()
	_press(KEY_W)
	await _run_ticks(30)
	_tap(KEY_ESCAPE)
	_release(KEY_W)
	_press(KEY_S)
	await _run_ticks(5)
	_tap(KEY_ESCAPE)
	await _run_ticks(1)
	assert_eq(_car.throttle, 0.0, "W is not stuck")
	assert_eq(_car.brake, 1.0, "S works at once")


func test_losing_the_window_focus_while_paused_is_harmless() -> void:
	await _add_race()
	_press(KEY_W)
	await _run_ticks(30)
	var speed := _car.speed
	_tap(KEY_ESCAPE)
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _run_ticks(10)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	get_tree().root.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	await _run_ticks(10)
	assert_true(get_tree().paused)
	assert_true(_panel().visible)
	assert_eq(_focused(), "Resume")
	assert_eq(_car.speed, speed)


func test_clicking_beside_the_panel_changes_nothing() -> void:
	await _add_race()
	_tap(KEY_ESCAPE)
	await get_tree().process_frame
	var presses := _record_presses(_panel().get_node(^"Dim") as Control)
	_click(Vector2(100, 100))
	assert_eq(presses, [Vector2(100, 100)] as Array[Vector2], "the click arrived")
	assert_true(get_tree().paused)
	assert_eq(_focused(), "Resume")


func test_clicking_resume() -> void:
	await _add_race()
	_tap(KEY_ESCAPE)
	await get_tree().process_frame
	var resume: Button = _panel().get_node(^"Center/Panel/Buttons/Resume")
	_click(resume.get_global_rect().get_center())
	assert_false(get_tree().paused)
	assert_false(_panel().visible)


func test_restart_from_the_countdown() -> void:
	await _add_race(1.0)
	await _run_ticks(30)
	await _restart_and_check()


func test_restart_from_a_running_race_with_a_lap_and_a_wall_contact() -> void:
	await _add_race()
	# Laps count from the first tick of the race.
	await _run_ticks(1)
	var gates := _race.get_node(^"Track/Gates")
	for gate: Gate in gates.get_children():
		gate.crossed.emit(_car, 0.0)
	assert_eq(_race.get_laps(_car), 1, "has a lap to lose")
	_car.reset_to(Transform2D(PI / 2, _car.global_position))
	_press(KEY_W)
	await _run_ticks(60)
	assert_gt(_car.get_slide_collision_count(), 0, "has a wall contact to lose")
	await _restart_and_check()


func test_restart_from_the_results() -> void:
	await _add_race()
	_press(KEY_W)
	await _run_ticks(60)
	_race.end_race()
	await _run_ticks(1)
	await _restart_and_check()


func test_restart_again_and_again() -> void:
	await _add_race()
	for i: int in 3:
		await _restart_and_check()


func test_escape_held_through_a_restart_does_not_pause_the_new_race() -> void:
	await _add_race()
	_tap(KEY_ESCAPE)
	_press(KEY_ESCAPE)
	_send_key(KEY_ESCAPE, true, true)
	RaceRestart.restart(get_tree())
	await _wait_for_new_race()
	_send_key(KEY_ESCAPE, true, true)
	await _run_ticks(2)
	_release(KEY_ESCAPE)
	assert_false(get_tree().paused)
	assert_false(_panel().visible)


# Pressing it would end the test run.
func test_quit_closes_the_game() -> void:
	await _add_race()
	var quit: Button = _panel().get_node(^"Center/Panel/Buttons/Quit")
	assert_true(quit.pressed.is_connected(get_tree().quit))


## Restarts with the keyboard while the car is somewhere else. Keys in [member
## _held] stay down. Leaves the new race in [member _race].
func _restart_and_check() -> void:
	var old_race := _race
	var start := (_race.get_node(^"Track/Starts/Start1") as Marker2D).global_transform
	_tap(KEY_ESCAPE)
	await _run_ticks(3)
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	await _wait_for_new_race()
	assert_false(is_instance_valid(old_race), "the old race is gone")

	assert_false(get_tree().paused)
	assert_false(_panel().visible)
	assert_eq(_race.state, Race.State.COUNTDOWN)
	assert_between(_race.countdown_left, 3.0 - 2 * TICK, 3.0, "the whole countdown")
	assert_eq(_race.race_time, 0.0)
	assert_eq(_race.get_laps(_car), 0)
	var hits: Array[float] = []
	_car.wall_hit.connect(func(strength: float) -> void: hits.append(strength))
	assert_almost_eq(_car.global_position, start.origin, Vector2(0.01, 0.01), "at the start")
	assert_almost_eq(_car.global_transform.x, start.x, Vector2(0.001, 0.001), "facing the race")
	assert_eq(_car.speed, 0.0)
	assert_eq(_car.get_slide_collision_count(), 0, "no wall contact")

	# Drives as soon as the countdown is over, with the keys still held or not.
	var held := _held.has(KEY_W)
	# The countdown is already checked, so this cannot take longer than 3 seconds.
	await _run_ticks(roundi(_race.countdown_left / TICK))
	assert_eq(_race.countdown_left, 0.0, "counted down")
	assert_almost_eq(_car.global_position, start.origin, Vector2(0.01, 0.01), "waited")
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RUNNING, "starts on time")
	assert_eq(_car.throttle, 1.0 if held else 0.0, "W down: %s" % held)
	assert_eq(hits, [] as Array[float])


func _wait_for_new_race() -> void:
	var old_race := _race
	for frame: int in 5:
		await get_tree().physics_frame
		var scene := get_tree().current_scene as Race
		if scene != null and scene != old_race:
			_use_race(scene)
			return
	fail_test("no new race")


## Returns what the car did in 150 ticks: where it was after each one, and its wall
## hits and the clock. Pauses for a second after [param pause_at] ticks, unless 0.
func _drive_into_wall(pause_at: int) -> Array[Variant]:
	await _add_race()
	var log: Array[Variant] = []
	_car.wall_hit.connect(func(strength: float) -> void: log.append(strength))
	_press(KEY_W)
	_press(KEY_D)
	for tick: int in 150:
		await _run_ticks(1)
		log.append(_car.global_transform)
		if tick + 1 == pause_at:
			await _pause_for_a_second()
	log.append(_race.race_time)
	assert_true(log.any(func(entry: Variant) -> bool: return entry is float and entry > 10.0),
			"hit a wall")
	return log


## Pauses and resumes with Escape and checks that nothing moves in between.
func _pause_for_a_second() -> void:
	var before := [_car.global_transform, _car.speed, _race.race_time, _race.countdown_left]
	_tap(KEY_ESCAPE)
	assert_true(get_tree().paused)
	assert_true(_panel().visible)
	await _run_ticks(60)
	assert_eq([_car.global_transform, _car.speed, _race.race_time, _race.countdown_left], before,
			"frozen")
	_tap(KEY_ESCAPE)
	assert_false(get_tree().paused)
	assert_false(_panel().visible)


## Adds the race the way the game does, as the current scene, which a restart
## needs. Its first tick comes right after this.
func _add_race(countdown_seconds := 0.0) -> void:
	await get_tree().physics_frame
	var race: Race = RACE_SCENE.instantiate()
	race.countdown_seconds = countdown_seconds
	get_tree().root.add_child(race)
	get_tree().current_scene = race
	_use_race(race)


func _remove_race() -> void:
	get_tree().root.remove_child(_race)
	_race.free()


func _use_race(race: Race) -> void:
	_race = race
	_car = race.get_node(^"Cars/Car")


func _panel() -> CanvasLayer:
	return _race.get_node(^"PausePanel")


## Returns the name of the button with the keyboard focus, or "".
func _focused() -> String:
	var control := get_tree().root.gui_get_focus_owner()
	return String(control.name) if control != null else ""


# Lets exactly this many physics ticks pass, in simulated time. The signal comes
# just before the nodes run their tick.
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
