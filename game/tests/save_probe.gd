extends Node
## Prints the save folder and writes a file there. test_save_location.gd opens
## save_probe.tscn in a Godot process of its own.

const PROBE_FILE := "probe.txt"


func _ready() -> void:
	var dir := SaveLocation.get_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir.path_join(PROBE_FILE), FileAccess.WRITE).store_string("probe")
	print("SAVE DIR: ", ProjectSettings.globalize_path(dir))
	get_tree().quit()
