extends GutTest
## Checks how times are written.


func test_minutes_seconds_and_milliseconds() -> void:
	_assert_formats({
		0.0: "0:00.000",
		0.001: "0:00.001",
		7.87: "0:07.870",
		59.999: "0:59.999",
		60.0: "1:00.000",
		67.05: "1:07.050",
		599.999: "9:59.999",
		600.0: "10:00.000",
		3661.5: "61:01.500",
	})


func test_rounds_to_the_nearest_millisecond() -> void:
	_assert_formats({
		0.0004: "0:00.000",
		0.0006: "0:00.001",
		# Neither of these may become 0:60.000 or 0:01.1000.
		59.9996: "1:00.000",
		1.9996: "0:02.000",
		119.99951: "2:00.000",
	})


func test_a_clock_that_adds_up_ticks_reads_exactly() -> void:
	var time := 0.0
	for tick: int in 60 * 60:
		time += 1.0 / 60
	assert_eq(TimeFormat.format_time(time), "1:00.000")


func test_negative_times_count_as_zero() -> void:
	_assert_formats({-0.0004: "0:00.000", -3.0: "0:00.000"})


func _assert_formats(cases: Dictionary[float, String]) -> void:
	for seconds: float in cases:
		assert_eq(TimeFormat.format_time(seconds), cases[seconds], "%f s" % seconds)
