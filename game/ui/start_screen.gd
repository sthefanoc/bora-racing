class_name StartScreen extends Control
## The first screen: choose a mode or quit. Pause and results lead back here.
##
## A mode is a race scene of its own, so choosing one only means opening that scene.

const PATH := "res://ui/start_screen.tscn"
const CAREER_PATH := "res://ui/career_screen.tscn"
const RACE_PATH := "res://race/computer_race.tscn"
const TIME_TRIAL_PATH := "res://race/race.tscn"
const VERSUS_PATH := "res://race/versus.tscn"
const PLAYERS: Array[Player] = [
	preload("res://race/player_1.tres"),
	preload("res://race/player_2.tres"),
]
const CONTROLS_PATH := "res://ui/controls_screen.tscn"
const ARROW_KEYS: Array[Key] = [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]

@onready var _career: Button = $Center/Panel/Rows/Career
@onready var _race: Button = $Center/Panel/Rows/Computer/Race
@onready var _level: Button = $Center/Panel/Rows/Computer/Level
@onready var _time_trial: Button = $Center/Panel/Rows/Modes/TimeTrial
@onready var _versus: Button = $Center/Panel/Rows/Modes/Versus
@onready var _controls: Button = $Center/Panel/Rows/More/Controls
@onready var _quit: Button = $Center/Panel/Rows/More/Quit
@onready var _player_names: Array[Label] = [
	$Center/Panel/Rows/Keys/Player1,
	$Center/Panel/Rows/Keys/Player2,
]
@onready var _player_keys: Array[Label] = [
	$Center/Panel/Rows/Keys/Player1Keys,
	$Center/Panel/Rows/Keys/Player2Keys,
]


## Leaves the race and opens the start screen, or the scene at [param path], at the end of
## the frame. Every button that leads to another scene uses this. Like after
## [method RaceRestart.restart], the old scene's nodes must not use get_tree() any more.
static func open(tree: SceneTree, path := PATH) -> void:
	# Belongs to the tree and not to the scene, so it would stay paused.
	tree.paused = false
	tree.change_scene_to_file(path)


func _ready() -> void:
	_career.pressed.connect(func() -> void: open(get_tree(), CAREER_PATH))
	_race.pressed.connect(_open_mode.bind(RACE_PATH, 1))
	_level.pressed.connect(_on_level_pressed)
	_time_trial.pressed.connect(_open_mode.bind(TIME_TRIAL_PATH, 1))
	_versus.pressed.connect(_open_mode.bind(VERSUS_PATH, 2))
	_controls.pressed.connect(func() -> void: open(get_tree(), CONTROLS_PATH))
	_quit.pressed.connect(get_tree().quit)
	Controllers.current.deal()
	Controllers.current.changed.connect(_show_controls)
	for i: int in PLAYERS.size():
		_show_controls(PLAYERS[i].number)
		_player_names[i].text = PLAYERS[i].get_display_name()
		_player_names[i].modulate = PLAYERS[i].color
	_show_level()
	_career.grab_focus()


func _open_mode(path: String, players: int) -> void:
	Controllers.current.deal(players)
	open(get_tree(), path)


# If it cannot be saved, it still counts until the game closes.
func _on_level_pressed() -> void:
	DifficultySettings.choose_next()
	_show_level()


func _show_level() -> void:
	_level.text = "Level: %s" % DifficultySettings.get_level().title


# Also shows whether the game has noticed a controller, and whose it is.
func _show_controls(player: int) -> void:
	var controller := " or controller" if Controllers.current.has_controller(player) else ""
	_player_keys[player - 1].text = _get_key_names(player) + controller


# In the order that reads like the block of keys: W A S D.
func _get_key_names(player: int) -> String:
	var actions := ControlSettings.ACTIONS[player - 1]
	var keys: Array[Key] = []
	for i: int in [0, 2, 1, 3]:
		keys.append(ControlSettings.get_key(actions[i] as StringName))
	if keys == ARROW_KEYS:
		return "Arrow keys"
	return " ".join(keys.map(ControlSettings.get_key_name))
