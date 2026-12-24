extends CanvasLayer
## Pauses the whole game. Escape ([code]pause[/code]) opens and closes it.
##
## The scene sets process_mode to Always, because this has to hear Escape both
## while the game runs and while it is paused.

@onready var _resume: Button = $Center/Panel/Buttons/Resume
@onready var _restart: Button = $Center/Panel/Buttons/Restart
@onready var _quit: Button = $Center/Panel/Buttons/Quit


func _ready() -> void:
	_resume.pressed.connect(_set_paused.bind(false))
	_restart.pressed.connect(func() -> void: RaceRestart.restart(get_tree()))
	# There is no menu to go back to until M8.
	_quit.pressed.connect(get_tree().quit)


func _unhandled_input(event: InputEvent) -> void:
	# False for the repeats of a held key, so holding Escape does not flicker.
	if event.is_action_pressed(&"pause"):
		_set_paused(not visible)
		get_viewport().set_input_as_handled()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	visible = paused
	if paused:
		_resume.grab_focus()
