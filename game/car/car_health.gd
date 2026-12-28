class_name CarHealth extends Node
## How much more a car can take. Hard hits cost health, and without any left the car explodes
## and is gone until [method come_back] puts it on the road again.
##
## It is off until [method begin], so a car on its own has no health. Everything that hurts a
## car goes through [method take_damage], and everything that keeps it safe for a while
## through [method protect].

## Emitted when the car explodes. It is hidden then, touches nothing and does not move.
signal exploded

## Hits up to this speed are free, in px/s.
const FREE_SPEED := 60.0
## In a contact that goes on, this is how quickly it can get harder for free, in px/s per
## second. Leaning on a car with a little steering, or on a wall with any, is slower. Turning
## hard into a car or driving into the next thing is faster, and soon [constant FREE_SPEED]
## ahead of it: that is a hit.
const LEANING_RATE := 300.0
## Health that a hit costs for every px/s above [constant FREE_SPEED].
const DAMAGE_PER_SPEED := 0.15
## A car that is hit straight in the side by another one gets this share of what the other
## one pays. Below 1, so that ramming costs more health than being rammed.
const SIDE_SHARE := 0.5
## How long the car is safe after it has come back, in seconds.
const PROTECTION := 1.5
# What the car hits is told apart by its instance ID, and the walls by this.
const _WALLS := 0

@export var car: Car

## Multiplies the health of the car. The level of a race sets this before the race begins.
var factor := 1.0
## Read only. False until [method begin].
var is_on := false
## Read only. From 0 to [method get_most].
var health := 0.0
## Read only. True until the car comes back.
var is_exploded := false
## For how many more seconds the car cannot lose health. Read only, see [method protect].
var protected_for := 0.0

# How hard each contact can be for free, less FREE_SPEED, and what it has cost so far, by
# what the car touches. The first follows the real strength, but upward only slowly.
var _strengths: Dictionary[int, float] = {}
var _paid: Dictionary[int, float] = {}


## Returns the health of [param of_car].
static func of(of_car: Car) -> CarHealth:
	return of_car.get_node(^"Health")


func _ready() -> void:
	# A wall hit costs only from its second tick on. The first can have a wrong direction.
	car.wall_hit.connect(func(_strength: float) -> void: _forget(_WALLS))
	car.wall_pushed.connect(func(strength: float) -> void:
		_pay(_WALLS, strength, _get_damage(strength)))
	car.car_hit.connect(func(contact: CarContact) -> void:
		_forget(contact.get_other(car).get_instance_id())
		_pay_for_contact(contact))
	car.car_pushed.connect(_pay_for_contact)


# process_physics_priority in the scene makes this run after the gates. So a car that
# crosses the finish line in the tick of its last hit has still finished.
func _physics_process(delta: float) -> void:
	protected_for = maxf(protected_for - delta, 0.0)
	if is_on and health <= 0.0 and car.controls_enabled:
		_explode()


## Turns health on and fills it up. Call it once the car has its stats.
func begin() -> void:
	is_on = true
	health = get_most()


## Returns the health of the undamaged car.
func get_most() -> float:
	return car.stats.max_health * factor


## Takes away health. Does nothing to a car that is protected or exploded, that has no
## health at all, or that does not race: before the start and after its last lap.
func take_damage(amount: float) -> void:
	if is_on and protected_for == 0.0 and car.controls_enabled:
		health = maxf(health - amount, 0.0)


## Keeps the car from losing health for [param seconds].
func protect(seconds: float) -> void:
	protected_for = maxf(protected_for, seconds)


## Puts the exploded car at [param place], in global coordinates: standing still, with full
## health and safe for a moment.
func come_back(place: Transform2D) -> void:
	is_exploded = false
	health = get_most()
	_strengths.clear()
	_paid.clear()
	protect(PROTECTION)
	car.reset_to(place)
	car.process_mode = Node.PROCESS_MODE_INHERIT
	car.add_to_group(&"cars")
	car.show()


func _explode() -> void:
	is_exploded = true
	car.hide()
	# Other cars and computer drivers look for cars in this group.
	car.remove_from_group(&"cars")
	# Also stops this node, the driver and the bumper.
	car.process_mode = Node.PROCESS_MODE_DISABLED
	exploded.emit()


func _get_damage(speed: float) -> float:
	return maxf(speed - FREE_SPEED, 0.0) * DAMAGE_PER_SPEED


func _pay_for_contact(contact: CarContact) -> void:
	var other := contact.get_other(car)
	var damage := _get_damage(contact.get_drive_in_speed(car))
	damage += (SIDE_SHARE * contact.get_side_share(car)
			* _get_damage(contact.get_drive_in_speed(other)))
	# Else a protected car could ram others for free.
	var is_safe := of(other).protected_for > 0.0
	_pay(other.get_instance_id(), contact.get_closing_speed(), damage, is_safe)


## Begins a new contact with [param opponent].
func _forget(opponent: int) -> void:
	_strengths.erase(opponent)
	_paid.erase(opponent)


## Takes what a contact with [param opponent] costs at its hardest moment, once. When it gets
## harder later, that costs only the difference. [param strength] is how hard it is now.
func _pay(opponent: int, strength: float, damage: float, is_free := false) -> void:
	# A new contact begins from nothing.
	var expected: float = _strengths.get(opponent, 0.0)
	var is_hit := strength >= expected + FREE_SPEED
	if _strengths.has(opponent) and not is_hit:
		var most := expected + LEANING_RATE * car.get_physics_process_delta_time()
		_strengths[opponent] = minf(strength, most)
	else:
		_strengths[opponent] = strength
	var paid: float = _paid.get(opponent, 0.0)
	if not is_hit or damage <= paid:
		return
	# Also if it is free, so that a contact does not begin to cost when protection ends.
	_paid[opponent] = damage
	if not is_free:
		take_damage(damage - paid)
