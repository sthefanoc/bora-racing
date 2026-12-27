class_name Sighting extends RefCounted
## What a computer driver sees of a car: where it is on the road and how it moves. A player
## could see the same, so it does not include what the car's own driver is about to do.
##
## Places on the road are told by two numbers. The [b]gap[/b] is how far ahead of the
## computer's car something is along the racing line. The [b]side[/b] is how far to the left
## of that line it is. Both are in px, so behind and to the right are negative.

## It looks for the edges of the road up to this far from the line, in px.
const WIDEST_ROAD := 300.0
## The physics layer of the walls, see the project settings.
const WALLS := 1

## Tells this car from others. The same each time that it is seen.
var id := 0
## Where the car is on the line, in px from the beginning of the line.
var place := 0.0
var gap := 0.0
var side := 0.0
## Speed along the line and to the left, in px/s.
var speed := 0.0
var side_speed := 0.0
## How far the car reaches from its center along the line and to the side, in px. A car
## that stands across the road blocks more of it.
var half_length := 0.0
var half_width := 0.0
## The sides where the road ends there.
var left_edge := WIDEST_ROAD
var right_edge := -WIDEST_ROAD
## How fast the computer could be there itself, in px/s. The driver fills this in.
var own_speed := 0.0


## Looks at [param car] from [param from], a place on the line.
static func of(car: Car, line: Path2D, from: float) -> Sighting:
	var seen := Sighting.new()
	seen.id = car.get_instance_id()
	var length := line.curve.get_baked_length()
	seen.place = line.curve.get_closest_offset(line.to_local(car.global_position))
	seen.gap = wrapf(seen.place - from, -length / 2.0, length / 2.0)

	# A frame on the line there: x is the race direction and y is to the right.
	var frame := line.global_transform * line.curve.sample_baked_with_rotation(seen.place)
	seen.side = -(frame.affine_inverse() * car.global_position).y
	var velocity := frame.basis_xform_inv(car.velocity)
	seen.speed = velocity.x
	seen.side_speed = -velocity.y
	var nose := frame.basis_xform_inv(car.global_transform.x).abs()
	var half := car.get_half_size()
	seen.half_length = half.x * nose.x + half.y * nose.y
	seen.half_width = half.x * nose.y + half.y * nose.x
	return seen


## Finds [member left_edge] and [member right_edge] by looking for the walls.
func find_edges(line: Path2D) -> void:
	var frame := line.global_transform * line.curve.sample_baked_with_rotation(place)
	var space := line.get_world_2d().direct_space_state
	for direction: float in [-1.0, 1.0] as Array[float]:
		var end := frame * Vector2(0, direction * WIDEST_ROAD)
		var hit := space.intersect_ray(
				PhysicsRayQueryParameters2D.create(frame.origin, end, WALLS))
		if hit.is_empty():
			continue
		var distance := frame.origin.distance_to(hit.position)
		if direction < 0.0:
			left_edge = distance
		else:
			right_edge = -distance
