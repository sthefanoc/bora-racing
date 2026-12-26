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


## Returns whether the player of [param career] can drive [param event].
static func is_open(event: CareerEvent, career: Career) -> bool:
	return event.is_open_from_start or event.id in career.unlocked_events


## Returns the event to suggest next: the first open one that is not finished yet, or the
## very first one if there is none.
static func get_suggested(career: Career) -> CareerEvent:
	for cup: CareerCup in CUPS:
		for event: CareerEvent in cup.events:
			if is_open(event, career) and event.id not in career.finished_events:
				return event
	return CUPS[0].events[0]
