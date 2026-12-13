extends SceneTree
## Genera el prefab del jugador: res://scenes/player/player.tscn
##
## CharacterBody3D con el controlador top-down. El mesh del personaje es un
## placeholder (capsula) bajo el nodo "CharacterMesh": se puede sustituir por
## un modelo .glb arrastrandolo ahi dentro, sin tocar el script.
##
## Escena separada del FPC: el FPC original no se modifica ni se reemplaza.

const B := "res://tools/scene_builder.gd"


func _initialize() -> void:
	var builder: Node = load(B).new()
	DirAccess.make_dir_recursive_absolute("res://scenes/player")
	_build_player(builder)
	print("Escena del jugador generada.")
	quit(0)


func _build_player(b: Node) -> void:
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load(b.PLAYER_SCRIPT))
	player.add_to_group(&"players")

	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.9, 0.0)
	player.add_child(shape)

	# Mesh del personaje: vacio y editable. El usuario lo rellena con su modelo.
	var character_mesh := Node3D.new()
	character_mesh.name = "CharacterMesh"
	player.add_child(character_mesh)

	# Placeholder visible para poder editar y probar sin assets.
	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "Placeholder"
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.35
	capsule_mesh.height = 1.7
	body_mesh.mesh = capsule_mesh
	body_mesh.position = Vector3(0.0, 0.85, 0.0)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.85, 0.35, 0.25)
	body_mesh.material_override = body_mat
	character_mesh.add_child(body_mesh)

	b.set_owner_recursive(player, player)
	b.save_scene(player, "res://scenes/player/player.tscn")
