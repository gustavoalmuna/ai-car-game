extends SceneTree
## Genera el prefab del vehiculo: res://scenes/vehicles/car.tscn
##
## VehicleBody3D + 4 VehicleWheel3D + el modelo mini.glb como malla visual.
## La escena queda editable en el editor.

const B := "res://tools/scene_builder.gd"


func _initialize() -> void:
	var builder: Node = load(B).new()
	DirAccess.make_dir_recursive_absolute("res://scenes/vehicles")
	_build_car(builder)
	print("Escena del vehiculo generada.")
	quit(0)


func _build_car(b: Node) -> void:
	var car := VehicleBody3D.new()
	car.name = "Car"
	car.set_script(load(b.CAR_SCRIPT))

	# Centro de gravedad bajo: evita que el coche vuelque en las curvas.
	car.center_of_mass_mode = VehicleBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0.0, -0.1, 0.0)
	car.max_contacts_reported = 8
	car.contact_monitor = true

	# --- Colision del chasis
	var shape := CollisionShape3D.new()
	shape.name = "BodyCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(1.75, 0.7, 3.7)
	shape.shape = box
	shape.position = Vector3(0.0, 0.55, 0.0)
	car.add_child(shape)

	# --- Modelo visual
	var model: Node3D = b.instance_scene(b.MODEL_PATH)
	if model != null:
		model.name = "Model"
		model.scale = Vector3.ONE * b.MODEL_SCALE
		# D-027: verificado empiricamente que un engine_force positivo empuja
		# el VehicleBody3D hacia su +Z local (no hacia -Z como en otros nodos
		# de Godot). El modelo ya apunta a +Z, asi que NO se gira: el morro
		# queda mirando hacia donde el coche realmente avanza.
		model.position = Vector3(0.0, -0.35, 0.0)
		car.add_child(model)

		for wheel_mesh in b.find_wheel_meshes(model):
			wheel_mesh.visible = false

	_add_wheels(car)

	# --- Punto de referencia del asiento (para colocar el personaje)
	var marker := Marker3D.new()
	marker.name = "DriverSeat"
	marker.position = Vector3(0.0, 0.75, 0.0)
	car.add_child(marker)

	b.set_owner_recursive(car, car)
	b.save_scene(car, "res://scenes/vehicles/car.tscn")


func _add_wheels(car: VehicleBody3D) -> void:
	# D-027: el frente del coche es +Z (ahi empuja el motor). Las ruedas de
	# direccion van en +Z y las de traccion en -Z. Los signos de X salen de
	# las posiciones de las ruedas del modelo (su origen no esta centrado).
	var positions := {
		"FrontLeft": Vector3(0.83, 0.035, 1.23),
		"FrontRight": Vector3(-0.62, 0.035, 1.23),
		"RearLeft": Vector3(0.83, 0.035, -1.26),
		"RearRight": Vector3(-0.62, 0.035, -1.26),
	}

	for wheel_name in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]:
		var wheel := VehicleWheel3D.new()
		wheel.name = wheel_name
		# Y = 0.035: el centro de rueda queda a -0.115 respecto al origen del
		# coche, que es donde el modelo coloca sus ruedas. wheel_rest_length
		# (0.15) baja la rueda desde su origen hasta la posicion de reposo.
		wheel.position = positions[wheel_name]
		wheel.wheel_radius = 0.31
		wheel.wheel_rest_length = 0.15
		wheel.suspension_travel = 0.2
		wheel.suspension_stiffness = 50.0
		wheel.suspension_max_force = 8000.0
		wheel.damping_compression = 0.83
		wheel.damping_relaxation = 0.83
		wheel.wheel_roll_influence = 0.1
		wheel.wheel_friction_slip = 10.5

		var is_front: bool = wheel_name.begins_with("Front")
		wheel.use_as_steering = is_front
		# Traccion trasera: permite derrapar con el freno electronico.
		wheel.use_as_traction = not is_front
		if not is_front:
			# persistent = true: el grupo se guarda en el .tscn y sobrevive a
			# que el editor vuelva a cargar la escena.
			wheel.add_to_group(&"rear", true)

		var wheel_mesh := MeshInstance3D.new()
		wheel_mesh.name = "WheelMesh"
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.31
		cylinder.bottom_radius = 0.31
		cylinder.height = 0.22
		cylinder.radial_segments = 16
		wheel_mesh.mesh = cylinder
		wheel_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		wheel_mesh.position = Vector3(0.0, -0.15, 0.0)
		var tyre := StandardMaterial3D.new()
		tyre.albedo_color = Color(0.08, 0.08, 0.09)
		tyre.roughness = 0.9
		wheel_mesh.material_override = tyre
		wheel.add_child(wheel_mesh)

		car.add_child(wheel)
