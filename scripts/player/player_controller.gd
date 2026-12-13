extends CharacterBody3D
## Controlador del jugador de AICarGame.
##
## Dos modos:
##   - A pie: se mueve con WASD en vista top-down.
##   - En el vehiculo: el vehiculo conduce (el jugador va montado) y la
##     camara lo sigue.
##
## Entra y sale del vehiculo con la tecla de interaccion (E).
##
## El mesh del personaje es opcional: si no se asigna, el jugador es una
## capsula de test. Cuando entra en un vehiculo se oculta.

signal vehicle_entered(vehicle: Node3D)
signal vehicle_exited()

const INTERACT_ACTION := &"interact"

@export_group("Movement")
## Velocidad maxima a pie (m/s).
@export var walk_speed := 6.0
## Aceleracion a pie (m/s^2).
@export var walk_acceleration := 40.0
## Frenado a pie (m/s^2).
@export var walk_deceleration := 50.0

@export_group("Vehicle")
## Vehiculo actual (null = a pie).
@export var current_vehicle: Node3D
## Radio de busqueda para entrar a un vehiculo.
@export var enter_vehicle_radius := 4.0

@export_group("Character Mesh")
## Mesh opcional del personaje. Se muestra solo a pie.
@export var character_mesh: Node3D

var _gravity := 30.0


func _ready() -> void:
	if character_mesh == null:
		character_mesh = get_node_or_null(^"CharacterMesh")
	_update_character_mesh_visibility()


func _physics_process(delta: float) -> void:
	if is_instance_valid(current_vehicle):
		_follow_vehicle()
	else:
		_walk(delta)


## ------------------------------------------------------------- A pie

func _walk(delta: float) -> void:
	var input_dir := Vector2(
		Input.get_axis(&"walk_left", &"walk_right"),
		Input.get_axis(&"walk_backward", &"walk_forward")
	)
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	var desired := Vector3(input_dir.x, 0.0, input_dir.y) * walk_speed

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal.length() > 0.01:
		horizontal = horizontal.move_toward(desired, walk_deceleration * delta)
	else:
		horizontal = horizontal.move_toward(desired, walk_acceleration * delta)

	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	move_and_slide()

	# En vista top-down el personaje mira hacia donde se mueve.
	if horizontal.length() > 0.1:
		var target_yaw := atan2(-horizontal.x, -horizontal.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-12.0 * delta))


## Montado en el vehiculo: se mantiene a la altura del suelo bajo el coche.
func _follow_vehicle() -> void:
	var target := current_vehicle.global_position
	global_position = Vector3(target.x, global_position.y, target.z)


## ------------------------------------------------------- Entrar / salir

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(INTERACT_ACTION):
		return

	if is_instance_valid(current_vehicle):
		_exit_vehicle()
	else:
		_try_enter_vehicle()


func _try_enter_vehicle() -> void:
	var best: Node3D = null
	var best_distance := INF

	for candidate in get_tree().get_nodes_in_group(&"vehicles"):
		if not (candidate is Node3D):
			continue
		var node := candidate as Node3D
		if not node.is_inside_tree():
			continue
		var distance := global_position.distance_to(node.global_position)
		if distance <= enter_vehicle_radius and distance < best_distance:
			best_distance = distance
			best = node

	if best == null:
		return

	current_vehicle = best
	_update_character_mesh_visibility()
	vehicle_entered.emit(best)


func _exit_vehicle() -> void:
	var exit_position := current_vehicle.global_position
	current_vehicle = null
	global_position = exit_position
	_update_character_mesh_visibility()
	vehicle_exited.emit()


func _update_character_mesh_visibility() -> void:
	if not is_instance_valid(character_mesh):
		return
	character_mesh.visible = current_vehicle == null


## Estado para HUD, camara y tests.
func is_driving() -> bool:
	return is_instance_valid(current_vehicle)
