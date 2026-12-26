class_name Catalog
## Everything that can be owned. Saves and other code name an item by its [code]id[/code].

## In the order in which the garage shows them.
const CARS: Array[CarModel] = [
	preload("res://garage/starter_car.tres"),
	preload("res://garage/lightweight_car.tres"),
]
const UPGRADES: Array[Upgrade] = [
	preload("res://garage/grip_kit.tres"),
]
## The car that every player has.
const STARTER: CarModel = preload("res://garage/starter_car.tres")


## Returns the car with this ID, or null. A save can name one that no longer exists.
static func find_car(id: StringName) -> CarModel:
	for car: CarModel in CARS:
		if car.id == id:
			return car
	return null


## Returns the upgrade with this ID, or null.
static func find_upgrade(id: StringName) -> Upgrade:
	for upgrade: Upgrade in UPGRADES:
		if upgrade.id == id:
			return upgrade
	return null


## Returns the car or upgrade with this ID, or null. No two items share an ID.
static func find_item(id: StringName) -> ShopItem:
	var car := find_car(id)
	return car if car != null else find_upgrade(id)


## Returns all cars and then all upgrades.
static func get_items() -> Array[ShopItem]:
	var items: Array[ShopItem] = []
	items.assign(CARS)
	items.append_array(UPGRADES)
	return items
