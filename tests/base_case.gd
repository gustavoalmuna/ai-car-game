extends RefCounted
## Base class for GDScript tests.
##
## Convention (see tests/test_runner.gd):
##   - A test method MUST end with `return true`.
##   - A runtime error aborts the method before that return, so the runner sees a
##     false/null result and counts the test as failed.
##   - Assert helpers record the failure and let the test continue, so one run
##     reports every problem instead of only the first one.

## Human readable description of each failure recorded during the last test.
var failures: Array[String] = []


func assert_eq(actual, expected, label: String = "") -> void:
	if actual == expected:
		return
	_record(label, "assert_eq", "expected %s, got %s" % [_str(expected), _str(actual)])


func assert_ne(actual, unexpected, label: String = "") -> void:
	if actual != unexpected:
		return
	_record(label, "assert_ne", "expected a value different from %s" % _str(unexpected))


func assert_true(value, label: String = "") -> void:
	if value:
		return
	_record(label, "assert_true", "expected true, got %s" % _str(value))


func assert_false(value, label: String = "") -> void:
	if not value:
		return
	_record(label, "assert_false", "expected false, got %s" % _str(value))


func assert_gt(actual, threshold, label: String = "") -> void:
	if actual > threshold:
		return
	_record(label, "assert_gt", "expected %s > %s" % [_str(actual), _str(threshold)])


func assert_ge(actual, threshold, label: String = "") -> void:
	if actual >= threshold:
		return
	_record(label, "assert_ge", "expected %s >= %s" % [_str(actual), _str(threshold)])


func assert_in_range(actual, min_value, max_value, label: String = "") -> void:
	if actual >= min_value and actual <= max_value:
		return
	_record(label, "assert_in_range", "expected %s within [%s, %s]" % [
		_str(actual), _str(min_value), _str(max_value)
	])


## Record a failure without an assertion.
func fail(label: String, message: String = "") -> void:
	_record(label, "fail", message)


## Discard the failures recorded so far.
##
## Used by self-checks that deliberately trigger a failing assertion to prove
## the harness reports it: the intentional failure must not count against the
## test that verifies the harness.
func clear_failures() -> void:
	failures.clear()


func _record(label: String, kind: String, message: String) -> void:
	var name := label if label != "" else kind
	failures.append("%s (%s)" % [name, message])


func _str(value) -> String:
	return str(value)
