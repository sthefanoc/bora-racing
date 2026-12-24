class_name BestTimes
## The best total time on each track, kept after the game is closed.
##
## Times count in whole milliseconds, as they are shown, so a run that looks the
## same as the best one does not beat it.

enum Outcome {
	## The first time on this track.
	FIRST,
	NEW_BEST,
	## Slower than the best time, or the same.
	NOT_BEATEN,
	## It should have been saved, but could not be.
	NOT_SAVED,
}

const FILE_NAME := "best_times"
const VERSION := 1
## Anything longer is a damaged file and not a race.
const LONGEST_MSEC := 24 * 60 * 60 * 1000
const _KEY := "best_times_msec"


## What came of one finished run.
class Attempt:
	var outcome: Outcome
	## The best time before this run in seconds, or 0 if there was none.
	var previous_best: float


## Compares [param total_time], in seconds, with the best one on the track with the
## ID [param track_id], and saves it if it is better.
static func record(track_id: StringName, total_time: float) -> Attempt:
	var file := SaveFile.new(FILE_NAME, VERSION, _is_valid)
	var times := _load_times(file)
	var key := String(track_id)
	var msec := roundi(total_time * 1000.0)
	var previous: int = times.get(key, 0)

	var attempt := Attempt.new()
	attempt.previous_best = previous / 1000.0
	if previous > 0 and msec >= previous:
		attempt.outcome = Outcome.NOT_BEATEN
		return attempt
	times[key] = msec
	if not file.save_data({_KEY: times}):
		attempt.outcome = Outcome.NOT_SAVED
	else:
		attempt.outcome = Outcome.NEW_BEST if previous > 0 else Outcome.FIRST
	return attempt


## Returns the best time on a track in seconds, or 0 if there is none.
static func get_best(track_id: StringName) -> float:
	var times := _load_times(SaveFile.new(FILE_NAME, VERSION, _is_valid))
	return times.get(String(track_id), 0) / 1000.0


static func _load_times(file: SaveFile) -> Dictionary[String, int]:
	var times: Dictionary[String, int] = {}
	var saved: Dictionary = file.load_data().get(_KEY, {})
	for track_id: String in saved:
		times[track_id] = roundi(saved[track_id] as float)
	return times


# Also runs on what is about to be saved. One bad time spoils the whole file, and
# the backup is used instead.
static func _is_valid(data: Dictionary) -> bool:
	if not data.get(_KEY) is Dictionary:
		return false
	var times: Dictionary = data[_KEY]
	for track_id: String in times:
		var msec: Variant = times[track_id]
		if track_id == "" or not msec is float:
			return false
		if msec < 1.0 or msec > LONGEST_MSEC or msec != floorf(msec as float):
			return false
	return true
