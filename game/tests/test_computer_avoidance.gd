extends GutTest
## Puts other cars in the way of computer cars, and checks that they drive around them.
## test_computer_driver.gd covers driving alone, test_computer_recovery.gd getting unstuck.
##
## The first tests give [Traffic] made-up cars. The others drive on the real layouts.

const OVAL := "res://tracks/test_oval.tscn"
const SWITCHBACK := "res://tracks/switchback_track.tscn"
const LAYOUTS: Array[String] = [OVAL, SWITCHBACK]
const CAR_SCENE := preload("res://car/car.tscn")
const STARTER := preload("res://car/starter_stats.tres")
const LEVELS: Array[Difficulty] = [
	preload("res://race/difficulty/easy.tres"),
	preload("res://race/difficulty/normal.tres"),
	preload("res://race/difficulty/hard.tres"),
]
const TICK := 1.0 / 60.0
## For [member Careful.share]: with these, a lap takes about 1, 2 and 3 seconds longer than
## the computer needs at that level. On the oval, which has a single tight bend, nobody can
## lose more than 2.3 to 2.9 seconds to normal and hard, so the last ones there are the
## slowest that make a difference.
const CAREFUL_SHARES: Dictionary[String, Dictionary] = {
	OVAL: {
		&"easy": [0.72, 0.63, 0.55],
		&"normal": [0.71, 0.59, 0.37],
		&"hard": [0.67, 0.56, 0.37],
	},
	SWITCHBACK: {
		&"easy": [0.92, 0.85, 0.8],
		&"normal": [0.89, 0.82, 0.76],
		&"hard": [0.83, 0.77, 0.71],
	},
}

var _track: Track
var _line: Path2D
var _length := 0.0


## Drives as if it were alone.
class Blind extends ComputerDriver:
	func _look_around(_car: Car, _ahead: float) -> Array[Sighting]:
		return []


## Never drives faster than this many px/s.
class Slow extends Blind:
	var fastest := 0.0

	func _hold_speed(car: Car, target: float) -> void:
		super(car, minf(target, fastest))


## Drives like a computer that is alone, but takes the tight bends slower.
class Careful extends Blind:
	## Speed in tight bends, as a share of the usual one.
	var share := 1.0

	func _get_bend_beside(bend: float) -> float:
		var tightness := super(bend)
		# As fast as ever where nobody has to brake. The speed in a bend goes with the root.
		if STARTER.get_bend_speed(tightness) >= STARTER.max_speed:
			return tightness
		return tightness / (share * share)


## Counts for how many ticks a car touches others. It has to look before the cars are moved
## apart again, so it is the first node to run after all cars have moved.
class Contacts extends Node:
	var me: Car
	var touches := 0

	func _init() -> void:
		process_physics_priority = 1

	func _physics_process(_delta: float) -> void:
		for other: Car in get_tree().get_nodes_in_group(&"cars"):
			if other != me and CarContact.find(me, other) != null:
				touches += 1


func test_nobody_around_means_the_line_at_full_speed() -> void:
	var traffic := Traffic.new()
	_update(traffic, _see(0.0, 12.0, 300.0), [])
	assert_eq(traffic.side, 0.0)
	assert_eq(traffic.speed_limit, INF)


func test_takes_the_side_with_more_room() -> void:
	for side: float in [-20.0, 20.0] as Array[float]:
		var traffic := Traffic.new()
		_update(traffic, _see(0.0, 0.0, 300.0), [_see(150.0, side, 0.0)], 60)
		assert_almost_eq(traffic.side, side - signf(side) * 22.0, 0.1, "just beside a car at %s" % side)


func test_stays_away_from_the_walls() -> void:
	var traffic := Traffic.new()
	var other := _see(150.0, -10.0, 0.0)
	other.left_edge = 20.0
	_update(traffic, _see(0.0, 0.0, 300.0), [other], 60)
	assert_almost_eq(traffic.side, -32.0, 0.1, "no room on the nearer side")


# The walls can be closer beside one car than beside the other.
func test_keeps_to_the_narrowest_part_of_the_road() -> void:
	for side: float in [-10.0, 10.0] as Array[float]:
		var narrow := _see(150.0, side, 0.0)
		narrow.left_edge = 20.0 if side < 0.0 else 70.0
		narrow.right_edge = -20.0 if side > 0.0 else -70.0
		var wide := _see(160.0, side, 0.0)
		var others: Array[Sighting] = [narrow, wide]
		# The order must not matter.
		for i: int in 2:
			others.reverse()
			var traffic := Traffic.new()
			_update(traffic, _see(0.0, 0.0, 300.0), others, 60)
			assert_almost_eq(traffic.side, side + signf(side) * 22.0, 0.1)


# At once would be a jerk, and too slowly would be too late.
func test_changes_over_within_a_moment() -> void:
	var traffic := Traffic.new()
	_update(traffic, _see(0.0, 0.0, 300.0), [_see(150.0, 0.0, 0.0)], 6)
	assert_between(absf(traffic.side), 10.0, 16.0, "of 22 px after 0.1 seconds")


# The other side is nearer to the line, but farther from the car.
func test_passes_on_the_side_where_it_already_is() -> void:
	var traffic := Traffic.new()
	_update(traffic, _see(0.0, 15.0, 300.0), [_see(150.0, 3.0, 0.0)], 60)
	assert_almost_eq(traffic.side, 25.0, 0.1)


func test_prefers_the_line_if_it_is_almost_there() -> void:
	var traffic := Traffic.new()
	_update(traffic, _see(0.0, 22.0, 300.0), [_see(150.0, 0.0, 0.0)], 60)
	assert_almost_eq(traffic.side, 22.0, 0.1, "passes on the left")
	# This car leaves the line free, and also the place where it wanted to go.
	_update(traffic, _see(0.0, 2.0, 300.0), [_see(150.0, 44.0, 0.0)], 60)
	assert_eq(traffic.side, 0.0)


func test_does_not_change_its_mind_over_a_little_movement() -> void:
	var traffic := Traffic.new()
	var me := _see(0.0, 0.0, 300.0)
	var sides: Dictionary[float, bool] = {}
	for i: int in 120:
		_update(traffic, me, [_see(150.0, 2.0 if i % 2 == 0 else -2.0, 0.0)], 10)
		sides[signf(traffic.side)] = true
	assert_eq(sides.size(), 1)


func test_does_not_change_sides_through_a_car_beside_it() -> void:
	var traffic := Traffic.new()
	# The other side has more room.
	_update(traffic, _see(0.0, -47.0, 300.0), [_see(5.0, -25.0, 300.0)], 60)
	assert_almost_eq(traffic.side, -47.0, 0.1)


func test_stays_beside_a_car_until_it_is_past() -> void:
	var traffic := Traffic.new()
	var me := _see(0.0, 22.0, 300.0)
	_update(traffic, me, [_see(5.0, 0.0, 100.0)], 60)
	_update(traffic, me, [_see(-32.0, 0.0, 100.0)], 60)
	assert_almost_eq(traffic.side, 22.0, 0.1, "4 px between the bumpers")
	_update(traffic, me, [_see(-40.0, 0.0, 100.0)], 60)
	assert_eq(traffic.side, 0.0, "past it")


func test_goes_where_a_moving_car_will_not_be() -> void:
	var traffic := Traffic.new()
	var other := _see(150.0, 0.0, 0.0)
	# 20 px farther to the left when this car gets there.
	other.side_speed = 50.0
	_update(traffic, _see(0.0, 0.0, 300.0), [other], 60)
	assert_almost_eq(traffic.side, -2.0, 0.1)


func test_only_slows_down_for_a_car_that_is_in_the_way() -> void:
	for side: float in [15.0, 17.0] as Array[float]:
		var traffic := Traffic.new()
		_update(traffic, _see(0.0, 0.0, 300.0), [_see(100.0, side, 0.0)])
		assert_eq(is_inf(traffic.speed_limit), side == 17.0, "%d px to the side" % side)


# While passing, a small advantage is enough. It would not start to pass with it.
func test_finishes_passing_a_car_that_gets_faster() -> void:
	var traffic := Traffic.new()
	var me := _see(0.0, 0.0, 300.0)
	_update(traffic, me, [_see(40.0, 0.0, 200.0)], 60)
	_update(traffic, me, [_see(40.0, 0.0, 290.0)], 60)
	assert_almost_eq(absf(traffic.side), 22.0, 0.1)
	traffic.clear()
	_update(traffic, me, [_see(40.0, 0.0, 290.0)], 60)
	assert_eq(traffic.side, 0.0, "starts afresh")


# On a straight after a bend, both are equally fast. It waits there for the next bend.
func test_stays_out_for_a_while_behind_a_car_that_was_slower() -> void:
	var traffic := Traffic.new()
	var me := _see(0.0, 0.0, 300.0)
	_update(traffic, me, [_see(60.0, 0.0, 250.0)], 60)
	assert_almost_eq(absf(traffic.side), 22.0, 0.1)
	_update(traffic, me, [_see(60.0, 0.0, 300.0)], 60 * 3)
	assert_almost_eq(absf(traffic.side), 22.0, 0.1, "after 3 seconds")
	_update(traffic, me, [_see(60.0, 0.0, 300.0)], 60 * 2)
	assert_eq(traffic.side, 0.0, "after 5 seconds")


func test_does_not_stay_out_far_behind_a_car() -> void:
	for free: float in [65.0, 75.0] as Array[float]:
		var traffic := Traffic.new()
		var me := _see(0.0, 0.0, 300.0)
		_update(traffic, me, [_see(60.0, 0.0, 200.0)], 60)
		_update(traffic, me, [_see(28.0 + free, 0.0, 300.0)], 60)
		assert_eq(traffic.side != 0.0, free == 65.0, "%d px between the bumpers" % free)


func test_only_stays_out_for_the_car_that_was_slower() -> void:
	var traffic := Traffic.new()
	var me := _see(0.0, 0.0, 300.0)
	_update(traffic, me, [_see(60.0, 0.0, 200.0)], 60)
	var another := _see(60.0, 0.0, 300.0)
	another.id = 1
	_update(traffic, me, [another], 60)
	assert_eq(traffic.side, 0.0)


func test_being_beside_a_car_is_not_a_reason_to_stay_out_behind_it() -> void:
	var traffic := Traffic.new()
	var me := _see(0.0, 22.0, 300.0)
	_update(traffic, me, [_see(0.0, 0.0, 290.0)], 60)
	_update(traffic, me, [_see(60.0, 0.0, 300.0)], 60)
	assert_eq(traffic.side, 0.0, "it was never clearly slower")


# Cars swing out before a bend and come back in it.
func test_does_not_go_for_a_gap_on_the_line_that_will_close() -> void:
	for side: float in [-25.0, 25.0] as Array[float]:
		for speed: float in [0.0, 200.0] as Array[float]:
			var traffic := Traffic.new()
			_update(traffic, _see(0.0, 0.0, 300.0), [_see(100.0, side, speed)], 60)
			var wanted := -signf(side) * 22.0 if speed > 0.0 else 0.0
			assert_almost_eq(traffic.side, wanted, 0.1, "at %d px and %d px/s" % [side, speed])
	# Once it is beside or behind, only the place where it is counts.
	var beside := Traffic.new()
	_update(beside, _see(0.0, 0.0, 300.0), [_see(-10.0, 25.0, 200.0)], 60)
	assert_eq(beside.side, 0.0)


func test_slows_down_for_a_car_it_cannot_pass() -> void:
	var limits: Array[float] = []
	for gap: float in [400.0, 200.0, 100.0, 30.0] as Array[float]:
		var traffic := Traffic.new()
		var wall_to_wall := _see(gap, 0.0, 50.0)
		wall_to_wall.half_width = 60.0
		_update(traffic, _see(0.0, 0.0, 300.0), [wall_to_wall])
		limits.append(traffic.speed_limit)
	gut.p("at most %s px/s" % [limits])
	assert_gt(limits[0], 360.0, "far away")
	assert_gt(limits[1], limits[2])
	assert_between(limits[2], 50.0, 300.0)
	assert_lt(limits[3], 50.0, "too close, so slower than the other one")


func test_follows_a_car_it_cannot_pass_at_the_speed_of_that_one() -> void:
	for speed: float in [50.0, 200.0] as Array[float]:
		var traffic := Traffic.new()
		var me := _see(0.0, 0.0, 300.0)
		var wall_to_wall := _see(2.0 * me.half_length + Traffic.FOLLOW_GAP, 0.0, speed)
		wall_to_wall.half_width = 60.0
		_update(traffic, me, [wall_to_wall])
		assert_almost_eq(traffic.speed_limit, speed, 0.1, "neither catches up nor drops back")


# A car that stands still cannot steer around anything.
func test_keeps_moving_while_there_is_a_way_past() -> void:
	var traffic := Traffic.new()
	_update(traffic, _see(0.0, 0.0, 0.0), [_see(32.0, 0.0, 0.0)])
	assert_between(traffic.speed_limit, 30.0, 100.0)


func test_an_equally_fast_car_ahead_is_no_reason_to_swing_out() -> void:
	var traffic := Traffic.new()
	_update(traffic, _see(0.0, 0.0, 300.0), [_see(60.0, 0.0, 290.0)], 60)
	assert_eq(traffic.side, 0.0)


func test_sees_a_car_as_it_is_on_the_road() -> void:
	await _add_track(OVAL)
	# On the long straight, where the line runs along y = 630 to the left or right.
	var spot := _on_line(_place_of(Vector2(450, 630)))
	var car := _add_car(spot * Transform2D(0.0, Vector2(100, -15)), null)
	car.speed = 80.0
	car.velocity = car.transform.x * 80.0
	var seen := Sighting.of(car, _line, _place_of(spot.origin))
	seen.find_edges(_line)
	assert_eq(seen.id, Sighting.of(car, _line, 0.0).id, "the same car")
	assert_ne(seen.id, 0)
	assert_almost_eq(seen.gap, 100.0, 0.5)
	assert_almost_eq(seen.side, 15.0, 0.5, "left is positive")
	assert_almost_eq(seen.speed, 80.0, 0.5)
	assert_almost_eq(seen.side_speed, 0.0, 0.5)
	assert_almost_eq(Vector2(seen.half_length, seen.half_width), Vector2(14, 7), Vector2.ONE)
	assert_almost_eq(seen.left_edge - seen.right_edge, _track.road_width, 1.0)

	car.rotation += PI / 2.0
	car.velocity = car.transform.x * 80.0
	seen = Sighting.of(car, _line, _place_of(spot.origin))
	assert_almost_eq(seen.side_speed, -80.0, 0.5, "drives to the right")
	assert_almost_eq(Vector2(seen.half_length, seen.half_width), Vector2(7, 14), Vector2.ONE)


# Also the first car behind the finish line is ahead of the last one before it.
func test_sees_ahead_across_the_beginning_of_the_line() -> void:
	await _add_track(OVAL)
	var car := _add_car(_on_line(30.0), null)
	assert_almost_eq(Sighting.of(car, _line, _length - 20.0).gap, 50.0, 0.5)


func test_drives_the_same_whether_others_are_far_away_or_not_there() -> void:
	await _add_track(OVAL)
	# It drives through others, so it does not have to care about them.
	var alone := _add_car(_on_line(300.0))
	alone.remove_from_group(&"cars")
	alone.collision_layer = 0
	var car := _add_car(_on_line(300.0))
	# Equal cars half a lap away never get closer.
	_add_car(_on_line(300.0 + _length / 2.0))
	var most_apart := 0.0
	for tick: int in 600:
		await _run_ticks(1)
		most_apart = maxf(most_apart, alone.global_position.distance_to(car.global_position))
	assert_eq(most_apart, 0.0)


func test_begins_on_the_line_again_after_a_reset() -> void:
	await _add_track(OVAL)
	_add_car(_on_line(400.0), null)
	var car := _add_car(_on_line(300.0))
	await _run_ticks(30)
	var pilot: ComputerDriver = car.driver
	assert_gt(absf(pilot._side), 15.0, "passes the parked car")
	car.reset_to(_on_line(700.0))
	await _run_ticks(2)
	assert_eq(pilot._side, 0.0)


# So it has to be slower on the inside of a bend, and may be faster on the outside.
func test_a_bend_is_tighter_on_the_inside() -> void:
	var pilot: ComputerDriver = autofree(ComputerDriver.new())
	pilot._side = -40.0
	assert_almost_eq(1.0 / pilot._get_bend_beside(0.01), 60.0, 0.1, "right of a bend to the right")
	assert_almost_eq(1.0 / pilot._get_bend_beside(-0.01), 120.0, 0.1,
			"right of a bend to the left, where only half of the 40 px count")


# At every level, on straights, in bends and in the hairpin, left, right and in the middle.
func test_gets_around_parked_cars() -> void:
	for path: String in LAYOUTS:
		for level: Difficulty in LEVELS:
			await _add_track(path)
			for i: int in 6:
				var side := [-20.0, 0.0, 20.0][i % 3] as float
				var spot := _on_line(300.0 + _length * i / 6.0) * Transform2D(0.0, Vector2(0, side))
				_add_car(spot, null)
			var car := _add_car(_on_line(60.0), ComputerDriver.new(), level)
			var laps := _count_laps(car)
			var contacts := _count_contacts(car)
			var ticks := await _drive_a_lap(laps)
			gut.p("%s, %s: %d ticks, %d touches" % [
					path.get_file(), level.id, ticks, contacts.touches])
			assert_eq(laps.laps, 1, "drives a lap")
			assert_eq(contacts.touches, 0, "touches nobody")
			_track.free()


# At full speed it has to change over to the only gap, right beside the wall.
func test_does_not_swing_into_the_wall() -> void:
	for side: float in [-1.0, 1.0] as Array[float]:
		await _add_track(OVAL)
		var start := _place_of(Vector2(300, 630))
		for i: int in 4:
			var aside := Transform2D(0.0, Vector2(0, side * (18.0 - 20.0 * i)))
			_add_car(_on_line(start + 420.0) * aside, null)
		var car := _add_car(_on_line(start))
		car.speed = STARTER.max_speed
		var contacts := _count_contacts(car)
		var wall_hits: Array[float] = []
		car.wall_hit.connect(func(strength: float) -> void: wall_hits.append(strength))
		var widest := 0.0
		for tick: int in 110:
			await _run_ticks(1)
			widest = maxf(widest, absf(car.position.y - 630.0))
		gut.p("swings to %.1f px beside the line" % widest)
		assert_gt(_place_of(car.global_position), start + 450.0, "is past them")
		assert_eq(contacts.touches, 0)
		assert_eq(wall_hits, [] as Array[float])
		# With 8 px of room, its place is 40 px beside the line.
		assert_lt(widest, 45.0, "hardly swings past its place")
		_track.free()


func test_overtakes_a_slow_car() -> void:
	for path: String in LAYOUTS:
		var hits: Array[int] = []
		var times: Array[int] = []
		for pilot: ComputerDriver in [ComputerDriver.new(), Blind.new()] as Array[ComputerDriver]:
			await _add_track(path)
			var slow := Slow.new()
			slow.fastest = 150.0
			_add_car(_on_line(250.0), slow)
			var car := _add_car(_on_line(60.0), pilot)
			var laps := _count_laps(car)
			var contacts := _count_contacts(car)
			times.append(await _drive_a_lap(laps))
			assert_eq(laps.laps, 1, "drives a lap")
			hits.append(contacts.touches)
			_track.free()
		gut.p("%s: touches in %s ticks, laps in %s ticks" % [path.get_file(), hits, times])
		assert_eq(hits[0], 0, "gets past without touching")
		# Every hit throws it back a little, so it touches again and again, not all the time.
		assert_gt(hits[1], 20, "keeps running into it if it does not look")
		assert_lt(times[0], times[1] - 30, "and is faster like this")


# As fast as the computer on the straights, so there is no advantage to see there.
func test_passes_a_player_who_is_slow_only_in_bends() -> void:
	for path: String in LAYOUTS:
		for level: Difficulty in LEVELS:
			var seconds: Array[float] = []
			for share: float in CAREFUL_SHARES[path][level.id]:
				seconds.append(await _time_to_pass(path, level, share))
			gut.p("%s, %s: past after %.1f, %.1f and %.1f s" % ([path.get_file(), level.id] + seconds))
			if level.id == &"easy":
				# One who is just a second slower may keep this level behind for a whole race.
				seconds.remove_at(0)
			assert_does_not_have(seconds, INF, "%s, %s: gets past" % [path, level.id])


func test_brakes_behind_cars_that_block_the_whole_road() -> void:
	await _add_track(OVAL)
	var start := _place_of(Vector2(300, 630))
	_add_row(start + 400.0)
	var car := _add_car(_on_line(start))
	car.speed = 300.0
	var contacts := _count_contacts(car)
	await _run_ticks(110)
	assert_eq(contacts.touches, 0, "does not ram them")
	assert_lt(absf(car.speed), 10.0, "stands")
	assert_between(_place_of(car.global_position), start + 340.0, start + 372.0, "right behind them")

	# Then getting unstuck takes over, and pushes if need be.
	var laps := _count_laps(car)
	await _drive_a_lap(laps)
	assert_eq(laps.laps, 1, "gets past in the end")


# Three cars next to each other all want through the same gap.
func test_cars_that_want_the_same_way_do_not_stop_each_other() -> void:
	await _add_track(SWITCHBACK)
	_add_car(_on_line(420.0) * Transform2D(0.0, Vector2(0, -20)), null)
	var counts: Dictionary[Car, LapProgress] = {}
	for side: float in [-25.0, 0.0, 25.0] as Array[float]:
		var car := _add_car(_on_line(250.0) * Transform2D(0.0, Vector2(0, side)))
		counts[car] = _count_laps(car)
	for tick: int in 60 * 25:
		await _run_ticks(1)
		if counts.values().all(func(laps: LapProgress) -> bool: return laps.laps > 0):
			break
	for laps: LapProgress in counts.values():
		assert_eq(laps.laps, 1)


# Blocked on both sides, it reverses and picks a side at random.
func test_the_same_seed_drives_the_same_way() -> void:
	var ends: Array[Vector2] = []
	for random_seed: int in [7, 7, 8] as Array[int]:
		await _add_track(OVAL)
		var start := _place_of(Vector2(300, 630))
		_add_row(start + 100.0)
		var pilot := ComputerDriver.new()
		pilot.random_seed = random_seed
		var car := _add_car(_on_line(start), pilot)
		await _run_ticks(200)
		ends.append(car.global_position)
		_track.free()
	assert_eq(ends[0], ends[1])
	assert_ne(ends[0], ends[2])


## Lets [param traffic] decide for some ticks in the same situation.
func _update(traffic: Traffic, me: Sighting, others: Array[Sighting], ticks := 1) -> void:
	for i: int in ticks:
		traffic.update(me, others, STARTER.brake_deceleration, TICK)


## Returns a car on a road that is 140 px wide.
func _see(gap: float, side: float, speed: float) -> Sighting:
	var seen := Sighting.new()
	seen.gap = gap
	seen.side = side
	seen.speed = speed
	seen.own_speed = 300.0
	seen.half_length = 14.0
	seen.half_width = 7.0
	seen.left_edge = 70.0
	seen.right_edge = -70.0
	return seen


## Lets the computer start 80 px behind a [Careful] player. Returns after how many seconds it
## is well past, or INF if it is not within a race.
func _time_to_pass(path: String, level: Difficulty, share: float) -> float:
	await _add_track(path)
	var player := Careful.new()
	player.share = share
	_add_car(_on_line(180.0), player, level)
	var computer := ComputerDriver.new()
	_add_car(_on_line(100.0), computer, level)
	var seconds := INF
	var race_way := _length * Race.LAP_COUNT
	for tick: int in 60 * 90:
		await _run_ticks(1)
		if computer._way > player._way + 80.0 + 60.0:
			seconds = tick * TICK
			break
		if player._way > race_way:
			break
	_track.free()
	return seconds


## Lets the cars drive until the lap is done, and returns how many ticks it took.
func _drive_a_lap(laps: LapProgress) -> int:
	for tick: int in 60 * 40:
		if laps.laps > 0:
			return tick
		await _run_ticks(1)
	return 60 * 40


func _count_contacts(car: Car) -> Contacts:
	var contacts := Contacts.new()
	contacts.me = car
	_track.add_child(contacts)
	_track.move_child(contacts, 0)
	return contacts


func _add_track(path: String) -> void:
	# So that nothing is added in the middle of a tick.
	await get_tree().physics_frame
	_track = (load(path) as PackedScene).instantiate()
	add_child_autofree(_track)
	_line = _track.get_node(^"RacingLine")
	_length = _line.curve.get_baked_length()
	# The walls can be seen one tick after they were added.
	await _run_ticks(1)


func _on_line(offset: float) -> Transform2D:
	return _line.curve.sample_baked_with_rotation(fposmod(offset, _length))


func _place_of(point: Vector2) -> float:
	return _line.curve.get_closest_offset(point)


## Adds a car, parked if [param pilot] is null.
func _add_car(spot: Transform2D, pilot: ComputerDriver = ComputerDriver.new(),
		level := LEVELS[2]) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.transform = spot
	if pilot != null:
		pilot.racing_line = _line
		pilot.gates = _track.get_node(^"Gates")
		pilot.cornering = level.cornering
		pilot.braking = level.braking
		if pilot.random_seed == 0:
			pilot.random_seed = 60
		car.add_child(pilot)
		car.driver = pilot
	_track.add_child(car)
	return car


## Parks cars next to each other with no room between them.
func _add_row(offset: float) -> void:
	for i: int in 5:
		_add_car(_on_line(offset) * Transform2D(0.0, Vector2(0, 28.0 * i - 56.0)), null)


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


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
