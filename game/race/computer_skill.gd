class_name ComputerSkill extends Node
## Gives the computer drivers in a race their level, once, when the race opens.

## The parent of the cars. Those without a [ComputerDriver] are left alone.
@export var cars: Node2D
## Two races with the same number and level have the same drivers, which also make the same
## random moves. For that, each one gets a [member ComputerDriver.random_seed] of its own,
## unless it already has one. 0 makes every race a little different.
@export var random_seed := 0

## The level of this race. The one that the player chose, unless something else is set
## before the race enters the scene tree.
var level: Difficulty


func _ready() -> void:
	if level == null:
		level = DifficultySettings.get_level()
	var random := RandomNumberGenerator.new()
	if random_seed != 0:
		random.seed = random_seed
	var drivers: Array[ComputerDriver] = []
	for car: Car in cars.get_children():
		if car.driver is ComputerDriver:
			drivers.append(car.driver)
	for driver: ComputerDriver in drivers:
		level.apply_to(driver, random)
	if random_seed == 0:
		return
	# After all levels, so that these numbers do not change how fast the drivers are.
	for driver: ComputerDriver in drivers:
		if driver.random_seed == 0:
			driver.random_seed = random.randi_range(1, 1 << 30)
