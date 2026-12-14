extends VehicleBody3D
## Vehiculo de AICarGame.
##
## Control:
##   - W / flecha arriba: acelera de forma progresiva.
##   - S / flecha abajo: frena en movimiento, marcha atras en parado.
##   - A / D o flechas: giran el vehiculo.
##   - Espacio: freno de mano (frenada de golpe, a cualquier velocidad).
##   - Shift: drift (dobla mas rapido, derrapa conservando velocidad).
##   - R: endereza el coche si esta volcado (solo conduciendo).
##
## El coche SOLO responde a los controles cuando alguien lo conduce
## (GameManager.is_driving() y el vehiculo es el suyo). Si no, queda aparcado.
##
## Fisica: VehicleBody3D + VehicleWheel3D (Jolt). D-027: verificado
## empiricamente que un engine_force positivo empuja el cuerpo hacia su +Z
## local (no hacia -Z como en otros nodos de Godot). El frente del coche ES
## +Z: la malla apunta a +Z y forward_speed se mide contra basis.z.

@export_group("Engine")
## Masa del vehiculo (kg). De este valor dependen las fuerzas de motor y freno.
@export var vehicle_mass := 1000.0
## Potencia del motor, en Newtons (esa SI es una fuerza real). Con la
## disposicion corregida de ruedas (D-027), 4000 acelera a ~7.4 m/s^2 con masa
## 1000. La doc de Godot sugiere 25-50 para masa 1000, pero esa escala no se
## corresponde con el comportamiento real.
@export var engine_power := 4000.0
## Velocidad maxima hacia delante (m/s).
@export var max_speed := 25.0
## Velocidad maxima en marcha atras (m/s): la mitad de la maxima hacia delante.
@export var max_reverse_speed := 12.5
## Fuerza de frenado. OJO: en el modelo de vehiculo de Jolt el brake de cada
## rueda actua como tope de impulso por paso de fisica, no como fuerza. Medido
## empiricamente (D-029): con las 4 ruedas frenando, deceleracion ~ 0.24 *
## brake_force (m/s^2). 33 frena a ~8 m/s^2.
@export var brake_force := 33.0
## Fuerza de marcha atras, en Newtons. La misma del motor: la marcha atras
## acelera con la misma contundencia, solo su tope de velocidad es menor.
@export var reverse_force := 4000.0
## Freno del limitador de marcha atras (mismo tope de impulso que brake_force).
## Al llegar al tope con S pisada, frena en vez de dejar que la inercia de las
## ruedas siga empujando mas alla del limite.
@export var reverse_limiter_brake := 6.0
## Freno de motor al soltar el acelerador (mismo tope de impulso). Muy bajo a
## proposito: las propias ruedas ya frenan a ~0.65 m/s^2 al rodar libres, asi
## que el coche pierde velocidad poco a poco (~1.4 m/s^2 en total), como un
## vehiculo normal. Con 120 se paraba en seco, como si golpeara algo solido.
@export var engine_brake_amount := 3.0

@export_group("Steering")
## Angulo maximo de direccion a baja velocidad (radianes).
@export var max_steer_angle := 0.52
## Angulo de direccion a alta velocidad (radianes).
@export var steer_angle_at_max_speed := 0.18
## Velocidad a la que el angulo empieza a reducirse (m/s).
@export var steer_speed_falloff := 14.0

@export_group("Drift")
## Velocidad minima para considerar que el coche derrapa (m/s).
@export var drift_min_speed := 5.0
## Multiplicador del angulo de direccion durante el drift: al apretar Shift
## el coche DOBLA MAS RAPIDO (D-032).
@export var drift_steer_boost := 1.4
## Velocidad de guiñada objetivo durante el drift (rad/s), segun el steering:
## el morro entra rapido a la curva aunque las traseras patinen. Es la ayuda
## arcade que hace que el drift "entre" de inmediato (D-032).
@export var drift_yaw_speed := 2.2
## Tope de aceleracion lateral que la guiñada del drift puede exigir (m/s^2):
## v * w <= este valor. Sin el tope, a alta velocidad el morro rota mas rapido
## de lo que la trayectoria puede curvar y el coche entra en trompo (medido:
## slip de 81 grados y el coche casi parado). Tambien hace que a mas
## velocidad el derrape sea mas amplio pero menos brusco, como en los arcades.
@export var drift_yaw_lat_accel := 25.0
## Rapidez con la que la guiñada alcanza su objetivo (rad/s^2).
@export var drift_yaw_accel := 8.0
## Freno suave sobre las ruedas traseras durante el drift (tope de impulso).
## Solo actua si se suelta el acelerador a mitad de derrape: con el acelerador
## pisado el motor manda y el drift vive de la perdida de agarre.
@export var drift_brake_force := 8.0
## Freno de mano (Espacio) sobre las CUATRO ruedas: frenada de emergencia, de
## golpe, a cualquier velocidad incluso parado (D-031). Escala de impulso
## (D-029): ~0.24 * valor = deceleracion en m/s^2 con las 4 ruedas frenando.
## 100 ≈ 22 m/s^2: para en ~0.4 s desde 33 km/h y en ~1.1 s a fondo.
@export var handbrake_force := 100.0
## Agarre de las ruedas traseras durante el drift (menor = derrapa mas).
## Moderado a proposito: si queda casi nulo el coche patina de costado sin
## avanzar la curva y se siente que "no dobla" (fallo reportado en D-032).
@export var drift_rear_grip := 2.5
## Agarre de las ruedas DELANTERAS durante el drift. Un poco menor que el
## normal para que la trayectoria "tarde" en seguir al morro: asi el angulo de
## derrape se VE (morro vs. trayectoria), como el 86 del video de referencia.
## La rotacion la da la ayuda de guiñada, no este agarre, por eso el coche
## sigue doblando rapido (D-032).
@export var drift_front_grip := 6.0
## Agarre normal de las ruedas.
@export var normal_rear_grip := 10.5

@export_group("Collision")
## Fraccion de velocidad conservada tras un impacto fuerte.
@export var impact_speed_retention := 0.45
## Velocidad a partir de la cual el impacto penaliza (m/s).
@export var impact_threshold := 6.0

var _drifting := false
var _handbraking := false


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


func _physics_process(delta: float) -> void:
	var driven := _is_driven()

	var throttle := 0.0
	var braking := 0.0
	var steering_input := 0.0
	var handbrake := false
	var drift := false
	if driven:
		throttle = Input.get_action_strength(&"accelerate")
		braking = Input.get_action_strength(&"brake")
		# D-030: verificado con capturas y con el usuario: con el frente en +Z,
		# un steering NEGATIVO giraba el coche hacia su IZQUIERDA (el modelo de
		# ruedas de Jolt responde al reves de lo que se asumio en D-027). Para
		# que D gire hacia la derecha del conductor, D debe dar steering
		# positivo.
		steering_input = Input.get_action_strength(&"steer_right") - Input.get_action_strength(&"steer_left")
		handbrake = Input.is_action_pressed(&"handbrake")
		drift = Input.is_action_pressed(&"drift")
		if Input.is_action_just_pressed(&"reset_car"):
			# D-034: el coche esta volcado o trabado y el conductor pide
			# enderezarlo.
			_reset_upright()

	var forward_speed := linear_velocity.dot(global_transform.basis.z)
	_drifting = drift and absf(forward_speed) >= drift_min_speed
	_handbraking = handbrake

	# Motor. SOLO por el cuerpo: ver _ready().
	# D-031: los frenos ganan al motor. Con el freno de mano (Espacio) o
	# frenando en marcha (S con velocidad), el motor deja de empujar: si
	# engine_force queda activo, Jolt ignora el freno de rueda (D-029) y el
	# coche seguiria acelerando con el freno pisado.
	var engine_on := not (_handbraking or (braking > 0.0 and forward_speed > 0.5))
	engine_force = 0.0
	if engine_on and throttle > 0.0 and forward_speed < max_speed:
		engine_force = engine_power * throttle
	elif engine_on and braking > 0.0 and forward_speed <= 0.5 and forward_speed > -max_reverse_speed:
		# Marcha atras: S invierte la marcha cuando el coche esta (casi) parado.
		engine_force = -reverse_force * braking

	# Direccion, en radianes. Se reduce con la velocidad: a alta velocidad un
	# giro brusco desestabiliza el coche. Durante el drift el angulo se
	# amplifica: apretar Shift hace que el coche doble mas rapido (D-032).
	var falloff := clampf(absf(forward_speed) / steer_speed_falloff, 0.0, 1.0)
	var steer_multiplier := drift_steer_boost if _drifting else 1.0
	steering = clampf(steering_input, -1.0, 1.0) * lerpf(
		max_steer_angle, steer_angle_at_max_speed, falloff) * steer_multiplier

	# Frenos por rueda. D-031: el freno de mano (Espacio) es una frenada de
	# emergencia, DE GOLPE, en las cuatro ruedas y sin derrapar (el derrape es
	# cosa del drift con Shift). Manda sobre cualquier otro freno.
	for wheel in _wheels():
		var wheel_brake := 0.0
		if _handbraking:
			# Freno de mano: para el coche de golpe a cualquier velocidad,
			# incluso en marcha atras o parado.
			wheel_brake = handbrake_force
		elif braking > 0.0 and forward_speed > 0.5:
			# Freno normal: el coche avanza y se pisa el freno.
			wheel_brake = brake_force * braking
		elif braking > 0.0 and forward_speed <= -max_reverse_speed:
			# Limitador de marcha atras: con S pisada y al tope, frena en vez
			# de dejar que la inercia de las ruedas siga empujando.
			wheel_brake = reverse_limiter_brake
		elif throttle <= 0.0 and braking <= 0.0:
			# Freno de motor: el coche sigue rodando y pierde velocidad poco a
			# poco, como un vehiculo normal.
			wheel_brake = engine_brake_amount
		elif _drifting and wheel.is_in_group(&"rear"):
			# Drift: freno suave; lo que hace derrapar es la perdida de
			# agarre, no el freno.
			wheel_brake = drift_brake_force
		wheel.brake = wheel_brake
		# Solo el drift cambia el agarre: el freno de mano frena recto y de
		# golpe, sin derrapar. En el drift las dos ruedas de cada eje pierden
		# algo de agarre (traseras mas), para que la trayectoria tarde en
		# seguir al morro y el angulo de derrape se vea (D-032).
		var slipping: bool = _drifting and absf(forward_speed) >= drift_min_speed
		var wheel_grip := normal_rear_grip
		if slipping:
			wheel_grip = drift_rear_grip if wheel.is_in_group(&"rear") else drift_front_grip
		wheel.wheel_friction_slip = wheel_grip

	# D-032: ayuda de guiñada durante el drift. Con el agarre trasero bajo,
	# las ruedas solas no rotan el coche hacia la curva: patina de costado y
	# se siente que "no dobla". La velocidad angular tiende a la que pide el
	# steering, y el morro entra rapido a la curva como en un arcade. El
	# contra-volante (steering en contra) reduce o invierte el objetivo, asi
	# que el jugador controla el angulo del derrape con el steering.
	# D da steering positivo y gira a la derecha (el yaw baja, D-030): por eso
	# el objetivo lleva el signo invertido.
	if _drifting and forward_speed > 1.0 and absf(steering_input) > 0.01:
		# El objetivo se limita por la aceleracion lateral que los neumaticos
		# pueden seguir: v * w <= drift_yaw_lat_accel. Sin ese tope, a alta
		# velocidad el morro rota mas rapido de lo que la trayectoria puede
		# curvar y el coche entra en trompo (medido: slip de 81 grados y el
		# coche casi parado).
		var speed := maxf(absf(forward_speed), 1.0)
		var target_yaw_rate := -steering_input * minf(
			drift_yaw_speed, drift_yaw_lat_accel / speed)
		angular_velocity.y = move_toward(
			angular_velocity.y, target_yaw_rate, drift_yaw_accel * delta)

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


## Endereza el coche y estabiliza el movimiento (D-034, tecla R).
##
## Conserva el RUMBO: la direccion horizontal hacia la que apunta el morro no
## cambia. Lo que se anula es el vuelco (el coche queda vertical) y toda la
## velocidad: el coche cae sobre sus ruedas y la suspension lo asienta.
## Solo se llama conduciendo: sin conductor, R no mueve el coche.
func _reset_upright() -> void:
	var forward := global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.05:
		# Vuelco exacto sin rumbo horizontal utilizable (techo o patas hacia
		# el cielo): rumbo de reserva hacia +Z.
		forward = Vector3(0.0, 0.0, 1.0)
	forward = forward.normalized()
	var x_axis := Vector3.UP.cross(forward).normalized()
	var y_axis := forward.cross(x_axis)
	global_transform.basis = Basis(x_axis, y_axis, forward)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steering = 0.0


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
	# El frente del coche es +Z (D-027): positivo = avanzando.
	return linear_velocity.dot(global_transform.basis.z)


func get_speed_kmh() -> float:
	return absf(get_forward_speed()) * 3.6


func is_drifting() -> bool:
	return _drifting
