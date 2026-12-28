extends GutTest
## Checks that a purchase never loses credits, gives a free item or charges twice, whatever
## fails, and what the player then races with. test_profile.gd covers the saving itself.

const ProfileTest := preload("res://tests/test_profile.gd")
const CAR_SCENE := preload("res://car/car.tscn")
const TempFolder := preload("res://tests/temp_folder.gd")
const LIGHT := &"lightweight"
const KIT := &"grip_kit"
const STARTER := &"starter"
## IDs that this version of the game does not know, as if from a newer one.
const NEW_CAR := &"new_car"
const NEW_UPGRADE := &"new_upgrade"

var _temp_dir: DirAccess
var _chosen_dir: String


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_use_new_dir()


func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null


func test_a_bought_item_is_paid_and_used_at_once() -> void:
	var profile := _launch(310)
	watch_signals(profile)
	assert_eq(Garage.buy(KIT, profile), Garage.Result.DONE)
	assert_signal_emit_count(profile, "changed", 1, "all in one step")
	_check(profile, 250, [STARTER], STARTER, [KIT], [KIT])
	assert_eq(Garage.buy(LIGHT, profile), Garage.Result.DONE)
	assert_signal_emit_count(profile, "changed", 2)
	_check(profile, 10, [STARTER, LIGHT], LIGHT, [KIT], [KIT])
	_check(_launch(), 10, [STARTER, LIGHT], LIGHT, [KIT], [KIT])


func test_the_price_can_be_all_there_is_but_not_more() -> void:
	for item: ShopItem in Catalog.get_items():
		if item.price == 0:
			continue
		_use_new_dir()
		var profile := _launch(item.price - 1)
		assert_eq(Garage.buy(item.id, profile), Garage.Result.NOT_ENOUGH_CREDITS)
		_check(profile, item.price - 1, [STARTER], STARTER, [], [])
		profile.add_credits(1)
		assert_eq(Garage.buy(item.id, profile), Garage.Result.DONE)
		assert_eq(profile.get_career().credits, 0)


func test_every_refusal_changes_nothing() -> void:
	var profile := _launch(1000)
	var before := profile.get_career().to_data()
	watch_signals(profile)
	for id: StringName in [&"", NEW_CAR] as Array[StringName]:
		for request: Callable in _get_requests():
			assert_eq(request.call(id, profile), Garage.Result.UNKNOWN_ITEM, str(request))
	assert_eq(Garage.buy(STARTER, profile), Garage.Result.ALREADY_OWNED)
	assert_eq(Garage.select_car(LIGHT, profile), Garage.Result.NOT_OWNED)
	assert_eq(Garage.equip(KIT, profile), Garage.Result.NOT_OWNED)
	assert_eq(Garage.remove(KIT, profile), Garage.Result.NOT_OWNED)
	assert_eq(Garage.select_car(KIT, profile), Garage.Result.UNKNOWN_ITEM, "not a car")
	assert_eq(Garage.equip(STARTER, profile), Garage.Result.UNKNOWN_ITEM, "not an upgrade")
	assert_eq(Garage.remove(STARTER, profile), Garage.Result.UNKNOWN_ITEM, "not an upgrade")
	assert_signal_not_emitted(profile, "changed")
	assert_eq(profile.get_career().to_data(), before)
	assert_eq(_launch().get_career().to_data(), before)


func test_select_equip_and_remove() -> void:
	var profile := _launch(300)
	Garage.buy(LIGHT, profile)
	Garage.buy(KIT, profile)
	assert_eq(Garage.select_car(STARTER, profile), Garage.Result.DONE)
	_check(_launch(), 0, [STARTER, LIGHT], STARTER, [KIT], [KIT])
	assert_eq(Garage.remove(KIT, profile), Garage.Result.DONE)
	_check(_launch(), 0, [STARTER, LIGHT], STARTER, [KIT], [])
	assert_eq(Garage.equip(KIT, profile), Garage.Result.DONE)
	assert_eq(Garage.select_car(LIGHT, profile), Garage.Result.DONE)
	_check(_launch(), 0, [STARTER, LIGHT], LIGHT, [KIT], [KIT])


func test_repeated_presses_count_once() -> void:
	var profile := _launch(1000)
	watch_signals(profile)
	assert_eq(Garage.buy(KIT, profile), Garage.Result.DONE)
	for press: int in 3:
		assert_eq(Garage.buy(KIT, profile), Garage.Result.ALREADY_OWNED)
		assert_eq(Garage.equip(KIT, profile), Garage.Result.DONE, "already is")
		assert_eq(Garage.select_car(STARTER, profile), Garage.Result.DONE, "already is")
	assert_signal_emit_count(profile, "changed", 1, "nothing to save")
	_check(profile, 940, [STARTER], STARTER, [KIT], [KIT])
	for press: int in 3:
		assert_eq(Garage.remove(KIT, profile), Garage.Result.DONE)
	assert_eq(Garage.buy(KIT, profile), Garage.Result.ALREADY_OWNED, "also when not in use")
	_check(profile, 940, [STARTER], STARTER, [KIT], [])


# Neither has looked at the file since it started.
func test_two_copies_of_the_game() -> void:
	var first := _launch(300)
	var second := _launch()
	assert_eq(Garage.buy(KIT, first), Garage.Result.DONE)
	assert_eq(second.get_career().credits, 300, "still shows the old balance")
	assert_eq(Garage.buy(KIT, second), Garage.Result.ALREADY_OWNED)
	assert_eq(Garage.buy(LIGHT, second), Garage.Result.DONE)
	assert_eq(Garage.buy(LIGHT, first), Garage.Result.ALREADY_OWNED)
	assert_eq(Garage.remove(KIT, first), Garage.Result.DONE)
	assert_eq(Garage.select_car(STARTER, second), Garage.Result.DONE)
	_check(_launch(), 0, [STARTER, LIGHT], STARTER, [KIT], [])

	_use_new_dir()
	first = _launch(240)
	second = _launch()
	assert_eq(Garage.buy(LIGHT, first), Garage.Result.DONE)
	assert_eq(Garage.buy(KIT, second), Garage.Result.NOT_ENOUGH_CREDITS)
	assert_eq(second.get_career().credits, 0, "now it knows")


# After every number of steps, as if the disk failed or the game crashed there.
func test_a_request_that_cannot_be_saved_does_not_happen() -> void:
	for request: Callable in [Garage.buy, Garage.select_car, Garage.equip,
			Garage.remove] as Array[Callable]:
		var saved := 0
		for moves: int in 3:
			_use_new_dir()
			var id := _prepare(request)
			var before := _launch().get_career().to_data()
			var profile: ProfileTest.FailingProfile = autofree(ProfileTest.FailingProfile.new())
			profile.load_saved()
			profile.moves_left = moves
			var label := "%s stopped after %d" % [request.get_method(), moves]
			var result: Garage.Result = request.call(id, profile)
			if result == Garage.Result.DONE:
				saved += 1
			else:
				assert_eq(result, Garage.Result.NOT_SAVED, label)
				assert_eq(profile.get_career().to_data(), before, label)
				assert_eq(_launch().get_career().to_data(), before, label)
			profile.moves_left = 1000
			request.call(id, profile)
			assert_eq(_launch().get_career().to_data(), profile.get_career().to_data(), label)
			assert_ne(_launch().get_career().to_data(), before, "trying again works: " + label)
			if request.get_method() == &"buy":
				_check(_launch(), 40, [STARTER], STARTER, [KIT], [KIT])
		assert_eq(saved, 1, "%s fails unless all steps work" % request.get_method())


func test_an_unusable_career_is_left_alone() -> void:
	FileAccess.open(_temp_dir.get_current_dir().path_join("profile.json"),
			FileAccess.WRITE).store_string("{")
	var profile := _launch()
	for request: Callable in _get_requests():
		assert_eq(request.call(KIT, profile), Garage.Result.CAREER_UNUSABLE)


func test_offers_show_every_item_with_its_state() -> void:
	var career := Career.new()
	_check_offers(career, {STARTER: [Garage.State.IN_USE, 0],
			LIGHT: [Garage.State.TOO_EXPENSIVE, 240], KIT: [Garage.State.TOO_EXPENSIVE, 60]})
	career.credits = 60
	_check_offers(career, {STARTER: [Garage.State.IN_USE, 0],
			LIGHT: [Garage.State.TOO_EXPENSIVE, 180], KIT: [Garage.State.AVAILABLE, 0]})
	career.credits = 0
	career.owned_cars.append(LIGHT)
	career.owned_upgrades.append(KIT)
	_check_offers(career, {STARTER: [Garage.State.IN_USE, 0],
			LIGHT: [Garage.State.OWNED, 0], KIT: [Garage.State.OWNED, 0]})
	career.selected_car = LIGHT
	career.equipped_upgrades.append(KIT)
	_check_offers(career, {STARTER: [Garage.State.OWNED, 0],
			LIGHT: [Garage.State.IN_USE, 0], KIT: [Garage.State.IN_USE, 0]})
	career.selected_car = NEW_CAR
	assert_eq(Garage.get_offers(career)[0].state, Garage.State.IN_USE, "drives in its place")


func test_what_to_race_with() -> void:
	var career := Career.new()
	var loadout := Loadout.from_career(career)
	assert_same(loadout.car, Catalog.STARTER)
	assert_true(loadout.upgrades.is_empty())
	career.owned_cars.append(LIGHT)
	career.owned_upgrades.append(KIT)
	assert_same(Loadout.from_career(career).car, Catalog.STARTER, "owned is not selected")
	assert_true(Loadout.from_career(career).upgrades.is_empty(), "owned is not equipped")
	career.selected_car = LIGHT
	career.equipped_upgrades.append(KIT)
	loadout = Loadout.from_career(career)
	var car: Car = autofree(CAR_SCENE.instantiate())
	loadout.apply_to(car)
	for stats: CarStats in [loadout.get_stats(), car.stats] as Array[CarStats]:
		assert_eq(stats.id, LIGHT)
		assert_almost_eq(stats.lateral_grip, 700.0 * 1.15, 0.001)
	assert_eq((car.get_node(^"Body") as Polygon2D).polygon, Catalog.find_car(LIGHT).shape)


func test_unknown_items_are_ignored_but_kept() -> void:
	var profile := _launch(300)
	profile.change(func(career: Career) -> bool:
		career.owned_cars.append(NEW_CAR)
		career.selected_car = NEW_CAR
		career.owned_upgrades.append(NEW_UPGRADE)
		career.equipped_upgrades.append(NEW_UPGRADE)
		return true)
	var loadout := Loadout.from_career(profile.get_career())
	assert_same(loadout.car, Catalog.STARTER)
	assert_true(loadout.upgrades.is_empty())
	assert_eq(Garage.select_car(NEW_CAR, profile), Garage.Result.UNKNOWN_ITEM)
	assert_eq(Garage.remove(NEW_UPGRADE, profile), Garage.Result.UNKNOWN_ITEM)
	assert_eq(Garage.buy(KIT, profile), Garage.Result.DONE)
	_check(_launch(), 240, [STARTER, NEW_CAR], NEW_CAR, [NEW_UPGRADE, KIT], [NEW_UPGRADE, KIT])
	assert_eq(Loadout.from_career(profile.get_career()).upgrades.size(), 1)
	# The starter already drives in its place, but now the player has chosen it.
	assert_eq(Garage.select_car(STARTER, profile), Garage.Result.DONE)
	_check(_launch(), 240, [STARTER, NEW_CAR], STARTER, [NEW_UPGRADE, KIT], [NEW_UPGRADE, KIT])
	assert_eq(Garage.remove(KIT, profile), Garage.Result.DONE)
	_check(_launch(), 240, [STARTER, NEW_CAR], STARTER, [NEW_UPGRADE, KIT], [NEW_UPGRADE])


func _get_requests() -> Array[Callable]:
	return [Garage.buy, Garage.select_car, Garage.equip, Garage.remove]


## Saves a career in which [param request] has something to change, and returns the ID of
## the item to call it with.
func _prepare(request: Callable) -> StringName:
	var profile := _launch(100)
	match request.get_method():
		&"select_car":
			profile.add_credits(200)
			Garage.buy(LIGHT, profile)
			return STARTER
		&"equip":
			Garage.buy(KIT, profile)
			Garage.remove(KIT, profile)
		&"remove":
			Garage.buy(KIT, profile)
	return KIT


func _check(profile: Profile, credits: int, cars: Array[StringName], selected: StringName,
		upgrades: Array[StringName], equipped: Array[StringName]) -> void:
	var career := profile.get_career()
	assert_eq(career.credits, credits)
	assert_eq(career.owned_cars, cars)
	assert_eq(career.selected_car, selected)
	assert_eq(career.owned_upgrades, upgrades)
	assert_eq(career.equipped_upgrades, equipped)


func _check_offers(career: Career, expected: Dictionary) -> void:
	var offers := {}
	for offer: Garage.Offer in Garage.get_offers(career):
		assert_same(offer.item, Catalog.find_item(offer.item.id))
		offers[offer.item.id] = [offer.state, offer.missing_credits]
	assert_eq(offers, expected)


## A freshly started copy of the game, as far as the career goes.
func _launch(earned := 0) -> Profile:
	var profile: Profile = autofree(Profile.new())
	profile.load_saved()
	if earned > 0:
		profile.add_credits(earned)
	return profile


func _use_new_dir() -> void:
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())
