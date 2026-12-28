extends GutTest
## Drives two cars into each other: what it costs them, that neither gets stuck, and
## that it does not matter which one comes first in the scene tree.

const CAR_SCENE := preload("res://car/car.tscn")
const OVAL_SCENE := preload("res://tracks/test_oval.tscn")
const FIXED_STATS := preload("res://tests/fixed_stats.tres")
const Part := CarContact.Part
## In px. Godot keeps up to 0.08 px between a body and a wall, and a car pushed
## against a wall can end up as much inside the other car.
const OVERLAP_TOLERANCE := 0.1
## In px and px/s, between the two orders in the scene tree.
const SWAP_TOLERANCE := 0.01


## How a car starts. It holds the throttle that keeps its speed, or full brake.
class Setup:
	var position: Vector2
	var degrees: float
	var speed: float
	var brakes := false

	func _init(at: Vector2, heading: float, start_speed: float, braking := false) -> void:
		position = at
		degrees = heading
		speed = start_speed
		brakes = braking


## What two cars did, with one entry per tick from the first touch.
class Drive:
	var speeds_a: Array[float] = []
	var speeds_b: Array[float] = []
	var places_a: Array[Vector2] = []
	var places_b: Array[Vector2] = []
	var before_a := 0.0
	var before_b := 0.0
	var deepest_overlap := 0.0
	var fastest_move := 0.0


## Drives around the racing line, and now and then does something else for a while,
## such as aiming at the other car.
class WildDriver extends Driver:
	var line: Curve2D
	var prey: Car
	var random: RandomNumberGenerator
	var _ticks_left := 0
	var _mood := 0
	var _steer := 0.0

	func drive(car: Car) -> void:
		_ticks_left -= 1
		if _ticks_left <= 0:
			_ticks_left = random.randi_range(5, 90)
			_mood = random.randi_range(0, 9)
			_steer = random.randf_range(-1.0, 1.0)
		var ahead := -90.0 if _mood == 9 else 90.0
		var offset := line.get_closest_offset(car.position) + ahead
		var target := line.sample_baked(fposmod(offset, line.get_baked_length()))
		if _mood in [6, 7, 8]:
			target = prey.position
		var turn := angle_difference(car.rotation, car.position.angle_to_point(target))
		car.steer = _steer if _mood == 4 else clampf(turn * 4.0, -1.0, 1.0)
		car.throttle = 0.0 if _mood == 5 else 1.0
		car.brake = 1.0 if _mood == 5 else 0.0


## Takes the racing line and brakes for the hairpin at a chosen distance.
class LinePilot extends Driver:
	var line: Curve2D
	var brake_at := 373.0

	func drive(car: Car) -> void:
		var length := line.get_baked_length()
		var offset := line.get_closest_offset(car.position)
		var target := line.sample_baked(fposmod(offset + 90.0, length))
		var turn := angle_difference(car.rotation, car.position.angle_to_point(target))
		car.steer = clampf(turn * 4.0, -1.0, 1.0)
		var left := length - offset
		var slow := left < brake_at and left > 60.0
		car.brake = 1.0 if slow and car.speed > 250.0 else 0.0
		car.throttle = 250.0 / 360.0 if slow else 1.0


func after_each() -> void:
	Engine.physics_ticks_per_second = 60


func _get_hits() -> Dictionary[String, Array]:
	return {
		"from behind": [Setup.new(Vector2(-60, 0), 0, 360), Setup.new(Vector2.ZERO, 0, 250)],
		"from behind, slow": [Setup.new(Vector2(-35, 0), 0, 100), Setup.new(Vector2.ZERO, 0, 50)],
		"from behind, parked": [Setup.new(Vector2(-60, 0), 0, 360), Setup.new(Vector2.ZERO, 0, 0)],
		"side": [Setup.new(Vector2(40, -80), 90, 360), Setup.new(Vector2(-30, 0), 0, 360)],
		"corner to corner": [Setup.new(Vector2(50, -80), 90, 360), Setup.new(Vector2(-30, 0), 0, 360)],
		"side, slow": [Setup.new(Vector2(20, -40), 90, 100), Setup.new(Vector2.ZERO, 0, 100)],
		"side, parked": [Setup.new(Vector2(0, -60), 90, 360), Setup.new(Vector2.ZERO, 0, 0)],
		"head-on": [Setup.new(Vector2(-60, 0), 0, 360), Setup.new(Vector2(60, 0), 180, 360)],
		"head-on, half": [Setup.new(Vector2(-60, 0), 0, 360), Setup.new(Vector2(60, 8), 180, 360)],
		"head-on, edge": [Setup.new(Vector2(-60, 0), 0, 360), Setup.new(Vector2(60, 13), 180, 360)],
		"head-on, slow": [Setup.new(Vector2(-35, 0), 0, 60), Setup.new(Vector2(35, 0), 180, 60)],
		"rubbing": [Setup.new(Vector2(0, -14), 10, 360), Setup.new(Vector2(0, 4), 0, 360)],
		"rubbing, slow": [Setup.new(Vector2(0, -14), 10, 100), Setup.new(Vector2(0, 4), 0, 100)],
		"rubbing, mirrored": [Setup.new(Vector2(0, -10), 5, 360), Setup.new(Vector2(0, 10), -5, 360)],
	}


func _add_car(setup: Setup) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.stats = FIXED_STATS
	car.position = setup.position
	car.rotation = deg_to_rad(setup.degrees)
	car.speed = setup.speed
	car.throttle = 0.0 if setup.brakes else setup.speed / FIXED_STATS.max_speed
	car.brake = 1.0 if setup.brakes else 0.0
	autofree(car)
	return car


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


func _run(seconds: float) -> void:
	for tick: int in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## Lets both cars drive for a while and writes down what they do.
func _drive(setups: Array, swapped := false, seconds := 1.0) -> Drive:
	# GUT sometimes waits for a drawn frame between tests. Then the first drive would
	# start outside a tick and the next one inside, and see the same hit a tick apart.
	await get_tree().physics_frame
	var a := _add_car(setups[0] as Setup)
	var b := _add_car(setups[1] as Setup)
	for car: Car in ([b, a] if swapped else [a, b]):
		add_child(car)
	var result := Drive.new()
	var touched := false
	await get_tree().physics_frame
	for tick: int in roundi(seconds * Engine.physics_ticks_per_second):
		var from_a := a.position
		var from_b := b.position
		if not touched:
			result.before_a = a.speed
			result.before_b = b.speed
		await get_tree().physics_frame
		var overlap := _get_overlap(a, b)
		touched = touched or overlap > -OVERLAP_TOLERANCE
		result.deepest_overlap = maxf(result.deepest_overlap, overlap)
		var move := maxf(a.position.distance_to(from_a), b.position.distance_to(from_b))
		result.fastest_move = maxf(result.fastest_move, move * Engine.physics_ticks_per_second)
		if touched:
			result.speeds_a.append(a.speed)
			result.speeds_b.append(b.speed)
			result.places_a.append(a.position)
			result.places_b.append(b.position)
	a.free()
	b.free()
	return result


## Returns how deep the bodies are in each other, in px. Negative if they are apart.
## Worked out by Godot's geometry, not by the code under test.
func _get_overlap(a: Car, b: Car) -> float:
	var box := PackedVector2Array([
		Vector2(-14, -7), Vector2(14, -7), Vector2(14, 7), Vector2(-14, 7),
	])
	var box_a := a.global_transform * box
	var box_b := b.global_transform * box
	var gap := -INF
	for axis: Vector2 in [
		a.global_transform.x, a.global_transform.y, b.global_transform.x, b.global_transform.y,
	]:
		var along_a := Array(box_a).map(func(point: Vector2) -> float: return point.dot(axis))
		var along_b := Array(box_b).map(func(point: Vector2) -> float: return point.dot(axis))
		gap = maxf(gap, maxf(along_a.min() - along_b.max(), along_b.min() - along_a.max()))
	return -gap


func test_speeds_after_each_kind_of_hit() -> void:
	# Speeds of both cars 0.1 seconds after the first touch, in px/s. A is the car
	# that drives into B.
	var expected := {
		"from behind": Vector2(96, 250),
		"from behind, slow": Vector2(84, 52),
		"from behind, parked": Vector2(72, 11),
		"side": Vector2(72, 240),
		"corner to corner": Vector2(108, 108),
		"side, slow": Vector2(72, 100),
		"side, parked": Vector2(72, 0),
		"head-on": Vector2(72, 72),
		"head-on, half": Vector2(72, 72),
		"head-on, edge": Vector2(72, 72),
		"head-on, slow": Vector2(60, 60),
		"rubbing": Vector2(330, 359),
		"rubbing, slow": Vector2(100, 100),
		"rubbing, mirrored": Vector2(345, 345),
	}
	var hits := _get_hits()
	for hit: String in hits:
		var drive := await _drive(hits[hit])
		if drive.speeds_a.size() < 7:
			fail_test("%s: the cars did not meet" % hit)
			continue
		gut.p("%s: %d and %d px/s before, %d and %d after 0.1 s, lowest %d and %d" % [
			hit, roundi(drive.before_a), roundi(drive.before_b), roundi(drive.speeds_a[6]),
			roundi(drive.speeds_b[6]), roundi(drive.speeds_a.min()), roundi(drive.speeds_b.min()),
		])
		assert_almost_eq(drive.speeds_a[6], expected[hit].x, 6.0, "%s, first car" % hit)
		assert_almost_eq(drive.speeds_b[6], expected[hit].y, 6.0, "%s, second car" % hit)


## Returns what the first hit takes from each car, in px/s, or INF if they do not meet.
func _get_losses(setups: Array) -> Vector2:
	var a := _add_car(setups[0] as Setup)
	var b := _add_car(setups[1] as Setup)
	var losses: Array[Vector2] = []
	# Until then their throttle holds the speeds they start with.
	a.car_hit.connect(func(_contact: CarContact) -> void:
		losses.append(Vector2(setups[0].speed - a.speed, setups[1].speed - b.speed)))
	add_child(a)
	add_child(b)
	for tick: int in Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		if not losses.is_empty():
			break
	a.free()
	b.free()
	return Vector2.INF if losses.is_empty() else losses[0]


func test_what_a_hit_costs_each_car_at_any_tick_rate() -> void:
	# 50 px/s faster than the car ahead costs three times as much, and it nothing.
	var behind := [Setup.new(Vector2(-35, 0), 0, 300), Setup.new(Vector2.ZERO, 0, 250)]
	var hits := _get_hits()
	for ticks: int in [30, 60, 120]:
		Engine.physics_ticks_per_second = ticks
		var label := ", %d ticks" % ticks
		assert_almost_eq(await _get_losses(behind), Vector2(150, 0), Vector2(1, 1), "from behind" + label)
		# As much as a wall takes, at the same angles.
		assert_almost_eq(await _get_losses(hits["from behind"]), Vector2(288, 0), Vector2(1, 1), "hard" + label)
		assert_almost_eq(await _get_losses(hits["side"]), Vector2(288, 144), Vector2(1, 1), "side" + label)
		assert_almost_eq(await _get_losses(hits["head-on"]), Vector2(288, 288), Vector2(1, 1), "head-on" + label)
		assert_almost_eq(await _get_losses(hits["rubbing"]), Vector2(50, 25), Vector2(1, 1), "rubbing" + label)


func test_ramming_costs_at_least_as_much_as_being_rammed() -> void:
	for degrees: int in range(0, 181, 20):
		for speeds: Vector2 in [Vector2(360, 360), Vector2(360, 100), Vector2(200, 100), Vector2(90, 40)]:
			# Aims A at the place where B will be. Both arrive there after the same time.
			var seconds := 60.0 / speeds.x
			var heading := Vector2.from_angle(deg_to_rad(degrees))
			var losses := await _get_losses([
				Setup.new(-heading * 60.0, degrees, speeds.x),
				Setup.new(Vector2(-speeds.y * seconds, 0), 0, speeds.y),
			])
			var label := "%d°, %d and %d px/s" % [degrees, roundi(speeds.x), roundi(speeds.y)]
			if losses == Vector2.INF:
				assert_eq([degrees, speeds.y], [0, speeds.x], "the cars meet, " + label)
				continue
			assert_gte(minf(losses.x, losses.y), -0.01, "nobody gains, " + label)
			# The one that drives faster toward the other one is the one that rams.
			var approach_b := -speeds.y * cos(deg_to_rad(degrees))
			if speeds.x > maxf(speeds.y, approach_b):
				assert_gte(losses.x, losses.y - 0.01, label)


func test_one_contact_costs_once() -> void:
	# Pushes a parked car at full throttle all the time.
	var pusher := _add_car(Setup.new(Vector2(-40, 0), 0, 360))
	var ahead := _add_car(Setup.new(Vector2.ZERO, 0, 0))
	watch_signals(pusher)
	watch_signals(ahead)
	add_child(pusher)
	add_child(ahead)
	await _run(1.0)
	# As against a wall. It could not hold that if it paid again and again.
	assert_gt(pusher.speed, 70.0)
	assert_signal_emit_count(pusher, "car_hit", 1, "while pushing")
	assert_signal_emit_count(ahead, "car_hit", 1, "while pushed")
	# Backs off and comes again.
	for expected: int in [1, 2]:
		assert_signal_emit_count(pusher, "car_hit", expected)
		pusher.reset_to(Transform2D(0.0, ahead.position - Vector2(80, 0)))
		await _run(1.0)
	assert_signal_emit_count(ahead, "car_hit", 3)


func test_a_short_gap_does_not_end_a_contact() -> void:
	# In ticks off the other car. The limit is 12, where rounding would decide.
	for gap: int in [10, 14]:
		var pusher := _add_car(Setup.new(Vector2(-40, 0), 0, 360))
		var ahead := _add_car(Setup.new(Vector2.ZERO, 0, 0))
		var hits: Array[CarContact] = []
		pusher.car_hit.connect(func(contact: CarContact) -> void: hits.append(contact))
		add_child(pusher)
		add_child(ahead)
		await _run(0.5)
		pusher.remove_from_group(&"cars")
		pusher.set_physics_process(false)
		await _run(gap / 60.0)
		pusher.add_to_group(&"cars")
		pusher.set_physics_process(true)
		await _run(0.2)
		assert_eq(hits.size(), 1 if gap < 12 else 2, "%d ticks" % gap)
		pusher.free()
		ahead.free()


func test_leaning_on_each_other_does_not_drain_the_cars() -> void:
	var a := _add_car(Setup.new(Vector2(0, -7.5), 0, 360))
	var b := _add_car(Setup.new(Vector2(0, 7.5), 0, 360))
	watch_signals(a)
	add_child(a)
	add_child(b)
	# Both steer into each other a little, all the time.
	for tick: int in 120:
		a.steer = 1.0 if a.rotation < deg_to_rad(4) else 0.0
		b.steer = -1.0 if b.rotation > deg_to_rad(-4) else 0.0
		await get_tree().physics_frame
	assert_gt(minf(a.speed, b.speed), 325.0)
	assert_signal_emit_count(a, "car_hit", 1)


func test_both_cars_report_a_hit_with_the_speeds_before_it() -> void:
	for swapped: bool in [false, true]:
		var a := _add_car(Setup.new(Vector2(40, -80), 90, 360))
		var b := _add_car(Setup.new(Vector2(-30, 0), 0, 360))
		var contacts: Array[CarContact] = []
		var speeds: Array[float] = []
		for car: Car in [a, b]:
			car.car_hit.connect(func(contact: CarContact) -> void:
				contacts.append(contact)
				speeds.append(car.speed))
		for car: Car in ([b, a] if swapped else [a, b]):
			add_child(car)
		await _run(0.4)
		if contacts.size() != 2:
			fail_test("%d reports" % contacts.size())
			return
		for contact: CarContact in contacts:
			assert_almost_eq(contact.get_closing_speed(), 360.0, 1.0, "how hard")
			assert_almost_eq(contact.get_drive_in_speed(a), 360.0, 1.0, "who did it")
			assert_almost_eq(contact.get_drive_in_speed(b), 0.0, 1.0, "who did not")
			assert_eq(contact.get_hit_part(b), Part.LEFT, "where")
		assert_almost_eq(speeds.min() as float, 72.0, 1.0, "after the loss")
		assert_almost_eq(speeds.max() as float, 216.0, 1.0, "after the loss")
		a.free()
		b.free()


func test_a_listener_can_reset_its_car() -> void:
	for swapped: bool in [false, true]:
		var a := _add_car(Setup.new(Vector2(-40, 0), 0, 360))
		var b := _add_car(Setup.new(Vector2.ZERO, 0, 0))
		a.car_hit.connect(func(_contact: CarContact) -> void:
			a.throttle = 0.0
			a.reset_to(Transform2D(0.0, Vector2(-200, 0))))
		var hits: Array[CarContact] = []
		b.car_hit.connect(func(contact: CarContact) -> void: hits.append(contact))
		for car: Car in ([b, a] if swapped else [a, b]):
			add_child(car)
		await _run(0.5)
		assert_eq(a.position, Vector2(-200, 0))
		assert_eq(a.velocity, Vector2.ZERO)
		assert_eq(hits.size(), 1, "the other car still hears of it")
		a.free()
		b.free()


# As against a wall, and like a car that drives forward.
func test_a_reversing_car_keeps_the_speed_of_the_wall_limit() -> void:
	var reversing := _add_car(Setup.new(Vector2(40, 0), 0, -100))
	reversing.brake = 1.0
	var parked := _add_car(Setup.new(Vector2.ZERO, 0, 0))
	var speeds: Array[float] = []
	reversing.car_hit.connect(func(_contact: CarContact) -> void: speeds.append(reversing.speed))
	add_child(reversing)
	add_child(parked)
	await _run(0.5)
	assert_eq(speeds.size(), 1)
	assert_almost_eq(speeds[0], -FIXED_STATS.max_speed * (1.0 - FIXED_STATS.wall_speed_loss), 0.5)


func test_a_reset_ends_a_contact() -> void:
	for index: int in 2:
		var pusher := _add_car(Setup.new(Vector2(-40, 0), 0, 360))
		var ahead := _add_car(Setup.new(Vector2.ZERO, 0, 0))
		var hits: Array[CarContact] = []
		pusher.car_hit.connect(func(contact: CarContact) -> void: hits.append(contact))
		add_child(pusher)
		add_child(ahead)
		await _run(0.2)
		assert_eq(hits.size(), 1)
		# Either of them, and so close that they meet again within the time limit.
		var moved: Car = [pusher, ahead][index]
		moved.reset_to(Transform2D(0.0, moved.position + Vector2(-8 if index == 0 else 8, 0)))
		pusher.speed = 360.0
		await _run(0.1)
		assert_eq(hits.size(), 2, "the pusher" if index == 0 else "the other car")
		pusher.free()
		ahead.free()


func test_only_the_faster_part_of_a_hit_from_behind_counts() -> void:
	var a := _add_car(Setup.new(Vector2(-27, 0), 0, 300))
	var b := _add_car(Setup.new(Vector2.ZERO, 0, 200))
	add_child(a)
	add_child(b)
	var contact := CarContact.find(a, b)
	assert_almost_eq(contact.get_drive_in_speed(a), 100.0, 0.01)
	assert_almost_eq(contact.get_drive_in_speed(b), 0.0, 0.01)
	b.speed = 350.0
	assert_eq(CarContact.find(a, b).get_drive_in_speed(a), 0.0, "drives away")
	b.speed = -50.0
	contact = CarContact.find(a, b)
	assert_almost_eq(contact.get_drive_in_speed(a), 300.0, 0.01, "both drive into each other")
	assert_almost_eq(contact.get_drive_in_speed(b), 50.0, 0.01)
	assert_almost_eq(contact.get_side_share(b), 0.0, 0.01)
	b.rotation = PI / 6.0
	assert_almost_eq(CarContact.find(a, b).get_side_share(b), 0.5, 0.01, "at 30°")


func test_swapping_the_cars_in_the_tree_changes_nothing() -> void:
	var hits := _get_hits()
	for hit: String in hits:
		await _assert_same_when_swapped(hits[hit], hit)
	# With a wall behind the second car, which cannot give way.
	_add_wall(Vector2(0, 7), Vector2.UP)
	await _assert_same_when_swapped(
			[Setup.new(Vector2(0, -60), 80, 360), Setup.new(Vector2.ZERO, 0, 100)], "at a wall")


func _assert_same_when_swapped(setups: Array, label: String) -> void:
	var drive := await _drive(setups)
	var swapped := await _drive(setups, true)
	assert_gt(drive.places_a.size(), 0, "%s: the cars meet" % label)
	assert_eq(drive.places_a.size(), swapped.places_a.size(), "%s: first touch" % label)
	var difference := 0.0
	for i: int in mini(drive.places_a.size(), swapped.places_a.size()):
		difference = maxf(difference, drive.places_a[i].distance_to(swapped.places_a[i]))
		difference = maxf(difference, drive.places_b[i].distance_to(swapped.places_b[i]))
		difference = maxf(difference, absf(drive.speeds_a[i] - swapped.speeds_a[i]))
		difference = maxf(difference, absf(drive.speeds_b[i] - swapped.speeds_b[i]))
	assert_lt(difference, SWAP_TOLERANCE, label)


func test_cars_never_overlap_or_jump_at_any_tick_rate() -> void:
	var hits := _get_hits()
	for hit: String in hits:
		var after: Array[Vector2] = []
		for ticks: int in [30, 60, 120]:
			Engine.physics_ticks_per_second = ticks
			var drive := await _drive(hits[hit])
			var label := "%s, %d ticks" % [hit, ticks]
			assert_lt(drive.deepest_overlap, OVERLAP_TOLERANCE, "overlap, " + label)
			# A car shoved sideways at full speed moves at an angle, and so farther.
			assert_lt(drive.fastest_move, 405.0, "px/s, " + label)
			after.append(Vector2(drive.speeds_a.back(), drive.speeds_b.back()))
		assert_almost_eq(after[0], after[2], Vector2(20, 20), "speeds at 30 and 120, " + hit)


func test_contact_tells_who_drove_into_whom_and_where() -> void:
	# The part of each car that was hit, and how fast each drives toward the other.
	var cases := {
		"from behind": [Part.FRONT, Part.REAR, 360.0, -250.0],
		"side": [Part.FRONT, Part.LEFT, 360.0, 0.0],
		"head-on": [Part.FRONT, Part.FRONT, 360.0, 360.0],
		"head-on, half": [Part.FRONT, Part.FRONT, 360.0, 360.0],
		"head-on, edge": [Part.FRONT, Part.FRONT, 360.0, 360.0],
		"rubbing": [Part.RIGHT, Part.LEFT, 62.5, 0.0],
	}
	var hits := _get_hits()
	for hit: String in cases:
		var a := _add_car(hits[hit][0] as Setup)
		var b := _add_car(hits[hit][1] as Setup)
		# Only a look: the cars must not have bumped yet.
		a.remove_from_group(&"cars")
		b.remove_from_group(&"cars")
		add_child(a)
		add_child(b)
		var contact: CarContact = null
		for tick: int in 30:
			await get_tree().physics_frame
			contact = CarContact.find(a, b)
			if contact != null:
				break
		if contact == null:
			fail_test("%s: no contact" % hit)
			continue
		for found: CarContact in [contact, CarContact.find(b, a)]:
			assert_eq(found.get_hit_part(a), cases[hit][0], "first car, " + hit)
			assert_eq(found.get_hit_part(b), cases[hit][1], "second car, " + hit)
			assert_almost_eq(found.get_approach(a), cases[hit][2] as float, 1.0, "first car, " + hit)
			assert_almost_eq(found.get_approach(b), cases[hit][3] as float, 1.0, "second car, " + hit)
			assert_almost_eq(found.get_closing_speed(),
					(cases[hit][2] + cases[hit][3]) as float, 1.0, hit)
		a.free()
		b.free()


func test_right_side_is_the_right_side() -> void:
	var a := _add_car(Setup.new(Vector2(0, 21), -90, 100))
	var b := _add_car(Setup.new(Vector2.ZERO, 0, 0))
	add_child(a)
	add_child(b)
	a.global_position.y -= 1.0
	assert_eq(CarContact.find(a, b).get_hit_part(b), Part.RIGHT)


func test_passing_a_corner_closely_is_no_contact() -> void:
	var a := _add_car(Setup.new(Vector2.ZERO, 0, 0))
	var b := _add_car(Setup.new(Vector2(24, 22), 0, 0))
	add_child(a)
	add_child(b)
	# The first car is beside the second before it gets as far as its nose.
	b.tick_start = Vector2(34, 12)
	assert_null(CarContact.find(a, b))
	# On this way it meets the nose first.
	b.tick_start = Vector2(30, 6)
	b.global_position = Vector2(22, 14.5)
	assert_not_null(CarContact.find(a, b))


func test_cars_that_drive_apart_keep_their_speed() -> void:
	for faster_by: float in [200.0, 10.0] as Array[float]:
		# They start 6 px inside each other, as after a turn or a reset.
		var a := _add_car(Setup.new(Vector2.ZERO, 0, 100))
		var b := _add_car(Setup.new(Vector2(22, 0), 0, 100.0 + faster_by))
		var hits: Array[CarContact] = []
		a.car_hit.connect(func(contact: CarContact) -> void: hits.append(contact))
		add_child(a)
		add_child(b)
		# Soon, because the pedals would bring a wrong speed back.
		await _run(0.05)
		assert_almost_eq(a.speed, 100.0, 0.1)
		assert_almost_eq(b.speed, 100.0 + faster_by, 0.1)
		assert_eq(hits.size(), 0)
		a.free()
		b.free()


func test_a_car_shoved_against_a_slanted_wall_slides_along_it() -> void:
	_add_wall(Vector2(20, 0), Vector2(-1, -1).normalized())
	var shoved := _add_car(Setup.new(Vector2.ZERO, 90, 0))
	var pusher := _add_car(Setup.new(Vector2(-60, 0), 0, 360))
	add_child(shoved)
	add_child(pusher)
	await _run(0.7)
	assert_gt(shoved.position.x, 10.0)
	assert_lt(shoved.position.y, -10.0)


func test_reset_in_the_middle_of_a_tick_hits_nothing_on_the_way() -> void:
	_add_wall(Vector2(20, 0), Vector2.LEFT)
	var car := _add_car(Setup.new(Vector2.ZERO, 0, 360))
	var standing := _add_car(Setup.new(Vector2(-60, 0), 0, 0))
	# This signal comes after the car has moved and before the bumpers run.
	car.wall_hit.connect(func(_strength: float) -> void:
		car.throttle = 0.0
		car.reset_to(Transform2D(0.0, Vector2(-100, 0))))
	add_child(car)
	add_child(standing)
	await _run(0.2)
	assert_eq(car.position, Vector2(-100, 0))
	assert_eq(standing.position, Vector2(-60, 0))


func test_nose_to_nose_cars_can_steer_away() -> void:
	var a := _add_car(Setup.new(Vector2(-60, 0), 0, 360))
	var b := _add_car(Setup.new(Vector2(60, 0), 180, 360))
	add_child(a)
	add_child(b)
	await _run(1.0)
	# As against a wall: a car that stands still could not turn.
	assert_almost_eq(a.speed, 72.0, 5.0)
	assert_almost_eq(b.speed, 72.0, 5.0)
	a.steer = 1.0
	await _run(2.0)
	assert_gt(a.position.distance_to(b.position), 100.0, "drove away with the throttle held")


func test_a_car_held_against_a_wall_can_get_out() -> void:
	_add_wall(Vector2(100, 0), Vector2.LEFT)
	# Alongside the wall and nose first, with the other car pushing all the time.
	for heading: float in [90.0, 0.0, 45.0]:
		for steer: float in [0.0, 1.0, -1.0]:
			var pinned := _add_car(Setup.new(Vector2(80, 0), heading, 0))
			var pusher := _add_car(Setup.new(Vector2(0, 0), 0, 360))
			add_child(pinned)
			add_child(pusher)
			var label := "heading %d°, steer %d" % [roundi(heading), roundi(steer)]
			await _run(1.0)
			_assert_beside_wall(pinned, label)
			pinned.throttle = 1.0
			pinned.steer = steer
			var from := pinned.position
			var farthest := 0.0
			for tick: int in 150:
				await get_tree().physics_frame
				farthest = maxf(farthest, pinned.position.distance_to(from))
				if _get_overlap(pinned, pusher) > OVERLAP_TOLERANCE:
					fail_test("overlap, " + label)
					break
			_assert_beside_wall(pinned, label)
			# Straight into the wall without steering is the one way that leads nowhere.
			if heading != 0.0 or steer != 0.0:
				assert_gt(farthest, 60.0, "gets away, " + label)
			pinned.free()
			pusher.free()


func _assert_beside_wall(car: Car, label: String) -> void:
	var reach := 14.0 * absf(cos(car.rotation)) + 7.0 * absf(sin(car.rotation))
	assert_lt(car.position.x + reach, 100.5, "not in the wall, " + label)


func test_a_car_is_not_a_wall() -> void:
	var a := _add_car(Setup.new(Vector2(-60, 0), 0, 360))
	var b := _add_car(Setup.new(Vector2.ZERO, 0, 200))
	watch_signals(a)
	watch_signals(b)
	add_child(a)
	add_child(b)
	await _run(0.5)
	assert_signal_not_emitted(a, "wall_hit")
	assert_signal_not_emitted(b, "wall_hit")
	assert_eq(a.get_slide_collision_count(), 0, "the debug overlay shows this as wall contact")
	_add_wall(Vector2(b.position.x + 60, 0), Vector2.LEFT)
	await _run(1.0)
	assert_signal_emit_count(b, "wall_hit", 1, "the front car hits the wall")
	assert_signal_not_emitted(a, "wall_hit", "the rear car hits only the front car")


func test_no_car_gets_faster_than_its_top_speed() -> void:
	var a := _add_car(Setup.new(Vector2(-35, 0), 0, 360))
	var b := _add_car(Setup.new(Vector2.ZERO, 0, 340))
	b.throttle = 1.0
	# Pushed backward, which has its own limit.
	var c := _add_car(Setup.new(Vector2(0, 100), 0, 360))
	var d := _add_car(Setup.new(Vector2(60, 100), 180, 0))
	for car: Car in [a, b, c, d]:
		add_child(car)
	for tick: int in 120:
		await get_tree().physics_frame
		assert_lte(maxf(a.speed, b.speed), 360.0)
		assert_gte(d.speed, -100.0)
	assert_lt(d.speed, -30.0, "rolls backward")
	d.speed = -90.0
	d.take_bump(Vector2(50, 0))
	assert_eq(d.speed, -100.0)


func test_reset_onto_another_car_moves_them_apart() -> void:
	# On the same spot, turned, and to one side, also beside a wall.
	_add_wall(Vector2(0, 40), Vector2.UP)
	for at: Transform2D in [
		Transform2D(0.0, Vector2.ZERO), Transform2D(1.0, Vector2.ZERO),
		Transform2D(PI, Vector2.ZERO), Transform2D(PI / 2.0, Vector2.ZERO),
		Transform2D(0.0, Vector2(3, 5)), Transform2D(0.0, Vector2(0, 32)),
	]:
		var standing := _add_car(Setup.new(at.origin, 0, 0))
		var other := _add_car(Setup.new(Vector2(-300, 0), 0, 0))
		add_child(standing)
		add_child(other)
		await _run(0.1)
		other.reset_to(at)
		await _run(0.1)
		var label := "at %s" % at
		assert_lt(_get_overlap(standing, other), OVERLAP_TOLERANCE, label)
		# Half a car each is enough to make room.
		assert_lt(other.position.distance_to(at.origin), 20.0, label)
		assert_lt(standing.position.distance_to(at.origin), 20.0, label)
		assert_lt(maxf(standing.position.y, other.position.y), 33.5, "not in the wall, " + label)
		assert_eq([standing.speed, other.speed], [0.0, 0.0], "not launched, " + label)
		standing.free()
		other.free()


func test_a_pushed_car_crosses_a_gate_like_a_driven_one() -> void:
	for ticks: int in [30, 60, 120]:
		Engine.physics_ticks_per_second = ticks
		for swapped: bool in [false, true]:
			await _push_across_gate(swapped)


func _push_across_gate(swapped: bool) -> void:
	# Pushed across by its tail, its side and its nose. The last car drives away
	# from the gate at first, so it goes across backward and comes back.
	for degrees: float in [0.0, 90.0, 180.0]:
		for speed: float in [0.0, 60.0]:
			var gate: Gate = add_child_autofree(Gate.new())
			var crossed: Array[Car] = []
			gate.crossed.connect(func(car: Car, _seconds_ago: float) -> void: crossed.append(car))
			var pushed := _add_car(Setup.new(Vector2(-5, 0), degrees, speed))
			var pusher := _add_car(Setup.new(Vector2(-35, 0), 0, 360))
			for car: Car in ([pusher, pushed] if swapped else [pushed, pusher]):
				add_child(car)
			gate.watch(pushed)
			gate.watch(pusher)
			var label := "%d°, %d px/s, %d ticks" % [
				roundi(degrees), roundi(speed), Engine.physics_ticks_per_second,
			]
			var forward := 0
			var from := pushed.position
			for tick: int in roundi(1.5 * Engine.physics_ticks_per_second):
				await get_tree().physics_frame
				if from.x < 0.0 and pushed.position.x >= 0.0:
					forward += 1
				from = pushed.position
			assert_gt(forward, 0, "gets across, " + label)
			assert_eq(crossed.count(pushed), forward, "crossings, " + label)
			gate.free()
			pushed.free()
			pusher.free()


func test_a_fast_pushed_car_crosses_a_gate_at_any_tick_rate() -> void:
	for ticks: int in [30, 60, 120]:
		Engine.physics_ticks_per_second = ticks
		var gate: Gate = add_child_autofree(Gate.new())
		var crossed: Array[Car] = []
		gate.crossed.connect(func(car: Car, _seconds_ago: float) -> void: crossed.append(car))
		var pushed := _add_car(Setup.new(Vector2(-1, 0), 0, 300))
		# Touches it in the same tick in which it crosses. Only at this speed is a tick's
		# move at 120 ticks long enough for the gate to doubt it.
		var pusher := _add_car(Setup.new(Vector2(-29.2, 0), 0, 360))
		add_child(pushed)
		add_child(pusher)
		gate.watch(pushed)
		gate.watch(pusher)
		var from := pushed.position.x
		await _run(1.0 / ticks)
		while pushed.position.x == from:
			await get_tree().physics_frame
		assert_gt(pushed.position.x - from, 300.5 / ticks, "was pushed, %d ticks" % ticks)
		await _run(0.3)
		assert_eq(crossed, [pushed, pusher] as Array[Car], "%d ticks" % ticks)
		gate.free()
		pushed.free()
		pusher.free()


func test_the_player_tag_stays_on_a_pushed_car() -> void:
	for swapped: bool in [false, true]:
		var pushed := _add_car(Setup.new(Vector2(-20, 0), 0, 0))
		var pusher := _add_car(Setup.new(Vector2(-60, 0), 0, 360))
		var tag: PlayerMarker = pushed.get_node(^"PlayerMarker")
		tag.player = preload("res://race/player_1.tres")
		# Before the Bumper, so only its priority can make it wait for the push.
		pushed.move_child(tag, 0)
		for car: Car in ([pusher, pushed] if swapped else [pushed, pusher]):
			add_child(car)
		var farthest := 0.0
		for tick: int in 30:
			await get_tree().physics_frame
			farthest = maxf(farthest, absf(tag.global_position.x - pushed.global_position.x))
		assert_gt(pushed.position.x, 0.0, "pushed")
		assert_lt(farthest, 0.001, "tag beside the car, in px")
		pushed.free()
		pusher.free()


func test_a_car_pushed_backward_across_a_gate_does_not_count() -> void:
	var gate: Gate = add_child_autofree(Gate.new())
	var crossed: Array[Car] = []
	gate.crossed.connect(func(car: Car, _seconds_ago: float) -> void: crossed.append(car))
	var pushed := _add_car(Setup.new(Vector2(20, 0), 0, 0))
	var pusher := _add_car(Setup.new(Vector2(80, 0), 180, 360))
	add_child(pushed)
	add_child(pusher)
	gate.watch(pushed)
	gate.watch(pusher)
	await _run(1.0)
	assert_lt(pushed.position.x, 0.0, "pushed across")
	assert_eq(crossed.size(), 0)


func test_cars_outside_the_group_or_parked_by_the_race_take_no_part() -> void:
	for ghost: bool in [true, false]:
		for swapped: bool in [false, true]:
			var a := _add_car(Setup.new(Vector2(-60, 0), 0, 360))
			var b := _add_car(Setup.new(Vector2.ZERO, 0, 0))
			if ghost:
				b.remove_from_group(&"cars")
			else:
				b.process_mode = Node.PROCESS_MODE_DISABLED
			for car: Car in ([b, a] if swapped else [a, b]):
				add_child(car)
			await _run(0.5)
			assert_almost_eq(a.speed, 360.0, 0.01)
			assert_eq(b.position, Vector2.ZERO)
			a.free()
			b.free()


func test_two_wild_drivers_on_the_oval() -> void:
	var track: Track = add_child_autofree(OVAL_SCENE.instantiate())
	var line := (track.get_node(^"RacingLine") as Path2D).curve
	var random := RandomNumberGenerator.new()
	random.seed = 44
	var a := _add_car(Setup.new(Vector2(400, 630), 0, 0))
	var b := _add_car(Setup.new(Vector2(400, 665), 0, 0))
	for car: Car in [a, b]:
		var driver := WildDriver.new()
		driver.line = line
		driver.random = random
		driver.prey = b if car == a else a
		car.add_child(driver)
		car.driver = driver
		add_child(car)
	var reported: Dictionary[Car, int] = { a: 0, b: 0 }
	var crossed: Dictionary[Car, int] = { a: 0, b: 0 }
	var gates: Array[Node] = track.get_node(^"Gates").get_children()
	for gate: Gate in gates:
		gate.watch(a)
		gate.watch(b)
		gate.crossed.connect(func(car: Car, _seconds_ago: float) -> void: reported[car] += 1)
	var ticks_touching := 0
	var ticks_still: Dictionary[Car, int] = { a: 0, b: 0 }
	var problems: Array[String] = []
	var places: Dictionary[Car, Vector2] = { a: a.position, b: b.position }
	for tick: int in 90 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		var overlap := _get_overlap(a, b)
		if overlap > -OVERLAP_TOLERANCE:
			ticks_touching += 1
		if overlap > OVERLAP_TOLERANCE:
			problems.append("overlap of %.2f px at %s" % [overlap, a.position])
		for car: Car in [a, b]:
			var move := car.position.distance_to(places[car]) * 60.0
			for gate: Gate in gates:
				if gate.get_crossing(places[car], car.position) >= 0.0:
					crossed[car] += 1
			places[car] = car.position
			# Written this way around, so that NaN counts as a problem too.
			if not move < 420.0:
				problems.append("%d px/s at %s" % [roundi(move), car.position])
			var aside := car.position.distance_to(line.get_closest_point(car.position))
			if not aside < track.road_width / 2 - 6.0:
				problems.append("in the wall at %s" % car.position)
			ticks_still[car] = ticks_still[car] + 1 if move < 5.0 else 0
			if ticks_still[car] == 300:
				problems.append("stuck at %s" % car.position)
	gut.p("touching for %d ticks, gates %s" % [ticks_touching, reported.values()])
	assert_eq(problems, [] as Array[String])
	assert_gt(ticks_touching, 100, "the cars met often enough to tell")
	assert_eq(reported, crossed, "crossings")


func test_ramming_into_the_hairpin_gains_nothing() -> void:
	# The second car is the one ahead. As ghosts, both drive as if alone, and braking
	# at 320 is the best this pilot can do.
	var best := await _race_behind(320.0, true)
	# Never brakes, brakes far too late, and brakes a little late.
	for brake_at: float in [0.0, 250.0, 290.0, 320.0, 350.0]:
		var ramming := await _race_behind(brake_at)
		var alone := await _race_behind(brake_at, true)
		gut.p("braking at %d: %.1f px along and %.1f px behind, %.1f px without contact" % [
			roundi(brake_at), ramming.x, ramming.y - ramming.x, alone.x,
		])
		var label := "braking at %d" % roundi(brake_at)
		assert_lt(ramming.x, best.x, "no faster than a clean drive, " + label)
		assert_lt(ramming.x, alone.x + 6.0, "the car ahead is no brake, " + label)
		assert_lt(ramming.x, ramming.y, "does not get past, " + label)
		assert_almost_eq(ramming.y, alone.y, 5.0, "costs and gives the car ahead nothing, " + label)


## Returns how far two cars get in two laps, in px. The one that starts right behind
## the other, first in the result, brakes for the hairpin at [param brake_at].
func _race_behind(brake_at: float, as_ghosts := false) -> Vector2:
	# As in _drive(): one tick more or less is up to 6 px.
	await get_tree().physics_frame
	var track: Track = add_child_autofree(OVAL_SCENE.instantiate())
	var line := (track.get_node(^"RacingLine") as Path2D).curve
	var length := line.get_baked_length()
	var cars: Array[Car] = [
		_add_car(Setup.new(Vector2(369, 630), 0, 0)), _add_car(Setup.new(Vector2(400, 630), 0, 0)),
	]
	var travelled: Array[float] = [-31.0, 0.0]
	for car: Car in cars:
		var pilot := LinePilot.new()
		pilot.line = line
		if car == cars[0]:
			pilot.brake_at = brake_at
		car.add_child(pilot)
		car.driver = pilot
		if as_ghosts:
			car.remove_from_group(&"cars")
		add_child(car)
	var offsets := cars.map(func(car: Car) -> float: return line.get_closest_offset(car.position))
	for tick: int in 16 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		for i: int in 2:
			var offset := line.get_closest_offset(cars[i].position)
			travelled[i] += wrapf(offset - offsets[i], -length / 2, length / 2)
			offsets[i] = offset
	for car: Car in cars:
		car.free()
	track.free()
	return Vector2(travelled[0], travelled[1])
