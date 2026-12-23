extends GutTest
## Checks the track contract from docs/architecture.md on every track scene and
## on the track placed in the race.

const TRACKS := "res://tracks"


func test_every_track_scene_follows_the_contract() -> void:
	var checked := 0
	for file in ResourceLoader.list_directory(TRACKS):
		if file.get_extension() == "tscn":
			_check_contract(_add_scene(TRACKS.path_join(file)), file)
			checked += 1
	assert_gt(checked, 0, "found track scenes")


func test_race_contains_a_track() -> void:
	var race := _add_scene("res://race/race.tscn")
	_check_contract(race.get_node_or_null(^"Track"), "race.tscn")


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
