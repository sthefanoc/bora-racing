extends GutTest
## Checks the tool that lets computer cars race each other, above all that it notices when
## something is wrong. Also lets two of them race on every layout there is, so a new one
## that they cannot drive fails here.

const RaceSimulation := preload("res://tools/race_simulation.gd")
const SimulateRaces := preload("res://tools/simulate_races.gd")
const SCRIPT_PATH := "res://tools/simulate_races.gd"
const OVAL := preload("res://tracks/test_oval.tscn")
const CAR_SCENE := preload("res://car/car.tscn")

var _simulation: RaceSimulation


## Never drives off.
class SleepingDriver extends RaceSimulation.WatchedDriver:
	## Where the cars start. Outlives the driver.
	var starts: Array[Vector2] = []
	## What the drivers were given. Outlives them as well.
	var skills: Array[Vector2] = []
	var seeds: Array[int] = []
	var _is_first := true

	func drive(car: Car) -> void:
		if _is_first:
			starts.append(car.global_position)
			skills.append(Vector2(cornering, braking))
			seeds.append(random_seed)
		_is_first = false


## Never drives off. Reports a wall hit of the first car after each lap that one completes.
class ReportingDriver extends SleepingDriver:
	var _laps := 0

	func drive(car: Car) -> void:
		super(car)
		var race: Race = car.get_node(^"../..")
		var other := race.get_cars()[0]
		if race.get_laps(other) > _laps:
			_laps += 1
			other.wall_hit.emit(100.0)


## Cannot steer, so being put back does not help either.
class StraightDriver extends RaceSimulation.WatchedDriver:
	func drive(car: Car) -> void:
		super(car)
		car.steer = 0.0


## Falls asleep on the way once, until the car is put back.
class SleepyDriver extends RaceSimulation.WatchedDriver:
	## Where the car slept, and where it was put back. Outlives the driver.
	var places: Array[Vector2] = []
	var _is_awake := false

	func drive(car: Car) -> void:
		super(car)
		if not _is_awake and car.global_position.x > 700.0:
			car.throttle = 0.0
			car.brake = 0.0

	func _put_back(car: Car) -> bool:
		places.append(car.global_position)
		_is_awake = super(car)
		places.append(car.global_position)
		return _is_awake


func before_each() -> void:
	_simulation = RaceSimulation.new()
	_simulation.layout = OVAL


func test_two_cars_race_on_every_layout() -> void:
	var layouts := RaceSimulation.find_layouts()
	assert_has(layouts, "res://tracks/test_oval.tscn")
	assert_has(layouts, "res://tracks/switchback_track.tscn")
	assert_eq(RaceSimulation.find_name_clash(layouts), "")
	for layout: String in layouts:
		_simulation.layout = load(layout)
		var outcome := await _simulation.run(self)
		assert_eq(outcome.troubles, [] as Array[String], layout)
		assert_eq(SimulateRaces.judge([outcome]), SimulateRaces.Result.CLEAN, layout)
		assert_eq(outcome.entries.size(), 2)
		for entry: RaceSimulation.Entry in outcome.entries:
			assert_eq(entry.lap_times.size(), Race.LAP_COUNT, "%s, %s" % [layout, entry.name])


func test_the_same_seed_gives_the_same_race_whatever_ran_before() -> void:
	var reports: Array[String] = []
	for random_seed: int in [2, 1, 2]:
		_simulation.random_seed = random_seed
		reports.append(_report(await _simulation.run(self)))
	assert_eq(reports[0], reports[2])
	assert_ne(reports[0], reports[1], "another seed, another race")


# A stuck car reverses for a random time, to a random side.
func test_stuck_cars_do_the_same_with_the_same_seed() -> void:
	_simulation.car_count = 1
	_simulation.make_driver = func() -> StraightDriver: return StraightDriver.new()
	var troubles: Array[Array] = []
	for random_seed: int in [2, 2, 3]:
		_simulation.random_seed = random_seed
		troubles.append((await _simulation.run(self)).troubles.map(func(text: String) -> String:
			return text.get_slice(" at ", 1)))
	assert_eq(troubles[0], troubles[1])
	assert_ne(troubles[0], troubles[2], "another seed, other times")


func test_two_cars_meet_at_every_pair_of_levels_in_both_orders() -> void:
	var pairs: Dictionary[String, bool] = {}
	for random_seed: int in range(1, 10):
		_simulation.random_seed = random_seed
		pairs["%s %s" % [_simulation._get_level(0).id, _simulation._get_level(1).id]] = true
	assert_eq(pairs.size(), 9)


# --- What it has to notice


# Five cars on a layout with two start markers. Nobody finishes, so nothing but the time
# limit ends the race.
func test_a_race_that_never_ends_is_stopped() -> void:
	var starts: Array[Vector2] = []
	var skills: Array[Vector2] = []
	var seeds: Array[int] = []
	_simulation.car_count = 5
	_simulation.random_seed = 4
	_simulation.make_driver = func() -> SleepingDriver:
		var driver := SleepingDriver.new()
		driver.starts = starts
		driver.skills = skills
		driver.seeds = seeds
		return driver
	var outcome := await _simulation.run(self)
	assert_eq(starts, [Vector2(400, 630), Vector2(400, 665), Vector2(350, 630),
			Vector2(350, 665), Vector2(300, 630)] as Array[Vector2], "in rows on the grid")
	assert_eq(outcome.entries.map(func(entry: RaceSimulation.Entry) -> StringName:
		return entry.level.id), [&"normal", &"normal", &"hard", &"hard", &"easy"])
	for i: int in 5:
		var level := outcome.entries[i].level
		assert_almost_eq(skills[i], Vector2(level.cornering, level.braking),
				Vector2(level.variation + 0.001, 0.001), "drives at its level")
		assert_eq(seeds.count(seeds[i]), 1, "a seed of its own")
	assert_eq(outcome.troubles.size(), 5)
	assert_eq(SimulateRaces.judge([outcome]), SimulateRaces.Result.FAILED)


func test_a_car_that_never_finishes_is_reported() -> void:
	var count: Array[int] = [0]
	_simulation.make_driver = func() -> RaceSimulation.WatchedDriver:
		count[0] += 1
		return SleepingDriver.new() if count[0] == 2 else RaceSimulation.WatchedDriver.new()
	var outcome := await _simulation.run(self)
	assert_true(outcome.entries[0].has_finished)
	assert_false(outcome.entries[1].has_finished)
	assert_eq(outcome.entries[1].lap_times.size(), 0)
	assert_eq(outcome.troubles.size(), 1)
	assert_string_contains(outcome.troubles[0], "seed 1: Car2 (easy) did not finish")
	assert_string_contains(outcome.troubles[0], "in lap 1 at (400")
	assert_false(outcome.have_all_finished())
	assert_eq(SimulateRaces.judge([outcome]), SimulateRaces.Result.FAILED)


func test_a_broken_driver_is_reported() -> void:
	_simulation.car_count = 1
	_simulation.make_driver = func() -> StraightDriver: return StraightDriver.new()
	var outcome := await _simulation.run(self)
	var entry := outcome.entries[0]
	assert_false(entry.has_finished)
	assert_gt(entry.wall_hits, 3)
	assert_gt(entry.reversed, 3)
	assert_gt(entry.put_back, 3)
	assert_eq(outcome.troubles.size(), entry.put_back + 1)
	assert_eq(outcome.car_hits, 0, "alone")
	assert_eq(SimulateRaces.judge([outcome]), SimulateRaces.Result.FAILED)


func test_a_car_that_finishes_only_with_help_is_reported() -> void:
	_simulation.car_count = 1
	var places: Array[Vector2] = []
	_simulation.make_driver = func() -> SleepyDriver:
		var driver := SleepyDriver.new()
		driver.places = places
		return driver
	var outcome := await _simulation.run(self)
	assert_true(outcome.have_all_finished())
	assert_true(outcome.needed_help())
	assert_eq(outcome.entries[0].reversed, 1, "tried that first")
	assert_eq(outcome.entries[0].put_back, 1)
	assert_eq(places.size(), 2)
	assert_almost_eq(places[1], Vector2(410, 630), Vector2(1, 1), "just before the last gate")
	assert_eq(outcome.troubles.size(), 1)
	assert_string_contains(outcome.troubles[0], "seed 1: Car1 (normal) was put back at ")
	assert_string_contains(outcome.troubles[0], "in lap 1 at %s" % places[0].round())
	var clean := RaceSimulation.Outcome.new()
	assert_eq(SimulateRaces.judge([clean]), SimulateRaces.Result.CLEAN)
	assert_eq(SimulateRaces.judge([outcome, clean]), SimulateRaces.Result.NEEDED_HELP)
	var failed := RaceSimulation.Outcome.new()
	failed.entries.append(RaceSimulation.Entry.new())
	assert_eq(SimulateRaces.judge([failed, outcome]), SimulateRaces.Result.FAILED, "the worst counts")


# A touch goes on for many ticks but counts once, also when it is broken for a moment.
func test_hits_between_cars_count_once_each() -> void:
	var counter := RaceSimulation.ContactCounter.new()
	add_child_autofree(counter)
	var cars: Array[Car] = []
	for i: int in 2:
		var car: Car = CAR_SCENE.instantiate()
		car.position = Vector2(100.0 * i, 0)
		cars.append(car)
		add_child_autofree(car)
	counter.cars = cars
	await _run_ticks(5)
	assert_eq(counter.count, 0)
	for expected: int in [1, 2]:
		cars[0].reset_to(Transform2D(0.0, Vector2.ZERO))
		cars[0].throttle = 1.0
		await _run_ticks(80)
		assert_eq(counter.count, expected)
		assert_gt(cars[1].position.x, 101.0, "was pushed")
		assert_eq(counter.count_after_finish, 0)
		cars[1].reset_to(Transform2D(0.0, Vector2(100, 0)))
	counter.finished.append(cars[1])
	cars[0].reset_to(Transform2D(0.0, Vector2.ZERO))
	await _run_ticks(80)
	assert_eq(counter.count, 2)
	assert_eq(counter.count_after_finish, 1)


# The second car never starts, so the race goes on after the first one has finished.
func test_wall_hits_after_the_finish_are_counted_apart() -> void:
	var count: Array[int] = [0]
	_simulation.make_driver = func() -> RaceSimulation.WatchedDriver:
		count[0] += 1
		return ReportingDriver.new() if count[0] == 2 else RaceSimulation.WatchedDriver.new()
	var outcome := await _simulation.run(self)
	assert_true(outcome.entries[0].has_finished)
	assert_eq(outcome.entries[0].wall_hits, 2, "after the laps 1 and 2")
	assert_eq(outcome.entries[0].wall_hits_after_finish, 1)


# --- The command


func test_the_command_prints_a_report_and_returns_the_result() -> void:
	var output: Array = []
	var arguments := ["--races=1", "--layout=test_oval", "--levels=hard", "--cars=1", "--seed=7"]
	assert_eq(_run_command(arguments, output), SimulateRaces.Result.CLEAN)
	assert_string_contains(str(output[0]), "Races: 1 per layout, seeds 7 to 7. Cars: 1.")
	# The first lap takes more than 8 seconds and does not count.
	var row := RegEx.create_from_string(
			"\\| test_oval \\| Hard \\| 1 of 1 (\\| 7\\.\\d\\d s ){3}\\| 0 \\| 0 \\| 0 \\|")
	assert_not_null(row.search(str(output[0])), str(output[0]))
	assert_string_contains(str(output[0]), "1 of 1 races finished by all cars, 0 needed help")
	assert_string_contains(str(output[0]), "SIMULATION OVER: ")
	assert_false("Easy" in str(output[0]))


# The level of a single car changes with the seed.
func test_each_race_of_the_command_has_the_next_seed() -> void:
	var output: Array = []
	_run_command(["--races=2", "--layout=test_oval", "--cars=1", "--seed=4"], output)
	assert_string_contains(str(output[0]), "| Normal | 1 of 1 |")
	assert_string_contains(str(output[0]), "| Hard | 1 of 1 |")


func test_describes_laps() -> void:
	assert_eq(SimulateRaces.describe_laps([8.0, 7.0, 10.0]), ["7.00 s", "8.33 s", "10.00 s"] as Array[String])
	assert_eq(SimulateRaces.describe_laps([]), ["–", "–", "–"] as Array[String])


func test_two_layouts_with_the_same_name_are_an_error() -> void:
	assert_eq(RaceSimulation.find_name_clash(["res://a/oval.tscn", "res://b.tscn", "res://c/oval.tscn"]),
			"Two layouts have the same name: res://a/oval.tscn and res://c/oval.tscn")
	var output: Array = []
	assert_eq(_run_command([], output, "res://tests/name_clash_tool.gd"),
			SimulateRaces.Result.WRONG_OPTIONS)
	assert_string_contains(str(output[0]), "Two layouts have the same name: ")


func test_the_command_refuses_wrong_options() -> void:
	var problems: Dictionary[String, String] = {
		"--cars=0": "--cars needs a whole number from 1",
		"--layout=moon": "Unknown layout moon. There are: ",
		"--levels=easy,extreme": "Unknown or repeated level in --levels=easy,extreme",
		"--levels=easy,easy": "Unknown or repeated level in --levels=easy,easy",
		"--lapse=2": "Unknown option --lapse=2",
	}
	for option: String in problems:
		var output: Array = []
		assert_eq(_run_command([option], output), SimulateRaces.Result.WRONG_OPTIONS, option)
		assert_string_contains(str(output[0]), problems[option])


# As simulate.sh does it, but without an import, which would disturb this very process.
func _run_command(options: Array, output: Array, script := SCRIPT_PATH) -> int:
	return OS.execute(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
			"-s", script, "--"] + options, output, true)


## Everything that a race reports, to compare two.
func _report(outcome: RaceSimulation.Outcome) -> String:
	var parts: Array[String] = ["%d hits" % outcome.car_hits]
	for entry: RaceSimulation.Entry in outcome.entries:
		parts.append("%s %s %s" % [entry.name, entry.level.id, entry.lap_times])
	return ", ".join(parts)


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
