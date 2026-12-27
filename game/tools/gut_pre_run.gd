extends GutHookScript
## GUT pre-run hook. Lets several processes share the test files, so that together they
## take less time. Run by check.sh, which starts each with BORA_TEST_PART=1/4 and so on.
## Without it, this process runs all files.

## The slowest files, the slowest first. They are dealt out before all others, so that every
## process gets a similar share. A wrong order here only costs time.
const SLOWEST: Array[String] = [
	"test_computer_recovery.gd",
	"test_computer_driver.gd",
	"test_oval.gd",
	"test_race_simulation.gd",
	"test_career_simulation.gd",
	"test_standings.gd",
	"test_difficulty.gd",
	"test_race_laps.gd",
	"test_car_walls.gd",
	"test_career_mode.gd",
	"test_garage_cars.gd",
	"test_career_relaunch.gd",
	"test_best_times.gd",
	"test_computer_avoidance.gd",
	"test_car_collisions.gd",
]

## What the other processes run. gut_post_run.gd needs it to tell whether a file is lost.
var others: Array[Object] = []
## Which part this process runs, from 1. Without parts it is 1 too.
var part := 1


func run() -> void:
	var value := OS.get_environment("BORA_TEST_PART")
	if value == "":
		return
	part = value.get_slice("/", 0).to_int()
	var count := value.get_slice("/", 1).to_int()
	if part < 1 or part > count:
		printerr("ERROR: BORA_TEST_PART should look like 1/4, but is ", value)
		abort()
		return
	# GUT lists a class inside of a test file as a script of its own, with the same path.
	var scripts: Array = gut.get_test_collector().scripts
	var paths: Array[String] = []
	for script: Object in scripts:
		if script.path not in paths:
			paths.append(script.path)
	var part_by_path := deal(paths, count)
	var mine: Array[Object] = []
	for script: Object in scripts:
		if part_by_path[script.path] == part:
			mine.append(script)
		else:
			others.append(script)
	scripts.assign(mine)


## Returns the part, from 1 to [param count], that runs each of [param paths]. Every
## process gets the same answer.
static func deal(paths: Array[String], count: int) -> Dictionary[String, int]:
	var order: Array[String] = paths.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool:
		var rank_a := _get_rank(a)
		var rank_b := _get_rank(b)
		return a < b if rank_a == rank_b else rank_a < rank_b)
	var parts: Dictionary[String, int] = {}
	for i: int in order.size():
		# There and back again, 1 2 3 3 2 1, so that the first part does not always get the
		# slowest file of a round.
		var place := i % (2 * count)
		parts[order[i]] = place + 1 if place < count else 2 * count - place
	return parts


static func _get_rank(path: String) -> int:
	var rank := SLOWEST.find(path.get_file())
	return rank if rank >= 0 else SLOWEST.size()
