class_name LapProgress extends RefCounted
## Counts one car's laps. A lap is every gate in order, ending with the finish.
##
## Gates are numbered from 0 in race order and the last one is the finish line.
## Report only crossings in race direction.

## Emitted when the car passes the gate it had to pass next.
signal gate_passed(gate: int)
## Emitted after [signal gate_passed] when that gate was the finish line.
## [param total] is the number of laps completed so far.
signal lap_completed(total: int)

## Completed laps.
var laps := 0
## The gate the car has to pass next. It starts with the first checkpoint, so the
## finish line just ahead of the start does not count.
var next_gate := 0

var _gate_count: int


func _init(gate_count: int) -> void:
	_gate_count = gate_count


## Call when the car crosses [param gate]. Returns true if that completes a lap.
## Any gate other than [member next_gate] is ignored, so a driver who skipped one
## can go back to it or pass it on the next time around.
func cross_gate(gate: int) -> bool:
	if gate != next_gate:
		return false
	next_gate = (gate + 1) % _gate_count
	var is_lap := next_gate == 0
	if is_lap:
		laps += 1
	gate_passed.emit(gate)
	if is_lap:
		lap_completed.emit(laps)
	return is_lap


## Call when the car is put back on the start. Completed laps stay, but the current
## one begins again, or a reset just before the finish would be a shortcut.
func restart_lap() -> void:
	next_gate = 0
