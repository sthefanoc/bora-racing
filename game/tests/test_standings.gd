extends GutTest
## Checks the positions during a race, mostly against a second calculation that shares
## nothing with the first: it finds crossings and distances from the cars' places alone.

const VERSUS_SCENE := preload("res://race/versus.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const LEAD := Standings.LEAD
## What the two calculations may differ by, in px.
const TOLERANCE := 3.0
const TIME_LIMIT := 120.0


## Drives around at random: all over the road, at any speed, backward in reverse, and
## now and then the wrong way.
class WildDriver extends Driver:
	var line: Curve2D
	var random := RandomNumberGenerator.new()

	var _lane := 0.0
	var _pace := 1.0
	var _direction := 1.0
	var _reverses := false
	var _ticks_left := 0

	func drive(car: Car) -> void:
		_ticks_left -= 1
		if _ticks_left < 0:
			_ticks_left = random.randi_range(20, 120)
			_lane = random.randf_range(-62.0, 62.0)
			_direction = -1.0 if random.randf() < 0.08 else 1.0
			_reverses = random.randf() < 0.08
			_pace = random.randf_range(0.5, 1.0) if _direction > 0.0 else 0.4
		var length := line.get_baked_length()
		var offset := line.get_closest_offset(car.position)
		var ahead := line.sample_baked_with_rotation(fposmod(offset + 70.0 * _direction, length))
		var turn := angle_difference(car.rotation, car.position.angle_to_point(ahead * Vector2(0, _lane)))
		car.steer = clampf(turn * 4.0, -1.0, 1.0)
		car.throttle = _pace
		car.brake = 1.0 if _reverses else 0.0


## Knows how far one car still has to drive, from nothing but where it is each tick.
class Truth:
	var finish_time := INF
	var laps := 0

	var _car: Car
	var _gates: Node
	var _next := 0
	var _start: Vector2
	var _before: Vector2
	var _points: PackedVector2Array
	# Measured once, because adding them up every time makes the test slow: the way
	# from the first point to each point, and to each gate.
	var _ways: Array[float] = [0.0]
	var _gate_ways: Array[float] = []

	func _init(car: Car, gates: Node, points: PackedVector2Array) -> void:
		_car = car
		_gates = gates
		_start = car.global_position
		_before = _start
		_points = points
		for i: int in points.size() - 1:
			_ways.append(_ways[-1] + points[i].distance_to(points[i + 1]))
		for gate: Gate in gates.get_children():
			_gate_ways.append(_get_way(gate.global_position))

	## Call after each tick, which ended at [param time].
	func look(time: float) -> void:
		var now := _car.global_position
		var from := _before
		_before = now
		if laps == Race.LAP_COUNT:
			return
		# Farther than any car drives in a tick, so this was R or the end of an explosion.
		# Only R puts it on the grid.
		if from.distance_to(now) > 12.0:
			if now.distance_to(_start) < 7.0:
				_next = 0
			return
		var gate: Gate = _gates.get_child(_next)
		var across := gate.global_transform.y * gate.width / 2.0
		var place: Variant = Geometry2D.segment_intersects_segment(
				from, now, gate.global_position - across, gate.global_position + across)
		if place == null or (now - from).dot(gate.global_transform.x) <= 0.0:
			return
		_next += 1
		if _next == _gates.get_child_count():
			_next = 0
			laps += 1
			if laps == Race.LAP_COUNT:
				var rest := (place as Vector2).distance_to(now) / from.distance_to(now)
				finish_time = time - rest / Engine.physics_ticks_per_second

	## Goes from gate to gate up to the last finish and adds up the ways.
	func get_way_left() -> float:
		var place := _get_way(_car.global_position)
		var left := 0.0
		var lap := laps
		var next := _next
		while lap < Race.LAP_COUNT:
			left += fposmod(_gate_ways[next] - place, _ways[-1])
			place = _gate_ways[next]
			next += 1
			if next == _gate_ways.size():
				next = 0
				lap += 1
		return left

	# From the first point to the one on the line that is closest to the place.
	func _get_way(place: Vector2) -> float:
		var way := 0.0
		var closest := INF
		for i: int in _points.size() - 1:
			var point := Geometry2D.get_closest_point_to_segment(place, _points[i], _points[i + 1])
			var distance := point.distance_squared_to(place)
			if distance < closest:
				closest = distance
				way = _ways[i] + _points[i].distance_to(point)
		return way


var _race: Race
var _standings: Standings
var _cars: Array[Car] = []
var _curve: Curve2D


func after_each() -> void:
	_send_reset_key(false)


func test_random_driving_matches_a_second_calculation() -> void:
	for run: int in 3:
		await _compare_random_driving(false, run)


# Two straights side by side, with only 10 px between their edges.
func test_random_driving_where_the_road_runs_beside_itself() -> void:
	for run: int in 3:
		await _compare_random_driving(true, run)


func test_cars_on_both_sides_of_the_same_wall() -> void:
	await _add_race(2, true)
	# Player 1 on the way back and player 2 on the way out, 34 px apart. The next gate
	# is ahead of each.
	_pass_gates(_cars[0], 1)
	_put(_cars[0], Vector2(850, 508), PI)
	_put(_cars[1], Vector2(850, 542))
	await _run_ticks(2)
	assert_eq(_positions(), [1, 2] as Array[int])
	_pass_gates(_cars[1], 1)
	_put(_cars[1], Vector2(840, 508), PI)
	_put(_cars[0], Vector2(850, 542))
	await _run_ticks(2)
	assert_eq(_positions(), [2, 1] as Array[int])


func test_level_cars_are_both_first_until_one_gets_ahead() -> void:
	for faster: int in 2:
		await _add_race(2, false, 0.5)
		assert_eq(_positions(), [1, 1] as Array[int], "from the first frame")
		await _run_ticks(25)
		assert_eq(_positions(), [1, 1] as Array[int], "on the grid")
		var last_gap := 0.0
		for tick: int in 60:
			_cars[faster].throttle = 1.0
			await _run_ticks(1)
			last_gap = _cars[faster].position.x - _cars[1 - faster].position.x
			if last_gap > LEAD:
				break
			assert_eq(_positions(), [1, 1] as Array[int], "%f px ahead" % last_gap)
		# Nobody has crossed the finish line yet.
		assert_between(last_gap, LEAD, LEAD + 6.0)
		assert_lt(_cars[faster].position.x, 430.0)
		assert_eq(_positions(), _with_first(faster))
		_race.free()


func test_side_by_side_does_not_flicker() -> void:
	await _add_race(2)
	# Along a straight and around the bend after it, over checkpoint 1.
	_put_on_line(_cars[0], 420.0)
	_put_on_line(_cars[1], 400.0)
	await _run_ticks(2)
	assert_eq(_positions(), [1, 2] as Array[int])
	for step: int in 200:
		var place := 400.0 + step * 6.0
		# Each is up to 9 px ahead in turn. Not taken from LEAD, which this protects.
		var wobble := 4.5 if step % 2 == 0 else -4.5
		_drive_past(_cars[0], place + wobble)
		_drive_past(_cars[1], place - wobble)
		await _run_ticks(1)
		if _positions() != _with_first(0):
			fail_test("changed at %f px" % place)
			return
	assert_eq(_race.get_next_gate(_cars[0]), 1, "passed the checkpoint")
	# A clear lead counts at once, and falling back a little does not undo it.
	var end := 400.0 + 200 * 6.0
	_put_on_line(_cars[1], end + LEAD + 2.0)
	_put_on_line(_cars[0], end)
	await _run_ticks(1)
	assert_eq(_positions(), [2, 1] as Array[int])
	_put_on_line(_cars[1], end - LEAD + 2.0)
	await _run_ticks(1)
	assert_eq(_positions(), [2, 1] as Array[int])


func test_a_car_can_gain_two_positions_at_once() -> void:
	await _add_race(3)
	for i: int in 3:
		_put(_cars[i], Vector2(800 - 100 * i, 630))
	await _run_ticks(2)
	assert_eq(_positions(), [1, 2, 3] as Array[int])
	_put(_cars[2], Vector2(900, 630))
	await _run_ticks(1)
	assert_eq(_positions(), [2, 3, 1] as Array[int])


# The gates and the line may disagree by a few px about whether a car has passed.
func test_just_past_a_gate_that_has_not_reported_is_not_a_lap_behind() -> void:
	await _add_race(2)
	var gate := _curve.get_closest_offset(
			(_race.get_node(^"Track/Gates/Checkpoint1") as Gate).position)
	_put_on_line(_cars[0], gate + 3.0)
	_put_on_line(_cars[1], gate - 100.0)
	await _run_ticks(2)
	assert_eq(_race.get_next_gate(_cars[0]), 0)
	assert_eq(_positions(), [1, 2] as Array[int])


func test_laps_and_gates_count_more_than_the_place_on_the_road() -> void:
	await _add_race(2)
	# Player 2 is a lap up and further back on the road.
	_pass_gates(_cars[1], 4)
	_put(_cars[0], Vector2(800, 630))
	_put(_cars[1], Vector2(500, 630))
	await _run_ticks(2)
	assert_eq(_positions(), [2, 1] as Array[int])
	# Both are in the same lap now, but player 1 has missed the first checkpoint.
	_pass_gates(_cars[0], 4)
	_pass_gates(_cars[1], 1)
	_put(_cars[0], Vector2(700, 90), PI)
	_put(_cars[1], Vector2(760, 90), PI)
	await _run_ticks(2)
	assert_eq(_positions(), [2, 1] as Array[int])


func test_driving_back_loses_the_lead() -> void:
	await _add_race(2)
	_put(_cars[0], Vector2(700, 600))
	_put(_cars[1], Vector2(600, 660))
	await _run_ticks(2)
	assert_eq(_positions(), [1, 2] as Array[int])
	for tick: int in 180:
		_cars[0].brake = 1.0
		await _run_ticks(1)
	assert_lt(_cars[0].position.x, 580.0, "backed up past the other")
	assert_eq(_positions(), [2, 1] as Array[int])
	# Back over the finish line right after the start is no lap in hand.
	_put(_cars[0], Vector2(440, 600))
	_put(_cars[1], Vector2(380, 660))
	await _run_ticks(2)
	assert_eq(_positions(), [1, 2] as Array[int])


func test_r_keeps_only_whole_laps() -> void:
	await _add_race(2)
	_pass_gates(_cars[0], 4)
	_pass_gates(_cars[1], 3)
	_put(_cars[0], Vector2(500, 630))
	_put(_cars[1], Vector2(200, 630))
	await _run_ticks(2)
	assert_eq(_positions(), [1, 2] as Array[int])
	_send_reset_key(true)
	await _run_ticks(3)
	assert_eq(_positions(), [1, 2] as Array[int], "a lap ahead")
	_send_reset_key(false)

	# With the same laps, a lead inside the lap is gone. The order stays until the
	# other one gets ahead.
	_pass_gates(_cars[1], 4)
	_put(_cars[1], Vector2(700, 630))
	await _run_ticks(2)
	assert_eq(_positions(), [2, 1] as Array[int])
	_send_reset_key(true)
	await _run_ticks(3)
	assert_eq(_positions(), [2, 1] as Array[int], "level")
	_put(_cars[0], Vector2(415, 630))
	await _run_ticks(2)
	assert_eq(_positions(), [1, 2] as Array[int])


func test_a_finished_car_stays_first_wherever_it_goes() -> void:
	await _add_race(2)
	_pass_gates(_cars[1], 12)
	await _run_ticks(2)
	assert_eq(_positions(), [2, 1] as Array[int])
	_put(_cars[1], Vector2(200, 630))
	_pass_gates(_cars[0], 11)
	_put(_cars[0], Vector2(425, 630))
	await _run_ticks(2)
	assert_eq(_positions(), [2, 1] as Array[int])


func test_after_the_race_nobody_gains_a_position() -> void:
	await _add_race(2)
	_put(_cars[0], Vector2(700, 600))
	_put(_cars[1], Vector2(600, 660))
	await _run_ticks(2)
	_race.end_race()
	_put(_cars[1], Vector2(800, 660))
	await _run_ticks(5)
	assert_eq(_positions(), [1, 2] as Array[int])


# Both cars finish in one tick, in either order and level.
func test_agrees_with_the_results_in_a_close_finish() -> void:
	for distances: Array in [[1.0, 3.0], [3.0, 1.0], [2.0, 2.0]]:
		await _add_race(2)
		var results := _collect_results()
		for i: int in 2:
			_pass_gates(_cars[i], 11)
			_put(_cars[i], Vector2(424.0 - distances[i], _cars[i].position.y))
			_cars[i].speed = FIXED_STATS.max_speed
			_cars[i].throttle = 1.0
		await _run_ticks(4)
		assert_eq(results.size(), 2, "both finished")
		for result: CarResult in results:
			assert_eq(_standings.get_position(result.car), result.position, str(distances))
		_race.free()


func _compare_random_driving(road_beside_itself: bool, run: int) -> void:
	await _add_race(4, road_beside_itself)
	# Saves a fifth of the time. test_hud.gd checks the HUD.
	_race.get_node(^"HUD").set_process(false)
	# Few and long pieces on the straights. The game measures along other points.
	var points := _curve.tessellate(6, 1.0)
	var truths: Array[Truth] = []
	for car: Car in _cars:
		var driver := WildDriver.new()
		driver.line = _curve
		driver.random.seed = run * 100 + car.get_index()
		car.add_child(driver)
		car.driver = driver
		truths.append(Truth.new(car, _race.get_node(^"Track/Gates"), points))
	var results := _collect_results()
	var compared := 0
	var mistakes: Array[String] = []
	var leaders: Dictionary[int, bool] = {}

	# One has passed already.
	var ticks := 1
	while _race.state == Race.State.RUNNING and ticks < TIME_LIMIT * 60:
		await _run_ticks(1)
		ticks += 1
		for truth: Truth in truths:
			truth.look(ticks / 60.0)
		# R for everyone, once.
		if ticks == 500:
			_send_reset_key(true)
			_send_reset_key(false)
		if ticks % 7 != 0:
			continue
		var ways: Array[float] = []
		for truth: Truth in truths:
			ways.append(truth.get_way_left())
		var places := _positions()
		leaders[places.find(1)] = true
		for a: int in _cars.size():
			if _race.get_laps(_cars[a]) != truths[a].laps:
				mistakes.append("tick %d: laps of car %d" % [ticks, a])
			for b: int in _cars.size():
				var is_ahead := ways[a] < ways[b] - LEAD - TOLERANCE
				if ways[a] == 0.0 and ways[b] == 0.0:
					is_ahead = truths[a].finish_time < truths[b].finish_time - 0.0005
				if not is_ahead:
					continue
				compared += 1
				if places[a] >= places[b]:
					mistakes.append("tick %d: car %d (%f) and %d (%f) at %s"
							% [ticks, a, ways[a], b, ways[b], places])

	assert_eq(mistakes.slice(0, 5), [] as Array[String], "run %d" % run)
	assert_gt(compared, 1000, "comparisons")
	assert_gt(leaders.size(), 1, "the lead changed")
	assert_eq(_race.state, Race.State.RESULTS, "somebody finished")
	for result: CarResult in results:
		assert_eq(_standings.get_position(result.car), result.position)
	gut.p("run %d: %d comparisons in %d ticks, leaders %s, %d finished"
			% [run, compared, ticks, leaders.keys(), results.size()])
	_race.free()


## Starts a versus race whose cars have no drivers. With more than two cars it adds
## places on the grid.
func _add_race(car_count: int, road_beside_itself := false, countdown_seconds := 0.0) -> void:
	await get_tree().physics_frame
	_race = VERSUS_SCENE.instantiate()
	_race.countdown_seconds = countdown_seconds
	if road_beside_itself:
		_fold_road(_race.get_node(^"Track") as Track)
	var parent := _race.get_node(^"Cars")
	var first: Marker2D = _race.get_node(^"Track/Starts/Start1")
	for i: int in car_count - 2:
		parent.add_child(CAR_SCENE.instantiate())
		var marker := Marker2D.new()
		marker.position = first.position - Vector2(0, 22 * (i + 1))
		first.get_parent().add_child(marker)
	_cars.clear()
	for car: Car in parent.get_children():
		car.driver = null
		car.stats = FIXED_STATS
		_cars.append(car)
	_standings = _race.get_node(^"Standings")
	_curve = (_race.get_node(^"Track/RacingLine") as Path2D).curve
	add_child_autofree(_race)
	if countdown_seconds == 0.0:
		# Laps count from the first tick on.
		await _run_ticks(1)


# Out along y = 600 and back along y = 450.
func _fold_road(track: Track) -> void:
	const ACROSS := Vector2(41.42, 0)
	const DOWN := Vector2(0, 41.42)
	var curve := Curve2D.new()
	curve.add_point(Vector2(200, 600))
	curve.add_point(Vector2(1000, 600), Vector2.ZERO, ACROSS)
	curve.add_point(Vector2(1075, 525), DOWN, -DOWN)
	curve.add_point(Vector2(1000, 450), ACROSS, Vector2.ZERO)
	curve.add_point(Vector2(200, 450), Vector2.ZERO, -ACROSS)
	curve.add_point(Vector2(125, 525), -DOWN, DOWN)
	curve.add_point(Vector2(200, 600), -ACROSS)
	(track.get_node(^"RacingLine") as Path2D).curve = curve
	var gates: Array[Transform2D] = [
		Transform2D(0.0, Vector2(900, 600)),
		Transform2D(PI, Vector2(800, 450)),
		Transform2D(PI, Vector2(300, 450)),
		Transform2D(0.0, Vector2(430, 600)),
	]
	for i: int in gates.size():
		(track.get_node(^"Gates").get_child(i) as Gate).transform = gates[i]
	(track.get_node(^"Starts/Start1") as Marker2D).position = Vector2(400, 600)
	(track.get_node(^"Starts/Start2") as Marker2D).position = Vector2(400, 635)


func _put(car: Car, place: Vector2, angle := 0.0) -> void:
	car.reset_to(Transform2D(angle, place))


# Cars on the same line would push each other aside.
func _put_on_line(car: Car, offset: float) -> void:
	car.remove_from_group(&"cars")
	car.reset_to(_curve.sample_baked_with_rotation(offset))


# Puts the car there and reports the gates on the way, like a car that drove.
func _drive_past(car: Car, offset: float) -> void:
	var before := _curve.get_closest_offset(car.position)
	for gate: Gate in _race.get_node(^"Track/Gates").get_children():
		var place := _curve.get_closest_offset(gate.position)
		if before < place and offset >= place:
			gate.crossed.emit(car, 0.0)
	_put_on_line(car, offset)


## Reports the next [param count] gates in order, the way the gates do.
func _pass_gates(car: Car, count: int) -> void:
	var gates := _race.get_node(^"Track/Gates")
	for i: int in count:
		(gates.get_child(_race.get_next_gate(car)) as Gate).crossed.emit(car, 0.0)


func _positions() -> Array[int]:
	var positions: Array[int] = []
	for car: Car in _cars:
		positions.append(_standings.get_position(car))
	return positions


func _with_first(index: int) -> Array[int]:
	return [1, 2] if index == 0 else [2, 1]


func _collect_results() -> Array[CarResult]:
	var results: Array[CarResult] = []
	_race.results_ready.connect(func(delivered: Array[CarResult]) -> void:
		results.append_array(delivered))
	return results


func _send_reset_key(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
