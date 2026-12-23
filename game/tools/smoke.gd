extends SceneTree
## Runs the main scene for a fixed number of frames. Run by check.sh.

# Long enough to get through the three-second countdown and race for a second.
const FRAMES := 240

var _frames := 0


# Godot does not open the main scene by itself when it is started with -s. As in
# a normal launch, the scene is in place before autoloads run _ready(). With
# change_scene_to_file() it would arrive later.
func _initialize() -> void:
	# The main scene reads and writes saves like the real game.
	if SaveLocation.get_dir().begins_with(SaveLocation.PLAYER_DIR):
		printerr("ERROR: this would use the player's saves")
		quit(1)
		return
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var scene := load(path) as PackedScene
	var main: Node = scene.instantiate() if scene != null else null
	if main == null:
		printerr("ERROR: cannot open the main scene: \"%s\"" % path)
		quit(1)
		return
	root.add_child(main)
	current_scene = main


# Runs before the nodes' own _process(), so their last frame is complete only
# when the next one starts.
func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == FRAMES + 1:
		# check.sh requires this line, so stopping early never counts as success.
		print("CHECK OK: ran %d frames" % FRAMES)
		quit(0)
	return false
