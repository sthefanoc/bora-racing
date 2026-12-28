extends GutTest
## Races through the career with simulated players. Checks that nobody needs the garage to
## win, and that the tool behind the economy report counts what really happens.

const CareerSimulation := preload("res://tools/career_simulation.gd")
const SimulateCareers := preload("res://tools/simulate_careers.gd")
const TempFolder := preload("res://tests/temp_folder.gd")
const SCRIPT_PATH := "res://tools/simulate_careers.gd"
## A player may lose now and then, but not this many races in a row.
const TRIES := 5

var _simulation: CareerSimulation
var _temp_dir: DirAccess
var _chosen_dir: String


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())
	Profile.current.load_saved()
	_simulation = CareerSimulation.new(get_tree())


# These are global, so they would leak into the next test.
func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	Profile.current.load_saved()
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


# The player drives like the hard computer does on average, and no better.
func test_every_event_can_be_won_with_the_starter_and_no_upgrades() -> void:
	var player := _find_player("Very good")
	var hard: Difficulty = preload("res://race/difficulty/hard.tres")
	assert_lte(player.cornering, hard.cornering)
	assert_lte(player.braking, hard.braking)
	for cup: CareerCup in CareerEvents.CUPS:
		for event: CareerEvent in cup.events:
			var positions: Array[int] = []
			while positions.size() < TRIES and 1 not in positions:
				CareerSimulation.begin_career()
				var report := await _simulation.race(event, player, positions.size() + 1)
				positions.append(report.position)
				var car := (get_tree().current_scene as CareerRace).get_cars()[0]
				assert_eq(car.stats.lateral_grip, Catalog.STARTER.stats.lateral_grip)
				assert_eq(car.stats.max_speed, Catalog.STARTER.stats.max_speed)
			gut.p("%s: position %s" % [event.title, positions])
			assert_has(positions, 1, "%s can be won" % event.title)


func test_a_simulated_career_counts_what_was_won_and_bought() -> void:
	var ids: Array[StringName] = [&"grip_kit", &"lightweight"]
	var report := await _simulation.play(_find_player("Very good"), ids, 1)
	var earned := 0
	for race: CareerSimulation.RaceReport in report.races:
		earned += race.event.prizes[race.position - 1]
		assert_eq(race.lap_times.size(), race.event.lap_count)
	assert_eq(report.credits_left, earned - 300)
	assert_eq(report.credits_left, Profile.current.get_career().credits, "saved")
	assert_eq(report.races[0].event.id, &"practice_1")
	assert_eq(report.races[1].event.id, &"practice_2")
	assert_eq(report.bought[&"grip_kit"], 1, "both prizes are enough for it")
	assert_between(report.bought[&"lightweight"], 3, report.races.size())
	assert_between(report.cup_won, 3, report.races.size())
	var seconds := 0.0
	for race: CareerSimulation.RaceReport in report.races:
		seconds += 3.0 + race.seconds
	assert_almost_eq(report.get_minutes(report.races.size()), seconds / 60.0, 0.001)

	CareerSimulation.begin_career(ids)
	var career := Profile.current.get_career()
	assert_eq(career.credits, 0)
	assert_eq(career.selected_car, &"lightweight")
	assert_eq(career.equipped_upgrades, [&"grip_kit"] as Array[StringName])
	assert_eq(career.finished_events.size() + career.completed_cups.size(), 0, "a new one")


func test_the_same_seed_repeats_a_race_and_another_changes_it() -> void:
	var event := CareerEvents.find_event(&"practice_1")
	var laps: Array[Array] = []
	for random_seed: int in [1, 2, 1] as Array[int]:
		CareerSimulation.begin_career()
		laps.append((await _simulation.race(event, _find_player("Average"), random_seed)).lap_times)
	assert_eq(laps[2], laps[0])
	assert_ne(laps[1], laps[0])


func test_describes_when_something_happened() -> void:
	var careers: Array[Dictionary] = [
		{"cup": Vector2(1, 1)}, {"cup": Vector2(3, 3)}, {"grip_kit": Vector2(7, 7)}]
	assert_eq(SimulateCareers.describe_moment(careers.slice(0, 2), "cup"), "2.0, 2.0 min")
	assert_eq(SimulateCareers.describe_moment(careers, "cup"), "2.0, 2.0 min (2 of 3)")
	assert_eq(SimulateCareers.describe_moment(careers.slice(2), "cup"), "never")


# The number of processes changes only how long it takes.
func test_the_command_prints_the_same_report_with_any_number_of_processes() -> void:
	var reports: Array[String] = []
	for processes: int in [1, 3] as Array[int]:
		var output: Array = []
		assert_eq(_run_command(["--players=average", "--races=1", "--careers=0",
				"--event=practice_1", "--processes=%d" % processes,
				"--change=practice_1:normal:2", "--cornering=normal:0.7"], output),
				SimulateCareers.Result.DONE)
		reports.append(str(output[0]).get_slice("SIMULATION OVER: ", 0))
		assert_string_contains(str(output[0]), "SIMULATION OVER: ")
	assert_eq(reports[1], reports[0])
	var row := RegEx.create_from_string("\\| Average (\\| [01], \\d\\d\\.\\d s ){4}\\|")
	assert_eq(row.search_all(reports[0]).size(), 1, reports[0])
	assert_string_contains(reports[0],
			"| Player | starter | grip_kit | lightweight | grip_kit + lightweight |")
	assert_string_contains(reports[0], "First Laps, 2 laps, Normal:")
	assert_string_contains(reports[0],
			"Not the values of the game: practice_1:normal:2, normal:0.7")


func test_the_command_refuses_wrong_options() -> void:
	var problems: Dictionary[String, String] = {
		"--players=good,nobody": "Unknown or repeated player in --players=good,nobody",
		"--event=moon": "Unknown event moon",
		"--races=-1": "--races needs a whole number from 0",
		"--seed=0": "--seed needs a whole number from 1",
		"--processes=0": "--processes needs a whole number from 1",
		"--cornering=normal": "Cannot understand --cornering=normal",
		"--change=practice_1:normal": "Cannot understand --change=practice_1:normal",
		"--change=practice_3:normal:3x": "Cannot understand --change=practice_3:normal:3x",
		"--lapse=2": "Unknown option --lapse=2",
	}
	for option: String in problems:
		var output: Array = []
		assert_eq(_run_command([option], output), SimulateCareers.Result.WRONG_OPTIONS, option)
		assert_string_contains(str(output[0]), problems[option])


func _find_player(name: String) -> CareerSimulation.Strength:
	for player: CareerSimulation.Strength in CareerSimulation.get_strengths():
		if player.name == name:
			return player
	return null


# As simulate.sh does it, but without an import, which would disturb this very process.
func _run_command(options: Array, output: Array) -> int:
	return OS.execute(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
			"-s", SCRIPT_PATH, "--"] + options, output, true)
