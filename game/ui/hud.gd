extends CanvasLayer
## Shows the countdown, the race time, and the lap and last lap time of each player.
## With more than one car it also shows who is who, who is ahead and how much health each
## car has and how many charges, and once a car has won, how long the other players have left.
##
## It only reads the race. The nodes in [code]HudPlaces[/code] of the track say where the
## texts go, so that they are off the road. Only the countdown is always in the same place.

## How long "Go!" stays after the countdown.
const GO_SECONDS := 1.0

@export var race: Race
@export var standings: Standings

@onready var _countdown: Label = $Countdown
@onready var _race_time: Label = $RaceTime
## One for each of the first cars in the race. There is no room for more.
@onready var _players: Array[Control] = [$Player1, $Player2]
@onready var _healths: Array[HealthBar] = [$Health1, $Health2]
@onready var _charges: Array[ChargeDisplay] = [$Charge1, $Charge2]
@onready var _finish: Control = $Finish
@onready var _winner: Label = $Finish/Winner
@onready var _winner_time: Label = $Finish/Time
@onready var _time_left: Label = $Finish/TimeLeft


func _ready() -> void:
	# The race knows its cars once it is ready, which is after its children.
	race.ready.connect(_take_places)


# Runs before each drawn frame and after that frame's physics ticks, so the labels
# always show the race as it is.
func _process(_delta: float) -> void:
	_countdown.text = _get_countdown_text()
	# The results screen says the same, but may not cover all of it.
	var is_over := race.state == Race.State.RESULTS
	_race_time.visible = not is_over
	_race_time.text = TimeFormat.format_time(race.race_time)
	var cars := race.get_cars()
	var has_rivals := cars.size() > 1
	for i: int in _players.size():
		_players[i].visible = i < cars.size() and not is_over
		if i < cars.size():
			_show_player(_players[i], cars[i], has_rivals)
		_healths[i].visible = _players[i].visible and CarHealth.of(cars[i]).is_on
		if _healths[i].visible:
			_healths[i].show_health(CarHealth.of(cars[i]))
		_charges[i].visible = _players[i].visible and CarCharge.of(cars[i]).is_on
		if _charges[i].visible:
			_charges[i].show_charge(CarCharge.of(cars[i]), cars[i])
	_show_finish()


func _take_places() -> void:
	var is_alone := race.get_cars().size() == 1
	_put(_race_time, ^"RaceTime")
	_put(_players[0], ^"OnlyPlayer" if is_alone else ^"Player1")
	_put(_players[1], ^"Player2")
	_put(_healths[0], ^"Health1")
	_put(_healths[1], ^"Health2")
	_put(_charges[0], ^"Charge1")
	_put(_charges[1], ^"Charge2")
	_put(_finish, ^"Finish")


func _put(text: Control, place_name: NodePath) -> void:
	var place: Control = race.get_node(^"Track/HudPlaces").get_node(place_name)
	if text in _players:
		# In a wide place, name, lap and last lap are beside each other. This comes first,
		# because lines below each other would not fit into the size.
		(text as BoxContainer).vertical = place.size.x < 2.0 * place.size.y
	text.position = place.global_position
	text.size = place.size


func _get_countdown_text() -> String:
	if race.countdown_left > 0.0:
		return str(ceili(race.countdown_left))
	if race.state != Race.State.RESULTS and race.race_time < GO_SECONDS:
		return "Go!"
	return ""


func _show_player(labels: Control, car: Car, has_rivals: bool) -> void:
	var title: Label = labels.get_node(^"Title")
	title.visible = has_rivals
	title.text = "%s  %s" % [Player.get_name_of(car), _get_ordinal(standings.get_position(car))]
	labels.modulate = Player.get_color_of(car)
	# There is no lap after the last one. A finished car only rolls to a stop.
	var lap := mini(race.get_laps(car) + 1, race.lap_count)
	(labels.get_node(^"Lap") as Label).text = "Lap %d/%d" % [lap, race.lap_count]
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
	_winner.text = "Draw!" if winner.is_draw else "%s wins!" % Player.get_name_of(winner.car)
	_winner.modulate = Color.WHITE if winner.is_draw else Player.get_color_of(winner.car)
	_winner_time.text = TimeFormat.format_time(winner.total_time)
	# Without a deadline only computer cars have finished, and the race goes on.
	_time_left.text = "Finish your laps" if is_inf(race.finish_deadline) \
			else "Race ends in %d" % ceili(race.finish_deadline - race.race_time)


func _get_ordinal(position: int) -> String:
	const FIRST: Array[String] = ["1st", "2nd", "3rd"]
	return FIRST[position - 1] if position <= FIRST.size() else "%dth" % position
