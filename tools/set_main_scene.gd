extends SceneTree
## Setea la escena principal del proyecto.
##
## Uso: godot --headless --path . --script res://tools/set_main_scene.gd
##       (opcionalmente con un argumento: la ruta de la escena)

const CONFIG_PATH := "res://project.godot"
const DEFAULT_SCENE := "res://scenes/MainGame.tscn"


func _initialize() -> void:
	var scene_path := DEFAULT_SCENE
	for arg in OS.get_cmdline_user_args():
		scene_path = arg

	if not ResourceLoader.exists(scene_path):
		push_error("La escena no existe: " + scene_path)
		quit(1)
		return

	var config := ConfigFile.new()
	var err := config.load(CONFIG_PATH)
	if err != OK:
		push_error("No se pudo cargar %s (error %d)" % [CONFIG_PATH, err])
		quit(1)
		return

	config.set_value("application", "run/main_scene", scene_path)

	err = config.save(CONFIG_PATH)
	if err != OK:
		push_error("No se pudo guardar %s (error %d)" % [CONFIG_PATH, err])
		quit(1)
		return

	print("Escena principal: ", scene_path)
	quit(0)
