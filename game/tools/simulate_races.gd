extends SceneTree
## Lets computer cars race on one layout or on all, as fast as the computer can, and
## prints how it went. Run by simulate.sh, which also explains the options.
##
## The report is Markdown, so it can be pasted into a document. Only its last line, with
## the time it took, differs between two runs with the same options.

const RaceSimulation := preload("res://tools/race_simulation.gd")
const USAGE := """Options, with their defaults:
  --layout=all               name of a track scene, without its folder and .tscn
  --levels=easy,normal,hard  levels of the cars, in every combination
  --cars=2                   cars in each race
  --races=10                 races on each layout
  --seed=1                   of the first race. Each race after it adds 1"""

## What [method quit] returns, and simulate.sh with it.
enum Result {
	## All cars finished and none was put back on the road.
	CLEAN = 0,
	## A car did not finish, or the simulation itself broke.
	FAILED = 1,
	## Also after --help, because no race was run.
	WRONG_OPTIONS = 2,
	## All cars finished, but only because some were put back on the road.
	NEEDED_HELP = 3,
}

# A script error ends a function that awaits without a word. After this many frames
# without a new race, this gives up instead of running forever. It is far more than the
# longest race takes.
const FRAME_LIMIT := 60000

var _layouts: Dictionary[String, PackedScene] = {}
var _simulation := RaceSimulation.new()
var _race_count := 10
var _first_seed := 1
var _idle_frames := 0


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if "--help" in arguments:
		print(USAGE)
		quit(Result.WRONG_OPTIONS)
		return
	var problem := _read_options(arguments)
	if problem != "":
		printerr("%s\n%s" % [problem, USAGE])
		quit(Result.WRONG_OPTIONS)
		return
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
	var levels := _simulation.levels.map(func(level: Difficulty) -> String: return level.title)
	print("Races: %d per layout, seeds %d to %d. Cars: %d. Levels: %s. Laps: %d.\n" % [
		_race_count, _first_seed, _first_seed + _race_count - 1, _simulation.car_count,
		", ".join(levels), Race.LAP_COUNT,
	])
	print("| Layout | Level | Finished | Best lap | Average lap | Slowest lap "
			+ "| Wall hits | Reversed | Put back | Explosions |")
	print("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	var summaries: Array[String] = []
	var troubles: Array[String] = []
	var all_outcomes: Array[RaceSimulation.Outcome] = []
	for layout: String in _layouts:
		_simulation.layout = _layouts[layout]
		var outcomes: Array[RaceSimulation.Outcome] = []
		for i: int in _race_count:
			_idle_frames = 0
			_simulation.random_seed = _first_seed + i
			outcomes.append(await _simulation.run(root))
		all_outcomes.append_array(outcomes)
		_print_rows(layout, outcomes)
		var unfinished := 0
		var helped := 0
		var car_hits := 0
		var late_car_hits := 0
		var late_wall_hits := 0
		for outcome: RaceSimulation.Outcome in outcomes:
			unfinished += 0 if outcome.have_all_finished() else 1
			helped += 1 if outcome.needed_help() else 0
			car_hits += outcome.car_hits
			late_car_hits += outcome.car_hits_after_finish
			for entry: RaceSimulation.Entry in outcome.entries:
				late_wall_hits += entry.wall_hits_after_finish
			for trouble: String in outcome.troubles:
				troubles.append("- %s, %s" % [layout, trouble])
		summaries.append(("- %s: %d of %d races finished by all cars, %d needed help, "
				+ "%d hits between cars. Not counted, because a car had already finished: "
				+ "%d wall hits, %d hits between cars") % [
			layout, _race_count - unfinished, _race_count, helped, car_hits,
			late_wall_hits, late_car_hits,
		])
	print("\n%s" % "\n".join(summaries))
	if not troubles.is_empty():
		print("\nCars that were stuck or did not finish:\n\n%s" % "\n".join(troubles))
	# simulate.sh requires this line, so stopping early never counts as success.
	print("\nSIMULATION OVER: took %.0f seconds" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(judge(all_outcomes))


static func judge(outcomes: Array[RaceSimulation.Outcome]) -> Result:
	var result := Result.CLEAN
	for outcome: RaceSimulation.Outcome in outcomes:
		if not outcome.have_all_finished():
			return Result.FAILED
		if outcome.needed_help():
			result = Result.NEEDED_HELP
	return result


## Prints one row per level. The first lap of a race begins from a standstill, so it does
## not count for the lap times.
func _print_rows(layout: String, outcomes: Array[RaceSimulation.Outcome]) -> void:
	for level: Difficulty in _simulation.levels:
		var cars := 0
		var finished := 0
		var wall_hits := 0
		var reversed := 0
		var put_back := 0
		var explosions := 0
		var laps: Array[float] = []
		for outcome: RaceSimulation.Outcome in outcomes:
			for entry: RaceSimulation.Entry in outcome.entries:
				if entry.level != level:
					continue
				cars += 1
				finished += 1 if entry.has_finished else 0
				wall_hits += entry.wall_hits
				reversed += entry.reversed
				put_back += entry.put_back
				explosions += entry.explosions
				laps.append_array(entry.lap_times.slice(1))
		if cars == 0:
			continue
		print("| %s | %s | %d of %d | %s | %d | %d | %d | %d |" % [layout, level.title, finished,
				cars, " | ".join(describe_laps(laps)), wall_hits, reversed, put_back,
				explosions])


## Returns the best, the average and the slowest of [param laps].
static func describe_laps(laps: Array[float]) -> Array[String]:
	if laps.is_empty():
		return ["–", "–", "–"]
	var sum := 0.0
	for lap: float in laps:
		sum += lap
	return ["%.2f s" % laps.min(), "%.2f s" % (sum / laps.size()), "%.2f s" % laps.max()]


## Returns what is wrong with [param arguments], or an empty text.
func _read_options(arguments: PackedStringArray) -> String:
	var wanted := "all"
	for argument: String in arguments:
		var option := argument.get_slice("=", 0)
		var value := argument.trim_prefix(option + "=")
		match option:
			"--layout":
				wanted = value
			"--levels":
				var levels := _find_levels(value.split(","))
				if levels.is_empty():
					return "Unknown or repeated level in %s" % argument
				_simulation.levels = levels
			"--cars", "--races", "--seed":
				if not value.is_valid_int() or value.to_int() < 1:
					return "%s needs a whole number from 1" % option
				match option:
					"--cars":
						_simulation.car_count = value.to_int()
					"--races":
						_race_count = value.to_int()
					"--seed":
						_first_seed = value.to_int()
			_:
				return "Unknown option %s" % argument
	var paths := _find_layouts()
	var clash := RaceSimulation.find_name_clash(paths)
	if clash != "":
		return clash
	for path: String in paths:
		_layouts[RaceSimulation.get_layout_name(path)] = load(path)
	if wanted != "all":
		if not _layouts.has(wanted):
			return "Unknown layout %s. There are: %s" % [wanted, ", ".join(_layouts.keys())]
		_layouts = {wanted: _layouts[wanted]}
	return ""


# Tests replace this.
func _find_layouts() -> Array[String]:
	return RaceSimulation.find_layouts()


# Returns no level at all if one of the IDs is unknown or comes twice.
func _find_levels(ids: PackedStringArray) -> Array[Difficulty]:
	var levels: Array[Difficulty] = []
	for id: String in ids:
		for level: Difficulty in DifficultySettings.LEVELS:
			if String(level.id) == id and level not in levels:
				levels.append(level)
	if levels.size() < ids.size():
		levels.clear()
	return levels
