extends GutHookScript
## GUT post-run hook. Fails the run in cases where GUT 9.7.1 exits 0 although
## some tests did not run or something broke around them. Run by check.sh.

const TEST_DIR := "res://tests"
const TEST_PREFIX := "test_"
const ProjectFiles := preload("res://tools/project_files.gd")
const PreRun := preload("res://tools/gut_pre_run.gd")

# Scripts whose tests GUT collected, and the scripts they extend.
var _collected: Dictionary[Script, bool] = {}


func run() -> void:
	var problems: Array[String] = []
	var pre_run := gut.get_pre_run_script_instance() as PreRun
	# Every part sees the same files, so one of them is enough to report lost tests.
	# check.sh makes sure that the first part really ran.
	if pre_run == null or pre_run.part == 1:
		problems.append_array(_find_uncollected_tests(pre_run))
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
		var files: Dictionary[String, bool] = {}
		for collected: Object in gut.get_test_collector().scripts:
			files[collected.path] = true
		# check.sh compares these with the files in the folder.
		for path: String in files:
			print("RAN: ", path)
		# check.sh requires this line, so stopping early never counts as success.
		print("CHECK OK: %d tests passed, %d pending or without asserts"
				% [totals.passing_tests, totals.pending + totals.risky])


# GUT ignores tests in files and classes that do not follow its naming rules, and
# at most prints a warning. Helpers are fine as long as they do not look like tests.
func _find_uncollected_tests(pre_run: PreRun) -> Array[String]:
	var files_with_tests: Dictionary[String, bool] = {}
	var known_files: Dictionary[String, bool] = {}
	var all_collected: Array = gut.get_test_collector().scripts.duplicate()
	if pre_run != null:
		all_collected.append_array(pre_run.others)
	for collected: Object in all_collected:
		known_files[collected.path] = true
		if not collected.tests.is_empty():
			files_with_tests[collected.path] = true
		var script: Script = collected.load_script()
		while script != null:
			_collected[script] = true
			script = script.get_base_script()

	var problems: Array[String] = []
	for path in ProjectFiles.find("res://", ["gd"]):
		var in_test_dir := path.begins_with(TEST_DIR + "/")
		var has_test_name := path.get_file().to_lower().begins_with(TEST_PREFIX)
		if known_files.has(path):
			if not files_with_tests.has(path):
				problems.append("%s has no %s functions" % [path, TEST_PREFIX])
		elif in_test_dir and path.get_file().begins_with(TEST_PREFIX):
			problems.append("%s was not run: it does not parse or does not extend GutTest" % path)
			continue
		elif in_test_dir and has_test_name:
			problems.append("%s was not run: its name must start with lowercase %s"
					% [path, TEST_PREFIX])
			continue

		var script := load(path) as GDScript
		if script == null:
			continue  # The load step reports it.
		if (in_test_dir or has_test_name or _extends_gut_test(script)) and _has_lost_tests(script):
			problems.append("%s was not run: tests belong in %s/%s<subject>.gd"
					% [path, TEST_DIR, TEST_PREFIX])
		problems.append_array(_find_lost_inner_classes(script, path, in_test_dir, {}))
	return problems


# Classes can refer to each other through constants, so [param visited] remembers
# the ones already checked in this file.
func _find_lost_inner_classes(script: GDScript, path: String, in_test_dir: bool,
		visited: Dictionary[Script, bool]) -> Array[String]:
	var problems: Array[String] = []
	visited[script] = true
	var constants := script.get_script_constant_map()
	for key: StringName in constants:
		# A constant can also hold a preloaded script. That one has a path.
		if not constants[key] is GDScript or constants[key].resource_path != "":
			continue
		var inner: GDScript = constants[key]
		if visited.has(inner):
			continue
		var name := "%s.%s" % [path, key]
		if (in_test_dir or _extends_gut_test(inner)) and _has_lost_tests(inner):
			problems.append(("%s was not run: a test class must start with Test, extend GutTest"
					+ " and be at the top level of a test file") % name)
		problems.append_array(_find_lost_inner_classes(inner, name, in_test_dir, visited))
	return problems


func _has_lost_tests(script: GDScript) -> bool:
	if _collected.has(script):
		return false
	return script.get_script_method_list().any(
			func(method: Dictionary) -> bool: return method.name.begins_with(TEST_PREFIX))


func _extends_gut_test(script: Script) -> bool:
	while script != null:
		if script == GutTest:
			return true
		script = script.get_base_script()
	return false


func _find_tests_not_run() -> Array[String]:
	var problems: Array[String] = []
	for script: Object in gut.get_test_collector().scripts:
		if script.was_skipped:
			continue
		for test: Object in script.tests:
			if not test.was_run:
				problems.append("%s: %s was not run" % [script.get_full_name(), test.name])
	return problems


# GUT fails a test for errors raised in its body, but ignores errors raised in
# before_all, before_each, after_each and after_all.
func _find_errors_outside_tests() -> Array[String]:
	var problems: Array[String] = []
	for error: GutTrackedError in gut.error_tracker.get_errors_for_test(GutUtils.NO_TEST):
		if not error.handled:
			problems.append("raised outside a test body: %s %s (%s:%s)"
					% [error.code, error.rationale, error.file, error.line])
	return problems
