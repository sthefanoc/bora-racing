extends SceneTree
## Opens the main scene and goes through all modes with the keyboard: a race against the
## computer, a time trial and a versus race, each from the start screen. Then it visits the
## garage. Run by check.sh.

# Long enough to get through the three-second countdown and race for a second.
const RACE_FRAMES := 240
# More than everything below takes. A script error ends a function that awaits
# without a word, and the run would go on until check.sh stops it.
const FRAME_LIMIT := 1300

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
	_play()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == FRAME_LIMIT:
		printerr("ERROR: not done after %d frames" % FRAME_LIMIT)
		quit(1)
	return false


func _play() -> void:
	if not current_scene is StartScreen:
		printerr("ERROR: the main scene is not the start screen")
		quit(1)
		return
	# The start screen has the focus on its first button.
	if not await _race([KEY_ENTER], StartScreen.RACE_PATH):
		return
	# Menu in the pause panel, then the button below Race, and the one to the right of that.
	if not await _race([KEY_ESCAPE, KEY_UP, KEY_ENTER, KEY_DOWN, KEY_ENTER],
			StartScreen.TIME_TRIAL_PATH):
		return
	if not await _race([KEY_ESCAPE, KEY_UP, KEY_ENTER, KEY_DOWN, KEY_RIGHT, KEY_ENTER],
			StartScreen.VERSUS_PATH):
		return
	if not await _visit_garage():
		return
	# check.sh requires this line, so stopping early never counts as success.
	print("CHECK OK: ran all three modes for %d frames each" % RACE_FRAMES)
	quit(0)


## Opens the garage and leaves it with Escape. No button leads there yet.
func _visit_garage() -> bool:
	GarageScreen.open(self)
	await _run_frames(5)
	var is_open := current_scene is GarageScreen
	_send_key(KEY_ESCAPE, true)
	await _run_frames(2)
	_send_key(KEY_ESCAPE, false)
	await _run_frames(5)
	if is_open and current_scene is StartScreen:
		return true
	printerr("ERROR: the garage did not open and close")
	quit(1)
	return false


## Presses [param keys] one after the other and lets the race that follows run.
## Returns whether the mode at [param path] was really running at the end, with every
## computer car on its way. Without that, a run that never leaves the start screen would
## look fine.
func _race(keys: Array[Key], path: String) -> bool:
	for key: Key in keys:
		await _run_frames(5)
		_send_key(key, true)
		await _run_frames(2)
		_send_key(key, false)
	await _run_frames(RACE_FRAMES)
	var race := current_scene as Race
	if race != null and race.state == Race.State.RUNNING and race.race_time > 0.9 \
			and race.scene_file_path == path and race.get_cars().all(func(car: Car) -> bool:
				return not car.driver is ComputerDriver or car.speed > 0.0):
		return true
	printerr("ERROR: %s was not running after %d frames" % [path, RACE_FRAMES])
	quit(1)
	return false


# The signal comes before the nodes' own _process(), so the last frame is complete
# only with one more.
func _run_frames(count: int) -> void:
	for i: int in count + 1:
		await process_frame


# Real key events carry both codes: ours are bound by position, Godot's own ui_
# actions by label.
func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
