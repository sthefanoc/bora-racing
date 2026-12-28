class_name CarModel extends ShopItem
## A car that can be owned: how it drives and what it looks like.
##
## To add one, make a [CarStats] file and a file like [code]lightweight_car.tres[/code],
## and put it into [constant Catalog.CARS].

## How it drives without upgrades. Never changed, because cars share it.
@export var stats: CarStats
## The body seen from above, with the nose toward +X, in px. All cars collide as the same
## 28 × 14 rectangle, so keep the shape inside it and fill most of it.
@export var shape: PackedVector2Array


## Returns the stats of this car with [param upgrades], as a copy that belongs to the caller.
## An upgrade that is in the list twice counts once, and null, which stands for an unknown
## one, does nothing. The order makes no difference.
func get_stats(upgrades: Array[Upgrade] = []) -> CarStats:
	var copy: CarStats = stats.duplicate()
	var fitted: Array[Upgrade] = []
	for upgrade: Upgrade in upgrades:
		if upgrade != null and upgrade not in fitted:
			upgrade.apply_to(copy)
			fitted.append(upgrade)
	return copy


## Turns [param car] into this car with [param upgrades]. Its driver, color and tag stay.
func apply_to(car: Car, upgrades: Array[Upgrade] = []) -> void:
	car.stats = get_stats(upgrades)
	(car.get_node(^"Body") as Polygon2D).polygon = shape
	(car.get_node(^"Outline") as Line2D).points = shape
