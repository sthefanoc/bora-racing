extends GutTest
## Checks how the race scene is set up and that R returns the car to the start.

var _car: Car
var _start: Transform2D
var _held: Array[Key] = []


# Input is global, so a key left down would leak into the next test.
func after_each() -> void:
	for key: Key in _held.duplicate():
		_release(key)


func test_car_starts_at_start1_facing_race_direction_clear_of_walls() -> void:
	var race: Node = add_child_autofree(load("res://race/race.tscn").instantiate())
	var car := race.get_node_or_null(^"Cars/Car") as Car
	assert_not_null(car, "race has Cars/Car")
	if car == null:
		return
	var start := race.get_node(^"Track/Starts/Start1") as Marker2D
	# Collision shapes can be queried after the next physics step.
	await wait_physics_frames(2)
	assert_almost_eq(car.global_position, start.global_position, Vector2(0.01, 0.01))
	assert_almost_eq(car.global_transform.x, Vector2.RIGHT, Vector2(0.001, 0.001))
	assert_false(car.test_move(car.global_transform, Vector2.ZERO), "clear of walls")
	# Room for the car's own length ahead and behind.
	for direction: float in [-1.0, 1.0]:
		assert_false(car.test_move(car.global_transform, Vector2(28 * direction, 0)))


func test_w_key_drives_the_car_forward_from_start1() -> void:
	_add_race()
	await wait_physics_frames(10)
	assert_almost_eq(_car.global_position, _start.origin, Vector2(0.01, 0.01), "waits for a key")

	_press(KEY_W)
	await wait_physics_frames(60)
	_assert_drove_forward()


func test_r_resets_the_car_at_speed_and_while_turning() -> void:
	_add_race()
	_press(KEY_W)
	await wait_physics_frames(80)
	_press(KEY_A)
	await wait_physics_frames(15)
	assert_gt(_car.speed, _car.stats.max_speed / 2.0, "fast before the reset")
	assert_gt(absf(_car.global_rotation), 0.1, "turned before the reset")
	_release(KEY_W)
	_release(KEY_A)
	await _tap_reset()
	_assert_parked_at_start()


func test_r_resets_the_car_against_a_wall() -> void:
	_add_race()
	await _push_into_wall()
	_release(KEY_W)
	await _tap_reset()
	_assert_parked_at_start()


func test_r_resets_the_car_in_reverse() -> void:
	_add_race()
	_press(KEY_S)
	await wait_physics_frames(60)
	assert_lt(_car.speed, -50.0, "reversing before the reset")
	_release(KEY_S)
	await _tap_reset()
	_assert_parked_at_start()


func test_r_works_again_and_again() -> void:
	_add_race()
	for i in 5:
		_press(KEY_W)
		await wait_physics_frames(30)
		assert_gt(_car.global_position.distance_to(_start.origin), 10.0, "left the start")
		_release(KEY_W)
		await _tap_reset()
		_assert_parked_at_start()


func test_holding_w_through_a_reset_drives_off_again() -> void:
	_add_race()
	await _push_into_wall()
	await _tap_reset()
	assert_almost_eq(_car.global_position, _start.origin, Vector2(2, 2), "back at the start")
	await wait_physics_frames(60)
	_assert_drove_forward()


func test_holding_r_resets_only_once() -> void:
	_add_race()
	_press(KEY_W)
	await wait_physics_frames(30)
	_press(KEY_R)
	await wait_physics_frames(3)
	assert_almost_eq(_car.global_position, _start.origin, Vector2(2, 2), "back at the start")
	for i in 60:
		# The system repeats a held key.
		_send_key(KEY_R, true, true)
		await wait_physics_frames(1)
	_assert_drove_forward()


func _add_race() -> void:
	var race: Node = add_child_autofree(load("res://race/race.tscn").instantiate())
	_car = race.get_node(^"Cars/Car")
	_start = (race.get_node(^"Track/Starts/Start1") as Marker2D).global_transform


# Leaves the car nose-first in the outer wall below the start, with W held.
func _push_into_wall() -> void:
	_car.reset_to(Transform2D(PI / 2, _start.origin))
	_press(KEY_W)
	await wait_physics_frames(60)
	assert_gt(_car.get_slide_collision_count(), 0, "against a wall before the reset")


func _tap_reset() -> void:
	_press(KEY_R)
	await wait_physics_frames(3)
	_release(KEY_R)


func _assert_parked_at_start() -> void:
	assert_almost_eq(_car.global_position, _start.origin, Vector2(0.01, 0.01), "at the start")
	assert_almost_eq(_car.global_transform.x, _start.x, Vector2(0.001, 0.001), "facing the race")
	assert_eq(_car.speed, 0.0, "no speed left")
	assert_eq(_car.velocity, Vector2.ZERO, "no velocity left")


# After about a second of W from the start.
func _assert_drove_forward() -> void:
	# Position seen from the start marker: +X is the race direction.
	var moved := _start.affine_inverse() * _car.global_position
	assert_gt(moved.x, 50.0, "px forward")
	assert_almost_eq(moved.y, 0.0, 0.1, "px sideways")
	assert_gt(_car.speed, 0.0)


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
