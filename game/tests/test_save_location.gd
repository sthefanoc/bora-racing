extends GutTest
## Checks that tests and tools cannot reach the player's saves, and that the game
## does.

const ProjectFiles := preload("res://tools/project_files.gd")
const TempFolder := preload("res://tests/temp_folder.gd")
const PROBE_FILE := "probe.txt"
const VARIABLE := SaveLocation.ENVIRONMENT_VARIABLE
## Where Godot puts the player's folder depends on these: the first on macOS, both on Linux.
const HOME_VARIABLES: Array[String] = ["HOME", "XDG_DATA_HOME", "APPDATA"]

var _temp_dir: DirAccess
var _environment: Dictionary[String, String] = {}


func before_each() -> void:
	_temp_dir = TempFolder.create()
	for variable: String in HOME_VARIABLES + [VARIABLE] as Array[String]:
		if OS.has_environment(variable):
			_environment[variable] = OS.get_environment(variable)


func after_each() -> void:
	for variable: String in HOME_VARIABLES + [VARIABLE] as Array[String]:
		OS.unset_environment(variable)
	for variable: String in _environment:
		OS.set_environment(variable, _environment[variable])
	_environment.clear()
	_temp_dir = null


func test_this_test_run_has_its_own_folder() -> void:
	_assert_not_the_players(SaveLocation.get_dir())


# Even if a test is run by hand, without check.sh.
func test_a_test_run_cannot_forget_to_ask_for_its_own_folder() -> void:
	OS.unset_environment(VARIABLE)
	var dir := SaveLocation.get_dir()
	_assert_not_the_players(dir)
	assert_true(DirAccess.dir_exists_absolute(dir), "exists: %s" % dir)
	assert_eq(SaveLocation.get_dir(), dir, "stays the same")


# In processes of their own, with a home folder that is not the player's either.
func test_only_the_game_itself_uses_the_players_folder() -> void:
	OS.unset_environment(VARIABLE)
	var home := _temp_dir.get_current_dir()
	for variable: String in HOME_VARIABLES:
		OS.set_environment(variable, home)

	var tool_dir := _run_probe(["-s", "res://tests/save_probe_tool.gd"])
	assert_false(tool_dir.begins_with(home), "tool: %s" % tool_dir)
	assert_false(DirAccess.dir_exists_absolute(tool_dir), "deleted: %s" % tool_dir)

	var game_dir := _run_probe(["--scene", "res://tests/save_probe.tscn"])
	assert_true(game_dir.begins_with(home), "game: %s" % game_dir)
	assert_true(FileAccess.file_exists(game_dir.path_join(PROBE_FILE)), "written")

	var chosen := home.path_join("chosen")
	OS.set_environment(VARIABLE, chosen)
	assert_eq(_run_probe(["--scene", "res://tests/save_probe.tscn"]), chosen)


# A script that names the folder itself would get around all of this.
func test_only_the_save_location_names_the_players_folder() -> void:
	for path: String in ProjectFiles.find("res://", ["gd", "tscn", "tres"]):
		if path != "res://save/save_location.gd":
			var text := FileAccess.get_file_as_string(path)
			# Split, so that this file does not contain them.
			for name: String in ["user:/" + "/", "get_user_data" + "_dir()"]:
				assert_false(text.contains(name), "%s has to ask SaveLocation" % path)


# Two processes of the check could get the same folder, see there.
func test_only_the_helper_creates_temporary_folders() -> void:
	for path: String in ProjectFiles.find("res://tests", ["gd"]):
		if path != "res://tests/temp_folder.gd":
			# Split, so that this file does not contain it.
			assert_false(FileAccess.get_file_as_string(path).contains("create_" + "temp("),
					"%s has to use temp_folder.gd" % path)
	var name := TempFolder.create().get_current_dir().get_file()
	assert_string_contains(name, "-%d-" % OS.get_process_id())


func _assert_not_the_players(dir: String) -> void:
	assert_ne(dir, "")
	assert_false(dir.begins_with("user:"), dir)
	assert_false(dir.simplify_path().begins_with(ProjectSettings.globalize_path(SaveLocation.PLAYER_DIR)), dir)


## Runs the probe in another Godot process and returns the save folder it printed.
func _run_probe(arguments: Array[String]) -> String:
	var output: Array = []
	var project := ProjectSettings.globalize_path("res://")
	var exit_code := OS.execute(OS.get_executable_path(),
			["--headless", "--path", project] + arguments, output, true)
	assert_eq(exit_code, 0)
	for line: String in (output[0] as String).split("\n"):
		if line.begins_with("SAVE DIR: "):
			return line.trim_prefix("SAVE DIR: ").strip_edges()
	fail_test("no save folder in the output: %s" % output[0])
	return ""
