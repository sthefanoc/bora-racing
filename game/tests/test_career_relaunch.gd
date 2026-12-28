extends GutTest
## Plays one career from the first race to the cup, with everything bought on the way. The
## game is started again as a program of its own after every critical moment, and mostly
## killed there. In the middle, the save gets damaged. career_tool.gd presses the keys.

const TempFolder := preload("res://tests/temp_folder.gd")

var _temp_dir: DirAccess
var _chosen_dir: String


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())


func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null


func test_a_career_survives_every_critical_moment() -> void:
	_expect("right after the prize", ["lose"], [
		"CAREER: Balance: 0 credits, Open/Locked/Locked, focus on practice_1. ",
		"RACE: practice_1 with starter, grip 700",
		"RESULTS: Computer wins! Prize: 60 credits. Balance: 60. Unlocked: Switchback",
	])
	_expect("between the two presses that buy", ["garage", "ask:grip_kit"], [
		"CAREER: Balance: 60 credits, Finished/Open/Locked, focus on practice_2. ",
		"GARAGE: 60 credits",
		"grip_kit: Press again to buy it. You will have 0 credits left",
	])
	_expect("right after buying", ["garage", "buy:grip_kit"], [
		"CAREER: Balance: 60 credits, Finished/Open/Locked, focus on practice_2. ",
		"GARAGE: 60 credits",
		"grip_kit: Bought! It is ready for your next race",
	])
	_expect("in the middle of a race", ["start"], [
		"CAREER: Balance: 0 credits, Finished/Open/Locked, focus on practice_2. ",
		"RACE: practice_2 with starter, grip 805",
	])
	_expect("after a normal exit", ["win", "lose", "quit"], [
		"CAREER: Balance: 0 credits, Finished/Open/Locked, focus on practice_2. ",
		"RACE: practice_2 with starter, grip 805",
		"RESULTS: Player 1 wins! Prize: 100 credits. Balance: 100. Unlocked: Practice Final",
		"RACE: practice_3 with starter, grip 805",
		"RESULTS: Computer wins! Prize: 60 credits. Balance: 160",
	])

	# The backup is from before the last prize.
	_write("profile.json", "{")
	_expect("right after buying the car", ["lose", "lose", "lose", "garage", "buy:lightweight"], [
		"CAREER: Balance: 100 credits, Finished/Finished/Open, focus on practice_3. "
				+ "Your career file was damaged. The last change may be missing.",
		"RACE: practice_3 with starter, grip 805",
		"RESULTS: Computer wins! Prize: 60 credits. Balance: 160",
		"RACE: practice_3 with starter, grip 805",
		"RESULTS: Computer wins! Prize: 60 credits. Balance: 220",
		"RACE: practice_3 with starter, grip 805",
		"RESULTS: Computer wins! Prize: 60 credits. Balance: 280",
		"GARAGE: 280 credits",
		"lightweight: Bought! It is ready for your next race",
	])

	# Both files are damaged. Looking changes nothing, so whoever repairs them loses nothing.
	var good: Dictionary[String, String] = {}
	for file: String in ["profile.json", "profile.backup.json"]:
		good[file] = FileAccess.get_file_as_string(_path(file))
		_write(file, "{")
	_expect("with a career that cannot be used", [], [
		"CAREER: Balance: 0 credits, , focus on Retry. "
				+ "Your career file is damaged. All other modes still work.",
	])
	for file: String in good:
		assert_eq(FileAccess.get_file_as_string(_path(file)), "{", "left alone")
		_write(file, good[file])

	_expect("right after winning the cup", ["win"], [
		"CAREER: Balance: 40 credits, Finished/Finished/Finished, focus on practice_3. ",
		"RACE: practice_3 with lightweight, grip 805",
		"RESULTS: You won the Practice Cup! Prize: 100 credits. Balance: 140",
	])
	var profile: Profile = autofree(Profile.new())
	assert_eq(profile.load_saved(), Profile.LoadResult.LOADED)
	assert_eq(profile.get_career().to_data(), {
		"credits": 140, "owned_cars": ["starter", "lightweight"], "owned_upgrades": ["grip_kit"],
		"selected_car": "lightweight", "equipped_upgrades": ["grip_kit"],
		"finished_events": ["practice_1", "practice_2", "practice_3"],
		"completed_cups": ["practice_cup"],
	})


## Starts the game, does [param steps] and checks what the screens said. [param moment] is
## when the game ends.
func _expect(moment: String, steps: Array[String], lines: Array[String]) -> void:
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
			"-s", "res://tests/career_tool.gd", "--"] + steps, output, true)
	var said: Array[String] = []
	for line: String in str(output[0]).split("\n"):
		if ": " in line and not line.begins_with("WARNING"):
			said.append(line)
	assert_eq(said, lines, moment)


func _path(file: String) -> String:
	return _temp_dir.get_current_dir().path_join(file)


func _write(file: String, text: String) -> void:
	var access := FileAccess.open(_path(file), FileAccess.WRITE)
	access.store_string(text)
	access.close()
