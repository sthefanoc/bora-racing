class_name Standings extends Node
## Who is ahead. The only place that knows the positions during a race.
##
## Every car still has some way to drive to the end of its last lap, through each
## gate it has to pass on the way. The less is left, the better the position. Cars
## that have finished come first, with the position of their [CarResult].
##
## The way is measured along the track's racing line. The track builds its road
## around that line and never lets it overlap, so the closest point of the line is
## always on the piece of road the car is on, also where another one runs beside it.

## A car takes over a position once it is this far ahead, in px. Cars closer
## together keep their order, so that it does not flicker when they drive side by
## side. A car is 28 px long.
const LEAD := 10.0
## A gate and the closest point of the racing line can disagree by a few px about
## whether a car has passed. Up to this many px past a gate that did not report the
## car, it still counts as just before it and not as a whole lap away.
const GATE_TOLERANCE := 10.0

@export var race: Race
@export var track: Track

# Unfinished cars, first one first.
var _order: Array[Car] = []
var _positions: Dictionary[Car, int] = {}
# True until a car first gets ahead.
var _is_level := true

# Way along the racing line, in px, from its beginning to each gate.
var _gate_offsets: Array[float] = []
var _length := 0.0

@onready var _line: Path2D = track.get_node(^"RacingLine")


func _ready() -> void:
	# After the gates (2), so that a crossing counts in the tick it happens.
	process_physics_priority = 3
	_length = _line.curve.get_baked_length()
	for gate: Gate in track.get_node(^"Gates").get_children():
		_gate_offsets.append(_get_offset(gate))


func _physics_process(_delta: float) -> void:
	# The cars still roll after the race, but nobody gains a position any more.
	if race.state != Race.State.RESULTS:
		_update()


## Returns the position of [param car], 1 for the first. Cars that are level at the
## start are all first, until one gets ahead. After that only cars that finish in a
## draw share a position. Stays as it was when the race ends.
func get_position(car: Car) -> int:
	return _positions.get(car, 1)


## Returns how far it is from [param place] to the next gate at [param gate], both in px from
## the beginning of a closed line with this [param length]. A little below 0 for a car that is
## just past a gate that did not report it.
static func get_way_to_gate(place: float, gate: float, length: float) -> float:
	return fposmod(gate - place + GATE_TOLERANCE, length) - GATE_TOLERANCE


func _update() -> void:
	if _order.is_empty() and _positions.is_empty():
		_order = race.get_cars()

	var finished := race.get_finished()
	for result: CarResult in finished:
		_order.erase(result.car)
		_positions[result.car] = result.position

	var left: Dictionary[Car, float] = {}
	for car: Car in _order:
		left[car] = _get_distance_left(car)
	# Each car moves up in front of the first one that it is clearly ahead of.
	for i: int in _order.size():
		var car := _order[i]
		for place: int in i:
			if left[car] < left[_order[place]] - LEAD:
				_order.remove_at(i)
				_order.insert(place, car)
				break

	if _is_level and not left.is_empty():
		var gap: float = left.values().max() - left.values().min()
		_is_level = finished.is_empty() and gap <= LEAD
	for i: int in _order.size():
		_positions[_order[i]] = 1 if _is_level else finished.size() + i + 1


## Returns how far [param car] still has to drive to the end of the race, in px,
## passing every gate that is missing.
func _get_distance_left(car: Car) -> float:
	var next_gate := _gate_offsets[race.get_next_gate(car)]
	var to_gate := get_way_to_gate(_get_offset(car), next_gate, _length)
	# Nothing is left behind the finish line, which is the last gate.
	var gate_to_finish := fposmod(_gate_offsets[-1] - next_gate, _length)
	return to_gate + gate_to_finish + (race.lap_count - 1 - race.get_laps(car)) * _length


func _get_offset(node: Node2D) -> float:
	return _line.curve.get_closest_offset(_line.to_local(node.global_position))
