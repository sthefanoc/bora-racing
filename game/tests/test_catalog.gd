extends GutTest
## Checks what the garage offers, and that fitting upgrades never changes a shared resource.
## test_garage_cars.gd drives the cars.

const CAR_SCENE := preload("res://car/car.tscn")
const PLAYER := preload("res://race/player_2.tres")
const KIT: Upgrade = preload("res://garage/grip_kit.tres")
const LIGHTWEIGHT: CarModel = preload("res://garage/lightweight_car.tres")
const COLLISION_SIZE := Vector2(28, 14)


func test_every_item_has_its_own_id_and_a_text() -> void:
	var ids: Array[StringName] = []
	for item: ShopItem in _get_items():
		assert_does_not_have(ids, item.id)
		ids.append(item.id)
		assert_eq(String(item.id), String(item.id).to_snake_case())
		assert_ne(item.id, &"")
		assert_ne(item.title, "")
		assert_true(item.description.ends_with("."), item.description)


# The prices of the design. A save knows only the IDs, so those must stay.
func test_ids_and_prices_are_the_agreed_ones() -> void:
	var prices: Dictionary[StringName, int] = {}
	for item: ShopItem in _get_items():
		prices[item.id] = item.price
	assert_eq(prices, {&"starter": 0, &"lightweight": 240, &"grip_kit": 60}
			as Dictionary[StringName, int])


func test_finds_every_item_by_its_id_and_nothing_else() -> void:
	for car: CarModel in Catalog.CARS:
		assert_same(Catalog.find_car(car.id), car)
		assert_null(Catalog.find_upgrade(car.id))
	for upgrade: Upgrade in Catalog.UPGRADES:
		assert_same(Catalog.find_upgrade(upgrade.id), upgrade)
		assert_null(Catalog.find_car(upgrade.id))
	for id: StringName in [&"", &"no_such_item"]:
		assert_null(Catalog.find_car(id))
		assert_null(Catalog.find_upgrade(id))
		assert_null(Catalog.find_item(id))
	for item: ShopItem in Catalog.get_items():
		assert_same(Catalog.find_item(item.id), item)
	assert_eq(Catalog.get_items().size(), Catalog.CARS.size() + Catalog.UPGRADES.size())


func test_the_free_starter_is_the_car_of_the_other_modes() -> void:
	assert_has(Catalog.CARS, Catalog.STARTER)
	assert_same(Catalog.STARTER.stats, TimeTrial.STATS)
	var car: Car = autofree(CAR_SCENE.instantiate())
	assert_eq(Catalog.STARTER.shape, (car.get_node(^"Body") as Polygon2D).polygon)


# Also cars and upgrades that are added later.
func test_every_car_with_all_upgrades_has_sensible_stats() -> void:
	for car: CarModel in Catalog.CARS:
		assert_eq(car.stats.id, car.id)
		for upgrades: Array[Upgrade] in [[] as Array[Upgrade], Catalog.UPGRADES]:
			var stats := car.get_stats(upgrades)
			for field: String in _get_limits():
				var limits := _get_limits()[field]
				assert_between(stats.get(field) as float, limits.x, limits.y,
						"%s of %s" % [field, car.id])
			assert_lt(stats.wall_speed_loss, 1.0, "a stopped car could not steer away")


func test_upgrades_only_name_numbers_that_exist() -> void:
	for upgrade: Upgrade in Catalog.UPGRADES:
		assert_gt(upgrade.factors.size(), 0)
		for field: StringName in upgrade.factors:
			assert_has(_get_limits(), String(field))


func test_get_stats_gives_a_copy_and_leaves_the_shared_file_alone() -> void:
	for car: CarModel in Catalog.CARS:
		var before := _get_values(car.stats)
		for upgrades: Array[Upgrade] in [[] as Array[Upgrade], [KIT] as Array[Upgrade]]:
			var stats := car.get_stats(upgrades)
			assert_not_same(stats, car.stats)
			assert_not_same(stats, car.get_stats(upgrades), "a new one every time")
			stats.max_speed = 1.0
		assert_eq(_get_values(car.stats), before)
		assert_eq(_get_values(car.get_stats()), before, "nothing fitted, nothing changed")


func test_the_grip_kit_changes_only_the_grip() -> void:
	for car: CarModel in Catalog.CARS:
		var expected := _get_values(car.stats)
		expected["lateral_grip"] *= 1.15
		assert_eq(_get_values(car.get_stats([KIT])), expected)
		assert_eq(_get_values(car.get_stats([KIT, KIT])), expected, "bought once, fitted once")


func test_an_unknown_upgrade_does_nothing() -> void:
	var stats := LIGHTWEIGHT.get_stats([null, KIT, Catalog.find_upgrade(&"no_such_item")])
	assert_eq(_get_values(stats), _get_values(LIGHTWEIGHT.get_stats([KIT])))


# The lap times and races in the pull request belong to these numbers. After changing one,
# compare the cars again: the test in test_garage_cars.gd notices only clear differences.
func test_the_lightweight_car_differs_from_the_starter_only_in_these_numbers() -> void:
	var expected := _get_values(Catalog.STARTER.stats)
	expected["id"] = &"lightweight"
	expected["max_speed"] = 350.0
	expected["acceleration"] = 320.0
	expected["steer_rate"] = 4.0
	expected["wall_speed_loss"] = 0.9
	expected["max_health"] = 70.0
	assert_eq(_get_values(LIGHTWEIGHT.stats), expected)


func test_another_upgrade_needs_only_data() -> void:
	var tuning := Upgrade.new()
	tuning.factors = {&"max_speed": 1.1, &"acceleration": 0.5, &"lateral_grip": 2.0}
	for upgrades: Array[Upgrade] in [
			[KIT, tuning] as Array[Upgrade], [tuning, KIT] as Array[Upgrade]]:
		var stats := Catalog.STARTER.get_stats(upgrades)
		assert_almost_eq(stats.max_speed, 396.0, 0.001)
		assert_almost_eq(stats.acceleration, 120.0, 0.001)
		assert_almost_eq(stats.lateral_grip, 1610.0, 0.001)
		assert_eq(stats.brake_deceleration, 480.0)


# The owner approved how the starter turns. The kit must not feel like another car.
func test_the_grip_kit_changes_the_turning_gradually() -> void:
	for car: CarModel in Catalog.CARS:
		var stats := car.get_stats([KIT])
		var last_gain := 1.0
		for speed: float in range(1, int(car.stats.max_speed) + 1):
			var gain := stats.get_turn_rate(speed, 1.0) / car.stats.get_turn_rate(speed, 1.0)
			assert_between(gain, last_gain - 0.0001, last_gain + 0.01, "%.0f px/s" % speed)
			if speed <= car.stats.lateral_grip / car.stats.steer_rate:
				assert_almost_eq(gain, 1.0, 0.0001, "slow turns stay the same")
			last_gain = gain
		assert_almost_eq(last_gain, 1.15, 0.0001, "15% tighter at full speed")


func test_an_upgraded_car_never_counts_as_a_time_trial() -> void:
	var car: Car = autofree(CAR_SCENE.instantiate())
	var result := CarResult.new(car)
	result.lap_times.assign([8.0, 8.0, 8.0])
	assert_true(TimeTrial.follows_rules([result]), "the standard car does")
	for upgrades: Array[Upgrade] in [[] as Array[Upgrade], [KIT] as Array[Upgrade]]:
		for model: CarModel in Catalog.CARS:
			model.apply_to(car, upgrades)
			assert_false(TimeTrial.follows_rules([result]), "%s with %s" % [model.id, upgrades])


func test_apply_to_changes_the_car_but_not_whose_it_is() -> void:
	var car: Car = CAR_SCENE.instantiate()
	var driver := Driver.new()
	car.add_child(driver)
	car.driver = driver
	(car.get_node(^"PlayerMarker") as PlayerMarker).player = PLAYER
	LIGHTWEIGHT.apply_to(car, [KIT])
	add_child_autofree(car)
	var body: Polygon2D = car.get_node(^"Body")
	assert_eq(_get_values(car.stats), _get_values(LIGHTWEIGHT.get_stats([KIT])))
	assert_eq(body.polygon, LIGHTWEIGHT.shape)
	assert_eq((car.get_node(^"Outline") as Line2D).points, LIGHTWEIGHT.shape)
	assert_eq(body.color, PLAYER.color)
	assert_same(car.driver, driver)
	assert_eq(car.get_half_size() * 2.0, COLLISION_SIZE)
	Catalog.STARTER.apply_to(car)
	assert_eq(body.polygon, Catalog.STARTER.shape, "and back")


func test_every_shape_fills_the_collision_box_and_looks_different() -> void:
	var shapes: Array[PackedVector2Array] = []
	for car: CarModel in Catalog.CARS:
		var box := Rect2(car.shape[0], Vector2.ZERO)
		for point: Vector2 in car.shape:
			box = box.expand(point)
		assert_eq(box, Rect2(-COLLISION_SIZE / 2.0, COLLISION_SIZE), String(car.id))
		assert_gt(Geometry2D.triangulate_polygon(car.shape).size(), 0, "can be drawn")
		assert_lt(_get_width_at(car.shape, box.end.x), _get_width_at(car.shape, box.position.x),
				"%s is narrower at the front, so players see where it points" % car.id)
		assert_does_not_have(shapes, car.shape)
		shapes.append(car.shape)


## Returns how wide the shape is at its end at [param x], in px.
func _get_width_at(shape: PackedVector2Array, x: float) -> float:
	var ends: Array[float] = []
	for point: Vector2 in shape:
		if point.x == x:
			ends.append(point.y)
	return ends.max() - ends.min()


func _get_items() -> Array[ShopItem]:
	var items: Array[ShopItem] = []
	items.assign(Catalog.CARS)
	items.append_array(Catalog.UPGRADES)
	return items


## Returns the lowest and the highest value that the inspector allows, for each number.
func _get_limits() -> Dictionary[String, Vector2]:
	var limits: Dictionary[String, Vector2] = {}
	for property: Dictionary in Catalog.STARTER.stats.get_property_list():
		if property["type"] == TYPE_FLOAT and property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var hint := (property["hint_string"] as String).split(",")
			limits[property["name"]] = Vector2(hint[0].to_float(), hint[1].to_float())
	return limits


func _get_values(stats: CarStats) -> Dictionary:
	var values := {"id": stats.id}
	for field: String in _get_limits():
		values[field] = stats.get(field)
	return values
