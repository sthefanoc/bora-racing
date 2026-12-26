extends GutTest
## Drives every car of the garage, with and without the grip kit, on both layouts. The
## lightweight car must be another choice and not simply a better one, and nobody may need
## the kit.
##
## The cars are not in the group [code]cars[/code], so they share the road without touching.

const OVAL := "res://tracks/test_oval.tscn"
const SWITCHBACK := "res://tracks/switchback_track.tscn"
const CAR_SCENE := preload("res://car/car.tscn")
const LapTest := preload("res://tests/test_laps.gd")
const KIT: Upgrade = preload("res://garage/grip_kit.tres")
const LIGHTWEIGHT: CarModel = preload("res://garage/lightweight_car.tres")
const EASY: Difficulty = preload("res://race/difficulty/easy.tres")
const HARD: Difficulty = preload("res://race/difficulty/hard.tres")
const LAPS := 3
## Enough for the slowest car here, in seconds. A stuck one stops the drive.
const TIME_LIMIT := 60.0
## What the kit gains per lap, in seconds. It should be noticeable, but a better driver
## gains more: hard is 0.5 to 1.4 seconds per lap faster than normal.
const LEAST_GAIN := 0.05
const MOST_GAIN := 0.9

var _track: Track
var _time := 0.0
var _runs: Dictionary[String, Run] = {}


## One car and its laps.
class Run:
	var car: Car
	var progress: LapProgress
	var lap_times: Array[float] = []
	var hits := 0

	## Seconds per flying lap. The first one begins from a standstill.
	func get_pace() -> float:
		return (lap_times[1] + lap_times[2]) / 2.0


func after_each() -> void:
	_runs.clear()


func test_computers_drive_every_car_and_no_car_is_the_best_everywhere() -> void:
	for path: String in [OVAL, SWITCHBACK] as Array[String]:
		await _add_track(path)
		for level: Difficulty in DifficultySettings.LEVELS:
			for model: CarModel in Catalog.CARS:
				_add_run("%s %s" % [level.id, model.id], model, [], _make_driver(level))
				_add_run("%s %s kit" % [level.id, model.id], model, [KIT], _make_driver(level))
		await _drive(path)
		for level: Difficulty in DifficultySettings.LEVELS:
			for model: CarModel in Catalog.CARS:
				var label := "%s %s" % [level.id, model.id]
				var gain := _runs[label].get_pace() - _runs[label + " kit"].get_pace()
				assert_between(gain, LEAST_GAIN, MOST_GAIN, "the kit for " + label)

		var hard_gain := _get_lightweight_gain(HARD)
		if path == OVAL:
			assert_between(hard_gain, -0.3, -0.05, "loses on the straights")
		else:
			assert_between(hard_gain, -0.15, 0.15, "about even with more bends")
		assert_gt(_get_lightweight_gain(EASY), 0.2, "helps those who are slow in bends")
		_runs.clear()
		_track.free()


# This autopilot knows nothing about the stats, like somebody who is used to the old car.
func test_a_driver_used_to_the_starter_gets_along_with_every_car() -> void:
	await _add_track(OVAL)
	for model: CarModel in Catalog.CARS:
		for upgrades: Array[Upgrade] in [[] as Array[Upgrade], [KIT] as Array[Upgrade]]:
			for brakes: bool in [true, false] as Array[bool]:
				var pilot := LapTest.Autopilot.new()
				pilot.line = (_track.get_node(^"RacingLine") as Path2D).curve
				pilot.brakes_for_hairpin = brakes
				_add_run("%s%s%s" % [model.id, " kit" if upgrades else "",
						"" if brakes else " flat-out"], model, upgrades, pilot)
	await _drive(OVAL, false)
	for label: String in _runs:
		var is_flat_out := label.ends_with("flat-out")
		assert_eq(_runs[label].hits > 0, is_flat_out, "wall hits of " + label)
		if "kit" in label:
			var without := _runs[label.replace(" kit", "")]
			assert_lt(_runs[label].get_pace(), without.get_pace(), label)
			assert_lte(_runs[label].hits, without.hits, label)
		if "lightweight" in label:
			var starter := _runs[label.replace("lightweight", "starter")]
			assert_gt(_runs[label].get_pace(), starter.get_pace(), "not on this layout: " + label)


func test_the_starter_from_the_catalog_drives_like_the_standard_car() -> void:
	await _add_track(OVAL)
	_add_run("catalog", Catalog.STARTER, [], _make_driver(HARD))
	_add_run("standard", null, [], _make_driver(HARD))
	var most_apart := 0.0
	for tick: int in 600:
		await get_tree().physics_frame
		var apart := _runs["catalog"].car.position.distance_to(_runs["standard"].car.position)
		most_apart = maxf(most_apart, apart)
	assert_eq(most_apart, 0.0)
	assert_gt(_runs["standard"].lap_times.size(), 0, "drove a lap")


## Returns how much faster the lightweight car is per lap at this level, in seconds.
func _get_lightweight_gain(level: Difficulty) -> float:
	return (_runs["%s starter" % level.id].get_pace()
			- _runs["%s lightweight" % level.id].get_pace())


func _make_driver(level: Difficulty) -> ComputerDriver:
	var driver := ComputerDriver.new()
	driver.racing_line = _track.get_node(^"RacingLine")
	driver.gates = _track.get_node(^"Gates")
	driver.random_seed = 69
	driver.cornering = level.cornering
	driver.braking = level.braking
	return driver


func _add_track(path: String) -> void:
	await get_tree().physics_frame
	_track = add_child_autofree((load(path) as PackedScene).instantiate())


## Adds a car as [param model], or as it comes from its scene if that is null.
func _add_run(label: String, model: CarModel, upgrades: Array[Upgrade], driver: Driver) -> void:
	var run := Run.new()
	var car: Car = CAR_SCENE.instantiate()
	car.remove_from_group(&"cars")
	car.transform = (_track.get_node(^"Starts/Start1") as Marker2D).transform
	if model != null:
		model.apply_to(car, upgrades)
	car.add_child(driver)
	car.driver = driver
	run.car = car
	car.wall_hit.connect(func(_strength: float) -> void: run.hits += 1)
	var gates := _track.get_node(^"Gates").get_children()
	run.progress = LapProgress.new(gates.size())
	_track.add_child(car)
	for i: int in gates.size():
		var gate: Gate = gates[i]
		gate.watch(car)
		gate.crossed.connect(func(crossing: Car, seconds_ago: float) -> void:
			if crossing == car and run.progress.cross_gate(i):
				run.lap_times.append(_time - seconds_ago - _sum(run.lap_times)))
	_runs[label] = run
	_time = 0.0


## Lets all cars drive their laps. A car is switched off after its last one, to save time.
func _drive(path: String, expects_no_hits := true) -> void:
	while _time < TIME_LIMIT:
		await get_tree().physics_frame
		_time += get_physics_process_delta_time()
		for run: Run in _runs.values():
			if run.lap_times.size() == LAPS:
				run.car.process_mode = Node.PROCESS_MODE_DISABLED
		if _runs.values().all(func(run: Run) -> bool: return run.lap_times.size() == LAPS):
			break
	for label: String in _runs:
		var run := _runs[label]
		assert_eq(run.lap_times.size(), LAPS, label)
		gut.p("%s, %s: %.2f s per lap, %d wall hits"
				% [path.get_file(), label, run.get_pace(), run.hits])
		if expects_no_hits:
			assert_eq(run.hits, 0, "wall hits of " + label)


func _sum(values: Array[float]) -> float:
	return values.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0)
