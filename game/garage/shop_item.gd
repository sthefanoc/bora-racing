class_name ShopItem extends Resource
## Something the garage offers. See [Catalog] for all of them.

## Identifies the item in code and saves. Do not change it later: players who own the item
## would lose it.
@export var id: StringName
## The name that players see.
@export var title := ""
## One short sentence that says what the item is good for.
@export var description := ""
## In credits. 0 belongs to everyone from the start.
@export_range(0, 1000, 10, "or_greater", "suffix:credits") var price := 0
