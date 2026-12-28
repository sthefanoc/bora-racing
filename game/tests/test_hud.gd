extends GutTest
## Checks that the HUD shows what the race says, and where it does so.

const RACE_SCENE := preload("res://race/race.tscn")
const VERSUS_SCENE := preload("res://race/versus.tscn")
const COMPUTER_SCENE := preload("res://race/computer_race.tscn")
const CAREER_SCENE := preload("res://career/career_race.tscn")
const TRACKS := "res://tracks"
const CAR_SCENE := preload("res://car/car.tscn")
const LapTest := preload("res://tests/test_laps.gd")
## Plenty for three laps of 8 to 9 seconds. A stuck car stops the drive here.
const TIME_LIMIT := 45.0


## Calls [member check] on every frame, after the HUD has updated.
class Watcher extends Node:
	var check: Callable

	func _init() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		check.call()


var _race: Race
var _car: Car
var _watcher: Watcher
var _mismatches: Array[String] = []
# Which track and mode a check is about.
var _where := ""


func before_each() -> void:
	_mismatches.clear()
	_where = ""


func after_each() -> void:
	CareerRace._chosen = null
	get_tree().paused = false


func test_countdown_then_go_then_nothing() -> void:
	await _add_race(3.0)
	var shown: Array[String] = []
	for half_second: int in 10:
		await _run_ticks(15)
		shown.append(_text(^"Countdown"))
		await _run_ticks(15)
	assert_eq(shown, ["3", "3", "2", "2", "1", "1", "Go!", "Go!", "", ""] as Array[String])


func test_go_disappears_when_the_race_ends_early() -> void:
	await _add_race(0.0)
	await _run_ticks(10)
	assert_eq(_text(^"Countdown"), "Go!")
	_race.end_race()
	await _run_ticks(2)
	assert_eq(_text(^"Countdown"), "")


func test_values_before_the_start() -> void:
	await _add_race(1.0)
	await _run_ticks(30)
	_assert_fresh()


func test_clock_stands_still_in_the_results_and_while_paused() -> void:
	await _add_race(0.0)
	await _run_ticks(90)
	get_tree().paused = true
	await _run_ticks(30)
	assert_eq(_text(^"RaceTime"), "0:01.500", "paused")
	get_tree().paused = false
	await _run_ticks(30)
	_race.end_race()
	await _run_ticks(30)
	assert_eq(_text(^"RaceTime"), "0:02.000", "results")


# Compares every single frame with the race, from the countdown until the car has
# rolled to a stop after the finish.
func test_values_match_the_race_on_every_frame() -> void:
	await _add_race(1.0)
	_drive(_car)
	var finishes: Array[float] = [0.0]
	_race.lap_completed.connect(func(_who: Car, _laps: int, time: float) -> void:
		finishes.append(time))
	var laps_shown: Array[String] = []
	_watch(func() -> void:
		var clock := _parse(_text(^"RaceTime"))
		if absf(clock - _race.race_time) > 0.00051:
			_mismatches.append("clock %f at %f" % [clock, _race.race_time])

		var lap := _text(^"Player1/Lap")
		if laps_shown.is_empty() or laps_shown.back() != lap:
			laps_shown.append(lap)
		if lap != "Lap %d/3" % mini(finishes.size(), 3):
			_mismatches.append("%s after %d laps" % [lap, finishes.size() - 1])

		var last := _text(^"Player1/LastLap")
		if finishes.size() == 1:
			if last != "":
				_mismatches.append("last lap %s in lap one" % last)
			return
		var time := finishes[-1] - finishes[-2]
		if not last.begins_with("Last ") or absf(_parse(last.trim_prefix("Last ")) - time) > 0.00051:
			_mismatches.append("last lap %s instead of %f" % [last, time]))

	await _run_until(func() -> bool: return _race.state == Race.State.RESULTS)
	await _run_ticks(120)
	assert_eq(_car.speed, 0.0)
	assert_eq(_mismatches.slice(0, 5), [] as Array[String])
	assert_eq(finishes.size(), 4, "drove three laps")
	assert_eq(_text(^"RaceTime"), TimeFormat.format_time(finishes[-1]), "the exact finish time")
	assert_eq(laps_shown, ["Lap 1/3", "Lap 2/3", "Lap 3/3"] as Array[String])


func test_other_cars_do_not_change_the_player_s_values() -> void:
	await get_tree().physics_frame
	var race: Race = RACE_SCENE.instantiate()
	var other: Car = CAR_SCENE.instantiate()
	other.transform = (race.get_node(^"Track/Starts/Start1") as Marker2D).transform
	race.get_node(^"Cars").add_child(other)
	_place_race(race, 0.0)
	_drive(other)
	await _run_until(func() -> bool: return race.get_laps(other) == 1)
	await _run_ticks(2)
	assert_eq(_text(^"Player1/Lap"), "Lap 1/3")
	assert_eq(_text(^"Player1/LastLap"), "")


func test_time_trial_shows_neither_names_nor_positions() -> void:
	await _add_race(0.0)
	for lap: int in 2:
		await _run_ticks(10)
		assert_eq(_shown(), ["Countdown", "RaceTime", "Player1/Lap", "Player1/LastLap"]
				as Array[String])
		_report_lap(_car)
	var player: Control = _race.get_node(^"HUD/Player1")
	assert_eq(player.modulate, Color.WHITE)
	assert_false(_health_bar(0).visible, "there is no health")
	_report_lap(_car)
	await _run_ticks(2)
	assert_eq(_race.state, Race.State.RESULTS)
	assert_eq(_text(^"Player1/Lap"), "Lap 3/3", "stays")
	assert_false("Finish/Winner" in _shown(), "the results screen is enough")


func test_versus_shows_who_is_who_in_their_colors() -> void:
	await _add_versus(1.0)
	await _run_ticks(10)
	for i: int in 2:
		var player: Player = load("res://race/player_%d.tres" % (i + 1))
		assert_eq(_player_texts(i), ["Player %d  1st" % (i + 1), "Lap 1/3", ""] as Array[String])
		assert_eq((_race.get_node("HUD/Player%d" % (i + 1)) as Control).modulate, player.color)
		assert_true("Player%d/Title" % (i + 1) in _shown())


func test_health_shows_what_each_car_has_left() -> void:
	await _add_versus(0.0)
	await _run_ticks(3)
	var cars := _race.get_cars()
	# What to take, and what the bar then says.
	for damage: Array in [[0.0, 100, 1.0], [30.0, 70, 0.7], [69.5, 1, 0.005]]:
		CarHealth.of(cars[1]).take_damage(damage[0] as float)
		await _run_ticks(2)
		assert_eq(_health_bar(1).get_number(), damage[1])
		assert_almost_eq(_health_bar(1).get_share(), damage[2] as float, 0.001)
		assert_eq(_health_bar(0).get_number(), 100, "the other car")
	CarHealth.of(cars[1]).take_damage(10.0)
	await _run_ticks(3)
	assert_eq(_health_bar(1).get_number(), 0, "exploded")
	assert_true(_health_bar(1).visible)
	_race.end_race()
	await _run_ticks(2)
	assert_false(_health_bar(0).visible, "makes way for the results")


func test_charges_show_as_a_number_and_say_when_there_is_none() -> void:
	await _add_versus(0.0)
	await _run_ticks(3)
	var charge := CarCharge.of(_race.get_cars()[1])
	for i: int in 2:
		assert_true(_charge_display(i).visible)
		assert_eq(_charge_display(i).get_number(), 0)
		assert_eq(_charge_display(i).get_color(), Player.of(_race.get_cars()[i]).color)
	for expected: int in [1, 2]:
		charge.gain()
		await _run_ticks(2)
		assert_eq(_charge_display(1).get_number(), expected)
	assert_eq(_charge_display(0).get_number(), 0, "the other car")
	assert_false(_charge_display(1).is_saying_empty())
	for use: int in 3:
		charge.spend()
	await _run_ticks(2)
	assert_eq(_charge_display(1).get_number(), 0)
	assert_true(_charge_display(1).is_saying_empty())
	assert_false(_charge_display(0).is_saying_empty())
	await _run_ticks(60)
	assert_false(_charge_display(1).is_saying_empty(), "only for a moment")
	charge.spend()
	charge.gain()
	await _run_ticks(2)
	assert_false(_charge_display(1).is_saying_empty(), "a new charge ends it")
	_race.end_race()
	await _run_ticks(2)
	assert_false(_charge_display(1).visible, "makes way for the results")


func test_the_charge_is_drawn_again_only_when_something_changes() -> void:
	await _add_versus(0.0)
	await _run_ticks(3)
	var draws: Array[int] = [0]
	_charge_display(0).draw.connect(func() -> void: draws[0] += 1)
	await _run_ticks(5)
	assert_eq(draws[0], 0)
	CarCharge.of(_race.get_cars()[0]).gain()
	await _run_ticks(5)
	assert_eq(draws[0], 1)


func test_each_health_bar_belongs_to_its_player() -> void:
	for track: String in ["test_oval", "switchback_track"]:
		await get_tree().physics_frame
		var race: Race = VERSUS_SCENE.instantiate()
		CareerRace.put_on_track(race, load("res://tracks/%s.tscn" % track) as PackedScene)
		_place_race(race, 1.0)
		await _run_ticks(2)
		for i: int in 2:
			var player: Player = load("res://race/player_%d.tres" % (i + 1))
			assert_eq(_health_bar(i).get_mark(), player.get_mark())
			assert_eq(_health_bar(i).get_color(), player.color)
			var place: Control = race.get_node("Track/HudPlaces/Health%d" % (i + 1))
			assert_eq(_health_bar(i).get_global_rect(), place.get_global_rect(), track)
		# In the same order as the lines of the players.
		var way := _health_bar(1).global_position - _health_bar(0).global_position
		var lines_way := (race.get_node(^"HUD/Player2") as Control).global_position \
				- (race.get_node(^"HUD/Player1") as Control).global_position
		assert_gt(way.dot(lines_way), 0.0, "%s: the bars are in the order of the players" % track)
		race.free()


func test_the_health_bar_is_drawn_again_only_when_something_changes() -> void:
	await _add_versus(0.0)
	await _run_ticks(3)
	# In an array, because a lambda cannot change a local number.
	var draws: Array[int] = [0]
	_health_bar(0).draw.connect(func() -> void: draws[0] += 1)
	await _run_ticks(5)
	assert_eq(draws[0], 0)
	for expected: int in [1, 2]:
		CarHealth.of(_race.get_cars()[0]).take_damage(10.0)
		await _run_ticks(3)
		assert_eq(draws[0], expected, "after a hit")


func test_the_health_bar_is_full_with_more_or_less_health() -> void:
	for level: Difficulty in DifficultySettings.LEVELS:
		await get_tree().physics_frame
		var race: Race = COMPUTER_SCENE.instantiate()
		(race.get_node(^"ComputerSkill") as ComputerSkill).level = level
		_place_race(race, 1.0)
		await _run_ticks(2)
		assert_eq(_health_bar(0).get_number(), roundi(100.0 * level.health_factor))
		assert_eq(_health_bar(0).get_share(), 1.0)
		race.free()


# Compares every frame of a driven race. The slower car is player 1 or player 2.
func test_versus_values_match_the_race_on_every_frame() -> void:
	for slower: int in 2:
		await _add_versus(0.0)
		var cars := _race.get_cars()
		for i: int in 2:
			_drive(cars[i], i != slower)
		# Worked out from the signal alone, per car.
		var times: Dictionary[Car, Array] = {cars[0]: [0.0], cars[1]: [0.0]}
		_race.lap_completed.connect(func(car: Car, _laps: int, time: float) -> void:
			times[car].append(time))
		_watch(func() -> void:
			if _race.state == Race.State.RESULTS:
				return
			for i: int in 2:
				var ends := times[cars[i]]
				var last := ""
				if ends.size() > 1:
					last = "Last %s" % TimeFormat.format_time((ends[-1] - ends[-2]) as float)
				var place := (_race.get_node(^"Standings") as Standings).get_position(cars[i])
				var expected: Array[String] = [
					"Player %d  %s" % [i + 1, ["1st", "2nd"][place - 1]],
					"Lap %d/3" % mini(ends.size(), 3), last,
				]
				if _player_texts(i) != expected:
					_mismatches.append("%s instead of %s" % [_player_texts(i), expected]))
		await _run_until(func() -> bool: return times[cars[1 - slower]].size() == 4)
		await _run_ticks(1)
		assert_eq(_player_texts(1 - slower)[0], "Player %d  1st" % (2 - slower))
		assert_eq(_player_texts(slower)[0], "Player %d  2nd" % (slower + 1))
		await _run_until(func() -> bool: return _race.state == Race.State.RESULTS)
		assert_eq(_mismatches.slice(0, 5), [] as Array[String])
		assert_eq(times[cars[slower]].size(), 4, "drove three laps")
		_watcher.free()
		_race.free()


func test_winner_and_time_left_show_until_the_race_ends() -> void:
	for winner: int in 2:
		await _add_versus(0.0)
		var cars := _race.get_cars()
		await _run_ticks(60)
		assert_false("Finish/Winner" in _shown(), "nobody has won")
		for lap: int in 3:
			_report_lap(cars[winner])
		await _run_ticks(2)
		assert_true("Finish/Winner" in _shown())
		assert_eq(_text(^"Finish/Winner"), "Player %d wins!" % (winner + 1))
		assert_eq((_race.get_node(^"HUD/Finish/Winner") as Label).modulate,
				Player.of(cars[winner]).color)
		assert_eq(_text(^"Finish/Time"), "0:01.000")
		assert_eq(_text(^"Finish/TimeLeft"), "Race ends in 30")
		await _run_ticks(90)
		assert_eq(_text(^"Finish/TimeLeft"), "Race ends in 29")
		await _run_ticks(1690)
		assert_eq(_text(^"Finish/TimeLeft"), "Race ends in 1")
		await _run_ticks(30)
		assert_eq(_race.state, Race.State.RESULTS)
		assert_eq(_shown(), ["Countdown"] as Array[String], "makes way for the results")
		assert_eq(_text(^"RaceTime"), "0:31.000")
		_race.free()


func test_after_the_computer_has_won_the_player_has_no_time_limit() -> void:
	await get_tree().physics_frame
	_place_race(COMPUTER_SCENE.instantiate(), 0.0)
	var computer := _race.get_cars()[1]
	await _run_ticks(60)
	for lap: int in 3:
		_report_lap(computer)
	await _run_ticks(2)
	assert_eq(_text(^"Finish/Winner"), "Computer wins!")
	assert_eq((_race.get_node(^"HUD/Finish/Winner") as Label).modulate, Player.of(computer).color)
	assert_eq(_text(^"Finish/Time"), "0:01.000")
	assert_eq(_text(^"Finish/TimeLeft"), "Finish your laps")
	assert_eq(_text(^"Player1/Title"), "Player 1  2nd")
	assert_eq(_text(^"Player2/Title"), "Computer  1st")
	assert_eq((_race.get_node(^"HUD/Player2") as Control).modulate, Player.of(computer).color)


# Only with a third car can two finish while the race goes on.
func test_the_first_of_two_finishers_is_the_winner_and_a_draw_has_none() -> void:
	for gap: float in [0.5, 0.0]:
		var race: Race = VERSUS_SCENE.instantiate()
		race.get_node(^"Cars").add_child(CAR_SCENE.instantiate())
		var marker := Marker2D.new()
		marker.position = Vector2(400, 595)
		race.get_node(^"Track/Starts").add_child(marker)
		await get_tree().physics_frame
		_place_race(race, 0.0)
		await _run_ticks(60)
		var cars := race.get_cars()
		for lap: int in 3:
			_report_lap(cars[1], gap)
			_report_lap(cars[0])
		await _run_ticks(2)
		assert_eq(_text(^"Finish/Winner"), "Player 2 wins!" if gap > 0.0 else "Draw!")
		assert_eq(_text(^"Finish/Time"), TimeFormat.format_time(1.0 - gap))
		race.free()


# One car of two may be parked, and the HUD must not ask the race about it.
func test_a_parked_car_is_not_shown() -> void:
	var race: Race = VERSUS_SCENE.instantiate()
	race.get_node(^"Track/Starts/Start2").free()
	await get_tree().physics_frame
	_place_race(race, 0.0)
	assert_push_error("Car2 stays parked")
	await _run_ticks(3)
	assert_eq(_shown(), ["Countdown", "RaceTime", "Player1/Lap", "Player1/LastLap"] as Array[String])


func test_starts_fresh_after_reloading_the_scene() -> void:
	var scene_before := get_tree().current_scene
	var race: Race = RACE_SCENE.instantiate()
	race.countdown_seconds = 0.0
	get_tree().root.add_child(race)
	get_tree().current_scene = race
	_use(race)
	_drive(_car)
	await _run_until(func() -> bool: return race.get_laps(_car) == 1)
	await _run_ticks(2)
	assert_eq(_text(^"Player1/Lap"), "Lap 2/3")
	assert_ne(_text(^"Player1/LastLap"), "")

	get_tree().reload_current_scene()
	await get_tree().scene_changed
	_use(get_tree().current_scene as Race)
	await _run_ticks(30)
	_assert_fresh()
	assert_eq(_text(^"Countdown"), "3")

	# The first lap time counts from the new start.
	_drive(_car)
	await _run_until(func() -> bool: return _race.get_laps(_car) == 1)
	await _run_ticks(2)
	assert_almost_eq(_parse(_text(^"Player1/LastLap").trim_prefix("Last ")),
			LapTest.BRAKING_LAPS[0], 0.2)
	_race.free()
	get_tree().current_scene = scene_before


func test_the_countdown_covers_no_road_of_the_oval() -> void:
	await _add_race(1.0)
	await _check_places({^"Countdown": "Go!"})


# The road of a new track runs somewhere else, so its HUD has to move too.
func test_covers_no_road_on_any_track_in_any_mode() -> void:
	var tracks := 0
	for file: String in ResourceLoader.list_directory(TRACKS):
		if file.get_extension() != "tscn":
			continue
		tracks += 1
		for mode: PackedScene in [RACE_SCENE, VERSUS_SCENE, COMPUTER_SCENE, CAREER_SCENE]:
			await get_tree().physics_frame
			var race: Race = mode.instantiate()
			_put_in_track(race, load(TRACKS.path_join(file)) as PackedScene)
			_place_race(race, 1.0)
			_where = "%s, %s: " % [file, mode.resource_path.get_file()]
			assert_eq(race.get_node(^"Track").scene_file_path, TRACKS.path_join(file), _where)
			if race.get_cars().size() == 1:
				await _check_places({
					^"RaceTime": "10:00.000",
					^"Player1/Lap": _get_last_lap(),
					^"Player1/LastLap": "Last 10:00.000",
				})
				assert_eq((race.get_node(^"HUD/Player1") as Control).position,
						(race.get_node(^"Track/HudPlaces/OnlyPlayer") as Control).position, _where)
			else:
				await _check_two_cars()
			race.free()
	assert_gt(tracks, 1, "found the tracks")


# The way a mode gets another track than the one in its scene.
func _put_in_track(race: Race, scene: PackedScene) -> void:
	if race is CareerRace:
		var event: CareerEvent = CareerEvents.CUPS[0].events[0].duplicate()
		event.track = scene
		for cup: CareerCup in CareerEvents.CUPS:
			for other: CareerEvent in cup.events:
				event.lap_count = maxi(event.lap_count, other.lap_count)
		CareerRace._chosen = event
		return
	CareerRace.put_on_track(race, scene)


func _get_last_lap() -> String:
	return "Lap %d/%d" % [_race.lap_count, _race.lap_count]


func _check_two_cars() -> void:
	var names: Array[String] = []
	for car: Car in _race.get_cars():
		names.append(Player.get_name_of(car))
	var texts: Dictionary[NodePath, String] = {
		^"RaceTime": "10:00.000",
		^"Finish/Winner": "%s wins!" % names[1],
		^"Finish/Time": "10:00.000",
		^"Finish/TimeLeft": "Finish your laps" if "Computer" in names else "Race ends in 30",
	}
	for i: int in [1, 2]:
		texts[NodePath("Player%d/Title" % i)] = "%s  2nd" % names[i - 1]
		texts[NodePath("Player%d/Lap" % i)] = _get_last_lap()
		# There is no room for laps of ten minutes.
		texts[NodePath("Player%d/LastLap" % i)] = "Last 0:00.000"
	await _check_places(texts)
	var labels: Array[Rect2] = []
	for path: NodePath in texts:
		# Every line has some px above and below its letters that may overlap.
		var rect := (_race.get_node(^"HUD").get_node(path) as Label).get_global_rect() \
				.grow_individual(0, -4, 0, -4)
		for other: Rect2 in labels:
			assert_false(rect.intersects(other), "%s%s overlaps another text" % [_where, path])
		labels.append(rect)
	_check_bars(labels)
	for part: String in ["Title", "Lap", "LastLap"]:
		var first: Label = _race.get_node("HUD/Player1/" + part)
		var second: Label = _race.get_node("HUD/Player2/" + part)
		if first.global_position.y == second.global_position.y:
			assert_gt(second.global_position.x - first.get_global_rect().end.x,
					20.0 if part == "Title" else 10.0, "%sgap between the players, in px" % _where)
		else:
			assert_eq(first.global_position.x, second.global_position.x,
					"%s%s is below the other" % [_where, part])


## Shows [param texts], the longest ones possible, and checks where they are.
func _check_places(texts: Dictionary[NodePath, String]) -> void:
	await _run_ticks(2)
	# Set by hand, so the HUD must not overwrite them.
	var hud := _race.get_node(^"HUD")
	hud.set_process(false)
	if ^"Finish/Winner" in texts:
		(hud.get_node(^"Finish") as Control).show()
	for path: NodePath in texts:
		(hud.get_node(path) as Label).text = texts[path]
	var overlay: CanvasLayer = _race.get_node(^"DebugOverlay")
	overlay.show()
	await _run_ticks(3)

	var view := _race.get_viewport_rect()
	var panel := (overlay.get_node(^"Panel") as Control).get_global_rect()
	for path: NodePath in texts:
		# With room for the text outline and the white edge of the road.
		var rect := (hud.get_node(path) as Label).get_global_rect().grow(4.0)
		assert_true(_is_off_road(rect), "%s%s at %s is off the road" % [_where, path, rect])
		assert_true(view.encloses(rect), "%s%s at %s is in the view" % [_where, path, rect])
		assert_false(rect.intersects(panel), "%s%s is clear of the overlay" % [_where, path])
		assert_true((hud.get_node(path) as Label).is_visible_in_tree(), "%s%s is shown" % [_where, path])


## [param labels] are the places of all texts. Those of the players can be wider than what
## they say, and the charge is in the free part.
func _check_bars(labels: Array[Rect2]) -> void:
	var texts: Array[Rect2] = []
	for label: Label in _race.get_node(^"HUD").find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.name != &"Countdown":
			var end := Vector2(label.get_minimum_size().x, label.size.y)
			var is_left := label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT
			texts.append(Rect2(label.global_position, end if is_left else label.size))
	var places: Array[Rect2] = []
	for i: int in 2:
		assert_true(_health_bar(i).is_visible_in_tree(), _where)
		var rect := _health_bar(i).get_global_rect()
		assert_gt(rect.size.y, 20.0, "%shigh enough to read" % _where)
		assert_true(_is_off_road(rect.grow(4.0)), "%shealth at %s is off the road" % [_where, rect])
		assert_true(_race.get_viewport_rect().encloses(rect), _where)
		for other: Rect2 in labels + places:
			assert_false(rect.intersects(other), "%shealth %d overlaps %s" % [_where, i, other])
		places.append(rect)
	for i: int in 2:
		# Also where it is hidden in this mode, because its place is the same in all of them.
		var rect := _charge_display(i).get_global_rect()
		assert_true(_is_off_road(rect.grow(4.0)), "%scharge at %s is off the road" % [_where, rect])
		assert_true(_race.get_viewport_rect().encloses(rect), _where)
		for other: Rect2 in texts + places:
			assert_false(rect.intersects(other), "%scharge %d overlaps %s" % [_where, i, other])
		places.append(rect)


# The walls fill everything but the road.
func _is_off_road(rect: Rect2) -> bool:
	var corners := PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y),
	])
	return _race.get_node(^"Track/Walls").get_children().any(
			func(wall: CollisionPolygon2D) -> bool:
				return Geometry2D.clip_polygons(corners, wall.polygon).is_empty())


func test_digits_do_not_jump_about() -> void:
	await _add_race(1.0)
	_race.get_node(^"HUD").set_process(false)
	for path: NodePath in [^"RaceTime", ^"Player1/LastLap"]:
		var label: Label = _race.get_node(^"HUD").get_node(path)
		var widths: Dictionary[float, String] = {}
		for i: int in 600:
			# Goes through all digits in every place.
			label.text = TimeFormat.format_time(i * 0.987)
			widths[label.get_minimum_size().x] = label.text
		assert_eq(widths.size(), 1, "widths of %s: %s" % [path, widths])


# For tests that count ticks: the race's first one comes right after this.
func _add_race(countdown_seconds: float) -> void:
	await get_tree().physics_frame
	_place_race(RACE_SCENE.instantiate(), countdown_seconds)


func _place_race(race: Race, countdown_seconds: float) -> void:
	race.countdown_seconds = countdown_seconds
	add_child_autofree(race)
	_use(race)


func _use(race: Race) -> void:
	_race = race
	_car = race.get_node(^"Cars/Car")


func _add_versus(countdown_seconds: float) -> void:
	await get_tree().physics_frame
	_place_race(VERSUS_SCENE.instantiate(), countdown_seconds)


func _drive(car: Car, brakes_for_hairpin := true) -> void:
	var pilot := LapTest.Autopilot.new()
	pilot.line = (_race.get_node(^"Track/RacingLine") as Path2D).curve
	pilot.brakes_for_hairpin = brakes_for_hairpin
	car.add_child(pilot)
	car.driver = pilot


func _watch(check: Callable) -> void:
	var watcher := Watcher.new()
	watcher.check = check
	add_child_autofree(watcher)
	_watcher = watcher


# The signal comes before the nodes run their tick, so the labels then show the
# tick before.
func _run_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _run_until(is_done: Callable) -> void:
	for tick: int in roundi(TIME_LIMIT * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if is_done.call():
			return
	fail_test("the car did not get there in time")


func _text(path: NodePath) -> String:
	return (_race.get_node(^"HUD").get_node(path) as Label).text


func _charge_display(index: int) -> ChargeDisplay:
	return _race.get_node("HUD/Charge%d" % (index + 1))


func _health_bar(index: int) -> HealthBar:
	return _race.get_node("HUD/Health%d" % (index + 1))


# Title, lap and last lap.
func _player_texts(index: int) -> Array[String]:
	var texts: Array[String] = []
	for label: String in ["Title", "Lap", "LastLap"]:
		texts.append(_text(NodePath("Player%d/%s" % [index + 1, label])))
	return texts


# The paths of all labels a player can see, also those without text.
func _shown() -> Array[String]:
	var hud := _race.get_node(^"HUD")
	var paths: Array[String] = []
	for label: Label in hud.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			paths.append(str(hud.get_path_to(label)))
	return paths


# Reports a lap the way the gates do.
func _report_lap(car: Car, seconds_ago := 0.0) -> void:
	for gate: Gate in _race.get_node(^"Track/Gates").get_children():
		gate.crossed.emit(car, seconds_ago)


func _parse(time: String) -> float:
	var parts := time.split(":")
	return parts[0].to_int() * 60 + parts[1].to_float()


func _assert_fresh() -> void:
	assert_eq(_text(^"RaceTime"), "0:00.000")
	assert_eq(_text(^"Player1/Lap"), "Lap 1/3")
	assert_eq(_text(^"Player1/LastLap"), "")
