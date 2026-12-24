class_name StartScreen extends Control
## The first screen: choose a mode or quit. Pause and results lead back here.
##
## A mode is a race scene of its own, so choosing one only means opening that scene.

const PATH := "res://ui/start_screen.tscn"
const TIME_TRIAL_PATH := "res://race/race.tscn"
const VERSUS_PATH := "res://race/versus.tscn"
const PLAYERS: Array[Player] = [
	preload("res://race/player_1.tres"),
	preload("res://race/player_2.tres"),
]

@onready var _time_trial: Button = $Center/Panel/Rows/TimeTrial
@onready var _versus: Button = $Center/Panel/Rows/Versus
@onready var _quit: Button = $Center/Panel/Rows/Quit
@onready var _player_names: Array[Label] = [
	$Center/Panel/Rows/Keys/Player1,
	$Center/Panel/Rows/Keys/Player2,
]


## Leaves the race and opens the start screen at the end of the frame. Every button
## that leads back uses this. Like after [method RaceRestart.restart], the old
## scene's nodes must not use get_tree() any more.
static func open(tree: SceneTree) -> void:
	_change_scene(tree, PATH)


static func _change_scene(tree: SceneTree, path: String) -> void:
	# The old scene is gone and the new one has not arrived yet.
	if tree.current_scene == null:
		return
	# Belongs to the tree and not to the scene, so it would stay paused.
	tree.paused = false
	tree.change_scene_to_file(path)


func _ready() -> void:
	_time_trial.pressed.connect(func() -> void: _change_scene(get_tree(), TIME_TRIAL_PATH))
	_versus.pressed.connect(func() -> void: _change_scene(get_tree(), VERSUS_PATH))
	_quit.pressed.connect(get_tree().quit)
	for i: int in PLAYERS.size():
		_player_names[i].text = "Player %d" % PLAYERS[i].number
		_player_names[i].modulate = PLAYERS[i].color
	_time_trial.grab_focus()
