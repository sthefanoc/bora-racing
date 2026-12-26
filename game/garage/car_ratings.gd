class_name CarRatings
## Turns the numbers that cars drive with into ratings from 0 to 100 that players can
## compare. Higher is always better.

const TITLES: Array[String] = [
	"Top speed", "Acceleration", "Grip in bends", "Speed kept at walls",
]
## What counts as 100, above everything in the catalog so far. If something better comes,
## raise these.
const FULL_SPEED := 500.0
const FULL_ACCELERATION := 400.0
const FULL_GRIP := 1000.0


## Returns one rating for each of [constant TITLES].
static func get_ratings(stats: CarStats) -> Array[int]:
	return [
		_rate(stats.max_speed / FULL_SPEED),
		_rate(stats.acceleration / FULL_ACCELERATION),
		_rate(stats.lateral_grip / FULL_GRIP),
		# When driving straight into one.
		_rate(1.0 - stats.wall_speed_loss),
	]


static func _rate(share: float) -> int:
	return clampi(roundi(share * 100.0), 0, 100)
