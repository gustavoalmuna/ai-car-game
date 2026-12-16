extends "res://tests/base_case.gd"
## Tests del dinero (historia #1: ver el dinero ganado).
##
## El GameManager (autoload) guarda el saldo; add_money suma (nunca bajo 0)
## y emite money_changed; el HUD de MainGame pinta el monto como "$N".
## Cada test reinicia el saldo a 0 porque el autoload se comparte entre tests.

class _Collector extends RefCounted:
	var values: Array[int] = []

	func collect(amount: int) -> void:
		values.append(amount)


func _get_manager() -> Node:
	return Engine.get_main_loop().root.get_node_or_null(^"GameManager")


func test_money_starts_at_zero_and_add_money_accumulates() -> bool:
	var manager := _get_manager()
	assert_true(manager != null, "GameManager existe como autoload")
	if manager == null:
		return true
	manager.set(&"money", 0)
	assert_eq(manager.get(&"money"), 0, "el dinero empieza en 0")
	manager.call(&"add_money", 30)
	assert_eq(manager.get(&"money"), 30, "add_money suma lo ganado")
	manager.call(&"add_money", 15)
	assert_eq(manager.get(&"money"), 45, "add_money acumula")
	manager.set(&"money", 0)
	return true


func test_add_money_emits_money_changed_with_new_total() -> bool:
	var manager := _get_manager()
	assert_true(manager != null, "GameManager existe como autoload")
	if manager == null:
		return true
	manager.set(&"money", 0)
	var collector := _Collector.new()
	manager.connect(&"money_changed", collector.collect)
	manager.call(&"add_money", 30)
	manager.call(&"add_money", 15)
	assert_eq(collector.values.size(), 2, "money_changed se emite por cada suma")
	if collector.values.size() == 2:
		assert_eq(collector.values[0], 30, "primera emision lleva el nuevo total")
		assert_eq(collector.values[1], 45, "segunda emision lleva el acumulado")
	manager.disconnect(&"money_changed", collector.collect)
	manager.set(&"money", 0)
	return true


func test_money_never_goes_below_zero() -> bool:
	var manager := _get_manager()
	assert_true(manager != null, "GameManager existe como autoload")
	if manager == null:
		return true
	manager.set(&"money", 10)
	manager.call(&"add_money", -25)
	assert_eq(manager.get(&"money"), 0, "el saldo no baja de 0")
	manager.call(&"add_money", -5)
	assert_eq(manager.get(&"money"), 0, "restar en 0 se queda en 0")
	manager.set(&"money", 0)
	return true


func test_hud_label_shows_current_money() -> bool:
	var manager := _get_manager()
	assert_true(manager != null, "GameManager existe como autoload")
	if manager == null:
		return true
	manager.set(&"money", 0)
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var hud := scene.get_node_or_null(^"HUD")
	assert_true(hud != null, "MainGame tiene un HUD")
	if hud == null:
		await release_scene(scene)
		return true

	var label := hud.get_node_or_null(^"MoneyLabel") as Label
	assert_true(label != null, "el HUD tiene MoneyLabel")
	if label == null:
		await release_scene(scene)
		return true

	manager.call(&"add_money", 45)
	await Engine.get_main_loop().process_frame
	assert_eq(label.text, "$45", "el HUD pinta el dinero ganado")

	manager.set(&"money", 0)
	await release_scene(scene)
	return true