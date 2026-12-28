extends GutTest
## Checks that a save survives crashes at any moment, that damaged files cannot do
## harm, and that no file is lost that someone could still want.

const TempFolder := preload("res://tests/temp_folder.gd")
const NAME := "things"
const VERSION := 2
const GOOD := '{"version": 2, "count": %d}'
## What can be in a file that is not a valid save.
const DAMAGED: Array[String] = [
	"", " ", "{", "null", "7", "[]", "[{}]", '"text"', "{}", "not json at all",
	'{"version": 2, "count": 5', '{"count": 5}', '{"version": 2}',
	'{"version": "2", "count": 5}', '{"version": null, "count": 5}',
	'{"version": true, "count": 5}', '{"version": [2], "count": 5}',
	'{"version": 0, "count": 5}', '{"version": -2, "count": 5}',
	'{"version": 1.5, "count": 5}', '{"version": 2, "count": "5"}',
	'{"version": 2, "count": NaN}', '{"version": 2, "count": -5}',
]
const NEWER: Array[String] = ['{"version": 3, "count": 5}', '{"version": 2.5}', '{"version": 99}']

var _temp_dir: DirAccess
var _chosen_dir: String


## Stops after some of the renames, as if the game had crashed there.
class InterruptedFile extends SaveFile:
	var moves_left := 0

	func _move(from: String, to: String) -> bool:
		moves_left -= 1
		return moves_left >= 0 and super(from, to)


class MoveRecorder extends SaveFile:
	var overwritten: Array[String] = []

	func _move(from: String, to: String) -> bool:
		if FileAccess.file_exists(to):
			overwritten.append(to.get_file())
		return super(from, to)


func before_each() -> void:
	_chosen_dir = OS.get_environment(SaveLocation.ENVIRONMENT_VARIABLE)
	_use_new_dir()


func after_each() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _chosen_dir)
	_temp_dir = null


func test_nothing_saved_yet() -> void:
	assert_eq(_open().load_data(), {})
	assert_eq(_files(), [] as Array[String], "reading creates nothing")


func test_saves_and_keeps_the_one_before() -> void:
	for count: int in [1, 2, 3]:
		assert_true(_open().save_data({"count": count}))
		assert_eq(_open().load_data(), {"version": 2.0, "count": float(count)})
	assert_eq(_files(), ["things.backup.json", "things.json"] as Array[String])
	assert_eq(_count_in("things.backup.json"), 2)


func test_creates_the_folder() -> void:
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _path("a/b"))
	assert_true(_open().save_data({"count": 1}))
	assert_eq(_open().load_data().get("count"), 1.0)


func test_damaged_files_are_kept_and_the_backup_is_used() -> void:
	for text: String in DAMAGED:
		_use_new_dir()
		_write("things.json", text)
		assert_eq(_open().load_data(), {}, "no backup: %s" % text)
		_write("things.backup.json", GOOD % 4)
		assert_eq(_open().load_data().get("count"), 4.0, "backup: %s" % text)
		assert_eq(_text_in("things.json"), text, "reading changes nothing")

		assert_true(_open().save_data({"count": 6}), text)
		assert_eq(_open().load_data().get("count"), 6.0)
		assert_eq(_text_in("things.damaged-1.json"), text, "kept")
		assert_eq(_count_in("things.backup.json"), 4, "the good backup stays")


func test_bytes_that_are_no_text() -> void:
	var file := FileAccess.open(_path("things.json"), FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0, 255, 254, 123, 0, 200]))
	file.close()
	assert_eq(_open().load_data(), {})
	assert_true(_open().save_data({"count": 1}))
	assert_eq(FileAccess.get_file_as_bytes(_path("things.damaged-1.json")).size(), 6)


func test_every_damaged_file_gets_its_own_name() -> void:
	for number: int in [1, 2, 3]:
		_write("things.json", "damaged %d" % number)
		assert_true(_open().save_data({"count": number}))
	for number: int in [1, 2, 3]:
		assert_eq(_text_in("things.damaged-%d.json" % number), "damaged %d" % number)


func test_a_damaged_backup_is_kept_too() -> void:
	_write("things.json", GOOD % 1)
	_write("things.backup.json", "damaged")
	assert_true(_open().save_data({"count": 2}))
	assert_eq(_text_in("things.damaged-1.json"), "damaged")
	assert_eq(_count_in("things.backup.json"), 1)
	assert_eq(_count_in("things.json"), 2)


func test_a_newer_file_is_never_touched() -> void:
	for text: String in NEWER:
		for name: String in ["things.json", "things.backup.json"]:
			_use_new_dir()
			_write(name, text)
			assert_eq(_open().load_data(), {}, text)
			assert_false(_open().save_data({"count": 6}), text)
			assert_eq(_files(), [name] as Array[String])
			assert_eq(_text_in(name), text)


func test_the_backup_is_read_beside_a_newer_file() -> void:
	_write("things.json", NEWER[0])
	_write("things.backup.json", GOOD % 4)
	assert_eq(_open().load_data().get("count"), 4.0)


# It may be fine, so it must not be set aside as damaged.
func test_a_file_that_cannot_be_opened_is_never_touched() -> void:
	for name: String in ["things.json", "things.backup.json"]:
		_use_new_dir()
		var text := GOOD % 5
		_write(name, text)
		FileAccess.set_unix_permissions(_path(name), 0)
		if FileAccess.open(_path(name), FileAccess.READ) != null:
			pending("root can open every file, and Windows has no such permissions")
			return
		assert_eq(_open().load_data(), {}, name)
		assert_false(_open().save_data({"count": 6}), name)
		assert_eq(_files(), [name] as Array[String])
		FileAccess.set_unix_permissions(_path(name),
				FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
		assert_eq(_text_in(name), text)


func test_impossible_data_is_not_saved() -> void:
	assert_true(_open().save_data({"count": 1}))
	for data: Dictionary in [{}, {"count": -1}, {"count": "2"}] as Array[Dictionary]:
		assert_false(_open().save_data(data), str(data))
		assert_eq(_open().load_data().get("count"), 1.0)


# A folder in the way makes writing fail.
func test_a_failed_save_leaves_the_last_one() -> void:
	assert_true(_open().save_data({"count": 1}))
	DirAccess.make_dir_absolute(_path("things.new.json"))
	assert_false(_open().save_data({"count": 2}))
	assert_eq(_open().load_data().get("count"), 1.0)
	DirAccess.remove_absolute(_path("things.new.json"))
	assert_true(_open().save_data({"count": 3}), "works again")
	assert_eq(_open().load_data().get("count"), 3.0)


func test_a_save_interrupted_while_writing() -> void:
	assert_true(_open().save_data({"count": 1}))
	for length: int in (GOOD % 2).length():
		_write("things.new.json", (GOOD % 2).left(length))
		assert_eq(_open().load_data().get("count"), 1.0)
	assert_true(_open().save_data({"count": 3}))
	assert_eq(_files(), ["things.backup.json", "things.json"] as Array[String])
	assert_eq(_count_in("things.json"), 3)


# Whatever was there before, stopping between any two steps leaves a good save, and
# the next save works.
func test_a_save_interrupted_between_the_steps() -> void:
	var starts: Array[Array] = [
		# The file, the backup, the count that may not be lost, renames for a save.
		[GOOD % 2, GOOD % 1, 2.0, 2],
		[GOOD % 2, null, 2.0, 2],
		[GOOD % 2, "damaged", 2.0, 3],
		["damaged", GOOD % 1, 1.0, 2],
		[null, GOOD % 1, 1.0, 1],
		[null, null, null, 1],
		["damaged", "damaged too", null, 3],
	]
	for start: Array in starts:
		for moves: int in (start[3] as int) + 1:
			_use_new_dir()
			if start[0] != null:
				_write("things.json", start[0] as String)
			if start[1] != null:
				_write("things.backup.json", start[1] as String)
			var label := "%s, stopped after %d" % [start, moves]
			var file := InterruptedFile.new(NAME, VERSION, _is_valid)
			file.moves_left = moves
			var is_complete: bool = moves == start[3]
			assert_eq(file.save_data({"count": 3}), is_complete, label)
			assert_eq(_open().load_data().get("count"), 3.0 if is_complete else start[2], label)

			assert_true(_open().save_data({"count": 4}), "%s, then again" % label)
			assert_eq(_open().load_data().get("count"), 4.0, label)
			for text: Variant in [start[0], start[1]]:
				if text is String and (text as String).begins_with("damaged"):
					assert_true(_is_anywhere(text as String), "%s keeps %s" % [label, text])


# Windows cannot rename onto a file. Godot deletes it first, and the game could
# crash right then.
func test_nothing_is_ever_renamed_onto_the_current_file() -> void:
	var file := MoveRecorder.new(NAME, VERSION, _is_valid)
	for count: int in [1, 2, 3]:
		assert_true(file.save_data({"count": count}))
	_write("things.json", "damaged")
	assert_true(file.save_data({"count": 4}))
	assert_eq(file.overwritten, ["things.backup.json"] as Array[String])


func _is_valid(data: Dictionary) -> bool:
	return data.get("count") is float and data["count"] >= 0.0


func _open() -> SaveFile:
	return SaveFile.new(NAME, VERSION, _is_valid)


func _use_new_dir() -> void:
	_temp_dir = TempFolder.create()
	OS.set_environment(SaveLocation.ENVIRONMENT_VARIABLE, _temp_dir.get_current_dir())


func _path(file: String) -> String:
	return _temp_dir.get_current_dir().path_join(file)


func _write(file: String, text: String) -> void:
	FileAccess.open(_path(file), FileAccess.WRITE).store_string(text)


func _text_in(file: String) -> String:
	return FileAccess.get_file_as_string(_path(file))


func _count_in(file: String) -> int:
	var data: Dictionary = JSON.parse_string(_text_in(file))
	return roundi(data["count"] as float)


func _files() -> Array[String]:
	var files: Array[String] = []
	files.assign(DirAccess.get_files_at(_temp_dir.get_current_dir()))
	return files


func _is_anywhere(text: String) -> bool:
	return _files().any(func(file: String) -> bool: return _text_in(file) == text)
