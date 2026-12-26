class_name CareerReward extends RefCounted
## What the player gets for one finished career race: the prize, the next event and maybe
## the cup. All of it is saved in one step, and only once.

## Read only.
var event: CareerEvent
## Where the player finished, from 1. Read only.
var position: int
## The prize in credits. Read only.
var credits: int
## The cup that this race won, or null. Read only.
var cup: CareerCup
## Whether the player has it. Read only.
var is_paid := false
## The balance after paying. Read only.
var balance := 0
## The event that this race opened, or null if it already was open. Read only.
var unlocked: CareerEvent


func _init(for_event: CareerEvent, finished_in: int) -> void:
	event = for_event
	position = finished_in
	credits = event.get_prize(position)
	if position == 1:
		cup = CareerEvents.find_cup_decided_by(event)


## Pays and saves, unless that is done already. Returns whether the player has the reward.
## If not, nothing has changed, and it can be tried again.
func pay() -> bool:
	if not is_paid:
		if Profile.current.load_result == Profile.LoadResult.UNUSABLE:
			# It may have been repaired since.
			Profile.current.load_saved()
		is_paid = Profile.current.change(_add_to) == Profile.ChangeResult.SAVED
		if is_paid:
			balance = Profile.current.get_career().credits
	return is_paid


func _add_to(career: Career) -> bool:
	var next := CareerEvents.find_event(event.unlocks)
	if position > 1 and CareerEvents.find_cup_decided_by(event) != null:
		next = null
	unlocked = null
	if next != null and not CareerEvents.is_open(next, career):
		unlocked = next
		career.unlocked_events.append(next.id)
	if event.id not in career.finished_events:
		career.finished_events.append(event.id)
	if cup != null and cup.id not in career.completed_cups:
		career.completed_cups.append(cup.id)
	return career.add_credits(credits)
