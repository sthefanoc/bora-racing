class_name CarRatings
## Turns the numbers that cars drive with into ratings from 0 to 100 that players can
## compare. Higher is always better.

const TITLES: Array[String] = [
	"Top speed", "Acceleration", "Grip in bends", "Speed kept in scrapes",
	"Health",
]
## What counts as 100, above everything in the catalog so far. If something better comes,
## raise these. Only health may reach it.
const FULL_SPEED := 500.0
const FULL_ACCELERATION := 400.0
const FULL_GRIP := 1000.0
## Players see this number in the race too, so the rating is the health on normal.
const FULL_HEALTH := 100.0
## A typical scrape, at 45° to the wall: how directly the car heads into it, from 0 to 1.
## [Car] takes speed away by the same number.
const SCRAPE := sqrt(0.5)


## Returns one rating for each of [constant TITLES].
static func get_ratings(stats: CarStats) -> Array[int]:
	return [
		_rate(stats.max_speed / FULL_SPEED),
		_rate(stats.acceleration / FULL_ACCELERATION),
		_rate(stats.lateral_grip / FULL_GRIP),
		_rate(1.0 - stats.wall_speed_loss * SCRAPE),
		_rate(stats.max_health / FULL_HEALTH),
	]


static func _rate(share: float) -> int:
	return clampi(roundi(share * 100.0), 0, 100)
