extends GutTest
## Checks how the race scene is set up, how a race goes from its countdown to the
## results, and that every car starts on its own marker and returns there with R.

const RACE_SCENE := preload("res://race/race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const TICK := 1.0 / 60.0

var _race: Race
var _car: Car
var _start: Transform2D
var _held: Array[Key] = []


# These are global, so a key left down would leak into the next test.
func after_each() -> void:
	for key: Key in _held.duplicate():
		_release(key)
	get_tree().paused = false
	Engine.physics_ticks_per_second = 60


func test_car_starts_at_start1_facing_race_direction_clear_of_walls() -> void:
	var race: Node = add_child_autofree(RACE_SCENE.instantiate())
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


func test_two_cars_start_on_their_own_markers() -> void:
	var other := await _add_race_with_second_car(3.0)
	assert_eq(_start.origin, Vector2(400, 630), "the first place has not moved")
	_assert_parked_at(_car, _start)
	_assert_parked_at(other, _marker(2))


func test_a_turned_marker_turns_its_car() -> void:
	var race: Race = RACE_SCENE.instantiate()
	(race.get_node(^"Track/Starts/Start2") as Marker2D).rotation = PI / 2
	var other := _add_car_to(race)
	_place_race(race, 3.0)
	assert_almost_eq(other.global_transform.x, Vector2.DOWN, Vector2(0.001, 0.001))
	assert_almost_eq(_car.global_transform.x, Vector2.RIGHT, Vector2(0.001, 0.001))


func test_a_car_without_a_marker_is_an_error_and_stays_parked() -> void:
	await get_tree().physics_frame
	var race: Race = RACE_SCENE.instantiate()
	var second := _add_car_to(race)
	var third := _add_car_to(race, Vector2(300, 600))
	third.name = "Third"
	_place_race(race, 0.0)
	assert_push_error("Third stays parked: the track has start markers for only 2 of the 3 cars")
	_assert_parked_at(_car, _start)
	_assert_parked_at(second, _marker(2))

	for car: Car in [_car, second, third]:
		car.driver = null
		car.throttle = 1.0
	await _run_ticks(30)
	assert_gt(_car.speed, 0.0, "first car races")
	assert_gt(second.speed, 0.0, "second car races")
	third.throttle = 1.0
	_press(KEY_R)
	await _run_ticks(30)
	_race.end_race()
	await _run_ticks(1)
	assert_eq(third.position, Vector2(300, 600), "parked where it was")
	assert_push_error_count(1)


func test_a_car_added_after_the_start_never_drives() -> void:
	await _add_race_before_tick(0.5)
	var late := _add_car_to(_race, Vector2(300, 600))
	assert_push_error("add cars before the race enters the scene tree")
	for tick: int in 60:
		late.throttle = 1.0
		await _run_ticks(1)
	assert_eq(_race.state, Race.State.RUNNING)
	var later := _add_car_to(_race, Vector2(300, 660))
	assert_push_error("add cars before the race enters the scene tree")
	later.throttle = 1.0
	await _run_ticks(10)
	assert_eq(late.position, Vector2(300, 600), "added during the countdown")
	assert_eq(later.position, Vector2(300, 660), "added while racing")


func test_parked_cars_stay_put_inside_a_wall() -> void:
	await get_tree().physics_frame
	var race: Race = RACE_SCENE.instantiate()
	_add_car_to(race)
	# Left at the default place, which is inside the wall of the test oval.
	var extra := _add_car_to(race)
	_place_race(race, 0.0)
	var late := _add_car_to(race)
	assert_push_error("the track has start markers for only 2 of the 3 cars")
	assert_push_error("add cars before the race enters the scene tree")
	await _run_ticks(300)
	assert_eq(extra.position, Vector2.ZERO, "too many cars")
	assert_eq(late.position, Vector2.ZERO, "added late")


func test_race_put_back_into_the_tree_keeps_its_cars() -> void:
	await _add_race_before_tick()
	remove_child(_race)
	add_child(_race)
	_press(KEY_W)
	await _run_ticks(30)
	assert_gt(_car.speed, 0.0)


func test_countdown_takes_three_seconds_by_default() -> void:
	var race: Race = autofree(RACE_SCENE.instantiate())
	assert_eq(race.countdown_seconds, 3.0)


func test_countdown_holds_the_car_and_then_lets_it_go_at_once() -> void:
	await _add_race_before_tick(3.0)
	_press(KEY_W)
	_press(KEY_D)
	await _run_ticks(180)
	assert_eq(_race.state, Race.State.COUNTDOWN)
	assert_eq(_race.countdown_left, 0.0, "nothing left to count")
	assert_eq(_race.race_time, 0.0, "clock")
	_assert_parked_at_start()

	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RUNNING)
	assert_almost_eq(_race.race_time, TICK, 0.0001, "clock")
	assert_almost_eq(_car.speed, _car.stats.acceleration * TICK, 0.001, "speed")
	assert_gt(_car.global_position.x, _start.origin.x, "moved")


func test_countdown_holds_every_car() -> void:
	var other := await _add_race_with_second_car(0.5)
	# Has no driver, so its throttle is set directly.
	for tick: int in 30:
		other.throttle = 1.0
		await _run_ticks(1)
	_assert_parked_at(other, _marker(2))
	other.throttle = 1.0
	await _run_ticks(1)
	assert_gt(other.speed, 0.0, "let go")


func test_states_only_change_in_order() -> void:
	await _add_race_before_tick(0.5)
	var changes: Array[Race.State] = []
	_race.state_changed.connect(func(state: Race.State) -> void:
		assert_eq(_race.state, state, "already changed when the signal comes")
		changes.append(state))
	_race.end_race()
	assert_eq(_race.state, Race.State.COUNTDOWN, "cannot end before it starts")

	await _run_ticks(60)
	assert_eq(changes, [Race.State.RUNNING] as Array[Race.State])

	_race.end_race()
	_race.end_race()
	await _run_ticks(60)
	assert_eq(_race.state, Race.State.RESULTS)
	assert_eq(changes, [Race.State.RUNNING, Race.State.RESULTS] as Array[Race.State])


func test_clock_runs_only_while_running() -> void:
	await _add_race_before_tick(0.5)
	await _run_ticks(30)
	assert_eq(_race.race_time, 0.0, "during the countdown")
	await _run_ticks(90)
	assert_almost_eq(_race.race_time, 1.5, 0.0001, "after 90 ticks of racing")
	_race.end_race()
	await _run_ticks(30)
	assert_almost_eq(_race.race_time, 1.5, 0.0001, "in the results")


# Tests run at 60 frames per second, so these tick rates give a tick on every
# second frame, on every frame, and two ticks on each frame.
func test_same_drive_takes_the_same_time_with_other_ticks_per_frame() -> void:
	_press(KEY_W)
	var times: Array[float] = []
	for rate: int in [30, 60, 120]:
		Engine.physics_ticks_per_second = rate
		# Applies from the next frame.
		await get_tree().process_frame
		await _add_race_before_tick()
		while _car.global_position.x < _start.origin.x + 300.0 and _race.race_time < 5.0:
			await _run_ticks(1)
		times.append(_race.race_time)
		_race.queue_free()
	Engine.physics_ticks_per_second = 60
	await get_tree().process_frame
	# Up to one tick apart, because a drive ends on a whole tick.
	assert_almost_eq(times[0], times[1], 1.0 / 30, "30 and 60 ticks per second")
	assert_almost_eq(times[2], times[1], 1.0 / 60, "120 and 60 ticks per second")


func test_pausing_freezes_the_countdown_and_the_clock() -> void:
	await _add_race_before_tick(0.5)
	_press(KEY_W)
	await _run_ticks(15)
	await _pause_for_a_second()
	assert_almost_eq(_race.countdown_left, 0.25, 0.0001, "countdown")

	await _run_ticks(45)
	var speed := _car.speed
	await _pause_for_a_second()
	assert_almost_eq(_race.race_time, 0.5, 0.0001, "clock")
	assert_eq(_car.speed, speed, "car")


func test_car_rolls_to_a_stop_after_the_race() -> void:
	await _add_race_before_tick()
	_press(KEY_W)
	await _run_ticks(100)
	# The last commands before the end must not stick either.
	_press(KEY_S)
	_press(KEY_A)
	await _run_ticks(1)
	_race.end_race()
	var finish := _car.global_position
	var speed := _car.speed
	var angle := _car.rotation
	await _run_ticks(1)
	var slowdown := _car.stats.coast_drag * TICK
	assert_almost_eq(_car.speed, speed - slowdown, 0.001, "slows gently")

	await _run_ticks(180)
	assert_eq(_car.speed, 0.0, "stopped with keys held")
	assert_eq(_car.rotation, angle, "kept its direction")
	assert_gt(_car.global_position.x, finish.x + 100.0, "rolled on")
	assert_eq(_car.get_slide_collision_count(), 0, "clear of walls")


func test_r_during_the_countdown_does_not_start_the_car() -> void:
	await _add_race_before_tick(0.5)
	_press(KEY_W)
	_car.reset_to(_start.translated(Vector2(50, 0)))
	await _run_ticks(10)
	_press(KEY_R)
	await _run_ticks(20)
	assert_eq(_race.state, Race.State.COUNTDOWN)
	_assert_parked_at_start()
	await _run_ticks(1)
	assert_eq(_race.state, Race.State.RUNNING, "still starts on time")


func test_r_leaves_the_clock_running() -> void:
	await _add_race_before_tick()
	_press(KEY_W)
	await _run_ticks(30)
	_press(KEY_R)
	await _run_ticks(30)
	assert_almost_eq(_race.race_time, 1.0, 0.0001)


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


func test_r_returns_each_car_to_its_own_marker() -> void:
	var other := await _add_race_with_second_car(0.0)
	_press(KEY_W)
	other.throttle = 0.5
	other.steer = -0.2
	await _run_ticks(60)
	for car: Car in [_car, other]:
		assert_gt(car.global_position.distance_to(_start.origin), 50.0, "left the start")
	_release(KEY_W)
	other.throttle = 0.0
	await _run_ticks(1)
	_press(KEY_R)
	await _run_ticks(2)
	_assert_parked_at(_car, _start)
	_assert_parked_at(other, _marker(2))


func test_restart_puts_every_car_back_on_its_own_marker() -> void:
	var tree := get_tree()
	var other := await _add_race_with_second_car(0.0)
	# A restart loads the current scene again, which has to be below the root.
	_race.reparent(tree.root)
	tree.current_scene = _race
	_press(KEY_W)
	other.throttle = 1.0
	await _run_ticks(60)
	for car: Car in [_car, other]:
		assert_gt(car.global_position.distance_to(_start.origin), 50.0, "left the start")

	# The scene file has one car, so the second joins again as the race comes in.
	var add_second := func(node: Node) -> void:
		if node is Race:
			_add_car_to(node as Race)
	tree.node_added.connect(add_second)
	RaceRestart.restart(tree)
	await _run_ticks(3)
	tree.node_added.disconnect(add_second)

	_race = tree.current_scene as Race
	assert_not_null(_race, "a new race")
	if _race == null:
		return
	assert_eq(_race.state, Race.State.COUNTDOWN)
	var cars := _race.get_node(^"Cars").get_children()
	assert_eq(cars.size(), 2)
	for i: int in cars.size():
		_assert_parked_at(cars[i] as Car, _marker(i + 1))
	tree.root.remove_child(_race)
	_race.free()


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


# For tests that count ticks: the race's first one comes right after this.
func _add_race_before_tick(countdown_seconds := 0.0) -> void:
	await get_tree().physics_frame
	_add_race(countdown_seconds)


# Skips the countdown unless a test asks for one.
func _add_race(countdown_seconds := 0.0) -> void:
	_place_race(RACE_SCENE.instantiate(), countdown_seconds)


func _place_race(race: Race, countdown_seconds: float) -> void:
	race.countdown_seconds = countdown_seconds
	add_child_autofree(race)
	_race = race
	_car = race.get_node(^"Cars/Car")
	_start = (race.get_node(^"Track/Starts/Start1") as Marker2D).global_transform


# Like _add_race_before_tick(). Returns the second car, which has no driver.
func _add_race_with_second_car(countdown_seconds: float) -> Car:
	await get_tree().physics_frame
	var race: Race = RACE_SCENE.instantiate()
	var other := _add_car_to(race)
	_place_race(race, countdown_seconds)
	return other


func _add_car_to(race: Race, at := Vector2.ZERO) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.position = at
	race.get_node(^"Cars").add_child(car)
	return car


func _marker(number: int) -> Transform2D:
	return (_race.get_node("Track/Starts/Start%d" % number) as Marker2D).global_transform


# Lets exactly this many physics ticks pass, in simulated time. The signal comes
# just before the nodes run their tick, so call it only from there: after
# _add_race_before_tick(), or after another await of this signal.
func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _pause_for_a_second() -> void:
	get_tree().paused = true
	await _run_ticks(60)
	get_tree().paused = false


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
	_assert_parked_at(_car, _start)


func _assert_parked_at(car: Car, place: Transform2D) -> void:
	assert_almost_eq(car.global_position, place.origin, Vector2(0.01, 0.01), "on its marker")
	assert_almost_eq(car.global_transform.x, place.x, Vector2(0.001, 0.001), "facing the race")
	assert_eq(car.speed, 0.0, "no speed left")
	assert_eq(car.velocity, Vector2.ZERO, "no velocity left")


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
