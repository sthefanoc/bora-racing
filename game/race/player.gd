class_name Player extends Resource
## Who a car belongs to, as people see it: the mark and color on the car, and the name
## and color in the HUD and the results. Who really drives it is up to [member Car.driver].
##
## Each player has one file, such as player_1.tres, and so has the computer. Everything
## that shows a player reads it from there, through the functions below.

## The number of the computer, which is none of the players.
const COMPUTER := 0

## Counts from 1, or [constant COMPUTER].
@export_range(0, 2) var number := 1
## Has to differ from the colors of the others, the road, the grass and the track
## edges, also for color-blind people. test_player_marker.gd checks this.
@export var color := Color.WHITE


## Returns the player whose number and color [param car] shows, or null.
static func of(car: Car) -> Player:
	return (car.get_node(^"PlayerMarker") as PlayerMarker).player


## Returns what to call [param car] on the screen. A car without a player goes by the
## name of its node.
static func get_name_of(car: Car) -> String:
	var player := of(car)
	return player.get_display_name() if player != null else str(car.name)


## Returns the color for texts about [param car]. White without a player.
static func get_color_of(car: Car) -> Color:
	var player := of(car)
	return player.color if player != null else Color.WHITE


func get_display_name() -> String:
	return "Computer" if number == COMPUTER else "Player %d" % number


## Returns the sign on the car. Always show it or the name with the color, so nobody has
## to rely on color.
func get_mark() -> String:
	return "C" if number == COMPUTER else str(number)
