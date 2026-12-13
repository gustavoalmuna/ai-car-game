extends Camera3D
## Camara top-down del vehiculo (GDD "Camara").
##
## - Perspectiva cenital con FOV amplio.
## - Sigue al vehiculo.
## - Se desvia hacia donde viaja (look-ahead) para anticipar las curvas.
##
## El desvio es sutil: suficiente para anticipar, sin desorientar.

@export_group("Follow")
## Objetivo al que sigue la camara. Si es null, busca al jugador.
@export var target: Node3D
## Altura de la camara sobre el objetivo (m).
@export var camera_height := 18.0
## Distancia hacia atras respecto al avance del objetivo (m).
@export var look_ahead_distance := 6.0
## Suavizado del seguimiento de la posicion (por segundo).
@export var follow_smoothing := 6.0

@export_group("Look Ahead")
## Multiplicador del desvio segun la velocidad (0 = sin desvio).
@export var look_ahead_strength := 0.28
## Suavizado del desvio (por segundo).
@export var look_ahead_smoothing := 3.0
## Limite maximo del desvio (m), para que no desorienta.
@export var max_look_ahead := 4.0

@export_group("View")
## Campo de vision en grados (propiedad nativa de Camera3D).
@export_range(1.0, 179.0, 0.1) var view_fov := 70.0

var _look_ahead := Vector3.ZERO


func _ready() -> void:
	fov = view_fov
	rotation_degrees = Vector3(-90.0, 0.0, 0.0)


func _process(delta: float) -> void:
	var subject := _resolve_target()
	if subject == null:
		return

	var desired_ahead := Vector3.ZERO
	var subject_velocity: Variant = subject.get("linear_velocity")
	if subject_velocity == null:
		subject_velocity = subject.get("velocity")
	if subject_velocity is Vector3:
		var horizontal := Vector3(subject_velocity.x, 0.0, subject_velocity.z)
		if horizontal.length() > 0.5:
			desired_ahead = horizontal.normalized() * look_ahead_distance * look_ahead_strength

	desired_ahead = desired_ahead.limit_length(max_look_ahead)
	_look_ahead = _look_ahead.lerp(desired_ahead, 1.0 - exp(-look_ahead_smoothing * delta))

	var target_position := subject.global_position + _look_ahead
	target_position.y = subject.global_position.y + camera_height

	global_position = global_position.lerp(
		target_position,
		1.0 - exp(-follow_smoothing * delta)
	)


## Objetivo a seguir:
##   1. El objetivo asignado en el editor.
##   2. Si no hay, el vehiculo que GameManager dice que se esta conduciendo.
##   3. Si no hay, el jugador.
##
## Asi la camara sigue al coche conduciendo y al jugador a pie, sin tener que
## reconfigurarla.
func _resolve_target() -> Node3D:
	if is_instance_valid(target):
		return target

	var manager := get_node_or_null(^"/root/GameManager")
	if manager != null:
		var driving: Variant = manager.call(&"get_vehicle")
		if driving is Node3D and is_instance_valid(driving):
			return driving as Node3D

		var walker: Variant = manager.call(&"get_player")
		if walker is Node3D and is_instance_valid(walker):
			return walker as Node3D

	# Ultimo recurso: el primer jugador de la escena.
	for node in get_tree().get_nodes_in_group(&"players"):
		if node is Node3D:
			return node as Node3D
	return null
