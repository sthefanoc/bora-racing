class_name CareerEvents
## All cups and events of the career. Saves name them by their [code]id[/code].

## In the order in which the career screen shows them.
const CUPS: Array[CareerCup] = [
	preload("res://career/practice_cup.tres"),
]


## Returns the event with this ID, or null.
static func find_event(id: StringName) -> CareerEvent:
	for cup: CareerCup in CUPS:
		for event: CareerEvent in cup.events:
			if event.id == id:
				return event
	return null


## Returns the cup that [param event] decides, or null if it is not the last of any.
static func find_cup_decided_by(event: CareerEvent) -> CareerCup:
	for cup: CareerCup in CUPS:
		if cup.events[-1] == event:
			return cup
	return null


## Returns whether the player of [param career] can drive [param event]. This is worked out
## each time and not saved, so an event that is added later is open to those who already
## did what opens it.
static func is_open(event: CareerEvent, career: Career) -> bool:
	if event.is_open_from_start:
		return true
	for cup: CareerCup in CUPS:
		for other: CareerEvent in cup.events:
			if other.unlocks == event.id and _is_done(other, career):
				return true
	return false


# The last event of a cup has to be won, any other only finished.
static func _is_done(event: CareerEvent, career: Career) -> bool:
	var cup := find_cup_decided_by(event)
	return event.id in career.finished_events if cup == null \
			else cup.id in career.completed_cups


## Returns the event to suggest next: the first open one that is not finished yet, or not
## won if it decides a cup. If there is none, it is the very first one.
static func get_suggested(career: Career) -> CareerEvent:
	for cup: CareerCup in CUPS:
		for event: CareerEvent in cup.events:
			if is_open(event, career) and not _is_done(event, career):
				return event
	return CUPS[0].events[0]
