class_name CareerEvent extends Resource
## One event of the career: which race to drive, what it pays and what comes after it.
##
## To add one, make a file like [code]practice_1.tres[/code] and put it into a [CareerCup].

## Identifies the event in the save file, so do not change it later.
@export var id: StringName
## The name that players see.
@export var title := ""
@export var track: PackedScene
@export_range(1, 20) var lap_count := Race.LAP_COUNT
## Whether the charging strips of the track are in use. The first event of a cup is a clean
## race without them.
@export var has_charging := true
## How well the computer drives. The level that players choose for single races does not
## count here.
@export var level: Difficulty
## Credits for each position, first place first. Later positions get nothing.
@export var prizes: Array[int] = [100, 60]
## The [member id] of the event that opens once this one is finished, in this cup or
## another. The last event of a cup opens it only for the winner. Empty if there is none.
@export var unlocks: StringName
## Whether everyone can drive it from the beginning, as with the first event.
@export var is_open_from_start := false


## Returns the credits for finishing in [param position], which begins at 1.
func get_prize(position: int) -> int:
	return prizes[position - 1] if position <= prizes.size() else 0
