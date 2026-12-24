extends SceneTree
## Opens the main scene, starts a race with one press of Enter and runs it for a
## fixed number of frames. Run by check.sh.

# The start screen is open for a few frames before the key goes down.
const PRESS_FRAME := 10
const RELEASE_FRAME := 12
# Long enough after that to get through the three-second countdown and race for a
# second.
const FRAMES := RELEASE_FRAME + 240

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
	if _frames == PRESS_FRAME:
		_send_enter(true)
	elif _frames == RELEASE_FRAME:
		_send_enter(false)
	elif _frames == FRAMES + 1:
		_finish()
	return false


func _send_enter(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ENTER
	event.keycode = KEY_ENTER
	event.pressed = pressed
	Input.parse_input_event(event)


func _finish() -> void:
	# Without this, a run that never leaves the start screen would look fine.
	var race := current_scene as Race
	if race == null or race.state != Race.State.RUNNING or race.race_time < 0.9:
		printerr("ERROR: no race was running after %d frames" % FRAMES)
		quit(1)
		return
	# check.sh requires this line, so stopping early never counts as success.
	print("CHECK OK: ran %d frames, with %.1f seconds of racing" % [FRAMES, race.race_time])
	quit(0)
