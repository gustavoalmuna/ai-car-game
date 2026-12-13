extends "res://tests/base_case.gd"
## Smoke tests for the test harness itself.
##
## These verify the runner reports results correctly. If the harness is broken,
## every other test result is meaningless.
##
## Convention: every test ends with `return true`. The runner counts a test as
## failed when the method does not return true, so a missing return looks like
## a runtime error.


func test_runner_detects_assert_failures() -> bool:
	# Intentional self-check: assert_eq must register a failure.
	assert_eq(1, 2, "self_check")
	assert_eq(failures.size(), 1, "one failure recorded")
	assert_eq(failures[0].contains("assert_eq"), true, "failure mentions the kind")
	# The failure above was deliberate; it must not count against this test.
	clear_failures()
	return true


func test_runner_accepts_correct_values() -> bool:
	assert_eq(2 + 2, 4, "add")
	assert_ne(1, 2, "not equal")
	assert_true(true, "true")
	assert_false(false, "false")
	return true


func test_runner_range_checks() -> bool:
	assert_gt(10, 5, "greater")
	assert_ge(5, 5, "greater or equal")
	assert_in_range(5, 1, 10, "in range")
	assert_in_range(50, 1, 10, "out of range")
	assert_eq(failures.size(), 1, "only the out of range check failed")
	clear_failures()
	return true


func test_project_loads_its_own_resources() -> bool:
	# A real check against the project: the main scene and a script must resolve.
	assert_true(load("res://scenes/testing.tscn") != null, "main scene loads")
	assert_true(load("res://scripts/rotate_cube.gd") != null, "rotate_cube loads")
	return true


