extends CanvasLayer
## Shows the times when the race ends, with buttons to race again or go
## back to the start screen.
##
## Without a finished car, after a race that was stopped early, it shows only the
## buttons.

## For this long after opening, the screen ignores new presses, because a player who
## is still driving cannot mean them.
const GUARD_SECONDS := 0.5
## Everything that presses a button or moves the focus on this screen. Shift+Tab also
## counts as ui_focus_next here.
const MENU_ACTIONS: Array[StringName] = [&"ui_accept", &"ui_up", &"ui_down", &"ui_focus_next"]
const BEST_COLOR := Color(1, 0.8, 0.2)

@export var race: Race

var _guard_left := 0.0

@onready var _times: GridContainer = $Center/Panel/Rows/Times
@onready var _best_time: Label = $Center/Panel/Rows/BestTime
@onready var _race_again: Button = $Center/Panel/Rows/RaceAgain
@onready var _menu: Button = $Center/Panel/Rows/Menu


func _ready() -> void:
	race.results_ready.connect(_on_results_ready)
	_race_again.pressed.connect(func() -> void: RaceRestart.restart(get_tree()))
	_menu.pressed.connect(func() -> void: StartScreen.open(get_tree()))


# Closing the pause panel leaves no button with the focus.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and visible:
		_race_again.grab_focus()


# Runs before the buttons get the event. The pause key is not among these, so it
# still works. The menu panel deals with keys that were already down.
func _input(event: InputEvent) -> void:
	if _guard_left > 0.0 and event.is_pressed() and (event is InputEventMouseButton
			or MENU_ACTIONS.any(func(action: StringName) -> bool: return event.is_action(action))):
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_guard_left = maxf(_guard_left - delta, 0.0)


func _on_results_ready(results: Array[CarResult]) -> void:
	# After a restart in the tick of the finish, the old race still reports once.
	if not is_inside_tree():
		return
	_fill_times(results)
	_fill_best_time(race.best_time_attempt)
	_guard_left = GUARD_SECONDS
	show()
	_race_again.grab_focus()


# One row per lap and one for the total. Each car has two columns, for its times
# and for the mark beside its best lap. Several cars come winner first.
#
# Every time is rounded on its own, so each is the same as on the HUD. The laps can
# therefore add up to a millisecond or two more or less than the total.
func _fill_times(results: Array[CarResult]) -> void:
	_times.visible = not results.is_empty()
	if results.is_empty():
		return
	_times.columns = 1 + 2 * results.size()
	if results.size() > 1:
		_add_cell("")
		for result: CarResult in results:
			_add_cell("%d. %s" % [result.position, _get_name(result.car)])
			_add_cell("")
	for lap: int in Race.LAP_COUNT:
		_add_cell("Lap %d" % (lap + 1))
		for result: CarResult in results:
			var time := TimeFormat.format_time(result.lap_times[lap])
			# Compares what is shown, so laps that look the same are marked alike.
			var is_best := time == TimeFormat.format_time(result.lap_times.min() as float)
			var time_cell := _add_cell(time)
			var mark := _add_cell("best lap" if is_best else "", 20)
			if is_best:
				time_cell.modulate = BEST_COLOR
				mark.modulate = BEST_COLOR
	_add_cell("Total", 36)
	for result: CarResult in results:
		_add_cell(TimeFormat.format_time(result.total_time), 36)
		_add_cell("")


func _get_name(car: Car) -> String:
	var player := Player.of(car)
	return "Player %d" % player.number if player != null else str(car.name)


func _fill_best_time(attempt: BestTimes.Attempt) -> void:
	_best_time.visible = attempt != null
	if attempt == null:
		return
	var previous := TimeFormat.format_time(attempt.previous_best)
	match attempt.outcome:
		BestTimes.Outcome.FIRST:
			_best_time.text = "Your first best time!"
		BestTimes.Outcome.NEW_BEST:
			_best_time.text = "New best time! Before: %s" % previous
		BestTimes.Outcome.NOT_BEATEN:
			_best_time.text = "Best time: %s" % previous
		BestTimes.Outcome.NOT_SAVED:
			_best_time.text = "Could not save your best time"
	if attempt.outcome in [BestTimes.Outcome.FIRST, BestTimes.Outcome.NEW_BEST]:
		_best_time.modulate = BEST_COLOR


func _add_cell(text: String, font_size := 28) -> Label:
	var cell := Label.new()
	cell.text = text
	cell.add_theme_font_size_override(&"font_size", font_size)
	# The first column holds the names of the rows.
	if _times.get_child_count() % _times.columns != 0:
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_times.add_child(cell)
	return cell
