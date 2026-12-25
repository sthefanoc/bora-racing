class_name DifficultySettings
## The level that the player chose for races against the computer. Kept after the game is
## closed.

## From easy to hard, the order in which the start screen goes through them.
const LEVELS: Array[Difficulty] = [
	preload("res://race/difficulty/easy.tres"),
	preload("res://race/difficulty/normal.tres"),
	preload("res://race/difficulty/hard.tres"),
]
const DEFAULT: Difficulty = preload("res://race/difficulty/normal.tres")
const FILE_NAME := "difficulty"
const VERSION := 1
const _LEVEL := "level"

# Null until someone asks for it.
static var _level: Difficulty


static func get_level() -> Difficulty:
	if _level == null:
		load_saved()
	return _level


## Reads the choice from the save file. Without a usable one it is [constant DEFAULT].
## The game does this by itself. Tests call it to start from what is saved.
static func load_saved() -> void:
	var data := _open_file().load_data()
	_level = DEFAULT if data.is_empty() else _find(data[_LEVEL])


## Goes on to the next level, and from the last to the first, and saves it. Returns
## whether that worked. If not, the choice still counts until the game closes.
static func choose_next() -> bool:
	_level = LEVELS[(LEVELS.find(get_level()) + 1) % LEVELS.size()]
	return _open_file().save_data({_LEVEL: String(_level.id)})


# Takes anything that a file can contain.
static func _find(id: Variant) -> Difficulty:
	for level: Difficulty in LEVELS:
		if id is String and id == String(level.id):
			return level
	return null


static func _open_file() -> SaveFile:
	return SaveFile.new(FILE_NAME, VERSION, func(data: Dictionary) -> bool:
		return _find(data.get(_LEVEL)) != null)
