extends GutTest
## Checks what a wall does to a car: its speed, the way out and [signal Car.wall_hit].

const CAR_SCENE := preload("res://car/car.tscn")
# Expected numbers below belong to these stats, so tuning the starter car does not
# change them.
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const OVAL_SCENE := preload("res://tracks/test_oval.tscn")
const TOLERANCE := 0.05
const CAR_LENGTH := 28.0


## Feels the listed values of [method Car._get_into_wall], one per tick, before it
## feels the real walls again.
class MisledCar extends Car:
	var readings: Array[float] = []

	func _get_into_wall() -> float:
		var real := super()
		return real if readings.is_empty() else readings.pop_front()


## Follows one edge of the road while pointing into it by a fixed angle.
class WallRider extends Driver:
	var line: Curve2D
	## 1 for the wall to the right of the racing line, -1 for the left.
	var side := 1.0
	## 1 to drive in race direction, -1 against it.
	var direction := 1.0
	var push := 0.0

	func drive(car: Car) -> void:
		var along := line.sample_baked_with_rotation(line.get_closest_offset(car.position)).x
		var heading := (along * direction).angle() + push * side * direction
		car.steer = clampf(angle_difference(car.rotation, heading) * 8.0, -1.0, 1.0)
		car.throttle = 1.0


## Adds a solid wall. Its face passes through [param at] and looks along
## [param normal].
func _add_wall(at: Vector2, normal: Vector2) -> void:
	var wall := StaticBody2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(100, 4000)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	wall.add_child(collision)
	wall.position = at - normal * 50.0
	wall.rotation = normal.angle()
	add_child_autofree(wall)


## Adds a car at the origin and records its hits.
func _add_car(heading_degrees: float, start_speed: float, car: Car = null) -> Car:
	if car == null:
		car = CAR_SCENE.instantiate()
	car.stats = FIXED_STATS
	car.rotation = deg_to_rad(heading_degrees)
	car.speed = start_speed
	# These cars share one place, so they have to drive through each other.
	car.remove_from_group(&"cars")
	add_child_autofree(car)
	watch_signals(car)
	return car


func _add_misled_car(heading_degrees: float, start_speed: float) -> MisledCar:
	var car: Car = CAR_SCENE.instantiate()
	car.set_script(MisledCar)
	return _add_car(heading_degrees, start_speed, car) as MisledCar


## Lets the car run with these commands and returns its speed after each tick.
func _hold(car: Car, throttle: float, brake: float, steer: float, seconds: float) -> Array[float]:
	car.throttle = throttle
	car.brake = brake
	car.steer = steer
	var speeds: Array[float] = []
	for tick: int in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		speeds.append(car.speed)
	return speeds


func _assert_close(got: float, expected: float, text: String) -> void:
	assert_almost_eq(got, expected, absf(expected) * TOLERANCE, text)


func test_angle_to_the_wall_sets_the_speed_in_both_directions() -> void:
	var expected := { 10.0: 310.0, 30.0: 217.0, 60.0: 110.0, 90.0: 72.0 }
	_add_wall(Vector2(100, 0), Vector2.LEFT)
	for drive_direction: float in [1.0, -1.0]:
		for side: float in [1.0, -1.0]:
			for angle: float in expected:
				var heading := side * (90.0 - angle) + (180.0 if drive_direction < 0.0 else 0.0)
				var car := _add_car(heading, 360.0 * drive_direction)
				# As fast backward as forward, so that both share one table.
				car.stats = car.stats.duplicate()
				car.stats.reverse_speed = car.stats.max_speed
				var speeds := await _hold(
						car, maxf(drive_direction, 0.0), maxf(-drive_direction, 0.0), 0.0, 3.0)
				var label := "heading %d°, driving %d" % [roundi(heading), roundi(drive_direction)]
				var steady := speeds.slice(-60)
				_assert_close(steady.min(), expected[angle] * drive_direction, "slowest, " + label)
				_assert_close(steady.max(), expected[angle] * drive_direction, "fastest, " + label)
				assert_lt(car.position.x, 100.0, "stays on its side, " + label)


func test_normal_reverse_is_slowed_only_by_a_direct_hit() -> void:
	_add_wall(Vector2(-60, 0), Vector2.RIGHT)
	var car := _add_car(0.0, -100.0)
	_assert_close((await _hold(car, 0.0, 1.0, 0.0, 1.5)).back(), -72.0, "tail first")
	await _hold(car, 1.0, 0.0, 0.0, 1.0)
	assert_gt(car.position.x, -46.0 + CAR_LENGTH, "drives away forward")
	car = _add_car(60.0, -100.0)
	assert_eq((await _hold(car, 0.0, 1.0, 0.0, 1.5)).back(), -100.0, "at 30° to the wall")


func test_one_second_of_reverse_clears_a_head_on_hit() -> void:
	_add_wall(Vector2(100, 0), Vector2.LEFT)
	var car := _add_car(0.0, 360.0)
	await _hold(car, 1.0, 0.0, 0.0, 1.0)
	assert_almost_eq(car.position.x, 86.0, 0.5, "nose against the wall")
	var speeds := await _hold(car, 0.0, 1.0, 0.0, 1.0)
	assert_lt(speeds.find_custom(func(speed: float) -> bool: return speed < 0.0), 12,
			"moves back within 0.2 s")
	assert_lt(car.position.x, 86.0 - CAR_LENGTH, "a car length away")


func test_steering_away_frees_the_car_with_throttle_held() -> void:
	_add_wall(Vector2(100, 0), Vector2.LEFT)
	for heading: float in [0.0, 10.0, -45.0]:
		for steer: float in [1.0, -1.0]:
			for rest: float in [0.0, 1.0]:
				var car := _add_car(heading, 360.0)
				await _hold(car, 1.0, 0.0, 0.0, 1.0)
				# Also from a standstill, where the car cannot turn at first.
				await _hold(car, 0.0, 0.0, 0.0, rest)
				await _hold(car, 1.0, 0.0, steer, 0.5)
				var y := car.position.y
				var farthest := 0.0
				for tick: int in 90:
					await get_tree().physics_frame
					farthest = maxf(farthest, 86.0 - car.position.x)
				assert_gt(farthest, 100.0, "leaves the wall, heading %d, steer %d, rest %d, y %d" % [
					roundi(heading), roundi(steer), roundi(rest), roundi(y),
				])


func test_car_rests_in_a_corner_and_can_leave_it() -> void:
	for opening_degrees: float in [60.0, 90.0, 120.0]:
		var half := deg_to_rad(opening_degrees) / 2.0
		var at := Vector2(200, 0)
		_add_wall(at, Vector2.from_angle(-PI / 2.0 - half))
		_add_wall(at, Vector2.from_angle(PI / 2.0 + half))
		for heading: float in [0.0, 12.0, -25.0]:
			var car := _add_car(heading, 360.0)
			await _hold(car, 1.0, 0.0, 0.0, 1.5)
			var label := "%d° corner, heading %d°" % [roundi(opening_degrees), roundi(heading)]
			var resting_place := car.position
			var farthest := 0.0
			for tick: int in 60:
				await get_tree().physics_frame
				farthest = maxf(farthest, car.position.distance_to(resting_place))
			assert_lt(farthest, 0.5, "does not jitter, " + label)
			# The wall it faces more directly decides.
			var into := cos(PI / 2.0 - half - absf(car.rotation))
			_assert_close(car.speed, 360.0 * (1.0 - 0.8 * into), "speed, " + label)
			assert_lt(car.position.x, at.x, "does not tunnel, " + label)
			await _hold(car, 0.0, 1.0, 0.0, 1.0)
			assert_gt(car.position.distance_to(resting_place), CAR_LENGTH, "backs out, " + label)
		for child: Node in get_children():
			if child is StaticBody2D:
				child.free()


func test_wall_hit_comes_once_per_contact_with_the_speed_into_the_wall() -> void:
	_add_wall(Vector2(100, 0), Vector2.LEFT)
	var car := _add_car(60.0, 360.0)
	await _hold(car, 1.0, 0.0, 0.0, 2.0)
	assert_signal_emit_count(car, "wall_hit", 1, "while scraping")
	_assert_close(get_signal_parameters(car, "wall_hit")[0], 180.0, "360 px/s at 30°")

	car = _add_car(0.0, 360.0)
	await _hold(car, 1.0, 0.0, 0.0, 1.0)
	_assert_close(get_signal_parameters(car, "wall_hit")[0], 360.0, "head-on")
	await _hold(car, 0.0, 0.0, 0.0, 1.0)
	await _hold(car, 1.0, 0.0, 0.0, 1.0)
	assert_signal_emit_count(car, "wall_hit", 1, "after stopping and pushing again")
	await _hold(car, 0.0, 1.0, 0.0, 1.0)
	await _hold(car, 1.0, 0.0, 0.0, 2.0)
	assert_signal_emit_count(car, "wall_hit", 2, "after backing off and returning")

	car = _add_car(180.0, -100.0)
	await _hold(car, 0.0, 1.0, 0.0, 2.0)
	assert_signal_emit_count(car, "wall_hit", 1, "in reverse")
	_assert_close(get_signal_parameters(car, "wall_hit")[0], 100.0, "in reverse, positive")


func test_a_contact_ends_after_a_tenth_of_a_second_off_the_wall() -> void:
	_add_wall(Vector2(100, 0), Vector2.LEFT)
	var car := _add_misled_car(60.0, 360.0)
	await _hold(car, 1.0, 0.0, 0.0, 1.0)
	assert_signal_emit_count(car, "wall_hit", 1, "first touch")
	# The car keeps driving along the wall but does not feel it. Six ticks are
	# 0.1 s, where rounding would decide, so test one tick to each side.
	car.readings.assign([0.0, 0.0, 0.0, 0.0, 0.0])
	await _hold(car, 1.0, 0.0, 0.0, 0.5)
	assert_signal_emit_count(car, "wall_hit", 1, "5 ticks off the wall: same contact")
	car.readings.assign([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	await _hold(car, 1.0, 0.0, 0.0, 0.5)
	assert_signal_emit_count(car, "wall_hit", 2, "7 ticks off the wall: new hit")


func test_reset_to_ends_the_contact() -> void:
	_add_wall(Vector2(100, 0), Vector2.LEFT)
	var car := _add_car(0.0, 360.0)
	await _hold(car, 1.0, 0.0, 0.0, 0.5)
	car.reset_to(Transform2D(0.0, Vector2(85, 0)))
	await _hold(car, 1.0, 0.0, 0.0, 0.5)
	assert_signal_emit_count(car, "wall_hit", 2)


func test_one_wrong_wall_direction_does_not_cut_the_speed() -> void:
	_add_wall(Vector2(100, 0), Vector2.LEFT)
	var car := _add_misled_car(80.0, 360.0)
	await _hold(car, 1.0, 0.0, 0.0, 2.0)
	# As Godot does on rare occasions: straight ahead, for one tick.
	car.readings = [1.0]
	var speeds := await _hold(car, 1.0, 0.0, 0.0, 0.5)
	assert_true(car.readings.is_empty(), "the wrong direction was used")
	_assert_close(speeds.min(), 310.0, "slowest")


func test_riding_the_oval_walls_never_cuts_the_speed_too_far() -> void:
	var track: Track = add_child_autofree(OVAL_SCENE.instantiate())
	var line := (track.get_node(^"RacingLine") as Path2D).curve
	var length := line.get_baked_length()
	await wait_physics_frames(2)
	var cars: Array[Car] = []
	for side: float in [1.0, -1.0]:
		for direction: float in [1.0, -1.0]:
			for push_degrees: float in [10.0, 45.0]:
				var rider := WallRider.new()
				rider.line = line
				rider.side = side
				rider.direction = direction
				rider.push = deg_to_rad(push_degrees)
				var car := _add_car(0.0, 0.0)
				car.add_child(rider)
				car.driver = rider
				car.reset_to(Transform2D(0.0 if direction > 0.0 else PI, Vector2(400, 630)))
				cars.append(car)

	var travelled := {}
	var offsets := {}
	var last_speeds := {}
	for car: Car in cars:
		travelled[car] = 0.0
		last_speeds[car] = 0.0
		offsets[car] = line.get_closest_offset(car.position)
	var problems: Array[String] = []
	for tick: int in 30 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		for car: Car in cars:
			var rider := car.driver as WallRider
			var offset := line.get_closest_offset(car.position)
			travelled[car] += wrapf(offset - offsets[car], -length / 2, length / 2) * rider.direction
			offsets[car] = offset
			var from_line := car.position.distance_to(line.sample_baked(offset))
			# Written this way around, so that NaN counts as a problem too.
			if not from_line < track.road_width / 2:
				problems.append("left the road at %s" % car.position)
			if car.speed < last_speeds[car] and car.speed < _lowest_speed(car, line):
				problems.append("cut to %d px/s at %s" % [roundi(car.speed), car.position])
			last_speeds[car] = car.speed
	for car: Car in cars:
		var rider := car.driver as WallRider
		gut.p("side %d, direction %d, push %d°: %.1f laps" % [
			rider.side, rider.direction, roundi(rad_to_deg(rider.push)), travelled[car] / length,
		])
	assert_eq(problems, [] as Array[String])


## Returns the speed cap for hitting the road edge 20° more directly than the car
## does. The car's own length on a tight bend explains less than that.
func _lowest_speed(car: Car, line: Curve2D) -> float:
	var directest := 0.0
	for i: int in car.get_slide_collision_count():
		var at := car.get_slide_collision(i).get_position()
		var along := line.sample_baked_with_rotation(line.get_closest_offset(at)).x
		var angle := absf(angle_difference(along.angle(), car.rotation))
		directest = maxf(directest, minf(angle, PI - angle))
	var into := sin(minf(directest + deg_to_rad(20.0), PI / 2.0))
	return car.stats.max_speed * (1.0 - car.stats.wall_speed_loss * into) - 1.0
