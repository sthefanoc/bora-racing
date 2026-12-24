extends PanelContainer
## The panel of every menu with buttons. While it is open, holding down a key or the
## stick of a controller counts as one press.
##
## The arrow keys and the stick also drive, and both move the focus. Without this, one
## that is still held from the race would keep moving it.

## How far to push the stick to move the focus by one button, from 0 to 1.
const PUSH := 0.6
## How far it has to come back before the next push counts. The gap keeps a stick held
## near the limit from pushing again and again.
const LET_GO := 0.3
## Godot numbers controllers from 0 to 15.
const MAX_CONTROLLERS := 16

# The controllers whose stick is still pushed.
var _pushed: Dictionary[int, bool] = {}


# Whenever the panel may have missed what the sticks did.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_READY, NOTIFICATION_VISIBILITY_CHANGED, NOTIFICATION_UNPAUSED]:
		_pushed.clear()
		for device: int in MAX_CONTROLLERS:
			if absf(Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)) > LET_GO:
				_pushed[device] = true


# Runs before the buttons get the event. Only repeats and sticks stop here, so every
# new press works at once.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var motion := event as InputEventJoypadMotion
	if motion != null:
		if motion.axis == JOY_AXIS_LEFT_Y:
			_follow_stick(motion.device, motion.axis_value)
		get_viewport().set_input_as_handled()
	elif event.is_echo():
		get_viewport().set_input_as_handled()


func _follow_stick(device: int, value: float) -> void:
	if absf(value) <= LET_GO:
		_pushed.erase(device)
	elif absf(value) >= PUSH and not _pushed.has(device):
		_pushed[device] = true
		# Goes the same way as a key press, so the guard of the results can stop it.
		var step := InputEventAction.new()
		step.action = &"ui_down" if value > 0.0 else &"ui_up"
		step.pressed = true
		get_viewport().push_input(step)
