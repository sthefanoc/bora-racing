extends GutTest
## Uses the garage with every kind of input, and checks that nothing is bought by accident
## and that it shows what the race will use. test_garage.gd covers the purchases themselves.

const ProfileTest := preload("res://tests/test_profile.gd")
const CAR_SCENE := preload("res://car/car.tscn")
const TempFolder := preload("res://tests/temp_folder.gd")
const STARTER := "starter"
const LIGHT := "lightweight"
const KIT := "grip_kit"
## The screen, and an item after a press, ignore presses for this many ticks.
const GUARD_TICKS := 32
const CONFIRM := "Press again to buy it. You will have 40 credits left"

var _temp_dir: DirAccess
var _chosen_dir: String
var _game_profile: Profile
var _profile: ProfileTest.FailingProfile


# GUT's own window lies on top of everything and would catch the clicks.
func before_all() -> void:
	(gut.get_parent() as CanvasLayer).hide()


func after_all() -> void:
	(gut.get_parent() as CanvasLayer).show()


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())
	_game_profile = Profile.current
	_profile = autofree(ProfileTest.FailingProfile.new())
	_profile.load_saved()
	Profile.current = _profile


func after_each() -> void:
	Profile.current = _game_profile
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	_close()


# --- What it shows


func test_a_new_career() -> void:
	await _open()
	assert_eq(_text("Balance"), "0 credits")
	assert_eq(_states(), ["In use", "Costs 240, 240 missing", "Costs 60, 60 missing"])
	assert_eq(_focused(), STARTER, "a press here cannot cost anything")
	_tap(KEY_DOWN)
	assert_eq(_text("Message"), "You need 240 credits more")
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "You need 240 credits more")
	assert_eq(_temp_dir.get_files().size(), 0, "looking saves nothing")


func test_states_are_told_in_words() -> void:
	_earn(299)
	await _open()
	assert_eq(_states(), ["In use", "Buy for 240", "Buy for 60"])
	Garage.buy(LIGHT)
	assert_eq(_text("Balance"), "59 credits")
	assert_eq(_states(), ["Owned, not in use", "In use", "Costs 60, 1 missing"])
	_focus(KIT)
	assert_eq(_text("Message"), "You need 1 credit more")


# The same car on the road, for every item and whatever is in use.
func test_shows_the_car_before_and_after_as_it_will_race() -> void:
	_earn(1000)
	await _open()
	for equipped: bool in [false, true]:
		for id: String in [LIGHT, KIT, STARTER, KIT]:
			_focus(id)
			var before := _rate_race_car()
			var shown := _shown_ratings()
			assert_eq(shown.map(func(pair: Array) -> int: return pair[0]), before, id)
			await _press_through()
			if id == LIGHT or id == STARTER:
				assert_ne(before, _rate_race_car(), "drives differently")
			assert_eq(shown.map(func(pair: Array) -> int: return pair[1]), _rate_race_car(), id)
	_focus(KIT)
	assert_eq(_text("Compared"), "Now, and with it")
	Garage.equip(KIT)
	assert_eq(_text("Compared"), "Now, and without it")
	_focus(STARTER)
	assert_eq(_text("Compared"), "Your car now")


func test_ratings_leave_room_and_higher_is_better() -> void:
	for car: CarModel in Catalog.CARS:
		var stats_in_race := car.get_stats(Catalog.UPGRADES)
		var ratings := CarRatings.get_ratings(stats_in_race)
		assert_eq(ratings.pop_back(), roundi(stats_in_race.max_health), "health as in the race")
		for rating: int in ratings:
			assert_between(rating, 1, 99, "raise what counts as 100 for %s" % car.id)
	var stats := Catalog.STARTER.get_stats()
	assert_eq(CarRatings.get_ratings(stats), [72, 60, 70, 43, 100] as Array[int])
	stats.wall_speed_loss = 0.5
	stats.max_speed = 9999.0
	assert_eq(CarRatings.get_ratings(stats), [100, 60, 70, 65, 100] as Array[int])


# --- Buying


func test_buying_takes_two_presses() -> void:
	_earn(100)
	await _open()
	_focus(KIT)
	assert_eq(_text("Message"), "Press to buy it")
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), CONFIRM)
	assert_eq(_states()[2], "Buy for 60?")
	assert_eq(_credits(), 100)
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "Bought! It is ready for your next race")
	assert_eq(_text("Balance"), "40 credits")
	assert_eq(_states()[2], "In use")
	assert_eq(_focused(), KIT)


func test_fast_presses_neither_buy_nor_take_off_again() -> void:
	for press: Callable in [_tap.bind(KEY_ENTER), _tap.bind(KEY_SPACE),
			_tap_button.bind(JOY_BUTTON_A), _click_item.bind(KIT)] as Array[Callable]:
		_reset_career(100)
		await _open()
		_focus(KIT)
		for tick: int in GUARD_TICKS - 4:
			press.call()
			await _run_ticks(1)
		assert_eq(_credits(), 100)
		assert_eq(_text("Message"), CONFIRM)
		await _run_ticks(GUARD_TICKS)
		for tick: int in GUARD_TICKS - 4:
			press.call()
			await _run_ticks(1)
		assert_eq(_credits(), 40, "bought once")
		assert_eq(_states()[2], "In use", "and not taken off")


func test_presses_that_opened_the_screen_do_nothing() -> void:
	_earn(100)
	for press: Callable in [_tap.bind(KEY_ENTER), _tap_button.bind(JOY_BUTTON_A),
			_click_item.bind(KIT)] as Array[Callable]:
		await _open(Catalog.get_items(), false)
		_button(KIT).grab_focus()
		for tick: int in GUARD_TICKS - 8:
			press.call()
			await _run_ticks(1)
			assert_eq(_text("Message"), "Press to buy it")
		await _run_ticks(GUARD_TICKS)
		press.call()
		assert_eq(_text("Message"), CONFIRM, "works now")


func test_a_held_key_counts_once() -> void:
	_earn(100)
	await _open()
	_focus(KIT)
	_send_key(KEY_ENTER, true)
	for tick: int in 2 * GUARD_TICKS:
		_send_key(KEY_ENTER, true, true)
		await _run_ticks(1)
	_send_key(KEY_ENTER, false)
	assert_eq(_text("Message"), CONFIRM)
	assert_eq(_credits(), 100)


func test_leaving_the_item_or_escape_cancels_the_purchase() -> void:
	_earn(100)
	await _open()
	for cancel: Callable in [_tap.bind(KEY_ESCAPE), _tap_button.bind(JOY_BUTTON_B),
			_leave_and_return.bind(KEY_UP, KEY_DOWN), _leave_and_return.bind(KEY_DOWN, KEY_UP),
			] as Array[Callable]:
		_focus(KIT)
		await _run_ticks(GUARD_TICKS)
		_tap(KEY_ENTER)
		assert_eq(_text("Message"), CONFIRM)
		cancel.call()
		assert_eq(_text("Message"), "Press to buy it")
		assert_eq(_states()[2], "Buy for 60")
		await _run_ticks(GUARD_TICKS)
		_tap(KEY_ENTER)
		assert_eq(_text("Message"), CONFIRM, "asks again")
		_tap(KEY_ESCAPE)
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	_tap(KEY_DOWN)
	assert_eq(_focused(), "Back")
	assert_eq(_text("Message"), "", "a press would leave now")
	assert_eq(_states()[2], "Buy for 60", "no longer asks")
	assert_eq(_credits(), 100)
	assert_true(_screen() is GarageScreen, "Escape did not leave")


# --- Using


func test_one_press_uses_an_item_and_one_undoes_it() -> void:
	_earn(300)
	Garage.buy(LIGHT)
	Garage.buy(KIT)
	await _open()
	assert_eq(_focused(), LIGHT, "begins on the car in use")
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "You race with this car", "nothing to do")
	_tap(KEY_UP)
	assert_eq(_text("Message"), "Press to race with this car")
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "This is your car now")
	assert_eq(_states(), ["In use", "Owned, not in use", "In use"])
	_focus(KIT)
	assert_eq(_text("Message"), "Press to take it off")
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "Taken off. You still own it")
	_tap(KEY_ENTER)
	assert_eq(_states()[2], "Owned, not in use", "a double press does not put it back on")
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "It is on your car now")
	assert_eq(_states(), ["In use", "Owned, not in use", "In use"])


# --- Trouble


func test_a_failed_save_changes_nothing_and_can_be_retried() -> void:
	_earn(100)
	await _open()
	_focus(KIT)
	_tap(KEY_ENTER)
	_profile.moves_left = 0
	for attempt: int in 2:
		await _run_ticks(GUARD_TICKS)
		_tap(KEY_ENTER)
		assert_eq(_text("Message"), "Still could not save. If this goes on, restart the game"
				if attempt == 1 else "Could not save, so nothing changed. Press again to retry")
		assert_eq(_text("Balance"), "100 credits")
		assert_eq(_states()[2], "Buy for 60")
	_profile.moves_left = 1000
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "Bought! It is ready for your next race")
	_profile.moves_left = 0
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_states()[2], "In use", "taking it off failed")
	assert_eq(_text("Message"), "Could not save, so nothing changed. Press again to retry",
			"the first failure since it worked")
	_profile.moves_left = 1000
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_states()[2], "Owned, not in use")


# It has to ask again, because the balance is another one now.
func test_a_failed_save_after_another_copy_changed_the_career() -> void:
	_earn(100)
	await _open()
	_focus(KIT)
	_tap(KEY_ENTER)
	var other: Profile = autofree(Profile.new())
	other.load_saved()
	other.add_credits(5)
	_profile.moves_left = 0
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "Could not save, so nothing changed. Press to buy it")
	assert_eq(_text("Balance"), "105 credits")
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "Press again to buy it. You will have 45 credits left")


func test_a_file_from_a_newer_version_that_appears_meanwhile() -> void:
	_earn(100)
	await _open()
	FileAccess.open(_temp_dir.get_current_dir().path_join("profile.json"),
			FileAccess.WRITE).store_string('{"version": 2}')
	_focus(KIT)
	for press: int in 3:
		_tap(KEY_ENTER)
		await _run_ticks(GUARD_TICKS)
	assert_eq(_text("Message"), "Still could not save. If this goes on, restart the game")
	assert_eq(_credits(), 100)


func test_what_another_copy_of_the_game_did() -> void:
	_earn(100)
	await _open()
	_focus(KIT)
	_tap(KEY_ENTER)
	var other: Profile = autofree(Profile.new())
	other.load_saved()
	Garage.buy(KIT, other)
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "You already own it")
	assert_eq(_text("Balance"), "40 credits")
	assert_eq(_states()[2], "In use")
	assert_eq(_focused(), KIT)

	# It spends what this one wanted to spend.
	other.add_credits(200)
	_profile.add_credits(0)
	_focus(LIGHT)
	assert_eq(_text("Balance"), "240 credits", "shown as soon as it is known")
	_tap(KEY_ENTER)
	other.spend_credits(200)
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_text("Message"), "You need 200 credits more")
	assert_eq(_focused(), LIGHT)


# The answer was given for the old balance.
func test_a_change_from_outside_asks_again_and_keeps_the_focus() -> void:
	_earn(100)
	await _open()
	_focus(KIT)
	_tap(KEY_ENTER)
	_earn(5)
	assert_eq(_focused(), KIT)
	assert_eq(_text("Balance"), "105 credits")
	assert_eq(_text("Message"), "Press to buy it")
	_focus("Back")
	_earn(5)
	assert_eq(_focused(), "Back")
	assert_eq(_text("Message"), "")


func test_an_unusable_career() -> void:
	FileAccess.open(_temp_dir.get_current_dir().path_join("profile.json"),
			FileAccess.WRITE).store_string("{")
	_profile.load_saved()
	await _open()
	assert_eq(_text("Message"), "Your career could not be loaded. Go back to try again or start over")
	assert_false(_control("Content").is_visible_in_tree())
	assert_false(_control("Balance").visible)
	for key: Key in [KEY_DOWN, KEY_UP, KEY_TAB, KEY_LEFT]:
		_tap(key)
		assert_eq(_focused(), "Back")
	assert_true(_profile.start_over())
	assert_true(_control("Content").is_visible_in_tree(), "repaired")
	_tap(KEY_DOWN)
	assert_eq(_focused(), STARTER)

	FileAccess.open(_temp_dir.get_current_dir().path_join("profile.json"),
			FileAccess.WRITE).store_string("{")
	_profile.load_saved()
	assert_eq(_focused(), "Back", "the focus must not stay on something hidden")
	_tap(KEY_ENTER)
	await _run_ticks(3)
	assert_eq(get_tree().current_scene.scene_file_path, StartScreen.CAREER_PATH)


# --- Getting around


func test_back_escape_and_b_leave() -> void:
	for leave: Callable in [_tap.bind(KEY_ESCAPE), _tap_button.bind(JOY_BUTTON_B),
			func() -> void: _click(_button("Back").get_global_rect().get_center())
			] as Array[Callable]:
		GarageScreen.open(get_tree())
		await _run_ticks(3 + GUARD_TICKS)
		assert_true(get_tree().current_scene is GarageScreen)
		leave.call()
		await _run_ticks(3)
		assert_eq(get_tree().current_scene.scene_file_path, StartScreen.CAREER_PATH)


func test_every_input_reaches_everything_with_eight_items() -> void:
	_earn(100)
	var items := _get_eight_items()
	await _open(items)
	var order: Array[String] = []
	order.assign(items.map(func(item: ShopItem) -> String: return String(item.id)) + ["Back"])
	var down := order.slice(1) + order.slice(0, 1)
	var up := order.duplicate()
	up.reverse()
	for way: Array in [
		[_tap.bind(KEY_DOWN), down], [_tap.bind(KEY_UP), up], [_tap.bind(KEY_TAB), down],
		[_tap_button.bind(JOY_BUTTON_DPAD_DOWN), down], [_tap_button.bind(JOY_BUTTON_DPAD_UP), up],
		[_push_stick.bind(JOY_AXIS_LEFT_Y, 1.0), down], [_push_stick.bind(JOY_AXIS_LEFT_Y, -1.0), up],
	] as Array[Array]:
		for expected: String in way[1]:
			(way[0] as Callable).call()
			assert_eq(_focused(), expected)
			await get_tree().process_frame
			if expected != "Back":
				_check_in_view(_button(expected))
			if expected == STARTER:
				_check_in_view(_button(STARTER).get_parent().get_child(0) as Control)
	for key: Key in [KEY_LEFT, KEY_RIGHT]:
		_tap(key)
		assert_eq(_focused(), STARTER)


func test_eight_items_fit() -> void:
	_reset_career(0)
	var items := _get_eight_items()
	await _open(items)
	assert_true(get_tree().root.get_visible_rect().encloses(_control("Panel").get_global_rect()))
	for item: ShopItem in items:
		var button := _button(String(item.id))
		var state := button.get_child(0) as Label
		var free_width := button.size.x - button.get_minimum_size().x
		assert_gt(free_width, state.get_minimum_size().x + 8.0, "%s: %s" % [item.id, state.text])


func test_works_with_the_mouse() -> void:
	_earn(100)
	await _open()
	_move_mouse(_button(LIGHT).get_global_rect().get_center(), Vector2(5, 0))
	assert_eq(_focused(), LIGHT)
	assert_eq(_text("Title2"), "Lightweight car")
	_tap(KEY_DOWN)
	_move_mouse(_button(LIGHT).get_global_rect().get_center(), Vector2.ZERO)
	assert_eq(_focused(), KIT, "a mouse that does not move changes nothing")
	_click_item(KIT)
	assert_eq(_text("Message"), CONFIRM)
	_move_mouse(_button(KIT).get_global_rect().get_center() + Vector2(3, 0), Vector2(3, 0))
	assert_eq(_text("Message"), CONFIRM, "a small move does not cancel")
	await _run_ticks(GUARD_TICKS)
	_click_item(KIT)
	assert_eq(_credits(), 40)


# --- Helpers


func _open(items := Catalog.get_items(), wait_for_guard := true) -> void:
	_close()
	var screen: GarageScreen = (load(GarageScreen.PATH) as PackedScene).instantiate()
	screen.items = items
	get_tree().root.add_child(screen)
	get_tree().current_scene = screen
	# Buttons get their place in the first frame.
	await get_tree().process_frame
	await _run_ticks(GUARD_TICKS if wait_for_guard else 1)


func _close() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


func _earn(amount: int) -> void:
	_profile.add_credits(amount)


func _reset_career(credits: int) -> void:
	_profile.change(func(career: Career) -> bool:
		career.credits = credits
		career.owned_upgrades.clear()
		career.equipped_upgrades.clear()
		return true)


func _credits() -> int:
	return _profile.get_career().credits


## As if the catalog had two more cars and three more upgrades.
func _get_eight_items() -> Array[ShopItem]:
	var items: Array[ShopItem] = []
	items.assign(Catalog.CARS)
	for i: int in 5:
		var item: ShopItem = CarModel.new() if i < 2 else Upgrade.new()
		if item is CarModel:
			(item as CarModel).stats = Catalog.STARTER.stats
		else:
			items.append_array(Catalog.UPGRADES if i == 2 else [])
		item.id = StringName("item_%d" % i)
		item.title = "Rally car number %d" % i
		item.price = 999
		items.append(item)
	return items


## Returns the ratings of a car that a race would prepare now.
func _rate_race_car() -> Array:
	var car: Car = autofree(CAR_SCENE.instantiate())
	Loadout.from_career(_profile.get_career()).apply_to(car)
	return CarRatings.get_ratings(car.stats)


## Returns the shown rating now and then for each line, from its text.
func _shown_ratings() -> Array:
	var ratings: Array = []
	var cells := _control("Ratings").get_children()
	for i: int in CarRatings.TITLES.size():
		assert_eq((cells[3 * i] as Label).text, CarRatings.TITLES[i])
		var numbers := (cells[3 * i + 2] as Label).text.split(" → ")
		ratings.append([numbers[0].to_int(), numbers[-1].to_int()])
		var bar: RatingBar = cells[3 * i + 1]
		var widths := bar.get_bars().map(func(filled: Rect2) -> int:
			return roundi(filled.size.x / bar.size.x * 100.0))
		assert_eq(widths, ratings[-1], "the bars say the same, now above and then below")
		assert_lt(bar.get_bars()[0].end.y, bar.get_bars()[1].position.y)
	return ratings


## Presses the item in focus, and once more if it asks to confirm.
func _press_through() -> void:
	_tap(KEY_ENTER)
	await _run_ticks(GUARD_TICKS)
	if _text("Message").begins_with("Press again"):
		_tap(KEY_ENTER)
		await _run_ticks(GUARD_TICKS)


func _leave_and_return(away: Key, back: Key) -> void:
	_tap(away)
	_tap(back)


func _check_in_view(control: Control) -> void:
	assert_true(_control("Scroll").get_global_rect().grow(1.0).encloses(control.get_global_rect()),
			"%s is in view" % control.name)


func _screen() -> Node:
	return get_tree().current_scene


func _control(control: String) -> Control:
	return _screen().find_child(control, true, false) as Control


func _button(button: String) -> Button:
	return _control(button) as Button


func _text(label: String) -> String:
	if label == "Title2":
		return (_screen().get_node(^"Center/Panel/Rows/Content/Details/Title") as Label).text
	return (_control(label) as Label).text


func _states() -> Array:
	return [STARTER, LIGHT, KIT].map(func(id: String) -> String:
		return (_button(id).get_child(0) as Label).text)


func _focused() -> String:
	var control := get_tree().root.gui_get_focus_owner()
	return String(control.name) if control != null else ""


func _focus(button: String) -> void:
	_button(button).grab_focus()


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _tap(key: Key) -> void:
	_send_key(key, true)
	_send_key(key, false)


func _send_key(key: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.echo = echo
	_send(event)


func _tap_button(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		_send(event)


func _push_stick(axis: JoyAxis, value: float) -> void:
	for position: float in [value, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = position
		_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click_item(id: String) -> void:
	_click(_button(id).get_global_rect().get_center())


# In the game's own coordinates, because the window has another size without a screen.
func _click(place: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = place
		event.global_position = place
		event.pressed = pressed
		get_tree().root.push_input(event, true)


func _move_mouse(place: Vector2, relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = place
	event.global_position = place
	event.relative = relative
	get_tree().root.push_input(event, true)
