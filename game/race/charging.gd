class_name Charging extends Node
## Gives the cars of a race a charge when they drive over a charging strip, once per lap.
##
## A time trial has no strips, so that best times stay comparable. Without charging, the
## strips of the track are not painted.

@export var race: Race
## False for a race without strips. Set it before the race enters the scene tree.
@export var is_wanted := true

# How many laps each car had completed when it got its last charge from a strip.
var _charged_laps: Dictionary[Car, int] = {}


func _ready() -> void:
	# The race knows its cars once it is ready, which is after its children.
	race.ready.connect(_begin)


## Returns whether cars can get charges in this race.
func has_charging() -> bool:
	return is_wanted and race.get_node(^"Cars").get_child_count() > TimeTrial.CAR_COUNT


func _begin() -> void:
	var strips: Node2D = race.get_node(^"Track/Strips")
	strips.visible = has_charging()
	if not has_charging():
		return
	# The computer cannot boost yet, so its charges would only confuse. It drives over the paint.
	var cars := race.get_cars().filter(
			func(car: Car) -> bool: return not car.driver is ComputerDriver)
	for car: Car in cars:
		CarCharge.of(car).begin()
	for strip: ChargingStrip in strips.get_children():
		strip.crossed.connect(_on_strip_crossed)
		for car: Car in cars:
			strip.watch(car)


# The lap decides and not the time or the strip. So neither driving back and forth nor R nor
# coming back after an explosion gives a second charge.
func _on_strip_crossed(car: Car, _seconds_ago: float) -> void:
	# False before the start and after the last lap.
	if not car.controls_enabled:
		return
	var laps := race.get_laps(car)
	if _charged_laps.get(car, -1) == laps or not CarCharge.of(car).gain():
		return
	_charged_laps[car] = laps
	add_child(ChargeNotice.of(car))
