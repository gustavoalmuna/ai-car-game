# LOG — AICarGame

Registro de decisiones, hallazgos y estado del proyecto. **Este archivo es la
fuente de verdad del contexto**: cualquier chat o agente que trabaje en este
repo debe leerlo antes de tocar nada, para no repetir errores ya pagados.

Proyecto: arcade racer top-down en Godot 4.7. Diseño completo en
`docs/GDD.html`. Stack y convenciones en `AGENTS.md`.

---

## Índice

- [Contexto del proyecto](#contexto-del-proyecto)
- [Decisiones](#decisiones)
- [Trampas técnicas (Godot 4.7)](#trampas-técnicas-godot-47)
- [Arquitectura](#arquitectura)
- [Estado actual](#estado-actual)
- [Preguntas abiertas del GDD](#preguntas-abiertas-del-gdd)

---

## Contexto del proyecto

**Qué es.** Un juego de carreras arcade en vista cenital (top-down). El jugador
completa **una vuelta** por pista en el menor tiempo posible. Time-attack, con
reintento inmediato. 10 pistas de dificultad creciente en el MVP. PC/Windows,
teclado.

**Pilares de diseño** (del GDD): velocidad, precision, reintento rapido, arcade
urbano. El juego es **determinista y medible**: la diferencia entre un tiempo
bueno y uno optimo es la habilidad del jugador, no el azar.

**Stack.**

| | |
|---|---|
| Motor | Godot 4.7.2 stable, Forward+, fisica Jolt |
| Lenguaje | GDScript 2.0, tipado estatico estricto |
| Render | d3d12 |
| Version control | Git + Git LFS (texturas y modelos) |
| Tests | Runner headless propio (`tests/test_runner.gd`) |

**Assets disponibles en el repo.**

| Asset | Estado | Nota |
|---|---|---|
| `models/mini.glb` | Usado | Amarillo (`carpaint.001`). Ruedas separadas. Escala 0.004 → escala 0.1 en escena |
| `models/mini_red/green/violet.glb` | Libres | Variantes de color |
| `models/bus.glb`, `models/van.glb` | Libres | Ruedas **fusionadas** en la malla: no aptos para `VehicleWheel3D` sin separar |
| `textures/asphalt_01..03` | Usado | + normales `_NRM` |
| `textures/brick_01..04`, `brick_broken_01` | Usado | + normales |
| `textures/ground_01..04`, `grass01/02` | Usado | + normales |
| `Shaders/water.gdshader` | Libre | Probado en `testing.tscn` |
| `HDRI/citrus_orchard_road_puresky_4k.exr` | Libre | Cielo de carretera, 67 MB |
| `quality-godot-first-person/` | **No usar en el juego** | Prototipo de camara en primera persona. Se conserva intacto |

**Estado del repo.** `scenes/testing.tscn` es la escena de pruebas original
(shaders, agua, iluminacion). **No es la escena principal** y no se modifica.

---

## Decisiones

Registro de decisiones tomadas, con el motivo. Formato: **que** se decidio,
**por que**, y **que se descarto**.

### D-001 — Flujo de trabajo: hola-ai (XP)

**Decision.** Se adopta el pack `hola-ai` (`/backlog` → `/story` → `/pair`) como
metodo de trabajo, instalado como skills globales en `~/.cline/skills/`.

**Por que.** Ciclo XP con puntos de control explicitos: la IA propone, el
humano decide. Encaja con un proyecto donde el diseño aun se mueve.

**Detalle tecnico importante.** El pack original usa `disable-model-invocation:
true` en el frontmatter. **Cline rechaza campos de frontmatter desconocidos**
(su parser lanza `Unexpected frontmatter field`). Las skills instaladas tienen
ese campo eliminado y la restriccion "solo invocacion manual" expresada en la
descripcion y en el cuerpo del SKILL.md.

**Adaptacion a juegos.** El ciclo `/pair` tiene dos formas:

| Capa | Como se verifica |
|---|---|
| Logica de juego | Test headless con exit code (rojo → codigo minimo → verde) |
| Feel / visual / render | Playtest humano + capturas |

El proxy medible del feel es el **umbral de aprobacion**: si el mejor tiempo
del jugador baja, la mecanica funciona.

### D-002 — Runner de tests propio, sin framework externo

**Decision.** `tests/test_runner.gd` es un runner `SceneTree` propio, sin GUT ni
GdUnit.

**Por que.** Cero dependencias externas, control total del exit code y
funciona en el proyecto tal cual esta.

**Regla critica de Godot.** El exit code de Godot **solo refleja lo que se le
pasa a `quit()`**. Un `push_error()` o un `assert()` fallido **no** lo ponen a 1,
y un `assert()` fallido en debug **cuelga** el proceso antes de llegar a
`quit()`. Por eso las aserciones registran el fallo y **continuan** (`assert_eq`
en `tests/base_case.gd`), y el runner cuenta los fallos y hace
`quit(1 if failed > 0 else 0)`.

**Verificacion obligatoria.** Un runner que siempre sale 0 pasa CI para siempre.
Hay que romper una asercion a proposito y comprobar que el exit code pasa a 1.

**Convenciones de los tests.**

1. `func test_algo() -> bool:` — el `-> bool` es **obligatorio**: un `-> void` con
   `return true` da *"A void function cannot return a value"*.
2. El test **termina en `return true`**. Si no, el runner lo cuenta como fallo
   ("did not finish").
3. Instancia nueva por test: el runner las aisolate.
4. `clear_failures()` para fallos deliberados dentro de un test.
5. Los tests pueden ser **async**: el runner hace `await instance.call(method)`
   siempre (await sobre un valor plano lo devuelve sin cambios).
6. Las **lambdas de GDScript capturan por valor**: asignar dentro de la lambda
   no modifica la variable externa. Para recolectar datos usar una clase
   `_Facts extends RefCounted`, no una lambda.

### D-003 — Fisica del coche: `VehicleBody3D` + `VehicleWheel3D`

**Decision.** El coche usa `VehicleBody3D` con 4 `VehicleWheel3D`, con
**traccion trasera** y freno electronico sobre las ruedas traseras para el drift.

**Por que.** Es lo que propone el GDD ("Sugerencias tecnicas": VehicleBody3D +
VehicleWheel3D, freno de mano mapeado al handbrake nativo). Ademas el modelo
`mini.glb` tiene las 4 ruedas como nodos separados (`teer_left_front`, etc.),
preparadas para eso.

**Alternativa descartada.** Un coche cinematico sobre `CharacterBody3D` (velocidad
y giro propios, sin simulacion de ruedas). Da control total del feel arcade,
pero el GDD pide el vehicle real y el modelo ya viene preparado. Si el feel
resulta demasiado pesado de ajustar, esta es la via de escape.

**Nota de la propia documentacion de Godot.** *"This class has known issues and
isn't designed to provide realistic 3D vehicle physics."* Si el coche se siente
mal, es la fisica de Godot, no el codigo.

### D-004 — Conducir es OPCION B: el jugador desaparece del vehiculo

**Decision.** Al pulsar E para entrar en el coche, **el jugador se baja del
coche y desaparece**: no hay personaje visible conduciendo. El coche es el
jugador. Al pulsar E de nuevo, el jugador **vuelve a instanciarse al lado
izquierdo del vehiculo** (lado del conductor) y recupera el control a pie.

**Por que.** El GDD dice *"El jugador es un auto de carreras"* y las mecanicas
son las del coche (conduccion, drift). Un personaje visible dentro del
habitaculo estorba en vista cenital y complica la colision. Ademas el GDD
describe al jugador como el vehiculo, no como una persona dentro.

**Consecuencia sobre el mesh del personaje.** El mesh del personaje **si** se
necesita para el estado *a pie*. Cuando el jugador se sube al coche, se oculta.
Ver D-005.

**Como se implementa.** El jugador **no se reparenta** al coche. Se queda en la
escena y:

- su `CollisionShape3D` se desactiva (`disabled = true`);
- su `CharacterMesh` se oculta;
- su control se desactiva (`set_control_enabled(false)`), asi que no se mueve
  solo mientras conduces;
- la camara pasa a seguir al coche.

Al bajar del coche, el jugador se coloca en `_driver_side_position()`: el lateral
izquierdo del vehiculo (lado del conductor) calculado con la **base del
vehiculo**, mas un desplazamiento atras. Asi el lateral es correcto aunque el
coche este girado.

Distancia lateral: 2.2 m. Suficiente para que la capsula del jugador (radio
0.35) no solape con el chasis del coche (1.75 de ancho, half = 0.875).

### D-005 — Colisiones del jugador desactivadas dentro del coche

**Decision.** Mientras el jugador esta dentro del vehiculo, su `CollisionShape3D`
se **desactiva** (`disabled = true`).

**Por que.** Verificado empiricamente: con ambos cuerpos en layer 1 / mask 1, el
jugador **empuja al coche** (el coche se hundio 0.75 m en Y durante la prueba).
Ademas el jugador y el chasis se solapan, lo que produce empujones
inesperados al entrar.

**Al salir**, el jugador se coloca **al lado izquierdo del vehiculo** (lado del
conductor), a una distancia suficiente para que sus colisiones no se toquen
con las del coche.

### D-006 — `GameManager` como singleton global (autoload)

**Decision.** `scripts/global/game_manager.gd` es un **autoload** del proyecto.
Guarda el estado global: jugador actual, vehiculo actual, y la posicion de
aparicion al salir del coche.

**Por que.** El pedido: *"un archivo global para el proyecto donde se guarde
toda la posicion del jugador y del vehiculo... y GameManager porque todo lo que
sea global y se deba ejecutar en todas las escenas del proyecto estara ahi"*.

**Como se registra.** El autoload se anade en `project.godot` bajo
`[autoload]`. Es **global a todas las escenas**, que es exactamente lo que se
pidio.

**Contrato.**

- `GameManager.player` — el nodo del jugador activo (o null).
- `GameManager.vehicle` — el vehiculo que tiene al jugador (o null).
- `GameManager.spawn_point` — Marker3D de la pista que marca donde reaparece
  el jugador.
- `GameManager.register_player(node)` / `register_vehicle(node)`.
- `GameManager.enter_vehicle(vehicle)` / `exit_vehicle()`.
- Señales `player_changed`, `vehicle_entered`, `vehicle_exited`.

### D-007 — Escenas generadas por scripts, pero editables

**Decision.** Las escenas se generan con scripts en `tools/` (reproducibles),
pero el resultado son `.tscn` **normales**, editables en el editor.

**Por que.** Editar `.tscn` a mano por codigo es fragil; generarlos garantiza
consistencia y permite reconstruir tras un cambio de diseno.

**Aviso importante.** Regenerar **sobrescribe** lo editado a mano en el editor.
Si se edita una escena a mano, hay que editar tambien su generador, o dejar de
generar esa escena.

### D-008 — La pista de prueba es un circuito rectangular

**Decision.** `scenes/tracks/track_01.tscn` es un circuito rectangular de 80 x 50
m: suelo, asfalto en anillo, 8 muros (4 exteriores + 4 interiores) y un
`Area3D` de meta.

**Por que.** Es la forma mas rapida de validar conduccion + camara + drift con
colisiones correctas. El GDD pide "calles de ciudad" con textura de asfalto y
ladrillo, y aqui se usan `asphalt_01` y `brick_01` con sus normales. Las 10
pistas definitivas vienen despues.

### D-009 — El FPC no se usa ni se modifica

**Decision.** `quality-godot-first-person/addons/fpc/` se conserva intacto. El
controlador del juego es propio (`scripts/player/player_controller.gd`).

**Por que.** El FPC es un prototipo de camara en primera persona, incompatible
con el juego en vista cenital. Ademas el usuario pidio explicitamente que no se
reemplazara: *"agregalo como escena o prefab distinto en la carpeta scenes, asi
no se reemplaza el fpc"*.

**Nota.** El FPC mapea `ui_up`/`ui_down`/`ui_left`/`ui_right`, y las acciones
nuevas (`accelerate`, `brake`, `steer_*`) comparten teclas fisicas con ellas.
En Godot eso esta permitido (varias acciones pueden compartir tecla), pero si
el FPC estuviera en escena el jugador moveria la capsula y el coche a la vez.
Por eso MainGame **no** lo instancia.

### D-010 — El Input Map del GDD se genera por script

**Decision.** `tools/setup_input_map.gd` escribe las acciones en `project.godot`
con `ConfigFile`.

**Por que.** Editar el bloque `[input]` a mano es propenso a errores de formato.
El script es idempotente: borra las acciones que gestiona y las vuelve a
escribir.

**Acciones.**

| Accion | Teclas | Uso |
|---|---|---|
| `accelerate` | Flecha arriba, W | acelerar |
| `brake` | Flecha abajo, S | frenar / marcha atras |
| `steer_left` | Flecha izquierda, A | girar |
| `steer_right` | Flecha derecha, D | girar |
| `drift` | Espacio, Shift | freno electronico |
| `interact` | E, F | entrar / salir del vehiculo |
| `walk_forward/backward/left/right` | WASD, flechas | movimiento a pie |

Las acciones `ui_*` originales **no se tocan**: las usa el FPC y el editor.

### D-011 — Todo cambio queda commiteado como cambio aprobado

**Decision.** Todo cambio que el agente haga dentro de un proyecto queda
**commiteado**, salvo que el usuario diga lo contrario. Esta regla es global
(esta en `~/.cline/rules/hola-ai-workflow.md`) y aplica a todos los proyectos.

**Incluye.** Codigo, escenas, assets, configuracion, documentacion, y tambien
los cambios que genera el propio editor (reserializacion de `.tscn`, recalculo
de `.import`, regeneracion de `.uid`): forman parte del estado real del
proyecto.

**Condiciones.**

1. Antes de commitear, **verificar que el proyecto sigue funcionando** (tests,
   arranque). Un commit que rompe el proyecto no es un cambio aprobado.
2. Mensajes de commit descriptivos, en el idioma del proyecto.
3. Separar por concerns: funcionalidad, refactor y chores van en commits
   distintos.
4. **No hacer `git push`** salvo peticion explicita. Commitear es parte del
   trabajo; publicar en un remoto no.
5. Si el proyecto no es un repo git, inicializarlo y empezar a commitear.

**Excepcion.** Si el cambio es claramente destructivo o irreversible (borrar
datos, migraciones sin copia, push a produccion), preguntar antes aunque la
regla diga que si.

**Nota.** Esta regla **reemplaza** la del pack `hola-ai` original, que decia
"Nunca hagas commits: propones el mensaje y commiteo yo". El pack se usa
adaptado; la regla global manda.

### D-012 — La posicion de salida se calcula al BAJAR del vehiculo

**Decision.** La posicion donde reaparece el jugador se calcula en
`exit_vehicle()`, no en `enter_vehicle()`.

**Por que.** Si se calcula al subir y el coche gira mientras se conduce, el
jugador baja por un lado que ya no es el del conductor. Se verifico con un
test: girando el coche 90 grados antes de bajar, el lateral salia negativo.

### D-013 — CAMBIO DE GENERO: de arcade a cozy delivery

**Decision.** La premisa del juego cambia por completo:

- **Antes**: arcade racer, time-attack. Una vuelta cronometrada por pista,
  10 pistas, umbral de aprobacion, Retry/Next Track.
- **Ahora**: **delivery en auto**, cozy con simulacion ligera e incremental.
  El jugador conduce de forma trepidante por las calles de una ciudad, recogiendo
  pedidos en tiendas y entregandolos a los clientes. Cada pedido pagado se
  convierte en dinero, y el dinero se invierte en un panel de skills.

**Que se mantiene.** La conduccion y sus fisicas: `VehicleBody3D` +
`VehicleWheel3D` (Jolt), acelerar/frenar/reversa/girar, drift con freno
electronico. Es lo unico que no cambia.

**Que cambia.**

| | Arcade (antes) | Delivery (ahora) |
|---|---|---|
| Objetivo | Vuelta cronometrada | Entregar pedidos |
| Mundo | 10 pistas independientes | Una ciudad abierta |
| Fracaso | Si no bajas el umbral, no apruebas | No hay fracaso |
| Recompensa | Mejor tiempo | Dinero por pedido |
| Progresion | Desbloqueo de pistas | Panel de skills |

**Tension a resolver.** La conduccion es "trepidante" pero el genero es "cozy".
Son opuestos en la superficie: un cozy no presiona, y "trepidante" suena a
presion. La resolucion provisional: la velocidad y el feel del coche son
trepidantes, pero no hay cronometro ni deadline que obligue. Pendiente de
confirmar (ver preguntas abiertas del GDD).

**Impacto en el backlog.** El backlog arcade quedo obsoleto: las historias de
vuelta cronometrada, umbral, desbloqueo de pistas y pantalla End ya no aplican.
Hay que regenerarlo con `/backlog` desde el nuevo GDD.

**Impacto en el codigo existente.** Lo que ya esta hecho sigue sirviendo: coche,
jugador, GameManager, camara, pista de prueba (sera la primera calle de la
ciudad). Lo que sobra de la pista de prueba (muros, area de meta) se reutiliza
o se elimina cuando se construya la ciudad.

**Referencia del GDD.** El nuevo diseño vive en `docs/GDD.md`. El diseño
anterior se archivo en `docs/GDD-arcade.html`.

### D-014 — El GDD pasa de HTML a Markdown

**Decision.** El GDD ahora es `docs/GDD.md` (Markdown). El antiguo
`GDD-arcade.html` se conserva archivado.

**Por que.** Markdown es legible por agentes sin procesar, los diffs en git son
utiles (se ve que cambio del diseño), y se puede convertir a HTML cuando se
quiera una version visual. El HTML anterior era pesado de mantener a mano.

---

## Trampas tecnicas (Godot 4.7)

Errores reales Ya encontrados y pagados. No repetirlos.

### T-001 — `VehicleBody3D` NO es un `CharacterBody3D`

`VehicleBody3D` extiende de `RigidBody3D`. **No tiene** `move_and_slide()`,
`is_on_floor()`, `get_slide_collision_count()` ni `get_wheels()`.

- Para localizar las ruedas: recorrer `get_children()` filtrando
  `VehicleWheel3D`.
- El avance se lee de `linear_velocity`, no de `velocity`.
- `RigidBody3D` **no** tiene `move_and_slide()`: la fisica la resuelve el motor.

### T-002 — El steering va en RADIANES

En Godot 3 era un valor de -1 a 1. En Godot 4 `steering` es un **angulo en
radianes** (en el inspector se ve en grados). Lo mismo para
`VehicleWheel3D.steering`.

### T-003 — `engine_brake` no existe en `VehicleBody3D`

Solo existe en `VehicleWheel3D`. El freno de motor se implementa aplicando
`engine_force` negativo a las ruedas motrices.

### T-004 — `fov` ya existe en `Camera3D`

No se puede redeclarar con `@export var fov`. Si se quiere exponerlo con otro
nombre, usar `view_fov` y asignar `fov = view_fov` en `_ready()`.

### T-005 — `add_to_group()` necesita `persistent = true`

`add_to_group(&"rear")` **no sobrevive** al guardado en un `.tscn`: el grupo se
pierde al recargar la escena. Usar `add_to_group(&"rear", true)`.

### T-006 — `load()` devuelve `Resource`, no `Node`

Para tipar: `var packed: PackedScene = load("res://x.tscn")` y luego
`packed.instantiate()`. Asignar un `PackedScene` a una variable declarada como
`Node` es error de compilacion.

### T-007 — Las lambdas de GDScript capturan por valor

```gdscript
var found := false
some_array.map(func(n): found = true)   # found sigue en false
```

Para recolectar datos usar una clase `_Facts extends RefCounted` con campos, y
pasarla por referencia a una funcion recursiva.

### T-008 — Tipado estatico estricto en GDScript 4.7

- `var x := valor` falla si el valor no tiene tipo inferible:
  *"Cannot infer the type of X variable"*. Anotar el tipo o usar `Variant`.
- `var x = valor` (sin `:=`) es `Variant` y no da error, pero es menos claro.
- Una funcion `-> void` **no puede** hacer `return true`.

### T-009 — El exit code de Godot solo refleja `quit()`

Ver D-002. Un `push_error()` no cambia el exit code. Un `assert()` fallido en
debug **cuelga** el proceso. El conteo de fallos lo hace el propio runner.

### T-010 — `await` sobre un valor plano funciona

`await instance.call(method)` devuelve el valor sin cambios si el metodo no es
coroutine, y espera correctamente si lo es. Se puede usar `await` siempre sin
complicarse.

### T-011 — El modelo `mini.glb` viene en escala 0.004 y rotado

El coche mide **39 unidades** de largo en el archivo original. Hay que
escalarlo a **0.1** para que mida 3.9 m (un Mini real). Ademas el modelo
apunta a **+Z**, y en Godot el frente es **-Z**: hay que rotarlo 180 grados.

Sus ruedas (`teer_left_front`, `teer_right_back`...) son nodos hijos con la
malla ya hecha. Se **ocultan** y se sustituyen por `VehicleWheel3D`, que giran
y frenan de verdad.

### T-012 — El FPC no esta en `res://addons/fpc/`

Vive en `res://quality-godot-first-person/addons/fpc/`. El `character.tscn`
lo referencia con ruta relativa al propio archivo, asi que funciona desde
cualquier sitio.

### T-013 — `set_owner_recursive` duplicaba las escenas instanciadas

Al marcar con `owner` el interior de una escena ya instanciada, `PackedScene.pack()`
guarda esos nodos **DOS veces**: una como parte de la instancia y otra como
hijos propios del root. El `.tscn` en disco parecia correcto, pero al
instanciarlo cada hijo aparecia duplicado (el coche tenia 8 ruedas en vez de 4).

**Fix.** En una escena instanciada solo se marca la raiz. El interior ya tiene
sus propios `owner` y Godot lo guarda como referencia:

```gdscript
for child in node.get_children():
    child.owner = owner
    if child.scene_file_path != "":
        continue          # raiz de una escena instanciada: no se baja mas
    set_owner_recursive(child, owner)
```

### T-014 — Recargar el mismo .tscn muchas veces cuelga el runner

Cargar e instanciar `MainGame.tscn` repetidamente (una vez por test) deja el
proceso **colgado** en el `load()`, sin error y sin stack trace. Pasa despues de
varias iteraciones.

**Causa.** Los nodos de Godot 4.7 llevan un `unique_id` global, y la recarga
repetida del mismo recurso accumulated referencias invalidas.

**Fix.** Cachear el `PackedScene` en un `static var` y reusarlo:

```gdscript
static var _cached_main_scene: PackedScene = null

func build_main_scene() -> Node:
    if _cached_main_scene == null:
        _cached_main_scene = load("res://scenes/MainGame.tscn")
    var scene: Node = _cached_main_scene.instantiate()
    Engine.get_main_loop().root.add_child(scene)
    return scene
```

Ademas, los tests usan un unico patron (helper `build_main_scene()` +
`release_scene()` en `tests/base_case.gd`). Mezclar escenas anadidas al arbol y
escenas sueltas lo cuelga igual.

### T-015 — Un autoload guarda referencias a nodos ya liberados

`GameManager` vive toda la partida, asi que puede guardar punteros a nodos que
ya no existen (el jugador de un test anterior, por ejemplo). Comparar `==`
contra una referencia liberada puede colgar el proceso.

**Fix.** Los nodos se desregistran al salir del arbol (`_exit_tree` ->
`unregister_player` / `unregister_vehicle`) y el manager limpia las
referencias invalidas antes de usarlas (`_prune_invalid_references()`).

### T-016 — `physics_frame` se emite ANTES de `_physics_process`

Un `await physics_frame` devuelve el control **antes** de que los nodos
ejecuten su `_physics_process`. Si un test espera un frame y luego comprueba
un valor que el nodo publica en `_physics_process`, el valor aun es el
anterior. Hace falta un frame mas.

Tambien: un cuerpo rigido en movimiento cambia de posicion entre frames. Al
comparar una posicion publicada con la actual, usar tolerancia (unos mm), no
igualdad exacta.

---

## Arquitectura

```
scripts/
  global/game_manager.gd   AUTOLOAD. Estado global: jugador, vehiculo, spawn.
  vehicle/car.gd           fisica y control del coche
  vehicle/top_down_camera.gd  camara cenital con look-ahead
  player/player_controller.gd  movimiento a pie, entrar/salir del vehiculo
```

**GameManager es el unico punto de verdad** sobre quien esta conduciendo. El
resto de sistemas (camara, HUD, HUD de tiempo) consultan ese estado en vez de
buscar nodos por el arbol.

**Flujo de entrar y salir del vehiculo** (opcion B, D-004):

1. El jugador camina (WASD) y se acerca al coche.
2. Pulsa E. `GameManager.enter_vehicle(vehicle)`:
   - se guarda la posicion de salida (lado izquierdo del conductor);
   - se desactiva la colision del jugador;
   - se oculta el mesh del personaje;
   - el control pasa al coche (el jugador deja de procesarse).
3. Pulsa E de nuevo. `GameManager.exit_vehicle()`:
   - el jugador se coloca **al lado izquierdo del coche** (lado conductor), a
     una distancia que evite el solape de colisiones;
   - se reactiva su colision;
   - se vuelve a mostrar el mesh;
   - el control vuelve al jugador.

---

## Estado actual

### Hecho y verificado

- [x] Repo git con Git LFS, `.gitignore` y `.gitattributes` correctos.
- [x] Runner de tests headless con exit code fiable (verificado con un fallo
      deliberado: exit 1) y soporte de tests async.
- [x] `AGENTS.md` con stack, comandos y convenciones.
- [x] `LOG.md` (este archivo) como registro de decisiones.
- [x] Escena principal `scenes/MainGame.tscn` (`run/main_scene` configurado).
- [x] Prefab de coche `scenes/vehicles/car.tscn` (3.9 m, 4 ruedas con grupos).
- [x] Prefab de jugador `scenes/player/player.tscn` con hueco `CharacterMesh`.
- [x] Pista `scenes/tracks/track_01.tscn` con colisiones.
- [x] Controlador del coche: acelerar, frenar, marcha atras, girar, drift.
- [x] Camara cenital con look-ahead.
- [x] Controlador del jugador a pie con WASD.
- [x] Input Map del GDD (10 acciones).
- [x] Test de fisica: nada cae al vacio.
- [x] `GameManager` como autoload global.

### Pendiente

- [ ] Menu principal y vista Tracks (historias #8, #9 del backlog).
- [ ] Pantalla End con Retry / Next Track / Menú (historia #10).
- [ ] Cronometro y mejor tiempo (historias #7, #11).
- [ ] Umbral de aprobacion por pista (historia #12).
- [ ] Las 10 pistas del MVP (historia #14).
- [ ] HUD.
- [ ] Feedback de drift (marcas, humo), audio, countdown de inicio.

### Backlog vigente

Ver `LOG.md` → seccion de backlog. Historias #1-#15 del backlog inicial; #0 es
el Input Map (ya hecho como parte del bootstrap).

---

## Preguntas abiertas del GDD

> **OBSOLETO.** Esta lista correspondia al diseño arcade. El GDD actual
> (`docs/GDD.md`) tiene 9 decisiones nuevas en su seccion "Informacion
> requerida". Se conservan aqui por historial; no usarlas.

El GDD deja 8 decisiones explicitamente "por definir". **No se inventan ni se
asumen: se preguntan.** Ver la seccion "Informacion requerida" de `docs/GDD.html`.

1. **Umbral de aprobacion**: ¿tiempo fijo por pista, o "completar la vuelta"
   ya aprueba?
2. **Desbloqueo de pistas**: ¿secuencial al completar, o todas disponibles desde
   el inicio? Si la siguiente esta bloqueada, ¿que hace "Next Track"?
3. **Validacion de vuelta**: ¿como se valida que la vuelta es legitima (linea de
   meta + checkpoints anti-atajo)?
4. **Cronometro**: ¿arranca automatico o con countdown 3-2-1?
5. **Persistencia**: ¿los mejores tiempos se guardan entre sesiones? ¿En que
   formato?
6. **Dimension**: ¿2D real o 3D con camara cenital? (El proyecto es 3D con
   modelos de vehiculo, lo que sugiere 3D cenital.)
7. **Vehiculos**: ¿un auto fijo o eleccion entre modelos (mini, van, bus) con
   stats distintos?
8. **Nombres de las 10 pistas**: ¿existe un listado o se inventan?

**Las mas restrictivas** son la 1 y la 3 (definen que es "terminar la vuelta"),
y la 6 (dimensiona todo lo demas).

---

## Preguntas abiertas del nuevo GDD (delivery)

Vigentes. Ver `docs/GDD.md` → seccion "Informacion requerida".

1. **Loop de pedidos**: ¿se acepta en la tienda o es automatico? ¿Se puede
   llevar mas de un pedido a la vez?
2. **Punto de entrega**: ¿el cliente es un edificio concreto o un punto en la
   calle? ¿Como se marca?
3. **Formula de pago**: ¿valor base + bono por distancia? ¿Bonus por rapidez?
4. **Lista de skills**: cuantas, que hacen, cuanto cuestan.
5. **Construccion de la ciudad**: a mano, procedural, por barrios.
6. **Escala**: cuantas tiendas y clientes en el MVP.
7. **Persistencia**: ¿el dinero y las skills se guardan entre sesiones?
8. **Tension trepidante vs. cozy**: ¿hay limite de tiempo por pedido?
9. **Perks de ciudad**: que significa un perk de ciudad en la practica.


