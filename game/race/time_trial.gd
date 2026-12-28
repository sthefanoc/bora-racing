class_name TimeTrial
## The rules of the time trial: one car, three laps and the starter car as it comes,
## so that all times can be compared. A versus race has two cars, so it never counts.

const CAR_COUNT := 1
const LAP_COUNT := Race.LAP_COUNT
const STATS: CarStats = preload("res://car/starter_stats.tres")


## Returns whether a finished race kept to the rules, so that its time counts.
static func follows_rules(results: Array[CarResult]) -> bool:
	return results.size() == CAR_COUNT \
			and results.all(func(result: CarResult) -> bool:
				return result.lap_times.size() == LAP_COUNT and result.car.stats == STATS)
