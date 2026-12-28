extends Control
## Lets the players choose their keys and who gets a single controller. Every change
## counts and is saved at once.
##
## To change a key, press its button and then the new key. A key that another action
## has is swapped, so all of them always work.

const PLAYERS := StartScreen.PLAYERS
const ACTION_NAMES: Array[String] = ["Accelerate", "Brake", "Left", "Right", "Boost"]
const HINT := "Choose a key to change it"
## For this long after opening, the screen ignores clicks and presses. The second one of
## a double click on Controls would otherwise start changing a key.
const GUARD_SECONDS := 0.5

var _guard_left := GUARD_SECONDS

# The action that waits for its new key, or none.
var _waiting := &""
var _key_buttons: Dictionary[StringName, Button] = {}

@onready var _keys: GridContainer = $Center/Panel/Rows/Keys
@onready var _controller: Button = $Center/Panel/Rows/Controller/Player
@onready var _message: Label = $Center/Panel/Rows/Message
@onready var _reset: Button = $Center/Panel/Rows/Actions/Reset
@onready var _back: Button = $Center/Panel/Rows/Actions/Back


func _ready() -> void:
	for i: int in PLAYERS.size():
		(_keys.get_node("Player%d" % (i + 1)) as Label).modulate = PLAYERS[i].color
		for j: int in ACTION_NAMES.size():
			var button: Button = _keys.get_node("Player%d%s" % [i + 1, ACTION_NAMES[j]])
			var action: StringName = ControlSettings.ACTIONS[i][j]
			_key_buttons[action] = button
			button.pressed.connect(_wait_for_key.bind(action))
	_controller.pressed.connect(_on_controller_pressed)
	_reset.pressed.connect(_on_reset_pressed)
	_back.pressed.connect(func() -> void: StartScreen.open(get_tree()))
	_link_buttons()
	_show_settings(HINT)
	_key_buttons.values()[0].grab_focus()


# Runs before the buttons get the event, so the new key does not also use the menu.
func _input(event: InputEvent) -> void:
	if _guard_left > 0.0 and event.is_pressed() \
			and (event is InputEventMouseButton or event.is_action(&"ui_accept")):
		get_viewport().set_input_as_handled()
		return
	if _waiting == &"":
		return
	if event is InputEventMouse:
		# A click goes on to what it hits.
		if event is InputEventMouseButton and event.is_pressed():
			_show_settings(HINT)
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.is_pressed():
		_use_key((event as InputEventKey).physical_keycode)
	elif event is InputEventJoypadButton and event.is_pressed():
		_show_settings(HINT)


func _physics_process(delta: float) -> void:
	_guard_left = maxf(_guard_left - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		StartScreen.open(get_tree())


func _wait_for_key(action: StringName) -> void:
	_show_settings("New key for %s. Esc cancels" % _get_action_name(action))
	_waiting = action
	_key_buttons[action].text = "..."


func _use_key(key: Key) -> void:
	if key == KEY_ESCAPE:
		_show_settings(HINT)
		return
	if not ControlSettings.is_allowed(key):
		var reason := "The game needs %s" if key in ControlSettings.RESERVED \
				else "%s cannot be used"
		var key_name := ControlSettings.get_key_name(key)
		_message.text = reason % (key_name if key_name != "" else "This key") + ". Press another"
		return
	var action := _waiting
	var swapped := ControlSettings.change_key(action, key)
	if swapped == &"":
		_save("%s is now %s" % [_get_action_name(action), ControlSettings.get_key_name(key)])
	else:
		_save("Swapped with %s" % _get_action_name(swapped))


func _on_controller_pressed() -> void:
	ControlSettings.set_single_controller_player(3 - ControlSettings.single_controller_player)
	_save("In the time trial it is always for player 1")


func _on_reset_pressed() -> void:
	ControlSettings.reset()
	_save("Everything is back to the defaults")


func _save(message: String) -> void:
	_show_settings(message if ControlSettings.save()
			else "Could not save. This lasts until you close the game")


func _show_settings(message: String) -> void:
	_waiting = &""
	_message.text = message
	for action: StringName in _key_buttons:
		_key_buttons[action].text = ControlSettings.get_key_name(ControlSettings.get_key(action))
	_controller.text = "Player %d" % ControlSettings.single_controller_player


func _get_action_name(action: StringName) -> String:
	for i: int in PLAYERS.size():
		var index := ControlSettings.ACTIONS[i].find(action)
		if index != -1:
			return "Player %d: %s" % [i + 1, ACTION_NAMES[index]]
	return ""


# Up and down go around each column and through the buttons below. Left and right change
# between the players, and between Reset and Back.
func _link_buttons() -> void:
	var buttons := _key_buttons.values()
	var count := ACTION_NAMES.size()
	for i: int in PLAYERS.size():
		var column: Array = buttons.slice(count * i, count * i + count) + [_controller, _reset, _back]
		# From the shared buttons, going up leads to player 1.
		for j: int in column.size():
			var below: Button = column[(j + 1) % column.size()]
			if j < count or i == 0:
				_link(column[j] as Button, SIDE_BOTTOM, below)
			if j < count - 1 or i == 0:
				_link(below, SIDE_TOP, column[j] as Button)
	_link(buttons[count] as Button, SIDE_TOP, _back)
	for j: int in count:
		for side: Side in [SIDE_LEFT, SIDE_RIGHT]:
			_link(buttons[j] as Button, side, buttons[j + count] as Button)
			_link(buttons[j + count] as Button, side, buttons[j] as Button)
	for side: Side in [SIDE_LEFT, SIDE_RIGHT]:
		_link(_controller, side, _controller)
		_link(_reset, side, _back)
		_link(_back, side, _reset)


func _link(from: Button, side: Side, to: Button) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))
