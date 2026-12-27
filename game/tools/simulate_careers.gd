extends SceneTree
## Lets simulated players of several strengths race every event with every car and upgrade,
## and play whole careers, as fast as the computer can. Run by simulate.sh career.
##
## The report is Markdown, so it can be pasted into a document. Only its last line, with
## the time it took, differs between two runs with the same options.
##
## This process only hands out the work and prints the tables. Others, which run this script
## too, do the races and careers, one job after the other. Every job depends on its own seed
## alone, so it does not matter who does it and how many there are.

const CareerSimulation := preload("res://tools/career_simulation.gd")
const USAGE := """Options, with their defaults:
  --players=all    their names, such as beginner,very-good
  --event=all      ID of an event for the single races, such as practice_1
  --races=5        races of each player in each event with each car, or 0
  --careers=2      careers of each player, for each order of buying, or 0
  --seed=1         of the first race and career. Each one after it adds 1
  --processes=...  how many run at the same time. Default: one per processor core
To try out values without changing the files, as often as needed:
  --cornering=LEVEL:VALUE   such as normal:0.75
  --change=EVENT:LEVEL:LAPS such as practice_3:normal:3"""

## What [method quit] returns, and simulate.sh with it.
enum Result {
	DONE = 0,
	FAILED = 1,
	## Also after --help, because no race was run.
	WRONG_OPTIONS = 2,
}

# A script error ends a function that awaits without a word. After this many frames
# without a new race, a worker gives up instead of running forever.
const FRAME_LIMIT := 60000
# Tells a worker its folder. Only this script sets it.
const WORKER_VARIABLE := "BORA_SIMULATION_DIR"
# As long as this file is in that folder, somebody waits for the results. Workers do not
# notice Ctrl-C themselves, but simulate.sh then deletes the folder.
const MARKER := "wanted"

var _players: Array[CareerSimulation.Strength] = CareerSimulation.get_strengths()
var _events: Array[CareerEvent] = []
var _race_count := 5
var _career_count := 2
var _first_seed := 1
var _process_count := OS.get_processor_count()
var _changes: Array[String] = []
var _jobs: Array[Job] = []
# Only in a worker.
var _marker := ""
var _idle_frames := 0


## One race or career.
class Job:
	var player: CareerSimulation.Strength
	var random_seed: int
	## Null for a career.
	var event: CareerEvent
	## What the career owns, or the order in which it buys.
	var items: Array[StringName]
	## Filled in by a worker.
	var result: Dictionary = {}


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var problem := "" if "--help" in arguments else _read_options(arguments)
	if problem != "" or "--help" in arguments:
		printerr("%s\n%s" % [problem, USAGE])
		quit(Result.WRONG_OPTIONS)
		return
	_list_jobs()
	var dir := OS.get_environment(WORKER_VARIABLE)
	if dir != "":
		_marker = dir.path_join(MARKER)
		node_added.connect(func(node: Node) -> void:
			if node is Race:
				_idle_frames = 0)
		_work(dir)
	else:
		_run()


func _process(_delta: float) -> bool:
	_idle_frames += 1
	if _marker == "":
		return false
	if _idle_frames == FRAME_LIMIT:
		printerr("ERROR: a race did not end")
		quit(Result.FAILED)
	return _idle_frames % 10 == 0 and not FileAccess.file_exists(_marker)


## Starts the workers, waits for them and prints what they found.
func _run() -> void:
	var started := Time.get_ticks_msec()
	# Whoever chose the folder for saves deletes it.
	var saves := SaveLocation.get_dir()
	var dir := saves.path_join("simulation-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir.path_join(MARKER), FileAccess.WRITE).close()
	var workers: Array[int] = []
	OS.set_environment(WORKER_VARIABLE, dir)
	for i: int in mini(_process_count, _jobs.size()):
		OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, dir.path_join("saves-%d" % i))
		var arguments: PackedStringArray = ["--headless", "--no-header", "--fixed-fps", "60",
				"--path", ProjectSettings.globalize_path("res://"),
				"-s", (get_script() as Script).resource_path, "--"]
		workers.append(OS.create_process(OS.get_executable_path(),
				arguments + OS.get_cmdline_user_args()))
	OS.unset_environment(WORKER_VARIABLE)
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, saves)
	while workers.any(func(id: int) -> bool: return id > 0 and OS.is_process_running(id)):
		OS.delay_msec(100)
	for i: int in _jobs.size():
		var text := FileAccess.get_file_as_string(_get_result_path(dir, i))
		if text == "":
			printerr("ERROR: job %d of %d did not finish" % [i + 1, _jobs.size()])
			quit(Result.FAILED)
			return
		_jobs[i].result = str_to_var(text)

	if not _changes.is_empty():
		print("Not the values of the game: %s\n" % ", ".join(_changes))
	if _race_count > 0:
		_print_events()
	if _career_count > 0:
		_print_careers()
	# simulate.sh requires this line, so stopping early never counts as success.
	print("SIMULATION OVER: took %.0f seconds" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(Result.DONE)


## Does jobs until none is left. Whoever creates the folder of a job first does it.
func _work(dir: String) -> void:
	# Nothing is in the tree before the first frame, not even the root.
	await process_frame
	var simulation := CareerSimulation.new(self)
	for i: int in _jobs.size():
		if DirAccess.make_dir_absolute(_get_result_path(dir, i).get_base_dir()) != OK:
			continue
		var job := _jobs[i]
		if job.event != null:
			CareerSimulation.begin_career(job.items)
			var race := await simulation.race(job.event, job.player, job.random_seed)
			job.result = {"has_won": race.position == 1, "seconds": race.seconds}
		else:
			var career := await simulation.play(job.player, job.items, job.random_seed)
			job.result = {"credits_left": career.credits_left}
			for id: StringName in career.bought:
				job.result[id] = _get_moment(career, career.bought[id])
			if career.cup_won > 0:
				job.result["cup"] = _get_moment(career, career.cup_won)
		var file := FileAccess.open(_get_result_path(dir, i), FileAccess.WRITE)
		file.store_string(var_to_str(job.result))
		file.close()
	quit(Result.DONE)


## All races and careers, in the same order in every process. Careers take the longest, so
## they come first, and the short races fill the gaps at the end.
func _list_jobs() -> void:
	for player: CareerSimulation.Strength in _players:
		for order: Array[StringName] in _get_orders():
			for i: int in _career_count:
				_add_job(player, order, i)
	for event: CareerEvent in _events:
		for player: CareerSimulation.Strength in _players:
			for setup: Array[StringName] in _get_setups():
				for i: int in _race_count:
					_add_job(player, setup, i, event)


func _add_job(player: CareerSimulation.Strength, items: Array[StringName], number: int,
		event: CareerEvent = null) -> void:
	var job := Job.new()
	job.player = player
	job.items = items
	job.random_seed = _first_seed + number
	job.event = event
	_jobs.append(job)


func _find_results(player: CareerSimulation.Strength, items: Array[StringName],
		event: CareerEvent = null) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for job: Job in _jobs:
		if job.player == player and job.items == items and job.event == event:
			results.append(job.result)
	return results


func _get_result_path(dir: String, job: int) -> String:
	return dir.path_join("job-%d/result.txt" % job)


# How many races and minutes a career took until then.
func _get_moment(career: CareerSimulation.CareerReport, races: int) -> Vector2:
	return Vector2(races, career.get_minutes(races))


## Prints a table per event, with a row per player and a column per way to equip a car.
func _print_events() -> void:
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
				for result: Dictionary in _find_results(player, setup, event):
					wins += 1 if result.has_won else 0
					seconds += result.seconds
				cells.append("%d, %.1f s" % [wins, seconds / _race_count])
			print("| %s | %s |" % [player.name, " | ".join(cells)])
		print("")


## Prints a row per player and order of buying: after how many races and minutes each item
## was bought and the cup was won.
func _print_careers() -> void:
	var ids: Array[StringName] = _get_orders()[0]
	print(("%d careers each, seeds %d to %d: average number of races until then, and minutes. "
			+ "A career ends when the cup is won and everything is bought, or after %d races.\n")
			% [_career_count, _first_seed, _first_seed + _career_count - 1,
			CareerSimulation.MOST_RACES])
	print("| Player | Buys first | %s | Cup won | Credits left |" % " | ".join(ids))
	print("| --- | --- |%s --- | --- |" % " --- |".repeat(ids.size()))
	for player: CareerSimulation.Strength in _players:
		for order: Array[StringName] in _get_orders():
			var careers := _find_results(player, order)
			var cells: Array[String] = []
			for id: StringName in ids:
				cells.append(describe_moment(careers, id))
			cells.append(describe_moment(careers, "cup"))
			var left := 0
			for career: Dictionary in careers:
				left += career.credits_left
			print("| %s | %s | %s | %d |" % [player.name, order[0], " | ".join(cells),
					roundi(float(left) / careers.size())])
	print("")


## Returns how many races and minutes it took on average until [param what], and how many of
## [param careers] got there if not all did.
static func describe_moment(careers: Array[Dictionary], what: StringName) -> String:
	var sum := Vector2.ZERO
	var count := 0
	for career: Dictionary in careers:
		if career.has(what):
			count += 1
			sum += career[what]
	if count == 0:
		return "never"
	var text := "%.1f, %.1f min" % [sum.x / count, sum.y / count]
	return text if count == careers.size() else "%s (%d of %d)" % [text, count, careers.size()]


## Returns the orders in which a career can buy: the cheapest or the most expensive first.
func _get_orders() -> Array[Array]:
	var ids: Array[StringName] = []
	for item: ShopItem in CareerSimulation.get_shop_items():
		ids.append(item.id)
	var orders: Array[Array] = [ids, ids.duplicate()]
	orders[1].reverse()
	return orders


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
			"--cornering", "--change":
				if not _change(option, value.split(":")):
					return "Cannot understand %s" % argument
				_changes.append(value)
			"--races", "--careers", "--seed", "--processes":
				var least := 0 if option in ["--races", "--careers"] else 1
				if not value.is_valid_int() or value.to_int() < least:
					return "%s needs a whole number from %d" % [option, least]
				match option:
					"--races":
						_race_count = value.to_int()
					"--careers":
						_career_count = value.to_int()
					"--seed":
						_first_seed = value.to_int()
					"--processes":
						_process_count = value.to_int()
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


# Changes a level or an event, only in memory. Returns whether it could.
func _change(option: String, parts: PackedStringArray) -> bool:
	var level_id := parts[0] if option == "--cornering" else parts[mini(1, parts.size() - 1)]
	var level: Difficulty = null
	for known: Difficulty in DifficultySettings.LEVELS:
		if String(known.id) == level_id:
			level = known
	if level == null:
		return false
	if option == "--cornering":
		if parts.size() != 2 or not parts[1].is_valid_float():
			return false
		level.cornering = parts[1].to_float()
		return true
	var event := CareerEvents.find_event(parts[0])
	if event == null or parts.size() != 3 or not parts[2].is_valid_int() \
			or parts[2].to_int() < 1:
		return false
	event.level = level
	event.lap_count = parts[2].to_int()
	return true
