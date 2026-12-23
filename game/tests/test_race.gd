extends GutTest
## Checks how the race scene is set up.


func test_car_starts_at_start1_facing_race_direction_clear_of_walls() -> void:
	var race: Node = add_child_autofree(load("res://race/race.tscn").instantiate())
	var car := race.get_node_or_null(^"Cars/Car") as Car
	assert_not_null(car, "race has Cars/Car")
	if car == null:
		return
	var start := race.get_node(^"Track/Starts/Start1") as Marker2D
	# Collision shapes can be queried after the next physics step.
	await wait_physics_frames(2)
	assert_almost_eq(car.global_position, start.global_position, Vector2(0.01, 0.01))
	assert_almost_eq(car.global_transform.x, Vector2.RIGHT, Vector2(0.001, 0.001))
	assert_false(car.test_move(car.global_transform, Vector2.ZERO), "clear of walls")
	# Room for the car's own length ahead and behind.
	for direction: float in [-1.0, 1.0]:
		assert_false(car.test_move(car.global_transform, Vector2(28 * direction, 0)))
