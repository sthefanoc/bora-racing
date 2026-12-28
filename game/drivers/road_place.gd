class_name RoadPlace
## Finds a free place on the road for a car that has to be put back there: a computer car
## that is stuck, or one that has exploded.

## If another car is in the way, it tries this many places, each this many px farther back.
const COUNT := 10
const STEP := 40.0
## A place is free if no car gets there within this many seconds.
const CLEAR_TIME := 1.0


## Returns the first free place for [param car] on [param line] at [param offset] or behind,
## in px from the beginning of the line. NAN if there is none within [param count] places.
static func find(line: Path2D, offset: float, car: Car, count := COUNT) -> float:
	for i: int in count:
		var place := fposmod(offset - i * STEP, line.curve.get_baked_length())
		if is_free(line, place, car):
			return place
	return NAN


## Returns the place [param offset] in global coordinates, facing in race direction.
static func get_transform(line: Path2D, offset: float) -> Transform2D:
	return line.global_transform * line.curve.sample_baked_with_rotation(offset)


## Returns whether [param car] would touch no other car at [param offset], also not one that
## is just coming along the road.
static func is_free(line: Path2D, offset: float, car: Car) -> bool:
	for other: Car in car.get_tree().get_nodes_in_group(&"cars"):
		if other == car:
			continue
		var seen := Sighting.of(other, line, offset)
		var room := (car.get_half_size() + other.get_half_size()).length()
		var gap_later := seen.gap + seen.speed * CLEAR_TIME
		var is_there := (minf(seen.gap, gap_later) < room and maxf(seen.gap, gap_later) > -room)
		if is_there and absf(seen.side) < room:
			return false
	return true
