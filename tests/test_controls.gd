extends "res://tests/base_case.gd"
## Tests de controles: vehiculo y personaje.
##
## Simulan la entrada con Input.action_press, igual que haria el teclado.

const INPUT_ACTIONS: Array[StringName] = [
	&"accelerate", &"brake", &"steer_left", &"steer_right", &"drift",
	&"handbrake", &"reset_car",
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


## --------------------------------------------- Conduccion (D-027 a D-029)

func _enter_car(scene: Node) -> VehicleBody3D:
	var manager := _get_manager()
	var player: Node3D = scene.get_node(^"Player")
	var car: VehicleBody3D = scene.get_node(^"Car")
	manager.call(&"register_player", player)
	manager.call(&"enter_vehicle", car)
	await Engine.get_main_loop().physics_frame
	return car


func _place_car(car: VehicleBody3D, position: Vector3, yaw: float) -> void:
	car.global_position = position
	car.global_rotation = Vector3(0.0, yaw, 0.0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await Engine.get_main_loop().physics_frame


func test_car_advances_toward_its_nose() -> bool:
	# D-027: el frente del coche es +Z. Con rotacion 0, W debe desplazarlo
	# hacia +Z (hacia donde mira el morro), no hacia -Z.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car := await _enter_car(scene)
	await _place_car(car, Vector3(0.0, 0.4, 0.0), 0.0)

	var start := car.global_position
	Input.action_press(&"accelerate")
	for i in 45:
		await Engine.get_main_loop().physics_frame
	_release_all()

	var delta := car.global_position - start
	assert_gt(delta.z, 1.0, "el coche avanza hacia su morro (+Z con rotacion 0)")
	await release_scene(scene)
	return true


func test_car_turns_right_with_d() -> bool:
	# D-030: D debe girar hacia la derecha DEL CONDUCTOR. Se comprueba con el
	# producto vectorial (la derecha del conductor es forward x up), que no
	# depende de la orientacion inicial ni del signo del yaw. Ademas se espera
	# a que la fisica se asiente tras el teletransporte: con un solo frame de
	# espera el transitorio del aterrizaje contaminaba la medida y daba el
	# signo contrario.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car := await _enter_car(scene)
	await _place_car(car, Vector3(26.0, 0.4, 0.0), -PI / 2.0)
	for i in 20:
		await Engine.get_main_loop().physics_frame

	var forward0: Vector3 = car.global_transform.basis.z.normalized()
	var right: Vector3 = forward0.cross(Vector3.UP)

	Input.action_press(&"accelerate")
	Input.action_press(&"steer_right")
	for i in 45:
		await Engine.get_main_loop().physics_frame
	_release_all()

	var turn: Vector3 = car.global_transform.basis.z.normalized() - forward0
	assert_gt(turn.dot(right), 0.05, "D gira hacia la derecha del conductor")
	await release_scene(scene)
	return true


func test_car_coasts_gently_when_throttle_is_released() -> bool:
	# Al soltar W el coche rueda y pierde velocidad poco a poco (D-029),
	# como un vehiculo normal: menos de 2.5 m/s^2, no un frenazo en seco.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car := await _enter_car(scene)
	await _place_car(car, Vector3(26.0, 0.4, 0.0), -PI / 2.0)

	Input.action_press(&"accelerate")
	for i in 75:
		await Engine.get_main_loop().physics_frame
	Input.action_release(&"accelerate")
	var speed0: float = car.call("get_forward_speed")
	for i in 30:
		await Engine.get_main_loop().physics_frame
	var speed1: float = car.call("get_forward_speed")
	var decel: float = (speed0 - speed1) / 0.5

	assert_gt(speed0, 5.0, "habia velocidad antes de soltar el acelerador")
	assert_lt(decel, 2.5, "soltar el acelerador frena poco a poco")
	await release_scene(scene)
	return true


func test_reverse_is_half_the_forward_speed() -> bool:
	# D-028: la marcha atras acelera con contundencia y su tope es la mitad
	# del tope hacia delante.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car := await _enter_car(scene)
	assert_eq(car.get("max_reverse_speed"), car.get("max_speed") / 2.0,
			"el tope de marcha atras es la mitad del de avance")
	await _place_car(car, Vector3(0.0, 0.4, 8.0), 0.0)

	Input.action_press(&"brake")
	for i in 120:
		await Engine.get_main_loop().physics_frame
	_release_all()

	var reverse_speed: float = -car.call("get_forward_speed")
	assert_gt(reverse_speed, 9.0, "la marcha atras alcanza buena velocidad")
	assert_lt(reverse_speed, car.get("max_reverse_speed") + 3.0,
			"la marcha atras no supera mucho su tope")
	await release_scene(scene)
	return true


func test_handbrake_stops_car_at_any_speed() -> bool:
	# D-031: el freno de mano (Espacio) PARA DE GOLPE a cualquier velocidad:
	# en medio segundo pierde mas de la mitad de la velocidad y en un segundo
	# esta parado. Y funciona con el acelerador pisado: el freno manda sobre
	# el motor.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car := await _enter_car(scene)
	await _place_car(car, Vector3(26.0, 0.4, 0.0), -PI / 2.0)
	for i in 20:
		await Engine.get_main_loop().physics_frame

	Input.action_press(&"accelerate")
	for i in 75:
		await Engine.get_main_loop().physics_frame
	Input.action_release(&"accelerate")
	var speed0: float = car.call("get_forward_speed")

	Input.action_press(&"handbrake")
	var speed_half := 0.0
	for i in 60:
		await Engine.get_main_loop().physics_frame
		if i == 29:
			speed_half = car.call("get_forward_speed")
	_release_all()
	var speed_end: float = car.call("get_forward_speed")

	assert_gt(speed0, 5.0, "habia velocidad antes del freno de mano")
	assert_lt(speed_half, speed0 * 0.4, "a medio segundo perdio mas del 60%: frenada de golpe")
	assert_lt(speed_end, 1.0, "en un segundo esta practicamente parado")

	# Con el acelerador PISADO tambien frena de golpe: el freno manda al motor.
	Input.action_press(&"accelerate")
	for i in 45:
		await Engine.get_main_loop().physics_frame
	var speed_running: float = car.call("get_forward_speed")
	Input.action_press(&"handbrake")
	var speed_half2 := 0.0
	for i in 30:
		await Engine.get_main_loop().physics_frame
		if i == 29:
			speed_half2 = car.call("get_forward_speed")
	_release_all()

	assert_gt(speed_running, 3.0, "el coche volvio a acelerar")
	assert_lt(speed_half2, speed_running * 0.4, "con W pisado el freno de mano tambien frena de golpe")
	await release_scene(scene)
	return true


func test_drift_slides_while_keeping_speed() -> bool:
	# D-032: el drift (Shift) hace que el coche DOBLE MAS RAPIDO y derrape
	# conservando velocidad: giro rapido (mas de 1.2 rad en 1 s), angulo de
	# derrape visible entre el morro y la trayectoria, y velocidad que no se
	# cae. A alta velocidad la guiñada se limita sola (v*w acotado por
	# drift_yaw_lat_accel): derrape estable, sin trompo.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car := await _enter_car(scene)

	# Fase 1: velocidad de ciudad (~11 m/s).
	await _place_car(car, Vector3(26.0, 0.4, 0.0), -PI / 2.0)
	for i in 20:
		await Engine.get_main_loop().physics_frame
	Input.action_press(&"accelerate")
	for i in 90:
		await Engine.get_main_loop().physics_frame
	var speed0: float = car.call("get_forward_speed")
	var yaw0: float = car.rotation.y
	Input.action_press(&"accelerate")
	Input.action_press(&"steer_left")
	Input.action_press(&"drift")
	var slip_max := 0.0
	for i in 60:
		await Engine.get_main_loop().physics_frame
		var vel: Vector3 = car.linear_velocity
		if vel.length() > 1.0:
			slip_max = maxf(slip_max, rad_to_deg(acos(
					clampf(car.call("get_forward_speed") / vel.length(), -1.0, 1.0))))
	_release_all()
	var dyaw: float = car.rotation.y - yaw0
	var speed1: float = car.call("get_forward_speed")

	assert_gt(absf(dyaw), 1.2, "el drift gira el coche rapido (mas de 1.2 rad en 1 s)")
	assert_gt(slip_max, 8.0, "hay angulo de derrape visible entre morro y trayectoria")
	assert_gt(speed1, speed0 * 0.8, "el drift conserva la velocidad")

	# Fase 2: alta velocidad (~17.5 m/s): la guiñada limitada no debe trompear.
	await _place_car(car, Vector3(26.0, 0.4, 0.0), -PI / 2.0)
	for i in 20:
		await Engine.get_main_loop().physics_frame
	Input.action_press(&"accelerate")
	for i in 150:
		await Engine.get_main_loop().physics_frame
	var fast0: float = car.call("get_forward_speed")
	Input.action_press(&"accelerate")
	Input.action_press(&"steer_left")
	Input.action_press(&"drift")
	var fast_slip := 0.0
	for i in 60:
		await Engine.get_main_loop().physics_frame
		var vel: Vector3 = car.linear_velocity
		if vel.length() > 1.0:
			fast_slip = maxf(fast_slip, rad_to_deg(acos(
					clampf(car.call("get_forward_speed") / vel.length(), -1.0, 1.0))))
	_release_all()
	var fast1: float = car.call("get_forward_speed")

	assert_lt(fast_slip, 45.0, "a alta velocidad el derrape no se convierte en trompo")
	assert_gt(fast1, fast0 * 0.85, "a alta velocidad el drift conserva la velocidad")
	await release_scene(scene)
	return true


func test_drift_without_steering_does_not_spin() -> bool:
	# Shift sin girar: el coche derrapa recto, no entra en trompo solo.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car := await _enter_car(scene)
	await _place_car(car, Vector3(26.0, 0.4, 0.0), -PI / 2.0)
	for i in 20:
		await Engine.get_main_loop().physics_frame

	Input.action_press(&"accelerate")
	for i in 90:
		await Engine.get_main_loop().physics_frame
	var yaw0: float = car.rotation.y
	Input.action_press(&"drift")
	for i in 30:
		await Engine.get_main_loop().physics_frame
	_release_all()

	assert_lt(absf(car.rotation.y - yaw0), 0.25, "drift sin steering no gira el coche")
	await release_scene(scene)
	return true


func test_r_key_uprights_a_flipped_car() -> bool:
	# D-034: con el coche volcado, R lo endereza conservando el rumbo del
	# morro y estabiliza el movimiento.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car := await _enter_car(scene)
	# Se voltea el coche (techo abajo) a cierta altura y se deja caer.
	car.global_position = Vector3(0.0, 1.2, 0.0)
	car.global_rotation = Vector3(PI, -PI / 2.0, 0.0)
	for i in 30:
		await Engine.get_main_loop().physics_frame

	var uprightness: float = car.global_transform.basis.y.dot(Vector3.UP)
	assert_lt(uprightness, 0.5, "el coche esta volcado antes de R")
	var heading_before: Vector3 = car.global_transform.basis.z.normalized()
	heading_before.y = 0.0
	heading_before = heading_before.normalized()

	Input.action_press(&"reset_car")
	await Engine.get_main_loop().physics_frame
	await Engine.get_main_loop().physics_frame
	Input.action_release(&"reset_car")
	for i in 40:
		await Engine.get_main_loop().physics_frame

	assert_gt(car.global_transform.basis.y.dot(Vector3.UP), 0.9, "R endereza el coche")
	var heading_after: Vector3 = car.global_transform.basis.z.normalized()
	assert_gt(heading_after.dot(heading_before), 0.9, "R conserva el rumbo del morro")
	assert_lt(car.global_position.y, 1.0, "el coche quedo apoyado en el suelo")
	assert_lt(car.linear_velocity.length(), 2.0, "el coche quedo estable tras el enderezado")
	await release_scene(scene)
	return true


func test_r_key_does_nothing_when_nobody_is_driving() -> bool:
	# Sin conductor, R no mueve el coche: no lee controles de conduccion si
	# nadie va dentro.
	var scene := build_main_scene()
	await Engine.get_main_loop().process_frame

	var car: Node3D = scene.get_node(^"Car")
	car.global_position = Vector3(0.0, 1.2, 0.0)
	car.global_rotation = Vector3(PI, 0.0, 0.0)
	for i in 30:
		await Engine.get_main_loop().physics_frame

	Input.action_press(&"reset_car")
	for i in 5:
		await Engine.get_main_loop().physics_frame
	Input.action_release(&"reset_car")

	assert_lt(car.global_transform.basis.y.dot(Vector3.UP), 0.5,
			"sin conductor, R no endereza el coche")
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
	# El personaje aparece en el aire y cae hasta el suelo. Hay que esperar a
	# que toque suelo antes de saltar: si no, is_on_floor() es falso, el salto
	# se ignora y el test falla o pasa segun el timing de carga (flake).
	for i in 30:
		if player.is_on_floor():
			break
		await Engine.get_main_loop().physics_frame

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
