extends GutTest
## Checks the lap rule on its own: gates 0, 1 and 2 are checkpoints, 3 the finish.

const FINISH := 3

var _progress: LapProgress


func before_each() -> void:
	_progress = LapProgress.new(4)


func test_every_gate_in_order_completes_a_lap() -> void:
	for lap: int in 3:
		for gate: int in 3:
			assert_false(_progress.cross_gate(gate), "checkpoint %d" % gate)
			assert_eq(_progress.laps, lap)
		assert_true(_progress.cross_gate(FINISH), "finish")
		assert_eq(_progress.laps, lap + 1)


func test_finish_line_ahead_of_the_start_does_not_count() -> void:
	assert_false(_progress.cross_gate(FINISH))
	assert_eq(_progress.laps, 0)
	_assert_clean_circuit_counts_one_lap()


func test_repeated_finish_crossings_do_not_count() -> void:
	_cross([0, 1, 2, FINISH, FINISH, FINISH])
	assert_eq(_progress.laps, 1)
	_assert_clean_circuit_counts_one_lap()


func test_a_lap_with_any_checkpoint_skipped_does_not_count() -> void:
	for skipped: int in 3:
		_progress = LapProgress.new(4)
		for gate: int in 4:
			if gate != skipped:
				_progress.cross_gate(gate)
		assert_eq(_progress.laps, 0, "without checkpoint %d" % skipped)
		assert_eq(_progress.next_gate, skipped, "still waits for it")
		_assert_clean_circuit_counts_one_lap()


func test_driving_back_to_a_skipped_checkpoint_continues_the_lap() -> void:
	_cross([0, 2, 1, 2, FINISH])
	assert_eq(_progress.laps, 1)


func test_gates_in_the_wrong_order_do_not_count() -> void:
	_cross([2, 1, 0, FINISH])
	assert_eq(_progress.laps, 0)


func test_restarting_the_lap_keeps_laps_but_not_checkpoints() -> void:
	_cross([0, 1, 2, FINISH, 0, 1, 2])
	_progress.restart_lap()
	_progress.cross_gate(FINISH)
	assert_eq(_progress.laps, 1)
	_assert_clean_circuit_counts_one_lap()


func test_signals_report_only_valid_gates_and_laps() -> void:
	watch_signals(_progress)
	_cross([FINISH, 0, 0, 2, 1, 2])
	assert_signal_emit_count(_progress, "gate_passed", 3)
	assert_signal_not_emitted(_progress, "lap_completed")
	_cross([FINISH, FINISH])
	assert_signal_emit_count(_progress, "gate_passed", 4)
	assert_signal_emitted_with_parameters(_progress, "gate_passed", [FINISH])
	assert_signal_emit_count(_progress, "lap_completed", 1)
	assert_signal_emitted_with_parameters(_progress, "lap_completed", [1])


func _cross(gates: Array[int]) -> void:
	for gate: int in gates:
		_progress.cross_gate(gate)


func _assert_clean_circuit_counts_one_lap() -> void:
	var before := _progress.laps
	_cross([0, 1, 2, FINISH])
	assert_eq(_progress.laps, before + 1, "a clean circuit counts")
