class_name CarResult extends RefCounted
## How one car did in a race. [Race] fills it in and hands it over at the end.

## Cars whose times are at most this many seconds apart share their position.
## Cars side by side can differ by rounding errors, which stay below a millionth of
## a second at top speed.
const DRAW_TOLERANCE := 0.00001

var car: Car
## 1 for the winner. Cars that draw share a position and the ones after them skip
## as many, as in 1, 1, 3.
var position := 0
## True if another car has the same [member position].
var is_draw := false
## The [member Race.race_time] at which the car finished, in seconds.
var total_time := 0.0
## Seconds for each lap, in order. They add up to [member total_time].
var lap_times: Array[float] = []


func _init(of_car: Car) -> void:
	car = of_car


## Adds a lap that ended at [param race_time].
func add_lap(race_time: float) -> void:
	lap_times.append(race_time - total_time)
	total_time = race_time


## Sorts [param results], fastest first, and sets each position and draw. Cars that
## draw can come in any order.
static func rank(results: Array[CarResult]) -> void:
	results.sort_custom(func(a: CarResult, b: CarResult) -> bool:
		return a.total_time < b.total_time)
	# The fastest car in the current position. Comparing with the previous car
	# instead would let a row of small gaps add up to one big draw.
	var first: CarResult = null
	for i: int in results.size():
		var result := results[i]
		result.is_draw = first != null and result.total_time - first.total_time <= DRAW_TOLERANCE
		if result.is_draw:
			first.is_draw = true
			result.position = first.position
		else:
			first = result
			result.position = i + 1
