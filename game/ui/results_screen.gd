extends CanvasLayer
## Shows how the race went when it ends, with buttons to race again or go back to the
## start screen.
##
## A car on its own gets its lap times, or only the buttons if it did not finish.
## Several cars get the name of the winner and a table with one row per car, also for
## those that did not finish.

## For this long after opening, the screen ignores new presses, because a player who
## is still driving cannot mean them.
const GUARD_SECONDS := 0.5
## Everything that presses a button or moves the focus on this screen. Shift+Tab also
## counts as ui_focus_next here.
const MENU_ACTIONS: Array[StringName] = [
	&"ui_accept", &"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next",
]
const BEST_COLOR := Color(1, 0.8, 0.2)
## Stands for a position or a time that a car does not have.
const NOTHING := "–"

@export var race: Race
@export var standings: Standings
## Only in races against the computer, to show the level.
@export var computer_skill: ComputerSkill
## The scene that the last button leads to.
@export_file("*.tscn") var menu_path := StartScreen.PATH

var _guard_left := 0.0

@onready var _title: Label = $Center/Panel/Rows/Title
@onready var _times: GridContainer = $Center/Panel/Rows/Times
@onready var _level: Label = $Center/Panel/Rows/Level
@onready var _best_time: Label = $Center/Panel/Rows/BestTime
@onready var _race_again: Button = $Center/Panel/Rows/RaceAgain
@onready var _menu: Button = $Center/Panel/Rows/Menu


func _ready() -> void:
	race.results_ready.connect(_on_results_ready)
	_race_again.pressed.connect(func() -> void: RaceRestart.restart(get_tree()))
	_menu.pressed.connect(func() -> void: StartScreen.open(get_tree(), menu_path))


# Closing the pause panel leaves no button with the focus.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and visible:
		_get_first_button().grab_focus()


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
	if race.get_cars().size() > 1:
		_show_winner(results)
		_fill_ranking(results)
		_race_again.text = "Rematch"
	else:
		_fill_lap_times(results)
	if computer_skill != null:
		_level.text = _get_level_text()
		_level.show()
	_fill_best_time(race.best_time_attempt)
	_guard_left = GUARD_SECONDS
	show()
	_get_first_button().grab_focus()


# The career has other buttons and says more about the race.
func _get_first_button() -> Button:
	return _race_again


func _get_level_text() -> String:
	return "Level: %s" % computer_skill.level.title


# One row per lap and one for the total. The last column marks the best lap.
#
# Every time is rounded on its own, so each is the same as on the HUD. The laps can
# therefore add up to a millisecond or two more or less than the total.
func _fill_lap_times(results: Array[CarResult]) -> void:
	_times.visible = not results.is_empty()
	if results.is_empty():
		return
	var result := results[0]
	_times.columns = 3
	for lap: int in race.lap_count:
		_add_cell("Lap %d" % (lap + 1))
		var time := TimeFormat.format_time(result.lap_times[lap])
		# Compares what is shown, so laps that look the same are marked alike.
		var is_best := time == TimeFormat.format_time(result.lap_times.min() as float)
		var time_cell := _add_cell(time)
		var mark := _add_cell("best lap" if is_best else "", 20)
		if is_best:
			time_cell.modulate = BEST_COLOR
			mark.modulate = BEST_COLOR
	_add_cell("Total", 36)
	_add_cell(TimeFormat.format_time(result.total_time), 36)
	_add_cell("")


# Says the same as the HUD did while the others were still racing.
func _show_winner(results: Array[CarResult]) -> void:
	if results.is_empty():
		_title.text = "No winner"
	elif results[0].is_draw:
		_title.text = "Draw!"
	else:
		_title.text = "%s wins!" % Player.get_name_of(results[0].car)
		_title.modulate = Player.get_color_of(results[0].car)


# One row per car, in its player's color: first those that finished, winner first, then
# the others by how far they came.
func _fill_ranking(results: Array[CarResult]) -> void:
	_times.columns = 5
	for heading: String in ["", "", "Laps", "Total", "Best lap"]:
		_add_cell(heading, 20)
	for result: CarResult in results:
		_add_car(result.car, "%d." % result.position, TimeFormat.format_time(result.total_time))
	var unfinished := race.get_cars()
	for result: CarResult in results:
		unfinished.erase(result.car)
	unfinished.sort_custom(func(a: Car, b: Car) -> bool:
		return standings.get_position(a) < standings.get_position(b))
	# If the race ended before the time limit, nothing went wrong for the others: the
	# players had finished and did not wait. A race without a finish has no limit.
	var was_cut_off := is_finite(race.finish_deadline) and race.race_time < race.finish_deadline
	for car: Car in unfinished:
		_add_car(car, NOTHING, "Still racing" if was_cut_off else "Not finished")


func _add_car(car: Car, position: String, total: String) -> void:
	var lap_times := race.get_lap_times(car)
	var best_lap := NOTHING if lap_times.is_empty() \
			else TimeFormat.format_time(lap_times.min() as float)
	var laps := "%d/%d" % [race.get_laps(car), race.lap_count]
	for text: String in [position, Player.get_name_of(car), laps, total, best_lap]:
		_add_cell(text).modulate = Player.get_color_of(car)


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
