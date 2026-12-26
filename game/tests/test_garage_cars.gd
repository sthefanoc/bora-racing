extends GutTest
## Drives every car of the garage, with and without the grip kit, on both layouts. Every
## car must be the best choice somewhere and none everywhere, and nobody may need the kit.
##
## The cars are not in the group [code]cars[/code], so they share the road without touching.

const OVAL := "res://tracks/test_oval.tscn"
const SWITCHBACK := "res://tracks/switchback_track.tscn"
const CAR_SCENE := preload("res://car/car.tscn")
const LapTest := preload("res://tests/test_laps.gd")
const KIT: Upgrade = preload("res://garage/grip_kit.tres")
const HARD: Difficulty = preload("res://race/difficulty/hard.tres")
const LAPS := 3
## Enough for the slowest car here, in seconds. A stuck one stops the drive.
const TIME_LIMIT := 60.0
## What the kit gains per lap, in seconds. It should be noticeable, but a better driver
## gains more: hard is 0.5 to 1.4 seconds per lap faster than normal.
const LEAST_GAIN := 0.05
const MOST_GAIN := 0.9
## A car counts as the best choice if it finishes a race alone at least this much earlier
## than every other one, in seconds.
const CLEAR_LEAD := 0.1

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

	## Seconds for the whole race, with the start.
	func get_total() -> float:
		return lap_times[0] + lap_times[1] + lap_times[2]


func after_each() -> void:
	_runs.clear()


func test_computers_drive_every_car_and_each_is_the_best_somewhere() -> void:
	var best: Dictionary[StringName, int] = {}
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

			var fastest := _get_clear_winner(level)
			if fastest != &"":
				best[fastest] = best.get(fastest, 0) + 1
		_runs.clear()
		_track.free()
	gut.p("Clearly the best of %d choices: %s" % [2 * DifficultySettings.LEVELS.size(), best])
	for model: CarModel in Catalog.CARS:
		assert_gt(best.get(model.id, 0), 0, "%s suits some track and driver" % model.id)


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


## Returns the ID of the car that wins clearly at this level, or nothing if it is close.
func _get_clear_winner(level: Difficulty) -> StringName:
	var ids: Array[StringName] = []
	ids.assign(Catalog.CARS.map(func(model: CarModel) -> StringName: return model.id))
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		return _get_total(level, a) < _get_total(level, b))
	return ids[0] if _get_total(level, ids[1]) - _get_total(level, ids[0]) > CLEAR_LEAD else &""


func _get_total(level: Difficulty, id: StringName) -> float:
	return _runs["%s %s" % [level.id, id]].get_total()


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
		gut.p("%s, %s: %.2f s per lap, %.2f s in all, %d wall hits"
				% [path.get_file(), label, run.get_pace(), run.get_total(), run.hits])
		if expects_no_hits:
			assert_eq(run.hits, 0, "wall hits of " + label)


func _sum(values: Array[float]) -> float:
	return values.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0)
