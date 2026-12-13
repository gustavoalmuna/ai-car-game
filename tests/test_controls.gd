extends "res://tests/base_case.gd"
## Tests de controles: vehiculo y personaje.
##
## Simulan la entrada con Input.action_press, igual que haria el teclado.

const INPUT_ACTIONS: Array[StringName] = [
	&"accelerate", &"brake", &"steer_left", &"steer_right", &"drift",
	&"walk_forward", &"walk_backward", &"walk_left", &"walk_right",
	&"run", &"jump",
]


func _release_all() -> void:
	for action in INPUT_ACTIONS:
		Input.action_release(action)


func _get_manager() -> Node:
	return Engine.get_main_loop().root.get_node_or_null(^"GameManager")


func test_car_moves_forward_when_w_is_pressed() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var manager := _get_manager()
	var player: Node3D = scene.get_node(^"Player")
	var car: Node3D = scene.get_node(^"Car")
	manager.call(&"register_player", player)
	manager.call(&"enter_vehicle", car)
	await Engine.get_main_loop().physics_frame

	var start := car.global_position
	Input.action_press(&"accelerate")
	for i in 60:
		await Engine.get_main_loop().physics_frame
	_release_all()

	var moved := (car.global_position - start).length()
	assert_gt(moved, 1.0, "el coche avanza con W")
	await release_scene(scene)
	return true


func test_car_ignores_the_controls_when_nobody_is_driving() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car: Node3D = scene.get_node(^"Car")
	var start := car.global_position
	Input.action_press(&"accelerate")
	for i in 30:
		await Engine.get_main_loop().physics_frame
	_release_all()

	var moved := (car.global_position - start).length()
	assert_lt(moved, 0.5, "el coche no responde si nadie conduce")
	await release_scene(scene)
	return true


func test_player_advances_with_w() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var player: Node3D = scene.get_node(^"Player")
	player.rotation = Vector3.ZERO
	await Engine.get_main_loop().process_frame

	var start := player.global_position
	Input.action_press(&"walk_forward")
	for i in 30:
		await Engine.get_main_loop().physics_frame
	_release_all()

	var delta := player.global_position - start
	assert_gt(delta.length(), 0.3, "W avanza")
	assert_lt(delta.z, -0.1, "avanza hacia el frente del personaje (-Z)")
	await release_scene(scene)
	return true


func test_player_turns_with_a_and_d() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var player: Node3D = scene.get_node(^"Player")
	player.rotation = Vector3.ZERO
	await Engine.get_main_loop().process_frame
	var rot0 := player.rotation.y

	Input.action_press(&"walk_right")
	for i in 20:
		await Engine.get_main_loop().physics_frame
	_release_all()
	var after_d := player.rotation.y
	assert_lt(after_d, rot0 - 0.2, "D gira a la derecha (la rotacion disminuye)")

	Input.action_press(&"walk_left")
	for i in 20:
		await Engine.get_main_loop().physics_frame
	_release_all()
	var after_a := player.rotation.y
	assert_gt(after_a, after_d + 0.2, "A gira a la izquierda (la rotacion aumenta)")
	await release_scene(scene)
	return true


func test_player_runs_with_shift() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var player: Node3D = scene.get_node(^"Player")
	player.rotation = Vector3.ZERO
	await Engine.get_main_loop().process_frame

	var walk_start := player.global_position
	Input.action_press(&"walk_forward")
	for i in 20:
		await Engine.get_main_loop().physics_frame
	_release_all()
	var walk_dist := (player.global_position - walk_start).length()

	await Engine.get_main_loop().process_frame
	var run_start := player.global_position
	Input.action_press(&"walk_forward")
	Input.action_press(&"run")
	for i in 20:
		await Engine.get_main_loop().physics_frame
	_release_all()
	var run_dist := (player.global_position - run_start).length()

	assert_gt(run_dist, walk_dist * 1.3, "Shift hace correr al personaje")
	await release_scene(scene)
	return true


func test_player_jumps_with_space() -> bool:
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var player: Node3D = scene.get_node(^"Player")
	var start_y := player.global_position.y
	print("  [JUMP] start_y=", start_y, " on_floor=", player.is_on_floor(),
		" control_enabled=", player.get("_control_enabled"), " driving=", player.call("is_driving"))

	Input.action_press(&"jump")
	var left_ground := false
	var max_y := start_y
	for i in 40:
		await Engine.get_main_loop().physics_frame
		max_y = maxf(max_y, player.global_position.y)
		if not player.is_on_floor():
			left_ground = true
		if i == 0 or i == 3:
			print("  [JUMP] f", i, " y=", player.global_position.y,
				" on_floor=", player.is_on_floor(), " vel=", player.velocity)
	Input.action_release(&"jump")

	print("  [JUMP] altura=", max_y - start_y, " dejo_el_suelo=", left_ground)
	assert_true(left_ground, "Space deja el suelo")
	assert_gt(max_y - start_y, 0.3, "Space salta")
	await release_scene(scene)
	return true
