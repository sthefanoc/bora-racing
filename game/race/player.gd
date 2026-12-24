class_name Player extends Resource
## Who a car belongs to, as people see it: the number and color on the car, and in
## the HUD and the results. The keys come from the car's [HumanDriver] instead.
##
## Each player has one file, such as player_1.tres. Everything that shows a player
## reads it from there, through [method of].

## Counts from 1. Always show it with the color, so nobody has to rely on color.
@export_range(1, 2) var number := 1
## Has to differ from the other player's color, the road, the grass and the track
## edges, also for color-blind people. test_player_marker.gd checks this.
@export var color := Color.WHITE


## Returns the player whose number and color [param car] shows, or null.
static func of(car: Car) -> Player:
	return (car.get_node(^"PlayerMarker") as PlayerMarker).player
