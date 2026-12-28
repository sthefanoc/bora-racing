extends GutTest
## Checks what costs a car health and how much, and what an explosion does to the car.
## test_respawner.gd checks when and where it comes back in a race.

const VERSUS_SCENE := preload("res://race/versus.tscn")
const COMPUTER_SCENE := preload("res://race/computer_race.tscn")
const RACE_SCENE := preload("res://race/race.tscn")
const CAREER_SCENE := preload("res://career/career_race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const LIGHTWEIGHT: CarModel = preload("res://garage/lightweight_car.tres")
const FREE := CarHealth.FREE_SPEED
const RATE := CarHealth.DAMAGE_PER_SPEED
## The bottom straight of the oval runs along y = 630, and its lower wall is at y = 700.
const WALL_Y := 700.0


## Reports a wall that it scrapes along, with a wrong direction in one tick.
class OddCar extends Car:
	const DIRECTIONS: Array[float] = [0.1, 0.1, 0.1, 0.95, 0.1, 0.1]

	var _tick := 0

	func _get_into_wall() -> float:
		_tick += 1
		return DIRECTIONS[_tick - 1] if _tick <= DIRECTIONS.size() else 0.0


var _race: Race
var _cars: Array[Car] = []


func after_each() -> void:
	CareerRace._chosen = null
	Engine.physics_ticks_per_second = 60


# --- Walls


func test_a_hit_costs_more_the_harder_it_is_and_a_light_one_nothing() -> void:
	await _add_race()
	var health := CarHealth.of(_cars[0])
	# The angle to the wall in degrees, and the speed.
	for hit: Array in [[5.0, 360.0], [15.0, 200.0], [90.0, 50.0], [30.0, 300.0], [60.0, 300.0],
			[90.0, 340.0]]:
		var angle: float = hit[0]
		var speed: float = hit[1]
		health.begin()
		await _hit_wall(angle, speed)
		var strength := speed * sin(deg_to_rad(angle))
		assert_almost_eq(100.0 - health.health, maxf(strength - FREE, 0.0) * RATE, 1.0,
				"%s° at %s px/s" % [angle, speed])


# With numbers instead of the constants, because the owner approves these values.
func test_the_values_of_a_hit() -> void:
	await _add_race()
	var car := _cars[0]
	# The speed into the wall in px/s, and the health it costs.
	for hit: Array in [[60.0, 0.0], [80.0, 3.0], [160.0, 15.0], [360.0, 45.0]]:
		CarHealth.of(car).begin()
		car.wall_hit.emit(hit[0] as float)
		car.wall_pushed.emit(hit[0] as float)
		assert_almost_eq(_get_loss(0), hit[1] as float, 0.001, "%s px/s" % hit[0])


func test_how_quickly_a_contact_may_get_harder_at_any_tick_rate() -> void:
	await _add_race()
	var car := _cars[0]
	for ticks: int in [30, 60, 120]:
		Engine.physics_ticks_per_second = ticks
		await _run_ticks(2)
		# In px/s more per second, below and above the limit of 300.
		for rate: float in [250.0, 450.0] as Array[float]:
			CarHealth.of(car).begin()
			car.wall_hit.emit(10.0)
			for tick: int in roundi(0.8 * ticks):
				car.wall_pushed.emit(10.0 + rate * tick / ticks)
			var label := "%s px/s per second, %d ticks" % [rate, ticks]
			if rate < 300.0:
				assert_eq(_get_loss(0), 0.0, label)
			else:
				assert_gt(_get_loss(0), 10.0, label)


func test_staying_at_the_wall_costs_nothing_more() -> void:
	await _add_race()
	var health := CarHealth.of(_cars[0])
	await _hit_wall(90.0, 300.0)
	var after_hit := health.health
	assert_lt(after_hit, 70.0)
	await _run_ticks(120)
	assert_eq(health.health, after_hit, "holds the accelerator against it for two seconds")


func test_steering_gently_into_the_wall_while_leaning_on_it_costs_nothing() -> void:
	await _add_race()
	var car := _cars[0]
	await _hit_wall(5.0, 300.0)
	car.throttle = 1.0
	car.steer = 0.3
	var strongest := [0.0]
	car.wall_pushed.connect(func(strength: float) -> void:
		strongest[0] = maxf(strongest[0] as float, strength))
	await _run_ticks(40)
	assert_gt(strongest[0], FREE + 20.0, "pushes harder than a free hit")
	assert_eq(CarHealth.of(car).health, 100.0)


func test_each_hit_costs_again() -> void:
	await _add_race()
	var health := CarHealth.of(_cars[0])
	var costs: Array[float] = []
	for i: int in 2:
		var before := health.health
		await _hit_wall(45.0, 300.0)
		costs.append(before - health.health)
	assert_gt(costs[0], 15.0)
	assert_almost_eq(costs[1], costs[0], 0.5)


func test_a_scrape_that_becomes_a_hard_hit_costs_as_much_as_the_hit() -> void:
	await _add_race()
	var car := _cars[0]
	var health := CarHealth.of(car)
	await _hit_wall(8.0, 300.0)
	assert_eq(health.health, 100.0, "the scrape is free")
	watch_signals(car)
	# As if the wall had a bend here.
	car.rotation = deg_to_rad(60.0)
	car.speed = 300.0
	await _run_ticks(4)
	assert_signal_not_emitted(car, "wall_hit", "still the same contact")
	assert_almost_eq(100.0 - health.health, (300.0 * sin(deg_to_rad(60.0)) - FREE) * RATE, 1.5)


func test_only_the_hardest_moment_of_a_contact_counts() -> void:
	await _add_race()
	var car := _cars[0]
	var health := CarHealth.of(car)
	car.wall_hit.emit(100.0)
	for strength: float in [100.0, 170.0, 90.0, 160.0, 260.0, 0.0] as Array[float]:
		var before := health.health
		car.wall_pushed.emit(strength)
		assert_lte(health.health, before, "never heals")
	assert_almost_eq(health.health, 100.0 - (260.0 - FREE) * RATE, 0.001)


# Godot now and then reports a wrong wall direction for a single tick.
func test_a_hit_counts_only_if_the_next_tick_agrees() -> void:
	await _add_race()
	var car := _cars[0]
	car.wall_hit.emit(300.0)
	car.wall_pushed.emit(40.0)
	assert_eq(CarHealth.of(car).health, 100.0)


# The same in the middle of a scrape.
func test_a_single_wrong_direction_during_a_scrape_costs_nothing() -> void:
	var car := OddCar.new()
	var shape: CollisionShape2D = (_new_car().get_node(^"Collision") as Node).duplicate()
	car.add_child(shape)
	car.stats = Catalog.STARTER.stats
	car.throttle = 1.0
	car.speed = 300.0
	var strengths: Array[float] = []
	car.wall_pushed.connect(func(strength: float) -> void: strengths.append(strength))
	add_child_autofree(car)
	await _run_ticks(OddCar.DIRECTIONS.size() + 1)
	assert_eq(strengths.size(), OddCar.DIRECTIONS.size() - 1)
	assert_lt(strengths.max() as float, 0.15 * 360.0)


# --- Other cars


func test_who_drives_in_pays_and_who_is_hit_in_the_side_pays_half() -> void:
	await _add_race()
	# Where the second car stands, which way it faces, and its share of the cost.
	for hit: Array in [[0.0, 0.0, "in the rear"], [90.0, 0.5, "in the side"],
			[180.0, 0.0, "in the front"]]:
		await _hit_car(300.0, hit[0] as float)
		var cost := (300.0 - FREE) * RATE
		assert_almost_eq(_get_loss(0), cost, 1.0, "drives in, %s" % hit[2])
		assert_almost_eq(_get_loss(1), cost * (hit[1] as float), 1.0, "is hit %s" % hit[2])


func test_leaning_on_each_other_costs_nothing() -> void:
	await _add_race()
	_put(_cars[0], Vector2(500, 630), 0.0, 300.0)
	_put(_cars[1], Vector2(500, 645), 0.0, 300.0)
	var touches := [0]
	_cars[0].car_pushed.connect(func(_contact: CarContact) -> void: touches[0] += 1)
	for tick: int in 60:
		for i: int in 2:
			_cars[i].throttle = 1.0
			_cars[i].steer = 0.15 if i == 0 else -0.15
		await _run_ticks(1)
	assert_gt(touches[0], 10, "they do touch")
	assert_eq([_get_loss(0), _get_loss(1)], [0.0, 0.0])


func test_turning_in_hard_after_a_gentle_touch_costs_health() -> void:
	await _add_race()
	_put(_cars[0], Vector2(300, 630), 0.0, 340.0)
	_put(_cars[1], Vector2(300, 645), 0.0, 340.0)
	watch_signals(_cars[0])
	_cars[0].steer = 0.1
	await _run_ticks(20)
	assert_signal_emit_count(_cars[0], "car_hit", 1)
	assert_eq(_get_loss(0), 0.0, "leans on it")
	_cars[0].steer = 1.0
	await _run_ticks(20)
	assert_signal_emit_count(_cars[0], "car_hit", 1, "still the same contact")
	assert_gt(_get_loss(0), 3.0)
	assert_gt(_get_loss(0), _get_loss(1))


func test_pushing_a_car_costs_only_the_first_hit() -> void:
	await _add_race()
	await _hit_car(200.0, 0.0)
	var after_hit := _get_loss(0)
	_cars[0].throttle = 1.0
	await _run_ticks(60)
	assert_eq(_get_loss(0), after_hit)


func test_a_push_that_becomes_a_hard_hit_costs_the_rest() -> void:
	await _add_race()
	await _hit_car(100.0, 0.0)
	assert_almost_eq(_get_loss(0), (100.0 - FREE) * RATE, 1.0)
	# As if the car ahead had hit something.
	_cars[0].speed = 260.0
	_cars[1].speed = 0.0
	await _run_ticks(2)
	assert_almost_eq(_get_loss(0), (260.0 - FREE) * RATE, 1.5)


# --- Protection and other ways to lose health


func test_a_protected_car_loses_nothing_until_the_time_is_over() -> void:
	await _add_race()
	var health := CarHealth.of(_cars[0])
	health.protect(0.5)
	health.protect(0.1)
	await _run_ticks(28)
	health.take_damage(15.0)
	assert_eq(health.health, 100.0, "a shorter time does not replace a longer one")
	await _run_ticks(4)
	health.take_damage(15.0)
	assert_eq(health.health, 85.0)


func test_a_protected_car_cannot_ram_for_free() -> void:
	await _add_race()
	for safe: int in 2:
		CarHealth.of(_cars[safe]).protect(1.0)
		await _hit_car(300.0, 90.0)
		assert_eq([_get_loss(0), _get_loss(1)], [0.0, 0.0], "car %d is protected" % safe)
		CarHealth.of(_cars[safe]).protected_for = 0.0


func test_a_contact_from_before_costs_nothing_when_protection_ends() -> void:
	await _add_race()
	var health := CarHealth.of(_cars[0])
	health.protect(0.2)
	await _hit_wall(90.0, 300.0)
	await _run_ticks(30)
	assert_eq(health.protected_for, 0.0)
	assert_eq(health.health, 100.0)


func test_after_protection_a_harder_moment_costs_only_the_rest() -> void:
	await _add_race()
	var car := _cars[0]
	var health := CarHealth.of(car)
	health.protect(0.05)
	car.wall_hit.emit(200.0)
	car.wall_pushed.emit(200.0)
	car.wall_pushed.emit(100.0)
	await _run_ticks(10)
	assert_eq(health.health, 100.0)
	car.wall_pushed.emit(260.0)
	assert_almost_eq(health.health, 100.0 - 60.0 * RATE, 0.001)


# The same when the other car was the protected one.
func test_after_the_protection_of_the_other_car_a_harder_hit_costs_only_the_rest() -> void:
	await _add_race()
	CarHealth.of(_cars[1]).protect(0.5)
	await _hit_car(200.0, 0.0)
	_cars[0].throttle = 1.0
	await _run_ticks(6)
	assert_eq(CarHealth.of(_cars[1]).protected_for, 0.0)
	assert_eq(_get_loss(0), 0.0)
	watch_signals(_cars[0])
	_cars[0].speed = 280.0
	_cars[1].speed = 0.0
	await _run_ticks(2)
	assert_signal_not_emitted(_cars[0], "car_hit", "still the same contact")
	assert_almost_eq(_get_loss(0), (280.0 - 200.0) * RATE, 2.0)


func test_a_car_that_does_not_race_loses_nothing() -> void:
	await _add_race()
	_cars[0].controls_enabled = false
	CarHealth.of(_cars[0]).take_damage(500.0)
	await _run_ticks(2)
	assert_eq(CarHealth.of(_cars[0]).health, 100.0)
	assert_false(CarHealth.of(_cars[0]).is_exploded)


func test_a_car_outside_a_race_has_no_health() -> void:
	var car := _new_car()
	add_child(car)
	CarHealth.of(car).take_damage(10.0)
	await _run_ticks(3)
	assert_false(CarHealth.of(car).is_on)
	assert_false(CarHealth.of(car).is_exploded)
	assert_true(car.visible)


# --- How much there is


func test_health_depends_on_the_car_and_the_level() -> void:
	var expected: Dictionary[StringName, Array] = {
		&"easy": [105.0, 150.0], &"normal": [70.0, 100.0], &"hard": [49.0, 70.0],
	}
	for level: Difficulty in DifficultySettings.LEVELS:
		var race: Race = COMPUTER_SCENE.instantiate()
		(race.get_node(^"ComputerSkill") as ComputerSkill).level = level
		var car: Car = race.get_node(^"Cars/Car")
		LIGHTWEIGHT.apply_to(car)
		add_child(race)
		var most: Array = race.get_cars().map(func(each: Car) -> float:
			return CarHealth.of(each).health)
		assert_almost_eq(most[0] as float, expected[level.id][0] as float, 0.001, level.title)
		assert_almost_eq(most[1] as float, expected[level.id][1] as float, 0.001, level.title)
		race.free()


func test_a_career_race_uses_the_level_of_its_event() -> void:
	for cup: CareerCup in CareerEvents.CUPS:
		for event: CareerEvent in cup.events:
			CareerRace._chosen = event
			var race: CareerRace = CAREER_SCENE.instantiate()
			add_child(race)
			var computer := CarHealth.of(race.get_cars()[1])
			assert_almost_eq(computer.health, 100.0 * event.level.health_factor, 0.001, event.title)
			race.free()


func test_a_time_trial_has_no_health() -> void:
	await get_tree().physics_frame
	_race = RACE_SCENE.instantiate()
	_race.countdown_seconds = 0.0
	add_child_autofree(_race)
	_cars = _race.get_cars()
	await _run_ticks(2)
	await _hit_wall(90.0, 350.0)
	assert_false(CarHealth.of(_cars[0]).is_on)


# --- The explosion


func test_an_exploded_car_is_gone_and_others_drive_through() -> void:
	await _add_race()
	var car := _cars[0]
	_put(car, Vector2(700, 630), 0.0, 200.0)
	var explosions := [0]
	CarHealth.of(car).exploded.connect(func() -> void: explosions[0] += 1)
	CarHealth.of(car).take_damage(99.0)
	await _run_ticks(2)
	assert_eq(explosions[0], 0, "1 is enough to go on")
	CarHealth.of(car).take_damage(5.0)
	await _run_ticks(2)
	assert_eq(explosions[0], 1)
	assert_false(car.is_visible_in_tree())
	assert_false((car.get_node(^"PlayerMarker") as Node2D).is_visible_in_tree())
	var place := car.global_position

	_put(_cars[1], place - Vector2(50, 0), 0.0, 300.0)
	_cars[1].throttle = 1.0
	await _run_ticks(20)
	assert_gt(_cars[1].global_position.x, place.x + 40.0)
	assert_gt(_cars[1].speed, 300.0, "nothing slowed it down")
	assert_eq(car.global_position, place)
	assert_eq(explosions[0], 1)


func test_comes_back_whole_safe_and_solid() -> void:
	await _add_race()
	var car := _cars[0]
	var health := CarHealth.of(car)
	_put(car, Vector2(700, 630), 0.0, 200.0)
	health.take_damage(500.0)
	await _run_ticks(2)
	assert_true(health.is_exploded)
	car.throttle = 0.0
	await _run_ticks(60)
	assert_false(health.is_exploded)
	assert_eq(health.health, 100.0)
	assert_eq(car.speed, 0.0)
	assert_true(car.is_visible_in_tree())
	var ring: Node2D = car.get_node(^"ProtectionRing")
	assert_true(ring.visible, "shows that it is safe")
	await _run_ticks(80)
	health.take_damage(15.0)
	assert_eq(health.health, 100.0)
	await _run_ticks(15)
	assert_false(ring.visible)
	health.take_damage(15.0)
	assert_eq(health.health, 85.0)
	# Solid again for walls and cars.
	await _hit_car(200.0, 0.0)
	assert_lt(_cars[0].speed, 150.0)
	await _hit_wall(90.0, 300.0)
	assert_lt(car.position.y, WALL_Y - 13.0)


# --- Helpers


func _new_car() -> Car:
	return autofree(CAR_SCENE.instantiate())


## Adds a race of two cars without drivers that has just begun.
func _add_race() -> void:
	await get_tree().physics_frame
	_race = VERSUS_SCENE.instantiate()
	_race.countdown_seconds = 0.0
	for car: Car in _race.get_node(^"Cars").get_children():
		car.driver = null
	add_child_autofree(_race)
	_cars = _race.get_cars()
	await _run_ticks(2)


func _put(car: Car, place: Vector2, angle: float, speed: float) -> void:
	car.reset_to(Transform2D(deg_to_rad(angle), place))
	car.speed = speed
	car.throttle = speed / car.stats.max_speed
	car.brake = 0.0
	car.steer = 0.0


## Drives the first car into the lower wall, and returns shortly after the hit.
func _hit_wall(angle: float, speed: float) -> void:
	# So near that it has this speed at the wall.
	_put(_cars[0], Vector2(450, WALL_Y - 35.0), angle, speed)
	var hits := [0]
	var count := func(_strength: float) -> void: hits[0] += 1
	_cars[0].wall_hit.connect(count)
	for tick: int in 120:
		await _run_ticks(1)
		if hits[0] > 0:
			break
	_cars[0].wall_hit.disconnect(count)
	assert_eq(hits[0], 1, "hit the wall")
	await _run_ticks(3)


## Drives the first car into the second one, which stands there turned by [param angle].
func _hit_car(speed: float, angle: float) -> void:
	for car: Car in _cars:
		CarHealth.of(car).health = 100.0
	# Long enough apart that it is a new hit.
	_put(_cars[1], Vector2(900, 630), angle, 0.0)
	await _run_ticks(15)
	_put(_cars[0], Vector2(600, 630), 0.0, speed)
	_put(_cars[1], Vector2(640, 630), angle, 0.0)
	await _run_ticks(12)


func _get_loss(index: int) -> float:
	return 100.0 - CarHealth.of(_cars[index]).health


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
