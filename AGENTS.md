# AICarGame — instrucciones para agentes

## Qué es

**Juego de delivery en auto**, cozy con simulación ligera e incremental. El
jugador conduce de forma trepidante por las calles de una ciudad, recogiendo
pedidos en tiendas y entregándolos a los clientes. Cada pedido pagado se
convierte en dinero para el panel de skills. PC/Windows, teclado.

**El diseño cambió de género**: antes era un arcade time-attack de vueltas
(10 pistas, umbral de aprobación). Ahora es delivery en una ciudad abierta. La
conducción y sus físicas **no cambiaron**; el resto del bucle sí.

El diseño completo vive en `docs/GDD.md` (léelo antes de tocar mecánicas). El
diseño anterior está archivado en `docs/GDD-arcade.html`.

El GDD tiene una sección **"Información requerida"** con 9 decisiones
**pendientes** (loop de pedidos, punto de entrega, fórmula de pago, lista de
skills, construcción de la ciudad, escala, persistencia, tensión trepidante
vs. cozy, perks de ciudad). **No las inventes ni las asumas sin preguntar**:
son las decisiones caras de cambiar.

## Game feel primero (regla permanente)

**Cómo percibe el jugador el juego es lo más importante, porque será quien lo
juegue.** Está por encima de la corrección técnica: si el código es correcto
pero se siente mal, está mal. Regla global en
`~/.cline/rules/game-feel-first.md`; resumen:

- El reporte del usuario sobre sensación ("se siente mal") es verdad de primer
  orden: se investiga aunque los tests pasen. Los tests verifican lógica, no
  sensación.
- Verificar desde la experiencia: capturas de la cámara real del juego,
  playtest. Nunca dar por bueno algo solo porque las cuentas cuadran.
- Los números se calibran empíricamente contra cómo se percibe (ver LOG.md,
  D-029: la escala de `brake` de la documentación era incorrecta).
- El feel se ajusta jugando: proponer valores, que el usuario pruebe y opine.

Caso vivido: el coche "avanzaba bien" según el código y el jugador lo percibía
al revés — su reporte destapó dos bugs reales (D-027 y D-030).

## Contexto del juego

**El bucle** (detalle en `docs/GDD.md` → Game Loop):

```
Panel → Tienda → Paquete → Conducción → Cliente → Cobro → Skills/Bencina → ...
```

1. Abrir el **panel de pedidos** y seleccionar un paquete.
2. Ir a la **tienda** y hablar con el vendedor: entrega el paquete, que se
   guarda en el auto como variable (estado `RECOGIDO`).
3. Conducir al **edificio del cliente**: afuera hay un punto demarcado.
4. Dejar el paquete: el pedido pasa a `ENTREGADO`, se cobra, y el punto
   desaparece a los ~10 s.
5. Invertir el dinero en **skills** o **repostar bencina**.

**Decisiones caras** (cambiarlas después cuesta trabajo — no las inventes,
pregúntame; ver `docs/GDD.md` → Información requerida):

| Decisión | Por qué importa |
|---|---|
| Curva de pago | Define toda la economía ($2–$4 cerca, $30–$60 lejos) |
| Números de combustible | Cuántos pedidos caben entre repostajes |
| Costes y niveles de skills | Define la progresión |
| Interacción con el vendedor | A pie o desde el coche: cambia el flujo de recogida |
| Escala de clientes | Define cómo se construye la ciudad |

**Backlog.** Regenerado para el diseño delivery: 9 historias verticales, desde
el dinero (stack del bucle) hasta las 5 tiendas, pasando por el walking
skeleton (primer pedido completo), los blockouts de la ciudad, el panel de
pedidos, el pago por distancia, el combustible, la persistencia y el panel de
skills. Lo que ya funciona (coche, jugador, GameManager, cámara) no está en el
backlog: partió de ahí.

## Stack

- Godot **4.7.2** (Forward Plus), física **Jolt**
- GDScript 2.0, tipado estático estricto (`var x := ...`, `-> bool`)
- Windows / teclado
- Godot 4.7.2 binary: `F:\DiscoDuroExterno\GameDev2\Proyectos Godot 4\Godot47\Godot_v4.7.2-stable_win64.exe`

## Cómo se ejecuta

```powershell
$godot = "F:\DiscoDuroExterno\GameDev2\Proyectos Godot 4\Godot47\Godot_v4.7.2-stable_win64.exe"
$project = "F:\DiscoDuroExterno\GameDev2\Proyectos Godot 4\3D\ai-car-game"

# Tests (exit code fiable: 0 = todo pasa, 1 = hay fallos)
& $godot --headless --path $project --script res://tests/test_runner.gd

# Solo un archivo de test
& $godot --headless --path $project --script res://tests/test_runner.gd -- smoke

# Smoke del juego: 120 frames y revisar el log
& $godot --headless --path $project --quit-after 120 res://scenes/testing.tscn
```

## Tests

`tests/` contiene un runner propio (sin dependencias externas):

- `tests/test_runner.gd` — runner `SceneTree`. Descubre `tests/test_*.gd`, ejecuta cada
  método `test_*` y hace `quit(1 if failed > 0 else 0)`.
- `tests/base_case.gd` — clase base con las aserciones (`assert_eq`, `assert_gt`,
  `assert_in_range`...). Registran el fallo y **continúan**, para reportar todos los
  problemas de una vez.

**Convenciones obligatorias:**

1. Un test es un método `func test_algo() -> bool:` que **termina en `return true`**.
   Si no devuelve `true`, el runner lo cuenta como fallo (por eso el `-> bool`).
2. Cada test usa una instancia nueva: el runner las aísla, así que noises entre tests.
3. Para un fallo deliberado dentro de un test, llama a `clear_failures()` al final.
4. Los tests prueban **lógica**, no escenas completas. Las escenas needing physics
   real van en la categoría "playtest" (ver abajo).

## Flujo de trabajo: hola-ai (XP)

Este proyecto usa el flujo `/backlog` → `/story` → `/pair` (pack `hola-ai`):

- **`/backlog`** —stories verticales, una línea, sin criterios.
- **`/story`** — criterios Given/When/Then + mini plan (≤5 bullets), espera aprobación.
- **`/pair`** — un test → rojo → código mínimo → verde, y se detiene. **Nunca commitea.**

En **juegos**, el ciclo de `/pair` tiene dos formas según la capa:

| Capa | Cómo se verifica | Ejemplo |
|---|---|---|
| Lógica de juego | Test headless, exit code | drift conserva impulso, colisión penaliza, umbral de aprobación |
| Feel / visual / render | Playtest humano + capturas | que la curva se sienta bien, que el HUD se lea |

Para el caso visual, el proxy medible es el **umbral de aprobación**: si el mejor tiempo
del jugador baja, la mecánica funciona.

## Git

Repo con **Git LFS** (texturas .png/.exr y modelos). `.godot/` está ignorado.

- `/pair` **no commitea**: propone el mensaje y commitea el usuario.
- Separa funcionalidad y refactor en commits distintos.

## Estructura

```
scenes/
  MainGame.tscn          escena principal (run/main_scene)
  testing.tscn           escena de pruebas original (shaders, agua, luz). NO se usa como main.
  world_environment.tscn cielo + SSAO + niebla, reutilizado por MainGame
  player/player.tscn     prefab del jugador (CharacterBody3D + controlador top-down)
  vehicles/car.tscn      prefab del coche (VehicleBody3D + 4 VehicleWheel3D + modelo mini)
  tracks/track_01.tscn   pista de prueba (circuito rectangular con colisiones)
scripts/
  vehicle/car.gd          fisica y control del coche
  vehicle/top_down_camera.gd  camara cenital con look-ahead
  player/player_controller.gd  movimiento a pie, entrar/salir del vehiculo
tools/                   generadores de escenas (ver abajo)
addons/                  plugins de terceros (csg_blockout, asset_placer, godot_ai, ...)
```

## Escena principal

`res://scenes/MainGame.tscn` es la `run/main_scene` del proyecto. Assembla:
entorno + sol + pista + coche + jugador + camara top-down.

**Todo es visible y editable en el editor.** Las escenas son `.tscn` normales.

Los generadores en `tools/` reconstruyen esas escenas de forma reproducible:

```powershell
$godot = "F:\DiscoDuroExterno\GameDev2\Proyectos Godot 4\Godot47\Godot_v4.7.2-stable_win64.exe"
$project = "F:\DiscoDuroExterno\GameDev2\Proyectos Godot 4\3D\ai-car-game"

& $godot --headless --path $project --script res://tools/build_car.gd
& $godot --headless --path $project --script res://tools/build_player.gd
& $godot --headless --path $project --script res://tools/build_track.gd
& $godot --headless --path $project --script res://tools/build_main_game.gd
& $godot --headless --path $project --script res://tools/setup_input_map.gd
& $godot --headless --path $project --script res://tools/set_main_scene.gd
```

Ojo: al regenerar se **sobrescribe** lo que se haya editado a mano en el
editor. Si editas una escena, edita el generador correspondiente.

## Controles

| Accion | Tecla | Contexto |
|---|---|---|
| `accelerate` | Flecha arriba / W | coche |
| `brake` | Flecha abajo / S | coche (frena o marcha atras) |
| `steer_left` / `steer_right` | Flechas izq/der / A-D | coche |
| `handbrake` | Espacio | coche: freno de mano, para de golpe a cualquier velocidad |
| `drift` | Shift | coche: dobla mas rapido y derrapa conservando velocidad (D-032) |
| `reset_car` | R | coche: endereza el coche si queda volcado (D-034) |
| `interact` | E / F | entrar o salir del vehiculo |
| `walk_*` | WASD / flechas | jugador a pie |
| `run` | Shift | jugador a pie (correr) |
| `jump` | Espacio | jugador a pie (saltar) |

El FPC original (`quality-godot-first-person/`) **no se usa** en MainGame y no
se modifica. El controlador del juego es propio (`scripts/player/`).

## Modelo del coche

`models/mini.glb` viene en escala 0.004 (el coche mide 39 unidades). La escena
lo escala a **0.1** para que mida 3.9 m. **No se rota**: verificado
empíricamente (D-027) que un `engine_force` positivo empuja el coche hacia su
**+Z local**, y el morro del modelo apunta a +Z. Las ruedas de dirección van
en +Z y las de tracción en −Z; D da steering positivo (D-030).

Sus cuatro ruedas (`teer_left_front`, etc.) se **ocultan** y se sustituyen por
`VehicleWheel3D`, que giran y frenan de verdad. Las traseras llevan el grupo
`rear` (persistent) para que el script del coche las localice.

Fisica: `VehicleBody3D` es un `RigidBody3D`. **No tiene** `move_and_slide()`,
`is_on_floor()` ni `get_wheels()`. El steering va en **radianes**.
