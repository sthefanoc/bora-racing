extends GutTest
## Checks that a career is changed and saved in one step or not at all, whatever fails, and
## that it never disappears without a word. test_save_file.gd covers the files below it.

const TempFolder := preload("res://tests/temp_folder.gd")
const GRIP_KIT := &"grip_kit"
const PRICE := 60
const FILES: Array[String] = ["profile.json", "profile.backup.json"]
const DAMAGED: Array[String] = [
	"", "{", "[]", "{}", '{"version": 1}', '{"version": 1, "credits": 50}',
	'{"version": 0, "credits": 50}',
]
const NEWER := '{"version": 2, "gold": 5}'

var _temp_dir: DirAccess
var _chosen_dir: String


## A copy of the game that crashes or fails after some of the renames of a save.
class FailingProfile extends Profile:
	var moves_left := 1000

	func _open_file() -> SaveFile:
		var file := FailingFile.new(FILE_NAME, VERSION, Career.is_valid)
		file.profile = self
		return file


class FailingFile extends SaveFile:
	var profile: FailingProfile

	func _move(from: String, to: String) -> bool:
		profile.moves_left -= 1
		return profile.moves_left >= 0 and super(from, to)


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_use_new_dir()


func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null


func test_a_new_player() -> void:
	var profile := _launch()
	assert_eq(profile.load_result, Profile.LoadResult.NEW)
	assert_eq(profile.get_career().to_data(), Career.new().to_data())
	assert_eq(_files(), [] as Array[String], "nothing is written before something changes")


func test_everything_survives_a_relaunch() -> void:
	assert_eq(_launch().change(func(career: Career) -> bool:
		career.credits = 340
		career.owned_cars.append(&"light")
		career.owned_upgrades.append(GRIP_KIT)
		career.selected_car = &"light"
		career.equipped_upgrades.append(GRIP_KIT)
		career.finished_events.append(&"rio_1")
		career.completed_cups.append(&"rio")
		return true), Profile.ChangeResult.SAVED)
	var profile := _launch()
	assert_eq(profile.load_result, Profile.LoadResult.LOADED)
	assert_eq(profile.get_career().to_data(), {
		"credits": 340, "owned_cars": ["starter", "light"], "owned_upgrades": ["grip_kit"],
		"selected_car": "light", "equipped_upgrades": ["grip_kit"],
		"finished_events": ["rio_1"], "completed_cups": ["rio"],
	})


# Another copy of the game, started for real, loads the career by itself and earns credits.
# Then this one spends some without having looked at the file again.
func test_two_copies_of_the_game_keep_what_both_did() -> void:
	var profile := _launch()
	profile.add_credits(100)
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "-s", "res://tests/profile_tool.gd"],
			output, true)
	assert_string_contains(str(output[0]), 'BEFORE: {"completed_cups":[],"credits":100,')
	assert_string_contains(str(output[0]), 'AFTER: {"completed_cups":[],"credits":160,')
	assert_eq(profile.get_career().credits, 100, "has not looked yet")
	assert_eq(_buy(profile), Profile.ChangeResult.SAVED)
	assert_eq(profile.get_career().credits, 100)
	assert_eq(_launch().get_career().credits, 100)


func test_two_copies_cannot_spend_the_same_credits() -> void:
	var first := _launch()
	first.add_credits(PRICE)
	var second := _launch()
	assert_eq(_buy(first), Profile.ChangeResult.SAVED)
	watch_signals(second)
	assert_eq(second.spend_credits(1), Profile.ChangeResult.REFUSED)
	assert_signal_emit_count(second, "changed", 1, "it learned what the first one did")
	assert_eq(second.get_career().credits, 0)
	assert_eq(second.get_career().owned_upgrades, [GRIP_KIT] as Array[StringName])
	assert_eq(_buy(second), Profile.ChangeResult.REFUSED)
	assert_signal_emit_count(second, "changed", 1, "nothing new")


# A copy that began before there was a file.
func test_two_new_careers_become_one() -> void:
	var first := _launch()
	var second := _launch()
	first.add_credits(100)
	second.add_credits(60)
	assert_eq(second.get_career().credits, 160)


func test_changes_and_saves_or_does_neither() -> void:
	var profile := _launch()
	profile.add_credits(100)
	watch_signals(profile)
	assert_eq(profile.spend_credits(101), Profile.ChangeResult.REFUSED)
	# It has already taken the credits when it changes its mind.
	assert_eq(profile.change(func(career: Career) -> bool:
		career.spend_credits(50)
		return false), Profile.ChangeResult.REFUSED)
	# Not owned, so the career would be impossible.
	assert_eq(profile.change(func(career: Career) -> bool:
		career.selected_car = &"light"
		return true), Profile.ChangeResult.REFUSED)
	assert_eq(profile.change(func(career: Career) -> bool:
		career.credits = -1
		return true), Profile.ChangeResult.REFUSED)
	assert_signal_not_emitted(profile, "changed")
	assert_eq(profile.get_career().credits, 100)
	assert_eq(_launch().get_career().credits, 100)
	assert_eq(profile.spend_credits(100), Profile.ChangeResult.SAVED)
	assert_signal_emit_count(profile, "changed", 1)


# Easy to do by accident, because the career has functions with the same names.
func test_a_change_inside_a_change_refuses_both() -> void:
	var profile := _launch()
	profile.add_credits(100)
	for nested: Callable in [
		profile.add_credits.bind(10), profile.spend_credits.bind(10), _buy.bind(profile),
	] as Array[Callable]:
		assert_eq(profile.change(func(career: Career) -> bool:
			assert_eq(nested.call(), Profile.ChangeResult.REFUSED)
			return career.spend_credits(20)), Profile.ChangeResult.REFUSED)
		assert_push_error("Change the career that the edit gets")
		assert_eq(profile.get_career().credits, 100)
		assert_eq(_launch().get_career().credits, 100)
	assert_eq(_buy(profile), Profile.ChangeResult.SAVED, "the next one works")


func test_a_change_from_a_listener_is_not_nested() -> void:
	var profile := _launch()
	profile.changed.connect(func() -> void:
		assert_eq(profile.add_credits(5), Profile.ChangeResult.SAVED), CONNECT_ONE_SHOT)
	profile.add_credits(100)
	assert_eq(_launch().get_career().credits, 105)


func test_an_edit_has_to_return_a_bool() -> void:
	var profile := _launch()
	profile.add_credits(100)
	for edit: Callable in [
		func(career: Career) -> void: career.spend_credits(20),
		func(career: Career) -> int: return career.credits,
	] as Array[Callable]:
		assert_eq(profile.change(edit), Profile.ChangeResult.REFUSED)
		assert_push_error("An edit has to return a bool")
		assert_eq(profile.get_career().credits, 100)
		assert_eq(_launch().get_career().credits, 100)
	assert_eq(_buy(profile), Profile.ChangeResult.SAVED, "the next one works")


# A mistake in one screen must not stop all others from saving until the next launch.
func test_an_edit_that_cannot_be_called_blocks_nothing() -> void:
	var profile := _launch()
	profile.add_credits(100)
	var gone := Career.new()
	var edit_of_gone := gone.add_credits
	gone = null
	for edit: Callable in [
		Callable(), edit_of_gone, func() -> bool: return true,
		func(career: Career, amount: int) -> bool: return career.add_credits(amount),
	] as Array[Callable]:
		assert_eq(profile.change(edit), Profile.ChangeResult.REFUSED)
		assert_push_error("An edit has to be a function")
		assert_eq(profile.spend_credits(1), Profile.ChangeResult.SAVED, "the next one works")
	# This only turns out when it is called.
	assert_eq(profile.change(func(amount: int) -> bool: return amount > 0),
			Profile.ChangeResult.REFUSED)
	assert_engine_error("Cannot convert argument")
	assert_eq(profile.spend_credits(1), Profile.ChangeResult.SAVED, "the next one works")
	assert_eq(_launch().get_career().credits, 95)


func test_nobody_can_change_the_career_behind_its_back() -> void:
	var profile := _launch()
	profile.get_career().credits = 500
	var kept: Array[Career] = []
	profile.change(func(career: Career) -> bool:
		kept.append(career)
		return career.add_credits(100))
	kept[0].credits = 500
	assert_eq(profile.get_career().credits, 100)


# A folder in the way makes writing fail.
func test_a_change_that_cannot_be_saved_does_not_happen() -> void:
	var profile := _launch()
	profile.add_credits(100)
	DirAccess.make_dir_absolute(_path("profile.new.json"))
	watch_signals(profile)
	assert_eq(_buy(profile), Profile.ChangeResult.NOT_SAVED)
	assert_signal_not_emitted(profile, "changed")
	assert_eq(profile.get_career().credits, 100)
	assert_true(profile.get_career().owned_upgrades.is_empty())
	DirAccess.remove_absolute(_path("profile.new.json"))
	assert_eq(_buy(profile), Profile.ChangeResult.SAVED, "trying again works")
	assert_eq(_launch().get_career().credits, 40)


# Whether the game crashes there or only fails, it has the old career or the new one, never
# a mix, and the same purchase can be made once.
func test_a_purchase_interrupted_between_the_steps() -> void:
	for damaged: String in ["", "profile.json", "profile.backup.json"]:
		var steps := 2 if damaged != "profile.backup.json" else 3
		for moves: int in steps + 1:
			_use_new_dir()
			_launch().add_credits(100)
			_launch().add_credits(0)
			if damaged != "":
				_write(damaged, "{")
			var profile: FailingProfile = autofree(FailingProfile.new())
			profile.load_saved()
			profile.moves_left = moves
			var label := "%s damaged, stopped after %d" % [damaged, moves]
			var is_saved := moves == steps
			assert_eq(_buy(profile) == Profile.ChangeResult.SAVED, is_saved, label)

			var relaunched := _launch()
			for game: Profile in [relaunched, profile] as Array[Profile]:
				assert_ne(game.load_result, Profile.LoadResult.NEW, label)
				assert_eq(game.get_career().credits, 40 if is_saved else 100, label)
				assert_eq(game.get_career().owned_upgrades.size(), 1 if is_saved else 0, label)
			profile.moves_left = 1000
			_buy(profile)
			assert_eq(_buy(relaunched), Profile.ChangeResult.REFUSED, "%s, bought twice" % label)
			assert_eq(_launch().get_career().credits, 40, label)


func test_the_backup_is_used_and_the_caller_is_told() -> void:
	for text: String in DAMAGED:
		_use_new_dir()
		_launch().add_credits(100)
		_launch().add_credits(60)
		_write("profile.json", text)
		var profile := _launch()
		assert_eq(profile.load_result, Profile.LoadResult.FROM_BACKUP, text)
		assert_eq(profile.get_career().credits, 100, "without the last change")
		assert_eq(profile.add_credits(1), Profile.ChangeResult.SAVED)
		assert_eq(profile.load_result, Profile.LoadResult.LOADED, "nothing more to tell")
		assert_eq(_launch().get_career().credits, 101)
		assert_eq(_text_in("profile.damaged-1.json"), text, "kept")


func test_an_unusable_career_is_never_replaced_by_itself() -> void:
	for name: String in FILES:
		for text: String in DAMAGED + [NEWER] as Array[String]:
			_use_new_dir()
			_write(name, text)
			var profile := _launch()
			var label := "%s: %s" % [name, text]
			assert_eq(profile.load_result, Profile.LoadResult.UNUSABLE, label)
			assert_eq(profile.is_protected, text == NEWER, label)
			assert_eq(profile.add_credits(100), Profile.ChangeResult.UNUSABLE, label)
			assert_eq(profile.get_career().credits, 0)
			assert_eq(_files(), [name] as Array[String], label)
			assert_eq(_text_in(name), text)

			assert_true(profile.start_over(), label)
			assert_false(profile.is_protected)
			assert_eq(profile.add_credits(100), Profile.ChangeResult.SAVED, label)
			assert_eq(_launch().get_career().credits, 100)
			assert_eq(_text_in("profile.kept-1.json"), text, "kept")


# Nothing could be saved beside the file of a newer version, so playing on would be for
# nothing. It is put aside only if the player starts over.
func test_a_newer_file_with_a_good_backup_is_unusable() -> void:
	_launch().add_credits(100)
	_launch().add_credits(60)
	_write("profile.json", NEWER)
	var profile := _launch()
	assert_eq(profile.load_result, Profile.LoadResult.UNUSABLE)
	assert_eq(profile.get_career().credits, 0)
	assert_true(profile.start_over())
	assert_eq(_files().size(), 3, "the backup is kept as well")


# This copy started before there was a career, so it has nothing to put in its place.
func test_a_new_copy_does_not_replace_a_damaged_career() -> void:
	for text: String in DAMAGED + [NEWER] as Array[String]:
		_use_new_dir()
		var profile := _launch()
		_launch().add_credits(900)
		_write("profile.json", text)
		watch_signals(profile)
		assert_eq(profile.add_credits(5), Profile.ChangeResult.UNUSABLE, text)
		assert_signal_emit_count(profile, "changed", 1)
		assert_eq(profile.load_result, Profile.LoadResult.UNUSABLE, text)
		assert_eq(profile.is_protected, text == NEWER, text)
		assert_eq(_files(), ["profile.json"] as Array[String], text)
		assert_eq(_text_in("profile.json"), text)
		assert_eq(_launch().load_result, Profile.LoadResult.UNUSABLE)


# Once it has seen the career of another copy, it has one that it can save again. It says so
# if that was only the backup.
func test_a_new_copy_that_has_read_a_career_can_save_it() -> void:
	for has_backup: bool in [false, true]:
		_use_new_dir()
		var profile := _launch()
		_launch().add_credits(100)
		if has_backup:
			_launch().add_credits(60)
			_write("profile.json", "{")
		assert_eq(profile.spend_credits(5000), Profile.ChangeResult.REFUSED)
		assert_eq(profile.load_result, Profile.LoadResult.FROM_BACKUP if has_backup
				else Profile.LoadResult.LOADED)
		for name: String in _files():
			_write(name, "{")
		assert_eq(profile.add_credits(1), Profile.ChangeResult.SAVED)
		assert_eq(profile.load_result, Profile.LoadResult.LOADED)
		assert_eq(_launch().get_career().credits, 101)


# Without a good file, the damaged ones are all that is left of the career, also after they
# got another name. A crash there must not make the next start a new career.
func test_a_crash_while_saving_without_a_good_file() -> void:
	for names: Array[String] in [["profile.json"], FILES] as Array[Array]:
		for moves: int in names.size() + 1:
			_use_new_dir()
			var profile: FailingProfile = autofree(FailingProfile.new())
			profile.load_saved()
			profile.add_credits(100)
			if names.size() == 2:
				profile.add_credits(60)
			var credits := profile.get_career().credits
			for name: String in names:
				_write(name, "{")
			profile.moves_left = moves
			var label := "%s, stopped after %d" % [names, moves]
			assert_eq(profile.add_credits(5), Profile.ChangeResult.NOT_SAVED, label)

			var relaunched := _launch()
			assert_eq(relaunched.load_result, Profile.LoadResult.UNUSABLE, label)
			assert_eq(relaunched.add_credits(1), Profile.ChangeResult.UNUSABLE, label)
			# The copy that failed still knows the career.
			profile.moves_left = 1000
			assert_eq(profile.add_credits(5), Profile.ChangeResult.SAVED, label)
			assert_eq(_launch().get_career().credits, credits + 5, label)


# The old files stay, and must not ask the same question again.
func test_starting_over_is_final() -> void:
	_write("profile.damaged-1.json", "{")
	var profile := _launch()
	assert_eq(profile.load_result, Profile.LoadResult.UNUSABLE)
	assert_true(profile.start_over())
	assert_eq(profile.load_result, Profile.LoadResult.LOADED)
	assert_eq(_launch().load_result, Profile.LoadResult.LOADED)
	assert_eq(_launch().add_credits(5), Profile.ChangeResult.SAVED)
	assert_eq(_launch().get_career().credits, 5)
	assert_eq(_text_in("profile.damaged-1.json"), "{", "kept")


# A first save that was interrupted, and files of something else.
func test_other_files_do_not_make_a_new_player_a_problem() -> void:
	for name: String in ["profile.new.json", "best_times.damaged-1.json", "profile_2.kept-1.json"]:
		_write(name, "{")
	var profile := _launch()
	assert_eq(profile.load_result, Profile.LoadResult.NEW)
	assert_eq(profile.add_credits(5), Profile.ChangeResult.SAVED)


func test_a_folder_that_cannot_be_opened_is_no_new_player() -> void:
	_launch().add_credits(100)
	var dir := _temp_dir.get_current_dir()
	FileAccess.set_unix_permissions(dir, 0)
	if DirAccess.open(dir) != null:
		FileAccess.set_unix_permissions(dir, 0x1c0)
		pending("root can open every folder, and Windows has no such permissions")
		return
	var profile := _launch()
	assert_eq(profile.load_result, Profile.LoadResult.UNUSABLE)
	assert_true(profile.is_protected)
	FileAccess.set_unix_permissions(dir, 0x1c0)
	assert_eq(profile.load_saved(), Profile.LoadResult.LOADED)
	assert_eq(profile.get_career().credits, 100)


func test_trying_again_and_starting_over_find_a_repaired_file() -> void:
	_launch().add_credits(100)
	var good := _text_in("profile.json")
	for repaired: Callable in [
		func(profile: Profile) -> bool: return profile.load_saved() == Profile.LoadResult.LOADED,
		func(profile: Profile) -> bool: return profile.start_over(),
	] as Array[Callable]:
		_write("profile.json", "{")
		var profile := _launch()
		assert_eq(profile.load_result, Profile.LoadResult.UNUSABLE)
		_write("profile.json", good)
		assert_true(repaired.call(profile))
		assert_eq(profile.get_career().credits, 100)
		assert_eq(_files(), ["profile.json"] as Array[String])


func test_starting_over_can_fail_and_be_tried_again() -> void:
	for moves: int in 3:
		_use_new_dir()
		for name: String in FILES:
			_write(name, "{")
		var profile: FailingProfile = autofree(FailingProfile.new())
		profile.load_saved()
		profile.moves_left = moves
		assert_false(profile.start_over())
		assert_eq(profile.add_credits(1), Profile.ChangeResult.UNUSABLE, "still")
		assert_eq(_launch().load_result, Profile.LoadResult.UNUSABLE, "also after a crash")
		profile.moves_left = 1000
		assert_true(profile.start_over())
		assert_eq(profile.add_credits(1), Profile.ChangeResult.SAVED)
		assert_eq(_text_in("profile.kept-1.json") + _text_in("profile.kept-2.json"), "{{")


# The old backup must not become the career without a word.
func test_a_crash_while_starting_over() -> void:
	_launch().add_credits(100)
	_launch().add_credits(60)
	_write("profile.json", NEWER)
	var profile: FailingProfile = autofree(FailingProfile.new())
	profile.load_saved()
	profile.moves_left = 1
	assert_false(profile.start_over())
	assert_eq(_launch().load_result, Profile.LoadResult.UNUSABLE, "asks again")


# The career in memory is the newest there is.
func test_files_that_get_lost_while_playing() -> void:
	for text: String in ["", "{"]:
		for names: Array[String] in [["profile.json"], FILES] as Array[Array]:
			_use_new_dir()
			var profile := _launch()
			profile.add_credits(100)
			profile.add_credits(60)
			for name: String in names:
				if text == "":
					DirAccess.remove_absolute(_path(name))
				else:
					_write(name, text)
			assert_eq(profile.add_credits(1), Profile.ChangeResult.SAVED)
			assert_eq(_launch().get_career().credits, 161, "%s: %s" % [names, text])


# It may never have saved anything itself.
func test_the_file_gets_lost_after_reading_it() -> void:
	_launch().add_credits(100)
	_launch().add_credits(60)
	var profile := _launch()
	DirAccess.remove_absolute(_path("profile.json"))
	profile.add_credits(1)
	assert_eq(_launch().get_career().credits, 161, "read at the start")

	_launch().add_credits(1000)
	assert_eq(profile.spend_credits(5000), Profile.ChangeResult.REFUSED)
	assert_eq(profile.get_career().credits, 1161)
	DirAccess.remove_absolute(_path("profile.json"))
	profile.add_credits(1)
	assert_eq(_launch().get_career().credits, 1162, "read for a change")


# The other copy saved once, and crashed while it saved again. Its first save counts.
func test_another_copy_crashes() -> void:
	var profile := _launch()
	profile.add_credits(100)
	var other: FailingProfile = autofree(FailingProfile.new())
	other.load_saved()
	other.add_credits(60)
	other.moves_left = 1
	assert_eq(other.add_credits(1000), Profile.ChangeResult.NOT_SAVED)
	assert_eq(_files(), ["profile.backup.json", "profile.new.json"] as Array[String])
	profile.add_credits(5)
	assert_eq(_launch().get_career().credits, 165)


func test_a_newer_file_that_appears_while_playing_is_left_alone() -> void:
	var profile := _launch()
	profile.add_credits(100)
	_write("profile.json", NEWER)
	assert_eq(profile.change(func(_career: Career) -> bool:
		fail_test("nothing to decide, it cannot be saved")
		return true), Profile.ChangeResult.NOT_SAVED)
	assert_eq(profile.get_career().credits, 100)
	assert_eq(_text_in("profile.json"), NEWER)


func test_the_game_has_a_profile() -> void:
	assert_not_null(Profile.current)
	assert_eq(Profile.current.get_parent(), get_tree().root)


## Like a purchase: checks and changes several things together.
func _buy(profile: Profile) -> Profile.ChangeResult:
	return profile.change(func(career: Career) -> bool:
		if GRIP_KIT in career.owned_upgrades or not career.spend_credits(PRICE):
			return false
		career.owned_upgrades.append(GRIP_KIT)
		return true)


## A freshly started copy of the game, as far as the career goes.
func _launch() -> Profile:
	var profile: Profile = autofree(Profile.new())
	profile.load_saved()
	return profile


func _use_new_dir() -> void:
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())


func _path(file: String) -> String:
	return _temp_dir.get_current_dir().path_join(file)


func _write(file: String, text: String) -> void:
	FileAccess.open(_path(file), FileAccess.WRITE).store_string(text)


func _text_in(file: String) -> String:
	return FileAccess.get_file_as_string(_path(file))


func _files() -> Array[String]:
	var files: Array[String] = []
	files.assign(DirAccess.get_files_at(_temp_dir.get_current_dir()))
	return files
