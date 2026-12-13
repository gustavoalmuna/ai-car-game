extends SceneTree
## Genera la pista de prueba: res://scenes/tracks/track_01.tscn
##
## Circuito rectangular cerrado con asfalto, muro exterior, anillo interior
## de obstaculos y linea de meta. Todo con colision estatica para que el
## coche y el jugador no caigan al vacio.

const B := "res://tools/scene_builder.gd"


func _initialize() -> void:
	var builder: Node = load(B).new()
	DirAccess.make_dir_recursive_absolute("res://scenes/tracks")
	_build_track(builder)
	print("Pista generada.")
	quit(0)


func _build_track(b: Node) -> void:
	var track := Node3D.new()
	track.name = "Track01"

	var asphalt: StandardMaterial3D = b.make_material("res://textures/asphalt_01.png", Vector2(10.0, 2.0), Color(0.62, 0.62, 0.65))
	var brick: StandardMaterial3D = b.make_material("res://textures/brick_01.png", Vector2(8.0, 1.0), Color(0.7, 0.62, 0.58))
	var ground_mat: StandardMaterial3D = b.make_material("res://textures/ground_01.png", Vector2(14.0, 10.0), Color(0.55, 0.55, 0.5))

	# --- Suelo general
	track.add_child(b.make_static_box(
		"Ground", Vector3(140.0, 1.0, 100.0), Vector3(0.0, -0.5, 0.0), ground_mat))

	# --- Asfalto: anillo rectangular
	var road_segments := [
		["RoadNorth", Vector3(0.0, 0.05, 19.0), Vector3(80.0, 0.1, 12.0)],
		["RoadSouth", Vector3(0.0, 0.05, -19.0), Vector3(80.0, 0.1, 12.0)],
		["RoadEast", Vector3(34.0, 0.05, 0.0), Vector3(12.0, 0.1, 26.0)],
		["RoadWest", Vector3(-34.0, 0.05, 0.0), Vector3(12.0, 0.1, 26.0)],
	]
	for segment in road_segments:
		track.add_child(b.make_static_box(segment[0], segment[2], segment[1], asphalt))

	# --- Muros: delimitan la pista (colision) y hacen de borde visible.
	var walls := [
		["WallOuterNorth", Vector3(0.0, 0.6, 25.5), Vector3(82.0, 1.2, 1.0)],
		["WallOuterSouth", Vector3(0.0, 0.6, -25.5), Vector3(82.0, 1.2, 1.0)],
		["WallOuterEast", Vector3(40.5, 0.6, 0.0), Vector3(1.0, 1.2, 52.0)],
		["WallOuterWest", Vector3(-40.5, 0.6, 0.0), Vector3(1.0, 1.2, 52.0)],
		["WallInnerNorth", Vector3(0.0, 0.6, 12.5), Vector3(56.0, 1.2, 1.0)],
		["WallInnerSouth", Vector3(0.0, 0.6, -12.5), Vector3(56.0, 1.2, 1.0)],
		["WallInnerEast", Vector3(28.5, 0.6, 0.0), Vector3(1.0, 1.2, 24.0)],
		["WallInnerWest", Vector3(-28.5, 0.6, 0.0), Vector3(1.0, 1.2, 24.0)],
	]
	for wall in walls:
		track.add_child(b.make_static_box(wall[0], wall[2], wall[1], brick))

	# --- Linea de meta y su area de deteccion (logica de vueltas).
	var finish_mat := StandardMaterial3D.new()
	finish_mat.albedo_color = Color(0.95, 0.95, 0.95)
	track.add_child(b.make_box(
		"StartFinishLine", Vector3(1.0, 0.02, 12.0), Vector3(0.0, 0.12, 19.0), finish_mat))

	var finish_area := Area3D.new()
	finish_area.name = "StartFinishArea"
	var finish_shape := CollisionShape3D.new()
	finish_shape.name = "Collision"
	var finish_box := BoxShape3D.new()
	finish_box.size = Vector3(2.0, 3.0, 12.0)
	finish_shape.shape = finish_box
	finish_shape.position = Vector3(0.0, 1.5, 19.0)
	finish_area.add_child(finish_shape)
	track.add_child(finish_area)

	# --- Referencia de la linea de salida.
	var start_marker := Marker3D.new()
	start_marker.name = "StartLine"
	start_marker.position = Vector3(0.0, 0.0, 19.0)
	track.add_child(start_marker)

	b.set_owner_recursive(track, track)
	b.save_scene(track, "res://scenes/tracks/track_01.tscn")
