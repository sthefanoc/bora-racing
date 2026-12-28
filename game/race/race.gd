class_name Race extends Node2D
## Runs one race: a countdown, the driving, then the results. Starting over means
## loading the scene again.
##
## The cars that race are the children of Cars when the race enters the scene tree.
## The first starts on the track's first start marker, the second on the second and
## so on. A car without a marker, or one added later, is reported as an error and
## stays parked.
##
## [code]dev_reset[/code] (R) puts every car back on its own marker, where it
## begins its current lap again. Completed laps, the state, the countdown and the
## clock stay as they are.
##
## A car finishes with its last lap. From then on it only rolls to a stop, and the
## race ends once every player has finished, or [constant FINISH_SECONDS] after the first
## one did. Computer cars neither end it nor keep it going, unless no player takes part.

## Emitted after each change of [member state]. A new race is already in
## COUNTDOWN, so there is no signal for that: read [member state] instead.
signal state_changed(state: State)
## Emitted when [param car] completes a lap. [param laps] is its new total and
## [param time] the [member race_time] at which it crossed the finish line, exact
## to a fraction of a tick. Cars that finish in the same tick are reported one
## after the other, not in the order they crossed.
signal lap_completed(car: Car, laps: int, time: float)
## Emitted once, when the race ends and right after [signal state_changed]. The
## [param results] come winner first. A car that did not finish has none.
signal results_ready(results: Array[CarResult])

## A race goes through these once, in this order.
enum State {
	## Cars hold still.
	COUNTDOWN,
	## Cars obey their drivers and the clock runs.
	RUNNING,
	## Cars roll to a stop and the clock stands still.
	RESULTS,
}

## Laps in a race, unless [member lap_count] says otherwise.
const LAP_COUNT := 3
## How long the others can still finish after the first player did. Enough for someone
## who drives at half speed, and nobody has to wait forever for one who has stopped.
const FINISH_SECONDS := 30.0

## Length of the countdown. Set it before adding the race to the scene tree, for
## example to 0 to start driving on the first physics tick.
@export_range(0, 10, 0.5, "suffix:s") var countdown_seconds := 3.0
## Laps to drive. Set it before adding the race to the scene tree.
@export_range(1, 20) var lap_count := LAP_COUNT

## Read only.
var state := State.COUNTDOWN
## Seconds until the cars may drive. Exactly 0 once the countdown is over. Read
## only.
var countdown_left := 0.0
## Seconds raced so far. Read only.
##
## The race runs before its cars and gates, so during their physics tick this
## already is the time at the end of that tick. After the race it is the exact time
## at which the last player finished, or [member finish_deadline] if one did not.
var race_time := 0.0
## The [member race_time] at which the race ends even if cars are still driving, set
## when the first player finishes. INF until then, also if a computer car has finished.
## Read only.
var finish_deadline := INF
## How a time trial compares with the best time on the track, already set when
## [signal results_ready] comes. Null in any other race and in one stopped early.
## Read only.
var best_time_attempt: BestTimes.Attempt

# These hold the cars in this race and no others.
var _progress: Dictionary[Car, LapProgress] = {}
var _results: Dictionary[Car, CarResult] = {}
var _start_markers: Dictionary[Car, Marker2D] = {}

@onready var _track: Track = $Track
@onready var _starts: Node2D = $Track/Starts
@onready var _gates: Node2D = $Track/Gates
@onready var _cars: Node2D = $Cars


func _ready() -> void:
	countdown_left = maxf(countdown_seconds, 0.0)
	_assign_start_markers()
	_cars.child_entered_tree.connect(_on_car_added)
	_update_car_controls()
	_watch_gates()
	_reset_cars()


# In the physics step, which stops while the game is paused, has the same length
# at any frame rate, and is when the car may be moved safely. A parent runs before
# its children, so the cars act on a new state in this same tick.
func _physics_process(delta: float) -> void:
	# True for one tick per press, so holding the key does not pin the car.
	if Input.is_action_just_pressed(&"dev_reset"):
		_reset_cars()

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
		if race_time >= finish_deadline:
			# After the gates, so a car that finishes in this very tick still counts.
			_end_race_if_over.call_deferred()


## Returns the cars that take part, in the order of the scene tree. A car that is
## parked for want of a start marker does not.
func get_cars() -> Array[Car]:
	return _start_markers.keys()


## Returns how many laps [param car] has completed. It has to be one of the cars
## that take part in the race.
func get_laps(car: Car) -> int:
	return _progress[car].laps


## Returns the gate [param car] has to pass next, as its place under Gates.
func get_next_gate(car: Car) -> int:
	return _progress[car].next_gate


## Returns the seconds [param car] took for each lap it has completed.
func get_lap_times(car: Car) -> Array[float]:
	return _results[car].lap_times


## Returns the results of the cars that have finished so far, winner first.
func get_finished() -> Array[CarResult]:
	var finished: Array[CarResult] = []
	for car: Car in _results:
		if _has_finished(car):
			finished.append(_results[car])
	CarResult.rank(finished)
	return finished


## Ends the race: the clock stops, the cars roll to a stop and the results go out.
## Does nothing unless the race is running, so calling it twice is harmless.
##
## The race calls this itself once every player has finished or time is up. Do not call
## it from a [signal lap_completed] handler: a car that finishes later in the same tick
## would be missing from the results.
func end_race() -> void:
	if state != State.RUNNING:
		return
	var results := get_finished()
	_change_state(State.RESULTS)
	results_ready.emit(results)


## Returns the cars that decide when the race ends: those of the players, or all of them
## if only computers drive. A car without a driver counts as a player's.
func _get_awaited_cars() -> Array[Car]:
	var players := get_cars().filter(func(car: Car) -> bool:
		# The type of a driver that has been freed cannot be asked for.
		return not (is_instance_valid(car.driver) and car.driver is ComputerDriver))
	return players if not players.is_empty() else get_cars()


func _end_race_if_over() -> void:
	if state != State.RUNNING:
		return
	if not _get_awaited_cars().all(_has_finished):
		if race_time >= finish_deadline:
			race_time = finish_deadline
			end_race()
		return
	# The clock already shows the end of this tick, a little after the finish.
	race_time = 0.0
	for result: CarResult in get_finished():
		race_time = maxf(race_time, result.total_time)
	# Here and not in end_race(), which can also stop a race early.
	# A car that was parked for want of a start marker has no result, but counts.
	if _cars.get_child_count() == TimeTrial.CAR_COUNT \
			and TimeTrial.follows_rules(_results.values()):
		best_time_attempt = BestTimes.record(_track.id, race_time)
	end_race()


func _has_finished(car: Car) -> bool:
	return _progress[car].laps >= lap_count


func _change_state(next: State) -> void:
	state = next
	_update_car_controls()
	state_changed.emit(state)


func _update_car_controls() -> void:
	for car: Car in _start_markers:
		car.controls_enabled = state == State.RUNNING and not _has_finished(car)


func _assign_start_markers() -> void:
	var places := _starts.get_child_count()
	for car: Car in _cars.get_children():
		if car.get_index() < places:
			_start_markers[car] = _starts.get_child(car.get_index())
		else:
			_park(car)
			push_error("%s stays parked: the track has start markers for only %d of the %d cars."
					% [car.name, places, _cars.get_child_count()])


# Called before the new car's first tick, so it never gets to drive.
func _on_car_added(car: Car) -> void:
	# Cars also come by here when the whole race is taken out of the tree and put back.
	if not _start_markers.has(car):
		_park(car)
		push_error("%s stays parked: add cars before the race enters the scene tree." % car.name)


# Without controls alone, a car that lies inside a wall would be pushed around.
# Turning off only its physics tick does not work for a car that is just being
# added, because Godot turns that on again when the car is ready.
func _park(car: Car) -> void:
	car.process_mode = Node.PROCESS_MODE_DISABLED


func _watch_gates() -> void:
	for car: Car in _start_markers:
		_progress[car] = LapProgress.new(_gates.get_child_count())
		_results[car] = CarResult.new(car)
	for gate: Gate in _gates.get_children():
		gate.crossed.connect(_on_gate_crossed.bind(gate.get_index()))
		for car: Car in _progress:
			gate.watch(car)


func _on_gate_crossed(car: Car, seconds_ago: float, gate: int) -> void:
	# After its last lap or the race, a car can still roll across a gate.
	if state != State.RUNNING or _has_finished(car) or not _progress[car].cross_gate(gate):
		return
	var time := race_time - seconds_ago
	_results[car].add_lap(time)
	if _has_finished(car):
		if car in _get_awaited_cars():
			# Cars that finish in the same tick do not come in the order they crossed.
			finish_deadline = minf(finish_deadline, time + FINISH_SECONDS)
		_update_car_controls()
		# Runs at the end of this tick, once every lap in it has been reported, and
		# before the next frame is drawn.
		_end_race_if_over.call_deferred()
	lap_completed.emit(car, _progress[car].laps, time)


func _reset_cars() -> void:
	for car: Car in _start_markers:
		_progress[car].restart_lap()
		car.reset_to(_start_markers[car].global_transform)
