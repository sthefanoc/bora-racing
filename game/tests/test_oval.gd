extends GutTest
## Drives a car-sized body around the test oval to check its walls.

const VIEW := Rect2(0, 0, 1280, 720)
const CAR_SIZE := Vector2(28, 14)
const TOP_SPEED := 360.0
const WALL_LAYER := 1

var _track: Track
var _curve: Curve2D


func before_each() -> void:
	_track = add_child_autofree(load("res://tracks/test_oval.tscn").instantiate())
	_curve = (_track.get_node(^"RacingLine") as Path2D).curve
	# New collision shapes can be queried after the next physics step.
	await wait_physics_frames(2)


func test_whole_road_fits_the_view_with_a_margin() -> void:
	for offset in range(0, int(_curve.get_baked_length()), 5):
		for side: float in [-1.0, 1.0]:
			var edge := _beside_line(offset, side * _track.road_width / 2)
			if not VIEW.grow(-15).has_point(edge):
				fail_test("road edge at %s is too close to the view edge" % edge)
				return
	pass_test("road fits")


func test_walls_start_at_the_road_edge_without_gaps() -> void:
	var half := _track.road_width / 2
	var wrong: Array[String] = []
	for offset in range(0, int(_curve.get_baked_length())):
		for side: float in [-1.0, 1.0]:
			if _is_wall(_beside_line(offset, side * (half - 2))):
				wrong.append("wall on the road at %d, side %d" % [offset, side])
			# Several depths, so a thin wall fails too.
			for depth: float in [2.0, 8.0, 14.0, 20.0]:
				if not _is_wall(_beside_line(offset, side * (half + depth))):
					wrong.append("gap %d px deep at %d, side %d" % [depth, offset, side])
	assert_eq(wrong, [] as Array[String])


func test_start_is_clear_of_walls() -> void:
	var start := _track.get_node(^"Starts/Start1") as Marker2D
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = CAR_SIZE * 2
	query.shape = shape
	query.transform = start.global_transform
	query.collision_mask = WALL_LAYER
	assert_eq(_space().intersect_shape(query), [] as Array[Dictionary])


func test_car_cannot_tunnel_through_walls() -> void:
	var cars: Array[CharacterBody2D] = []
	for offset in range(0, int(_curve.get_baked_length()), 40):
		for direction in 16:
			var car := _add_car(_curve.sample_baked(offset), direction * TAU / 16)
			# Half of them hit sideways, where the body is thinnest.
			car.velocity = Vector2.from_angle(direction * TAU / 16) * TOP_SPEED
			if (offset / 40) % 2 == 1:
				car.rotation += PI / 2
			cars.append(car)
	for tick in 90:
		await get_tree().physics_frame
		for car in cars:
			var velocity := car.velocity
			car.move_and_slide()
			car.velocity = velocity
	var escaped := cars.filter(func(car: CharacterBody2D) -> bool:
		return _distance_to_line(car.position) > _track.road_width / 2)
	assert_eq(escaped.size(), 0, "of %d cars" % cars.size())


func test_car_slides_along_walls_without_snagging() -> void:
	for side: float in [-1.0, 1.0]:
		for race_direction: float in [1.0, -1.0]:
			for push_degrees: float in [5.0, 15.0, 30.0]:
				await _check_slide(side, race_direction, deg_to_rad(push_degrees))


## Follows one wall for a whole lap while steering into it by a fixed angle.
func _check_slide(side: float, race_direction: float, push: float) -> void:
	var label := "side %d, direction %d, push %d°" % [side, race_direction, roundi(rad_to_deg(push))]
	var length := _curve.get_baked_length()
	var car := _add_car(_beside_line(0, side * (_track.road_width / 2 - 20)), 0)
	var travelled := 0.0
	var slowest := INF
	var slowest_at := Vector2.ZERO
	var offset := 0.0
	var ticks_on_wall := 0
	var ticks := 0
	while travelled <= length and ticks < 900:
		await get_tree().physics_frame
		var along := _curve.sample_baked_with_rotation(offset).x * race_direction
		car.rotation = along.angle() + push * side * race_direction
		car.velocity = car.transform.x * TOP_SPEED
		var before := car.position
		car.move_and_slide()
		ticks += 1
		if car.get_slide_collision_count() > 0:
			ticks_on_wall += 1
		var step := car.position.distance_to(before)
		if ticks > 30 and step < slowest:
			slowest = step
			slowest_at = car.position
		var next := _curve.get_closest_offset(car.position)
		travelled += wrapf(next - offset, -length / 2, length / 2) * race_direction
		offset = next
	car.queue_free()
	assert_gt(travelled, length, "%s completes a lap" % label)
	assert_gt(ticks_on_wall, ticks / 2, "%s stays against the wall" % label)
	# Turning around the tip of the island costs up to a quarter of a step. A
	# snag stops the car almost completely.
	assert_gt(slowest, TOP_SPEED / 60 * 0.6, "%s snags at %s" % [label, slowest_at])
	gut.p("%s: %d of %d ticks on the wall, slowest %.2f px" % [
		label, ticks_on_wall, ticks, slowest,
	])


func _add_car(at: Vector2, angle: float) -> CharacterBody2D:
	var car := CharacterBody2D.new()
	car.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	car.collision_layer = 0
	car.collision_mask = WALL_LAYER
	car.position = at
	car.rotation = angle
	var shape := RectangleShape2D.new()
	shape.size = CAR_SIZE
	var collision := CollisionShape2D.new()
	collision.shape = shape
	car.add_child(collision)
	return add_child_autofree(car)


## A point beside the racing line. Positive distances are to the right.
func _beside_line(offset: float, distance: float) -> Vector2:
	return _curve.sample_baked_with_rotation(offset, true) * Vector2(0, distance)


func _distance_to_line(point: Vector2) -> float:
	return point.distance_to(_curve.get_closest_point(point))


func _is_wall(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = WALL_LAYER
	return not _space().intersect_point(query, 1).is_empty()


func _space() -> PhysicsDirectSpaceState2D:
	return _track.get_world_2d().direct_space_state
