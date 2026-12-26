class_name Profile extends Node
## The career of the player, loaded when the game starts and kept in
## [code]profile.json[/code]. It is an autoload. Reach it through [member current]: tools
## started with [code]-s[/code] cannot compile a script that uses the name of an autoload.
##
## Everything that changes the career goes through [method change], which changes and saves
## in one step:
## [codeblock]
## var result := Profile.current.change(func(career: Career) -> bool:
##     if &"grip_kit" in career.owned_upgrades or not career.spend_credits(60):
##         return false
##     career.owned_upgrades.append(&"grip_kit")
##     return true)
## [/codeblock]

## Emitted after the career has changed, also if another copy of the game changed it.
signal changed

## What came of loading the career. The first change that is saved turns NEW and
## FROM_BACKUP into LOADED.
enum LoadResult {
	## Nothing was saved yet, so this is a new career.
	NEW,
	LOADED,
	## The file was missing or damaged, so this is the career before the last change.
	FROM_BACKUP,
	## There is or was a career, but it cannot be used. Nothing can be changed until
	## [method load_saved] works or the player chooses to [method start_over].
	UNUSABLE,
}

## What came of one change. Unless it is SAVED, the change did not happen at all.
enum ChangeResult {
	SAVED,
	## The change itself said no, for example because of too few credits, or it was a mistake
	## in the code, which is reported as an error.
	REFUSED,
	## The file could not be written. Trying again may help.
	NOT_SAVED,
	## The career is [constant LoadResult.UNUSABLE], maybe only since now.
	UNUSABLE,
}

const FILE_NAME := "profile"
const VERSION := 1

## The one that the game uses.
static var current: Profile

## Read only.
var load_result := LoadResult.NEW
## If the career is unusable: whether its file is from a newer version of the game or cannot
## be opened right now, rather than damaged. Read only.
var is_protected := false

var _career := Career.new()
# The backup as this copy of the game last saw it.
var _known_backup: Dictionary = {}
# True while an edit runs.
var _is_changing := false
# Whether that edit has tried to change the career in another way.
var _is_nested := false


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	load_saved()


## Reads the career from its file and returns what came of it. The game does this when it
## starts. Call it again to retry.
func load_saved() -> LoadResult:
	var loaded := _open_file().load_with_source()
	_known_backup = loaded.backup
	is_protected = loaded.is_protected
	match loaded.source:
		SaveFile.Source.NOTHING:
			load_result = LoadResult.NEW
		SaveFile.Source.FILE:
			load_result = LoadResult.LOADED
		SaveFile.Source.BACKUP:
			load_result = LoadResult.FROM_BACKUP
		SaveFile.Source.UNUSABLE:
			load_result = LoadResult.UNUSABLE
	if is_protected:
		# Even with a good backup, nothing could be saved.
		load_result = LoadResult.UNUSABLE
	if load_result in [LoadResult.LOADED, LoadResult.FROM_BACKUP]:
		_career = Career.from_data(loaded.data)
	else:
		_career = Career.new()
	changed.emit()
	return load_result


## Returns a copy of the career, so changing it has no effect. If the career is unusable,
## it is a new one.
func get_career() -> Career:
	return _career.copy()


## Changes the career and saves it, or does neither.
##
## [param edit] gets a [Career], changes it as it likes and returns whether to go on:
## [code]func(career: Career) -> bool[/code]. It has to check everything it relies on in
## that career, which can be newer than what is on the screen, because another copy of the
## game may have changed the file. Changes of both are kept.
##
## Inside [param edit], use only the [Career] it gets. Calling this function there, or
## [method add_credits] or [method spend_credits] of the profile, refuses both changes.
func change(edit: Callable) -> ChangeResult:
	if _is_changing:
		_is_nested = true
		push_error("Change the career that the edit gets, not the profile.")
		return ChangeResult.REFUSED
	# An empty one, or one of an object that is gone, takes nothing.
	if edit.get_argument_count() != 1:
		push_error("An edit has to be a function that takes a career.")
		return ChangeResult.REFUSED
	if load_result == LoadResult.UNUSABLE:
		return ChangeResult.UNUSABLE
	var file := _open_file()
	var loaded := file.load_with_source()
	if load_result == LoadResult.NEW and loaded.source == SaveFile.Source.UNUSABLE:
		# Another copy of the game had a career, and there is none here to replace it with.
		load_saved()
		return ChangeResult.UNUSABLE
	if loaded.is_protected:
		return ChangeResult.NOT_SAVED
	var has_changed := _take_over(loaded)
	var draft := _career.copy()
	var result := ChangeResult.REFUSED
	_is_nested = false
	_is_changing = true
	var is_wanted := _is_wanted(edit, draft)
	# Not in that function, because a mistake in how the edit is called ends it early.
	_is_changing = false
	if is_wanted:
		result = _save(file, draft)
		has_changed = has_changed or result == ChangeResult.SAVED
	if has_changed:
		changed.emit()
	return result


## Adds [param amount] to the balance, which stops at [constant Career.MOST_CREDITS].
func add_credits(amount: int) -> ChangeResult:
	return change(func(career: Career) -> bool: return career.add_credits(amount))


## Takes [param amount] from the balance. Refused if there is not enough.
func spend_credits(amount: int) -> ChangeResult:
	return change(func(career: Career) -> bool: return career.spend_credits(amount))


## Begins a new career in place of an unusable one, whose files are renamed and kept. Only
## for when the player has chosen this. Returns whether there is a usable career now. If
## the old one can be used again after all, that one stays.
func start_over() -> bool:
	if load_saved() != LoadResult.UNUSABLE:
		return true
	var file := _open_file()
	if not file.set_aside() or not file.save_data(Career.new().to_data()):
		return false
	return load_saved() != LoadResult.UNUSABLE


# Runs the edit and returns whether to save what it did.
func _is_wanted(edit: Callable, draft: Career) -> bool:
	# Null after a script error, or if the edit forgets to return something.
	var answer: Variant = edit.call(draft)
	if not answer is bool:
		push_error("An edit has to return a bool: whether to go on.")
		return false
	return answer and not _is_nested


func _save(file: SaveFile, draft: Career) -> ChangeResult:
	var data := draft.to_data()
	if not Career.is_valid(data):
		push_warning("Refused an impossible change of the career: %s" % data)
		return ChangeResult.REFUSED
	var is_saved := file.save_data(data)
	_known_backup = file.load_with_source().backup
	if not is_saved:
		return ChangeResult.NOT_SAVED
	# Not the draft itself, because whoever changed it may still hold it.
	_career = Career.from_data(data)
	load_result = LoadResult.LOADED
	return ChangeResult.SAVED


# Takes over what another copy of the game has saved since. Returns whether that changed
# anything here.
func _take_over(loaded: SaveFile.Loaded) -> bool:
	# If the file got lost, the career in memory is newer than the backup, unless another
	# copy wrote that.
	if loaded.data.is_empty() or (loaded.source == SaveFile.Source.BACKUP
			and loaded.data == _known_backup):
		return false
	_known_backup = loaded.backup
	var saved := Career.from_data(loaded.data)
	if saved.to_data() == _career.to_data():
		return false
	_career = saved
	load_result = LoadResult.LOADED if loaded.source == SaveFile.Source.FILE \
			else LoadResult.FROM_BACKUP
	return true


# Tests replace this to make saving fail.
func _open_file() -> SaveFile:
	return SaveFile.new(FILE_NAME, VERSION, Career.is_valid)
