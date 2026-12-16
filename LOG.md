# LOG — AICarGame

Registro de decisiones, hallazgos y estado del proyecto. **Este archivo es la
fuente de verdad del contexto**: cualquier chat o agente que trabaje en este
repo debe leerlo antes de tocar nada, para no repetir errores ya pagados.

Proyecto: juego de delivery en auto, cozy con simulacion ligera e incremental.
Diseno completo en `docs/GDD.md`. Stack y convenciones en `AGENTS.md`.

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

### D-015 — Loop de pedidos: panel, vendedor y paquete como variable

**Decision.** El ciclo de pedidos tiene seis pasos concretos:

1. El jugador abre el **panel de pedidos** y ve los disponibles (tienda, cliente,
   valor).
2. **Selecciona un paquete**, que queda marcado como el activo.
3. Va a la tienda y **habla con el vendedor**, que le entrega el paquete
   seleccionado.
4. El paquete **se guarda en el auto**: el objeto fisico se destruye y el pedido
   queda como una **variable** del coche (estado `RECOGIDO`).
5. Conduce al cliente. El cliente es un **edificio**, y afuera aparece un
   **punto demarcado** donde dejar el paquete.
6. Al dejarlo, la variable vuelve a su estado normal, el punto demarcado
   **desaparece tras unos 10 segundos**, el pedido queda marcado `ENTREGADO` y
   el monto se suma al panel de dinero.

**Por que importa.** El paquete como variable (y no como objeto fisico) evita
todo el problema de fisica del paquete en el coche, y hace trivial el estado
`RECOGIDO`/`ENTREGADO`.

### D-016 — El pago escala por distancia

**Decision.** Los pedidos cercanos al punto de recogida pagan entre **$2 y $4**;
los lejanos, entre **$30 y $60**. El valor escala con la distancia: cuanto mas
lejos esta la entrega, mas caro es el pedido.

**Implementacion provisional.** Interpolacion lineal entre los dos rangos. La
curva exacta (lineal, escalonada por zonas, o con multiplicadores por barrio)
esta tuneable.

### D-017 — Combustible: el auto necesita bencina

**Decision.** El auto consume **bencina** para funcionar. Sin combustible no
arranca. En la ciudad hay **2 bencineras** donde repostar, y el combustible se
paga con el dinero de los pedidos.

**Por que importa.** Es la primera mecanica de simulacion ligera real del juego:
encadena el dinero (pagar bencina) con el bucle de pedidos (sin bencina no hay
pedidos), y justifica la skill *Tanque de Reserva*.

**Nueva mecanica.** No existia en el diseño anterior. Se anade al MVP.

### D-018 — Skills: cinco ramas como base

**Decision.** El panel de skills tiene **cinco ramas**:

- **A. Vehiculo** (velocidad y capacidad): Motor Tuneado, Maletero Expandido,
  Tanque de Reserva, Suspension Todoterreno, Turbo/Nitro.
- **B. Logistica y Rutas** (eficiencia y dinero): GPS Inteligente, Algoritmo de
  Rutas Optimas, Tarifa Dinamica, Seguro de Carga, Zonas VIP.
- **C. Repartidor** (carisma y habilidades activas): Sonrisa Encantadora,
  Entrega Expres, Cliente Frecuente, Reflejos de Piloto, Marketing Boca a Boca.
- **D. Automatizacion** (fase idle/flota): Piloto Automatico, Contratar
  Repartidores, Despachador IA, Taller Mecanico Propio. **Fase avanzada.**
- **E. Prestigio / Renacimiento** ("Franquicia"): Monopolio Local, Drones de
  Entrega, Contratos Corporativos, Teletransporte de Paquetes. **End-game.**

**Nota.** La lista es la **base**: hay que afinarla (costes, niveles, efectos
numericos) durante el desarrollo.

**Alcance.** El MVP solo cubre "al menos una skill funcional". Las ramas D y E
son fase avanzada y end-game.

### D-019 — Ciudad a mano, con blockouts tipificados

**Decision.** La ciudad se construye **a mano** inicialmente. Mas adelante se
evalua si hace falta generarla procedural o por barrios.

Para construir se usan **blockouts** que tipifican cada elemento del mundo:
edificio (cliente, con punto de entrega afuera), casa, tienda (punto de
recogida con vendedor), arbol, bencinera.

Con esos blockouts se monta la ciudad completa y luego se sustituyen por assets
finales sin cambiar la logica.

**Escala inicial.** 5 tiendas y 2 bencineras. Los edificios de clientes, por
definir.

### D-020 — Persistencia del dinero

**Decision.** El dinero se guarda como variable persistente: se necesita para
comprar skills, bencina y las mejoras que se definan.

Pendiente: formato de guardado (`user://` con JSON) y si se persiste algo mas
(skills compradas, combustible actual, lealtad de clientes).

**Nota.** El GDD se declara explicitamente **flexible y susceptible a cambios**.

### D-021 — Los perks de ciudad salen del diseño

**Decision.** Los "perks de ciudad" (que estaban marcados como "a evaluar") se
**eliminan por ahora**. Quedan fuera del diseño y fuera del MVP.

**Por que.** Sin definicion concreta, y el resto de decisiones ya cubre la
progresion: ramas A-E de skills, combustible y ciudad.

### D-022 — Controles definitivos del vehiculo y del personaje

**Decision.** El usuario fija los controles:

**Vehiculo**: W acelera, S frena y marcha atras, A/D giran, Espacio es el freno
de mano. Las flechas quedan como alternativa (no estorban).

**Personaje (a pie)**: W avanza, S retrocede, **A/D GIRAN el personaje** (no se
desplazan de lado), Shift presionado corre, Espacio salta.

**Cambio clave en el personaje.** Antes A/D desplazaban de lado (strafe) y el
movimiento era relativo al mundo. Ahora el movimiento es **relativo al propio
personaje**: W avanza hacia donde mira, A/D giran. Es el control estandar de
tercera persona.

### D-023 — El freno motor anulaba el acelerador (bug del coche que no avanza)

**Hallazgo.** El coche no se movia. Causa: el freno motor estaba implementado
con `wheel.engine_force = -1.5` en las ruedas motrices. En Godot, si una rueda
lleva su **propio** `engine_force`, el `engine_force` del cuerpo **se ignora**.
Y como el freno motor nunca reponia ese valor a cero, al acelerar el cuerpo
ponia 45 pero las ruedas seguian con -1.5: el coche no avanzaba.

**Fix.** El `engine_force` se aplica **solo por el cuerpo** y las ruedas quedan
a cero siempre (se fuerzan a 0 en `_ready()`). El freno motor se implementa
como `brake` por rueda (frenado ligero al soltar el acelerador).

**Leccion.** En `VehicleBody3D`/`VehicleWheel3D`, no mezclar el valor del cuerpo
con el valor por rueda para la misma propiedad.

### D-024 — El coche solo lee los controles cuando alguien lo conduce

**Hallazgo.** El coche leia `accelerate`/`brake`/`steering` **siempre**, aun
cuando el jugador iba a pie. Con los controles nuevos (W/A/S/D compartidos
entre coche y personaje) eso haria que el coche se moviese solo.

**Fix.** El coche comprueba `GameManager.is_driving()` y que el vehiculo sea el
suyo. Si nadie conduce, queda aparcado (motor a cero, freno de motor ligero).

**Ventaja.** Resuelve de paso el conflicto de Espacio (freno de mano del coche
y salto del personaje) y de Shift (correr): nunca se leen a la vez.

### D-025 — El eje de avance del personaje estaba invertido

**Hallazgo.** Con W el personaje avanzaba en **+Z**, o sea hacia atras: el eje
`walk_forward` alimentaba +Z en vez de -Z.

**Fix.** El avance ahora es sobre el eje frontal del personaje
(`-global_transform.basis.z`), no sobre el mundo.

### D-026 — Calibracion de fuerzas del coche (en Newtons)

**Hallazgo.** El `engine_force` se comporta como **Newtons**: 45 sobre 1000 kg
apenas mueve el coche (0.06 m en 1 s). La doc de Godot sugiere "25-50" para
masa 1000, pero esa escala no se corresponde con el comportamiento real.

**Calibracion empirica** (con el barrido de pruebas):

| Propiedad | Valor | Efecto |
|---|---|---|
| `engine_power` | 4000 | ~4 m/s²: llega a ~57 km/h en 1.5 s |
| `max_speed` | 25 m/s (90 km/h) | limitador (faltaba en el codigo) |
| `max_reverse_speed` | 8 m/s | |
| `brake_force` | 5000 | ~8 m/s² (freno fuerte pero no violento) |
| `reverse_force` | 2000 | ~2 m/s de marcha atras |
| `handbrake_force` | 4000 | el drift funciona: giro de 57° derrapando |
| `engine_brake_amount` | 800 | el coche se detiene al soltar el acelerador |

**Tambien se calibro el personaje**: caminar 4 m/s, correr 8 m/s, giro 3 rad/s,
salto 7 m/s (0.88 m de altura con gravedad 30).

**Nota de depuracion.** Godot bufferiza `print()` al redirigir la salida a un
fichero: si el proceso se mata, los ultimos prints se pierden. Los "cuelgues"
del suite eran eso mas un timeout corto; el suite completo tarda ~8 s.

**SUPERADO por D-027 y D-029**: esta calibracion se hizo con el coche
conduciendo "de espaldas" (el signo de la velocidad estaba invertido) y con
valores de `brake` medidos contra muros de la pista. Los numeros de esta tabla
no son validos; ver D-029.

### D-027 — El frente del coche es +Z (el coche conducia de espaldas)

**Sintoma.** El usuario reporto que al soltar el acelerador el coche "frenaba
en seco como si chocara con algo solido" y que la marcha atras iba muy lenta,
"como si el freno de mano estuviera apretado".

**Causa raiz.** Verificado empiricamente con Jolt: un `engine_force` positivo
empuja el `VehicleBody3D` hacia su **+Z local** (no hacia -Z, a diferencia de
otros nodos de Godot). Pero la malla `mini.glb` estaba girada 180°
(`model.rotation.y = PI`) para apuntar el morro a -Z, y `car.gd` media la
velocidad contra `-basis.z`. Resultado: el coche avanzaba con el morro hacia
atras y `forward_speed` salia **negativo** cuando se avanzaba. Con eso:

- Al pisar S con el coche en marcha, `forward_speed <= 0.5` se cumplia y el
  motor aplicaba **marcha atras mientras se avanzaba** → freno seco.
- El limitador de velocidad maxima nunca actuaba.
- El giro con A/D quedaba coherente con el morro (el conductor miraba -Z),
  por eso "giraba bien" a pesar de ir al reves.

**Arreglo.**
- `build_car.gd`: sin rotacion en el modelo (el morro apunta a +Z) y ruedas
  intercambiadas: direccion en +Z, traccion en -Z (signos de X y Z invertidos).
- `car.gd`: `forward_speed = linear_velocity.dot(+basis.z)` y el giro
  invertido (`steer_left - steer_right`): con el frente en +Z, girar a la
  derecha del conductor exige steering negativo.
- `game_manager.gd`: la salida del coche usa `-basis.z` como "hacia atras"
  (a la altura de la puerta) y `+basis.x` como izquierda del conductor.
- Test nuevo: `test_car_advances_toward_its_nose` y
  `test_car_turns_right_with_d`.

### D-028 — Freno de mano (Espacio) y drift (Shift) son acciones distintas

**Pedido del usuario:** Espacio es "el frenado" y Shift "hace drifts como en
Blur". Antes las dos cosas eran la misma accion (`drift` en Espacio) y solo
actuaba por encima de 5 m/s.

- `handbrake` (Espacio): frena fuerte las traseras a **cualquier velocidad**,
  incluso parado. `handbrake_force = 75` (~8.6 m/s², escala de D-029).
- `drift` (Shift): derrapa conservando velocidad, estilo arcade. Perdida de
  agarre trasero (`drift_rear_grip = 1.2`) + freno suave
  (`drift_brake_force = 8`, solo cuenta si se suelta el acelerador: con el
  acelerador pisado el motor manda). Verificado: giro de ~47° en 0.75 s
  manteniendo la velocidad.
- Comparten tecla con el personaje (run = Shift, jump = Espacio) sin conflicto:
  nunca se leen a la vez.
- La velocidad de retroceso queda en la mitad de la maxima hacia delante
  (`max_reverse_speed = 12.5`) y empuja con la misma fuerza del motor
  (`reverse_force = 4000`), con limitador propio
  (`reverse_limiter_brake = 6`) para que la inercia de las ruedas no se pase
  del tope.

**OJO:** `MainGame.tscn` tenia overrides del inspector sobre la instancia del
coche (`max_reverse_speed = 15.0`, `brake_force = 500.0`,
`handbrake_force = 500.0`) afines al modelo roto anterior; se quitaron para
que manden los defaults calibrados de `car.gd`.

### D-029 — El brake de las ruedas NO es una fuerza: es un tope de impulso

**Hallazgo.** En el modelo de vehiculo de Jolt, `VehicleWheel3D.brake` actua
como **tope de impulso por paso de fisica** (N·s), no como fuerza en Newtons.
El `engine_force` SI es una fuerza. Medido empiricamente (barrido con el coche
en pista libre, 60 fps, masa 1000):

| Uso | Valor | Efecto medido |
|---|---|---|
| Freno normal (4 ruedas) | 33 | ~8 m/s² |
| Freno motor (soltar W) | 3 | ~1.4 m/s² total (las ruedas ya frenan ~0.65 solas) |
| Freno de mano (2 traseras) | 75 | ~8.6 m/s² |
| Limitador marcha atras | 6 | ~1.6 m/s² de correccion al tope |

Regla practica: deceleracion ≈ 0.24 × `brake` con 4 ruedas, ≈ 0.11 × `brake`
con 2. Con 120 el coche se paraba casi instantaneo (el "frenazo en seco" que
reporto el usuario); con 0 rueda natural a ~0.65 m/s².

**Ademas:** con el motor activo (`engine_force != 0`) el freno de rueda se
ignora: el motor manda. Por eso el drift con el acelerador pisado no frena, y
por eso las mediciones de freno deben hacerse con el acelerador suelto.


### D-030 — El steering de las ruedas responde al reves de lo asumido en D-027

**Sintoma.** El usuario reporto que tras D-027 el coche tenia "la izquierda y
la derecha cambiadas".

**Diagnostico.** La correccion de D-027 invirtio el signo del steering
apoyandose en una medicion contaminada (ver T-017): el test esperaba solo
1 frame tras el teletransporte y el transitorio de aterrizaje dio `dyaw`
negativo con D. La medicion limpia (20 frames de asentamiento, velocidad hacia
delante impresa en cada muestra, repetida en dos orientaciones) da un
resultado invariante: con `steer_left - steer_right`, D produce
`dyaw = +0.584 rad` en 1 s con el coche avanzando, es decir, giro hacia la
IZQUIERDA del conductor. Capturas de la propia camara cenital del juego lo
confirmaron visualmente (el morro curvaba hacia abajo en pantalla con el
coche apuntando a la izquierda de pantalla).

**Fix.** `steering_input = steer_right - steer_left` (D da steering positivo).
Con el frente del coche en +Z, un steering positivo gira hacia la derecha del
conductor.

**Verificacion.** Yaw decreciente con D (−1.57 → −2.26), captura cenital con
el morro curvando hacia −Z (la derecha del conductor mirando a −X), test
nuevo por producto vectorial (`forward.cross(UP)`), suite 30/30.

**Leccion.** En dudas de orientacion, sacar capturas renderizadas de la camara
real del juego y mirarlas: las derivadas de signo con las bases de Godot
(frente en ±Z, orden de filas/columnas en .tscn) se equivocan una y otra vez.

### D-031 — El freno de mano para DE GOLPE (y manda sobre el motor)

**Pedido.** "Cuando se presione espacio, debe frenar como de golpe": el
usuario percibia unos ~4 s de frenada.

**Causas.**
1. El freno de mano bajaba el agarre de las traseras a 1.2: derrapaba, y
   derrapando el frenado se estiraba.
2. Con el acelerador pisado, el `engine_force` activo hacia que Jolt ignorara
   el freno de rueda (D-029): Espacio no frenaba NADA mientras se aceleraba.

**Arreglo.**
- Espacio frena las CUATRO ruedas con `handbrake_force`, sin tocar el agarre
  (el derrape es exclusivo del drift con Shift) y con precedencia sobre
  cualquier otro freno.
- Los frenos ganan al motor: con el freno de mano, o frenando en marcha (S con
  velocidad), `engine_force` se corta. Asi W + Espacio para de golpe.
- Calibracion con la escala de D-029 (4 ruedas): 100 ≈ 22 m/s^2. Medido:
  desde ~9.3 m/s para en 0.42 s; desde 18.6 m/s en ~1.07 s; recto
  (dyaw < 0.03 rad).

**Feel.** El knob para ajustar la sensacion es `handbrake_force` en el
inspector: 70 ≈ frenada firme (0.55 s), 100 ≈ de golpe (0.42 s).

### D-032 — El drift dobla mas rapido y derrapa estable (referencia: AE86)

**Pedido.** "Al apretar shift no me deja doblar bien; la idea es que al
apretarlo doble mas rapido y derrape" (referencia del usuario: un AE86
derrapando en un video, morro hacia la curva, angulo visible, velocidad
conservada).

**Causas del "no dobla".**
1. El agarre trasero del drift era casi nulo (1.2 de 10.5): el coche patina
   de costado sin rotar hacia la curva.
2. Nada empujaba la rotacion: con las traseras sin agarre, las ruedas solas
   no generan el par de guiñada.

**Arreglo (drift arcade, tres piezas).**
- `drift_steer_boost` (1.4): el angulo de direccion se amplifica durante el
  drift.
- Ayuda de guiñada: la velocidad angular tiende a `-steering_input *
  drift_yaw_speed` (2.2 rad/s) con `drift_yaw_accel` (8 rad/s^2). Es lo que
  mete el morro a la curva de inmediato; el contra-volante reduce o invierte
  el objetivo, asi el jugador controla el angulo con el steering.
- Tope fisico `drift_yaw_lat_accel` (25 m/s^2): v * w acotado. Sin el tope, a
  ~17.6 m/s el morro rotaba mas rapido de lo que la trayectoria podia curvar:
  slip de 81 grados y el coche casi parado (trompo medido). Con el tope, a
  esa velocidad el drift mantiene el 97% de la velocidad y gira 77 grados/s.
- Agarre durante el drift: traseras 2.5, delanteras 6.0 (de 10.5). Medido:
  bajar el delantero a 4.5 no cambia el angulo de derrape (los neumaticos de
  Jolt siguen el morro con mucha fuerza), asi que 6.0 se queda.

**Medido.** A ~11 m/s: 1.66 rad de giro en 1 s (100 grados/s, el doble del
drift anterior), slip maximo ~15 grados, el coche acelera dentro del drift,
11 m recorridos en arco. Sin steering, Shift solo no gira el coche
(dyaw 0.007). Estable a alta velocidad.

**Feel pendiente del jugador.** El angulo de derrape visible queda en ~15
grados (moderado). Si al probarlo se quiere mas angulo tipo video, los knobs
son `drift_yaw_speed` (rotacion), `drift_front_grip` / `drift_rear_grip`
(deslizamiento) y `drift_yaw_lat_accel` (estabilidad a alta velocidad).

### D-033 — Referencia de drift del usuario analizada frame a frame

**Fuente.** `D:\videos\drift_86car.mp4` (32 s, 1080p), clip fan-made estilo
Initial D (AE86 blanco, bajada nocturna). Analizado extrayendo 64 frames
(cada 0.5 s) con ffmpeg y midiendo angulos por PCA sobre los pixeles (eje del
coche vs. linea central de la calzada).

**Hallazgo clave.** El clip es CINEMATICO, no hay derrape clasico completo
(slip > 15 grados + humo). Lo que parece humo de neumaticos en la toma cenital
(t 11-12.6 s) es el charco de luz de los faros sobre asfalto mojado. La mejor
toma "de drift" (t 24.3-25.6 s) muestra el AE86 cruzando la calzada en
diagonal: ~40-60 grados de guiñada real, sin humo ni marcas. A 9.5-10.6 s hay
un primer plano de la mano tirando del freno de mano: la entrada.

**Traduccion a game feel top-down (lo que se lee como drift).**
- En vista cenital el slip real (morro vs. velocidad) es casi imperceptible;
  lo que el jugador lee es la GEOMETRIA de la trayectoria: el coche cruza el
  eje de la calzada y la linea de carrera describe un arco cerrado.
- La senal primaria es el SPRITE girado respecto a su vector velocidad; el
  humo y las marcas son CONFIRMACION, no la senal. Humo sin rotacion se lee
  como "niebla". Orden correcto: primero rotacion del sprite, luego humo
  (> 18 grados de slip), luego marcas.
- Secuencia de feel: entrada 0.25 s -> mantenimiento 1-2 s -> salida 0.4 s con
  el slip decayendo de forma lineal (una salida brusca se siente como glitch).

**Objetivos numericos propuestos por la referencia:**

| Parametro | Objetivo | Nuestro drift (D-032) |
|---|---|---|
| Slip del derrape "de firma" | 35-40 grados (15-20 en deriva de paso) | ~15 grados max |
| Rotacion de entrada | 120-180 grados/s | ~100-126 grados/s |
| Duracion del derrape | 1.5-3 s (lo controla el jugador) | libre |
| Contravolante | visible desde el primer frame | si (el objetivo de guiñada sigue al steering) |
| Humo/marcas | aparecen con slip > 18 grados | NO existen aun (pendiente VFX) |

**Pendiente de feel del jugador.** Probar el drift actual y decidir: (a) si
se quiere el slip "de firma" 35-40 grados, la via medida es un realce visual
del angulo (girar la malla unos grados extra durante el drift, cosmetico) o
bajar mas el agarre delantero (medido: 4.5 ≈ 6.0, sin efecto); (b) la salida
lineal del slip (~0.4 s) en vez del realineado instantaneo; (c) historia de
VFX de humo/marcas de derrape para el backlog.

### D-034 — La tecla R endereza el coche volcado

**Pedido.** El usuario aprobo la propuesta pendiente: "y lo de la tecla R si,
hazlo".

**Implementacion.**
- Accion nueva `reset_car` (tecla R) en el Input Map, generada por
  `tools/setup_input_map.gd`.
- En `car.gd`, `_reset_upright()`: construye una base vertical cuyo eje Z
  (el frente del coche, D-027) apunta a la PROYECCION HORIZONTAL del morro
  actual: el vuelco desaparece y el rumbo se conserva. Velocidad lineal,
  angular y steering a cero: el coche cae sobre sus ruedas y la suspension
  lo asienta.
- Solo actua CONDUCIENDO (`_is_driven()`): sin conductor, R no mueve el
  coche.
- Caso borde: coche exactamente vertical (techo o patas al cielo) sin
  proyeccion horizontal utilizable -> rumbo de reserva hacia +Z.

**Tests.** `test_r_key_uprights_a_flipped_car` (volcado a proposito: R lo
endereza, conserva el rumbo, lo deja apoyado y estable) y
`test_r_key_does_nothing_when_nobody_is_driving`. Suite 33/33.

### D-035 — Combustible: reserva lenta, ~6 pedidos por deposito, $2,50/L

**Decision.** Resuelta con el usuario (2026-12-15); pregunta 1 de "Informacion requerida" del GDD:

- **Precio:** $2,50 por litro. Un deposito lleno (~12 L) cuesta ~$30.
- **Autonomia:** el deposito rinde ~6 entregas cortas/medias entre repostajes. El consumo en L/m se fija al construir la ciudad y se calibra en playtest (D-029: los numeros de la documentacion no se fian).
- **Sin bencina (modo reserva):** a 0 L el coche no se detiene: la velocidad maxima baja (p. ej. 40%) y el HUD avisa. Cero fracaso, coherente con el tono cozy; la skill *Tanque de Reserva* mejora este modo mas adelante.
- **Repostaje por litros:** se paga solo lo que se echa (puedes poner $5 si vas corto). Asi el precio de $2,50/L no bloquea al jugador que empieza ganando $2-$4 por pedido cercano.

**Riesgo anotado.** Con pedidos cercanos de $2-$4, un deposito lleno ($30) equivale a 8-15 pedidos: el jugador nuevo repostara de a poco (repostaje por litros); propuesta: el deposito inicial arranca al 75% para no bloquear la primera sesion.
### D-036 — Interacción con el vendedor: a pie

**Decision.** Resuelta con el usuario (2026-12-15); pregunta 3 de "Informacion requerida" del GDD:

- **A pie:** el jugador baja del coche, camina hasta el vendedor y pulsa E. El vendedor entrega el paquete del pedido activo y este queda guardado en el auto como variable (estado RECOGIDO); no hay objeto fisico que acarrear.
- **Por que:** el personaje a pie ya existe y funciona; recoger desde el coche lo dejaria casi sin uso. Ademas justifica la skill *Entrega Expres* (bajar del vehiculo, interactuar y volver mas rapido).
- **Costo asumido:** friccion por recogida (parar, bajar, caminar, volver, subir). Mitigacion: el punto del vendedor queda junto a donde se aparca frente a la tienda y la entrega al pulsar E es instantanea. Si el playtest se siente lento, el trigger se muda al coche sin tocar el estado RECOGIDO.
- **Pendiente asociado:** la entrega en el cliente (pregunta 7 del GDD: marca visual del punto) decidira si tambien es a pie o desde el coche.
### D-037 — Curva de pago: lineal continua, linea recta, banda +-20%

**Decision.** Resuelta con el usuario (2026-12-15); pregunta 6 de "Informacion requerida" del GDD. Sustituye la interpolacion provisional de D-016:

- **Forma:** lineal continua. El pago base interpola entre el extremo cercano y el lejano segun la distancia, con clamp en ambos extremos (bajo el umbral cercano paga el minimo; sobre el lejano, el maximo).
- **Distancia:** euclidiana tienda-cliente (linea recta). El GDD decia "en ruta"; la recta se adopta para el MVP (sin pathfinding) y los umbrales en metros se fijan al construir la ciudad, calibrados en playtest (D-029).
- **Variacion:** banda de +-20% por pedido sobre el pago base. El panel muestra el monto final exacto al seleccionar el paquete; la banda es variedad entre ofertas, nunca sorpresa injusta.
- **Anclas (del GDD, tuneables):** cercano = $2-$4, lejano = $30-$60. Umbrales de distancia y pagos por extremo quedan como knobs del inspector hasta tener ciudad jugable.
### D-038 — Historia #1: el dinero vive en GameManager y se ve en el HUD

**Decision.** Implementada con /pair (2026-12-16), alcance aprobado en /story:

- `GameManager.money: int = 0` + `add_money(amount)` con clamp `maxi(0, ...)` + senal `money_changed(new_amount)`. Nada resta todavia: el clamp deja la puerta lista para combustible/skills sin romper el HUD.
- HUD minimo: `scripts/ui/hud.gd` (CanvasLayer) escucha la senal y pinta "$N" en `MoneyLabel` (28 px, contorno oscuro). El nodo se crea en `tools/build_main_game.gd` y MainGame se regenero.
- Tests: `tests/test_money.gd` (4 tests: arranque en 0 y acumulacion, emision de la senal con el nuevo total, clamp en 0, HUD refleja el monto). Cada test reinicia el saldo porque el autoload se comparte (T-015). Suite completa: 37/37.

**Trampa pagada al regenerar.** La MainGame.tscn commiteada tenia ediciones de editor no reflejadas en el generador: el coche rotado -90 grados en z=19.356 y overrides de instancia (`max_reverse_speed=15`, `brake_force=500`, `handbrake_force=500`). Regenerar tal cual movia el coche ~0.8 m al asentarse y rompia `test_car_ignores_the_controls_when_nobody_is_driving`. Fix segun la regla del proyecto: la colocacion se restauro **en el generador** (posicion + yaw -90) y con los defaults de `car.gd` (33/100/12.5, calibracion D-031/D-032) toda la suite pasa. Los overrides 500/500/15 **no** se restauraron: contradicen la calibracion medida y los tests de freno/drift pasan con los defaults; si eran tuning deliberado reciente, hay que moverlos al generador a proposito.

**Fuera de alcance (historias siguientes).** Persistencia entre sesiones (#7), calculo del pago por distancia (#5) y gasto en combustible/skills (#6/#8). El HUD solo muestra dinero; pedido activo y combustible llegan con sus historias.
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

### T-017 — Teletransportar un cuerpo rigido y medir al frame siguiente da transitorios

Al colocar un `VehicleBody3D` con `global_position`/`global_rotation` y leer su
respuesta a la entrada 1 frame despues, el coche todavia esta cayendo y
asentando la suspension: las ruedas aun no tienen contacto estable y la medida
del giro dio el SIGNO CONTRARIO (asi se "confirmo" por error el giro invertido
de D-027). Esperar ~20 frames de fisica tras el teletransporte antes de pulsar
entrada.

Para aserciones de direccion de giro, no comparar el signo del yaw: usar el
producto vectorial `right = forward.cross(UP)` y comprobar que el cambio de
heading tiene componente positiva sobre `right`. Es inmune a la orientacion
inicial y a confusiones de signo.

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
- [x] GDD reestructurado a delivery cozy (`docs/GDD.md`).

### Vigente tras el cambio de diseño

Lo hecho arriba **sigue sirviendo** para el nuevo diseño delivery: el coche, el
jugador, el GameManager y la camara no cambian. La pista de prueba sera la
primera calle de la ciudad.

### Pendiente (segun el nuevo GDD, MVP de 16 requisitos)

- [ ] Ciudad con blockouts tipificados (edificio, casa, tienda, arbol,
      bencinera).
- [ ] 5 tiendas con vendedor.
- [ ] 2 bencineras.
- [ ] Panel de pedidos y seleccion de paquete.
- [ ] Recogida: hablar con el vendedor, paquete como variable del coche.
- [ ] Punto de entrega demarcado afuera del edificio del cliente.
- [ ] Cobro y estado `ENTREGADO`, con desaparicion del punto a los ~10 s.
- [ ] Economia por distancia ($2-$4 cerca, $30-$60 lejos).
- [ ] Combustible y bencineras.
- [ ] Panel de skills (al menos una funcional).
- [ ] HUD: dinero, pedido activo y combustible.
- [ ] Persistencia del dinero.

### Backlog

Regenerado para el diseño delivery: **9 historias verticales**.

1. Ver el dinero ganado *(stack del bucle)*.
2. Completar el primer delivery *(walking skeleton: tienda, paquete, cliente,
   cobro)*.
3. Ciudad con blockouts (calles, edificios, casas, tiendas, arboles).
4. Panel de pedidos con varias entregas.
5. Pago que escala con la distancia.
6. Combustible y 2 bencineras.
7. Persistencia del dinero.
8. Panel de skills.
9. 5 tiendas repartidas por la ciudad.

Lo que ya funciona (coche, jugador, GameManager, camara) no esta en el backlog:
partio de ahí. Las historias se van tomando en orden con `/story` → `/pair`.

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

1. **Numeros de combustible**: capacidad del deposito, consumo por distancia,
   precio por litro, reserva de emergencia.
2. **Costes y niveles de las skills**: la lista A-E es base; falta coste,
   niveles y efecto numerico de cada una.
3. **Interaccion con el vendedor**: ¿el jugador baja del coche para hablar, o
   interactua desde dentro? Afecta a la skill *Entrega Expres*.
4. **Escala de clientes**: cuantos edificios de clientes en el MVP y como se
   reparten.
5. **Generacion de pedidos**: cada cuanto aparecen, cuantos disponibles a la
   vez. La skill *Marketing Boca a Boca* depende de esto.
6. **Curva de pago**: la interpolacion lineal entre $2-$4 y $30-$60 es
   provisional.
7. **Marca visual del punto de entrega**: como se senala afuera del edificio,
   y si hay minimapa.
8. **Que se persiste**: ademas del dinero, ¿skills, combustible, lealtad de
   clientes?


