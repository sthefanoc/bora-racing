extends GutTest
## Checks which careers are possible, and that nothing gets lost on the way to JSON and
## back. test_profile.gd covers saving.


func test_a_new_career() -> void:
	var career := Career.new()
	assert_eq(career.credits, 0)
	assert_eq(career.owned_cars, [&"starter"] as Array[StringName])
	assert_eq(career.selected_car, &"starter")
	assert_true(career.owned_upgrades.is_empty() and career.equipped_upgrades.is_empty())
	assert_true(career.unlocked_events.is_empty() and career.finished_events.is_empty())
	assert_true(Career.is_valid(career.to_data()))


func test_everything_survives_json() -> void:
	var data: Dictionary = JSON.parse_string(JSON.stringify(_full()))
	assert_true(Career.is_valid(data))
	var career := Career.from_data(data)
	assert_eq(career.to_data(), _full())
	assert_eq(career.credits, 340)
	assert_eq(career.equipped_upgrades[&"light"], [&"grip_kit"] as Array[StringName])


func test_a_copy_shares_nothing() -> void:
	var career := Career.from_data(_full())
	var other := career.copy()
	other.credits = 1
	other.owned_cars.append(&"other")
	other.owned_upgrades.clear()
	other.equipped_upgrades[&"light"].clear()
	other.equipped_upgrades[&"other"] = []
	other.unlocked_events.clear()
	other.finished_events.clear()
	assert_eq(career.to_data(), _full())


func test_credits_stay_between_nothing_and_the_most() -> void:
	var career := Career.new()
	assert_true(career.add_credits(100))
	assert_false(career.spend_credits(101))
	assert_false(career.spend_credits(-1))
	assert_false(career.add_credits(-1))
	assert_eq(career.credits, 100)
	assert_true(career.spend_credits(60))
	assert_eq(career.credits, 40)
	assert_true(career.spend_credits(40))
	assert_eq(career.credits, 0)
	assert_true(career.add_credits(Career.MOST_CREDITS - 1))
	assert_eq(career.credits, 999_998)
	assert_true(career.add_credits(9223372036854775807), "does not overflow")
	assert_eq(career.credits, 999_999)


func test_only_uses_what_the_game_knows() -> void:
	var career := Career.from_data(_full())
	career.selected_car = &"light"
	assert_eq(career.get_car_to_drive([&"starter", &"light"]), &"light")
	assert_eq(career.get_car_to_drive([&"starter"]), &"starter")
	assert_eq(career.get_upgrades_to_use(&"starter", [&"grip_kit"]), [&"grip_kit"] as Array[StringName])
	assert_eq(career.get_upgrades_to_use(&"starter", []), [] as Array[StringName])
	assert_eq(career.get_upgrades_to_use(&"unknown", [&"grip_kit"]), [] as Array[StringName])


func test_possible_values() -> void:
	for change: Array in [
		["credits", 0.0], ["credits", 999999.0], ["owned_upgrades", ["grip_kit", "pulse_gun", "new"]],
		["equipped_upgrades", {}], ["equipped_upgrades", {"starter": []}],
		["unlocked_events", []], ["finished_events", ["from_a_newer_version"]],
	] as Array[Array]:
		assert_true(Career.is_valid(_with(change[0] as String, change[1])), str(change))


func test_impossible_values() -> void:
	for value: Variant in [-1.0, 0.5, 1000000.0, 1e300, INF, NAN, "5", null, true, [], {}]:
		assert_false(Career.is_valid(_with("credits", value)), "credits: %s" % [value])
	for key: String in ["owned_cars", "owned_upgrades", "unlocked_events", "finished_events"]:
		var good: Array = _full()[key]
		for value: Variant in [null, 1.0, "starter", {}, good + [""], good + [null], good + [1.0],
				good + [[]], good + ["São Paulo"], good + [good[0]]]:
			assert_false(Career.is_valid(_with(key, value)), "%s: %s" % [key, value])
	for value: Variant in [null, 1.0, "", "not_owned", ["starter"], {}]:
		assert_false(Career.is_valid(_with("selected_car", value)), "selected: %s" % [value])
	for value: Variant in [null, 1.0, "starter", ["starter"], {"not_owned": []}, {"starter": null},
			{"starter": ["not_owned"]}, {"starter": "grip_kit"}, {"starter": [1.0]},
			{"starter": ["grip_kit", "grip_kit"]}]:
		assert_false(Career.is_valid(_with("equipped_upgrades", value)), "equipped: %s" % [value])
	assert_false(Career.is_valid(_with("owned_cars", [])))
	var without_starter := _with("owned_cars", ["light"])
	without_starter["selected_car"] = "light"
	without_starter["equipped_upgrades"] = {}
	assert_false(Career.is_valid(without_starter))


func test_every_value_is_needed() -> void:
	for key: String in _full():
		var data := _full()
		data.erase(key)
		assert_false(Career.is_valid(data), "without %s" % key)


func _with(key: String, value: Variant) -> Dictionary:
	var data := _full()
	data[key] = value
	return data


func _full() -> Dictionary:
	return {
		"credits": 340,
		"owned_cars": ["starter", "light"],
		"owned_upgrades": ["grip_kit", "pulse_gun"],
		"selected_car": "starter",
		"equipped_upgrades": {"starter": ["pulse_gun", "grip_kit"], "light": ["grip_kit"]},
		"unlocked_events": ["rio_2", "rio_3"],
		"finished_events": ["rio_1", "rio_2"],
	}
