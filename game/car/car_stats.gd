class_name CarStats extends Resource
## The handling numbers of one kind of car.
##
## Cars share the same object, so never change it at runtime. The fields have no
## useful defaults: to make another car, duplicate [code]starter_stats.tres[/code].

## Identifies this kind of car in code and saves. Never shown to players.
@export var id: StringName

@export_group("Engine and brakes")
## Highest forward speed, in px/s.
@export_range(10, 1000, 5, "or_greater", "suffix:px/s") var max_speed: float
## Highest speed when reversing, in px/s. A positive number.
@export_range(0, 500, 5, "or_greater", "suffix:px/s") var reverse_speed: float
## Speed gained per second under full throttle, in px/s².
@export_range(0, 1000, 10, "or_greater", "suffix:px/s²") var acceleration: float
## Speed gained per second when reversing, in px/s².
@export_range(0, 1000, 10, "or_greater", "suffix:px/s²") var reverse_acceleration: float
## Speed lost per second with no pedal held, in px/s².
@export_range(0, 1000, 10, "or_greater", "suffix:px/s²") var coast_drag: float
## Speed lost per second under full braking, in px/s².
@export_range(0, 2000, 10, "or_greater", "suffix:px/s²") var brake_deceleration: float

@export_group("Steering")
## Fastest the car can turn, in rad/s.
@export_range(0, 10, 0.1, "or_greater", "suffix:rad/s") var steer_rate: float
## Speed at which steering reaches full strength, in px/s. Always above 0.
@export_range(1, 500, 1, "or_greater", "suffix:px/s") var steer_full_speed: float
## Highest sideways acceleration, in px/s². Lower values make fast turns wider.
@export_range(10, 2000, 10, "or_greater", "suffix:px/s²") var lateral_grip: float

@export_group("Walls")
## Share of [member max_speed] taken away when heading straight into a wall,
## from 0 (none) to 1 (all).
@export_range(0, 1, 0.05) var wall_speed_loss: float

@export_group("Health")
## How much the car can take before it explodes. The level of a race multiplies it, see
## [CarHealth].
@export_range(10, 500, 5, "or_greater") var max_health: float


## Returns how fast the car turns at [param speed] px/s with the steering at
## [param steer], in rad/s. Positive is clockwise on screen. This is the turning rule of
## every car. The two functions below follow from it, so change them together.
func get_turn_rate(speed: float, steer: float) -> float:
	# A parked car does not turn. This also keeps speed out of the division below.
	if speed == 0.0:
		return 0.0
	# Sideways acceleration is speed * turn rate, so grip allows less at high speed.
	var fastest := minf(steer_rate, lateral_grip / absf(speed))
	# Steering builds up as the car gets moving. In reverse this is negative, which
	# swings the nose the other way, like a real car backing up.
	var strength := clampf(speed / steer_full_speed, -1.0, 1.0)
	return clampf(steer, -1.0, 1.0) * fastest * strength


## Returns the highest speed at which the car can follow a [param bend], given as 1 divided
## by its radius in px. INF if it is straight. If the car cannot turn that tightly at any
## speed, this is [method get_tightest_turn_speed].
func get_bend_speed(bend: float) -> float:
	if is_zero_approx(bend):
		return INF
	var by_steering := steer_rate / bend
	# Below steer_full_speed grip and the build-up of the steering limit the car together.
	var by_grip := minf(sqrt(lateral_grip / bend), lateral_grip / (bend * steer_full_speed))
	return maxf(minf(by_steering, by_grip), get_tightest_turn_speed())


## Returns the highest speed at which the car still makes its tightest turn. Slower turns
## are just as tight, because the steering is weaker then.
func get_tightest_turn_speed() -> float:
	return minf(steer_full_speed, lateral_grip / steer_rate)
