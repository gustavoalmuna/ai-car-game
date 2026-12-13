extends SceneTree
## Anade el Input Map que especifica el GDD al project.godot.
##
## Acciones (GDD "Controles" y "Sugerencias tecnicas"):
##   accelerate    -> flecha arriba
##   brake        -> flecha abajo (frena o marcha atras)
##   steer_left   -> flecha izquierda
##   steer_right  -> flecha derecha
##   drift        -> espacio (freno electronico)
##   interact     -> E (entrar / salir del vehiculo)
##   walk_forward / walk_backward / walk_left / walk_right -> WASD (a pie)
##
## Las acciones ui_* que ya existen no se tocan: las usa el FPC y el editor.
##
## Uso: godot --headless --path . --script res://tools/setup_input_map.gd

const CONFIG_PATH := "res://project.godot"

# nombre -> [tecla fisica (keycode), tecla alternativa]
const ACTIONS := {
	"accelerate": [KEY_UP, KEY_W],
	"brake": [KEY_DOWN, KEY_S],
	"steer_left": [KEY_LEFT, KEY_A],
	"steer_right": [KEY_RIGHT, KEY_D],
	# Solo Espacio: Shift pasa a ser "correr" del personaje.
	"drift": [KEY_SPACE],
	"interact": [KEY_E, KEY_F],
	"walk_forward": [KEY_W, KEY_UP],
	"walk_backward": [KEY_S, KEY_DOWN],
	"walk_left": [KEY_A, KEY_LEFT],
	"walk_right": [KEY_D, KEY_RIGHT],
	# Correr (a pie).
	"run": [KEY_SHIFT],
	# Saltar (a pie). Coincide con el freno de mano del coche, pero nunca
	# se leen a la vez: el coche solo conduce, el personaje solo camina.
	"jump": [KEY_SPACE],
}


func _initialize() -> void:
	var config := ConfigFile.new()
	var err := config.load(CONFIG_PATH)
	if err != OK:
		push_error("No se pudo cargar %s (error %d)" % [CONFIG_PATH, err])
		quit(1)
		return

	# Se eliminan las acciones gestionadas aqui para poder regenerarlas.
	for action_name in ACTIONS.keys():
		config.erase_section_key("input", action_name)

	for action_name in ACTIONS.keys():
		var keys: Array = ACTIONS[action_name]
		var events: Array[InputEvent] = []
		for keycode in keys:
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			events.append(event)
		config.set_value("input", action_name, {
			"deadzone": 0.2,
			"events": events,
		})

	err = config.save(CONFIG_PATH)
	if err != OK:
		push_error("No se pudo guardar %s (error %d)" % [CONFIG_PATH, err])
		quit(1)
		return

	print("Input map actualizado con %d acciones." % ACTIONS.size())
	for action_name in ACTIONS.keys():
		print("  ", action_name)
	quit(0)
