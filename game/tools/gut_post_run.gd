extends GutHookScript
## GUT post-run hook. Fails the run in cases where GUT 9.7.1 exits 0 although
## some tests did not run or something broke around them. Run by check.sh.

const TEST_DIR := "res://tests"


func run() -> void:
	var problems: Array[String] = []
	problems.append_array(_find_uncollected_files(TEST_DIR))
	problems.append_array(_find_tests_not_run())
	problems.append_array(_find_errors_outside_tests())

	var totals: Dictionary = GutUtils.Summary.new(gut).get_totals()
	if totals.passing_tests == 0:
		problems.append("no test passed")

	if not problems.is_empty():
		for problem in problems:
			printerr("ERROR: ", problem)
		set_exit_code(1)
	elif totals.failing == 0:
		# check.sh requires this line, so stopping early never counts as success.
		print("CHECK OK: %d tests passed, %d pending or without asserts"
				% [totals.passing_tests, totals.pending + totals.risky])


# GUT only warns about files it cannot parse or that do not extend GutTest.
func _find_uncollected_files(dir: String) -> Array[String]:
	var problems: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file)
		if file.begins_with("test_") and file.ends_with(".gd") \
				and not gut.get_test_collector().has_script(path):
			problems.append("%s was not run: it does not parse or does not extend GutTest" % path)
	for child in DirAccess.get_directories_at(dir):
		problems.append_array(_find_uncollected_files(dir.path_join(child)))
	return problems


func _find_tests_not_run() -> Array[String]:
	var problems: Array[String] = []
	for script in gut.get_test_collector().scripts:
		if script.was_skipped:
			continue
		for test in script.tests:
			if not test.was_run:
				problems.append("%s: %s was not run" % [script.get_full_name(), test.name])
	return problems


# GUT fails a test for errors raised in its body, but ignores errors raised in
# before_all, before_each, after_each and after_all.
func _find_errors_outside_tests() -> Array[String]:
	var problems: Array[String] = []
	for error in gut.error_tracker.get_errors_for_test(GutUtils.NO_TEST):
		if not error.handled:
			problems.append("raised outside a test body: %s %s (%s:%s)"
					% [error.code, error.rationale, error.file, error.line])
	return problems
