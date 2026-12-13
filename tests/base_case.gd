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


func assert_lt(actual, threshold, label: String = "") -> void:
	if actual < threshold:
		return
	_record(label, "assert_lt", "expected %s < %s" % [_str(actual), _str(threshold)])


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


## Escena principal cacheada.
##
## Cargarla una sola vez y reusarla evita el problema de instanciar el mismo
## .tscn muchas veces seguidas: los nodos de Godot 4.7 llevan un unique_id
## global y la recarga repetida deja referencias colgando.
static var _cached_main_scene: PackedScene = null


## Instancia MainGame y la anade al arbol.
func build_main_scene() -> Node:
	if _cached_main_scene == null:
		_cached_main_scene = load("res://scenes/MainGame.tscn")
	var scene: Node = _cached_main_scene.instantiate()
	Engine.get_main_loop().root.add_child(scene)
	return scene


## Libera una escena de forma segura.
##
## Usa queue_free() y espera a que el arbol se asiente. Liberar con free() un
## nodo con cuerpos de fisica justo despues de un physics_frame puede dejar la
## fisica bloqueada y colgar el runner entero.
func release_scene(scene: Node) -> void:
	if scene == null or not is_instance_valid(scene):
		return
	scene.queue_free()
	await Engine.get_main_loop().process_frame
	await Engine.get_main_loop().process_frame

