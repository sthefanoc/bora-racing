class_name SaveFile extends RefCounted
## One JSON file in the save folder. It is written so that a crash cannot destroy
## what was saved before, and read without trusting what is in it.
##
## Beside [code]name.json[/code] there can be [code]name.backup.json[/code] with
## the save before this one, [code]name.new.json[/code] from a save that was
## interrupted, and [code]name.damaged-1.json[/code] and so on: files that could
## not be read, kept in case someone can repair them.
##
## Only [method save_data] changes files. Reading never does.

enum _State {
	MISSING,
	VALID,
	## Not a save file, or one with impossible values.
	DAMAGED,
	## Written by a newer version of the game, or impossible to open right now. The
	## file may be fine, so it has to stay where it is.
	PROTECTED,
}

const _VERSION_KEY := "version"

var _path: String
var _backup_path: String
var _new_path: String
var _version: int
var _is_valid: Callable


class _Content:
	var state := _State.DAMAGED
	var data: Dictionary = {}


## [param name] is the file name without its extension. A file with a version above
## [param version] is never replaced. Before raising it, teach this class to convert
## older files, which count as damaged until then.
##
## [param is_valid] gets the [Dictionary] from a file and returns whether every value
## in it makes sense. JSON has no integers, so all numbers in it are floats.
func _init(name: String, version: int, is_valid: Callable) -> void:
	var base := SaveLocation.get_dir().path_join(name)
	_path = base + ".json"
	_backup_path = base + ".backup.json"
	_new_path = base + ".new.json"
	_version = version
	_is_valid = is_valid


## Returns the saved data, or that of the backup if the file is missing, damaged or
## from a newer version. Returns an empty [Dictionary] if there is neither.
func load_data() -> Dictionary:
	for path: String in [_path, _backup_path]:
		var content := _read(path)
		if content.state == _State.VALID:
			return content.data
	return {}


## Replaces the saved data and returns whether that worked. If not, the last good
## save is still there, as the file or as its backup.
func save_data(data: Dictionary) -> bool:
	var current := _read(_path)
	var backup := _read(_backup_path)
	if current.state == _State.PROTECTED or backup.state == _State.PROTECTED:
		return _fail("%s is from a newer version or cannot be opened" % _path)
	if not _write_new(data):
		return _fail("cannot write %s" % _new_path)

	# From here on files are only renamed, and never onto the current one: Windows
	# would delete that first, and a crash in between would lose it.
	if current.state == _State.DAMAGED and not _move(_path, _find_free_path()):
		return _fail("cannot set aside the damaged %s" % _path)
	if backup.state == _State.DAMAGED and not _move(_backup_path, _find_free_path()):
		return _fail("cannot set aside the damaged %s" % _backup_path)
	if current.state == _State.VALID and not _move(_path, _backup_path):
		return _fail("cannot replace %s" % _backup_path)
	if not _move(_new_path, _path):
		return _fail("cannot rename %s" % _new_path)
	return true


func _read(path: String) -> _Content:
	var content := _Content.new()
	if not FileAccess.file_exists(path):
		content.state = _State.MISSING
		return content
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		content.state = _State.PROTECTED
		return content
	var json := JSON.new()
	# Unlike JSON.parse_string(), this reports no error to the console.
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return content
	content.data = json.data
	var version: Variant = content.data.get(_VERSION_KEY)
	if not version is float:
		return content
	if version > _version:
		content.state = _State.PROTECTED
	elif version == _version and _is_valid.call(content.data):
		content.state = _State.VALID
	return content


# Reads the file back, because a full disk may only show up there.
func _write_new(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(_new_path.get_base_dir())
	var document := data.duplicate()
	document[_VERSION_KEY] = _version
	var text := JSON.stringify(document, "\t", true, true)
	var file := FileAccess.open(_new_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return FileAccess.get_file_as_string(_new_path) == text \
			and _read(_new_path).state == _State.VALID


func _find_free_path() -> String:
	var number := 1
	while FileAccess.file_exists(_get_damaged_path(number)):
		number += 1
	return _get_damaged_path(number)


func _get_damaged_path(number: int) -> String:
	return "%s.damaged-%d.json" % [_path.get_basename(), number]


# Tests replace this to stop a save halfway.
func _move(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(from, to) == OK


func _fail(reason: String) -> bool:
	push_warning("Not saved: %s." % reason)
	return false
