extends GutTest
## Checks the levels for races against the computer: how fast they are, that chance keeps
## them apart, and that the choice reaches the race and is kept. test_start_screen.gd
## covers the button.
##
## The cars that drive laps here are not in the group [code]cars[/code], so many can share
## a road without touching.

const OVAL := "res://tracks/test_oval.tscn"
const SWITCHBACK := "res://tracks/switchback_track.tscn"
const RACE_SCENE := preload("res://race/computer_race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const LapTest := preload("res://tests/test_laps.gd")
const EASY: Difficulty = preload("res://race/difficulty/easy.tres")
const NORMAL: Difficulty = preload("res://race/difficulty/normal.tres")
const HARD: Difficulty = preload("res://race/difficulty/hard.tres")
const TempFolder := preload("res://tests/temp_folder.gd")
const LEVELS: Array[Difficulty] = [EASY, NORMAL, HARD]
# These limits belong to the values in the level files. When the owner chooses other
# values, adjust those that no longer fit. The test prints the measured numbers.
## Shortest and longest flying lap per level, in seconds.
const LAP_RANGES: Dictionary[String, Array] = {
	OVAL: [[9.6, 10.5], [8.1, 8.65], [7.75, 7.95]],
	SWITCHBACK: [[17.2, 18.6], [14.4, 15.6], [13.5, 13.95]],
}
## The slowest lap of a level is at least this much faster than the fastest one of the
## level below, in seconds.
const LEAST_GAP := 0.2
## How far each level is behind a player who never brakes, after three laps on the oval,
## in seconds. Negative numbers are ahead.
const BEHIND_FLAT_OUT: Array[Array] = [[4.5, 7.0], [0.1, 1.5], [-1.2, -0.4]]
## The same for easy and a cautious player, who brakes for the hairpin and never presses
## the accelerator farther than [constant CAUTIOUS_THROTTLE].
const EASY_BEHIND_CAUTIOUS: Array[float] = [0.5, 3.0]
const CAUTIOUS_THROTTLE := 0.8
const LAPS := 3
const SEEDS := 4
## Enough for the slowest car here. A stuck one stops the drive.
const TIME_LIMIT := 60.0

var _temp_dir: DirAccess
var _chosen_dir: String
var _track: Track
var _runs: Array[Run] = []


## One car and its laps.
class Run:
	var label: String
	var car: Car
	var progress: LapProgress
	var lap_times: Array[float] = []
	var hits := 0
	var total := 0.0


## Drives like the autopilot of the lap test, but slower.
class CautiousPilot extends LapTest.Autopilot:
	func drive(car: Car) -> void:
		super(car)
		car.throttle = minf(car.throttle, CAUTIOUS_THROTTLE)


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())
	DifficultySettings.load_saved()


# The choice is global, so it would leak into other tests.
func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	DifficultySettings.load_saved()
	_runs.clear()


# --- The levels


# Besides some seeds, the slowest and the fastest driver that chance can make. More
# cornering is always faster in this range, so no seed can lie outside of these.
func test_lap_times_of_each_level_on_both_layouts() -> void:
	for path: String in LAP_RANGES:
		await _add_track(path)
		var runs_by_level: Array[Array] = []
		for level: Difficulty in LEVELS:
			var runs: Array[Run] = []
			for share: float in [-1.0, 1.0]:
				var driver := _make_driver(level, 0)
				driver.cornering = level.cornering + share * level.variation
				runs.append(_add_run(driver, "%s at %+d" % [level.title, share]))
			for number: int in SEEDS:
				runs.append(_add_run(_make_driver(level, number + 1),
						"%s, seed %d" % [level.title, number + 1]))
			runs_by_level.append(runs)
		var flat_out: Run
		var cautious: Run
		if path == OVAL:
			flat_out = _add_pilot(LapTest.Autopilot.new(), "flat-out")
			cautious = _add_pilot(CautiousPilot.new(), "cautious")
		await _drive()
		for run: Run in _runs:
			assert_eq(run.lap_times.size(), LAPS, "finishes: %s, %s" % [run.label, path.get_file()])
		if _runs.any(func(run: Run) -> bool: return run.lap_times.size() < LAPS):
			return

		var last_fastest := INF
		for i: int in LEVELS.size():
			var laps: Array[float] = []
			for run: Run in runs_by_level[i]:
				assert_eq(run.hits, 0, "wall hits, %s, %s" % [run.label, path.get_file()])
				laps.append_array(run.lap_times.slice(1))
			var fastest: float = laps.min()
			var slowest: float = laps.max()
			gut.p("%s, %s: laps of %.2f to %.2f s"
					% [path.get_file(), LEVELS[i].title, fastest, slowest])
			assert_between(fastest, LAP_RANGES[path][i][0], LAP_RANGES[path][i][1])
			assert_between(slowest, LAP_RANGES[path][i][0], LAP_RANGES[path][i][1])
			assert_gt(slowest - fastest, 0.02, "chance makes a difference")
			assert_gt(last_fastest - slowest, LEAST_GAP, "faster than the level below")
			last_fastest = fastest
		if path == OVAL:
			assert_gt(flat_out.hits, 0, "the flat-out player scrapes through the hairpin")
			for i: int in LEVELS.size():
				_check_total(runs_by_level[i], flat_out, BEHIND_FLAT_OUT[i])
			_check_total(runs_by_level[0], cautious, EASY_BEHIND_CAUTIOUS)
		_track.free()


## Checks by how much [param runs] finish behind [param player], from the least to the most.
func _check_total(runs: Array[Run], player: Run, limits: Array) -> void:
	for run: Run in runs:
		var behind := run.total - player.total
		var text := "%s is %.2f s behind the %s player" % [run.label, behind, player.label]
		gut.p(text)
		assert_between(behind, limits[0], limits[1], text)


func test_chance_stays_within_the_variation() -> void:
	for level: Difficulty in LEVELS:
		var values: Array[float] = []
		var random := RandomNumberGenerator.new()
		random.seed = 59
		var driver: ComputerDriver = autofree(ComputerDriver.new())
		for i: int in 500:
			level.apply_to(driver, random)
			values.append(driver.cornering)
			assert_eq(driver.braking, level.braking)
		assert_between(values.min(), level.cornering - level.variation,
				level.cornering - 0.9 * level.variation, level.title)
		assert_between(values.max(), level.cornering + 0.9 * level.variation,
				level.cornering + level.variation, level.title)
		assert_eq(_make_driver(level, 7).cornering, _make_driver(level, 7).cornering, "same seed")
		assert_ne(_make_driver(level, 7).cornering, _make_driver(level, 8).cornering, "other seed")


# Renaming a level for the players must not lose what they chose.
func test_levels_keep_their_ids() -> void:
	assert_eq(DifficultySettings.LEVELS, LEVELS)
	assert_eq(LEVELS.map(func(level: Difficulty) -> StringName: return level.id),
			[&"easy", &"normal", &"hard"])


# --- In the race


func test_the_race_uses_the_chosen_level_and_only_for_the_computer() -> void:
	for level: Difficulty in [NORMAL, HARD, EASY] as Array[Difficulty]:
		_choose(level)
		var race := _add_race()
		var skill: ComputerSkill = race.get_node(^"ComputerSkill")
		assert_eq(skill.level, level)
		var driver: ComputerDriver = race.get_node(^"Cars/Car2/ComputerDriver")
		assert_between(driver.cornering, level.cornering - level.variation,
				level.cornering + level.variation, level.title)
		assert_eq(driver.braking, level.braking)
		assert_is((race.get_node(^"Cars/Car") as Car).driver, HumanDriver)
		for car: Car in race.get_cars():
			assert_eq(car.stats, TimeTrial.STATS, "the same car at every level")
		race.free()


func test_races_differ_unless_they_have_the_same_seed() -> void:
	var values: Array[float] = []
	for random_seed: int in [0, 0, 0, 5, 5, 6]:
		var race := _add_race(random_seed)
		values.append((race.get_node(^"Cars/Car2/ComputerDriver") as ComputerDriver).cornering)
		race.free()
	assert_false(values[0] == values[1] and values[1] == values[2], "%s" % [values])
	assert_eq(values[3], values[4])
	assert_ne(values[4], values[5])


# One number for the whole race, so that it can be repeated.
func test_the_seed_of_the_race_also_gives_each_driver_one() -> void:
	var seeds: Array[Array] = []
	var speeds: Array[float] = []
	for random_seed: int in [5, 5, 6, 0]:
		var skill := ComputerSkill.new()
		skill.random_seed = random_seed
		skill.cars = Node2D.new()
		skill.add_child(skill.cars)
		var drivers: Array[ComputerDriver] = []
		for i: int in 3:
			var car: Car = CAR_SCENE.instantiate()
			var driver := ComputerDriver.new()
			car.add_child(driver)
			car.driver = driver
			skill.cars.add_child(car)
			drivers.append(driver)
		drivers[2].random_seed = 77
		add_child(skill)
		seeds.append(drivers.map(func(driver: ComputerDriver) -> int: return driver.random_seed))
		speeds.append(drivers[0].cornering)
		skill.free()
	assert_eq(seeds[0], seeds[1], "same race, same drivers")
	assert_ne(seeds[0][0], seeds[0][1], "another one for each driver")
	assert_does_not_have(seeds[0], 0)
	assert_ne(seeds[0][0], seeds[2][0], "another race, other drivers")
	for of_race: Array in seeds:
		assert_eq(of_race[2], 77, "set by hand")
	assert_eq(seeds[3], [0, 0, 77], "without a seed, all is left to chance")

	# The levels are drawn first, so their lap times stay as they were measured.
	var level := DifficultySettings.get_level()
	assert_eq(speeds[0], _make_driver(level, 5).cornering)


func test_results_name_the_level_only_against_the_computer() -> void:
	_choose(HARD)
	for path: String in [StartScreen.RACE_PATH, StartScreen.TIME_TRIAL_PATH,
			StartScreen.VERSUS_PATH]:
		var race: Race = (load(path) as PackedScene).instantiate()
		race.countdown_seconds = 0.0
		add_child_autofree(race)
		await get_tree().physics_frame
		await get_tree().physics_frame
		race.end_race()
		var label: Label = race.get_node(^"ResultsScreen/Center/Panel/Rows/Level")
		assert_eq(label.is_visible_in_tree(), path == StartScreen.RACE_PATH, path)
		if path == StartScreen.RACE_PATH:
			assert_eq(label.text, "Level: Hard")
		race.free()


# --- The choice


func test_normal_until_someone_chooses() -> void:
	assert_eq(DifficultySettings.get_level(), NORMAL)
	assert_eq(_temp_dir.get_files().size(), 0, "looking saves nothing")


func test_the_choice_goes_around_and_survives_a_relaunch() -> void:
	for expected: Difficulty in [HARD, EASY, NORMAL, HARD] as Array[Difficulty]:
		assert_true(DifficultySettings.choose_next())
		assert_eq(DifficultySettings.get_level(), expected)
		DifficultySettings.load_saved()
		assert_eq(DifficultySettings.get_level(), expected, "after a relaunch")


func test_damaged_files_give_normal_and_change_nothing() -> void:
	for text: String in [
		"", "{", "[]", "null", '{"version": 1}', _file("null"), _file("2"), _file("[]"),
		_file('""'), _file('"Hard"'), _file('"extreme"'), _file('{"id": "hard"}'),
		_file('"hard"', "0"), _file('"hard"', "2"), _file('"hard"', '"1"'),
	]:
		_choose(HARD)
		for file: String in _temp_dir.get_files():
			_temp_dir.remove(file)
		_write(text)
		DifficultySettings.load_saved()
		assert_eq(DifficultySettings.get_level(), NORMAL, text)
		assert_eq(_read(), text, "the file is left alone")
	_write(_file('"hard"'))
	DifficultySettings.load_saved()
	assert_eq(DifficultySettings.get_level(), HARD, "a good file works")


func test_a_choice_that_cannot_be_saved_counts_until_the_game_closes() -> void:
	var newer := _file('"easy"', "2")
	_write(newer)
	DifficultySettings.load_saved()
	assert_false(DifficultySettings.choose_next())
	assert_eq(DifficultySettings.get_level(), HARD)
	assert_eq(_read(), newer)


# --- Helpers


func _choose(level: Difficulty) -> void:
	while DifficultySettings.get_level() != level:
		DifficultySettings.choose_next()


func _file(level: String, version := "1") -> String:
	return '{"level": %s, "version": %s}' % [level, version]


func _write(text: String) -> void:
	FileAccess.open(_get_path(), FileAccess.WRITE).store_string(text)


func _read() -> String:
	return FileAccess.get_file_as_string(_get_path())


func _get_path() -> String:
	return _temp_dir.get_current_dir().path_join("difficulty.json")


func _add_race(random_seed := 0) -> Race:
	var race: Race = RACE_SCENE.instantiate()
	(race.get_node(^"ComputerSkill") as ComputerSkill).random_seed = random_seed
	add_child(race)
	return race


func _make_driver(level: Difficulty, random_seed: int) -> ComputerDriver:
	var driver: ComputerDriver = autofree(ComputerDriver.new())
	var random := RandomNumberGenerator.new()
	random.seed = random_seed
	level.apply_to(driver, random)
	return driver


func _add_track(path: String) -> void:
	await get_tree().physics_frame
	_runs.clear()
	_track = add_child_autofree((load(path) as PackedScene).instantiate())


# On the second place of the grid, like the computer in the race.
func _add_run(driver: Driver, label: String) -> Run:
	var run := Run.new()
	run.label = label
	run.car = CAR_SCENE.instantiate()
	run.car.remove_from_group(&"cars")
	run.car.transform = (_track.get_node(^"Starts/Start2") as Marker2D).transform
	run.car.wall_hit.connect(func(_strength: float) -> void: run.hits += 1)
	if driver is ComputerDriver:
		(driver as ComputerDriver).racing_line = _track.get_node(^"RacingLine")
	run.car.add_child(driver)
	run.car.driver = driver
	_track.add_child(run.car)
	_runs.append(run)
	return run


func _add_pilot(pilot: LapTest.Autopilot, label: String) -> Run:
	pilot.line = (_track.get_node(^"RacingLine") as Path2D).curve
	pilot.brakes_for_hairpin = pilot is CautiousPilot
	return _add_run(pilot, label)


## Lets every car drive its laps, counted by the track's own gates.
func _drive() -> void:
	var gates := _track.get_node(^"Gates").get_children()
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
			var run := by_car[car]
			if run.lap_times.size() < LAPS and run.progress.cross_gate(i) \
					and run.progress.laps > run.lap_times.size():
				run.lap_times.append(time[0] - seconds_ago - run.total)
				run.total = time[0] - seconds_ago)
	for tick: int in roundi(TIME_LIMIT * 60.0):
		time[0] = (tick + 1) / 60.0
		await get_tree().physics_frame
		if _runs.all(func(run: Run) -> bool: return run.lap_times.size() >= LAPS):
			return
