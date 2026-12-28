class_name Difficulty extends Resource
## How well computer drivers drive, and how much every car in the race can take. Each level
## is one file in race/difficulty/, so change the values there, in the inspector.
##
## The car, its speed and its grip stay the same, and nobody waits for a player who is
## behind.

## Identifies the level in the save file. Do not change it later: the choice of players
## who had this level would go back to normal.
@export var id: StringName
## The name that players see.
@export var title := ""
## For [member ComputerDriver.cornering]. Below 1, this makes by far the most difference.
@export_range(0.5, 1.5, 0.01) var cornering := 1.0
## For [member ComputerDriver.braking].
@export_range(0.1, 1.0, 0.01) var braking := 0.9
## How much the cornering changes from race to race, up or down, so that no two races are
## the same.
@export_range(0.0, 0.2, 0.01) var variation := 0.0
## Multiplies the health of every car in the race, also of the players. See
## [member CarHealth.factor].
@export_range(0.1, 3.0, 0.05) var health_factor := 1.0


## Makes [param driver] drive at this level, a little differently each time. The same
## state of [param random] gives the same driving.
func apply_to(driver: ComputerDriver, random: RandomNumberGenerator) -> void:
	driver.cornering = cornering + random.randf_range(-variation, variation)
	driver.braking = braking
