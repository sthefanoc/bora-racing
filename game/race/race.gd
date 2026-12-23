class_name Race extends Node2D
## Runs one race: a countdown, the driving, then the results. Starting over means
## loading the scene again.
##
## [code]dev_reset[/code] (R) puts the car back on the start position. It leaves
## the state, countdown and clock alone.

## Emitted after each change of [member state]. A new race is already in
## COUNTDOWN, so there is no signal for that: read [member state] instead.
signal state_changed(state: State)

## A race goes through these once, in this order.
enum State {
	## Cars hold still.
	COUNTDOWN,
	## Cars obey their drivers and the clock runs.
	RUNNING,
	## Cars roll to a stop and the clock stands still.
	RESULTS,
}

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
## The race runs before its cars, so in a car's physics tick this already is the
## time at the end of that tick. A car that crosses a line partway through, at
## [code]fraction[/code] of the tick, does so at
## [code]race_time - (1.0 - fraction) * delta[/code].
var race_time := 0.0

@onready var _start: Marker2D = $Track/Starts/Start1
@onready var _cars: Node2D = $Cars
@onready var _car: Car = $Cars/Car


func _ready() -> void:
	countdown_left = maxf(countdown_seconds, 0.0)
	_update_car_controls()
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


func _reset_car() -> void:
	_car.reset_to(_start.global_transform)
