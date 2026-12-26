extends CanvasLayer
## Pauses the whole game. Escape and Start on a controller ([code]pause[/code]) open and
## close it, and B closes it. It also opens when a player loses the controller they are
## driving with, and says so.
##
## The scene sets process_mode to Always, because this has to hear Escape both
## while the game runs and while it is paused.

## The scene that the last button leads to.
@export_file("*.tscn") var menu_path := StartScreen.PATH

# The players who lost their controller while driving with it.
var _without_controller: Array[int] = []

@onready var _note: Label = $Center/Panel/Buttons/Note
@onready var _resume: Button = $Center/Panel/Buttons/Resume
@onready var _restart: Button = $Center/Panel/Buttons/Restart
@onready var _menu: Button = $Center/Panel/Buttons/Menu


func _ready() -> void:
	_resume.pressed.connect(_set_paused.bind(false))
	_restart.pressed.connect(func() -> void: RaceRestart.restart(get_tree()))
	_menu.pressed.connect(func() -> void: StartScreen.open(get_tree(), menu_path))
	Controllers.current.changed.connect(_on_controller_changed)


func _unhandled_input(event: InputEvent) -> void:
	# False for the repeats of a held key, so holding Escape does not flicker.
	if event.is_action_pressed(&"pause"):
		_set_paused(not visible)
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed(&"ui_cancel"):
		_set_paused(false)
		get_viewport().set_input_as_handled()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	visible = paused
	if paused:
		_resume.grab_focus()
	else:
		_without_controller.clear()
		_update_note()


# Stays paused when the controller is back, so the player can get ready first.
func _on_controller_changed(player: int) -> void:
	# After a restart, the old race is out of the tree until the end of the frame.
	if not is_inside_tree():
		return
	if Controllers.current.has_controller(player):
		_without_controller.erase(player)
	elif Controllers.current.is_in_use(player) and _is_driving(player):
		_without_controller.append(player)
		if not visible:
			_set_paused(true)
	_update_note()


func _update_note() -> void:
	_note.visible = not _without_controller.is_empty()
	var lines := _without_controller.map(func(player: int) -> String:
		return "Player %d's controller disconnected" % player)
	# It can come back as the other player's, see Controllers.deal().
	lines.append("If it is back but does not drive, choose %s" % _menu.text)
	_note.text = "\n".join(lines)


# False once their car has finished, because then nothing is left to lose.
func _is_driving(player: int) -> bool:
	var race := get_parent() as Race
	if race == null:
		return false
	for car: Car in race.get_node(^"Cars").get_children():
		var driver := car.driver as HumanDriver
		if driver != null and driver.action_prefix == "p%d" % player:
			return race.state == Race.State.COUNTDOWN or car.controls_enabled
	return false
