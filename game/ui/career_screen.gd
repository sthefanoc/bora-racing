extends Control
## The career: the balance and the events, of which the open ones can be driven. If the
## career on the disk cannot be used, it says so and offers to try again or to start over.

const PATH := "res://ui/career_screen.tscn"
## For this long after opening or after a change of the buttons, the screen ignores clicks
## and presses. The second one of a double click would otherwise start a race.
const GUARD_SECONDS := 0.5
const FINISHED_COLOR := Color(1, 0.8, 0.2)
const LOCKED_COLOR := Color(1, 1, 1, 0.5)

var _guard_left := 0.0

@onready var _balance: Label = $Center/Panel/Rows/Balance
@onready var _message: Label = $Center/Panel/Rows/Message
@onready var _cups: VBoxContainer = $Center/Panel/Rows/Cups
@onready var _retry: Button = $Center/Panel/Rows/Problem/Retry
@onready var _start_over: Button = $Center/Panel/Rows/Problem/StartOver
@onready var _confirm: Button = $Center/Panel/Rows/Confirm/Yes
@onready var _cancel: Button = $Center/Panel/Rows/Confirm/No
@onready var _garage: Button = $Center/Panel/Rows/Actions/Garage
@onready var _back: Button = $Center/Panel/Rows/Actions/Back


func _ready() -> void:
	_retry.pressed.connect(_on_retry_pressed)
	_start_over.pressed.connect(_ask_to_start_over)
	_confirm.pressed.connect(_on_confirm_pressed)
	_cancel.pressed.connect(_show_career)
	_garage.pressed.connect(func() -> void: GarageScreen.open(get_tree()))
	_back.pressed.connect(func() -> void: StartScreen.open(get_tree()))
	# A controller that was plugged in during a race becomes someone's here.
	Controllers.current.deal()
	_show_career()


# Runs before the buttons get the event.
func _input(event: InputEvent) -> void:
	if _guard_left > 0.0 and event.is_pressed() \
			and (event is InputEventMouseButton or event.is_action(&"ui_accept")):
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_guard_left = maxf(_guard_left - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		StartScreen.open(get_tree())


func _show_career() -> void:
	var profile := Profile.current
	var career := profile.get_career()
	var is_usable := profile.load_result != Profile.LoadResult.UNUSABLE
	_balance.visible = is_usable
	_balance.text = "Balance: %d credits" % career.credits
	for old: Node in _cups.get_children():
		_cups.remove_child(old)
		old.queue_free()
	if is_usable:
		var is_older := profile.load_result == Profile.LoadResult.FROM_BACKUP
		_show_message("Your career file was damaged. The last change may be missing."
				if is_older else "")
		for cup: CareerCup in CareerEvents.CUPS:
			_add_cup(cup, career)
	else:
		_show_message(("Your career cannot be opened, or is from a newer version of the game."
				if profile.is_protected else "Your career file is damaged.")
				+ " All other modes still work.")
	_garage.visible = is_usable
	_show_buttons(not is_usable, false)
	if is_usable:
		_get_event_button(CareerEvents.get_suggested(career)).grab_focus()
	else:
		_retry.grab_focus()


func _on_retry_pressed() -> void:
	Profile.current.load_saved()
	_show_career()


func _ask_to_start_over() -> void:
	_show_message("Start a new career without credits? The old file is kept, "
			+ "but the game will not use it any more.")
	_show_buttons(false, true)
	_cancel.grab_focus()


func _on_confirm_pressed() -> void:
	var has_worked := Profile.current.start_over()
	_show_career()
	if not has_worked:
		_show_message("Could not start over, because the files cannot be changed.")


func _show_message(text: String) -> void:
	_message.visible = text != ""
	_message.text = text


# Every row that is not needed disappears, together with its buttons.
func _show_buttons(has_problem: bool, is_asking: bool) -> void:
	(_retry.get_parent() as Control).visible = has_problem
	(_confirm.get_parent() as Control).visible = is_asking
	_guard_left = GUARD_SECONDS
	_link_buttons()


func _add_cup(cup: CareerCup, career: Career) -> void:
	var is_won := cup.id in career.completed_cups
	var heading := _add_label(_cups, cup.title + (": won!" if is_won else ""), 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if is_won:
		heading.modulate = FINISHED_COLOR
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 24)
	grid.add_theme_constant_override(&"v_separation", 10)
	_cups.add_child(grid)
	for event: CareerEvent in cup.events:
		var is_open := CareerEvents.is_open(event, career)
		var button := Button.new()
		button.name = event.id
		button.text = event.title
		button.custom_minimum_size.x = 240.0
		button.disabled = not is_open
		button.focus_mode = Control.FOCUS_ALL if is_open else Control.FOCUS_NONE
		button.pressed.connect(_on_event_pressed.bind(event))
		grid.add_child(button)
		var laps := "%d %s" % [event.lap_count, "lap" if event.lap_count == 1 else "laps"]
		var details := _add_label(grid, "%s, %s" % [laps, event.level.title], 24)
		var status := _add_label(grid, "Locked", 24)
		if event.id in career.finished_events:
			status.text = "Finished"
			status.modulate = FINISHED_COLOR
		elif is_open:
			status.text = "Open"
		else:
			details.modulate = LOCKED_COLOR
			status.modulate = LOCKED_COLOR


func _on_event_pressed(event: CareerEvent) -> void:
	Controllers.current.deal(1)
	CareerRace.open(get_tree(), event)


func _get_event_button(event: CareerEvent) -> Button:
	return _cups.find_child(event.id, true, false)


func _add_label(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label


# Every event has a row of its own. All other buttons are side by side in pairs.
func _link_buttons() -> void:
	var rows: Array[Array] = []
	for button: Button in _cups.find_children("*", "Button", true, false):
		if not button.disabled:
			rows.append([button])
	for pair: Array in [[_retry, _start_over], [_confirm, _cancel]]:
		if (pair[0] as Button).get_parent_control().visible:
			rows.append(pair)
	rows.append([_garage, _back] if _garage.visible else [_back])
	var order: Array[Button] = []
	for row: Array in rows:
		order.append_array(row)
	for i: int in rows.size():
		for button: Button in rows[i]:
			_link(button, SIDE_LEFT, rows[i][0] as Button)
			_link(button, SIDE_RIGHT, rows[i][-1] as Button)
			_link(button, SIDE_TOP, rows[i - 1][0] as Button)
			_link(button, SIDE_BOTTOM, rows[(i + 1) % rows.size()][0] as Button)
	for i: int in order.size():
		order[i].focus_next = order[i].get_path_to(order[(i + 1) % order.size()])
		order[i].focus_previous = order[i].get_path_to(order[i - 1])


func _link(from: Button, side: Side, to: Button) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))
