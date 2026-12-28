extends RefCounted
## Runs one race between computer cars on any layout and writes down what happened.
## simulate_races.gd uses it for many races, and the tests for a few.
##
## The same settings give the same race, whatever ran before. It uses the real race
## scene, without the parts that only show something.

const RACE_SCENE := preload("res://race/race.tscn")
const CAR_SCENE := preload("res://car/car.tscn")
const ProjectFiles := preload("res://tools/project_files.gd")
## Every scene in these folders with a [Track] at its root is a layout.
const LAYOUT_DIRS: Array[String] = ["res://tracks", "res://tests"]
## Without these the race is the same, only faster.
const SCREENS: Array[NodePath] = [^"DebugOverlay", ^"HUD", ^"ResultsScreen", ^"PausePanel"]
## The race is stopped once a car this slow, in px/s, would have finished. Every level is
## at least twice as fast.
const LEAST_PACE := 90.0
## Cars that do not fit on the start markers of the track start in more rows behind them,
## this far apart, in px.
const ROW_DISTANCE := 50.0

## The layout, a scene with a [Track].
var layout: PackedScene
## The number of cars, at least 1.
var car_count := 2
## The first two cars go through every pair of these, also equal ones and in both orders,
## from one seed to the next. Each row behind them has the next levels.
var levels: Array[Difficulty] = DifficultySettings.LEVELS
var random_seed := 1
## Makes the driver of each car. Tests replace it to see that a bad one is noticed.
var make_driver := func() -> WatchedDriver: return WatchedDriver.new()


## The computer driver of the game, which also tells when it was stuck.
class WatchedDriver extends ComputerDriver:
	## The car got nowhere and now reverses.
	signal reversed
	## Reversing did not help, so the car was put back on the road. It had been stuck at
	## [param place], in global coordinates.
	signal put_back(place: Vector2)

	func _get_unstuck(car: Car) -> void:
		var before := _reverse_left
		super(car)
		# Reversing ends a little below 0, and being put back sets it to 0.
		if _reverse_left > maxf(before, 0.0):
			reversed.emit()

	func _put_back(car: Car) -> bool:
		var place := car.global_position
		var is_back := super(car)
		if is_back:
			put_back.emit(place)
		return is_back


## What one car did.
class Entry:
	var name: String
	var level: Difficulty
	var has_finished := false
	## Seconds for each completed lap.
	var lap_times: Array[float] = []
	## Only until it finished. After that the car rolls to a stop without steering.
	var wall_hits := 0
	var wall_hits_after_finish := 0
	var reversed := 0
	var put_back := 0
	## How often the car lost all of its health.
	var explosions := 0


## What happened in one race.
class Outcome:
	var random_seed: int
	var entries: Array[Entry] = []
	## How often two cars touched while both were still racing.
	var car_hits := 0
	## The same, but one of them had already finished and rolled to a stop.
	var car_hits_after_finish := 0
	## One line for each time a car was put back, and for each car that did not finish.
	var troubles: Array[String] = []

	func have_all_finished() -> bool:
		return entries.all(func(entry: Entry) -> bool: return entry.has_finished)

	func needed_help() -> bool:
		return entries.any(func(entry: Entry) -> bool: return entry.put_back > 0)


## Counts how often cars touch. It runs after they have moved and, because it comes before
## them in the tree, before their bumpers push them apart again.
class ContactCounter extends Node:
	## A shorter time apart is still the same hit, in seconds.
	const CLEAR_TIME := 0.2

	var cars: Array[Car] = []
	## The cars that no longer race. Their hits are counted apart.
	var finished: Array[Car] = []
	var count := 0
	var count_after_finish := 0

	var _time := 0.0
	# When each pair touched last.
	var _last_touch: Dictionary[Vector2i, float] = {}

	func _init() -> void:
		process_physics_priority = 1

	func _physics_process(delta: float) -> void:
		_time += delta
		for i: int in cars.size():
			for j: int in range(i + 1, cars.size()):
				# One that has exploded is not there.
				if not (cars[i].can_process() and cars[j].can_process()):
					continue
				if CarContact.find(cars[i], cars[j]) == null:
					continue
				var pair := Vector2i(i, j)
				if _time - _last_touch.get(pair, -INF) > CLEAR_TIME:
					if cars[i] in finished or cars[j] in finished:
						count_after_finish += 1
					else:
						count += 1
				_last_touch[pair] = _time


## Returns the path of every layout, so new ones join by themselves.
static func find_layouts() -> Array[String]:
	var layouts: Array[String] = []
	for dir: String in LAYOUT_DIRS:
		for path: String in ProjectFiles.find(dir, ["tscn"]):
			var root_node := (load(path) as PackedScene).instantiate()
			if root_node is Track:
				layouts.append(path)
			root_node.free()
	return layouts


## Returns the file name of a layout, without its ending. Reports call it that.
static func get_layout_name(path: String) -> String:
	return path.get_file().get_basename()


## Returns which two of [param paths] have the same name, or an empty text.
static func find_name_clash(paths: Array[String]) -> String:
	var seen: Dictionary[String, String] = {}
	for path: String in paths:
		var name := get_layout_name(path)
		if seen.has(name):
			return "Two layouts have the same name: %s and %s" % [seen[name], path]
		seen[name] = path
	return ""


## Runs the race below [param parent] and returns when it is over. Await this.
func run(parent: Node) -> Outcome:
	var tree := parent.get_tree()
	var outcome := Outcome.new()
	outcome.random_seed = random_seed
	var race := _make_race()
	var line: Path2D = race.get_node(^"Track/RacingLine")
	var counter := ContactCounter.new()
	race.add_child(counter)
	race.move_child(counter, 0)
	var random := RandomNumberGenerator.new()
	random.seed = random_seed
	var cars: Array[Car] = []
	for i: int in car_count:
		var entry := Entry.new()
		entry.name = "Car%d" % (i + 1)
		entry.level = _get_level(i)
		outcome.entries.append(entry)
		cars.append(_add_car(race, entry, random, outcome))
	counter.cars = cars
	race.lap_completed.connect(func(car: Car, laps: int, _time: float) -> void:
		if laps == Race.LAP_COUNT:
			counter.finished.append(car))

	# Always between two ticks, so that every race begins the same way.
	await tree.physics_frame
	parent.add_child(race)
	var seconds := Race.LAP_COUNT * line.curve.get_baked_length() / LEAST_PACE
	while race.state != Race.State.RESULTS and race.race_time < seconds:
		await tree.physics_frame

	outcome.car_hits = counter.count
	outcome.car_hits_after_finish = counter.count_after_finish
	for i: int in car_count:
		var entry := outcome.entries[i]
		entry.lap_times = race.get_lap_times(cars[i])
		entry.has_finished = race.get_laps(cars[i]) >= Race.LAP_COUNT
		if not entry.has_finished:
			outcome.troubles.append(_describe(
					race, cars[i], entry, cars[i].global_position, "did not finish, stopped"))
	parent.remove_child(race)
	race.free()
	return outcome


func _get_level(car: int) -> Difficulty:
	var turn := random_seed if car % 2 == 0 else random_seed / levels.size()
	return levels[posmod(turn + car / 2, levels.size())]


func _make_race() -> Race:
	var race: Race = RACE_SCENE.instantiate()
	race.countdown_seconds = 0.0
	for screen: NodePath in SCREENS:
		race.get_node(screen).free()
	for car: Node in race.get_node(^"Cars").get_children():
		car.free()
	var old := race.get_node(^"Track")
	var index := old.get_index()
	old.free()
	var track: Track = layout.instantiate()
	track.name = &"Track"
	# A race with a single car counts as a time trial, which saves its best time.
	track.id = &"simulation"
	race.add_child(track)
	race.move_child(track, index)
	(race.get_node(^"Standings") as Standings).track = track
	_add_start_markers(track)
	return race


## Adds rows behind the last ones until every car has a place.
func _add_start_markers(track: Track) -> void:
	var starts := track.get_node(^"Starts")
	var line: Path2D = track.get_node(^"RacingLine")
	var curve := line.curve
	var places := starts.get_child_count()
	for i: int in range(places, car_count):
		var front: Marker2D = starts.get_child(i % places)
		var offset := curve.get_closest_offset(line.transform.affine_inverse() * front.position)
		var beside := (line.transform * curve.sample_baked_with_rotation(offset)
				).affine_inverse() * front.transform
		offset = fposmod(offset - (i / places) * ROW_DISTANCE, curve.get_baked_length())
		var marker := Marker2D.new()
		marker.transform = line.transform * curve.sample_baked_with_rotation(offset) * beside
		starts.add_child(marker)


func _add_car(race: Race, entry: Entry, random: RandomNumberGenerator, outcome: Outcome) -> Car:
	var car: Car = CAR_SCENE.instantiate()
	car.name = entry.name
	var driver: WatchedDriver = make_driver.call()
	driver.racing_line = race.get_node(^"Track/RacingLine")
	driver.gates = race.get_node(^"Track/Gates")
	# 0 would mean another seed every time.
	driver.random_seed = random.randi_range(1, 1 << 30)
	entry.level.apply_to(driver, random)
	CarHealth.of(car).factor = entry.level.health_factor
	car.add_child(driver)
	car.driver = driver
	race.get_node(^"Cars").add_child(car)

	car.wall_hit.connect(func(_strength: float) -> void:
		if race.get_laps(car) < Race.LAP_COUNT:
			entry.wall_hits += 1
		else:
			entry.wall_hits_after_finish += 1)
	CarHealth.of(car).exploded.connect(func() -> void: entry.explosions += 1)
	driver.reversed.connect(func() -> void: entry.reversed += 1)
	driver.put_back.connect(func(place: Vector2) -> void:
		entry.put_back += 1
		outcome.troubles.append(_describe(race, car, entry, place, "was put back")))
	return car


## Says where and when something happened to a car, to look into it.
func _describe(race: Race, car: Car, entry: Entry, place: Vector2, what: String) -> String:
	var nearest := INF
	for other: Car in race.get_cars():
		if other != car:
			nearest = minf(nearest, other.global_position.distance_to(place))
	var text := "seed %d: %s (%s) %s at %.1f s in lap %d at %s" % [
		random_seed, entry.name, entry.level.id, what, race.race_time,
		race.get_laps(car) + 1, place.round(),
	]
	return text if is_inf(nearest) else text + ", nearest car %.0f px away" % nearest
