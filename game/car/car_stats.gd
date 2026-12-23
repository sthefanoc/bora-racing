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
