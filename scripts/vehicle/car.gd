extends VehicleBody3D
## Vehiculo de AICarGame.
##
## Control:
##   - W / flecha arriba: acelera de forma progresiva.
##   - S / flecha abajo: frena en movimiento, marcha atras en parado.
##   - A / D o flechas: giran el vehiculo.
##   - Espacio: freno de mano (drift).
##
## El coche SOLO responde a los controles cuando alguien lo conduce
## (GameManager.is_driving() y el vehiculo es el suyo). Si no, queda aparcado.
##
## Fisica: VehicleBody3D + VehicleWheel3D (Jolt). El drift usa el freno de mano
## sobre las ruedas traseras, que es lo que permite tomar curvas cerradas
## conservando impulso.

@export_group("Engine")
## Masa del vehiculo (kg). De este valor dependen las fuerzas de motor y freno.
@export var vehicle_mass := 1000.0
## Potencia del motor, en Newtons. Calibrado empiricamente: 4000 acelera a
## ~4 m/s^2 con masa 1000. La doc de Godot sugiere 25-50 para masa 1000, pero
## esa escala no se corresponde con el comportamiento real.
@export var engine_power := 4000.0
## Velocidad maxima hacia delante (m/s).
@export var max_speed := 25.0
## Velocidad maxima en marcha atras (m/s).
@export var max_reverse_speed := 8.0
## Fuerza de frenado, en Newtons. 5000 frena a ~8 m/s^2 con masa 1000.
@export var brake_force := 5000.0
## Fuerza de marcha atras, en Newtons.
@export var reverse_force := 2000.0
## Freno de motor automatico al soltar el acelerador.
@export var engine_brake_amount := 800.0

@export_group("Steering")
## Angulo maximo de direccion a baja velocidad (radianes).
@export var max_steer_angle := 0.52
## Angulo de direccion a alta velocidad (radianes).
@export var steer_angle_at_max_speed := 0.18
## Velocidad a la que el angulo empieza a reducirse (m/s).
@export var steer_speed_falloff := 14.0

@export_group("Drift")
## Velocidad minima para poder derrapar (m/s).
@export var drift_min_speed := 5.0
## Fuerza del freno electronico sobre las ruedas traseras.
@export var handbrake_force := 150.0
## Agarre de las ruedas traseras durante el drift (menor = derrapa mas).
@export var drift_rear_grip := 1.2
## Agarre normal de las ruedas.
@export var normal_rear_grip := 10.5

@export_group("Collision")
## Fraccion de velocidad conservada tras un impacto fuerte.
@export var impact_speed_retention := 0.45
## Velocidad a partir de la cual el impacto penaliza (m/s).
@export var impact_threshold := 6.0

var _drifting := false


func _ready() -> void:
	mass = vehicle_mass
	add_to_group(&"vehicles")
	# El engine_force de cada rueda queda a cero SIEMPRE: si una rueda lleva el
	# suyo, el engine_force del cuerpo se ignora y el coche no avanza.
	for wheel in _wheels():
		wheel.engine_force = 0.0
	# Se registra en el estado global como vehiculo disponible.
	var manager := get_node_or_null(^"/root/GameManager")
	if manager != null:
		manager.call(&"register_vehicle", self)


func _exit_tree() -> void:
	# Al salir de la escena se quita de la lista de vehiculos disponibles.
	var manager := get_node_or_null(^"/root/GameManager")
	if manager != null:
		manager.call(&"unregister_vehicle", self)


func _physics_process(_delta: float) -> void:
	var driven := _is_driven()

	var throttle := 0.0
	var braking := 0.0
	var steering_input := 0.0
	var handbrake := false
	if driven:
		throttle = Input.get_action_strength(&"accelerate")
		braking = Input.get_action_strength(&"brake")
		steering_input = Input.get_action_strength(&"steer_right") - Input.get_action_strength(&"steer_left")
		handbrake = Input.is_action_pressed(&"drift")

	var forward_speed := linear_velocity.dot(-global_transform.basis.z)
	_drifting = handbrake and absf(forward_speed) >= drift_min_speed

	# Motor. SOLO por el cuerpo: ver _ready().
	# Con limitador de velocidad: al llegar al maximo, deja de empujar.
	engine_force = 0.0
	if throttle > 0.0 and forward_speed < max_speed:
		engine_force = engine_power * throttle
	elif braking > 0.0 and forward_speed <= 0.5 and forward_speed > -max_reverse_speed:
		# Marcha atras: S invierte la marcha cuando el coche esta parado.
		engine_force = -reverse_force * braking

	# Direccion, en radianes. Se reduce con la velocidad: a alta velocidad un
	# giro brusco desestabiliza el coche.
	var falloff := clampf(absf(forward_speed) / steer_speed_falloff, 0.0, 1.0)
	steering = clampf(steering_input, -1.0, 1.0) * lerpf(
		max_steer_angle, steer_angle_at_max_speed, falloff)

	# Frenos por rueda: frenado, freno motor al soltar el acelerador, y freno
	# de mano sobre las ruedas traseras.
	for wheel in _wheels():
		var wheel_brake := 0.0
		if braking > 0.0 and forward_speed > 0.5:
			wheel_brake = brake_force * braking
		elif throttle <= 0.0 and braking <= 0.0:
			wheel_brake = engine_brake_amount
		if wheel.is_in_group(&"rear") and _drifting:
			wheel_brake = handbrake_force
		wheel.brake = wheel_brake
		wheel.wheel_friction_slip = drift_rear_grip if (wheel.is_in_group(&"rear") and _drifting) else normal_rear_grip

	# La posicion global del vehiculo se publica en GameManager.
	var manager := get_node_or_null(^"/root/GameManager")
	if manager != null:
		manager.call(&"update_vehicle_position", global_position)


## VehicleBody3D no expone get_wheels(): se recorren los hijos de tipo rueda.
func _wheels() -> Array[VehicleWheel3D]:
	var found: Array[VehicleWheel3D] = []
	for child in get_children():
		if child is VehicleWheel3D:
			found.append(child as VehicleWheel3D)
	return found


## True si el jugador esta subido a ESTE vehiculo. Si no, el coche no lee los
## controles de conduccion.
func _is_driven() -> bool:
	var manager := get_node_or_null(^"/root/GameManager")
	if manager == null:
		return false
	if not manager.call(&"is_driving"):
		return false
	return manager.call(&"get_vehicle") == self


## Consultas para HUD, camara y tests.
func get_forward_speed() -> float:
	return linear_velocity.dot(-global_transform.basis.z)


func get_speed_kmh() -> float:
	return absf(get_forward_speed()) * 3.6


func is_drifting() -> bool:
	return _drifting
