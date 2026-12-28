extends GutTest
## Checks the track contract from docs/architecture.md on every track scene and
## on the track placed in the race.

const TRACKS := "res://tracks"
const CAR_SIZE := Vector2(28, 14)
## Free space around each car on the start, in px.
const START_ROOM := 5.0


func test_every_track_scene_follows_the_contract() -> void:
	var checked := 0
	var ids: Array[StringName] = []
	for file in ResourceLoader.list_directory(TRACKS):
		if file.get_extension() == "tscn":
			var track := _add_scene(TRACKS.path_join(file))
			await _check_contract(track, file)
			var id: StringName = track.get(&"id")
			assert_false(id in ids, "%s has an ID of its own: %s" % [file, id])
			ids.append(id)
			checked += 1
			# The walls of one would block the start of the next.
			track.free()
	assert_gt(checked, 0, "found track scenes")


# Changing it would lose the best times that players have saved.
func test_the_test_oval_keeps_its_id() -> void:
	assert_eq(_add_scene("res://tracks/test_oval.tscn").get(&"id"), &"test_oval")


func test_race_contains_a_track() -> void:
	var race := _add_scene("res://race/race.tscn")
	await _check_contract(race.get_node_or_null(^"Track"), "race.tscn")


func _add_scene(path: String) -> Node:
	return add_child_autofree((load(path) as PackedScene).instantiate())


func _check_contract(track: Node, label: String) -> void:
	assert_is(track, Track, label)
	if track == null:
		return
	assert_eq(track.name, &"Track", label)
	var id: String = track.get(&"id")
	assert_true(id != "" and id == id.to_snake_case(), "%s has a snake_case ID: %s" % [label, id])
	assert_is(track.get_node_or_null(^"Gates"), Node2D, label)

	var walls := track.get_node_or_null(^"Walls") as StaticBody2D
	assert_not_null(walls, "%s has Walls" % label)
	if walls != null:
		assert_eq(walls.collision_layer, 1, "%s walls are on layer 1 only" % label)

	var line := track.get_node_or_null(^"RacingLine") as Path2D
	assert_not_null(line, "%s has RacingLine" % label)
	var start := track.get_node_or_null(^"Starts/Start1") as Marker2D
	assert_not_null(start, "%s has Start1" % label)
	if line == null or start == null:
		return

	var curve := line.curve
	var last := curve.point_count - 1
	assert_almost_eq(
		curve.get_point_position(0), curve.get_point_position(last), Vector2.ONE * 0.1,
		"%s racing line is closed" % label
	)
	var offset := curve.get_closest_offset(line.to_local(start.global_position))
	var direction := line.global_transform.basis_xform(curve.sample_baked_with_rotation(offset).x)
	assert_gt(
		start.global_transform.x.dot(direction.normalized()), 0.99,
		"%s start faces race direction" % label
	)
	await _check_gates(track, line, start, label)
	_check_starts(track, line, label)
	_check_strips(track, line, label)


## Gates are in race order from the start marker, at most half a lap apart, reach
## both walls and end with the finish line, which is just ahead of the start.
func _check_gates(track: Track, line: Path2D, start: Marker2D, label: String) -> void:
	# New collision shapes can be queried after the next physics step.
	await wait_physics_frames(2)
	var curve := line.curve
	var length := curve.get_baked_length()
	var start_offset := curve.get_closest_offset(line.to_local(start.global_position))
	var gates := track.get_node(^"Gates").get_children()
	assert_gt(gates.size(), 1, "%s has a checkpoint and a finish line" % label)
	var last_distance := 0.0
	# A lap begins at the finish line, so that is the gate before the first one.
	var last_offset := curve.get_closest_offset(
			line.to_local((gates[-1] as Node2D).global_position))
	for i: int in gates.size():
		var gate := gates[i] as Gate
		var gate_label := "%s %s" % [label, gates[i].name]
		assert_not_null(gate, "%s is a Gate" % gate_label)
		if gate == null:
			continue
		var is_last := i == gates.size() - 1
		assert_eq(gate.is_finish, is_last, "%s: only the last gate is the finish" % gate_label)

		var center := line.to_local(gate.global_position)
		var offset := curve.get_closest_offset(center)
		assert_lt(curve.sample_baked(offset).distance_to(center), 2.0, "%s is on the line" % gate_label)
		var forward := line.global_transform.basis_xform(curve.sample_baked_with_rotation(offset).x)
		assert_gt(gate.global_transform.x.dot(forward.normalized()), 0.99,
				"%s faces race direction" % gate_label)
		for side: float in [-1.0, 1.0]:
			var end := gate.to_global(Vector2(0, side * gate.width / 2))
			var beyond := gate.to_global(Vector2(0, side * (gate.width / 2 + 3)))
			var inside := gate.to_global(Vector2(0, side * (gate.width / 2 - 3)))
			assert_true(_is_wall(track, beyond), "%s reaches the wall at %s" % [gate_label, end])
			assert_false(_is_wall(track, inside), "%s ends at the wall at %s" % [gate_label, end])

		# With a longer gap, turning around would be the shorter way to the next gate.
		assert_lte(fposmod(offset - last_offset, length), length / 2,
				"%s is at most half a lap after the gate before it" % gate_label)
		last_offset = offset

		# The finish line is crossed right after the start and again after a lap.
		var distance := fposmod(offset - start_offset, length)
		if is_last:
			assert_between(distance, 20.0, 60.0, "%s is just ahead of the start" % gate_label)
			distance += length
		assert_gt(distance, last_distance, "%s comes after the gate before it" % gate_label)
		last_distance = distance


## Every start marker is just behind the finish line and faces race direction, with
## room for a car between the walls and the other cars. Needs the collision shapes
## that _check_gates() waits for.
func _check_starts(track: Track, line: Path2D, label: String) -> void:
	var curve := line.curve
	var length := curve.get_baked_length()
	var starts := track.get_node(^"Starts").get_children()
	var finish: Gate = track.get_node(^"Gates").get_child(-1)
	var finish_offset := curve.get_closest_offset(line.to_local(finish.global_position))
	var car := Rect2(-CAR_SIZE / 2, CAR_SIZE).grow(START_ROOM / 2)
	var corners := PackedVector2Array([
		car.position, Vector2(car.end.x, car.position.y), car.end, Vector2(car.position.x, car.end.y),
	])
	var places: Array[PackedVector2Array] = []
	for i: int in starts.size():
		var start := starts[i] as Marker2D
		var start_label := "%s Start%d" % [label, i + 1]
		assert_not_null(start, "%s is a Marker2D" % start_label)
		if start == null:
			continue
		assert_eq(start.name, StringName("Start%d" % (i + 1)), "%s: markers are in order" % label)
		var offset := curve.get_closest_offset(line.to_local(start.global_position))
		var forward := line.global_transform.basis_xform(curve.sample_baked_with_rotation(offset).x)
		assert_gt(start.global_transform.x.dot(forward.normalized()), 0.99,
				"%s faces race direction" % start_label)
		assert_between(fposmod(finish_offset - offset, length), 20.0, 60.0,
				"%s is just behind the finish line" % start_label)

		var place := start.global_transform * corners
		for corner: Vector2 in place:
			assert_false(_is_wall(track, corner), "%s is clear of the walls" % start_label)
		for other: int in places.size():
			assert_eq(Geometry2D.intersect_polygons(place, places[other]).size(), 0,
					"%s is clear of Start%d" % [start_label, other + 1])
		places.append(place)


## There is at least one charging strip, at the outside of the road: whoever drives along the
## middle does not touch it, and nobody gets past it outside.
func _check_strips(track: Track, line: Path2D, label: String) -> void:
	var strips := track.get_node_or_null(^"Strips") as Node2D
	assert_not_null(strips, "%s has Strips" % label)
	if strips == null:
		return
	assert_false(strips.visible, "%s: only a race with charges shows them" % label)
	assert_gt(strips.get_child_count(), 0, "%s has a strip" % label)
	var curve := line.curve
	for strip: ChargingStrip in strips.get_children():
		var strip_label := "%s %s" % [label, strip.name]
		var center := line.to_local(strip.global_position)
		var offset := curve.get_closest_offset(center)
		var forward := line.global_transform.basis_xform(curve.sample_baked_with_rotation(offset).x)
		assert_gt(strip.global_transform.x.dot(forward.normalized()), 0.99,
				"%s faces race direction" % strip_label)
		var beside := curve.sample_baked(offset).distance_to(center)
		var half := strip.width / 2.0
		assert_gte(beside - half, 9.5, "%s: the middle of the road is free" % strip_label)
		var outward := signf(strip.to_local(line.to_global(curve.sample_baked(offset))).y) * -1.0
		assert_true(_is_wall(track, strip.to_global(Vector2(0, outward * half))),
				"%s reaches the wall" % strip_label)
		var paint := half - ChargingStrip.REACH
		for corner: Vector2 in [Vector2(-22, -paint), Vector2(22, -paint), Vector2(22, paint),
				Vector2(-22, paint)] as Array[Vector2]:
			assert_false(_is_wall(track, strip.to_global(corner)),
					"%s is painted on the road only" % strip_label)


func _is_wall(track: Track, point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = 1
	return not track.get_world_2d().direct_space_state.intersect_point(query).is_empty()
