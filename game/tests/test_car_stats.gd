extends GutTest
## Checks the starter car's numbers, that cars leave the shared file alone, and that the
## speeds worked out for bends fit the turning rule.

const CAR_SCENE := preload("res://car/car.tscn")
# The owner approved these in the handling drive of 2026-12-23. The other car tests
# use their own fixed_stats.tres.
const STARTER_VALUES: Dictionary[StringName, Variant] = {
	&"id": &"starter",
	&"max_speed": 360.0,
	&"reverse_speed": 100.0,
	&"acceleration": 240.0,
	&"reverse_acceleration": 240.0,
	&"coast_drag": 200.0,
	&"brake_deceleration": 480.0,
	&"steer_rate": 3.5,
	&"steer_full_speed": 100.0,
	&"lateral_grip": 700.0,
	&"wall_speed_loss": 0.8,
	# A starting value, approved on 2026-12-28.
	&"max_health": 100.0,
}


func test_starter_values_are_the_ones_the_owner_approved() -> void:
	var stats := load("res://car/starter_stats.tres") as CarStats
	for field in STARTER_VALUES:
		assert_eq(
			stats.get(field), STARTER_VALUES[field],
			"%s is owner-approved: change it here only after the owner approves a new value" % field
		)


func test_every_number_has_an_inspector_range_that_holds_the_starter_value() -> void:
	var stats := load("res://car/starter_stats.tres") as CarStats
	var checked := 0
	for property in stats.get_property_list():
		if property["type"] != TYPE_FLOAT or not property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var field: String = property["name"]
		assert_eq(property["hint"], PROPERTY_HINT_RANGE, field)
		var limits: PackedStringArray = (property["hint_string"] as String).split(",")
		assert_between(stats.get(field) as float, limits[0].to_float(), limits[1].to_float(), field)
		checked += 1
	assert_eq(checked, STARTER_VALUES.size() - 1, "all fields except id")


func test_cars_share_the_starter_stats_and_leave_them_unchanged() -> void:
	var first: Car = CAR_SCENE.instantiate()
	var second: Car = CAR_SCENE.instantiate()
	# Before the cars enter the tree, to notice a change made in _ready().
	var before := first.stats.duplicate() as CarStats
	add_child_autofree(first)
	add_child_autofree(second)
	assert_same(first.stats, second.stats)
	first.throttle = 1.0
	first.steer = 1.0
	await wait_physics_frames(10)
	first.reset_to(Transform2D(0.0, Vector2(100, 100)))
	await wait_physics_frames(2)
	for field in STARTER_VALUES:
		assert_eq(first.stats.get(field), before.get(field), field)


# Computer drivers rely on this. The numbers come from the turning rule itself, by trying
# every speed, so it also fails if only one of the functions changes.
func test_bend_speeds_fit_the_turning_rule() -> void:
	# Steering rate, full steering speed and grip. In the last one grip limits the car
	# before the steering is at full strength.
	for numbers: Array in [[3.5, 100.0, 700.0], [2.0, 150.0, 3000.0], [4.0, 200.0, 400.0]]:
		var stats := CarStats.new()
		stats.steer_rate = numbers[0]
		stats.steer_full_speed = numbers[1]
		stats.lateral_grip = numbers[2]
		var tightest := INF
		for speed: int in range(1, 1000):
			tightest = minf(tightest, speed / stats.get_turn_rate(speed, 1.0))
		for radius: float in [tightest / 2.0, tightest * 1.01, 60.0, 120.0, 300.0]:
			var fastest := 0
			for speed: int in range(1, 1000):
				if speed / stats.get_turn_rate(speed, 1.0) <= maxf(radius, tightest) + 0.001:
					fastest = speed
			if fastest < 999:
				assert_almost_eq(stats.get_bend_speed(1.0 / radius), float(fastest), 1.01,
						"radius %.0f with %s" % [radius, numbers])
		assert_almost_eq(stats.get_bend_speed(1.0), stats.get_tightest_turn_speed(), 0.001)
		assert_eq(stats.get_bend_speed(0.0), INF, "straight on")
