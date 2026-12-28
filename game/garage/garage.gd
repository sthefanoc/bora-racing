class_name Garage
## Buys items and chooses what to race with. Every function changes the career in a single
## [method Profile.change], so it happens completely and is saved, or not at all.
##
## Before each change the item and the credits are checked in the saved career, whatever
## the screen shows. So a second press or another copy of the game cannot pay twice.

## What came of a request. Unless it is DONE, nothing has changed.
enum Result {
	## Also if the item already was as wanted.
	DONE,
	## [Catalog] has no such item, or it is the wrong kind, such as a car to equip.
	UNKNOWN_ITEM,
	ALREADY_OWNED,
	NOT_ENOUGH_CREDITS,
	## Only owned items can be used.
	NOT_OWNED,
	## The file could not be written. Trying again may help.
	NOT_SAVED,
	## The career could not be loaded. See [constant Profile.LoadResult.UNUSABLE].
	CAREER_UNUSABLE,
}

## What an item is to the player.
enum State {
	TOO_EXPENSIVE,
	## Can be bought.
	AVAILABLE,
	## Owned, but not in use.
	OWNED,
	## The car or one of the upgrades of the next race.
	IN_USE,
}


## One item as the garage shows it.
class Offer:
	var item: ShopItem
	var state: State
	## The credits that are missing to buy it. 0 unless it is TOO_EXPENSIVE.
	var missing_credits := 0


## Buys the car or upgrade with this ID and puts it to use at once: a car is selected, an
## upgrade is equipped.
static func buy(id: StringName, profile := Profile.current) -> Result:
	return _change(profile, func(career: Career) -> Result:
		var item := Catalog.find_item(id)
		if item == null:
			return Result.UNKNOWN_ITEM
		if _is_owned(item, career):
			return Result.ALREADY_OWNED
		if not career.spend_credits(item.price):
			return Result.NOT_ENOUGH_CREDITS
		if item is CarModel:
			career.owned_cars.append(id)
			career.selected_car = id
		else:
			career.owned_upgrades.append(id)
			career.equipped_upgrades.append(id)
		return Result.DONE)


## Chooses the car for the next races.
static func select_car(id: StringName, profile := Profile.current) -> Result:
	return _change(profile, func(career: Career) -> Result:
		var refusal := _check_use(Catalog.find_car(id), career)
		if refusal == Result.DONE:
			career.selected_car = id
		return refusal)


## Puts an upgrade to use, whichever car is selected.
static func equip(id: StringName, profile := Profile.current) -> Result:
	return _change(profile, func(career: Career) -> Result:
		var refusal := _check_use(Catalog.find_upgrade(id), career)
		if refusal == Result.DONE and id not in career.equipped_upgrades:
			career.equipped_upgrades.append(id)
		return refusal)


## Races on without an upgrade. It stays owned.
static func remove(id: StringName, profile := Profile.current) -> Result:
	return _change(profile, func(career: Career) -> Result:
		var refusal := _check_use(Catalog.find_upgrade(id), career)
		if refusal == Result.DONE:
			career.equipped_upgrades.erase(id)
		return refusal)


## Returns every item of the catalog, cars first, as it is to the owner of [param career].
## It only looks, so a screen can call it as often as it likes.
static func get_offers(career: Career) -> Array[Offer]:
	var offers: Array[Offer] = []
	for item: ShopItem in Catalog.get_items():
		offers.append(get_offer(item, career))
	return offers


## Returns [param item] as it is to the owner of [param career].
static func get_offer(item: ShopItem, career: Career) -> Offer:
	var offer := Offer.new()
	offer.item = item
	if _is_owned(item, career):
		var loadout := Loadout.from_career(career)
		var is_used := item == loadout.car or (item is Upgrade and item in loadout.upgrades)
		offer.state = State.IN_USE if is_used else State.OWNED
	elif item.price > career.credits:
		offer.state = State.TOO_EXPENSIVE
		offer.missing_credits = item.price - career.credits
	else:
		offer.state = State.AVAILABLE
	return offer


static func _is_owned(item: ShopItem, career: Career) -> bool:
	return item.id in (career.owned_cars if item is CarModel else career.owned_upgrades)


# Returns DONE if the item can be used. It is null if the catalog does not know it.
static func _check_use(item: ShopItem, career: Career) -> Result:
	if item == null:
		return Result.UNKNOWN_ITEM
	return Result.DONE if _is_owned(item, career) else Result.NOT_OWNED


# Runs one request, a func(career: Career) -> Result, on the career that is saved now.
static func _change(profile: Profile, request: Callable) -> Result:
	# In a list, because a lambda cannot assign to variables outside of it. What stays here
	# if the request succeeds but the profile does not save it is the answer then.
	var answer: Array[Result] = [Result.NOT_SAVED]
	var change := profile.change(func(career: Career) -> bool:
		var before := career.to_data()
		var result: Result = request.call(career)
		if result == Result.DONE and career.to_data() != before:
			return true
		# Refused, or already as wanted. There is nothing to save.
		answer[0] = result
		return false)
	match change:
		Profile.ChangeResult.SAVED:
			return Result.DONE
		Profile.ChangeResult.UNUSABLE:
			return Result.CAREER_UNUSABLE
	return answer[0]
