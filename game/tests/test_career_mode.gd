extends GutTest
## Plays the career from the start screen and checks that every finished race pays once,
## whatever the player presses and whenever saving fails.

const SCREEN := StartScreen.CAREER_PATH
const RACE_MODES: Array[String] = [
	StartScreen.RACE_PATH, StartScreen.TIME_TRIAL_PATH, StartScreen.VERSUS_PATH,
]
const LIGHTWEIGHT: CarModel = preload("res://garage/lightweight_car.tres")
const GRIP_KIT: Upgrade = preload("res://garage/grip_kit.tres")
const TempFolder := preload("res://tests/temp_folder.gd")
## Menus ignore presses for this many ticks after opening.
const GUARD_TICKS := 32
## Longer than five laps on any layout.
const TICK_LIMIT := 7200
## Something in the place of the file that a save writes first, so that saving fails.
const BLOCKER := "profile.new.json"

var _temp_dir: DirAccess
var _chosen_dir: String
var _has_controller := false
var _is_gamepad: Callable


## Drives like a computer, but counts as a player, for whom the race waits.
class Pilot extends Driver:
	var computer := ComputerDriver.new()

	func drive(car: Car) -> void:
		computer.drive(car)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			computer.free()


# GUT's own window lies on top of everything and would catch the clicks.
func before_all() -> void:
	(gut.get_parent() as CanvasLayer).hide()


func after_all() -> void:
	(gut.get_parent() as CanvasLayer).show()


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_is_gamepad = Controllers.current.is_gamepad
	Controllers.current.is_gamepad = func(_device: int) -> bool: return true
	_use_new_saves()


# These are global, so they would leak into the next test.
func after_each() -> void:
	if _has_controller:
		_plug(false)
	Controllers.current.is_gamepad = _is_gamepad
	get_tree().paused = false
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null
	Profile.current.load_saved()
	DifficultySettings.load_saved()
	var scene := get_tree().current_scene
	if scene != null:
		get_tree().root.remove_child(scene)
		scene.free()


# --- The events


func test_the_events_fit_together() -> void:
	var ids: Array[StringName] = []
	var unlocked: Array[StringName] = []
	for cup: CareerCup in CareerEvents.CUPS:
		assert_true(String(cup.id).is_valid_ascii_identifier(), cup.title)
		assert_ne(cup.title, "")
		assert_eq(cup.events.size(), 3, "a cup has three events")
		var cornering := 0.0
		for event: CareerEvent in cup.events:
			assert_true(String(event.id).is_valid_ascii_identifier(), event.title)
			assert_false(event.id in ids, "%s has an ID of its own" % event.id)
			ids.append(event.id)
			assert_ne(event.title, "")
			assert_eq(event.prizes, [100, 60] as Array[int])
			assert_gt(event.level.cornering, cornering, "the computer gets better")
			cornering = event.level.cornering
			if event.unlocks != &"":
				unlocked.append(event.unlocks)
				assert_not_null(CareerEvents.find_event(event.unlocks), event.unlocks)
	for id: StringName in ids:
		assert_ne(CareerEvents.find_event(id).is_open_from_start, id in unlocked,
				"%s opens in one way" % id)
	assert_true(CareerEvents.CUPS[0].events[0].is_open_from_start)
	assert_eq(_event(1).get_prize(3), 0, "no prize for third place")


func test_every_event_sets_up_its_race() -> void:
	DifficultySettings.choose_next()
	assert_eq(DifficultySettings.get_level().title, "Hard")
	var tracks: Array[StringName] = [&"test_oval", &"switchback", &"test_oval"]
	var laps: Array[int] = [3, 3, 5]
	var levels: Array[String] = ["Easy", "Normal", "Hard"]
	for i: int in 3:
		CareerRace.open(get_tree(), _event(i + 1))
		var race := await _expect_race(i + 1)
		for again: bool in [false, true]:
			if again:
				RaceRestart.restart(get_tree())
				race = await _expect_race(i + 1)
			var track: Track = race.get_node(^"Track")
			assert_eq(track.id, tracks[i])
			assert_eq(race.find_children("*", "Track", false, false).size(), 1)
			assert_eq((race.get_node(^"Standings") as Standings).track, track)
			assert_eq(race.lap_count, laps[i])
			assert_eq(_skill(race).level.title, levels[i])
			var computer := race.get_cars()[1]
			var driver: ComputerDriver = computer.driver
			assert_eq(driver.racing_line, track.get_node(^"RacingLine") as Path2D)
			assert_eq(driver.gates, track.get_node(^"Gates") as Node2D)
			assert_eq(computer.stats, TimeTrial.STATS, "the standard starter car")
			await _run_ticks(1)
			assert_eq((race.get_node(^"HUD/Player1/Lap") as Label).text, "Lap 1/%d" % laps[i])
	assert_eq(DifficultySettings.get_level().title, "Hard", "the choice for single races stays")


func test_the_player_drives_the_car_and_upgrades_of_the_career() -> void:
	var tried: Array[Array] = [
		[&"starter", [], Catalog.STARTER, []],
		[&"lightweight", [&"grip_kit"], LIGHTWEIGHT, [GRIP_KIT]],
		[&"flying_car", [&"wings", &"grip_kit"], Catalog.STARTER, [GRIP_KIT]],
	]
	for entry: Array in tried:
		assert_eq(Profile.current.change(func(career: Career) -> bool:
			if entry[0] not in career.owned_cars:
				career.owned_cars.append(entry[0])
			career.selected_car = entry[0]
			career.owned_upgrades.assign(entry[1] as Array)
			career.equipped_upgrades.assign(entry[1] as Array)
			return true), Profile.ChangeResult.SAVED)
		CareerRace.open(get_tree(), _event(1))
		var race := await _expect_race(1)
		var car := race.get_cars()[0]
		var model: CarModel = entry[2]
		var upgrades: Array[Upgrade] = []
		upgrades.assign(entry[3] as Array)
		var expected := model.get_stats(upgrades)
		for property: StringName in [&"id", &"max_speed", &"acceleration", &"lateral_grip"]:
			assert_eq(car.stats.get(property), expected.get(property),
					"%s of %s" % [property, entry[0]])
		assert_eq((car.get_node(^"Body") as Polygon2D).polygon, model.shape)
		assert_eq(car.driver.get(&"action_prefix"), "p1")
		assert_eq(race.get_cars()[1].stats, TimeTrial.STATS, "the computer has the starter")


# --- The whole cup


# One time each: only the keyboard, or only a controller. The player loses the first event
# and wins the others, and starts the game again after each.
func test_the_whole_cup_with_the_keyboard_or_a_controller() -> void:
	for with_controller: bool in [false, true]:
		_use_new_saves()
		if with_controller:
			_plug(true)
		var balance := 0
		for number: int in [1, 2, 3]:
			await _open(StartScreen.PATH)
			assert_eq(_focused(), "Career", "the first choice")
			_accept()
			await _expect_scene(SCREEN)
			await _run_ticks(GUARD_TICKS)
			assert_eq(_focused(), "practice_%d" % number, "the next one to finish")
			assert_eq(_label("Balance"), "Balance: %d credits" % balance)
			for i: int in 3:
				assert_eq(_event_button(i + 1).disabled, i + 1 > number)
				assert_eq(_status(i + 1), "Finished" if i + 1 < number
						else "Open" if i + 1 == number else "Locked")
			_accept()
			var race := await _expect_race(number)
			assert_eq(Controllers.current.is_in_use(1), with_controller)
			await _finish(race, number > 1)
			balance += 100 if number > 1 else 60
			assert_eq(_result("Title"), ["Computer wins!", "Player 1 wins!",
					"You won the Practice Cup!"][number - 1])
			var prize := "Prize: %d credits. Balance: %d" % [100 if number > 1 else 60, balance]
			assert_eq(_result("Reward"), prize + ["\nUnlocked: Switchback",
					"\nUnlocked: Practice Final", ""][number - 1])
			var cells := race.get_node(^"ResultsScreen/Center/Panel/Rows/Times").get_children()
			assert_eq((cells[7] as Label).text, "5/5" if number == 3 else "3/3")
			assert_eq(_result("Level"), ["First Laps. Level: Easy", "Switchback. Level: Normal",
					"Practice Final. Level: Hard"][number - 1])
			assert_eq(_focused(), ["RaceAgain", "Next", "Menu"][number - 1])
			_relaunch()
			assert_eq(_career().credits, balance)
		assert_eq(_career().completed_cups, [&"practice_cup"] as Array[StringName])
		await _run_ticks(GUARD_TICKS)
		_accept()
		await _expect_scene(SCREEN)
		assert_eq((_rows().get_node(^"Cups").get_child(0) as Label).text, "Practice Cup: won!")
		for number: int in [1, 2, 3]:
			assert_eq(_status(number), "Finished")


# With the keyboard and with a controller, from the results and from the career screen.
func test_a_prize_buys_an_upgrade_for_the_next_race() -> void:
	for with_controller: bool in [false, true]:
		for from_results: bool in [true, false]:
			_use_new_saves()
			if with_controller:
				_plug(true)
			await _open(SCREEN)
			await _run_ticks(GUARD_TICKS)
			_accept()
			var race := await _expect_race(1)
			var grip := race.get_cars()[0].stats.lateral_grip
			await _finish(race, true)
			await _run_ticks(GUARD_TICKS)
			_move(SIDE_BOTTOM)
			_move(SIDE_RIGHT)
			if not from_results:
				_move(SIDE_RIGHT)
				assert_eq(_focused(), "Menu")
				_accept()
				await _expect_scene(SCREEN)
				await _run_ticks(GUARD_TICKS)
				_move(SIDE_BOTTOM)
			assert_eq(_focused(), "Garage")
			_accept()
			await _expect_scene(GarageScreen.PATH)
			await _run_ticks(GUARD_TICKS)
			assert_eq(_label("Balance"), "100 credits")
			_move(SIDE_BOTTOM)
			_move(SIDE_BOTTOM)
			assert_eq(_focused(), "grip_kit")
			# Ask, buy, take off and put on again.
			for equipped: int in [0, 1, 0, 1]:
				_accept()
				assert_eq(_career().equipped_upgrades.size(), equipped)
				await _run_ticks(GUARD_TICKS)
			_cancel()
			await _expect_scene(SCREEN)
			assert_eq(_label("Balance"), "Balance: 40 credits")
			assert_eq(_focused(), "practice_2", "one press to the next race")
			await _run_ticks(GUARD_TICKS)
			_accept()
			race = await _expect_race(2)
			assert_almost_eq(race.get_cars()[0].stats.lateral_grip, grip * 1.15, 0.01)
			assert_eq(race.get_cars()[1].stats, TimeTrial.STATS, "the computer has the starter")
			_relaunch()
			assert_eq(_career().equipped_upgrades, [&"grip_kit"] as Array[StringName])
			assert_eq(_career().credits, 40)
		if with_controller:
			_plug(false)


# A slip on the way in or out neither buys anything nor starts a race.
func test_double_presses_around_the_garage_do_nothing_more() -> void:
	Profile.current.add_credits(500)
	for with_mouse: bool in [false, true]:
		await _open(SCREEN)
		await _run_ticks(GUARD_TICKS)
		var press := _click_at.bind(_garage_button().get_global_rect().get_center()) \
				if with_mouse else _tap.bind(KEY_ENTER)
		_garage_button().grab_focus()
		for scene: String in [GarageScreen.PATH, SCREEN]:
			press.call()
			await _expect_scene(scene)
			for tick: int in 20:
				press.call()
				await _run_ticks(1)
			assert_eq(get_tree().current_scene.scene_file_path, scene)
			assert_eq(_career().credits, 500)
			await _run_ticks(GUARD_TICKS)
			if scene == GarageScreen.PATH:
				var back: Button = _rows().get_node(^"Back")
				back.grab_focus()
				if with_mouse:
					press = _click_at.bind(back.get_global_rect().get_center())


# From one event to the next without leaving, with cars that really drive.
func test_automated_players_race_through_the_cup() -> void:
	CareerRace.open(get_tree(), _event(1))
	for number: int in [1, 2, 3]:
		var race := await _expect_race(number)
		var pilot := Pilot.new()
		var player := race.get_cars()[0]
		pilot.computer.racing_line = race.get_node(^"Track/RacingLine")
		pilot.computer.gates = race.get_node(^"Track/Gates")
		pilot.computer.random_seed = 1
		player.add_child(pilot)
		player.driver = pilot
		for tick: int in TICK_LIMIT:
			await get_tree().physics_frame
			if race.state == Race.State.RESULTS:
				break
		assert_eq(race.state, Race.State.RESULTS, "finished %d" % number)
		assert_eq(race.get_lap_times(player).size(), race.lap_count)
		await _run_ticks(GUARD_TICKS)
		assert_eq(_career().finished_events.size(), number)
		if number < 3:
			_results_button("Next").grab_focus()
			_tap(KEY_ENTER)
	assert_between(_career().credits, 180, 300)


func test_losing_the_final_does_not_win_the_cup() -> void:
	CareerRace.open(get_tree(), _event(3))
	await _finish(await _expect_race(3), false)
	assert_eq(_result("Title"), "Computer wins!")
	assert_eq(_focused(), "RaceAgain")
	assert_false(_results_button("Next").visible, "nothing comes after it")
	assert_eq(_career().completed_cups, [] as Array[StringName])
	assert_eq(_career().finished_events, [&"practice_3"] as Array[StringName])
	# With the events before it finished too, the final is the one to try again.
	Profile.current.change(func(career: Career) -> bool:
		career.finished_events.append_array([&"practice_1", &"practice_2"])
		return true)
	await _open(SCREEN)
	assert_eq(_focused(), "practice_3")


# As it will be with a second cup. Any other event opens the next one for the loser too.
func test_only_the_winner_of_a_cup_opens_what_comes_after_it() -> void:
	var final := _event(3)
	final.unlocks = &"practice_2"
	var unlocks: Array[bool] = []
	for wins: bool in [false, true, true]:
		CareerRace.open(get_tree(), final)
		await _finish(await _expect_race(3), wins)
		unlocks.append(_result("Reward").contains("Unlocked"))
		assert_eq(CareerEvents.is_open(_event(2), _career()), wins)
		assert_eq(_results_button("Next").visible, wins)
	assert_eq(_career().completed_cups, [&"practice_cup"] as Array[StringName], "won once")
	assert_eq(unlocks, [false, true, false] as Array[bool], "says so")
	final.unlocks = &""


# Like the Rio cup, which comes when some have already won the first one.
func test_an_event_that_is_added_later_is_open_to_those_who_earned_it() -> void:
	var added := CareerEvent.new()
	added.id = &"added_later"
	var career := Career.new()
	for case: Array in [[_event(1), career.finished_events, &"practice_1"],
			[_event(3), career.completed_cups, &"practice_cup"]] as Array[Array]:
		var before: CareerEvent = case[0]
		var unlocks := before.unlocks
		before.unlocks = added.id
		# Finished, but not won.
		career.finished_events.append(&"practice_3")
		assert_false(CareerEvents.is_open(added, career), before.title)
		(case[1] as Array[StringName]).append(case[2])
		assert_true(CareerEvents.is_open(added, career), before.title)
		before.unlocks = unlocks
		assert_false(CareerEvents.is_open(added, career), "nothing leads there")
		career.finished_events.clear()


# --- Paying once


func test_every_race_pays_again_but_unlocks_once() -> void:
	CareerRace.open(get_tree(), _event(1))
	var race := await _expect_race(1)
	for count: int in [1, 2, 3]:
		await _finish(race, true)
		assert_eq(_career().credits, 100 * count)
		assert_eq(_result("Reward").contains("Unlocked"), count == 1)
		assert_eq(_focused(), "Next", "still there")
		# Again and again, also while the screen still ignores presses.
		_results_button("RaceAgain").grab_focus()
		for tick: int in GUARD_TICKS + 5:
			if is_instance_valid(race) and race.is_inside_tree():
				_tap(KEY_ENTER)
				_tap(KEY_ENTER)
				await _run_ticks(1)
		race = await _expect_race(1)
		assert_eq(_career().credits, 100 * count)
	assert_eq(_career().finished_events, [&"practice_1"] as Array[StringName])


func test_nothing_more_happens_after_the_finish() -> void:
	CareerRace.open(get_tree(), _event(1))
	var race := await _expect_race(1)
	await _finish(race, true)
	# Pausing, cars that still roll across the line and a second end.
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	_report_laps(race, race.get_cars()[0])
	race.end_race()
	await _run_ticks(3)
	assert_eq(_career().credits, 100)
	# Out through the pause panel.
	_tap(KEY_ESCAPE)
	_tap(KEY_UP)
	assert_eq(_focused(), "Menu")
	assert_eq((race.get_node(^"PausePanel/Center/Panel/Buttons/Menu") as Button).text, "Career")
	_tap(KEY_ENTER)
	await _expect_scene(SCREEN)
	assert_false(get_tree().paused)
	assert_eq(_career().credits, 100)


func test_leaving_before_the_finish_pays_nothing() -> void:
	for way: String in ["Restart", "Menu", "early end", "computer finished"]:
		CareerRace.open(get_tree(), _event(1))
		var race := await _expect_race(1)
		await _start_driving(race)
		_report_laps(race, race.get_cars()[1])
		await _run_ticks(1)
		if way == "early end":
			race.end_race()
			await _run_ticks(1)
			assert_false(_results_button("Next").visible)
			assert_false(_results_button("Retry").visible)
			assert_eq(_focused(), "RaceAgain")
		elif way != "computer finished":
			_tap(KEY_ESCAPE)
			(race.get_node("PausePanel/Center/Panel/Buttons/" + way) as Button).grab_focus()
			_tap(KEY_ENTER)
			await _run_ticks(5)
			assert_false(is_instance_valid(race))
		assert_eq(_files(), [] as Array[String], way)


# The old race still reports at the end of that tick, when nobody can see its results.
func test_restarting_in_the_tick_of_the_finish_pays_nothing() -> void:
	CareerRace.open(get_tree(), _event(1))
	var race := await _expect_race(1)
	await _start_driving(race)
	var last_lap := race.lap_count
	race.lap_completed.connect(func(_car: Car, laps: int, _time: float) -> void:
		if laps == last_lap:
			RaceRestart.restart(get_tree()))
	_report_laps(race, race.get_cars()[0])
	await _run_ticks(3)
	await _expect_race(1)
	assert_eq(_files(), [] as Array[String])


func test_other_modes_never_pay() -> void:
	for mode: String in RACE_MODES:
		await _open(mode)
		var race: Race = get_tree().current_scene
		await _finish(race, true)
		assert_eq(race.state, Race.State.RESULTS)
		assert_false("profile.json" in _files(), mode)
		assert_eq(_career().credits, 0)


# --- When saving fails


func test_a_prize_that_cannot_be_saved_can_be_tried_again() -> void:
	CareerRace.open(get_tree(), _event(1))
	var race := await _expect_race(1)
	_temp_dir.make_dir(BLOCKER)
	await _finish(race, true)
	var failure := "Could not save your prize of 100 credits.\nIf you leave now, it is lost."
	for i: int in 3:
		assert_eq(_result("Reward"), failure)
		assert_eq(_focused(), "Retry")
		assert_false(_results_button("Next").visible, "not unlocked")
		assert_false(_results_button("Garage").visible, "nothing new to spend")
		assert_eq(_career().credits, 0)
		await _expect_to_fit(race)
		await _run_ticks(GUARD_TICKS)
		if i == 2:
			_temp_dir.remove(BLOCKER)
		_tap(KEY_ENTER)
	assert_eq(_result("Reward"), "Prize: 100 credits. Balance: 100\nUnlocked: Switchback")
	assert_eq(_focused(), "Next")
	# The second half of a double press.
	_tap(KEY_ENTER)
	_click(_results_button("Next"))
	await _run_ticks(2)
	assert_eq(get_tree().current_scene, race, "still here")
	_results_button("Retry").pressed.emit()
	_relaunch()
	assert_eq(_career().credits, 100, "paid once")
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	await _expect_race(2)


# The other copy unlocks the event while this one tries to save its prize.
func test_two_copies_of_the_game_keep_both_prizes() -> void:
	var other: Profile = autofree(Profile.new())
	other.load_saved()
	CareerRace.open(get_tree(), _event(1))
	for count: int in 2:
		var race := await _expect_race(1)
		_temp_dir.make_dir(BLOCKER)
		await _finish(race, true)
		assert_false(_results_button("Next").visible, "first the prize, even if it is open")
		_temp_dir.remove(BLOCKER)
		if count == 0:
			assert_eq(other.change(func(career: Career) -> bool:
				career.finished_events.append(&"practice_1")
				return career.add_credits(60)), Profile.ChangeResult.SAVED)
		await _run_ticks(GUARD_TICKS)
		_tap(KEY_ENTER)
		assert_eq(_result("Reward"), "Prize: 100 credits. Balance: %d" % (160 + 100 * count),
				"already unlocked")
		assert_true(_results_button("Next").visible)
		RaceRestart.restart(get_tree())
	assert_eq(_career().finished_events, [&"practice_1"] as Array[StringName])


# Another copy of the game had a career, whose file got damaged. This one had none yet.
func test_a_prize_waits_until_a_damaged_career_is_repaired() -> void:
	CareerRace.open(get_tree(), _event(1))
	var race := await _expect_race(1)
	var other: Profile = autofree(Profile.new())
	other.load_saved()
	other.add_credits(60)
	var good := FileAccess.get_file_as_string(_path("profile.json"))
	_write("{")
	await _finish(race, true)
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_focused(), "Retry")
	assert_eq(FileAccess.get_file_as_string(_path("profile.json")), "{", "not replaced")
	_write(good)
	await _run_ticks(GUARD_TICKS)
	_tap(KEY_ENTER)
	assert_eq(_result("Reward"), "Prize: 100 credits. Balance: 160\nUnlocked: Switchback")


# --- The results


func test_the_results_fit_and_the_keys_reach_every_button() -> void:
	# From, then left, right, up, down and Tab.
	var ways: Dictionary[String, Array] = {
		"Next": ["Next", "Next", "RaceAgain", "RaceAgain", "RaceAgain"],
		"RaceAgain": ["RaceAgain", "Garage", "Next", "Next", "Garage"],
		"Garage": ["RaceAgain", "Menu", "Next", "Next", "Menu"],
		"Menu": ["Garage", "Menu", "Next", "Next", "Next"],
	}
	for number: int in [1, 2, 3]:
		CareerRace.open(get_tree(), _event(number))
		var race := await _expect_race(number)
		await _finish(race, true)
		await _expect_to_fit(race)
		var places: Array = ["RaceAgain", "Garage", "Menu"].map(func(button: String) -> float:
			return _results_button(button).global_position.x)
		assert_true(places[0] < places[1] and places[1] < places[2], "from left to right")
		await _run_ticks(GUARD_TICKS)
		for from: String in ways:
			if number == 3 and from == "Next":
				continue
			for i: int in 5:
				_results_button(from).grab_focus()
				_tap([KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_TAB][i] as Key)
				var expected: String = ways[from][i]
				if number == 3 and expected == "Next":
					expected = from if i < 4 else "RaceAgain"
				assert_eq(_focused(), expected, "%d from %s" % [i, from])


# --- The career screen


func test_only_open_events_can_be_chosen() -> void:
	await _open(SCREEN)
	await _run_ticks(GUARD_TICKS)
	assert_eq(_event_button(2).focus_mode, Control.FOCUS_NONE)
	for i: int in 2:
		_click(_event_button(2 + i))
		await _run_ticks(3)
		assert_eq(get_tree().current_scene.scene_file_path, SCREEN)
	for key: Key in [KEY_DOWN, KEY_TAB]:
		for expected: String in ["Garage", "practice_1"] if key == KEY_DOWN \
				else ["Garage", "Back", "practice_1"]:
			_tap(key)
			assert_eq(_focused(), expected)
	_click(_event_button(1))
	await _expect_race(1)


func test_both_ways_back() -> void:
	for with: String in ["Back", "Escape"]:
		await _open(SCREEN)
		if with == "Back":
			await _run_ticks(GUARD_TICKS)
			_tap(KEY_UP)
			_tap(KEY_RIGHT)
			assert_eq(_focused(), "Back")
			_tap(KEY_ENTER)
		else:
			_tap(KEY_ESCAPE)
		await _expect_scene(StartScreen.PATH)
	assert_eq(_files(), [] as Array[String], "looking saves nothing")


# The second press lands on the career screen, and the second click on Back on the start
# screen, where no button may be in the same place.
func test_double_presses_do_nothing_more() -> void:
	for with_mouse: bool in [false, true]:
		await _open(StartScreen.PATH)
		await get_tree().process_frame
		var place := (_rows().get_node(^"Career") as Button).get_global_rect().get_center()
		var press := _click_at.bind(place) if with_mouse else _tap.bind(KEY_ENTER)
		press.call()
		await _expect_scene(SCREEN)
		for tick: int in 20:
			press.call()
			_click(_event_button(1))
			await _run_ticks(1)
		assert_eq(get_tree().current_scene.scene_file_path, SCREEN)
	var back := (_rows().get_node(^"Actions/Back") as Button).get_global_rect()
	await _open(StartScreen.PATH)
	await get_tree().process_frame
	for button: Button in _rows().find_children("*", "Button"):
		assert_false(button.get_global_rect().intersects(back), button.name)


# The only controller left is the one of player 2, until a menu gives it to player 1.
func test_the_career_screen_deals_the_controllers() -> void:
	for device: int in 2:
		Input.joy_connection_changed.emit(device, true)
	Input.joy_connection_changed.emit(0, false)
	assert_false(Controllers.current.has_controller(1))
	await _open(SCREEN)
	assert_true(Controllers.current.has_controller(1))
	Input.joy_connection_changed.emit(1, false)


# Even if the players gave it to player 2 for versus.
func test_the_only_controller_drives_in_the_career() -> void:
	ControlSettings.set_single_controller_player(2)
	Controllers.current.deal()
	_plug(true)
	await _open(SCREEN)
	assert_true(Controllers.current.has_controller(2))
	await _run_ticks(GUARD_TICKS)
	_accept()
	await _expect_race(1)
	assert_true(Controllers.current.has_controller(1))
	ControlSettings.set_single_controller_player(1)


func test_an_unusable_career_can_be_tried_again() -> void:
	for text: String in ["{", '{"version": 2, "gold": 5}']:
		_write_profile(text)
		await _open(SCREEN)
		assert_eq(_label("Message"), ("Your career file is damaged." if text == "{"
				else "Your career cannot be opened, or is from a newer version of the game.")
				+ " All other modes still work.")
		assert_eq(_focused(), "Retry")
		assert_false((_rows().get_node(^"Balance") as Label).visible)
		assert_eq(_rows().get_node(^"Cups").get_child_count(), 0, "no events")
		assert_false(_garage_button().visible)
		for key: Key in [KEY_DOWN, KEY_UP]:
			_tap(key)
			assert_eq(_focused(), "Back" if key == KEY_DOWN else "Retry")
		await _run_ticks(GUARD_TICKS)
		_tap(KEY_ENTER)
		assert_eq(_focused(), "Retry", "still unusable")
		assert_eq(FileAccess.get_file_as_string(_path("profile.json")), text, "left alone")
		# Someone repairs the file.
		var career := Career.new()
		career.credits = 70
		var data := career.to_data()
		data["version"] = 1
		_write(JSON.stringify(data))
		await _run_ticks(GUARD_TICKS)
		_tap(KEY_ENTER)
		assert_eq(_label("Balance"), "Balance: 70 credits")
		assert_false((_rows().get_node(^"Problem") as Control).visible)
		assert_true(_garage_button().visible)
		assert_eq(_focused(), "practice_1")
		# The second press must not start the event.
		_tap(KEY_ENTER)
		await _run_ticks(3)
		assert_eq(get_tree().current_scene.scene_file_path, SCREEN)


func test_starting_over_asks_once_more() -> void:
	_write_profile("{")
	await _open(SCREEN)
	await _run_ticks(GUARD_TICKS)
	await _ask_to_start_over()
	_tap(KEY_ENTER)
	assert_eq(_focused(), "Retry", "cancelled")
	assert_eq(FileAccess.get_file_as_string(_path("profile.json")), "{")

	# It fails first, because a new file cannot be written.
	_temp_dir.make_dir(BLOCKER)
	for works: bool in [false, true]:
		if works:
			_temp_dir.remove(BLOCKER)
		await _run_ticks(GUARD_TICKS)
		await _ask_to_start_over()
		_tap(KEY_LEFT)
		assert_eq(_focused(), "Yes")
		_tap(KEY_ENTER)
		if not works:
			assert_eq(_label("Message"),
					"Could not start over, because the files cannot be changed.")
			assert_eq(_focused(), "Retry")
	assert_eq(_label("Balance"), "Balance: 0 credits")
	assert_eq(_focused(), "practice_1")
	assert_true(_files().any(func(file: String) -> bool: return "kept" in file), "kept")
	_relaunch()
	assert_ne(Profile.current.load_result, Profile.LoadResult.UNUSABLE)


func test_an_unusable_career_leaves_the_other_modes_alone() -> void:
	_write_profile("{")
	await _open(StartScreen.PATH)
	assert_eq(_focused(), "Career")
	for mode: String in RACE_MODES:
		await _open(mode)
		var race: Race = get_tree().current_scene
		await _finish(race, true)
		assert_eq(race.state, Race.State.RESULTS)
	assert_eq(FileAccess.get_file_as_string(_path("profile.json")), "{")


func test_says_when_the_last_change_may_be_missing() -> void:
	Profile.current.add_credits(100)
	Profile.current.add_credits(60)
	_write_profile("{")
	await _open(SCREEN)
	assert_eq(_label("Message"), "Your career file was damaged. The last change may be missing.")
	assert_eq(_label("Balance"), "Balance: 100 credits")
	CareerRace.open(get_tree(), _event(1))
	await _finish(await _expect_race(1), true)
	await _open(SCREEN)
	assert_eq(_label("Balance"), "Balance: 200 credits")
	assert_false((_rows().get_node(^"Message") as Label).visible, "that is over")


# --- Other laps in a race


# Best times are only for three laps.
func test_a_time_trial_with_another_length_saves_no_best_time() -> void:
	for laps: int in [2, 5]:
		var race: Race = (load(StartScreen.TIME_TRIAL_PATH) as PackedScene).instantiate()
		race.lap_count = laps
		add_child_autofree(race)
		await _finish(race, true)
		assert_eq(race.state, Race.State.RESULTS)
		assert_eq(race.get_laps(race.get_cars()[0]), laps)
		assert_null(race.best_time_attempt)
	assert_eq(_files(), [] as Array[String])


func _event(number: int) -> CareerEvent:
	return CareerEvents.find_event(StringName("practice_%d" % number))


func _career() -> Career:
	return Profile.current.get_career()


func _use_new_saves() -> void:
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())
	_relaunch()
	DifficultySettings.load_saved()


## Forgets everything that was not saved.
func _relaunch() -> void:
	Profile.current.load_saved()


func _path(file: String) -> String:
	return _temp_dir.get_current_dir().path_join(file)


func _write(text: String) -> void:
	var file := FileAccess.open(_path("profile.json"), FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Puts [param text] in the place of the career and loads it.
func _write_profile(text: String) -> void:
	_write(text)
	_relaunch()


func _files() -> Array[String]:
	var files: Array[String] = []
	files.assign(_temp_dir.get_files())
	return files


func _open(path: String) -> void:
	StartScreen.open(get_tree(), path)
	await _expect_scene(path)


func _expect_scene(path: String) -> void:
	for i: int in 5:
		await get_tree().physics_frame
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path == path:
			return
	fail_test("did not open %s" % path)


## Waits for a fresh race of the event with [param number] and returns it.
func _expect_race(number: int) -> CareerRace:
	await _expect_scene(CareerRace.PATH)
	var race: CareerRace = get_tree().current_scene
	assert_eq(race.event, _event(number))
	assert_eq(race.state, Race.State.COUNTDOWN)
	return race


func _start_driving(race: Race) -> void:
	race.countdown_left = 0.0
	await _run_ticks(3)
	assert_eq(race.state, Race.State.RUNNING)


## Lets all cars finish, the first car first or last.
func _finish(race: Race, player_wins: bool) -> void:
	await _start_driving(race)
	var cars := race.get_cars()
	if not player_wins:
		cars.reverse()
	for i: int in cars.size():
		_report_laps(race, cars[i], 0.01 * (cars.size() - i))
	await _run_ticks(1)


func _report_laps(race: Race, car: Car, seconds_ago := 0.0) -> void:
	var gates := race.get_node(^"Track/Gates").get_children()
	for lap: int in race.lap_count:
		for gate: Gate in gates:
			gate.crossed.emit(car, seconds_ago)


## Checks that the results are on the screen and leave the start straight of the oval free.
func _expect_to_fit(race: Race) -> void:
	await _run_ticks(2)
	var panel := (race.get_node(^"ResultsScreen/Center/Panel") as Control).get_global_rect()
	assert_true(race.get_viewport_rect().encloses(panel), "on screen: %s" % panel)
	assert_lt(panel.end.y, 560.0)


## Presses Start over, twice as a slip.
func _ask_to_start_over() -> void:
	_tap(KEY_RIGHT)
	assert_eq(_focused(), "StartOver")
	for i: int in 2:
		_tap(KEY_ENTER)
		assert_eq(_focused(), "No")
		assert_string_contains(_label("Message"), "Start a new career without credits?")
		assert_false(_garage_button().visible)
	await _run_ticks(GUARD_TICKS)


func _skill(race: Race) -> ComputerSkill:
	return race.get_node(^"ComputerSkill")


func _rows() -> Node:
	return get_tree().current_scene.get_node(^"Center/Panel/Rows")


func _label(label: String) -> String:
	return (_rows().get_node(label) as Label).text


func _event_button(number: int) -> Button:
	return _rows().get_node(^"Cups").find_child("practice_%d" % number, true, false)


func _garage_button() -> Button:
	return _rows().get_node(^"Actions/Garage")


func _status(number: int) -> String:
	var button := _event_button(number)
	return (button.get_parent().get_child(button.get_index() + 2) as Label).text


func _result(label: String) -> String:
	var rows := get_tree().current_scene.get_node(^"ResultsScreen/Center/Panel/Rows")
	return (rows.get_node(label) as Label).text


func _results_button(button: String) -> Button:
	return get_tree().current_scene.get_node(^"ResultsScreen").find_child(button, true, false)


func _focused() -> String:
	var control := get_tree().root.gui_get_focus_owner()
	return String(control.name) if control != null else ""


func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## Presses Enter, or A if there is a controller.
func _accept() -> void:
	_tap_either(KEY_ENTER, JOY_BUTTON_A)


## Presses Escape, or B if there is a controller.
func _cancel() -> void:
	_tap_either(KEY_ESCAPE, JOY_BUTTON_B)


## Presses an arrow key, or the D-pad if there is a controller.
func _move(side: Side) -> void:
	var keys: Array[Key] = [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]
	var buttons: Array[JoyButton] = [
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN,
	]
	_tap_either(keys[side], buttons[side])


func _tap_either(key: Key, button: JoyButton) -> void:
	if not _has_controller:
		_tap(key)
		return
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _plug(connected: bool) -> void:
	_has_controller = connected
	Input.joy_connection_changed.emit(0, connected)


# Real key events carry both codes: ours are bound by position, Godot's own ui_
# actions by label.
func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _click(button: Button) -> void:
	_click_at(button.get_global_rect().get_center())


# In the game's own coordinates, because the window has another size without a screen.
func _click_at(place: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = place
		event.global_position = place
		event.pressed = pressed
		get_tree().root.push_input(event, true)
