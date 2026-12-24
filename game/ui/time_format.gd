class_name TimeFormat
## Turns times into text. Everything that shows a race or lap time uses this.


## Returns [param seconds] as m:ss.mmm, such as 1:07.870, rounded to the nearest
## millisecond. Negative times count as zero.
static func format_time(seconds: float) -> String:
	# Rounding comes first. Splitting off the minutes first would turn 59.9996
	# into 0:60.000.
	var total := maxi(roundi(seconds * 1000.0), 0)
	@warning_ignore("integer_division")
	return "%d:%02d.%03d" % [total / 60000, total / 1000 % 60, total % 1000]
