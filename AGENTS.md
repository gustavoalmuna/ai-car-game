# AICarGame — instrucciones para agentes

## Qué es

Arcade racer top-down (time-attack) en Godot 4.7. El jugador completa **una vuelta** por
pista en el menor tiempo posible. 10 pistas de dificultad creciente. PC/Windows, teclado.

El diseño completo vive en `docs/GDD.html` (léelo antes de tocar mecánicas).
El GDD tiene una sección "Sugerencias" con 8 decisiones **pendientes** (umbral de
aprobación, desbloqueo, validación de vuelta, arranque del cronómetro, persistencia,
dimensión, vehículos, nombres de pistas). **No las inventes ni las asumas sin
preguntar**: son las decisiones caras de cambiar.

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
scenes/       escenas del juego
scripts/      scripts de juego
tests/        runner y tests headless
docs/GDD.html documento de diseño
addons/       plugins de terceros (csg_blockout, asset_placer, godot_ai, ...)
```
