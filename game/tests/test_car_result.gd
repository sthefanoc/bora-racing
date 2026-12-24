extends GutTest
## Checks how results are ranked, without a race.


func test_fastest_comes_first_whatever_the_order() -> void:
	for times: Array in [[1.0, 2.0, 3.0], [3.0, 1.0, 2.0], [3.0, 2.0, 1.0]]:
		var results := _rank(times)
		assert_eq(_times(results), [1.0, 2.0, 3.0] as Array[float])
		assert_eq(_positions(results), [1, 2, 3] as Array[int])
		assert_eq(_draws(results), [false, false, false] as Array[bool])


func test_one_car_wins_alone() -> void:
	var results := _rank([24.0])
	assert_eq(_positions(results), [1] as Array[int])
	assert_eq(_draws(results), [false] as Array[bool])


func test_no_cars_is_no_problem() -> void:
	assert_eq(_rank([]).size(), 0)


func test_a_draw_for_first_leaves_out_second() -> void:
	for times: Array in [[1.0, 1.0, 2.0], [1.0, 2.0, 1.0], [2.0, 1.0, 1.0]]:
		var results := _rank(times)
		assert_eq(_positions(results), [1, 1, 3] as Array[int])
		assert_eq(_draws(results), [true, true, false] as Array[bool])


func test_a_draw_for_second() -> void:
	var results := _rank([2.0, 1.0, 2.0])
	assert_eq(_positions(results), [1, 2, 2] as Array[int])
	assert_eq(_draws(results), [false, true, true] as Array[bool])


func test_everyone_can_draw() -> void:
	var results := _rank([1.0, 1.0, 1.0])
	assert_eq(_positions(results), [1, 1, 1] as Array[int])
	assert_eq(_draws(results), [true, true, true] as Array[bool])


func test_only_a_tiny_gap_is_a_draw() -> void:
	# In both orders. A millisecond is the smallest gap a player can see.
	for sign: float in [1.0, -1.0]:
		var gap := 0.000005 * sign
		assert_eq(_positions(_rank([24.0, 24.0 + gap])), [1, 1] as Array[int], "5 µs")
		gap = 0.00002 * sign
		assert_eq(_positions(_rank([24.0, 24.0 + gap])), [1, 2] as Array[int], "20 µs")


func test_tiny_gaps_do_not_add_up_to_a_draw() -> void:
	var results := _rank([24.0, 24.000008, 24.000016])
	assert_eq(_positions(results), [1, 1, 3] as Array[int])


func test_lap_times_add_up_to_the_total() -> void:
	var result := CarResult.new(null)
	for race_time: float in [8.6, 16.5, 24.4]:
		result.add_lap(race_time)
	assert_eq(result.total_time, 24.4)
	assert_eq(result.lap_times.size(), 3)
	for lap: int in 3:
		assert_almost_eq(result.lap_times[lap], [8.6, 7.9, 7.9][lap] as float, 0.000001)


func _rank(times: Array) -> Array[CarResult]:
	var results: Array[CarResult] = []
	for time: float in times:
		var result := CarResult.new(null)
		result.add_lap(time)
		results.append(result)
	CarResult.rank(results)
	return results


func _times(results: Array[CarResult]) -> Array[float]:
	var times: Array[float] = []
	for result: CarResult in results:
		times.append(result.total_time)
	return times


func _positions(results: Array[CarResult]) -> Array[int]:
	var positions: Array[int] = []
	for result: CarResult in results:
		positions.append(result.position)
	return positions


func _draws(results: Array[CarResult]) -> Array[bool]:
	var draws: Array[bool] = []
	for result: CarResult in results:
		draws.append(result.is_draw)
	return draws
