extends Node
## Utilidades compartidas por los generadores de escenas de AICarGame.
##
## Las escenas se generan como .tscn normales y editables en el editor; este
## codigo solo existe para poder reconstruirlas de forma consistente.

const MODEL_PATH := "res://models/mini.glb"
const MODEL_SCALE := 0.1
const CAR_SCRIPT := "res://scripts/vehicle/car.gd"
const PLAYER_SCRIPT := "res://scripts/player/player_controller.gd"
const CAMERA_SCRIPT := "res://scripts/vehicle/top_down_camera.gd"
const ENVIRONMENT_PATH := "res://scenes/world_environment.tscn"
const SCENES_DIR := "res://scenes"


func save_scene(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	var result := packed.pack(root)
	if result != OK:
		push_error("No se pudo empaquetar %s (error %d)" % [path, result])
		return
	var err := ResourceSaver.save(packed, path)
	if err != OK:
		push_error("No se pudo guardar %s (error %d)" % [path, err])
	else:
		print("OK ", path)


## Marca los descendientes creados por nosotros como propiedad de root, para que
## PackedScene.pack() los incluya.
##
## IMPORTANTE: no se baja dentro de las escenas ya instanciadas. Si se cambia
## el "owner" de los nodos internos de una instancia, pack() guarda esos nodos
## DOS veces: una como parte de la instancia y otra como hijos propios del
## root. El resultado es una escena con el contenido duplicado.
##
## En una escena instanciada solo se marca la raiz: el interior ya tiene sus
## propios owners y Godot lo guarda como una referencia.
func set_owner_recursive(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		# Si es la raiz de una escena instanciada, su interior se deja intacto.
		if child.scene_file_path != "":
			continue
		set_owner_recursive(child, owner)


func instance_scene(path: String) -> Node:
	var packed: PackedScene = load(path)
	if packed == null:
		push_error("No se pudo cargar " + path)
		return null
	return packed.instantiate()


func make_material(texture_path: String, uv_scale: Vector2, tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex: Texture2D = load(texture_path)
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	mat.roughness = 0.9
	return mat


func make_box(name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = name
	var box := BoxMesh.new()
	box.size = size
	mesh_node.mesh = box
	mesh_node.position = position
	if material != null:
		mesh_node.material_override = material
	return mesh_node


func make_static_box(name: String, size: Vector3, position: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name

	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = position
	body.add_child(shape)

	if material != null:
		var mesh_node := make_box("Mesh", size, position, material)
		body.add_child(mesh_node)

	return body


## Oculta las mallas de rueda del modelo importado: las sustituyen los
## VehicleWheel3D, que giran y frenan de verdad.
func find_wheel_meshes(node: Node) -> Array:
	var found: Array = []
	for child in node.get_children():
		if child is MeshInstance3D:
			var node_name := String(child.name).to_lower()
			if node_name.contains("wheel") or node_name.contains("teer"):
				found.append(child)
		found.append_array(find_wheel_meshes(child))
	return found
