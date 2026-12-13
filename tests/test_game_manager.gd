extends "res://tests/base_case.gd"
## Tests del GameManager: entrar y salir del vehiculo (opcion B, D-004).
##
## Verifica el ciclo completo:
##   - el jugador se sube al coche y desaparece;
##   - su colision se desactiva para que no empuje al coche;
##   - al bajar, el jugador aparece al LADO IZQUIERDO del vehiculo (conductor);
##   - las colisiones del jugador y del coche no se solapan.




func _get_manager() -> Node:
	return Engine.get_main_loop().root.get_node_or_null(^"GameManager")


func test_game_manager_is_registered_as_autoload() -> bool:
	var manager := _get_manager()
	assert_true(manager != null, "GameManager existe como autoload")
	if manager == null:
		return true
	assert_true(manager.has_method(&"enter_vehicle"), "tiene enter_vehicle")
	assert_true(manager.has_method(&"exit_vehicle"), "tiene exit_vehicle")
	assert_true(manager.has_method(&"try_enter_vehicle"), "tiene try_enter_vehicle")
	return true


func test_player_registers_itself_in_the_manager() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var manager := _get_manager()
	var player: Node3D = scene.get_node(^"Player")
	assert_true(manager != null, "GameManager existe")
	assert_true(manager.get(&"player") == player, "el jugador esta registrado")
	await release_scene(scene)
	return true


func test_entering_the_vehicle_hides_the_player_and_disables_collision() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var manager := _get_manager()
	var player: Node3D = scene.get_node(^"Player")
	var car: Node3D = scene.get_node(^"Car")

	manager.call(&"register_player", player)
	manager.call(&"enter_vehicle", car)
	await Engine.get_main_loop().process_frame

	assert_true(manager.call(&"is_driving"), "el estado global dice que se conduce")
	assert_true(manager.get(&"vehicle") == car, "el vehiculo es el coche")

	# El mesh del personaje se oculta (opcion B: el jugador desaparece).
	var mesh := player.get_node(^"CharacterMesh")
	assert_false(mesh.visible, "el mesh del personaje se oculta al subir")

	# La colision se desactiva: si no, el jugador empuja al coche.
	var collision := player.get_node(^"Collision") as CollisionShape3D
	assert_true(collision.disabled, "la colision del jugador se desactiva")

	await release_scene(scene)
	return true


func test_exiting_places_the_player_on_the_driver_side() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var manager := _get_manager()
	var player: Node3D = scene.get_node(^"Player")
	var car: Node3D = scene.get_node(^"Car")

	manager.call(&"register_player", player)
	manager.call(&"enter_vehicle", car)
	await Engine.get_main_loop().process_frame

	# El coche gira mientras se conduce: el jugador debe bajar SIEMPRE por el
	# lado del conductor, sea cual sea la orientacion actual del vehiculo.
	car.global_rotation = Vector3(0.0, PI / 2.0, 0.0)
	manager.call(&"exit_vehicle")
	await Engine.get_main_loop().process_frame

	assert_false(manager.call(&"is_driving"), "ya no se conduce")
	assert_true(manager.get(&"vehicle") == null, "el vehiculo se libera")

	# El lateral se calcula con la base del vehiculo, asi que da igual como
	# este orientado: el jugador queda a su izquierda.
	var left := car.global_transform.basis.x.normalized()
	var offset := player.global_position - car.global_position
	var lateral := offset.dot(left)
	assert_gt(lateral, 0.0, "el jugador aparece en el lado izquierdo del vehiculo")

	# Y a una distancia suficiente para no solapar las colisiones.
	var distance := player.global_position.distance_to(car.global_position)
	assert_gt(distance, 1.5, "el jugador no queda encima del coche")

	# La colision vuelve a estar activa y el mesh visible.
	var collision := player.get_node(^"Collision") as CollisionShape3D
	assert_false(collision.disabled, "la colision del jugador se reactiva")
	var mesh := player.get_node(^"CharacterMesh")
	assert_true(mesh.visible, "el mesh del personaje vuelve a verse")

	await release_scene(scene)
	return true


func test_player_and_car_collisions_do_not_overlap() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var manager := _get_manager()
	var player: Node3D = scene.get_node(^"Player")
	var car: Node3D = scene.get_node(^"Car")

	manager.call(&"register_player", player)
	manager.call(&"enter_vehicle", car)
	await Engine.get_main_loop().process_frame
	manager.call(&"exit_vehicle")
	await Engine.get_main_loop().process_frame

	# El chasis del coche mide 1.75 de ancho. Si el jugador estuviera dentro, su
	# centro estaria a menos de 0.9 del centro del coche en el eje lateral.
	var collision := player.get_node(^"Collision") as CollisionShape3D
	var capsule := collision.shape as CapsuleShape3D
	var left := car.global_transform.basis.x.normalized()
	var lateral := (player.global_position - car.global_position).dot(left)

	# Radio del jugador (0.35) + half ancho del chasis (0.875) + margen.
	var minimum := capsule.radius + 0.875 + 0.1
	assert_gt(absf(lateral), minimum, "la capsula no solapa con el chasis del coche")

	await release_scene(scene)
	return true


func test_manager_tracks_positions() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var manager := _get_manager()
	var player: Node3D = scene.get_node(^"Player")
	var car: Node3D = scene.get_node(^"Car")

	manager.call(&"register_player", player)
	manager.call(&"register_vehicle", car)
	# physics_frame se emite ANTES de ejecutar _physics_process, asi que hace
	# falta un frame mas para que el coche publique su posicion.
	await Engine.get_main_loop().physics_frame
	await Engine.get_main_loop().physics_frame

	var player_position: Vector3 = manager.get(&"player_position")
	var vehicle_position: Vector3 = manager.get(&"vehicle_position")
	# La posicion publicada debe corresponder al nodo. El coche esta en
	# movimiento, asi que se permite una tolerancia pequena (un frame de
	# fisica puede desplazarlo unos mm).
	assert_true(player_position.distance_to(player.global_position) < 0.5, "la posicion del jugador se publica")
	assert_true(vehicle_position.distance_to(car.global_position) < 0.5, "la posicion del vehiculo se publica")

	# free() y no queue_free(): el nodo se invalida en el acto y no deja un
	# frame a medias. queue_free() + await puede dejar el arbol en un estado
	# inconsistente entre tests y colgar el runner.
	await release_scene(scene)
	return true


func test_registering_a_vehicle_is_not_the_same_as_driving_it() -> bool:
	# Regresion: registrar un vehiculo no debe hacer que is_driving() sea
	# true. Son dos conceptos distintos.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var manager := _get_manager()
	var car: Node3D = scene.get_node(^"Car")

	manager.call(&"register_vehicle", car)
	await Engine.get_main_loop().process_frame

	assert_false(manager.call(&"is_driving"), "registrar no significa conducir")
	assert_true(manager.get(&"vehicle") == null, "no hay vehiculo conduciendo")

	# Pero el vehiculo esta disponible para subirse.
	var registered: Array = manager.get(&"registered_vehicles")
	assert_true(registered.has(car), "el vehiculo queda registrado como disponible")

	await release_scene(scene)
	return true



