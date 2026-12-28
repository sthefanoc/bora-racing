class_name ControlSettings
## The keys both players drive with, and who gets the controller if there is only one.
## Kept after the game is closed.
##
## The keys live in the Input Map, where [HumanDriver] reads them. This changes the key
## events there and leaves the controller events beside them alone. project.godot has
## the defaults.

## The driving actions of each player, player 1 first. A new one goes to the end of both rows
## and into [constant LATER_ACTIONS].
const ACTIONS: Array[Array] = [
	[&"p1_accelerate", &"p1_brake", &"p1_left", &"p1_right", &"p1_boost"],
	[&"p2_accelerate", &"p2_brake", &"p2_left", &"p2_right", &"p2_boost"],
]
## Actions that did not exist in the first version of the game, so older files lack them. They
## then get a key that is free, see [method load_saved].
const LATER_ACTIONS: Array[StringName] = [&"p1_boost", &"p2_boost"]
## Keys that the menus, the pause and the development actions need.
const RESERVED: Array[Key] = [
	KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_R, KEY_F3,
]
## Keys that the operating system uses together with others, such as Cmd+Q, and on a Mac
## Ctrl with the arrow keys of player 2. Caps Lock cannot be held down.
const SYSTEM_KEYS: Array[Key] = [KEY_META, KEY_CTRL, KEY_CAPSLOCK]
const FILE_NAME := "controls"
const VERSION := 1
const _KEYS := "keys"
const _PLAYER := "single_controller_player"

## The player who gets the only controller in versus, 1 or 2. Change it with [method
## set_single_controller_player].
static var single_controller_player := 1

## Turns the position of a key into the one printed there on the player's keyboard. Tests
## replace this, because without a screen Godot knows no layout.
static var get_label := _get_label_from_layout

static var _default_keys: Dictionary[StringName, Key] = {}


## Applies what was saved, or the defaults if that cannot be used. The game calls this
## once when it starts.
static func load_saved() -> void:
	# From the Input Map before anything changes it. The project settings share their
	# events with it, so they cannot be asked later.
	if _default_keys.is_empty():
		_default_keys = _get_keys()
	_use_defaults()
	var data := _open_file().load_data()
	if data.is_empty():
		return
	single_controller_player = roundi(data[_PLAYER] as float)
	var keys: Dictionary[StringName, Key] = {}
	for action: StringName in _default_keys:
		if data[_KEYS].has(String(action)):
			keys[action] = roundi(data[_KEYS][String(action)] as float) as Key
	for action: StringName in _default_keys:
		_set_key(action, keys[action] if keys.has(action) else _find_free_key(action, keys))


## Returns the key of [param action] by its position, named as on a US keyboard.
static func get_key(action: StringName) -> Key:
	return _get_key_event(action).physical_keycode


## Returns what is printed on [param key], a position, on the player's own keyboard.
static func get_key_name(key: Key) -> String:
	# The number pad is the same everywhere, and its labels would read like other keys.
	var is_on_number_pad := key >= KEY_KP_MULTIPLY and key <= KEY_KP_9
	var label: Key = key if is_on_number_pad else get_label.call(key)
	return OS.get_keycode_string(label if label != KEY_NONE else key)


## Returns whether players may drive with [param key].
static func is_allowed(key: Key) -> bool:
	if key in RESERVED or key in SYSTEM_KEYS:
		return false
	# Printable keys and special ones such as the arrows, but no modifier flags.
	return (key > KEY_SPACE and key <= 0xFF) \
			or (key > KEY_SPECIAL and key <= KEY_CODE_MASK and key != KEY_UNKNOWN
			and OS.get_keycode_string(key) != "")


## Gives [param action] a new key. An action that already has this key gets the old one
## in return, so no key is ever used twice. Returns that action, or [code]&""[/code].
## Call [method save] afterwards.
static func change_key(action: StringName, key: Key) -> StringName:
	var old := get_key(action)
	var swapped := &""
	for other: StringName in _default_keys:
		if other != action and get_key(other) == key:
			swapped = other
			_set_key(other, old)
	_set_key(action, key)
	return swapped


static func set_single_controller_player(player: int) -> void:
	single_controller_player = player
	Controllers.current.deal()


## Goes back to the defaults. Call [method save] afterwards.
static func reset() -> void:
	_use_defaults()
	Controllers.current.deal()


## Returns whether it worked. If not, the settings still count until the game closes.
static func save() -> bool:
	var keys: Dictionary[String, int] = {}
	for action: StringName in _default_keys:
		keys[String(action)] = get_key(action)
	return _open_file().save_data({_KEYS: keys, _PLAYER: single_controller_player})


## Returns the default key of [param action]. If one of the [param keys] that the players chose
## is the same, it returns the default key of that action instead, and so on. This is what
## they would have after the same swaps on the controls screen, so no key comes out twice.
static func _find_free_key(action: StringName, keys: Dictionary[StringName, Key]) -> Key:
	var key := _default_keys[action]
	while keys.find_key(key) != null:
		key = _default_keys[keys.find_key(key)]
	return key


static func _get_label_from_layout(key: Key) -> Key:
	if DisplayServer.get_name() == "headless":
		return key
	var label := DisplayServer.keyboard_get_label_from_physical(key)
	# Godot 4.8 on Linux mixes up this key with one on the number pad. Only its name is wrong.
	return key if key == KEY_COMMA and label == KEY_PERIOD else label


static func _use_defaults() -> void:
	single_controller_player = 1
	for action: StringName in _default_keys:
		_set_key(action, _default_keys[action])


static func _get_keys() -> Dictionary[StringName, Key]:
	var keys: Dictionary[StringName, Key] = {}
	for actions: Array in ACTIONS:
		for action: StringName in actions:
			keys[action] = get_key(action)
	return keys


static func _set_key(action: StringName, key: Key) -> void:
	if get_key(action) == key:
		return
	_get_key_event(action).physical_keycode = key
	# The old key may be down. Letting go of it would no longer reach the action, and
	# the car would drive by itself.
	Input.action_release(action)


# The event in the Input Map itself, not a copy.
static func _get_key_event(action: StringName) -> InputEventKey:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event
	return null


static func _open_file() -> SaveFile:
	return SaveFile.new(FILE_NAME, VERSION, _is_valid)


# Also runs on what is about to be saved. One impossible value spoils the whole file.
static func _is_valid(data: Dictionary) -> bool:
	if not data.get(_PLAYER) in [1.0, 2.0] or not data.get(_KEYS) is Dictionary:
		return false
	var keys: Dictionary = data[_KEYS]
	var used: Array[float] = []
	for action: StringName in _default_keys:
		if action in LATER_ACTIONS and not keys.has(String(action)):
			continue
		var key: Variant = keys.get(String(action))
		if not key is float or key != floorf(key as float) or key in used:
			return false
		if not is_allowed(roundi(key as float) as Key):
			return false
		used.append(key)
	return true
