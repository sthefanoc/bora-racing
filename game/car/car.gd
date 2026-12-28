class_name Car extends CharacterBody2D
## A car that takes its commands from a [Driver]. Its nose points toward +X.

## Emitted once when the car runs into a wall, not again while it stays there.
## [param strength] is how fast it was moving toward the wall, in px/s.
signal wall_hit(strength: float)
## Emitted in every later tick in which the car still drives into the same wall. The
## [param strength] is measured like that of [signal wall_hit], and grows if the car steers
## into the wall or meets the next bend.
signal wall_pushed(strength: float)
## Emitted once when this car and another one drive into each other, not again while they
## stay in contact. Both cars emit it, after both have lost their speed. [param contact]
## tells who drove into whom, where and how hard.
signal car_hit(contact: CarContact)
## Emitted by both cars in every later tick in which they still drive into each other.
signal car_pushed(contact: CarContact)

## A new hit needs this many seconds of driving clear of the walls first. A car
## scraping along a bend can lose touch for a few ticks.
const WALL_CLEAR_TIME := 0.1
## A boost makes the car this share faster than the pedals alone would.
const BOOST_GAIN := 0.25
## How long a boost has its full strength, in seconds.
const BOOST_SECONDS := 0.5
## After that it fades within this many seconds, so that the car does not jerk.
const BOOST_FADE := 0.25

## Handling numbers, shared with every car that uses the same file. Read only.
@export var stats: CarStats
## Writes the commands below at the start of each physics tick. Without a driver
## they keep their values, so tests can set them directly.
@export var driver: Driver

## When false, the car ignores its driver and lets go of everything, so it coasts
## to a stop or stays parked. The race turns this on and off.
var controls_enabled := true
## Steering command, from -1 (full left) to 1 (full right).
var steer := 0.0
## Accelerator command, from 0 (released) to 1 (full).
var throttle := 0.0
## Brake command, from 0 (released) to 1 (full).
var brake := 0.0
## Asks for a boost in this tick. It costs one charge, see [CarCharge]. During a boost, while
## the car does not drive forward, and without a charge it does nothing. So it can also stay
## true, which starts the next boost right after the last one.
var boost := false
## Signed speed along the nose, in px/s. Negative when reversing.
var speed := 0.0
## Where the car was before it moved in this physics tick, in global coordinates.
## Read only.
var tick_start := Vector2.ZERO
## How often [method reset_to] has moved this car. Read only.
var reset_count := 0

# What _get_into_wall() returned when the car last pushed against a wall.
var _last_into := 0.0
# Seconds of driving since then.
var _time_off_wall := WALL_CLEAR_TIME
# Seconds until the boost is over, with the time in which it fades.
var _boost_left := 0.0
# How many times faster than without a boost the car drove in the last tick.
var _boost_factor := 1.0

@onready var _collision: CollisionShape2D = $Collision


func _ready() -> void:
	tick_start = global_position


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		steer = 0.0
		throttle = 0.0
		brake = 0.0
		boost = false
	elif driver:
		driver.drive(self)
	_start_boost()
	# The pedals work as without a boost, and it multiplies the speed that they give.
	var speed_without_boost := _next_speed(speed / _boost_factor, delta)
	_boost_factor = _next_boost_factor(delta)
	speed = speed_without_boost * _boost_factor
	# Turn with the new speed and before setting velocity, so the car both turns
	# and moves at the same speed, and always travels along its nose.
	rotation += stats.get_turn_rate(speed, steer) * delta
	velocity = Vector2.from_angle(global_rotation) * speed
	tick_start = global_position
	# This applies delta itself, so velocity stays in px/s.
	move_and_slide()
	_respond_to_walls(delta)


## Places the car at [param t], in global coordinates, and stops it. That also ends a
## boost. The car must be in the scene tree. Commands are left alone.
func reset_to(t: Transform2D) -> void:
	global_transform = t
	speed = 0.0
	velocity = Vector2.ZERO
	tick_start = t.origin
	reset_count += 1
	_time_off_wall = WALL_CLEAR_TIME
	_boost_left = 0.0
	_boost_factor = 1.0
	# Without this the car is drawn sliding from its old position.
	reset_physics_interpolation()


## Returns half the length and half the width of the car, in px.
func get_half_size() -> Vector2:
	return (_collision.shape as RectangleShape2D).size / 2.0


## Returns whether a boost has its full strength. While it does, there cannot be another.
func is_boosting() -> bool:
	return _boost_left > BOOST_FADE and not is_equal_approx(_boost_left, BOOST_FADE)


## Returns how strong the boost is now, from 0 (none) to 1 (full).
func get_boost_strength() -> float:
	return (_boost_factor - 1.0) / BOOST_GAIN


## Returns the highest speed that the car can have now, in px/s. A boost raises it.
func get_top_speed() -> float:
	return stats.max_speed * _boost_factor


## Changes the speed after a bump by another car. [param change] is how the bump
## would change the velocity of a free object, in px/s. Only the part along the nose
## counts, because a car cannot keep moving sideways.
##
## Losing speed stops where the wall response would, so that hitting a car never
## costs more than hitting a wall at the same angle, and a blocked car still turns.
func take_bump(change: Vector2) -> void:
	var along := change.dot(Vector2.from_angle(global_rotation))
	if along * speed >= 0.0:
		speed = clampf(speed + along, -stats.reverse_speed, get_top_speed())
		return
	var floor_speed := minf(absf(speed), get_cap_against(change.normalized()))
	speed = signf(speed) * maxf(absf(speed) - absf(along), floor_speed)


## Slows the car down by [param loss] px/s, at most to a stop.
func lose_speed(loss: float) -> void:
	speed = move_toward(speed, 0.0, loss)


## Returns the highest speed that a wall would leave this car if it faced along
## [param direction], which has length 1, in px/s.
func get_cap_against(direction: Vector2) -> float:
	return _get_wall_cap(absf(direction.dot(Vector2.from_angle(global_rotation))))


func _start_boost() -> void:
	# A boost multiplies the speed, so a car that stands still would waste it.
	if boost and speed > 0.0 and not is_boosting() and CarCharge.of(self).spend():
		_boost_left = BOOST_SECONDS + BOOST_FADE


## Returns how many times faster the boost makes the car in this tick. It takes the middle of
## the tick, so that a boost gets the car equally far at any number of ticks per second.
func _next_boost_factor(delta: float) -> float:
	var middle := _boost_left - delta / 2.0
	_boost_left = maxf(_boost_left - delta, 0.0)
	return 1.0 + BOOST_GAIN * clampf(middle / BOOST_FADE, 0.0, 1.0)


## Returns the speed after [param delta] seconds with the current pedals, for a car that
## now drives at [param from]. Without a boost.
##
## A partly pressed pedal asks for that share of the top speed. Brake wins over
## throttle, and has to stop the car before it can reverse.
func _next_speed(from: float, delta: float) -> float:
	# Clamped here, where they are used, so drivers can write any number.
	var throttle_amount := clampf(throttle, 0.0, 1.0)
	var brake_amount := clampf(brake, 0.0, 1.0)

	# With no pedal held, or one held too lightly for this speed, the car coasts.
	var target := 0.0
	var rate := stats.coast_drag
	if brake_amount > 0.0 and from > 0.0:
		# Starts from coast_drag so a light touch never slows less than coasting.
		rate = lerpf(stats.coast_drag, stats.brake_deceleration, brake_amount)
	elif brake_amount > 0.0:
		target = -stats.reverse_speed * brake_amount
		if from > target:
			rate = stats.reverse_acceleration
	elif throttle_amount > 0.0:
		target = stats.max_speed * throttle_amount
		# Also applies while still rolling backward, so the car passes through
		# zero at one steady rate.
		if from < target:
			rate = stats.acceleration
	# move_toward stops exactly at the target, so speed never overshoots it.
	return move_toward(from, target, rate * delta)


## Caps the speed while the car pushes against a wall, and reports new hits.
##
## Capping gives a steady speed at each angle. Taking away a share on every tick
## would bring the car almost to a stop.
func _respond_to_walls(delta: float) -> void:
	var into := _get_into_wall()
	if into == 0.0:
		# A parked car has not left the wall, so its time does not count.
		if speed != 0.0:
			_time_off_wall += delta
		return

	var is_new_hit := _time_off_wall >= WALL_CLEAR_TIME
	var strength := absf(speed) * into
	_time_off_wall = 0.0
	if not is_new_hit:
		# On rare single ticks Godot reports a wall direction that is far off. Using
		# the gentler of two ticks ignores it. The first tick of a hit has nothing
		# to compare with, so the cap starts on the second.
		var gentler := minf(into, _last_into)
		strength = absf(speed) * gentler
		var fastest := _get_wall_cap(gentler)
		speed = clampf(speed, -fastest, fastest)
	_last_into = into
	# Last, so that a listener can safely call reset_to().
	if is_new_hit:
		wall_hit.emit(strength)
	else:
		wall_pushed.emit(strength)


## Returns the highest speed against something solid, in px/s. [param into] is how
## directly the car heads into it, from 0 to 1.
func _get_wall_cap(into: float) -> float:
	return get_top_speed() * (1.0 - stats.wall_speed_loss * into)


## Returns how directly the car is heading into the walls it touches, from 0
## (along or away from them) to 1 (straight in).
func _get_into_wall() -> float:
	# move_and_slide() moves the car along the wall, but in floating motion mode it
	# leaves velocity as it was, so this is still the way the car was driving.
	var direction := velocity.normalized()
	var into := 0.0
	# In a corner the car touches two walls. The most direct contact counts.
	for i: int in get_slide_collision_count():
		into = maxf(into, -direction.dot(get_slide_collision(i).get_normal()))
	return into
