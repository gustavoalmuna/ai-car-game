extends CharacterBody3D
## Controlador del jugador de AICarGame.
##
## Dos modos:
##   - A pie: W avanza, S retrocede, A/D GIRAN el personaje (no se desplazan
##     de lado), Shift corre y Espacio salta.
##   - En el vehiculo: el vehiculo conduce. El jugador desaparece (opcion B,
##     decision D-004) y reaparece al lado del conductor cuando bajas.
##
## Entra y sale del vehiculo con la tecla de interaccion (E).
##
## El estado global (quien conduce, donde esta el jugador) vive en
## GameManager, el autoload del proyecto. Este script solo lo ejecuta.

const INTERACT_ACTION := &"interact"

@export_group("Movement")
## Velocidad al caminar (m/s).
@export var walk_speed := 4.0
## Velocidad al correr con Shift (m/s).
@export var run_speed := 8.0
## Rapidez de giro con A/D (rad/s).
@export var turn_rate := 3.0
## Aceleracion a pie (m/s^2).
@export var walk_acceleration := 40.0
## Frenado a pie (m/s^2).
@export var walk_deceleration := 50.0
## Impulso del salto (m/s).
@export var jump_velocity := 7.0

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
	# A/D GIRAN el personaje: A aumenta la rotacion (izquierda) y D la
	# disminuye (derecha). En Godot la rotacion positiva gira a la izquierda
	# porque el frente es -Z.
	var turn := Input.get_axis(&"walk_left", &"walk_right")
	rotation.y -= turn * turn_rate * delta

	# W avanza y S retrocede, sobre el eje frontal del propio personaje.
	var forward_input := Input.get_axis(&"walk_backward", &"walk_forward")
	var running := Input.is_action_pressed(&"run")
	var speed := run_speed if running else walk_speed

	var forward := -global_transform.basis.z
	var desired := forward * forward_input * speed

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if absf(forward_input) > 0.01:
		horizontal = horizontal.move_toward(desired, walk_acceleration * delta)
	else:
		horizontal = horizontal.move_toward(Vector3.ZERO, walk_deceleration * delta)

	velocity.x = horizontal.x
	velocity.z = horizontal.z

	# Espacio salta, si esta en el suelo.
	if Input.is_action_just_pressed(&"jump") and is_on_floor():
		velocity.y = jump_velocity

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	move_and_slide()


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
