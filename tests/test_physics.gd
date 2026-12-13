extends "res://tests/base_case.gd"
## Test de fisica: nada cae al vacio.
##
## Instancia MainGame y simula unos segundos. El coche y el jugador deben
## quedarse sobre la pista (Y estable), no hundirse ni desaparecer por
## debajo del suelo. Es el fallo tipico al montar una escena nueva: falta
## colision o la geometria esta mal colocada.


func test_car_and_player_stay_on_the_ground() -> bool:
	var packed: PackedScene = load("res://scenes/MainGame.tscn")
	assert_true(packed != null, "MainGame carga")
	if packed == null:
		return true

	# El runner es un SceneTree: se anade la escena como hijo de la raiz.
	var scene: Node = packed.instantiate()
	Engine.get_main_loop().root.add_child(scene)

	# Primer frame: los nodos entran en el arbol.
	await Engine.get_main_loop().process_frame

	var car: Node3D = scene.get_node_or_null(^"Car")
	var player: Node3D = scene.get_node_or_null(^"Player")
	assert_true(car != null, "el coche esta en la escena")
	assert_true(player != null, "el jugador esta en la escena")
	if car == null or player == null:
		scene.queue_free()
		await Engine.get_main_loop().process_frame
		return true

	var car_start_y: float = car.global_position.y
	var player_start_y: float = player.global_position.y

	# Se simulan varios frames de fisica.
	for _i in 60:
		await Engine.get_main_loop().physics_frame

	var car_end_y: float = car.global_position.y
	var player_end_y: float = player.global_position.y

	# El coche no debe hundirse mas de medio metro por debajo de su origen.
	assert_gt(car_end_y, car_start_y - 0.5, "el coche no se hunde")
	# El jugador debe seguir sobre el suelo (no caer al vacio).
	assert_gt(player_end_y, -1.0, "el jugador no cae al vacio")

	scene.queue_free()
	await Engine.get_main_loop().process_frame
	return true

