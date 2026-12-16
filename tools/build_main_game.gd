extends SceneTree
## Genera la escena principal: res://scenes/MainGame.tscn
##
## Ensambla entorno + luz + pista + coche + jugador + camara top-down.
## La escena queda editable en el editor.

const B := "res://tools/scene_builder.gd"


func _initialize() -> void:
	var builder: Node = load(B).new()
	_build_main(builder)
	print("Escena principal generada.")
	quit(0)


func _build_main(b: Node) -> void:
	var main := Node3D.new()
	main.name = "MainGame"

	# --- Entorno: reutiliza el cielo/SSAO/niebla de la escena de pruebas.
	var environment: Node = b.instance_scene(b.ENVIRONMENT_PATH)
	if environment != null:
		environment.name = "WorldEnvironment"
		main.add_child(environment)

	# --- Luz direccional
	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.rotation_degrees = Vector3(-52.0, 135.0, 0.0)
	light.light_energy = 1.1
	light.shadow_enabled = true
	main.add_child(light)

	# --- Pista
	var track: Node = b.instance_scene("res://scenes/tracks/track_01.tscn")
	if track != null:
		track.name = "Track"
		main.add_child(track)

	# --- Coche
	var car: Node = b.instance_scene("res://scenes/vehicles/car.tscn")
	if car != null:
		car.name = "Car"
		car.position = Vector3(0.0, 0.4, 19.356)
		car.rotation_degrees = Vector3(0.0, -90.0, 0.0)
		main.add_child(car)

	# --- Jugador, junto al coche (para probarlo a pie antes de subir).
	var player: Node = b.instance_scene("res://scenes/player/player.tscn")
	if player != null:
		player.name = "Player"
		player.position = Vector3(3.0, 0.0, 24.0)
		main.add_child(player)

	# --- Camara top-down
	# No se fija "target": la camara consulta a GameManager para saber a quien
	# seguir (el coche si se conduce, el jugador si va a pie).
	var camera := Camera3D.new()
	camera.name = "TopDownCamera"
	camera.set_script(load(b.CAMERA_SCRIPT))
	camera.position = Vector3(0.0, 18.0, 24.0)
	camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	camera.fov = 70.0
	camera.current = true
	main.add_child(camera)

	# --- HUD: dinero (historia #1). CanvasLayer encima de la vista 3D.
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://scripts/ui/hud.gd"))
	var money_label := Label.new()
	money_label.name = "MoneyLabel"
	money_label.text = "$0"
	money_label.position = Vector2(16.0, 12.0)
	money_label.add_theme_font_size_override("font_size", 28)
	money_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	money_label.add_theme_constant_override("outline_size", 6)
	hud.add_child(money_label)
	main.add_child(hud)
	b.set_owner_recursive(main, main)
	b.save_scene(main, "res://scenes/MainGame.tscn")
