extends SceneTree
## Lets simulated players of several strengths race every event with every car and upgrade,
## and play whole careers, as fast as the computer can. Run by simulate.sh career.
##
## The report is Markdown, so it can be pasted into a document. Only its last line, with
## the time it took, differs between two runs with the same options.

const CareerSimulation := preload("res://tools/career_simulation.gd")
const USAGE := """Options, with their defaults:
  --players=all  their names, such as beginner,very-good
  --event=all    ID of an event for the single races, such as practice_1
  --races=10     races of each player in each event with each car, or 0
  --careers=5    careers of each player, for each order of buying, or 0
  --seed=1       of the first race and career. Each one after it adds 1"""

## What [method quit] returns, and simulate.sh with it.
enum Result {
	DONE = 0,
	FAILED = 1,
	## Also after --help, because no race was run.
	WRONG_OPTIONS = 2,
}

# A script error ends a function that awaits without a word. After this many frames
# without a new race, this gives up instead of running forever.
const FRAME_LIMIT := 60000

var _players: Array[CareerSimulation.Strength] = CareerSimulation.get_strengths()
var _events: Array[CareerEvent] = []
var _race_count := 10
var _career_count := 5
var _first_seed := 1
var _idle_frames := 0


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var problem := "" if "--help" in arguments else _read_options(arguments)
	if problem != "" or "--help" in arguments:
		printerr("%s\n%s" % [problem, USAGE])
		quit(Result.WRONG_OPTIONS)
		return
	node_added.connect(func(node: Node) -> void:
		if node is Race:
			_idle_frames = 0)
	_run()


func _process(_delta: float) -> bool:
	_idle_frames += 1
	if _idle_frames == FRAME_LIMIT:
		printerr("ERROR: a race did not end")
		quit(Result.FAILED)
	return false


func _run() -> void:
	# Nothing is in the tree before the first frame, not even the root.
	await process_frame
	var started := Time.get_ticks_msec()
	var simulation := CareerSimulation.new(self)
	if _race_count > 0:
		await _run_events(simulation)
	if _career_count > 0:
		await _run_careers(simulation)
	# simulate.sh requires this line, so stopping early never counts as success.
	print("SIMULATION OVER: took %.0f seconds" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(Result.DONE)


## Prints a table per event, with a row per player and a column per way to equip a car.
func _run_events(simulation: CareerSimulation) -> void:
	print("Wins in %d races, seeds %d to %d, and the average time of a race.\n" % [
			_race_count, _first_seed, _first_seed + _race_count - 1])
	var setups := _get_setups()
	for event: CareerEvent in _events:
		print("%s, %d laps, %s:\n" % [event.title, event.lap_count, event.level.title])
		var titles := setups.map(func(setup: Array) -> String:
			return " + ".join(setup) if setup else "starter")
		print("| Player | %s |" % " | ".join(titles))
		print("| --- |%s" % " --- |".repeat(setups.size()))
		for player: CareerSimulation.Strength in _players:
			var cells: Array[String] = []
			for setup: Array[StringName] in setups:
				var wins := 0
				var seconds := 0.0
				for i: int in _race_count:
					CareerSimulation.begin_career(setup)
					var report := await simulation.race(event, player, _first_seed + i)
					wins += 1 if report.position == 1 else 0
					seconds += report.seconds
				cells.append("%d, %.1f s" % [wins, seconds / _race_count])
			print("| %s | %s |" % [player.name, " | ".join(cells)])
		print("")


## Prints a row per player and order of buying: after how many races and minutes each item
## was bought and the cup was won.
func _run_careers(simulation: CareerSimulation) -> void:
	var items := CareerSimulation.get_shop_items()
	var ids: Array[StringName] = []
	for item: ShopItem in items:
		ids.append(item.id)
	var orders: Array[Array] = [ids, ids.duplicate()]
	orders[1].reverse()
	print(("%d careers each, seeds %d to %d: average number of races until then, and minutes. "
			+ "A career ends when the cup is won and everything is bought, or after %d races.\n")
			% [_career_count, _first_seed, _first_seed + _career_count - 1,
			CareerSimulation.MOST_RACES])
	print("| Player | Buys first | %s | Cup won | Credits left |" % " | ".join(ids))
	print("| --- | --- |%s --- | --- |" % " --- |".repeat(ids.size()))
	for player: CareerSimulation.Strength in _players:
		for order: Array[StringName] in orders:
			var careers: Array[CareerSimulation.CareerReport] = []
			for i: int in _career_count:
				careers.append(await simulation.play(player, order, _first_seed + i))
			var cells: Array[String] = []
			for id: StringName in ids:
				cells.append(describe_moment(careers, func(career: CareerSimulation.CareerReport) -> int:
					return career.bought.get(id, 0)))
			cells.append(describe_moment(careers, func(career: CareerSimulation.CareerReport) -> int:
				return career.cup_won))
			var left := 0
			for career: CareerSimulation.CareerReport in careers:
				left += career.credits_left
			print("| %s | %s | %s | %d |" % [player.name, order[0], " | ".join(cells),
					roundi(float(left) / careers.size())])
	print("")


## Returns how many races and minutes it took on average, and how many of [param careers]
## never got there. [param get_races] returns that number for one, or 0 for never.
static func describe_moment(careers: Array[CareerSimulation.CareerReport],
		get_races: Callable) -> String:
	var races := 0
	var minutes := 0.0
	var count := 0
	for career: CareerSimulation.CareerReport in careers:
		var until: int = get_races.call(career)
		if until > 0:
			count += 1
			races += until
			minutes += career.get_minutes(until)
	if count == 0:
		return "never"
	var text := "%.1f, %.1f min" % [float(races) / count, minutes / count]
	return text if count == careers.size() else "%s (%d of %d)" % [text, count, careers.size()]


## Returns what a career can own: nothing, each item, and so on up to all of them.
func _get_setups() -> Array[Array]:
	var setups: Array[Array] = [[] as Array[StringName]]
	for item: ShopItem in CareerSimulation.get_shop_items():
		for setup: Array[StringName] in setups.duplicate():
			var bigger: Array[StringName] = setup.duplicate()
			bigger.append(item.id)
			setups.append(bigger)
	return setups


## Returns what is wrong with [param arguments], or an empty text.
func _read_options(arguments: PackedStringArray) -> String:
	for cup: CareerCup in CareerEvents.CUPS:
		_events.append_array(cup.events)
	for argument: String in arguments:
		var option := argument.get_slice("=", 0)
		var value := argument.trim_prefix(option + "=")
		match option:
			"--players":
				if value != "all":
					_players = _find_players(value.split(","))
				if _players.is_empty():
					return "Unknown or repeated player in %s" % argument
			"--event":
				if value != "all":
					_events = [CareerEvents.find_event(value)]
				if _events[0] == null:
					return "Unknown event %s" % value
			"--races", "--careers", "--seed":
				var least := 1 if option == "--seed" else 0
				if not value.is_valid_int() or value.to_int() < least:
					return "%s needs a whole number from %d" % [option, least]
				match option:
					"--races":
						_race_count = value.to_int()
					"--careers":
						_career_count = value.to_int()
					"--seed":
						_first_seed = value.to_int()
			_:
				return "Unknown option %s" % argument
	return ""


# Returns nobody at all if one of the names is unknown or comes twice.
func _find_players(names: PackedStringArray) -> Array[CareerSimulation.Strength]:
	var found: Array[CareerSimulation.Strength] = []
	for player: CareerSimulation.Strength in CareerSimulation.get_strengths():
		if player.name.to_lower().replace(" ", "-") in names:
			found.append(player)
	if found.size() < names.size():
		found.clear()
	return found
