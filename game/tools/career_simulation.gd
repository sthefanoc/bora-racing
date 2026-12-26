extends RefCounted
## Plays the career with simulated players: single races, or whole careers that go where
## the menus lead and spend the prizes. simulate_careers.gd uses it for many of them, and
## the tests for a few. The same numbers give the same races, whatever ran before.
##
## The races, the prizes, the garage and the saves are the real ones. So this replaces the
## career in [method SaveLocation.get_dir], which for tests and tools is not the player's.

## A career that takes longer than this counts as stuck.
const MOST_RACES := 25
## A race is stopped once a car this slow, in px/s, would have finished.
const LEAST_PACE := 60.0
## Seconds before each race. The simulation skips them, because nothing happens.
const COUNTDOWN := 3.0

var _tree: SceneTree


## How well somebody drives, in the numbers of [ComputerDriver].
class Strength:
	var name: String
	var cornering: float
	var braking: float

	func _init(with_name: String, with_cornering: float, with_braking: float) -> void:
		name = with_name
		cornering = with_cornering
		braking = with_braking


## Drives like a computer, but counts as a player, for whom the race waits. Unlike a
## computer it takes the bends of every lap a little differently.
class SimulatedPlayer extends Driver:
	## The most that the cornering is higher or lower in a lap.
	const SPREAD := 0.08

	## Does the driving.
	var computer := ComputerDriver.new()
	var _strength: Strength
	var _random := RandomNumberGenerator.new()

	func _init(strength: Strength, random_seed: int) -> void:
		_strength = strength
		_random.seed = random_seed
		computer.random_seed = _random.randi_range(1, 1 << 30)
		computer.braking = strength.braking
		begin_lap()

	func begin_lap() -> void:
		computer.cornering = _strength.cornering + _random.randf_range(-SPREAD, SPREAD)

	func drive(car: Car) -> void:
		computer.drive(car)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			computer.free()


## What came of one race.
class RaceReport:
	var event: CareerEvent
	## From 1, or 0 if the player did not finish.
	var position := 0
	## Until the player finished, without the countdown.
	var seconds := 0.0
	var lap_times: Array[float] = []
	## How many seconds the player was ahead of the computer at the finish, or below 0
	## behind it. INF if the computer had not finished, because the race ends with the player.
	var lead := INF
	var wall_hits := 0


## What came of one career.
class CareerReport:
	var races: Array[RaceReport] = []
	## After how many races each item was bought.
	var bought: Dictionary[StringName, int] = {}
	## After how many races the cup was won, or 0 if it never was.
	var cup_won := 0
	var credits_left := 0

	## Returns how long the first [param count] races took, with their countdowns but
	## without the time in menus.
	func get_minutes(count: int) -> float:
		var seconds := 0.0
		for race: RaceReport in races.slice(0, count):
			seconds += COUNTDOWN + race.seconds
		return seconds / 60.0


func _init(tree: SceneTree) -> void:
	_tree = tree


## Returns the simulated players, from a beginner to somebody as good as the hard computer.
static func get_strengths() -> Array[Strength]:
	return [
		Strength.new("Beginner", 0.5, 0.4),
		Strength.new("Slow", 0.62, 0.5),
		Strength.new("Average", 0.72, 0.6),
		Strength.new("Practiced", 0.82, 0.7),
		Strength.new("Good", 0.92, 0.8),
		Strength.new("Very good", 1.0, 0.9),
	]


## Returns everything that has a price, the cheapest first.
static func get_shop_items() -> Array[ShopItem]:
	var items: Array[ShopItem] = []
	items.append_array(Catalog.CARS)
	items.append_array(Catalog.UPGRADES)
	items = items.filter(func(item: ShopItem) -> bool: return item.price > 0)
	items.sort_custom(func(a: ShopItem, b: ShopItem) -> bool: return a.price < b.price)
	return items


## Begins a career without credits that owns and uses [param items].
static func begin_career(items: Array[StringName] = []) -> void:
	var price := 0
	for item: ShopItem in get_shop_items():
		if item.id in items:
			price += item.price
	Profile.current.change(func(career: Career) -> bool:
		var fresh := Career.new()
		career.credits = price
		career.owned_cars = fresh.owned_cars
		career.selected_car = fresh.selected_car
		career.owned_upgrades.clear()
		career.equipped_upgrades.clear()
		career.finished_events.clear()
		career.completed_cups.clear()
		return true)
	for id: StringName in items:
		Garage.buy(id)


## Drives one race of [param event] with the car of the career, and leaves its results open.
## The prize is paid. Await this.
func race(event: CareerEvent, strength: Strength, random_seed: int) -> RaceReport:
	var random := RandomNumberGenerator.new()
	random.seed = random_seed
	var computer_seed := random.randi_range(1, 1 << 30)
	# Has to be set before the computer gets its level.
	var set_seed := func(node: Node) -> void:
		if node is ComputerSkill:
			(node as ComputerSkill).random_seed = computer_seed
	_tree.node_added.connect(set_seed)
	CareerRace.open(_tree, event)
	await _tree.scene_changed
	_tree.node_added.disconnect(set_seed)

	var report := RaceReport.new()
	report.event = event
	var race: CareerRace = _tree.current_scene
	var car := race.get_cars()[0]
	var player := SimulatedPlayer.new(strength, random.randi_range(1, 1 << 30))
	player.computer.racing_line = race.get_node(^"Track/RacingLine")
	player.computer.gates = race.get_node(^"Track/Gates")
	car.add_child(player)
	car.driver = player
	race.lap_completed.connect(func(lapped: Car, _laps: int, _time: float) -> void:
		if lapped == car:
			player.begin_lap())
	car.wall_hit.connect(func(_strength: float) -> void: report.wall_hits += 1)
	race.results_ready.connect(func(results: Array[CarResult]) -> void:
		for result: CarResult in results:
			if result.car == car:
				report.position = result.position
			else:
				report.lead = result.total_time - race.race_time)
	race.countdown_left = 0.0
	var length := player.computer.racing_line.curve.get_baked_length()
	var limit := event.lap_count * length / LEAST_PACE
	while race.state != Race.State.RESULTS and race.race_time < limit:
		await _tree.physics_frame
	report.seconds = race.race_time
	report.lap_times = race.get_lap_times(car)
	return report


## Plays a new career until the cup is won and all of [param shopping] is bought, in that
## order. Await this.
##
## The player always presses the button that has the focus, and goes to the garage as soon
## as there is enough for the next item.
func play(strength: Strength, shopping: Array[StringName], random_seed: int) -> CareerReport:
	begin_career()
	var report := CareerReport.new()
	var wanted := shopping.duplicate()
	var event := CareerEvents.get_suggested(Profile.current.get_career())
	while report.races.size() < MOST_RACES:
		var result := await race(event, strength, random_seed * 1000 + report.races.size())
		report.races.append(result)
		var career := Profile.current.get_career()
		if report.cup_won == 0 and not career.completed_cups.is_empty():
			report.cup_won = report.races.size()
		var has_shopped := false
		while not wanted.is_empty() and Garage.buy(wanted[0]) == Garage.Result.DONE:
			report.bought[wanted.pop_front()] = report.races.size()
			has_shopped = true
		if report.cup_won > 0 and wanted.is_empty():
			break
		event = CareerEvents.get_suggested(Profile.current.get_career()) if has_shopped \
				else _get_next_event()
	report.credits_left = Profile.current.get_career().credits
	return report


# The event that the button with the focus leads to.
func _get_next_event() -> CareerEvent:
	var race: CareerRace = _tree.current_scene
	match race.get_viewport().gui_get_focus_owner().name:
		&"RaceAgain":
			return race.event
		&"Next":
			return CareerEvents.find_event(race.event.unlocks)
	# Career, whose screen has the focus on the suggested event.
	return CareerEvents.get_suggested(Profile.current.get_career())
