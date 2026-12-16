extends Node
## GameManager: estado global del juego (autoload).
##
## Es el unico punto de verdad sobre quien esta conduciendo y donde esta el
## jugador. Todo lo que deba ejecutarse en todas las escenas del proyecto
## (HUD, camara, cronometro, transiciones) vive aqui o consulta este estado.
##
## Ver LOG.md, decision D-006.
##
## Flujo de entrar y salir del vehiculo (opcion B, decision D-004):
##   - El jugador camina a pie y se acerca al coche.
##   - E entra: se guarda la posicion de salida, se desactiva la colision del
##     jugador y se oculta su mesh. El control pasa al coche.
##   - E sale: el jugador vuelve al lado izquierdo del vehiculo (lado del
##     conductor), sin solapar colisiones, y recupera el control.

signal player_changed(player: Node3D)
signal vehicle_entered(vehicle: Node3D)
signal vehicle_exited(vehicle: Node3D)
signal money_changed(new_amount: int)

## Distancia al vehiculo a la que el jugador puede subirse (m).
@export var enter_vehicle_radius := 6.0

## Distancia lateral a la que aparece el jugador al bajar del coche (m).
## Suficiente para que la capsula no solape con el chasis del coche.
@export var exit_side_offset := 2.2

## El jugador activo. Null si no hay ninguno.
##
## Puede quedar desregistrado si el nodo sale del arbol (el jugador llama a
## unregister_player en _exit_tree). Por eso las consultas comprueban
## is_instance_valid().
var player: Node3D = null

## El vehiculo que el jugador tiene subido. Null si esta a pie.
##
## OJO: esto NO es "el vehiculo que existe", es "el vehiculo que se esta
## conduciendo". Los vehiculos disponibles se localizan por el grupo
## "vehicles". Confundir ambas cosas hace que is_driving() devuelva true sin
## haber subido a ningun sitio.
var vehicle: Node3D = null

## Vehiculos registrados en la escena (grupo "vehicles"). Permite saber
## cuantos hay sin buscarlos cada vez.
var registered_vehicles: Array[Node3D] = []

## Punto de aparicion por defecto (Marker3D de la pista). Si es null se usa el
## origen del mundo.
var spawn_point: Node3D = null

## Escena del jugador, para poder instanciarlo de nuevo al salir del coche.
var player_scene: PackedScene = null

## Posicion global donde el jugador esta o donde aparecera al bajar del coche.
var player_position: Vector3 = Vector3.ZERO
var vehicle_position: Vector3 = Vector3.ZERO

var _exit_position: Vector3 = Vector3.ZERO
## Dinero ganado por el jugador (historia #1, ver D-038).
## Lo suma el sistema de entregas y lo muestra el HUD. Nunca baja de 0:
## add_money() aplica el clamp. La persistencia llega en la historia #7.
var money: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## --------------------------------------------------------- Registro

func register_player(node: Node3D) -> void:
	# Si el jugador registrado ya no es valido (su nodo salio del arbol),
	# se descarta: si no, compararlo con "==" sobre una referencia liberada
	# puede colgar el proceso.
	if player != null and not is_instance_valid(player):
		player = null

	if player == node:
		return
	player = node
	if node != null:
		player_position = node.global_position
		player_changed.emit(player)


## Quita el jugador si es el registrado. Se llama cuando el nodo sale del arbol:
## si no, el manager guardaria una referencia a un nodo ya liberado.
func unregister_player(node: Node3D) -> void:
	if player == node:
		player = null

## Registra un vehiculo disponible en la escena. NO significa que se este
## conduciendo: eso lo controla "vehicle".
func register_vehicle(node: Node3D) -> void:
	if node == null or not is_instance_valid(node):
		return
	# Se limpian las referencias invalidas antes de comparar.
	_prune_invalid_references()
	if registered_vehicles.has(node):
		return
	registered_vehicles.append(node)


## Quita un vehiculo de la lista (al salir de la escena, por ejemplo).
func unregister_vehicle(node: Node3D) -> void:
	registered_vehicles.erase(node)
	if vehicle == node:
		vehicle = null


## Descarta referencias a nodos ya liberados.
##
## Un autoload vive toda la partida, asi que puede guardar punteros a nodos que
## ya no existen. Comparar "==" contra una referencia liberada puede colgar el
## proceso, asi que se limpian antes de usarlas.
func _prune_invalid_references() -> void:
	if player != null and not is_instance_valid(player):
		player = null
	if vehicle != null and not is_instance_valid(vehicle):
		vehicle = null
	var alive: Array[Node3D] = []
	for registered in registered_vehicles:
		if is_instance_valid(registered):
			alive.append(registered)
	registered_vehicles = alive


## Busca el punto de aparicion en la escena actual.
func find_spawn_point() -> void:
	for node in get_tree().get_nodes_in_group(&"spawn_points"):
		if node is Node3D:
			spawn_point = node as Node3D
			return


## ------------------------------------------------------ Entrar / salir

## Intenta subir al vehiculo mas cercano dentro del radio.
## Devuelve true si se subio.
func try_enter_vehicle() -> bool:
	if vehicle != null:
		return false

	var candidate := _nearest_vehicle()
	if candidate == null:
		return false

	enter_vehicle(candidate)
	return true


func enter_vehicle(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return

	vehicle = target
	vehicle_position = target.global_position

	if player != null and is_instance_valid(player):
		player_position = _driver_side_position(target)
		_set_player_collisions_enabled(player, false)
		_set_player_mesh_visible(player, false)
		# El jugador deja de moverse solo mientras conduce.
		if player.has_method(&"set_control_enabled"):
			player.call(&"set_control_enabled", false)

	vehicle_entered.emit(vehicle)


func exit_vehicle() -> void:
	if vehicle == null:
		return

	var leaving := vehicle

	if player != null and is_instance_valid(player):
		# La posicion de salida se calcula AHORA, con la orientacion actual del
		# vehiculo: el coche puede haber girado mientras se conducia, y el
		# jugador debe bajar siempre por el lado del conductor.
		_exit_position = _driver_side_position(leaving)
		player.global_position = _exit_position
		player_position = _exit_position
		_set_player_collisions_enabled(player, true)
		_set_player_mesh_visible(player, true)
		if player.has_method(&"set_control_enabled"):
			player.call(&"set_control_enabled", true)

	vehicle = null
	vehicle_exited.emit(leaving)


## ------------------------------------------------------------ Consultas

func is_driving() -> bool:
	return vehicle != null and is_instance_valid(vehicle)


func get_player() -> Node3D:
	return player


func get_vehicle() -> Node3D:
	return vehicle


## Posicion donde el jugador aparecera al bajar del vehiculo.
func get_exit_position() -> Vector3:
	return _exit_position


## --------------------------------------------------- Posicion del jugador

## Actualiza la posicion guardada del jugador. La llama el propio jugador
## en cada frame.
func update_player_position(new_position: Vector3) -> void:
	player_position = new_position


## Actualiza la posicion guardada del vehiculo.
func update_vehicle_position(new_position: Vector3) -> void:
	vehicle_position = new_position


## --------------------------------------------------------------- Dinero

## Suma (o resta) dinero y avisa a quien escuche (el HUD).
## El saldo nunca baja de 0: gastar de mas simplemente deja el saldo en 0.
func add_money(amount: int) -> void:
	money = maxi(0, money + amount)
	money_changed.emit(money)

## --------------------------------------------------------------- Utilidades

## Vehiculo mas cercano dentro del radio de entrada.
func _nearest_vehicle() -> Node3D:
	if player == null or not is_instance_valid(player):
		return null

	var best: Node3D = null
	var best_distance := INF

	for candidate in get_tree().get_nodes_in_group(&"vehicles"):
		if not (candidate is Node3D):
			continue
		var node := candidate as Node3D
		if not node.is_inside_tree():
			continue
		var distance := player.global_position.distance_to(node.global_position)
		if distance <= enter_vehicle_radius and distance < best_distance:
			best_distance = distance
			best = node

	return best


## Posicion a un lado del vehiculo, en el lado del conductor (izquierda).
##
## D-027: el frente del coche es +Z, asi que quien conduce mira hacia +Z. Su
## izquierda es el eje X local positivo y "hacia atras" es -Z (a la altura de
## la puerta del conductor, lejos del chasis).
func _driver_side_position(target: Node3D) -> Vector3:
	var left := target.global_transform.basis.x.normalized()
	var back := -target.global_transform.basis.z.normalized()
	return target.global_position + left * exit_side_offset + back * 0.6


func _set_player_collisions_enabled(node: Node3D, enabled: bool) -> void:
	for child in node.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not enabled


func _set_player_mesh_visible(node: Node3D, visible: bool) -> void:
	var mesh := node.get_node_or_null(^"CharacterMesh")
	if mesh is Node3D:
		(mesh as Node3D).visible = visible
