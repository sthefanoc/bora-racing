class_name Loadout extends RefCounted
## What to race with in the career: a car and the upgrades on it. [method from_career]
## makes one from what the player chose in the garage:
## [codeblock]
## Loadout.from_career(Profile.current.get_career()).apply_to(car)
## [/codeblock]
## It does not follow later changes of the career.

var car: CarModel = Catalog.STARTER
var upgrades: Array[Upgrade] = []


## Returns the selected car and the equipped upgrades of [param career]. IDs that the
## catalog does not know are left out, and the starter car replaces an unknown car. The
## career keeps them.
static func from_career(career: Career) -> Loadout:
	var loadout := Loadout.new()
	loadout.car = Catalog.find_car(career.get_car_to_drive(_get_ids(Catalog.CARS)))
	for id: StringName in career.get_upgrades_to_use(_get_ids(Catalog.UPGRADES)):
		loadout.upgrades.append(Catalog.find_upgrade(id))
	return loadout


## Returns what the player would race with after choosing [param item], or after taking it
## off if it is an upgrade that is in use. This loadout stays as it is.
func switch_to(item: ShopItem) -> Loadout:
	var other := Loadout.new()
	other.car = item if item is CarModel else car
	other.upgrades = upgrades.duplicate()
	if item is Upgrade:
		if item in upgrades:
			other.upgrades.erase(item)
		else:
			other.upgrades.append(item)
	return other


## Returns how the car drives with the upgrades, as a copy.
func get_stats() -> CarStats:
	return car.get_stats(upgrades)


## Turns [param target] into this car. Its driver, color and tag stay.
func apply_to(target: Car) -> void:
	car.apply_to(target, upgrades)


static func _get_ids(items: Array) -> Array[StringName]:
	var ids: Array[StringName] = []
	for item: ShopItem in items:
		ids.append(item.id)
	return ids
