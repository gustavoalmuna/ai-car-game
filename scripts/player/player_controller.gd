extends CharacterBody3D
## Controlador del jugador de AICarGame.
##
## Dos modos:
##   - A pie: se mueve con WASD en vista top-down.
##   - En el vehiculo: el vehiculo conduce. El jugador desaparece (opcion B,
##     decision D-004) y reaparece al lado del conductor cuando bajas.
##
## Entra y sale del vehiculo con la tecla de interaccion (E).
##
## El estado global (quien conduce, donde esta el jugador) vive en
## GameManager, el autoload del proyecto. Este script solo lo ejecuta.

const INTERACT_ACTION := &"interact"

@export_group("Movement")
## Velocidad maxima a pie (m/s).
@export var walk_speed := 6.0
## Aceleracion a pie (m/s^2).
@export var walk_acceleration := 40.0
## Frenado a pie (m/s^2).
@export var walk_deceleration := 50.0

@export_group("Character Mesh")
## Mesh opcional del personaje. Se muestra solo a pie.
@export var character_mesh: Node3D

var _gravity := 30.0
var _control_enabled := true


func _ready() -> void:
	if character_mesh == null:
		character_mesh = get_node_or_null(^"CharacterMesh")
	add_to_group(&"players")
	# Se registra en el estado global para que GameManager sepa quien es.
	var manager := get_node_or_null(^"/root/GameManager")
	if manager != null:
		manager.call(&"register_player", self)


func _exit_tree() -> void:
	# Al salir del arbol se quita del estado global: si no, el manager
	# guardaria una referencia a un nodo ya liberado.
	var manager := get_node_or_null(^"/root/GameManager")
	if manager != null:
		manager.call(&"unregister_player", self)


func _physics_process(delta: float) -> void:
	if not _control_enabled:
		return

	_walk(delta)

	# La posicion global del jugador se publica en GameManager.
	var manager := get_node_or_null(^"/root/GameManager")
	if manager != null:
		manager.call(&"update_player_position", global_position)


## Habilita o deshabilita el control del jugador. Lo llama GameManager al
## entrar y salir del vehiculo.
func set_control_enabled(enabled: bool) -> void:
	_control_enabled = enabled
	if not enabled:
		velocity = Vector3.ZERO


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


## ------------------------------------------------------- Entrar / salir

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(INTERACT_ACTION):
		return

	var manager := get_node_or_null(^"/root/GameManager")
	if manager == null:
		return

	if manager.call(&"is_driving"):
		manager.call(&"exit_vehicle")
	else:
		manager.call(&"try_enter_vehicle")


## Estado para HUD, camara y tests.
func is_driving() -> bool:
	var manager := get_node_or_null(^"/root/GameManager")
	if manager == null:
		return false
	return manager.call(&"is_driving")
