class_name Career extends RefCounted
## What the game remembers about a career. [Profile] holds the one of the player, and
## saves it. A new one has no credits and only the starter car.
##
## IDs are stable names such as [code]starter[/code]. An ID that this version of the game
## does not know is no mistake: it is kept and saved again, so that nothing is lost if the
## item comes back. So use [method get_car_to_drive] and [method get_upgrades_to_use] to
## find out what to race with.

const STARTER_STATS: CarStats = preload("res://car/starter_stats.tres")
## Far more than everything in the shop costs together.
const MOST_CREDITS := 999_999

const _CREDITS := "credits"
const _OWNED_CARS := "owned_cars"
const _OWNED_UPGRADES := "owned_upgrades"
const _SELECTED_CAR := "selected_car"
const _EQUIPPED := "equipped_upgrades"
const _FINISHED_EVENTS := "finished_events"
const _COMPLETED_CUPS := "completed_cups"
## Fields that the first careers were saved without, with the value that stands for them
## there. Every new field belongs in here. docs/architecture.md says when it needs a new
## version of the file instead.
const _ADDED_LATER: Dictionary = {_COMPLETED_CUPS: []}

## From 0 to [constant MOST_CREDITS].
var credits := 0
## The starter car is always one of them.
var owned_cars: Array[StringName] = [STARTER_STATS.id]
## An upgrade is bought once and fits every car.
var owned_upgrades: Array[StringName] = []
## One of [member owned_cars].
var selected_car := STARTER_STATS.id
## The upgrades in use, whichever car is selected. All are in [member owned_upgrades].
var equipped_upgrades: Array[StringName] = []
## Events that the player finished at least once. [method CareerEvents.is_open] works out
## from these and the cups which events are open.
var finished_events: Array[StringName] = []
## Cups whose last event the player won.
var completed_cups: Array[StringName] = []


## Adds a reward. The balance stops at [constant MOST_CREDITS]. Returns false and changes
## nothing if [param amount] is negative.
func add_credits(amount: int) -> bool:
	if amount < 0:
		return false
	credits += mini(amount, MOST_CREDITS - credits)
	return true


## Takes away [param amount]. Returns false and changes nothing if there is not enough, or
## if it is negative.
func spend_credits(amount: int) -> bool:
	if amount < 0 or amount > credits:
		return false
	credits -= amount
	return true


## Returns the selected car, or the starter car if the selected one is not in
## [param known_cars], the IDs in the catalog.
func get_car_to_drive(known_cars: Array[StringName]) -> StringName:
	return selected_car if selected_car in known_cars else STARTER_STATS.id


## Returns the upgrades in use that are in [param known_upgrades], the IDs in the catalog.
func get_upgrades_to_use(known_upgrades: Array[StringName]) -> Array[StringName]:
	return equipped_upgrades.filter(func(id: StringName) -> bool: return id in known_upgrades)


func copy() -> Career:
	return from_data(to_data())


## Returns everything in a form that JSON can hold.
func to_data() -> Dictionary:
	return {
		_CREDITS: credits,
		_OWNED_CARS: _to_strings(owned_cars),
		_OWNED_UPGRADES: _to_strings(owned_upgrades),
		_SELECTED_CAR: String(selected_car),
		_EQUIPPED: _to_strings(equipped_upgrades),
		_FINISHED_EVENTS: _to_strings(finished_events),
		_COMPLETED_CUPS: _to_strings(completed_cups),
	}


## Returns the career in [param data], which has to be valid.
static func from_data(data: Dictionary) -> Career:
	data = data.merged(_ADDED_LATER)
	var career := Career.new()
	career.credits = roundi(data[_CREDITS] as float)
	career.owned_cars = _to_ids(data[_OWNED_CARS] as Array)
	career.owned_upgrades = _to_ids(data[_OWNED_UPGRADES] as Array)
	career.selected_car = StringName(data[_SELECTED_CAR] as String)
	career.equipped_upgrades = _to_ids(data[_EQUIPPED] as Array)
	career.finished_events = _to_ids(data[_FINISHED_EVENTS] as Array)
	career.completed_cups = _to_ids(data[_COMPLETED_CUPS] as Array)
	return career


## Returns whether [param data] is a possible career. It can be anything that a file or
## [method to_data] can contain. IDs that the game does not know are fine.
static func is_valid(data: Dictionary) -> bool:
	data = data.merged(_ADDED_LATER)
	var amount: Variant = data.get(_CREDITS)
	# All numbers from JSON are floats.
	if not (amount is float or amount is int):
		return false
	if amount < 0 or amount > MOST_CREDITS or amount != floorf(amount as float):
		return false
	for key: String in [_OWNED_CARS, _OWNED_UPGRADES, _EQUIPPED, _FINISHED_EVENTS,
			_COMPLETED_CUPS]:
		if not _is_id_list(data.get(key)):
			return false
	var cars: Array = data[_OWNED_CARS]
	if not String(STARTER_STATS.id) in cars or not data.get(_SELECTED_CAR) in cars:
		return false
	for upgrade: String in data[_EQUIPPED]:
		if not upgrade in data[_OWNED_UPGRADES]:
			return false
	return true


# Every ID may be in a list only once.
static func _is_id_list(value: Variant) -> bool:
	if not value is Array:
		return false
	var seen: Dictionary[String, bool] = {}
	for id: Variant in value:
		if not id is String or not (id as String).is_valid_ascii_identifier() or seen.has(id):
			return false
		seen[id] = true
	return true


static func _to_strings(ids: Array) -> Array:
	return ids.map(func(id: StringName) -> String: return String(id))


static func _to_ids(strings: Array) -> Array[StringName]:
	var ids: Array[StringName] = []
	for text: String in strings:
		ids.append(StringName(text))
	return ids
