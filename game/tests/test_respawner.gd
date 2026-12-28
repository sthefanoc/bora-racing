extends GutTest
## Checks when and where a car comes back after an explosion, and that an explosion never
## gains anything or confuses the race. test_car_health.gd checks what leads to one.

const VERSUS_SCENE := preload("res://race/versus.tscn")
const COMPUTER_SCENE := preload("res://race/computer_race.tscn")
const LAYOUTS: Array[PackedScene] = [
	preload("res://tracks/test_oval.tscn"), preload("res://tracks/switchback_track.tscn"),
]
const RaceSimulation := preload("res://tools/race_simulation.gd")
const TICKS := 60

var _race: Race
var _cars: Array[Car] = []
var _line: Path2D
var _length := 0.0


func after_each() -> void:
	get_tree().paused = false
	_press_reset(false)


# --- Time and place


func test_comes_back_after_a_second_a_bit_behind_on_the_line() -> void:
	for layout: PackedScene in LAYOUTS:
		await _add_race(layout)
		for share: float in [0.03, 0.2, 0.45, 0.7, 0.97] as Array[float]:
			for side: float in [-45.0, 45.0] as Array[float]:
				var offset := share * _length
				_cars[0].reset_to(_on_line(offset) * Transform2D(2.5, Vector2(0, side)))
				_cars[1].reset_to(_on_line(offset + _length / 2.0))
				await _run_ticks(1)
				var place := _place_of(_cars[0])
				var ticks := await _explode(_cars[0])
				assert_eq(ticks, TICKS, "gone for a second")
				assert_almost_eq(_way_from(_place_of(_cars[0]), place), 30.0, 1.0)
				var spot := _on_line(place - 30.0)
				assert_almost_eq(_cars[0].global_position, spot.origin, Vector2.ONE)
				assert_almost_eq(angle_difference(
						_cars[0].global_rotation, spot.get_rotation()), 0.0, 0.01)
		_race.free()


func test_stays_before_the_gate_that_comes_next() -> void:
	for layout: PackedScene in LAYOUTS:
		await _add_race(layout)
		_cars[1].remove_from_group(&"cars")
		var gates := _race.get_node(^"Track/Gates").get_children()
		for index: int in gates.size():
			var gate: Gate = gates[index]
			assert_eq(_race.get_next_gate(_cars[0]), index)
			var at_gate := _line.curve.get_closest_offset(_line.to_local(gate.global_position))
			# Past it without a crossing, because a reset is none.
			_cars[0].reset_to(_on_line(at_gate + 5.0))
			await _run_ticks(2)
			await _explode(_cars[0])
			assert_almost_eq(_way_from(_place_of(_cars[0]), at_gate), 25.0, 6.0)
			assert_eq(_race.get_next_gate(_cars[0]), index, "not a crossing")
			_cars[0].throttle = 1.0
			await _run_ticks(60)
			assert_eq(_race.get_next_gate(_cars[0]), (index + 1) % gates.size(), "can still pass")
			_cars[0].throttle = 0.0
		assert_eq(_race.get_laps(_cars[0]), 1)
		_race.free()


func test_never_gets_closer_to_the_finish() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 145
	for layout: PackedScene in LAYOUTS:
		await _add_race(layout)
		var standings: Standings = _race.get_node(^"Standings")
		_cars[1].remove_from_group(&"cars")
		for i: int in 25:
			_cars[0].reset_to(_on_line(random.randf() * _length)
					* Transform2D(random.randf() * TAU, Vector2(0, random.randf_range(-50, 50))))
			await _run_ticks(1)
			var before := standings._get_distance_left(_cars[0])
			await _explode(_cars[0])
			assert_gt(standings._get_distance_left(_cars[0]), before + 10.0)
		_race.free()


# --- Other cars


func test_comes_back_behind_a_car_that_stands_there() -> void:
	await _add_race(LAYOUTS[0])
	_cars[0].reset_to(_on_line(500.0))
	_cars[1].reset_to(_on_line(1000.0))
	await _run_ticks(1)
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(3)
	_cars[1].reset_to(_on_line(470.0))
	await _wait_for(_cars[0])
	assert_almost_eq(_place_of(_cars[0]), 430.0, 2.0)


func test_comes_back_beside_a_car_that_is_far_to_the_side() -> void:
	await _add_race(LAYOUTS[0])
	for side: float in [-45.0, 45.0] as Array[float]:
		_cars[0].reset_to(_on_line(500.0))
		_cars[1].reset_to(_on_line(470.0) * Transform2D(0.0, Vector2(0, side)))
		await _run_ticks(1)
		assert_eq(await _explode(_cars[0]), TICKS)
		assert_almost_eq(_place_of(_cars[0]), 470.0, 2.0)


func test_waits_for_a_car_that_is_about_to_pass() -> void:
	await _add_race(LAYOUTS[0])
	_cars[0].reset_to(_on_line(700.0))
	_cars[1].reset_to(_on_line(1500.0))
	await _run_ticks(1)
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(TICKS - 5)
	_cars[1].reset_to(_on_line(450.0))
	_cars[1].speed = 300.0
	_cars[1].throttle = 0.9
	var ticks := await _wait_for(_cars[0])
	assert_between(ticks, 20, 60, "longer than the rest of the second")
	assert_between(_place_of(_cars[0]), 589.0, 671.0, "still close")
	assert_gt(_place_of(_cars[1]), _place_of(_cars[0]) + 30.0, "has passed")


# Not possible with two cars, but nobody may ever be put on top of another one.
func test_waits_until_there_is_a_free_place() -> void:
	await _add_race(LAYOUTS[0])
	_cars[1].reset_to(_on_line(1500.0))
	_cars[0].reset_to(_on_line(600.0))
	await _run_ticks(1)
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(3)
	var blockers: Array[Car] = []
	for i: int in 12:
		var car: Car = (load("res://car/car.tscn") as PackedScene).instantiate()
		car.transform = _on_line(600.0 - 40.0 * i)
		add_child_autofree(car)
		blockers.append(car)
	await _run_ticks(4 * TICKS)
	assert_true(CarHealth.of(_cars[0]).is_exploded)
	# One of the places farther back, which it takes only after a while.
	blockers[7].free()
	blockers[8].free()
	await _wait_for(_cars[0])
	assert_between(_place_of(_cars[0]), 600.0 - 40.0 * 9, 600.0 - 40.0 * 6)


func test_two_that_explode_together_come_back_apart() -> void:
	await _add_race(LAYOUTS[1])
	for i: int in 2:
		_cars[i].reset_to(_on_line(500.0) * Transform2D(0.0, Vector2(0, 40 * i - 20)))
	await _run_ticks(1)
	for car: Car in _cars:
		CarHealth.of(car).take_damage(500.0)
	await _wait_for(_cars[0])
	await _wait_for(_cars[1])
	assert_gt(_cars[0].global_position.distance_to(_cars[1].global_position), 31.0)


func test_a_computer_does_not_avoid_an_exploded_car() -> void:
	await get_tree().physics_frame
	_place(COMPUTER_SCENE.instantiate() as Race, LAYOUTS[0])
	_cars[0].driver = null
	await _run_ticks(1)
	var driver: ComputerDriver = _cars[1].driver
	_cars[0].reset_to(_on_line(600.0))
	_cars[1].reset_to(_on_line(480.0))
	_cars[1].speed = 200.0
	await _run_ticks(10)
	assert_ne(driver._side, 0.0, "makes way")
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(25)
	assert_almost_eq(driver._side, 0.0, 1.0)


# --- The race goes on as it should


func test_a_car_that_finishes_with_its_last_hit_has_finished() -> void:
	await _add_race(LAYOUTS[0])
	var gates := _race.get_node(^"Track/Gates").get_children()
	for i: int in 3 * gates.size() - 1:
		(gates[i % gates.size()] as Gate).crossed.emit(_cars[0], 0.0)
	var finish: Gate = gates[-1]
	_cars[0].reset_to(finish.global_transform.translated_local(Vector2(-8, 0)))
	_cars[0].speed = 350.0
	_cars[0].throttle = 1.0
	# The gates take the first tick for a part of the reset.
	await _run_ticks(1)
	CarHealth.of(_cars[0]).health = 0.0
	await _run_ticks(2)
	assert_eq(_race.get_laps(_cars[0]), 3)
	assert_false(CarHealth.of(_cars[0]).is_exploded)
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(TICKS)
	assert_false(CarHealth.of(_cars[0]).is_exploded, "nor later")


func test_a_gate_crossed_in_the_tick_of_the_explosion_counts() -> void:
	await _add_race(LAYOUTS[0])
	var gate: Gate = _race.get_node(^"Track/Gates").get_child(0)
	_cars[0].reset_to(gate.global_transform.translated_local(Vector2(-8, 0)))
	_cars[0].speed = 350.0
	_cars[0].throttle = 1.0
	# The gates take the first tick for a part of the reset.
	await _run_ticks(1)
	CarHealth.of(_cars[0]).health = 0.0
	await _run_ticks(2)
	assert_true(CarHealth.of(_cars[0]).is_exploded)
	assert_eq(_race.get_next_gate(_cars[0]), 1)
	await _wait_for(_cars[0])
	assert_eq(_race.get_next_gate(_cars[0]), 1)


func test_r_neither_heals_nor_stops_an_explosion() -> void:
	await _add_race(LAYOUTS[0])
	CarHealth.of(_cars[0]).take_damage(40.0)
	_cars[1].reset_to(_on_line(900.0))
	await _run_ticks(2)
	CarHealth.of(_cars[1]).take_damage(500.0)
	await _run_ticks(1)
	_press_reset(true)
	await _run_ticks(3)
	_press_reset(false)
	assert_eq(CarHealth.of(_cars[0]).health, 60.0)
	assert_true(CarHealth.of(_cars[1]).is_exploded)
	assert_false(_cars[1].visible)
	var ticks := await _wait_for(_cars[1])
	assert_between(ticks, TICKS - 6, TICKS)
	var start: Marker2D = _race.get_node(^"Track/Starts/Start2")
	assert_lt(_cars[1].global_position.distance_to(start.global_position), 120.0, "at the start")


func test_a_pause_stops_the_time() -> void:
	await _add_race(LAYOUTS[0])
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(30)
	get_tree().paused = true
	await _run_ticks(3 * TICKS)
	assert_true(CarHealth.of(_cars[0]).is_exploded)
	get_tree().paused = false
	assert_between(await _wait_for(_cars[0]), 28, 34)


func test_the_race_can_end_during_an_explosion() -> void:
	await _add_race(LAYOUTS[0])
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(10)
	_race.end_race()
	await _wait_for(_cars[0])
	_cars[0].throttle = 1.0
	await _run_ticks(20)
	assert_eq(_cars[0].speed, 0.0, "it is back, but the race is over")


func test_another_car_that_finishes_does_not_bring_it_back() -> void:
	await _add_race(LAYOUTS[0])
	_cars[0].reset_to(_on_line(900.0))
	await _run_ticks(1)
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(5)
	_cars[0].throttle = 1.0
	for lap: int in 3:
		for gate: Gate in _race.get_node(^"Track/Gates").get_children():
			gate.crossed.emit(_cars[1], 0.0)
	var place := _cars[0].global_position
	await _run_ticks(30)
	assert_eq(_cars[0].global_position, place)
	assert_eq(_race.state, Race.State.RUNNING)


func test_a_new_race_begins_with_whole_cars() -> void:
	var scene_before := get_tree().current_scene
	_race = VERSUS_SCENE.instantiate()
	_race.countdown_seconds = 0.0
	get_tree().root.add_child(_race)
	get_tree().current_scene = _race
	await _run_ticks(3)
	CarHealth.of(_race.get_cars()[0]).take_damage(500.0)
	CarHealth.of(_race.get_cars()[1]).take_damage(30.0)
	await _run_ticks(10)
	RaceRestart.restart(get_tree())
	await get_tree().scene_changed
	_race = get_tree().current_scene as Race
	await _run_ticks(3)
	for car: Car in _race.get_cars():
		assert_eq(CarHealth.of(car).health, 100.0)
		assert_true(car.visible)
	_race.free()
	get_tree().current_scene = scene_before


func test_the_explosion_disappears_by_itself() -> void:
	await _add_race(LAYOUTS[0])
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(5)
	var respawner := _race.get_node(^"Respawner")
	assert_eq(respawner.get_child_count(), 1)
	assert_almost_eq((respawner.get_child(0) as Explosion).global_position,
			_cars[0].global_position, Vector2.ONE)
	for frame: int in 200:
		await get_tree().process_frame
		if respawner.get_child_count() == 0:
			break
	assert_eq(respawner.get_child_count(), 0)


# --- Whole races


## Loses all health again and again.
class FragileDriver extends RaceSimulation.WatchedDriver:
	## The most health of each car, by its name. Outlives the driver.
	var healths: Dictionary[StringName, float] = {}
	var _ticks := 0

	func drive(car: Car) -> void:
		super(car)
		_ticks += 1
		healths[car.name] = CarHealth.of(car).get_most()
		if _ticks % 150 == 0:
			CarHealth.of(car).take_damage(1000.0)


func test_computer_cars_finish_after_many_explosions() -> void:
	for layout: PackedScene in LAYOUTS:
		var simulation := RaceSimulation.new()
		simulation.layout = layout
		simulation.car_count = 4
		var healths: Dictionary[StringName, float] = {}
		simulation.make_driver = func() -> FragileDriver:
			var driver := FragileDriver.new()
			driver.healths = healths
			return driver
		var outcome := await simulation.run(self)
		assert_eq(outcome.troubles, [] as Array[String])
		for entry: RaceSimulation.Entry in outcome.entries:
			assert_gt(entry.explosions, 8)
			assert_eq(entry.lap_times.size(), 3)
			assert_almost_eq(healths[StringName(entry.name)],
					100.0 * entry.level.health_factor, 0.001, "the health of its level")


# --- Helpers


## Adds a race of two cars without drivers that has just begun.
func _add_race(layout: PackedScene) -> void:
	await get_tree().physics_frame
	var race: Race = VERSUS_SCENE.instantiate()
	for car: Car in race.get_node(^"Cars").get_children():
		car.driver = null
	_place(race, layout)
	await _run_ticks(2)


func _place(race: Race, layout: PackedScene) -> void:
	_race = race
	_race.countdown_seconds = 0.0
	CareerRace.put_on_track(_race, layout)
	add_child_autofree(_race)
	_cars = _race.get_cars()
	_line = _race.get_node(^"Track/RacingLine")
	_length = _line.curve.get_baked_length()


## Lets [param car] explode and returns after how many ticks it was back.
func _explode(car: Car) -> int:
	CarHealth.of(car).protected_for = 0.0
	CarHealth.of(car).take_damage(500.0)
	for tick: int in 3:
		await _run_ticks(1)
		if CarHealth.of(car).is_exploded:
			return await _wait_for(car)
	fail_test("did not explode")
	return 0


func _wait_for(car: Car) -> int:
	for tick: int in 10 * TICKS:
		if not CarHealth.of(car).is_exploded:
			return tick
		await _run_ticks(1)
	fail_test("did not come back")
	return 0


func _on_line(offset: float) -> Transform2D:
	return _line.global_transform * _line.curve.sample_baked_with_rotation(
			fposmod(offset, _length))


func _place_of(car: Car) -> float:
	return _line.curve.get_closest_offset(_line.to_local(car.global_position))


## Returns how far it is from one place to the other, in px along the line.
func _way_from(from: float, to: float) -> float:
	return wrapf(to - from, -_length / 2.0, _length / 2.0)


func _press_reset(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
