class_name SaveLocation
## Decides which folder holds the save files. Everything that reads or writes one
## has to ask here, so that tests and tools never touch the saves of the player.

## A folder to use instead, as an absolute path. The project check sets it, and
## tests set it to let several Godot processes share one folder.
const ENVIRONMENT_VARIABLE := "BORA_SAVE_DIR"
const PLAYER_DIR := "user://"

# Godot deletes the folder together with this object, when the program ends.
static var _temp_dir: DirAccess


## Returns the folder for save files. Only the game itself gets the player's.
##
## Tests and tools run as [code]godot -s script.gd[/code]. They get an empty folder
## that is deleted when they end, without having to ask for it.
static func get_dir() -> String:
	var chosen := OS.get_environment(ENVIRONMENT_VARIABLE)
	if chosen != "":
		return chosen
	if not _is_run_by_script():
		return PLAYER_DIR
	if _temp_dir == null:
		_temp_dir = DirAccess.create_temp("bora-saves")
	return _temp_dir.get_current_dir()


# With -s, that script is the main loop. In the game it is Godot's own SceneTree.
static func _is_run_by_script() -> bool:
	var main_loop := Engine.get_main_loop()
	return main_loop == null or main_loop.get_script() != null
