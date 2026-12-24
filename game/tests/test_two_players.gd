extends GutTest
## Two people drive two cars in the real race with one keyboard. The game itself has
## one car until BR-042, so these tests add the second.

const RACE_SCENE := preload("res://race/race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
## In the order accelerate, brake, left, right.
const KEYS: Dictionary[String, Array] = {
	"p1": [KEY_W, KEY_S, KEY_A, KEY_D],
	"p2": [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT],
}

var _race: Race
var _car_1: Car
var _car_2: Car
var _held: Array[Key] = []


func before_each() -> void:
	# The first tick of the race comes right after this.
	await get_tree().physics_frame
	_race = RACE_SCENE.instantiate()
	_race.countdown_seconds = 0.0
	_car_1 = _race.get_node(^"Cars/Car")
	_car_2 = CAR_SCENE.instantiate()
	var driver := HumanDriver.new()
	driver.action_prefix = "p2"
	_car_2.add_child(driver)
	_car_2.driver = driver
	# Before the race enters the tree, or the car would not take part.
	_race.get_node(^"Cars").add_child(_car_2)
	add_child_autofree(_race)


# Input is global, so a key left down would leak into the next test.
func after_each() -> void:
	_hold([])


func test_every_combination_of_the_eight_keys() -> void:
	var all: Array = KEYS["p1"] + KEYS["p2"]
	for combination: int in 1 << all.size():
		var keys: Array[Key] = []
		for i: int in all.size():
			if combination & (1 << i):
				keys.append(all[i])
		_hold(keys)
		_car_1.driver.drive(_car_1)
		_car_2.driver.drive(_car_2)
		var commands := [_commands(_car_1), _commands(_car_2)]
		var expected := [_expected("p1"), _expected("p2")]
		if commands != expected:
			assert_eq(commands, expected, "holding %s" % _names(keys))
			return
	assert_eq(_held.size(), 8, "ended with all eight keys down")


func test_opposite_inputs_drive_the_cars_apart() -> void:
	_hold([KEY_W, KEY_A, KEY_DOWN, KEY_LEFT])
	await _run_ticks(20)
	assert_gt(_car_1.speed, 50.0, "player 1 accelerates")
	assert_lt(_car_2.speed, -50.0, "player 2 reverses")
	# In reverse the nose swings the other way.
	assert_lt(_car_1.rotation, -0.1, "player 1 turns left")
	assert_gt(_car_2.rotation, 0.1, "player 2 backs up to the left")


func test_one_player_does_not_move_the_other_car() -> void:
	for prefix: String in KEYS:
		var other := _car_2 if prefix == "p1" else _car_1
		var start := other.global_position
		for key: Key in KEYS[prefix]:
			_hold([key])
			await _run_ticks(10)
			assert_eq(_commands(other), [0.0, 0.0, 0.0], "only %s" % _names([key]))
		assert_eq(other.global_position, start, "%s drove alone" % prefix)
		_hold([])
		await _run_ticks(60)
		assert_eq([_car_1.speed, _car_2.speed], [0.0, 0.0], "both stand still")


func test_swapping_the_drivers_swaps_the_players() -> void:
	_hold([KEY_W, KEY_DOWN])
	await _run_ticks(10)
	assert_eq([_commands(_car_1), _commands(_car_2)], [[0.0, 1.0, 0.0], [0.0, 0.0, 1.0]])
	var driver := _car_1.driver
	_car_1.driver = _car_2.driver
	_car_2.driver = driver
	await _run_ticks(30)
	assert_eq([_commands(_car_1), _commands(_car_2)], [[0.0, 0.0, 1.0], [0.0, 1.0, 0.0]])
	assert_lt(_car_1.speed, 0.0, "player 2 reverses the first car")
	assert_gt(_car_2.speed, 0.0, "player 1 drives the second car")


func test_changing_the_prefixes_swaps_the_players_too() -> void:
	(_car_1.driver as HumanDriver).action_prefix = "p2"
	(_car_2.driver as HumanDriver).action_prefix = "p1"
	_hold([KEY_W, KEY_A, KEY_DOWN, KEY_RIGHT])
	await _run_ticks(2)
	assert_eq([_commands(_car_1), _commands(_car_2)], [[1.0, 0.0, 1.0], [-1.0, 1.0, 0.0]])


func test_losing_the_window_focus_lets_go_of_all_keys() -> void:
	_hold([KEY_W, KEY_A, KEY_UP, KEY_RIGHT])
	await _run_ticks(10)
	assert_eq([_commands(_car_1), _commands(_car_2)], [[-1.0, 1.0, 0.0], [1.0, 1.0, 0.0]])
	# To the tree itself, as the operating system does. It is what releases the keys.
	get_tree().notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _run_ticks(2)
	get_tree().notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq([_commands(_car_1), _commands(_car_2)], [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]])


## Returns steer, throttle and brake.
func _commands(car: Car) -> Array[float]:
	return [car.steer, car.throttle, car.brake]


## Returns the commands of a player for the keys that are down.
func _expected(prefix: String) -> Array[float]:
	var down := KEYS[prefix].map(func(key: Key) -> float: return 1.0 if key in _held else 0.0)
	return [down[3] - down[2], down[0], down[1]]


func _names(keys: Array[Key]) -> String:
	return " + ".join(keys.map(OS.get_keycode_string))


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## Presses and releases keys until exactly [param keys] are down.
func _hold(keys: Array[Key]) -> void:
	for key: Key in _held:
		if key not in keys:
			_send_key(key, false)
	for key: Key in keys:
		if key not in _held:
			_send_key(key, true)
	_held = keys


# Real key events carry both codes: ours are bound by position, Godot's own ui_
# actions by label.
func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
