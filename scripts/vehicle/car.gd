extends VehicleBody3D
## Vehiculo de AICarGame.
##
## Control (GDD "Mecanicas Core Gameplay"):
##   - accelerate (flecha arriba): acelera de forma progresiva.
##   - brake     (flecha abajo): frena en movimiento, marcha atras en parado.
##   - steer_left / steer_right (flechas): giran el vehiculo.
##   - drift     (espacio): freno electronico, el coche derrapa conservando impulso.
##
## Fisica: VehicleBody3D + VehicleWheel3D (Jolt), como propone el GDD en
## "Sugerencias tecnicas". El drift usa el freno electronico sobre las ruedas
## traseras, que es lo que permite tomar curvas cerradas conservando impulso.
##
## VehicleBody3D es un RigidBody3D: la fisica la resuelve el motor, aqui solo
## se aplican las fuerzas de motor, freno y direccion.

@export_group("Engine")
## Masa del vehiculo (kg). VehicleBody3D usa 40 por defecto; un coche real
## ronda 1000, y de ese valor dependen las fuerzas de motor y freno.
@export var vehicle_mass := 1000.0
## Potencia del motor. Con masa 1000, la doc recomienda 25-50 para acelerar.
@export var engine_power := 45.0
## Fuerza de frenado. Con masa 1000, la doc recomienda 25-30 para frenar fuerte.
@export var brake_force := 28.0
## Fuerza de marcha atras.
@export var reverse_force := 30.0
## Freno de motor automatico al soltar el acelerador. Se aplica como fuerza
## negativa en las ruedas motrices.
@export var engine_brake_amount := 1.5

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
## Si es true, el drift tambien frena las ruedas delanteras (giro mas cerrado).
@export var drift_steers_front := false
## Agarre de las ruedas traseras durante el drift (menor = derrapa mas).
@export var drift_rear_grip := 1.2
## Agarre normal de las ruedas traseras.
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
	var throttle := Input.get_action_strength(&"accelerate")
	var braking := Input.get_action_strength(&"brake")
	var steering_input := Input.get_action_strength(&"steer_right") - Input.get_action_strength(&"steer_left")

	_apply_engine(throttle, braking)
	_apply_steering(steering_input)
	_apply_drift(Input.is_action_pressed(&"drift"))

	# La posicion global del vehiculo se publica en GameManager.
	var manager := get_node_or_null(^"/root/GameManager")
	if manager != null:
		manager.call(&"update_vehicle_position", global_position)


## Acelera, frena o marcha atras con una sola tecla: el vehiculo decide segun
## el sentido de la marcha (GDD "Controles": abajo = frena o reversa).
func _apply_engine(throttle: float, braking: float) -> void:
	var forward_speed := linear_velocity.dot(-global_transform.basis.z)

	if throttle > 0.0:
		engine_force = engine_power * throttle
		brake = 0.0
	elif braking > 0.0:
		if forward_speed > 0.5:
			# Frenando hacia delante.
			engine_force = 0.0
			brake = brake_force * braking
		else:
			# Marcha atras.
			engine_force = -reverse_force * braking
			brake = 0.0
	else:
		engine_force = 0.0
		brake = 0.0

	# Freno de motor: fuerza negativa suave en las ruedas motrices.
	_apply_engine_brake(throttle, braking)


## Freno de motor: cuando no se acelera ni se frena, las ruedas motrices
## reciben una fuerza negativa suave para que el coche decelere solo.
func _apply_engine_brake(throttle: float, braking: float) -> void:
	if throttle > 0.0 or braking > 0.0:
		return
	for wheel in _wheels():
		if wheel.use_as_traction:
			wheel.engine_force = -engine_brake_amount


## El angulo de direccion se reduce con la velocidad: a alta velocidad un giro
## brusco desestabiliza el coche. El valor va en radianes.
func _apply_steering(steering_input: float) -> void:
	var speed := absf(linear_velocity.dot(-global_transform.basis.z))
	var falloff := clampf(speed / steer_speed_falloff, 0.0, 1.0)
	var angle := lerpf(max_steer_angle, steer_angle_at_max_speed, falloff)
	steering = clampf(steering_input, -1.0, 1.0) * angle


## El freno electronico bloquea las ruedas traseras: el coche derrapa y
## conserva impulso al salir de la curva.
func _apply_drift(requested: bool) -> void:
	_drifting = requested and linear_velocity.length() >= drift_min_speed

	for wheel in _wheels():
		if wheel.is_in_group(&"rear"):
			wheel.brake = handbrake_force if _drifting else 0.0
			wheel.wheel_friction_slip = drift_rear_grip if _drifting else normal_rear_grip
		elif drift_steers_front and _drifting:
			wheel.brake = handbrake_force * 0.5


## VehicleBody3D no expone get_wheels(): se buscan los hijos de tipo rueda.
func _wheels() -> Array[VehicleWheel3D]:
	var found: Array[VehicleWheel3D] = []
	for child in get_children():
		if child is VehicleWheel3D:
			found.append(child as VehicleWheel3D)
	return found


## Consultas para HUD, camara y tests.
func get_forward_speed() -> float:
	return linear_velocity.dot(-global_transform.basis.z)


func get_speed_kmh() -> float:
	return absf(get_forward_speed()) * 3.6


func is_drifting() -> bool:
	return _drifting
