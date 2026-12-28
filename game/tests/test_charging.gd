extends GutTest
## Drives cars over the charging strips of both tracks: when they give a charge, and in which
## races they are there at all.

const TIME_TRIAL := preload("res://race/race.tscn")
const VERSUS := preload("res://race/versus.tscn")
const COMPUTER := preload("res://race/computer_race.tscn")
const TRACKS: Array[PackedScene] = [
	preload("res://tracks/test_oval.tscn"), preload("res://tracks/switchback_track.tscn"),
]
## Where a car can drive on the strip, in px beside its middle: from edge to edge.
const LANES: Array[float] = [-20.0, 0.0, 15.0]


## Drives straight ahead at its speed.
class Coaster extends Driver:
	func drive(car: Car) -> void:
		car.throttle = 1.0


var _race: Race
var _cars: Array[Car] = []
var _strip: ChargingStrip


func after_each() -> void:
	CareerRace._chosen = null
	_send_reset(false)


func test_one_charge_per_lap_wherever_the_car_touches_the_strip() -> void:
	for track: PackedScene in TRACKS:
		for lane: float in LANES + [-_edge_of(track)]:
			await _add_race(VERSUS, track)
			await _cross(_cars[0], lane)
			assert_eq(_charges(), [1, 0], "lane %s" % lane)
			for again: int in 3:
				await _cross(_cars[0], lane)
			assert_eq(_charges(), [1, 0], "crossing again in the same lap")
			_race.free()


func test_the_other_way_around_or_beside_the_strip_gives_nothing() -> void:
	for track: PackedScene in TRACKS:
		await _add_race(VERSUS, track)
		await _cross(_cars[0], 0.0, -1.0)
		assert_eq(_charges(), [0, 0], "against the race direction")
		var line: Path2D = _race.get_node(^"Track/RacingLine")
		var local := line.to_local(_strip.global_position)
		var middle := line.to_global(line.curve.get_closest_point(local))
		await _cross(_cars[0], _strip.to_local(middle).y)
		assert_eq(_charges(), [0, 0], "along the middle of the road")
		_race.free()


func test_reversing_over_the_strip_and_back_gives_one() -> void:
	await _add_race(VERSUS, TRACKS[0])
	for i: int in 4:
		await _cross(_cars[0], 0.0, 1.0 if i % 2 == 0 else -1.0)
	assert_eq(_charges(), [1, 0])


func test_every_lap_gives_another_until_the_car_is_full() -> void:
	await _add_race(VERSUS, TRACKS[1])
	_race.lap_count = 6
	var expected: Array[int] = [1, 2, 2]
	for charges: int in expected:
		await _cross(_cars[1], 0.0)
		assert_eq(_charges(), [0, charges])
		_report_lap(_cars[1])
	# Room again, and the full car has not lost the charge of its lap.
	await _cross(_cars[1], 0.0)
	assert_eq(_charges(), [0, 2])
	CarCharge.of(_cars[1]).spend()
	await _cross(_cars[1], 0.0)
	assert_eq(_charges(), [0, 2])
	CarCharge.of(_cars[1]).spend()
	await _cross(_cars[1], 0.0)
	assert_eq(_charges(), [0, 1], "but now it has had it")


func test_both_cars_get_their_own() -> void:
	await _add_race(VERSUS, TRACKS[0])
	_put_before_strip(_cars[0], -14.0)
	_put_before_strip(_cars[1], 14.0)
	await _run_ticks(20)
	assert_eq(_charges(), [1, 1])


func test_a_reset_keeps_the_charge_and_gives_no_second_one() -> void:
	await _add_race(VERSUS, TRACKS[0])
	await _cross(_cars[0], 0.0)
	_send_reset(true)
	await _run_ticks(3)
	assert_eq(_charges(), [1, 0])
	await _cross(_cars[0], 0.0)
	assert_eq(_charges(), [1, 0])


func test_an_explosion_keeps_the_charge_and_gives_no_second_one() -> void:
	for track: PackedScene in TRACKS:
		await _add_race(VERSUS, track)
		await _cross(_cars[0], 0.0)
		# On the strip, so that the car comes back before it.
		_put_before_strip(_cars[0], 0.0, 2.0)
		CarHealth.of(_cars[0]).protected_for = 0.0
		CarHealth.of(_cars[0]).take_damage(1000.0)
		await _run_ticks(3)
		assert_true(CarHealth.of(_cars[0]).is_exploded)
		await _run_ticks(70)
		assert_false(CarHealth.of(_cars[0]).is_exploded)
		assert_eq(_charges(), [1, 0], "kept")
		await _cross(_cars[0], 0.0)
		assert_eq(_charges(), [1, 0])
		_race.free()


func test_no_charge_before_the_start_or_after_the_finish() -> void:
	await _add_race(VERSUS, TRACKS[0], 30.0)
	_cars[0].speed = 300.0
	await _cross(_cars[0], 0.0)
	assert_eq(_charges(), [0, 0], "countdown")
	_race.free()
	await _add_race(VERSUS, TRACKS[0])
	for lap: int in Race.LAP_COUNT:
		_report_lap(_cars[0])
	assert_false(_cars[0].controls_enabled)
	await _cross(_cars[0], 0.0)
	assert_eq(_charges(), [0, 0], "rolling to a stop")


func test_a_restart_begins_without_charges() -> void:
	get_tree().change_scene_to_packed(VERSUS)
	await get_tree().scene_changed
	for restart: bool in [false, true]:
		if restart:
			RaceRestart.restart(get_tree())
			await get_tree().scene_changed
		_use(get_tree().current_scene as Race)
		assert_eq(_charges(), [0, 0])
		_race.countdown_left = 0.0
		await _run_ticks(3)
		await _cross(_cars[0], 0.0)
		assert_eq(_charges(), [1, 0], "also in the first lap after a restart")
	get_tree().root.remove_child(_race)
	_race.free()


func test_the_time_trial_has_no_strips_and_no_charges() -> void:
	for track: PackedScene in TRACKS:
		await _add_race(TIME_TRIAL, track)
		assert_false(_strip.is_visible_in_tree())
		await _cross(_cars[0], 0.0)
		assert_eq(_charges(), [0])
		assert_false(CarCharge.of(_cars[0]).is_on)
		assert_false((_race.get_node(^"HUD/Charge1") as Control).visible)
		_race.free()


func test_the_computer_drives_over_a_strip_as_if_it_was_not_there() -> void:
	await _add_race(COMPUTER, TRACKS[0])
	assert_true(_strip.is_visible_in_tree())
	await _cross(_cars[0], 0.0)
	await _cross(_cars[1], 0.0)
	assert_eq(_charges(), [1, 0])
	assert_true((_race.get_node(^"HUD/Charge1") as Control).visible)
	assert_false((_race.get_node(^"HUD/Charge2") as Control).visible, "it has none to show")


func test_the_first_event_of_each_cup_is_a_clean_race() -> void:
	for cup: CareerCup in CareerEvents.CUPS:
		for event: CareerEvent in cup.events:
			CareerRace._chosen = event
			await get_tree().physics_frame
			var race: Race = (load("res://career/career_race.tscn") as PackedScene).instantiate()
			race.countdown_seconds = 0.0
			add_child_autofree(race)
			_use(race)
			var is_clean := event == cup.events[0]
			assert_eq(_strip.is_visible_in_tree(), not is_clean, event.title)
			assert_eq(CarCharge.of(_cars[0]).is_on, not is_clean, event.title)
			await _run_ticks(1)
			await _cross(_cars[0], 0.0)
			assert_eq(_charges(), [0 if is_clean else 1, 0], event.title)
			race.free()


func test_a_charge_is_told_at_the_car_and_then_forgotten() -> void:
	await _add_race(VERSUS, TRACKS[0])
	await _cross(_cars[0], 0.0)
	var charging := _race.get_node(^"Charging")
	assert_eq(charging.get_child_count(), 1)
	var notice: ChargeNotice = charging.get_child(0)
	assert_eq(notice.color, Player.of(_cars[0]).color)
	assert_lt(notice.position.distance_to(_strip.global_position), 60.0)
	await _run_ticks(70)
	assert_eq(charging.get_child_count(), 0)


func _add_race(mode: PackedScene, track: PackedScene, countdown := 0.0) -> void:
	await get_tree().physics_frame
	var race: Race = mode.instantiate()
	CareerRace.put_on_track(race, track)
	race.countdown_seconds = countdown
	add_child_autofree(race)
	_use(race)
	await _run_ticks(1)


func _use(race: Race) -> void:
	_race = race
	_cars = race.get_cars()
	_strip = race.get_node(^"Track/Strips").get_child(0)


## Lets [param car] drive over the line of the strip, [param lane] px beside its middle.
func _cross(car: Car, lane: float, direction := 1.0) -> void:
	_put_before_strip(car, lane, 20.0, direction)
	await _run_ticks(20)


func _put_before_strip(car: Car, lane: float, distance := 20.0, direction := 1.0) -> void:
	if not car.driver is Coaster:
		var coaster := Coaster.new()
		car.add_child(coaster)
		car.driver = coaster
	var turn := 0.0 if direction > 0.0 else PI
	car.reset_to(_strip.global_transform
			* Transform2D(turn, Vector2(-distance * direction, lane)))
	car.speed = 200.0


## Returns how far from the middle of the strip the side of a car just touches the paint.
func _edge_of(track: PackedScene) -> float:
	var instance: Track = track.instantiate()
	var strip: ChargingStrip = instance.get_node(^"Strips").get_child(0)
	var edge := strip.width / 2.0 - 0.5
	instance.free()
	return edge * signf(LANES[0]) * -1.0


func _charges() -> Array:
	return _cars.map(func(car: Car) -> int: return CarCharge.of(car).amount)


# Reports a lap the way the gates do.
func _report_lap(car: Car) -> void:
	for gate: Gate in _race.get_node(^"Track/Gates").get_children():
		gate.crossed.emit(car, 0.0)


func _send_reset(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
