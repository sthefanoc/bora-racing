extends CanvasLayer
## Shows the countdown, the race time, and one car's lap and last lap time.
##
## It only reads the race and listens to it. The labels sit on the infield of the
## test oval, where the space to the right of Player1 is kept free for a second
## player.

## How long "Go!" stays after the countdown.
const GO_SECONDS := 1.0

@export var race: Race
## The car whose laps are shown. One of the cars in [member race].
@export var car: Car

# The race time at which the current lap began.
var _lap_start := 0.0

@onready var _countdown: Label = $Countdown
@onready var _race_time: Label = $RaceTime
@onready var _lap: Label = $Player1/Lap
@onready var _last_lap: Label = $Player1/LastLap


func _ready() -> void:
	race.lap_completed.connect(_on_lap_completed)


# Runs before each drawn frame and after that frame's physics ticks, so the labels
# always show the race as it is.
func _process(_delta: float) -> void:
	_countdown.text = _get_countdown_text()
	_race_time.text = TimeFormat.format_time(race.race_time)
	# There is no lap after the last one. A finished car only rolls to a stop.
	var lap := mini(race.get_laps(car) + 1, Race.LAP_COUNT)
	_lap.text = "Lap %d/%d" % [lap, Race.LAP_COUNT]


func _get_countdown_text() -> String:
	if race.countdown_left > 0.0:
		return str(ceili(race.countdown_left))
	if race.state != Race.State.RESULTS and race.race_time < GO_SECONDS:
		return "Go!"
	return ""


func _on_lap_completed(who: Car, _laps: int, time: float) -> void:
	if who != car:
		return
	_last_lap.text = "Last %s" % TimeFormat.format_time(time - _lap_start)
	_lap_start = time
