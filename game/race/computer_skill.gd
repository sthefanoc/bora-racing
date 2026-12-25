class_name ComputerSkill extends Node
## Gives the computer drivers in a race the level that the player chose, once, when the
## race opens.

## The parent of the cars. Those without a [ComputerDriver] are left alone.
@export var cars: Node2D
## Two races with the same number and level have the same drivers. 0 makes every race a
## little different.
@export var random_seed := 0

## The level of this race. Read only.
var level: Difficulty


func _ready() -> void:
	level = DifficultySettings.get_level()
	var random := RandomNumberGenerator.new()
	if random_seed != 0:
		random.seed = random_seed
	for car: Car in cars.get_children():
		if car.driver is ComputerDriver:
			level.apply_to(car.driver as ComputerDriver, random)
