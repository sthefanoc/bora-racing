class_name Upgrade extends ShopItem
## Improves the stats of any car. Bought once, it fits every car a player owns.
##
## To add one, make a file like [code]grip_kit.tres[/code] and put it into
## [constant Catalog.UPGRADES].

## What changes: the name of a number in [CarStats], and what to multiply it by. 1.1 is 10%
## more.
@export var factors: Dictionary[StringName, float] = {}


## Changes [param stats], which has to be a copy. [method CarModel.get_stats] does that.
func apply_to(stats: CarStats) -> void:
	for field: StringName in factors:
		stats.set(field, stats.get(field) * factors[field])
