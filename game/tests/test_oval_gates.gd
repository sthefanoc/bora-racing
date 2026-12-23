extends GutTest
## Drives cars around the test oval to check that its gates and [LapProgress]
## count driven laps and nothing else. Cars pass through one another, so several
## share the track and each test takes only as long as its slowest car.

const TRACK_SCENE := preload("res://tracks/test_oval.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
## Plenty for the slowest test. A stuck car stops the drive here.
const TIME_LIMIT := 60.0
const FINISH := 3
## How far a car is moved to skip a gate, in px.
const JUMP := 60.0


## Follows a line beside the racing line and keeps a record of the drive.
class Pilot extends Driver:
	const LOOK_AHEAD := 70.0
	const STEER_GAIN := 4.0

	var car: Car
	var progress: LapProgress
	var line: Curve2D
	## Px to the right of the racing line.
	var lane := 0.0
	var pace := 1.0
	## 1 to drive in race direction, -1 against it.
	var direction := 1.0
	## Every crossing the gates reported, valid or not.
	var crossings: Array[int] = []
	## Way driven along the line since the start, in px. Negative going backward.
	var travelled := 0.0
	## Greatest distance from the racing line, in px, to either side.
	var farthest_left := 0.0
	var farthest_right := 0.0

	var _last_offset := -1.0

	func drive(_car: Car) -> void:
		var length := line.get_baked_length()
		var offset := line.get_closest_offset(car.position)
		if _last_offset >= 0.0:
			travelled += wrapf(offset - _last_offset, -length / 2, length / 2)
		_last_offset = offset
		var side := (line.sample_baked_with_rotation(offset).affine_inverse() * car.position).y
		farthest_left = minf(farthest_left, side)
		farthest_right = maxf(farthest_right, side)

		var ahead := line.sample_baked_with_rotation(
				fposmod(offset + LOOK_AHEAD * direction, length))
		var target := ahead * Vector2(0, lane)
		var turn := angle_difference(car.rotation, car.position.angle_to_point(target))
		car.steer = clampf(turn * STEER_GAIN, -1.0, 1.0)
		car.throttle = pace


var _track: Track
var _line: Curve2D
var _gates: Array[Gate] = []
var _pilots: Dictionary[Car, Pilot] = {}


func before_each() -> void:
	_gates.clear()
	_pilots.clear()
	_track = add_child_autofree(TRACK_SCENE.instantiate())
	_line = (_track.get_node(^"RacingLine") as Path2D).curve
	for node: Node in _track.get_node(^"Gates").get_children():
		var gate := node as Gate
		gate.crossed.connect(_on_gate_crossed.bind(_gates.size()))
		_gates.append(gate)


func test_three_circuits_count_three_laps_for_each_car() -> void:
	var middle := _add_pilot()
	var slow := _add_pilot()
	slow.pace = 0.5
	var left := _add_pilot()
	left.lane = -70.0
	var right := _add_pilot()
	right.lane = 70.0
	var expected: Array[int] = [FINISH]
	for lap: int in 3:
		expected.append_array([0, 1, 2, FINISH])

	assert_true(await _drive_until(func() -> bool:
		return _all(func(pilot: Pilot) -> bool: return pilot.progress.laps >= 3)), "all finished")
	for pilot: Pilot in _pilots.values():
		# Cars that finished early drove on, so compare only the first three laps.
		assert_eq(pilot.crossings.slice(0, expected.size()), expected, "every gate once per lap")
	assert_gt(middle.progress.laps, slow.progress.laps, "cars keep separate counts")
	# The middle of a car sliding along the wall is 7 px from it.
	assert_lt(left.farthest_left, -60.0, "drove along the left wall")
	assert_gt(right.farthest_right, 60.0, "drove along the right wall")


func test_laps_match_the_distance_driven() -> void:
	var pilot := _add_pilot()
	await _drive_until(func() -> bool: return pilot.progress.laps == 1)
	var start := _line.get_closest_offset(_start().origin)
	var finish := _line.get_closest_offset(_gates[FINISH].position)
	assert_almost_eq(pilot.travelled, _line.get_baked_length() + finish - start, 10.0)


func test_a_lap_with_any_checkpoint_skipped_does_not_count() -> void:
	# Each car jumps over another checkpoint, which the walls do not allow.
	var pilots: Array[Pilot] = [_add_pilot(), _add_pilot(), _add_pilot()]
	for i: int in 3:
		var gate := _line.get_closest_offset(_gates[i].position)
		await _drive_until(func() -> bool:
			return absf(_line.get_closest_offset(pilots[i].car.position) - gate + JUMP / 2) < 6.0)
		pilots[i].car.reset_to(_line.sample_baked_with_rotation(gate + JUMP / 2))

	await _drive_until(func() -> bool:
		return _all(func(pilot: Pilot) -> bool: return pilot.crossings.count(FINISH) == 2))
	for i: int in 3:
		assert_eq(pilots[i].crossings.count(i), 0, "checkpoint %d was skipped" % i)
		assert_eq(pilots[i].progress.laps, 0, "without checkpoint %d" % i)

	await _drive_until(func() -> bool:
		return _all(func(pilot: Pilot) -> bool: return pilot.crossings.count(FINISH) == 3))
	for i: int in 3:
		assert_eq(pilots[i].progress.laps, 1, "clean circuit after skipping %d" % i)


func test_driving_across_the_finish_again_and_again_does_not_count() -> void:
	var pilot := _add_pilot()
	var car := pilot.car
	var finish := _gates[FINISH].position.x
	for i: int in 3:
		pilot.pace = 0.5
		car.brake = 0.0
		await _drive_until(func() -> bool: return car.position.x > finish + 20)
		pilot.pace = 0.0
		car.brake = 1.0
		await _drive_until(func() -> bool: return car.position.x < finish - 20)
	assert_eq(pilot.crossings, [FINISH, FINISH, FINISH] as Array[int], "only forward crossings")
	assert_eq(pilot.progress.laps, 0)

	car.brake = 0.0
	pilot.pace = 1.0
	await _drive_until(func() -> bool: return pilot.crossings.count(FINISH) == 5)
	assert_eq(pilot.progress.laps, 1, "clean circuit counts")


func test_a_backward_circuit_does_not_count() -> void:
	var pilot := _add_pilot()
	# Slow enough to turn around on the road.
	pilot.pace = 0.4
	pilot.direction = -1.0
	await _drive_until(func() -> bool: return pilot.travelled < -_line.get_baked_length() - 50.0)
	assert_eq(pilot.crossings, [] as Array[int], "no gate reported it")

	pilot.direction = 1.0
	await _drive_until(func() -> bool: return pilot.crossings.count(FINISH) == 2)
	assert_eq(pilot.crossings, [FINISH, 0, 1, 2, FINISH] as Array[int])
	assert_eq(pilot.progress.laps, 1, "clean circuit counts")


func test_turning_around_at_the_finish_does_not_count() -> void:
	# Passes the last checkpoint and the finish, turns back over both, and comes
	# forward again.
	var pilot := _add_pilot()
	pilot.pace = 0.4
	await _drive_until(func() -> bool: return pilot.progress.laps == 1)
	for i: int in 2:
		pilot.direction = -1.0
		await _drive_until(func() -> bool:
			return pilot.travelled < _line.get_baked_length() - 600.0)
		pilot.direction = 1.0
		await _drive_until(func() -> bool:
			return pilot.travelled > _line.get_baked_length() + 100.0)
	assert_eq(pilot.crossings.slice(-4), [2, FINISH, 2, FINISH] as Array[int])
	assert_eq(pilot.progress.laps, 1)


func _on_gate_crossed(car: Car, _seconds_ago: float, gate: int) -> void:
	_pilots[car].crossings.append(gate)
	_pilots[car].progress.cross_gate(gate)


func _add_pilot() -> Pilot:
	var car: Car = CAR_SCENE.instantiate()
	car.stats = FIXED_STATS
	add_child_autofree(car)
	car.reset_to(_start())
	var pilot := Pilot.new()
	pilot.car = car
	pilot.line = _line
	pilot.progress = LapProgress.new(_gates.size())
	car.add_child(pilot)
	car.driver = pilot
	_pilots[car] = pilot
	for gate: Gate in _gates:
		gate.watch(car)
	return pilot


func _start() -> Transform2D:
	return (_track.get_node(^"Starts/Start1") as Marker2D).global_transform


func _all(is_true: Callable) -> bool:
	return _pilots.values().all(is_true)


## Lets the cars drive until [param is_done] returns true or time is up, which
## fails the test.
func _drive_until(is_done: Callable) -> bool:
	for tick: int in roundi(TIME_LIMIT * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if is_done.call():
			return true
	fail_test("the cars did not get there in time")
	return false
