extends SceneTree
## Headless test runner for AICarGame.
##
## Usage:
##   godot --headless --path . --script res://tests/test_runner.gd
##   godot --headless --path . --script res://tests/test_runner.gd -- <filter>
##
## Exit code is 1 when at least one test fails, 0 when all pass.
##
## Godot's exit code only reflects what we pass to quit(). A bare assert() that
## fails stops _initialize() before quit() and the process hangs, so failures are
## counted here with the helpers in tests/test_case.gd instead.

const TEST_DIR := "res://tests"
const RUNNER_FILE := "test_runner.gd"

var _passed := 0
var _failed := 0
var _failure_lines: Array[String] = []


func _initialize() -> void:
	var filter := ""
	for arg in OS.get_cmdline_user_args():
		filter = arg

	var files := _discover(filter)
	if files.is_empty():
		push_error("No test files found in %s (filter: '%s')" % [TEST_DIR, filter])
		quit(1)
		return

	for path in files:
		await _run_file(path)

	_report()


## Test files are every res://tests/test_*.gd except the runner itself.
func _discover(filter: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(TEST_DIR)
	if dir == null:
		return found

	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not dir.current_is_dir() \
				and entry.begins_with("test_") \
				and entry.ends_with(".gd") \
				and entry != RUNNER_FILE:
			var path := TEST_DIR.path_join(entry)
			if filter == "" or entry.contains(filter):
				found.append(path)
		entry = dir.get_next()
	dir.list_dir_end()

	found.sort()
	return found


func _run_file(path: String) -> void:
	var script: Script = load(path)
	if script == null:
		_failed += 1
		_failure_lines.append("%s: could not be loaded (parse error?)" % path.get_file())
		return

	var methods := _test_methods(script)
	if methods.is_empty():
		_failed += 1
		_failure_lines.append("%s: no test_* methods found" % path.get_file())
		return

	for method in methods:
		await _run_test(path, script, method)


func _test_methods(script: Script) -> Array[String]:
	var methods: Array[String] = []
	var instance: Object = script.new()
	if instance == null:
		return methods
	for info in instance.get_method_list():
		var method_name: String = info.get("name", "")
		if method_name.begins_with("test_"):
			methods.append(method_name)
	methods.sort()
	return methods


func _run_test(path: String, script: Script, method: String) -> void:
	# A fresh instance per test keeps the recorded failures isolated.
	var instance = script.new()

	# The call is always awaited: a test may be a coroutine (it can await
	# physics frames or timers). Awaiting a plain value returns it unchanged.
	var result: Variant = await instance.call(method)

	var failures: Array[String] = []
	var recorded: Variant = instance.get("failures")
	if recorded is Array:
		failures.assign(recorded)

	var did_not_finish: bool = result != true
	if did_not_finish or not failures.is_empty():
		_failed += 1
		var note := ""
		if did_not_finish:
			note = " (did not finish: runtime error?)"
		_failure_lines.append("%s::%s%s" % [path.get_file(), method, note])
		for failure in failures:
			_failure_lines.append("    %s" % failure)
		return

	_passed += 1
	print("PASS %s::%s" % [path.get_file(), method])


func _report() -> void:
	print("")
	print("Results: %d passed, %d failed" % [_passed, _failed])
	for line in _failure_lines:
		print(line)
	quit(1 if _failed > 0 else 0)
