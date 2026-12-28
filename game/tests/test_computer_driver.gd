extends GutTest
## Lets the computer drive, on the test oval and on a second layout with neighboring
## roads and bends both ways.
##
## The cars here are not in the group [code]cars[/code], so many can share a road
## without touching. The tests at the end run real races.

const OVAL := "res://tracks/test_oval.tscn"
const SWITCHBACK := "res://tracks/switchback_track.tscn"
const LAYOUTS: Array[String] = [OVAL, SWITCHBACK]
const RACE_SCENE := preload("res://race/race.tscn")
const VERSUS_SCENE := preload("res://race/versus.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const STARTER := preload("res://car/starter_stats.tres")
const LAPS := 3
## An average speed far below what any car here reaches, for time limits, as a share of
## the top speed.
const LEAST_PACE := 0.6
## The line counts as straight where it stays straight for this long, in px. That is
## farther than any car here looks ahead.
const STRAIGHT_LENGTH := 200.0
const STRAIGHT_STEP := 10.0

var _track: Track
var _line: Path2D
var _length := 0.0
## For every [constant STRAIGHT_STEP] px of the line, whether a straight begins there.
var _straights: Array[bool] = []
var _runs: Array[Run] = []


## One car with a computer driver, and what it did.
class Run:
	## On a straight the steering may turn back this often: once when the car has come
	## back to the line, and once more because it drifts past it a little.
	const MOST_SWINGS := 2
	## Movements of the steering that are smaller than this do not count.
	const LEAST_SWING := 0.01

	var label: String
	var car: Car
	var pilot: ComputerDriver
	var progress: LapProgress
	var lap_times: Array[float] = []
	var hits := 0
	## How often the steering turned back, on the straight where it did so most.
	var most_swings := 0
	## Number of ticks on straights.
	var straight_ticks := 0
	## Fastest change of the steering, per second.
	var fastest_steering := 0.0
	## Shortest time between letting go of the brake and pressing it again, in seconds.
	var shortest_pause := INF

	var _last_finish := 0.0
	var _last_steer := NAN
	var _swings := 0
	var _extreme := NAN
	var _direction := 0.0
	var _brake_free_for := INF

	func watch_steering(on_straight: bool, delta: float) -> void:
		if not is_nan(_last_steer):
			fastest_steering = maxf(fastest_steering, absf(car.steer - _last_steer) / delta)
		_last_steer = car.steer
		if not on_straight:
			_extreme = NAN
			return
		straight_ticks += 1
		if is_nan(_extreme):
			_extreme = car.steer
			_direction = 0.0
			_swings = 0
		elif _direction == 0.0 or (car.steer - _extreme) * _direction > 0.0:
			if absf(car.steer - _extreme) > LEAST_SWING or _direction != 0.0:
				_direction = signf(car.steer - _extreme)
				_extreme = car.steer
		elif absf(car.steer - _extreme) > LEAST_SWING:
			_swings += 1
			_direction = -_direction
			_extreme = car.steer
		most_swings = maxi(most_swings, _swings)

	func watch_brake(delta: float) -> void:
		if car.brake == 0.0:
			_brake_free_for += delta
		else:
			if _brake_free_for > 0.0:
				shortest_pause = minf(shortest_pause, _brake_free_for)
			_brake_free_for = 0.0

	func finish_lap(time: float) -> void:
		lap_times.append(time - _last_finish)
		_last_finish = time


## Never slows down, except for what the car itself loses in walls.
class Heedless extends ComputerDriver:
	func _hold_speed(car: Car, _target: float) -> void:
		super(car, car.stats.max_speed)


func after_each() -> void:
	Engine.physics_ticks_per_second = 60
	_runs.clear()


func test_three_laps_with_several_cars_at_any_tick_rate() -> void:
	for path: String in LAYOUTS:
		var normal: Array[float] = []
		for ticks: int in [60, 30, 120] as Array[int]:
			await _add_track(path, ticks)
			# Three cars and two laps are enough to compare the tick rates.
			var laps := LAPS if ticks == 60 else 2
			for stats: CarStats in _get_cars().slice(0, 5 if ticks == 60 else 3):
				_add_run(stats, (_track.get_node(^"Starts/Start1") as Marker2D).transform)
			await _drive(laps * _length / (250.0 * LEAST_PACE), laps)
			for i: int in _runs.size():
				var run := _runs[i]
				var label := "%s, %s, %d ticks" % [path.get_file(), run.label, ticks]
				gut.p("%s: laps %s, wall hits %d, steering back %d times, up to %.1f per second, "
						% [label, run.lap_times, run.hits, run.most_swings, run.fastest_steering]
						+ "%.2f s between brakings" % run.shortest_pause)
				assert_eq(run.lap_times.size(), laps, "laps, " + label)
				assert_gt(run.straight_ticks, ticks, "drove on straights, " + label)
				assert_lte(run.most_swings, Run.MOST_SWINGS, "no jitter, " + label)
				# Never from one side to the other in less than a tenth of a second.
				assert_lt(run.fastest_steering, 20.0, "smooth steering, " + label)
				assert_gt(run.shortest_pause, 0.4, "does not pump the brake, " + label)
				assert_eq(run.hits, 0, "wall hits, " + label)
			if _runs.any(func(run: Run) -> bool: return run.lap_times.size() < laps):
				return
			for i: int in _runs.size():
				var time := _runs[i].lap_times[-1]
				if ticks == 60:
					normal.append(time)
				assert_almost_eq(time, normal[i], normal[i] * 0.02, "same lap at %d ticks" % ticks)
			assert_gt(normal[1], normal[0] * 1.1, "the slower car takes longer")
			assert_lt(normal[2], normal[0] * 0.9, "the faster car uses its speed")
			_track.free()


func test_braking_for_bends_is_faster_than_never_slowing_down() -> void:
	for path: String in LAYOUTS:
		await _add_track(path)
		var start := (_track.get_node(^"Starts/Start1") as Marker2D).transform
		var normal := _add_run(STARTER, start)
		var heedless := _add_run(STARTER, start, Heedless.new())
		# What difficulty levels can change later.
		var careful := _add_run(STARTER, start)
		careful.pilot.cornering = 0.8
		var early := _add_run(STARTER, start)
		early.pilot.braking = 0.4
		await _drive(2 * _length / (250.0 * LEAST_PACE), 2)
		if _runs.any(func(run: Run) -> bool: return run.lap_times.size() < 2):
			fail_test("a car did not finish")
			return
		var times := _runs.map(func(run: Run) -> float: return run.lap_times[-1])
		gut.p("%s: %s" % [path.get_file(), times])
		assert_gt(heedless.hits, 0, "without slowing down it hits walls")
		assert_gt(times[1] - times[0], 0.1, "seconds gained by slowing down")
		assert_gt(times[2] - times[0], 0.2, "seconds lost by slower bends")
		assert_gt(times[3] - times[0], 0.05, "seconds lost by braking early")
		assert_eq(normal.hits + careful.hits + early.hits, 0, "wall hits")
		_track.free()


# A half circle after a straight, at top speed.
func test_brakes_as_late_as_the_brakes_allow() -> void:
	const RADIUS := 100.0
	var last_way := INF
	for strength: float in [250.0, 480.0, 960.0] as Array[float]:
		_add_half_circle_after_straight(RADIUS)
		var stats := _make_stats(400.0, 240.0, 3.5, 100.0, 700.0)
		stats.brake_deceleration = strength
		var run := _add_run(stats, Transform2D(0.0, Vector2(100, 0)))
		run.car.speed = stats.max_speed
		var slowest := INF
		var slows_at := 0.0
		for tick: int in 220:
			await _run_ticks(1)
			if run.car.speed == stats.max_speed:
				slows_at = run.car.position.x
			slowest = minf(slowest, run.car.speed)
		# The bend begins at 1000 px and can be driven at sqrt(700 * 100) = 265 px/s.
		assert_almost_eq(slowest, 265.0, 8.0, "speed in the bend, brakes of %d" % strength)
		var way := 1000.0 - slows_at
		# Cutting the corner gives it a little more room than the line has.
		var needed := (400.0 * 400.0 - 265.0 * 265.0) / (2.0 * strength)
		gut.p("brakes of %d: slows down %.0f px before the bend, needs %.0f"
				% [strength, way, needed])
		assert_between(way, needed - 40.0, needed + 25.0, "brakes of %d" % strength)
		assert_lt(way, last_way - 15.0, "better brakes, later braking")
		last_way = way


# With little grip and weak brakes it has to begin more than 500 px before the bend.
func test_sees_a_bend_in_time_that_it_has_to_crawl_through() -> void:
	_add_half_circle_after_straight(100.0)
	var stats := _make_stats(400.0, 240.0, 3.5, 100.0, 100.0)
	stats.brake_deceleration = 150.0
	# Coasting must not slow it down more than braking.
	stats.coast_drag = 50.0
	var run := _add_run(stats, Transform2D(0.0, Vector2(100, 0)))
	run.car.speed = 400.0
	for tick: int in 600:
		if run.car.position.x >= 1000.0:
			break
		await _run_ticks(1)
	# sqrt(grip * radius) = 100 px/s in the bend, a little more before it.
	gut.p("%.0f px/s at the bend" % run.car.speed)
	assert_between(run.car.speed, 90.0, 150.0)


# Nobody makes such a car, but the game must not hang.
func test_a_car_without_brakes_still_gets_commands() -> void:
	await _add_track(OVAL)
	var stats: CarStats = STARTER.duplicate()
	stats.brake_deceleration = 0.0
	var car := _add_run(stats, Transform2D(0.0, Vector2(600, 630))).car
	car.speed = stats.max_speed
	_ask(car)
	assert_almost_eq(car.steer, 0.0, 0.001)
	car.speed = 0.0
	_ask(car)
	assert_gt(car.throttle, 0.9, "drives off")


# The inspector does not allow it, but code can set any number.
func test_drives_even_without_any_skill() -> void:
	await _add_track(OVAL)
	var run := _add_run(STARTER, Transform2D(0.0, Vector2(600, 630)))
	run.pilot.cornering = 0.0
	run.pilot.braking = 0.0
	await _run_ticks(120)
	assert_gt(run.car.speed, 10.0)


func test_laps_count_from_any_place_and_direction() -> void:
	var random := RandomNumberGenerator.new()
	for path: String in LAYOUTS:
		await _add_track(path)
		random.seed = 52
		var cars := _get_cars()
		for i: int in 15:
			# All over the road, but not inside a wall.
			var aside := _track.road_width / 2.0 - 16.0
			var on_line := _line.curve.sample_baked_with_rotation(random.randf() * _length)
			var place := on_line * Vector2(0, random.randf_range(-aside, aside))
			var angle := random.randf_range(-PI, PI)
			# Every third one exactly the wrong way, where left and right look the same.
			if i % 3 == 0:
				angle = on_line.get_rotation() + PI
			var run := _add_run(cars[i % cars.size()], Transform2D(angle, place))
			run.label += " from %s at %d°" % [place.round(), roundi(rad_to_deg(angle))]
			if i % 2 == 1:
				run.car.speed = random.randf_range(-100.0, run.car.stats.max_speed)
		# A car that starts just after the first gate needs almost two laps.
		await _drive(2.0 * _length / (250.0 * LEAST_PACE), 1)
		for run: Run in _runs:
			assert_eq(run.lap_times.size(), 1, "%s, %s" % [path.get_file(), run.label])
		_track.free()


func test_carries_on_after_spins_resets_and_rolling_backward() -> void:
	var random := RandomNumberGenerator.new()
	for path: String in LAYOUTS:
		await _add_track(path)
		random.seed = 54
		for i: int in 6:
			_add_run(STARTER, (_track.get_node(^"Starts/Start1") as Marker2D).transform)
		for round_number: int in 6:
			await _run_ticks(random.randi_range(40, 90))
			for i: int in _runs.size():
				var car := _runs[i].car
				match (i + round_number) % 3:
					0:
						car.rotation = random.randf_range(-PI, PI)
					1:
						car.speed = -car.stats.reverse_speed
					2:
						car.reset_to(_line.curve.sample_baked_with_rotation(random.randf() * _length))
			await _run_ticks(3)
			for run: Run in _runs:
				var true_place := _line.curve.get_closest_offset(run.car.tick_start)
				var error := wrapf(run.pilot.place - true_place, -_length / 2.0, _length / 2.0)
				assert_almost_eq(error, 0.0, 3.0, "knows its place")
		for run: Run in _runs:
			run.progress = LapProgress.new(_track.get_node(^"Gates").get_child_count())
			run.lap_times.clear()
		await _drive(2.0 * _length / (360.0 * LEAST_PACE), 1)
		for run: Run in _runs:
			assert_eq(run.lap_times.size(), 1, "drives a lap afterwards, " + path.get_file())
		_track.free()


# Two straights lie side by side with a thin wall between them. Here the line of the
# upper one runs along that wall, so it is closer to a car on the lower one than its
# own line is.
func test_is_not_misled_by_a_closer_line_on_the_next_road() -> void:
	await _add_track(SWITCHBACK)
	var curve: Curve2D = _line.curve.duplicate()
	for i: int in curve.point_count:
		var point := curve.get_point_position(i)
		if point.y == 210.0:
			curve.set_point_position(i, point + Vector2(0, 45))
	_line = Path2D.new()
	_line.curve = curve
	_track.add_child(_line)
	var run := _add_run(STARTER, Transform2D(0.0, Vector2(450, 340)))
	await _run_ticks(2)
	var last_place := run.pilot.place
	var misleading := 0
	for tick: int in 90:
		# Pushed against the wall between the roads, a little at a time.
		run.car.move_and_collide(Vector2(0, -3))
		run.car.velocity += Vector2(0, -180)
		await _run_ticks(1)
		var closest := curve.sample_baked(curve.get_closest_offset(run.car.position))
		if closest.y < 280.0:
			misleading += 1
		assert_between(run.pilot.place - last_place, -10.0, 15.0, "at %s" % run.car.position)
		last_place = run.pilot.place
	assert_gt(misleading, 20, "the other line was closer")
	assert_gt(run.car.position.x, 600.0, "kept going")


# With the wrong idea of how a car turns it would run beside the circle.
func test_holds_a_bend_with_any_stats() -> void:
	const RADIUS := 250.0
	_add_circle(RADIUS)
	var cars: Array[CarStats] = [
		STARTER, _get_cars()[1], _get_cars()[2],
		# Grip does not matter for this one, only how quickly it steers.
		_make_stats(200.0, 240.0, 1.6, 150.0, 3000.0),
	]
	for stats: CarStats in cars:
		_add_run(stats, _line.transform * Transform2D(PI / 2.0, Vector2(RADIUS, 0)))
	await _run_ticks(180)
	for run: Run in _runs:
		assert_almost_eq(run.car.speed, run.car.stats.max_speed, 1.0, run.label)
		assert_almost_eq(run.car.position.distance_to(_line.position), RADIUS, 4.0, run.label)


# The line begins and ends somewhere in the bend, which must make no difference.
func test_holds_its_speed_all_the_way_around_a_circle() -> void:
	const RADIUS := 100.0
	_add_circle(RADIUS)
	var car := _add_run(STARTER, _line.transform * Transform2D(PI / 2.0, Vector2(RADIUS, 0))).car
	await _run_ticks(120)
	for tick: int in 180:
		await _run_ticks(1)
		# sqrt(grip * radius)
		assert_almost_eq(car.speed, 265.0, 6.0, "tick %d" % tick)


func test_commands_on_a_straight() -> void:
	await _add_track(OVAL)
	var car := _add_run(STARTER, Transform2D(0.0, Vector2(600, 630))).car
	car.speed = 200.0
	_ask(car)
	assert_almost_eq(car.steer, 0.0, 0.001, "straight on")
	assert_eq(car.throttle, 1.0)
	assert_eq(car.brake, 0.0)

	car.rotation = -0.1
	_ask(car)
	assert_between(car.steer, 0.05, 0.99, "a little to the right")
	assert_eq(car.throttle, 1.0, "still full speed")
	car.rotation = 0.1
	_ask(car)
	assert_between(car.steer, -0.99, -0.05, "a little to the left")

	car.speed = -50.0
	_ask(car)
	assert_gt(car.steer, 0.05, "the other way while rolling backward")


# Like on the second place of the grid. It has to join the line, not drive across.
func test_sets_off_beside_the_line() -> void:
	await _add_track(OVAL)
	var car := _add_run(STARTER, Transform2D(0.0, Vector2(600, 665))).car
	_ask(car)
	assert_between(car.steer, -0.8, -0.1, "gently toward the line")
	assert_gt(car.throttle, 0.9, "gets going")


func test_slows_down_to_turn_around() -> void:
	await _add_track(OVAL)
	var car := _add_run(STARTER, Transform2D(PI, Vector2(600, 630))).car
	car.speed = STARTER.max_speed
	_ask(car)
	assert_eq(absf(car.steer), 1.0, "full lock")
	assert_eq(car.brake, 1.0, "too fast")
	car.speed = STARTER.steer_full_speed
	_ask(car)
	assert_eq(car.brake, 0.0, "slow enough")
	assert_almost_eq(car.throttle * STARTER.max_speed, STARTER.steer_full_speed, 0.1, "keeps moving")


# Only the driver changes, nothing in car/ or in the race.
func test_replaces_a_player_in_a_race() -> void:
	for path: String in LAYOUTS:
		var race := _make_race(RACE_SCENE, path)
		var car: Car = race.get_node(^"Cars/Car")
		assert_is(car.driver, HumanDriver)
		_hand_over(race, car)
		var hits: Array[float] = []
		car.wall_hit.connect(func(strength: float) -> void: hits.append(strength))
		add_child_autofree(race)
		await _wait_for_results(race, 60.0)
		gut.p("%s: laps %s, wall hits %d" % [path.get_file(), race.get_lap_times(car), hits.size()])
		assert_eq(race.get_laps(car), Race.LAP_COUNT, path.get_file())
		race.free()


# They follow the same line, so they keep bumping into each other.
func test_two_computer_cars_push_each_other_and_finish() -> void:
	for path: String in LAYOUTS:
		var race := _make_race(VERSUS_SCENE, path)
		var pilots: Array[ComputerDriver] = []
		for car: Car in race.get_node(^"Cars").get_children():
			pilots.append(_hand_over(race, car))
		add_child_autofree(race)
		await _wait_for_results(race, 60.0)
		for car: Car in race.get_cars():
			assert_eq(race.get_laps(car), Race.LAP_COUNT, "%s in %s" % [car.name, path.get_file()])
		race.free()


## The starter car, a slower and a faster one, one that slides wide and one that steers
## lazily.
func _get_cars() -> Array[CarStats]:
	return [
		STARTER,
		_make_stats(250.0, 160.0, 3.5, 100.0, 500.0),
		_make_stats(460.0, 320.0, 4.0, 100.0, 900.0),
		_make_stats(360.0, 240.0, 3.5, 100.0, 400.0),
		_make_stats(360.0, 240.0, 2.2, 130.0, 700.0),
	]


func _make_stats(max_speed: float, acceleration: float, steer_rate: float,
		steer_full_speed: float, lateral_grip: float) -> CarStats:
	var stats: CarStats = STARTER.duplicate()
	stats.max_speed = max_speed
	stats.acceleration = acceleration
	stats.steer_rate = steer_rate
	stats.steer_full_speed = steer_full_speed
	stats.lateral_grip = lateral_grip
	return stats


## Replaces the track of the last run. The tick rate changes between two ticks.
func _add_track(path: String, ticks := 60) -> void:
	await get_tree().physics_frame
	Engine.physics_ticks_per_second = ticks
	await get_tree().physics_frame
	_runs.clear()
	_track = add_child_autofree((load(path) as PackedScene).instantiate())
	_line = _track.get_node(^"RacingLine")
	_length = _line.curve.get_baked_length()
	_straights.clear()
	for i: int in ceili(_length / STRAIGHT_STEP):
		_straights.append(_is_straight(i * STRAIGHT_STEP))


## Makes a circle the line to follow, without a track.
func _add_circle(radius: float) -> void:
	_line = add_child_autofree(Path2D.new())
	# Away from the origin and turned, because a track may be placed like that.
	_line.transform = Transform2D(1.0, Vector2(500, 300))
	_line.curve = Curve2D.new()
	for i: int in 5:
		var out := Vector2.RIGHT.rotated(i * PI / 2.0)
		var along := out.orthogonal() * -radius * 0.5523
		_line.curve.add_point(out * radius, -along, along)
	_length = _line.curve.get_baked_length()


## Makes a line to follow, without a track: 1000 px to the right, then a half circle and
## back again.
func _add_half_circle_after_straight(radius: float) -> void:
	var handle := radius * 0.5523
	_line = add_child_autofree(Path2D.new())
	_line.curve = Curve2D.new()
	_line.curve.add_point(Vector2.ZERO)
	_line.curve.add_point(Vector2(1000, 0), Vector2.ZERO, Vector2(handle, 0))
	_line.curve.add_point(Vector2(1000 + radius, radius), Vector2(0, -handle), Vector2(0, handle))
	_line.curve.add_point(Vector2(1000, 2 * radius), Vector2(handle, 0))
	_line.curve.add_point(Vector2(0, 2 * radius))
	_line.curve.add_point(Vector2.ZERO)


func _is_straight(from: float) -> bool:
	var direction := _line.curve.sample_baked_with_rotation(from).x
	var ahead := STRAIGHT_STEP
	while ahead <= STRAIGHT_LENGTH:
		var there := _line.curve.sample_baked_with_rotation(fposmod(from + ahead, _length)).x
		if absf(direction.angle_to(there)) > 0.01:
			return false
		ahead += STRAIGHT_STEP
	return true


## Adds a car to the track, or to the test if there is none.
func _add_run(stats: CarStats, start: Transform2D, pilot := ComputerDriver.new()) -> Run:
	var run := Run.new()
	run.pilot = pilot
	run.car = CAR_SCENE.instantiate()
	run.car.remove_from_group(&"cars")
	run.car.stats = stats
	run.car.transform = start
	run.car.wall_hit.connect(func(_strength: float) -> void: run.hits += 1)
	run.pilot.racing_line = _line
	run.car.add_child(run.pilot)
	run.car.driver = run.pilot
	run.label = "top speed %d, grip %d, steering %.1f" % [
		stats.max_speed, stats.lateral_grip, stats.steer_rate,
	]
	_line.get_parent().add_child(run.car)
	if _line.get_parent() == self:
		autofree(run.car)
	_runs.append(run)
	return run


## Lets every car drive until it has [param laps] laps or [param seconds] are over.
## The laps are counted by the track's own gates.
func _drive(seconds: float, laps: int) -> void:
	var gates := _track.get_node(^"Gates").get_children()
	var ticks_per_second := Engine.physics_ticks_per_second
	# In an array, because a lambda gets a copy of a plain number.
	var time: Array[float] = [0.0]
	var by_car: Dictionary[Car, Run] = {}
	for run: Run in _runs:
		by_car[run.car] = run
		run.progress = LapProgress.new(gates.size())
	for i: int in gates.size():
		var gate: Gate = gates[i]
		for run: Run in _runs:
			gate.watch(run.car)
		gate.crossed.connect(func(car: Car, seconds_ago: float) -> void:
			if by_car[car].progress.cross_gate(i) and by_car[car].lap_times.size() < laps:
				by_car[car].finish_lap(time[0] - seconds_ago))
	for tick: int in ceili(seconds * ticks_per_second):
		time[0] = float(tick + 1) / ticks_per_second
		await get_tree().physics_frame
		if tick > ticks_per_second:
			for run: Run in _runs:
				var on_straight := _straights[int(run.pilot.place / STRAIGHT_STEP)]
				run.watch_steering(on_straight, 1.0 / ticks_per_second)
				run.watch_brake(1.0 / ticks_per_second)
		if _runs.all(func(run: Run) -> bool: return run.lap_times.size() >= laps):
			return


## Asks the driver for new commands without letting the car move.
func _ask(car: Car) -> void:
	car.driver.drive(car)


func _make_race(scene: PackedScene, track_path: String) -> Race:
	var race: Race = scene.instantiate()
	race.countdown_seconds = 0.0
	var old := race.get_node(^"Track")
	if old.scene_file_path != track_path:
		var track: Track = (load(track_path) as PackedScene).instantiate()
		var index := old.get_index()
		# Not replace_by(), which would move the old track's children to the new one.
		old.free()
		race.add_child(track)
		race.move_child(track, index)
		(race.get_node(^"Standings") as Standings).track = track
	return race


func _hand_over(race: Race, car: Car) -> ComputerDriver:
	var pilot := ComputerDriver.new()
	pilot.racing_line = race.get_node(^"Track/RacingLine")
	car.add_child(pilot)
	car.driver = pilot
	return pilot


func _wait_for_results(race: Race, seconds: float) -> void:
	for tick: int in roundi(seconds * 60.0):
		await get_tree().physics_frame
		if race.state == Race.State.RESULTS:
			return


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
