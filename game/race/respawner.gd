class_name Respawner extends Node
## Gives the cars of a race their health, and puts those that have exploded back on the road.
##
## A time trial has no health, so that best times stay comparable.

## How long a car is gone after it has exploded, in seconds.
const WAIT := 1.0
## A car comes back this far behind the place where it exploded, in px along the road.
const WAY_BACK := 30.0
## But at least this far before the gate that it has to pass next, in px. A car can explode
## right at the line and be a few px past it without having crossed it.
const GATE_DISTANCE := 20.0
## Close to that place it waits for others to pass, for up to this many seconds. After that
## it also takes one farther back.
const PATIENCE := 1.0
const CLOSE_PLACES := 3

@export var race: Race

# The exploded cars, and for how many more seconds they are gone. Below 0 they wait for a
# free place.
var _wait_left: Dictionary[Car, float] = {}


func _ready() -> void:
	# The race knows its cars once it is ready, which is after its children.
	race.ready.connect(_begin)


# Being the last child of the race, this runs after all cars have moved, but before the
# gates and the standings look. The car begins to drive in the next tick.
func _physics_process(delta: float) -> void:
	for car: Car in _wait_left.keys():
		_wait_left[car] -= delta
		# Rounding errors add up, and must not cost an extra tick.
		if _wait_left[car] < 0.0 or is_zero_approx(_wait_left[car]):
			_try_to_put_back(car)


## Returns whether the cars in this race have health.
func has_health() -> bool:
	return race.get_node(^"Cars").get_child_count() > TimeTrial.CAR_COUNT


func _begin() -> void:
	if not has_health():
		return
	for car: Car in race.get_cars():
		var health := CarHealth.of(car)
		health.begin()
		health.exploded.connect(_on_exploded.bind(car))


func _on_exploded(car: Car) -> void:
	_wait_left[car] = WAIT
	add_child(Explosion.of(car))


func _try_to_put_back(car: Car) -> void:
	var line: Path2D = race.get_node(^"Track/RacingLine")
	var count := CLOSE_PLACES if _wait_left[car] > -PATIENCE else RoadPlace.COUNT
	var place := RoadPlace.find(line, _get_place(car, line), car, count)
	if is_nan(place):
		return
	_wait_left.erase(car)
	CarHealth.of(car).come_back(RoadPlace.get_transform(line, place))


## Returns where the car should come back, in px from the beginning of [param line].
func _get_place(car: Car, line: Path2D) -> float:
	var gate: Gate = race.get_node(^"Track/Gates").get_child(race.get_next_gate(car))
	var place := _get_offset(car, line)
	var to_gate := Standings.get_way_to_gate(
			place, _get_offset(gate, line), line.curve.get_baked_length())
	return place - maxf(WAY_BACK, GATE_DISTANCE - to_gate)


func _get_offset(node: Node2D, line: Path2D) -> float:
	return line.curve.get_closest_offset(line.to_local(node.global_position))
