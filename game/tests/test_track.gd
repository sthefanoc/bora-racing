extends GutTest
## Checks the track contract from docs/architecture.md on every track scene and
## on the track placed in the race.

const TRACKS := "res://tracks"


func test_every_track_scene_follows_the_contract() -> void:
	var checked := 0
	for file in ResourceLoader.list_directory(TRACKS):
		if file.get_extension() == "tscn":
			await _check_contract(_add_scene(TRACKS.path_join(file)), file)
			checked += 1
	assert_gt(checked, 0, "found track scenes")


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


## Gates are in race order from the start marker, reach both walls and end with
## the finish line, which is just ahead of the start.
func _check_gates(track: Track, line: Path2D, start: Marker2D, label: String) -> void:
	# New collision shapes can be queried after the next physics step.
	await wait_physics_frames(2)
	var curve := line.curve
	var length := curve.get_baked_length()
	var start_offset := curve.get_closest_offset(line.to_local(start.global_position))
	var gates := track.get_node(^"Gates").get_children()
	assert_gt(gates.size(), 1, "%s has a checkpoint and a finish line" % label)
	var last_distance := 0.0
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

		# The finish line is crossed right after the start and again after a lap.
		var distance := fposmod(offset - start_offset, length)
		if is_last:
			assert_between(distance, 20.0, 60.0, "%s is just ahead of the start" % gate_label)
			distance += length
		assert_gt(distance, last_distance, "%s comes after the gate before it" % gate_label)
		last_distance = distance


func _is_wall(track: Track, point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = 1
	return not track.get_world_2d().direct_space_state.intersect_point(query).is_empty()
