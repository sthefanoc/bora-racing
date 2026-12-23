class_name Race extends Node2D
## Runs one race: a countdown, the driving, then the results. Starting over means
## loading the scene again.
##
## [code]dev_reset[/code] (R) puts the car back on the start position, where it
## begins its current lap again. Completed laps, the state, the countdown and the
## clock stay as they are.

## Emitted after each change of [member state]. A new race is already in
## COUNTDOWN, so there is no signal for that: read [member state] instead.
signal state_changed(state: State)
## Emitted when [param car] completes a lap. [param laps] is its new total and
## [param time] the [member race_time] at which it crossed the finish line, exact
## to a fraction of a tick. Cars that finish in the same tick are reported one
## after the other, not in the order they crossed.
signal lap_completed(car: Car, laps: int, time: float)

## A race goes through these once, in this order.
enum State {
	## Cars hold still.
	COUNTDOWN,
	## Cars obey their drivers and the clock runs.
	RUNNING,
	## Cars roll to a stop and the clock stands still.
	RESULTS,
}

## Laps in a race. Nothing ends the race after them yet.
const LAP_COUNT := 3

## Length of the countdown. Set it before adding the race to the scene tree, for
## example to 0 to start driving on the first physics tick.
@export_range(0, 10, 0.5, "suffix:s") var countdown_seconds := 3.0

## Read only.
var state := State.COUNTDOWN
## Seconds until the cars may drive. Exactly 0 once the countdown is over. Read
## only.
var countdown_left := 0.0
## Seconds raced so far. Read only.
##
## The race runs before its cars and gates, so during their physics tick this
## already is the time at the end of that tick.
var race_time := 0.0

var _progress: Dictionary[Car, LapProgress] = {}

@onready var _start: Marker2D = $Track/Starts/Start1
@onready var _gates: Node2D = $Track/Gates
@onready var _cars: Node2D = $Cars
@onready var _car: Car = $Cars/Car


func _ready() -> void:
	countdown_left = maxf(countdown_seconds, 0.0)
	_update_car_controls()
	_watch_gates()
	_reset_car()


# In the physics step, which stops while the game is paused, has the same length
# at any frame rate, and is when the car may be moved safely. A parent runs before
# its children, so the cars act on a new state in this same tick.
func _physics_process(delta: float) -> void:
	# True for one tick per press, so holding the key does not pin the car.
	if Input.is_action_just_pressed(&"dev_reset"):
		_reset_car()

	if state == State.COUNTDOWN:
		if countdown_left > 0.0:
			countdown_left = maxf(countdown_left - delta, 0.0)
			# Rounding errors add up, and must not cost an extra tick.
			if is_zero_approx(countdown_left):
				countdown_left = 0.0
			return
		_change_state(State.RUNNING)
	if state == State.RUNNING:
		race_time += delta


## Returns how many laps [param car] has completed. It has to be one of the cars
## that were under Cars when the race entered the scene tree.
func get_laps(car: Car) -> int:
	return _progress[car].laps


## Ends the race: the clock stops and the cars roll to a stop. Does nothing unless
## the race is running, so calling it twice is harmless.
func end_race() -> void:
	if state == State.RUNNING:
		_change_state(State.RESULTS)


func _change_state(next: State) -> void:
	state = next
	_update_car_controls()
	state_changed.emit(state)


func _update_car_controls() -> void:
	for car: Car in _cars.get_children():
		car.controls_enabled = state == State.RUNNING


func _watch_gates() -> void:
	for car: Car in _cars.get_children():
		_progress[car] = LapProgress.new(_gates.get_child_count())
	for gate: Gate in _gates.get_children():
		gate.crossed.connect(_on_gate_crossed.bind(gate.get_index()))
		for car: Car in _progress:
			gate.watch(car)


func _on_gate_crossed(car: Car, seconds_ago: float, gate: int) -> void:
	# After the race, cars can still roll across a gate.
	if state == State.RUNNING and _progress[car].cross_gate(gate):
		lap_completed.emit(car, _progress[car].laps, race_time - seconds_ago)


func _reset_car() -> void:
	_progress[_car].restart_lap()
	_car.reset_to(_start.global_transform)
