extends GutTest
## Drives whole laps in the real race with an autopilot, to notice when the
## handling the owner approved on 2026-12-23 changes. It uses the race's own car
## with the real starter stats, so tuning them is meant to fail here.
##
## If a change in feel is intended, measure the new laps and update the constants.

const RACE_SCENE := preload("res://race/race.tscn")
const LAPS := 3
## Plenty for three laps of 8 to 9 seconds. A stuck car stops the drive here.
const TIME_LIMIT := 40.0

## Lap times in seconds. The first lap starts from a standstill.
const BRAKING_LAPS: Array[float] = [8.63, 7.87, 7.87]
const FLAT_OUT_LAPS: Array[float] = [8.85, 8.11, 8.11]
## Tighter than the usual 2%, because laps hardly vary: running the game at 30 or
## 240 ticks per second instead of 60 changes them by less than 0.5%.
const TOLERANCE := 0.01
## Braking wins by about 0.23 s per lap. It has to stay a clear win.
const LEAST_GAIN := 0.1


## Aims at a point ahead on the racing line, with full throttle except for the
## hairpin. It knows nothing about the car's stats, so it does not adapt to them.
class Autopilot extends Driver:
	const LOOK_AHEAD := 90.0
	const STEER_GAIN := 4.0
	## Distances before the end of the racing line, in px. The hairpin is its last
	## 283 px.
	const BRAKE_AT := 373.0
	const HAIRPIN_AT := 283.0
	const FULL_THROTTLE_AT := 60.0
	## In px/s, with the pedal position that holds it at the approved top speed.
	const HAIRPIN_SPEED := 250.0
	const HAIRPIN_THROTTLE := HAIRPIN_SPEED / 360.0

	var line: Curve2D
	var brakes_for_hairpin := false

	## One entry per finished lap.
	var lap_times: Array[float] = []
	var lap_hits: Array[int] = []
	var hairpin_speeds: Array[float] = []

	var _hits := 0
	var _time := 0.0
	var _travelled := 0.0
	var _last_offset := -1.0

	func drive(car: Car) -> void:
		var length := line.get_baked_length()
		var offset := line.get_closest_offset(car.position)
		_keep_time(car, offset, length)

		var target := line.sample_baked(fposmod(offset + LOOK_AHEAD, length))
		var turn := angle_difference(car.rotation, car.position.angle_to_point(target))
		car.steer = clampf(turn * STEER_GAIN, -1.0, 1.0)

		var left := length - offset
		var slow := brakes_for_hairpin and left < BRAKE_AT and left > FULL_THROTTLE_AT
		car.brake = 1.0 if slow and car.speed > HAIRPIN_SPEED else 0.0
		car.throttle = HAIRPIN_THROTTLE if slow else 1.0

	func count_hit(_strength: float) -> void:
		_hits += 1

	# Adds up the way along the line, so driving backward does not finish a lap.
	func _keep_time(car: Car, offset: float, length: float) -> void:
		if _last_offset >= 0.0:
			_time += car.get_physics_process_delta_time()
			_travelled += wrapf(offset - _last_offset, -length / 2.0, length / 2.0)
			var hairpin := length - HAIRPIN_AT
			if _last_offset < hairpin and offset >= hairpin:
				hairpin_speeds.append(car.speed)
		_last_offset = offset
		if _travelled >= length:
			lap_times.append(_time)
			lap_hits.append(_hits)
			_travelled -= length
			_time = 0.0
			_hits = 0


func test_braking_for_the_hairpin_gives_three_clean_laps() -> void:
	var pilot := await _drive_laps(true)
	_assert_lap_times(pilot, BRAKING_LAPS)
	assert_eq(pilot.lap_hits, [0, 0, 0] as Array[int], "wall hits per lap")
	for speed: float in pilot.hairpin_speeds:
		assert_almost_eq(speed, Autopilot.HAIRPIN_SPEED, 5.0, "slows down in time")


func test_flat_out_laps_scrape_the_hairpin_wall() -> void:
	var pilot := await _drive_laps(false)
	_assert_lap_times(pilot, FLAT_OUT_LAPS)
	for hits: int in pilot.lap_hits:
		assert_between(hits, 1, 3, "wall hits in a lap")


func test_braking_for_the_hairpin_beats_flat_out() -> void:
	var braking := await _drive_laps(true)
	var flat_out := await _drive_laps(false)
	if braking.lap_times.size() < LAPS or flat_out.lap_times.size() < LAPS:
		fail_test("a car did not finish")
		return
	for lap: int in LAPS:
		assert_gt(flat_out.lap_times[lap] - braking.lap_times[lap], LEAST_GAIN,
				"seconds gained in lap %d" % (lap + 1))


## Lets an autopilot drive the race's own car until it finishes or time is up.
## The race starts with its real countdown, and the pilot only gets to drive once
## that is over.
func _drive_laps(brakes_for_hairpin: bool) -> Autopilot:
	var race: Race = RACE_SCENE.instantiate()
	add_child(race)
	var car: Car = race.get_node(^"Cars/Car")
	# Outside the race, because the results are read after the race is gone.
	var pilot: Autopilot = add_child_autofree(Autopilot.new())
	pilot.line = (race.get_node(^"Track/RacingLine") as Path2D).curve
	pilot.brakes_for_hairpin = brakes_for_hairpin
	car.driver = pilot
	car.wall_hit.connect(pilot.count_hit)
	for tick: int in roundi(TIME_LIMIT * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if pilot.lap_times.size() == LAPS:
			break
	var race_time := race.race_time
	race.free()
	gut.p("laps %s, wall hits %s, speed into the hairpin %s" % [
		pilot.lap_times, pilot.lap_hits, pilot.hairpin_speeds,
	])
	if pilot.lap_times.size() == LAPS:
		var total := pilot.lap_times[0] + pilot.lap_times[1] + pilot.lap_times[2]
		# The pilot starts counting one tick after the race.
		assert_almost_eq(race_time, total, 1.5 / Engine.physics_ticks_per_second,
				"race clock against the laps")
	return pilot


func _assert_lap_times(pilot: Autopilot, expected: Array[float]) -> void:
	assert_eq(pilot.lap_times.size(), LAPS, "laps finished")
	for lap: int in pilot.lap_times.size():
		assert_almost_eq(pilot.lap_times[lap], expected[lap], expected[lap] * TOLERANCE,
				"time of lap %d" % (lap + 1))
