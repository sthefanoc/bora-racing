extends GutTest
## Gets computer cars stuck in every way the game allows, and checks that they get going
## again without gaining anything. test_computer_driver.gd covers normal driving.
##
## Most cars here are trapped in a box of walls, from which only being put back helps.

const OVAL := "res://tracks/test_oval.tscn"
const SWITCHBACK := "res://tracks/switchback_track.tscn"
const LAYOUTS: Array[String] = [OVAL, SWITCHBACK]
const RACE_SCENE := preload("res://race/computer_race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const STARTER := preload("res://car/starter_stats.tres")
## Longer than it can take from getting stuck to being put back, in ticks.
const LONG_ENOUGH := 360

var _track: Track
var _line: Path2D
var _length := 0.0
var _seed := 0


## Counts how often it is put back.
class Counting extends ComputerDriver:
	var times_put_back := 0

	func _put_back(car: Car) -> bool:
		var is_done := super(car)
		times_put_back += int(is_done)
		return is_done


## Always steers to the right, so it drives in circles.
class Circling extends ComputerDriver:
	func _get_steer(_car: Car, _angle: float, _distance: float) -> float:
		return 1.0


## Drives straight at another car and never lets go.
class Pusher extends Driver:
	var target: Car

	func drive(car: Car) -> void:
		var angle := car.get_angle_to(target.global_position)
		car.steer = clampf(3.0 * angle, -1.0, 1.0)
		car.throttle = 1.0


func test_reverses_first_and_is_put_back_at_the_last_gate_after_three_seconds() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(_gate_place(0) - 100.0))
	var laps := _count_laps(car)
	await _drive_to(car, _gate_place(0) + 80.0)
	assert_eq(laps.next_gate, 1, "passed the gate")
	var box := _trap(car)

	var reversed_at: Array[int] = []
	var put_back_at := 0
	for tick: int in LONG_ENOUGH:
		var before := car.global_position
		await _run_ticks(1)
		if car.global_position.distance_to(before) > 40.0:
			put_back_at = tick
			break
		if car.brake > 0.0 and car.speed <= 0.0:
			reversed_at.append(tick)
	gut.p("reversed in ticks %s to %s, put back in tick %d"
			% [reversed_at.min(), reversed_at.max(), put_back_at])
	assert_between(reversed_at.min(), 55, 90, "gives driving on a second")
	assert_between(reversed_at.size(), 15, 60, "reverses for about half a second")
	assert_between(put_back_at, 175, 200, "put back after three seconds")
	var spot := _on_line(_gate_place(0) - 20.0)
	assert_almost_eq(car.global_position, spot.origin, Vector2.ONE)
	assert_almost_eq(angle_difference(car.global_rotation, spot.get_rotation()), 0.0, 0.01)
	assert_eq(laps.next_gate, 1, "being put down is not a crossing")

	box.free()
	await _run_until_lap(laps, 20.0)
	assert_eq(laps.laps, 1, "the lap still counts")


func test_is_put_back_at_whichever_gate_it_passed_last() -> void:
	await _add_track(OVAL)
	for gate: int in [1, 2] as Array[int]:
		var car := _add_car(_on_line(_gate_place(gate) - 60.0))
		await _drive_to(car, _gate_place(gate) + 80.0)
		var box := _trap(car)
		assert_true(await _wait_for_reset(car))
		var spot := _on_line(_gate_place(gate) - 20.0)
		assert_almost_eq(car.global_position, spot.origin, Vector2.ONE, "gate %d" % gate)
		box.free()
		car.free()


# How long it reverses and to which side it drives then is random.
func test_is_never_put_back_much_before_or_after_three_seconds() -> void:
	await _add_track(OVAL)
	var ticks: Dictionary[Car, int] = {}
	for i: int in 10:
		ticks[_add_car(_on_line(300.0 + 50.0 * i))] = 0
	await _run_ticks(1)
	for car: Car in ticks:
		_trap(car)
	for tick: int in LONG_ENOUGH:
		await _run_ticks(1)
		for car: Car in ticks:
			if ticks[car] == 0 and (_pilot(car) as Counting).times_put_back > 0:
				ticks[car] = tick
	gut.p("put back after %s ticks" % [ticks.values()])
	assert_gte(ticks.values().min(), 175)
	assert_lte(ticks.values().max(), 230)


# Else it would lose a third of a lap if somebody blocks it on the grid.
func test_is_never_put_behind_the_place_where_it_started() -> void:
	await _add_track(OVAL)
	var start := (_track.get_node(^"Starts/Start2") as Marker2D).global_transform
	# Where it was before does not matter.
	var car := _add_car(_on_line(900.0))
	await _run_ticks(180)
	car.reset_to(start)
	await _run_ticks(1)
	_trap(car)
	assert_true(await _wait_for_reset(car))
	var spot := _on_line(_place_of(start.origin))
	assert_almost_eq(car.global_position, spot.origin, Vector2(4, 4), "at the start, on the line")


# The gate it passed last is ahead of it then, and the way there would be a gift.
func test_is_not_moved_forward_after_rolling_back_over_a_gate() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(_gate_place(0) - 100.0))
	var laps := _count_laps(car)
	await _drive_to(car, _gate_place(0) + 5.0)
	assert_eq(laps.next_gate, 1)
	# Without its driver, as if somebody pushed it.
	car.driver = null
	car.throttle = 0.0
	car.steer = 0.0
	while _place_of(car.global_position) > _gate_place(0) - 50.0:
		car.speed = -100.0
		await _run_ticks(1)
	car.driver = car.get_node(^"Pilot")
	var place := _place_of(car.global_position)
	var box := _trap(car)
	assert_true(await _wait_for_reset(car))
	assert_lte(_pilot(car).place, place + 12.0, "no farther than the box is long")
	assert_eq(laps.next_gate, 1)
	box.free()
	await _run_until_lap(laps, 20.0)
	assert_eq(laps.laps, 1, "the lap still counts")


func test_is_not_put_back_onto_or_in_front_of_another_car() -> void:
	await _add_track(OVAL)
	var gate := _gate_place(0)
	for is_moving: bool in [false, true] as Array[bool]:
		var car := _add_car(_on_line(gate - 100.0))
		await _drive_to(car, gate + 80.0)
		_trap(car)
		var other := _add_car(_on_line(gate - 20.0), STARTER, null)
		other.add_to_group(&"cars")
		var before := car.global_position
		for tick: int in LONG_ENOUGH:
			if is_moving:
				# Always about to arrive, at 300 px/s.
				other.reset_to(_on_line(gate - 260.0))
				other.velocity = other.global_transform.x * 300.0
			before = car.global_position
			await _run_ticks(1)
			if car.global_position.distance_to(before) > 40.0:
				break
		assert_almost_eq(_pilot(car).place, gate - (300.0 if is_moving else 60.0), 2.0,
				"behind the %s car" % ("moving" if is_moving else "parked"))
		car.free()
		other.free()


# Also not on a road right next to this one.
func test_a_car_far_beside_the_place_does_not_matter() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(300.0))
	var other := _add_car(_on_line(600.0), STARTER, null)
	other.add_to_group(&"cars")
	for side: float in [25.0, 40.0] as Array[float]:
		other.transform = _on_line(600.0) * Transform2D(0.0, Vector2(0, side))
		assert_eq(RoadPlace.is_free(_line, 600.0, car), side == 40.0, "%d px beside it" % side)


func test_waits_while_there_is_no_free_place() -> void:
	await _add_track(OVAL)
	var gate := _gate_place(0)
	var car := _add_car(_on_line(gate - 100.0))
	await _drive_to(car, gate + 80.0)
	_trap(car)
	var blockers: Array[Car] = []
	for i: int in 12:
		blockers.append(_add_car(_on_line(gate - 40.0 * i), STARTER, null))
		blockers[-1].add_to_group(&"cars")
	assert_false(await _wait_for_reset(car), "nowhere to go")
	var reversing := 0
	for tick: int in 180:
		await _run_ticks(1)
		reversing += int(car.brake > 0.0)
	assert_gt(reversing, 20, "still tries to get out by itself")
	for blocker: Car in blockers:
		blocker.free()
	assert_true(await _wait_for_reset(car), "goes as soon as there is room")


# It moves all the time. Rolling backward it steers the wrong way, which ends the circle.
func test_a_car_that_drives_in_circles_is_stuck() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(300.0), STARTER, Circling.new())
	await _run_ticks(60)
	var slowest := INF
	var tries := 0
	var last_try := -INF
	for tick: int in 600:
		if car.brake == 1.0 and tick > last_try + 60.0:
			tries += 1
			last_try = tick
		elif tries == 0:
			slowest = minf(slowest, car.speed)
		await _run_ticks(1)
	assert_gt(slowest, 50.0, "was moving when it noticed")
	# It gets a bit farther each time, so each time it is stuck anew.
	assert_gte(tries, 4, "reverses after a second each time")


# Scraping along a wall can still move a car by a few px per second.
func test_creeping_is_not_getting_anywhere() -> void:
	for speed: float in [10.0, 30.0] as Array[float]:
		var headway := ComputerDriver.Headway.new()
		var longest := 0.0
		for tick: int in 300:
			headway.update(speed * tick / 60.0, 0.0, 1.0 / 60.0)
			longest = maxf(longest, headway.idle_for)
		assert_eq(longest > ComputerDriver.PATIENCE, speed == 10.0, "%d px/s" % speed)


# It needs more than three seconds to come back to where it got stuck.
func test_a_slow_car_gets_the_time_to_drive_on_after_reversing() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(300.0), _make_stats(360.0, 60.0, 3.5, 100.0, 700.0))
	await _drive_to(car, 450.0)
	var box := _trap(car)
	for tick: int in 120:
		if car.brake == 1.0:
			break
		await _run_ticks(1)
	assert_eq(car.brake, 1.0, "reverses")
	box.free()
	assert_false(await _wait_for_reset(car))
	assert_gt(_pilot(car).place, 500.0)


func test_without_gates_it_is_put_back_on_the_line_where_it_is() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(600.0) * Transform2D(0.0, Vector2(0, 50)))
	_pilot(car).gates = null
	await _run_ticks(1)
	_trap(car)
	var place := _pilot(car).place
	assert_true(await _wait_for_reset(car))
	assert_almost_eq(_pilot(car).place, place, 12.0)
	assert_almost_eq(car.position, _line.curve.get_closest_point(car.position), Vector2.ONE)


# The race can do that while the car reverses, or just before it would be put back.
func test_starts_afresh_after_a_reset_by_the_race() -> void:
	await _add_track(OVAL)
	for ticks: int in [75, 170] as Array[int]:
		var car := _add_car(_on_line(300.0))
		await _run_ticks(1)
		_trap(car)
		await _run_ticks(ticks)
		car.reset_to(_on_line(900.0))
		var braked := 0
		for tick: int in 40:
			await _run_ticks(1)
			braked += int(car.brake > 0.0)
		assert_eq(braked, 0, "drives off at once")
		assert_gt(car.speed, 100.0)
		car.free()


# It gets the full three seconds again, also after a long way before the reset.
func test_counts_anew_after_a_reset_by_the_race() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(300.0))
	await _run_ticks(240)
	car.reset_to(_on_line(300.0))
	await _run_ticks(90)
	_trap(car)
	await _run_ticks(170)
	assert_almost_eq(_pilot(car).place, _place_of(car.position), 1.0)
	assert_gt(_pilot(car).place, 350.0, "not put back yet")
	assert_true(await _wait_for_reset(car))


# Being put back changes nothing there, but must not be the last thing it tries.
func test_goes_on_reversing_if_it_is_stuck_right_where_it_is_put_back() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(300.0))
	car.add_to_group(&"cars")
	await _run_ticks(1)
	_trap(car)
	var tries := 0
	var was_reversing := false
	for tick: int in 600:
		await _run_ticks(1)
		tries += int(car.brake == 1.0 and not was_reversing)
		was_reversing = car.brake == 1.0
	assert_between(tries, 3, 4, "once every three seconds")
	assert_almost_eq(_pilot(car).place, 300.0, 12.0, "not in its own way")


# Else two cars that block each other could repeat the same moves forever.
func test_does_not_always_reverse_for_the_same_time() -> void:
	await _add_track(OVAL)
	var ticks: Dictionary[Car, int] = {}
	for i: int in 6:
		var car := _add_car(_on_line(300.0 + 100.0 * i))
		_trap(car)
		ticks[car] = 0
	for tick: int in 140:
		await _run_ticks(1)
		for car: Car in ticks:
			ticks[car] += int(car.brake == 1.0)
	var different := {}
	for count: int in ticks.values():
		different[count] = true
	assert_gt(ticks.values().min(), 0, "all reversed")
	assert_gt(different.size(), 2, "times in ticks: %s" % [ticks.values()])


# The race simulations need this to repeat a race.
func test_the_same_seed_makes_the_same_moves() -> void:
	await _add_track(OVAL)
	var cars: Array[Car] = []
	for random_seed: int in [5, 5, 6, 0, 0, 0, 0] as Array[int]:
		cars.append(_add_car(_on_line(300.0)))
		_pilot(cars[-1]).random_seed = random_seed
	await _run_ticks(1)
	_trap(cars[0])
	# How much the first car drives differently from the second and the third one, and the
	# others from each other. Two of those can make the same moves by chance, about once in 60
	# times, because a move is one of two sides and one of 30 lengths in ticks. Not all four.
	var differences: Array[float] = [0.0, 0.0, 0.0]
	for tick: int in 170:
		await _run_ticks(1)
		differences[0] += absf(cars[0].speed - cars[1].speed) + absf(cars[0].steer - cars[1].steer)
		differences[1] += absf(cars[0].speed - cars[2].speed) + absf(cars[0].steer - cars[2].steer)
		for car: Car in cars.slice(4):
			differences[2] += absf(cars[3].speed - car.speed) + absf(cars[3].steer - car.steer)
	assert_eq(differences[0], 0.0, "same seed")
	assert_gt(differences[1], 1.0, "another seed")
	assert_gt(differences[2], 1.0, "0 is random")


# Turning around takes a while, and leads backward at first.
func test_a_car_that_only_turns_around_is_not_stuck() -> void:
	var random := RandomNumberGenerator.new()
	var slow := _make_stats(250.0, 160.0, 3.5, 100.0, 500.0)
	for path: String in LAYOUTS:
		await _add_track(path)
		random.seed = 57
		var cars: Array[Car] = []
		for i: int in 30:
			cars.append(_add_car(_get_random_spot(random), STARTER if i % 2 == 0 else slow))
		var reversing := 0
		for tick: int in 420:
			await _run_ticks(1)
			for car: Car in cars:
				reversing += int(car.brake > 0.0 and car.speed <= 0.0)
		assert_eq(reversing, 0, path.get_file())
		_track.free()


# On the long straight, where walls leave no room to pass.
func test_a_car_behind_a_very_slow_one_is_not_stuck() -> void:
	await _add_track(OVAL)
	_narrow_road(Vector2(700, 630))
	var slow := _add_car(_on_line(300.0), _make_stats(40.0, 240.0, 3.5, 100.0, 700.0))
	var car := _add_car(_on_line(260.0))
	slow.add_to_group(&"cars")
	car.add_to_group(&"cars")
	var reversing := 0
	for tick: int in 300:
		await _run_ticks(1)
		reversing += int(car.brake > 0.0 and car.speed <= 0.0)
	assert_eq(reversing, 0)
	assert_lt(_pilot(car).place, 1200.0, "was held up")


# The second one hardly turns: its tightest circle is wider than the hairpins and than
# most corners it starts in.
func test_gets_away_from_any_place_and_direction() -> void:
	var random := RandomNumberGenerator.new()
	var wide := _make_stats(300.0, 160.0, 1.2, 140.0, 450.0)
	for path: String in LAYOUTS:
		await _add_track(path)
		random.seed = 109
		var counts: Dictionary[Car, LapProgress] = {}
		for i: int in 40:
			var car := _add_car(_get_random_spot(random), wide)
			counts[car] = _count_laps(car)
		await _check_first_laps(counts, 50.0)
		_track.free()


# In each group, two computer cars face each other and a parked one stands in the way.
func test_cars_that_block_each_other_all_get_away() -> void:
	var random := RandomNumberGenerator.new()
	var wide := _make_stats(300.0, 160.0, 1.2, 140.0, 450.0)
	for path: String in LAYOUTS:
		await _add_track(path)
		random.seed = 57
		var counts: Dictionary[Car, LapProgress] = {}
		for i: int in 6:
			var stats: CarStats = STARTER if i < 2 else wide
			var spot := _on_line(_length * floori(i / 2.0) / 3.0 + 45.0 * (i % 2))
			var car := _add_car(Transform2D(
					spot.get_rotation() + PI * (i % 2) + random.randf_range(-1.0, 1.0),
					spot * Vector2(0, random.randf_range(-30.0, 30.0))), stats)
			car.add_to_group(&"cars")
			counts[car] = _count_laps(car)
		for i: int in 3:
			_add_car(_on_line(_length * i / 3.0 + 120.0), STARTER, null).add_to_group(&"cars")
		await _check_first_laps(counts, 60.0)
		_track.free()


func test_drives_beside_the_line_for_a_while_after_reversing() -> void:
	await _add_track(OVAL)
	# All on the long straight, where the line runs along y = 630.
	var start := _place_of(Vector2(450, 630))
	var cars: Array[Car] = []
	var boxes: Array[StaticBody2D] = []
	for i: int in 8:
		cars.append(_add_car(_on_line(start)))
	await _run_ticks(1)
	for car: Car in cars:
		boxes.append(_trap(car))
	for tick: int in 90:
		await _run_ticks(1)
		if cars[0].brake == 1.0:
			break
	for box: StaticBody2D in boxes:
		box.free()
	# This one is put down somewhere else, so it has nothing to get past.
	cars[7].reset_to(_on_line(start))
	var least_aside := INF
	var most_after := 0.0
	var most_after_reset := 0.0
	var sides := {}
	for tick: int in 270:
		await _run_ticks(1)
		for car: Car in cars.slice(0, 7):
			var aside := car.position.y - 630.0
			if car.position.x > 570.0 and car.position.x < 590.0:
				least_aside = minf(least_aside, absf(aside))
				sides[signf(aside)] = true
			elif car.position.x > 880.0 and car.position.x < 910.0:
				most_after = maxf(most_after, absf(aside))
		if tick < 90:
			most_after_reset = maxf(most_after_reset, absf(cars[7].position.y - 630.0))
	gut.p("%.0f px beside the line, later at most %.0f" % [least_aside, most_after])
	assert_between(least_aside, 20.0, 45.0, "beside the obstacle")
	assert_eq(sides.size(), 2, "some on the left, some on the right")
	assert_lt(most_after, 12.0, "back on the line")
	assert_lt(most_after_reset, 1.0, "never beside it")


# Two computer cars on the same line in opposite directions, so they meet nose to nose twice
# per lap. Reversing has to be enough, or they would send each other back again and again.
func test_two_cars_that_meet_head_on_get_past_each_other() -> void:
	await _add_track(OVAL)
	var opposite := Path2D.new()
	opposite.curve = Curve2D.new()
	var points := _line.curve.get_baked_points()
	points.reverse()
	for point: Vector2 in points:
		opposite.curve.add_point(point)
	_track.add_child(opposite)
	var car := _add_car(_on_line(300.0))
	var other := _add_car(_on_line(900.0) * Transform2D(PI, Vector2.ZERO))
	_pilot(other).racing_line = opposite
	_pilot(other).gates = null
	car.add_to_group(&"cars")
	other.add_to_group(&"cars")
	var laps := _count_laps(car)
	var resets := 0
	for tick: int in 60 * 60:
		var before := car.global_position
		await _run_ticks(1)
		resets += int(car.global_position.distance_to(before) > 25.0)
		if laps.laps == 3:
			break
	assert_eq(laps.laps, 3)
	assert_lte(resets, 1, "times put back")


# The race against the computer as people play it. It waits through a long countdown and a
# pause, and then the player pushes against its nose all the time.
func test_finishes_a_race_against_a_player_who_blocks_it() -> void:
	var race: Race = RACE_SCENE.instantiate()
	race.countdown_seconds = 4.0
	var car: Car = race.get_node(^"Cars/Car2")
	var rival: Car = race.get_node(^"Cars/Car")
	var pusher := Pusher.new()
	pusher.target = car
	rival.add_child(pusher)
	rival.driver = pusher
	add_child_autofree(race)
	_use_track(race.get_node(^"Track"))
	_pilot(car).random_seed = 57
	var standings: Standings = race.get_node(^"Standings")
	await _run_ticks(200)
	get_tree().paused = true
	await _run_ticks(200)
	get_tree().paused = false
	while race.state == Race.State.COUNTDOWN:
		await _run_ticks(1)
	# Nose to nose on the line, so that it cannot slip by.
	car.reset_to(_on_line(_place_of(car.global_position)))
	rival.reset_to(car.global_transform * Transform2D(PI, Vector2(32, 0)))

	var resets := 0
	var braked_early := 0
	for tick: int in 60 * 90:
		var before := car.global_position
		var left := standings._get_distance_left(car)
		var laps := race.get_laps(car)
		var position := standings.get_position(car)
		await _run_ticks(1)
		if tick < 50:
			braked_early += int(car.brake > 0.0)
		if race.get_laps(car) == Race.LAP_COUNT:
			break
		if car.global_position.distance_to(before) > 25.0:
			resets += 1
			assert_eq(race.get_laps(car), laps, "no lap")
			assert_gt(standings._get_distance_left(car), left - 5.0, "no way")
			assert_gte(standings.get_position(car), position, "no position")
	gut.p("put back %d times" % resets)
	assert_eq(braked_early, 0, "neither the countdown nor the pause counted")
	assert_gt(resets, 0)
	assert_eq(race.get_laps(car), Race.LAP_COUNT)

	# After the finish it stays where it stops.
	rival.driver = null
	rival.controls_enabled = false
	rival.reset_to(_on_line(1200.0))
	await _run_ticks(120)
	var stopped := car.global_position
	await _run_ticks(240)
	assert_eq(car.global_position, stopped)


func _add_track(path: String) -> void:
	# So that nothing is added in the middle of a tick.
	await get_tree().physics_frame
	_use_track((load(path) as PackedScene).instantiate())
	add_child_autofree(_track)


func _use_track(track: Track) -> void:
	_track = track
	_line = track.get_node(^"RacingLine")
	_length = _line.curve.get_baked_length()


func _on_line(offset: float) -> Transform2D:
	return _line.curve.sample_baked_with_rotation(fposmod(offset, _length))


func _place_of(point: Vector2) -> float:
	return _line.curve.get_closest_offset(point)


func _gate_place(gate: int) -> float:
	return _place_of((_track.get_node(^"Gates").get_child(gate) as Gate).position)


## Returns any place on the road and any direction, but not inside a wall.
func _get_random_spot(random: RandomNumberGenerator) -> Transform2D:
	var aside := _track.road_width / 2.0 - 16.0
	var on_line := _on_line(random.randf() * _length)
	return Transform2D(random.randf_range(-PI, PI),
			on_line * Vector2(0, random.randf_range(-aside, aside)))


func _make_stats(max_speed: float, acceleration: float, steer_rate: float,
		steer_full_speed: float, lateral_grip: float) -> CarStats:
	var stats: CarStats = STARTER.duplicate()
	stats.max_speed = max_speed
	stats.acceleration = acceleration
	stats.steer_rate = steer_rate
	stats.steer_full_speed = steer_full_speed
	stats.lateral_grip = lateral_grip
	return stats


## Adds a car, parked if [param pilot] is null. It drives through others until it is put in
## the group [code]cars[/code].
func _add_car(spot: Transform2D, stats := STARTER, pilot: ComputerDriver = Counting.new()) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.remove_from_group(&"cars")
	car.stats = stats
	car.transform = spot
	if pilot != null:
		car.driver = _make_pilot(car, pilot)
	_track.add_child(car)
	return car


func _make_pilot(car: Car, pilot: ComputerDriver) -> ComputerDriver:
	pilot.name = "Pilot"
	pilot.racing_line = _line
	pilot.gates = _track.get_node(^"Gates")
	# The same in every run of the tests, but different for each car.
	_seed += 1
	pilot.random_seed = _seed
	car.add_child(pilot)
	return pilot


func _pilot(car: Car) -> ComputerDriver:
	return car.driver


## Builds walls around the car, with 6 px of room on each side.
func _trap(car: Car) -> StaticBody2D:
	var box := StaticBody2D.new()
	box.transform = car.transform
	for side: Vector2 in [Vector2(25, 0), Vector2(-25, 0), Vector2(0, 19), Vector2(0, -19)]:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(10, 48) if side.y == 0.0 else Vector2(60, 10)
		var wall := CollisionShape2D.new()
		wall.shape = shape
		wall.position = side
		box.add_child(wall)
	_track.add_child(box)
	return box


## Leaves 40 px of road for 500 px, along a straight that runs to the right.
func _narrow_road(center: Vector2) -> void:
	var walls := StaticBody2D.new()
	walls.position = center
	for side: float in [-25.0, 25.0] as Array[float]:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(500, 10)
		var wall := CollisionShape2D.new()
		wall.shape = shape
		wall.position.y = side
		walls.add_child(wall)
	_track.add_child(walls)


func _count_laps(car: Car) -> LapProgress:
	var gates := _track.get_node(^"Gates").get_children()
	var laps := LapProgress.new(gates.size())
	for i: int in gates.size():
		var gate: Gate = gates[i]
		gate.watch(car)
		gate.crossed.connect(func(crossing: Car, _seconds_ago: float) -> void:
			if crossing == car:
				laps.cross_gate(i))
	return laps


## Lets the cars drive until each has a lap, and checks every time one is put back. A car
## that nobody can touch is switched off after its lap, to save time.
func _check_first_laps(counts: Dictionary[Car, LapProgress], seconds: float) -> void:
	var resets := 0
	var most_gained := 0.0
	var landed_on_another := 0
	for tick: int in roundi(seconds * 60.0):
		var positions: Dictionary[Car, Vector2] = {}
		for car: Car in counts:
			positions[car] = car.global_position
		await _run_ticks(1)
		for car: Car in counts:
			if counts[car].laps > 0 and not car.is_in_group(&"cars"):
				car.process_mode = Node.PROCESS_MODE_DISABLED
			if car.global_position.distance_to(positions[car]) < 25.0:
				continue
			resets += 1
			var gain := _place_of(car.global_position) - _place_of(positions[car])
			most_gained = maxf(most_gained, wrapf(gain, -_length / 2.0, _length / 2.0))
			if not car.is_in_group(&"cars"):
				continue
			for other: Car in get_tree().get_nodes_in_group(&"cars"):
				if other != car and other.global_position.distance_to(car.global_position) < 28.0:
					landed_on_another += 1
		if counts.values().all(func(laps: LapProgress) -> bool: return laps.laps > 0):
			break
	gut.p("%s: put back %d times" % [_track.scene_file_path.get_file(), resets])
	assert_lt(most_gained, 5.0, "px gained by being put back")
	assert_eq(landed_on_another, 0, "never onto another car")
	for car: Car in counts:
		assert_gt(counts[car].laps, 0, "drives a lap, now at %s" % car.global_position)


func _drive_to(car: Car, place: float) -> void:
	for tick: int in LONG_ENOUGH:
		if _place_of(car.global_position) >= place:
			return
		await _run_ticks(1)


func _run_until_lap(laps: LapProgress, seconds: float) -> void:
	for tick: int in roundi(seconds * 60.0):
		if laps.laps > 0:
			return
		await _run_ticks(1)


## Returns false if the car is not put back in time.
func _wait_for_reset(car: Car) -> bool:
	var pilot: Counting = car.driver
	var before := pilot.times_put_back
	for tick: int in LONG_ENOUGH:
		await _run_ticks(1)
		if pilot.times_put_back > before:
			return true
	return false


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
