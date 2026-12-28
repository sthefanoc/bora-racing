class_name Controllers extends Node
## Gives each controller to a player: the first to connect is player 1's, the second
## is player 2's. If there is only one, the players choose who gets it in versus. The
## keyboard keeps working for both.
##
## It sets the device number of the controller events in the player's Input Map
## actions, so [HumanDriver] needs to know nothing about controllers. It is an autoload,
## because the players keep their controllers when the scene changes. Reach it through
## [member current]: tools started with [code]-s[/code] cannot compile a script that
## uses the name of an autoload.
##
## It also loads the saved keys when the game starts.

## Emitted after [param player], counted from 1, got or lost a controller.
signal changed(player: int)

const PLAYER_COUNT := 2
## Stands for "no controller". Godot numbers controllers from 0 to 15.
const NONE := 100
const DRIVING_ACTIONS: Array[String] = ["accelerate", "brake", "left", "right", "boost"]

## The only instance.
static var current: Controllers

## Tells whether a device is a gamepad. Other devices that the system reports as
## joysticks would take a player's place. Tests replace this, because Godot only knows
## real gamepads.
var is_gamepad: Callable = Input.is_joy_known

# In the order in which they connected.
var _connected: Array[int] = []
# The device number of each player's controller, player 1 first.
var _devices: Array[int] = [NONE, NONE]
# Whether each player last used the controller rather than their keys.
var _is_in_use: Array[bool] = [false, false]
# How many players drive in the mode that is open.
var _driving_players := PLAYER_COUNT


func _init() -> void:
	current = self


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	ControlSettings.load_saved()
	for player: int in range(1, PLAYER_COUNT + 1):
		_bind_events(player, NONE)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	for device: int in Input.get_connected_joypads():
		_on_joy_connection_changed(device, true)


func _input(event: InputEvent) -> void:
	for player: int in range(1, PLAYER_COUNT + 1):
		# Any button counts, so whoever starts a race with A is on the controller.
		if event is InputEventJoypadButton and event.is_pressed() \
				and event.device == _devices[player - 1]:
			_is_in_use[player - 1] = true
		for action: StringName in _get_actions(player):
			if event.is_action_pressed(action):
				_is_in_use[player - 1] = not event is InputEventKey


## Shares out the controllers for a mode with [param driving_players] players. A single
## one goes to whoever should have it. Otherwise this closes gaps, and players who have
## one keep their order. Not for use during a race.
func deal(driving_players := PLAYER_COUNT) -> void:
	_driving_players = driving_players
	var order := _devices.filter(func(device: int) -> bool: return device != NONE)
	order.append_array(_connected.filter(func(device: int) -> bool: return device not in order))
	if order.size() == 1 and _get_single_player() == 2:
		order.push_front(NONE)
	var in_use := order.filter(func(device: int) -> bool:
		return device in _devices and _is_in_use[_devices.find(device)])
	for player: int in range(1, PLAYER_COUNT + 1):
		var device: int = order[player - 1] if player <= order.size() else NONE
		if device not in [NONE, _devices[player - 1]]:
			_is_in_use[player - 1] = device in in_use
		_give(player, device)


func has_controller(player: int) -> bool:
	return _devices[player - 1] != NONE


## Returns whether [param player] drives with a controller and not with the keys. Stays
## true after losing it, until the player presses a driving key.
func is_in_use(player: int) -> bool:
	return _is_in_use[player - 1]


# Godot reuses numbers, and a controller can come back with another one. So it is not
# the number that decides, but who is without a controller.
func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		# Those connected at launch can be reported again.
		if device in _connected or not is_gamepad.call(device):
			return
		_connected.append(device)
		if _connected.size() == 1:
			_give(_get_single_player(), device)
		elif NONE in _devices:
			_give(_devices.find(NONE) + 1, device)
	else:
		_connected.erase(device)
		var lost := _devices.find(device)
		if lost != -1:
			_give(lost + 1, NONE)


# Alone on the track, player 1 always gets it.
func _get_single_player() -> int:
	return 1 if _driving_players == 1 else ControlSettings.single_controller_player


func _give(player: int, device: int) -> void:
	var old := _devices[player - 1]
	if device == old:
		return
	if old != NONE:
		_let_go(player, old)
	_devices[player - 1] = device
	_bind_events(player, device)
	changed.emit(player)


# Once the events have another number, nothing would tell the actions that the old
# controller was let go, and the car would drive on. Releasing the actions themselves
# would also release keys that are down.
func _let_go(player: int, device: int) -> void:
	for event: InputEvent in _get_controller_events(player):
		var release := event.duplicate() as InputEvent
		release.device = device
		if release is InputEventJoypadMotion:
			(release as InputEventJoypadMotion).axis_value = 0.0
		Input.parse_input_event(release)
	Input.flush_buffered_events()


func _bind_events(player: int, device: int) -> void:
	for event: InputEvent in _get_controller_events(player):
		event.device = device


## Returns the events in the Input Map themselves, not copies.
func _get_controller_events(player: int) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	for action: StringName in _get_actions(player):
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				events.append(event)
	return events


func _get_actions(player: int) -> Array[StringName]:
	var actions: Array[StringName] = []
	for action: String in DRIVING_ACTIONS:
		actions.append(StringName("p%d_%s" % [player, action]))
	return actions
