extends GutTest
## Checks that F3 toggles the debug overlay, that its values follow the car, and
## that it changes nothing about the drive.

const CAR_SCENE := preload("res://car/car.tscn")
# The numbers expected from a car on its own belong to these stats, so tuning the
# starter car does not change them.
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const OVERLAY_SCENE := preload("res://ui/debug_overlay.tscn")
const RACE_SCENE := preload("res://race/race.tscn")
const CarOverlay := preload("res://ui/debug_overlay.gd")

var _car: Car
var _overlay: CarOverlay
var _held: Array[Key] = []


# Input is global, so a key left down would leak into the next test.
func after_each() -> void:
	for key: Key in _held.duplicate():
		_release(key)


func test_race_starts_with_the_overlay_hidden() -> void:
	_add_race()
	assert_false(_overlay.visible)
	assert_eq(_overlay.car, _car, "the race's car is assigned")


func test_f3_toggles_the_overlay() -> void:
	_add_race()
	for i in 3:
		await _tap(KEY_F3)
		assert_true(_overlay.visible, "shown")
		await _tap(KEY_F3)
		assert_false(_overlay.visible, "hidden")


func test_holding_f3_toggles_once() -> void:
	_add_race()
	_press(KEY_F3)
	for i in 10:
		# The system repeats a held key.
		_send_key(KEY_F3, true, true)
		await wait_physics_frames(1)
		assert_true(_overlay.visible)


func test_other_keys_do_not_toggle() -> void:
	_add_race()
	for key: Key in [KEY_W, KEY_R, KEY_F2]:
		await _tap(key)
		assert_false(_overlay.visible)


func test_every_value_has_a_name() -> void:
	_add_car_and_overlay()
	await wait_physics_frames(2)
	var names: Label = _overlay.get_node(^"Panel/Columns/Names")
	assert_eq(_values().size(), names.text.split("\n").size())
	assert_true(_value("FPS").is_valid_int(), "FPS is a number")


func test_values_follow_the_car() -> void:
	_add_car_and_overlay()
	_car.throttle = 1.0
	_car.steer = 0.5
	await wait_physics_frames(100)
	assert_almost_eq(_value("speed (px/s)").to_float(), 360.0, 0.5)
	assert_eq(_value("steer"), "+0.50")
	assert_eq(_value("throttle"), "1.00")
	assert_eq(_value("brake"), "0.00")
	assert_eq(_value("wall contact"), "no")
	# Grip limits full steering to 700 / 360 = 1.94 rad/s. Half of that is 0.97.
	assert_almost_eq(_value("turn (rad/s)").to_float(), 0.97, 0.02)

	_car.throttle = 0.0
	_car.brake = 0.25
	_car.steer = -1.0
	await wait_physics_frames(200)
	assert_almost_eq(_value("speed (px/s)").to_float(), -25.0, 0.5, "reversing")
	assert_eq(_value("steer"), "-1.00")
	assert_eq(_value("throttle"), "0.00")
	assert_eq(_value("brake"), "0.25")
	# 3.5 rad/s, of which a quarter is available at 25 px/s.
	assert_almost_eq(_value("turn (rad/s)").to_float(), 0.875, 0.02, "swings right")


func test_values_are_from_the_same_tick_as_the_car() -> void:
	_add_car_and_overlay()
	_car.throttle = 1.0
	await _next_tick()
	for i in 10:
		await _next_tick()
		assert_eq(_value("speed (px/s)"), str(roundi(_car.speed)))
	assert_gt(_car.speed, 30.0, "still changing on every tick")


func test_values_are_filled_in_as_soon_as_the_overlay_shows() -> void:
	_add_race()
	_press(KEY_F3)
	# No tick has passed since.
	assert_true(_overlay.visible)
	assert_eq(_value("speed (px/s)"), "0")


func test_turn_rate_stays_right_past_half_a_turn() -> void:
	_add_car_and_overlay()
	_car.throttle = 1.0
	_car.steer = 1.0
	await wait_physics_frames(100)
	# More than a full circle, so the angle wraps from PI to -PI on the way.
	for i in 220:
		await _next_tick()
		var turn := _value("turn (rad/s)").to_float()
		if absf(turn - 1.94) > 0.04:
			fail_test("turn rate is %f on tick %d" % [turn, i])
			return
	pass_test("steady turn rate")


func test_wall_contact_is_shown() -> void:
	_add_race()
	await _tap(KEY_F3)
	assert_eq(_value("wall contact"), "no", "at the start")
	_car.reset_to(Transform2D(PI / 2, _car.global_position))
	_press(KEY_W)
	await wait_physics_frames(60)
	assert_gt(_car.get_slide_collision_count(), 0, "against a wall")
	assert_eq(_value("wall contact"), "yes")
	_release(KEY_W)
	await _tap(KEY_R)
	assert_eq(_value("wall contact"), "no", "after the reset")


func test_reset_does_not_count_as_a_turn() -> void:
	_add_car_and_overlay()
	_car.throttle = 1.0
	await wait_physics_frames(60)
	_car.reset_to(Transform2D(PI / 2, Vector2(300, 300)))
	for i in 5:
		await _next_tick()
		assert_eq(_value("turn (rad/s)"), "+0.00")


func test_showing_again_does_not_measure_from_the_old_place() -> void:
	_add_car_and_overlay()
	await wait_physics_frames(3)
	_overlay.visible = false
	await wait_physics_frames(3)
	_car.rotation = 1.0
	await wait_physics_frames(3)
	_overlay.visible = true
	for i in 3:
		await _next_tick()
		assert_eq(_value("turn (rad/s)"), "+0.00")


func test_works_without_a_car() -> void:
	_add_car_and_overlay()
	await wait_physics_frames(2)
	var no_car := PackedStringArray(["-", "-", "-", "-", "-", "-"])

	remove_child(_car)
	await wait_physics_frames(2)
	assert_eq(_values().slice(0, 6), no_car, "outside the tree")
	add_child(_car)
	await wait_physics_frames(2)
	assert_eq(_value("speed (px/s)"), "0", "back in the tree")

	_car.free()
	await wait_physics_frames(2)
	assert_eq(_values().slice(0, 6), no_car, "freed")

	_overlay.car = null
	await wait_physics_frames(2)
	assert_eq(_values().slice(0, 6), no_car, "unset")
	assert_true(_value("FPS").is_valid_int(), "FPS still shown")


func test_mouse_passes_through() -> void:
	_add_car_and_overlay()
	var controls := _overlay.find_children("*", "Control")
	assert_eq(controls.size(), 4)
	for control: Control in controls:
		assert_eq(control.mouse_filter, Control.MOUSE_FILTER_IGNORE, control.name)
		assert_eq(control.focus_mode, Control.FOCUS_NONE, control.name)


func test_drive_is_identical_with_the_overlay_on() -> void:
	var hidden := await _drive(false)
	var shown := await _drive(true)
	assert_gt(hidden.size(), 200)
	# No tolerance is needed for a drive this short. A second race in the same
	# process can differ by 0.01 px after about 3,300 ticks.
	assert_eq(shown, hidden)


# Drives into a wall, resets and drives on. Returns the car's state on each tick.
func _drive(show_overlay: bool) -> PackedFloat64Array:
	var race := _add_race()
	if show_overlay:
		await _tap(KEY_F3)
	else:
		await _tap(KEY_F2)
	assert_eq(_overlay.visible, show_overlay)
	var trace := PackedFloat64Array()
	var touched_wall := false
	await _next_tick()
	for tick in 240:
		match tick:
			0: _press(KEY_W)
			60: _press(KEY_D)
			140: _press(KEY_R)
			145: _release(KEY_R)
			150: _release(KEY_D)
			200: _press(KEY_S)
		await _next_tick()
		touched_wall = touched_wall or _car.get_slide_collision_count() > 0
		trace.append_array([_car.global_position.x, _car.global_position.y,
				_car.global_rotation, _car.speed, _car.steer, _car.throttle, _car.brake])
	assert_true(touched_wall, "the drive includes a wall")
	_release(KEY_W)
	_release(KEY_S)
	race.free()
	return trace


func _add_race() -> Node:
	var race: Race = RACE_SCENE.instantiate()
	# The car can be driven from the first tick.
	race.countdown_seconds = 0.0
	add_child_autofree(race)
	_car = race.get_node(^"Cars/Car")
	_overlay = race.get_node(^"DebugOverlay")
	return race


# An open space without walls or a driver, with the overlay shown.
func _add_car_and_overlay() -> void:
	_overlay = OVERLAY_SCENE.instantiate()
	_car = CAR_SCENE.instantiate()
	_car.stats = FIXED_STATS
	_overlay.car = _car
	_overlay.visible = true
	# Before the car, so that the tests cover the scene's process priority.
	add_child_autofree(_overlay)
	add_child_autofree(_car)


func _values() -> PackedStringArray:
	var values: Label = _overlay.get_node(^"Panel/Columns/Values")
	return values.text.split("\n")


# Finds a value by the name shown beside it.
func _value(value_name: String) -> String:
	var names: Label = _overlay.get_node(^"Panel/Columns/Names")
	var line := names.text.split("\n").find(value_name)
	assert_ne(line, -1, "%s is listed" % value_name)
	return _values()[line]


# Waits for exactly one tick, to catch a value that is wrong only briefly. The
# signal comes before the nodes run, so the values are those of the last tick.
func _next_tick() -> void:
	await get_tree().physics_frame


func _tap(key: Key) -> void:
	_press(key)
	await wait_physics_frames(3)
	_release(key)
	await wait_physics_frames(1)


func _press(key: Key) -> void:
	_held.append(key)
	_send_key(key, true)


func _release(key: Key) -> void:
	_held.erase(key)
	_send_key(key, false)


# Goes through the Input Map like a real key press.
func _send_key(key: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()
