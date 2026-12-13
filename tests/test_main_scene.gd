extends "res://tests/base_case.gd"
## Tests de la escena principal de AICarGame.
##
## Comprueban que la escena esta montada correctamente: hay camara, luz,
## pista con colisiones, coche y jugador, y que nada cae al vacio.


func test_main_scene_has_camera() -> bool:
	var packed: PackedScene = load("res://scenes/MainGame.tscn")
	assert_true(packed != null, "MainGame carga")
	if packed == null:
		return true

	var scene: Node = packed.instantiate()
	var camera := _find_current_camera(scene)
	assert_true(camera != null, "hay una camara current")
	scene.free()
	return true


func test_main_scene_has_light_and_environment() -> bool:
	var packed: PackedScene = load("res://scenes/MainGame.tscn")
	assert_true(packed != null, "MainGame carga")
	if packed == null:
		return true

	var scene: Node = packed.instantiate()
	var collector := _SceneFacts.new()
	_collect(scene, collector)

	assert_true(collector.has_directional_light, "hay luz direccional")
	assert_true(collector.has_world_environment, "hay WorldEnvironment")
	scene.free()
	return true


func test_car_scene_has_wheels_and_collision() -> bool:
	var packed: PackedScene = load("res://scenes/vehicles/car.tscn")
	assert_true(packed != null, "car.tscn carga")
	if packed == null:
		return true

	var scene: Node = packed.instantiate()
	assert_true(scene is VehicleBody3D, "el coche es un VehicleBody3D")

	var wheels := 0
	var steering_wheels := 0
	var traction_wheels := 0
	var rear_wheels := 0
	var has_collision := false

	for child in scene.get_children():
		if child is VehicleWheel3D:
			wheels += 1
			var wheel := child as VehicleWheel3D
			if wheel.use_as_steering:
				steering_wheels += 1
			if wheel.use_as_traction:
				traction_wheels += 1
			if wheel.is_in_group(&"rear"):
				rear_wheels += 1
		if child is CollisionShape3D:
			has_collision = true

	assert_eq(wheels, 4, "el coche tiene 4 ruedas")
	assert_eq(steering_wheels, 2, "2 ruedas dirigen")
	assert_eq(traction_wheels, 2, "2 ruedas motrices")
	assert_eq(rear_wheels, 2, "2 ruedas son traseras (grupo rear)")
	assert_true(has_collision, "el coche tiene colision de chasis")
	scene.free()
	return true


func test_track_has_collision_bodies() -> bool:
	var packed: PackedScene = load("res://scenes/tracks/track_01.tscn")
	assert_true(packed != null, "track_01 carga")
	if packed == null:
		return true

	var scene: Node = packed.instantiate()
	var collector := _SceneFacts.new()
	_collect(scene, collector)

	# Suelo + asfalto + muros: debe haber varios cuerpos con colision.
	assert_gt(collector.static_bodies, 5, "la pista tiene varios cuerpos con colision")
	assert_gt(collector.areas, 0, "la pista tiene area de meta")
	scene.free()
	return true


func test_player_scene_has_collision_and_mesh_slot() -> bool:
	var packed: PackedScene = load("res://scenes/player/player.tscn")
	assert_true(packed != null, "player.tscn carga")
	if packed == null:
		return true

	var scene: Node = packed.instantiate()
	assert_true(scene is CharacterBody3D, "el jugador es un CharacterBody3D")

	var has_collision := false
	var has_mesh_slot := false
	for child in scene.get_children():
		if child is CollisionShape3D:
			has_collision = true
		if child.name == "CharacterMesh":
			has_mesh_slot = true

	assert_true(has_collision, "el jugador tiene colision")
	assert_true(has_mesh_slot, "el jugador tiene hueco para el mesh (CharacterMesh)")
	scene.free()
	return true


func test_input_actions_exist() -> bool:
	for action in [&"accelerate", &"brake", &"steer_left", &"steer_right", &"drift", &"interact"]:
		assert_true(InputMap.has_action(action), "accion %s existe" % action)
	return true


# ------------------------------------------------------------------ Utilidades

## Recolector de datos de la escena. Se usa en vez de lambdas porque las
## lambdas de GDScript capturan por valor: asignar dentro de la lambda no
## modificaria la variable externa.
class _SceneFacts extends RefCounted:
	var has_directional_light := false
	var has_world_environment := false
	var static_bodies := 0
	var areas := 0


func _collect(node: Node, facts: _SceneFacts) -> void:
	for child in node.get_children():
		if child is DirectionalLight3D:
			facts.has_directional_light = true
		if child is WorldEnvironment:
			facts.has_world_environment = true
		if child is StaticBody3D:
			facts.static_bodies += 1
		if child is Area3D:
			facts.areas += 1
		_collect(child, facts)


func _find_current_camera(node: Node) -> Camera3D:
	var found: Camera3D = null
	for child in node.get_children():
		if found == null and child is Camera3D and (child as Camera3D).current:
			found = child as Camera3D
		if found == null:
			found = _find_current_camera(child)
	return found

