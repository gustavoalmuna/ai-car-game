extends SceneTree
## Registra los autoloads globales del proyecto en project.godot.
##
## GameManager es el singleton que guarda el estado global (jugador, vehiculo,
## posiciones). Se registra aqui porque editar el bloque [autoload] a mano es
## propenso a errores de formato.
##
## Uso: godot --headless --path . --script res://tools/setup_autoloads.gd

const CONFIG_PATH := "res://project.godot"

const AUTOLOADS := {
	"GameManager": "res://scripts/global/game_manager.gd",
}


func _initialize() -> void:
	var config := ConfigFile.new()
	var err := config.load(CONFIG_PATH)
	if err != OK:
		push_error("No se pudo cargar %s (error %d)" % [CONFIG_PATH, err])
		quit(1)
		return

	for name in AUTOLOADS.keys():
		var path: String = AUTOLOADS[name]
		if not ResourceLoader.exists(path):
			push_error("El script del autoload no existe: " + path)
			quit(1)
			return
		# "*res://..." indica que se registra como singleton.
		config.set_value("autoload", name, "*" + path)

	err = config.save(CONFIG_PATH)
	if err != OK:
		push_error("No se pudo guardar %s (error %d)" % [CONFIG_PATH, err])
		quit(1)
		return

	print("Autoloads registrados: ", AUTOLOADS.size())
	for name in AUTOLOADS.keys():
		print("  ", name, " -> ", AUTOLOADS[name])
	quit(0)
