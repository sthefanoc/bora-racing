extends GutTest
## Checks how the race scene is set up.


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
	var race: Node = add_child_autofree(load("res://race/race.tscn").instantiate())
	var car: Car = race.get_node(^"Cars/Car")
	var start: Transform2D = (race.get_node(^"Track/Starts/Start1") as Marker2D).global_transform
	await wait_physics_frames(10)
	assert_almost_eq(car.global_position, start.origin, Vector2(0.01, 0.01), "waits for a key")

	_send_key(KEY_W, true)
	await wait_physics_frames(60)
	_send_key(KEY_W, false)

	# Position seen from the start marker: +X is the race direction.
	var moved := start.affine_inverse() * car.global_position
	assert_gt(moved.x, 50.0, "px forward after one second")
	assert_almost_eq(moved.y, 0.0, 0.1, "px sideways")
	assert_gt(car.speed, 0.0)


# Goes through the Input Map like a real key press.
func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
