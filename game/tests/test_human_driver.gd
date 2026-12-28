extends GutTest
## Checks the Input Map keys and that [HumanDriver] turns them into commands.

const CAR_SCENE := preload("res://car/car.tscn")
const KEYS: Dictionary[StringName, Key] = {
	&"p1_accelerate": KEY_W,
	&"p1_brake": KEY_S,
	&"p1_left": KEY_A,
	&"p1_right": KEY_D,
	&"p1_boost": KEY_Q,
	&"p2_accelerate": KEY_UP,
	&"p2_brake": KEY_DOWN,
	&"p2_left": KEY_LEFT,
	&"p2_right": KEY_RIGHT,
	&"p2_boost": KEY_COMMA,
	&"pause": KEY_ESCAPE,
	&"dev_reset": KEY_R,
	&"dev_overlay": KEY_F3,
}

var _car: Car
var _driver: HumanDriver
var _held: Array[Key] = []


func before_each() -> void:
	_driver = HumanDriver.new()
	add_child_autofree(_driver)
	_car = CAR_SCENE.instantiate()
	_car.driver = _driver
	add_child_autofree(_car)


# Input is global, so a key left down would leak into the next test.
func after_each() -> void:
	for key: Key in _held.duplicate():
		_release(key)


func _press(key: Key) -> void:
	_held.append(key)
	_send_key(key, true)


func _release(key: Key) -> void:
	_held.erase(key)
	_send_key(key, false)


func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _assert_commands(steer: float, throttle: float, brake: float, text: String) -> void:
	_driver.drive(_car)
	assert_eq(_car.steer, steer, "steer: " + text)
	assert_eq(_car.throttle, throttle, "throttle: " + text)
	assert_eq(_car.brake, brake, "brake: " + text)


func test_each_key_drives_only_its_action() -> void:
	for pressed_action: StringName in KEYS:
		_press(KEYS[pressed_action])
		for action: StringName in KEYS:
			assert_eq(Input.is_action_pressed(action), action == pressed_action,
					"%s while the %s key is down" % [action, pressed_action])
		_release(KEYS[pressed_action])
		assert_false(Input.is_action_pressed(pressed_action), "%s released" % pressed_action)


func test_keys_are_bound_by_position() -> void:
	for action: StringName in KEYS:
		# test_controllers.gd covers the controller events.
		var keys := InputMap.action_get_events(action).filter(
				func(event: InputEvent) -> bool: return event is InputEventKey)
		assert_eq(keys.size(), 1, "%s has one key" % action)
		for key: InputEventKey in keys:
			assert_eq(key.physical_keycode, KEYS[action], "%s position" % action)
			assert_eq(key.keycode, KEY_NONE, "%s ignores the key label" % action)


func test_each_driving_key_sets_its_command() -> void:
	_assert_commands(0.0, 0.0, 0.0, "nothing held")
	_press(KEY_W)
	_assert_commands(0.0, 1.0, 0.0, "W")
	_release(KEY_W)
	_press(KEY_S)
	_assert_commands(0.0, 0.0, 1.0, "S")
	_release(KEY_S)
	_press(KEY_A)
	_assert_commands(-1.0, 0.0, 0.0, "A")
	_release(KEY_A)
	_press(KEY_D)
	_assert_commands(1.0, 0.0, 0.0, "D")
	_release(KEY_D)
	_assert_commands(0.0, 0.0, 0.0, "all released")


func test_opposite_steering_keys_cancel() -> void:
	_press(KEY_A)
	_press(KEY_D)
	_assert_commands(0.0, 0.0, 0.0, "A and D")
	_release(KEY_A)
	_assert_commands(1.0, 0.0, 0.0, "D still held")


func test_pedals_and_steering_combine() -> void:
	_press(KEY_W)
	_press(KEY_S)
	_press(KEY_A)
	_assert_commands(-1.0, 1.0, 1.0, "W, S and A")


func test_analog_strength_is_kept() -> void:
	Input.action_press(&"p1_right", 0.5)
	Input.action_press(&"p1_accelerate", 0.25)
	Input.action_press(&"p1_brake", 0.75)
	_assert_commands(0.5, 0.25, 0.75, "partly pressed")
	Input.action_release(&"p1_right")
	Input.action_release(&"p1_accelerate")
	Input.action_release(&"p1_brake")


func test_each_press_uses_one_charge_however_long_it_is_held() -> void:
	CarCharge.of(_car).begin()
	for press: int in 2:
		CarCharge.of(_car).gain()
		CarCharge.of(_car).gain()
		_car.speed = 200.0
		_press(KEY_Q)
		await wait_physics_frames(2)
		assert_true(_car.is_boosting())
		assert_eq(CarCharge.of(_car).amount, 1)
		# Longer than a boost, but the key is still down.
		await wait_physics_frames(50)
		assert_false(_car.is_boosting())
		_release(KEY_Q)
		await wait_physics_frames(10)
		assert_eq(CarCharge.of(_car).amount, 1)
		CarCharge.of(_car).spend()


func test_action_prefix_selects_the_player() -> void:
	var actions: Array[StringName] = [
		&"test_accelerate", &"test_brake", &"test_left", &"test_right", &"test_boost",
	]
	for action: StringName in actions:
		InputMap.add_action(action)
	_driver.action_prefix = "test"
	_press(KEY_W)
	_press(KEY_D)
	Input.action_press(&"test_left")
	Input.action_press(&"test_brake")
	_assert_commands(-1.0, 0.0, 1.0, "only the test player's actions count")
	for action: StringName in actions:
		Input.action_release(action)
		InputMap.erase_action(action)


func test_car_gets_the_commands_during_physics() -> void:
	_press(KEY_W)
	_press(KEY_D)
	await wait_physics_frames(2)
	assert_eq(_car.throttle, 1.0)
	assert_eq(_car.steer, 1.0)
