extends SceneTree
## Runs the main scene for a fixed number of frames. Run by check.sh.

const FRAMES := 120

var _frames := 0


# Godot does not open the main scene by itself when it is started with -s.
func _initialize() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(path) != OK:
		printerr("ERROR: cannot open the main scene: \"%s\"" % path)
		quit(1)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == FRAMES:
		# check.sh requires this line, so stopping early never counts as success.
		print("CHECK OK: ran %d frames" % FRAMES)
		quit(0)
	return false
