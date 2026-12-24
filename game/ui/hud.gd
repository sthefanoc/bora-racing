extends CanvasLayer
## Shows the countdown, the race time, and the lap and last lap time of each player.
## With more than one car it also shows who is who and who is ahead, and once a car
## has won, how long the others have left.
##
## It only reads the race. The labels sit on the infield of the test oval.

## How long "Go!" stays after the countdown.
const GO_SECONDS := 1.0

@export var race: Race
@export var standings: Standings

@onready var _countdown: Label = $Countdown
@onready var _race_time: Label = $RaceTime
## One for each of the first cars in the race. There is no room for more.
@onready var _players: Array[Control] = [$Player1, $Player2]
@onready var _finish: Control = $Finish
@onready var _winner: Label = $Finish/Winner
@onready var _winner_time: Label = $Finish/Time
@onready var _time_left: Label = $Finish/TimeLeft


# Runs before each drawn frame and after that frame's physics ticks, so the labels
# always show the race as it is.
func _process(_delta: float) -> void:
	_countdown.text = _get_countdown_text()
	_race_time.text = TimeFormat.format_time(race.race_time)
	var cars := race.get_cars()
	var has_rivals := cars.size() > 1
	for i: int in _players.size():
		# Two players would stick out from under the results screen.
		_players[i].visible = i < cars.size() \
				and not (has_rivals and race.state == Race.State.RESULTS)
		if i < cars.size():
			_show_player(_players[i], cars[i], has_rivals)
	_show_finish()


func _get_countdown_text() -> String:
	if race.countdown_left > 0.0:
		return str(ceili(race.countdown_left))
	if race.state != Race.State.RESULTS and race.race_time < GO_SECONDS:
		return "Go!"
	return ""


func _show_player(labels: Control, car: Car, has_rivals: bool) -> void:
	var title: Label = labels.get_node(^"Title")
	title.visible = has_rivals
	title.text = "%s  %s" % [_get_name(car), _get_ordinal(standings.get_position(car))]
	labels.modulate = _get_color(car)
	# There is no lap after the last one. A finished car only rolls to a stop.
	var lap := mini(race.get_laps(car) + 1, Race.LAP_COUNT)
	(labels.get_node(^"Lap") as Label).text = "Lap %d/%d" % [lap, Race.LAP_COUNT]
	var lap_times := race.get_lap_times(car)
	(labels.get_node(^"LastLap") as Label).text = "" if lap_times.is_empty() \
			else "Last %s" % TimeFormat.format_time(lap_times[-1])


# Only while others still race. After that the results screen shows the times.
func _show_finish() -> void:
	var finished := race.get_finished()
	_finish.visible = race.state == Race.State.RUNNING and not finished.is_empty()
	if not _finish.visible:
		return
	var winner := finished[0]
	_winner.text = "Draw!" if winner.is_draw else "%s wins!" % _get_name(winner.car)
	_winner.modulate = Color.WHITE if winner.is_draw else _get_color(winner.car)
	_winner_time.text = TimeFormat.format_time(winner.total_time)
	_time_left.text = "Race ends in %d" % ceili(race.finish_deadline - race.race_time)


func _get_name(car: Car) -> String:
	var player := Player.of(car)
	return "Player %d" % player.number if player != null else str(car.name)


func _get_color(car: Car) -> Color:
	var player := Player.of(car)
	return player.color if player != null else Color.WHITE


func _get_ordinal(position: int) -> String:
	const FIRST: Array[String] = ["1st", "2nd", "3rd"]
	return FIRST[position - 1] if position <= FIRST.size() else "%dth" % position
