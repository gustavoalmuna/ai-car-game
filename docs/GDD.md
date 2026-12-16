# GDD — AICarGame (Delivery)

> Documento de diseño del juego. Sustituye a `GDD-arcade.html`, que se conserva
> como referencia del diseño anterior (arcade time-attack).
>
> La premisa cambió: el juego pasa de arcade de vueltas a **delivery cozy con
> simulación ligera e incremental**. La conducción y sus físicas se mantienen.

---

## Premisa

Un juego de delivery en auto. El jugador conduce de forma trepidante por las
calles de una ciudad, recogiendo pedidos en tiendas y entregándolos a los
clientes. Cada pedido completado se paga en dinero, en función de su **valor por
distancia**.

Ese dinero se invierte en tres cosas: el **panel de skills** (habilidades del
vehículo, del repartidor y de logística), el **combustible** que consume el
coche, y más adelante la flota y la ciudad.

No hay fracaso: se conduce para disfrutar, no para competir. La conducción es
**trepidante**; el resto del juego es **cozy**: no hay cronómetro ni deadline
que cumplir. La única tensión es la que genera el propio ritmo del jugador.

> Nota: este documento es **flexible y susceptible a cambios**. Todo lo marcado
> "por definir" o "tuneable" se revisa durante la implementación.

---

## Datos clave

| Campo | Valor |
|---|---|
| Género | Cozy delivery · simulación ligera · incremental |
| Vista | Top-down cenital, FOV amplio |
| Sesión | Pedidos sueltos (minutos por pedido), sin sesión fija |
| Economía | Dinero por pedido, escala con la distancia |
| Combustible | El auto consume bencina; 2 bencineras en la ciudad |
| Motor | Godot 4.7 (Forward Plus, Jolt Physics) |
| Plataforma | PC (Windows), teclado |
| Tono | Cálido, sin presión, conducción trepidante |

---

## Pilares

1. **Conducción satisfactoria.** Física de coche real (Jolt), trepidante, con
   drift para curvas cerradas. Es lo que más se toca y por eso lo que más
   importa: no cambia respecto al diseño anterior.
2. **Cozy, no competitivo.** Sin fracaso. Si tardas más, cobras menos, pero
   nunca pierdes. El bucle es placentero, no exigente.
3. **Progresión incremental.** Cada pedido paga según valor por distancia, y el
   dinero se invierte en habilidades que cambian cómo se juega.
4. **Ciudad con propósito.** Tiendas y clientes repartidos por la ciudad hacen
   que conocer el mapa valga la pena.

---

## Game Loop

```
Panel → Tienda → Paquete → Conducción → Cliente → Cobro → Skills/Bencina → ...
```

1. **Abrir el panel de pedidos.** Aparecen los pedidos disponibles, cada uno con
   su tienda de origen, su cliente y su valor.
2. **Seleccionar un paquete.** El pedido elegido queda marcado como el activo.
3. **Ir a la tienda y hablar con el vendedor.** El vendedor entrega el paquete
   seleccionado.
4. **Guardar el paquete en el auto.** El objeto físico desaparece: el pedido
   queda guardado como una **variable** (estado `RECOGIDO`).
5. **Conducir** hasta el punto de entrega del cliente: un edificio con un
   **punto demarcado afuera**.
6. **Dejar el paquete** en el punto demarcado.
7. **Cobrar.** El pedido pasa a estado `ENTREGADO`, el monto se suma al panel de
   dinero, y tras unos 10 segundos el punto demarcado desaparece.
8. **Invertir** el dinero en skills, o **repostar** en una bencinera.
9. Repetir.

El jugador elige libremente cuándo parar. Cada pedido es una sesión corta.

---

## Estilo y experiencia

| Aspecto | Definición |
|---|---|
| Estilo visual | Top-down, inspirado en el GTA clásico (arcade racer) |
| Experiencia | Cozy, placentera; sin presión ni fracaso |
| Tono | Cálido y directo: la diversión está en conducir y en progresar |

La experiencia en una frase: *"Recoger el paquete, cruzar la ciudad derrapando
en las curvas, y ver el dinero caer en la cuenta al entregarlo."*

Qué prioriza el diseño:

- **Legibilidad**: la ciudad y el coche se leen claramente desde la vista
  cenital.
- **Respuesta inmediata**: el control se siente preciso y directo en todo
  momento.
- **Sin fricción**: recoger, entregar y cobrar es rápido y sin menús.
- **Progreso visible**: cada pedido deja algo (dinero, y con él mejora).

---

## Jugador

| Pregunta | Respuesta |
|---|---|
| ¿Quién es el jugador? | **Un repartidor con su auto** |
| ¿Cuál es su objetivo? | Hacer pedidos y ganar dinero |
| ¿Cómo se controla? | Teclado (ver controles) |

El jugador puede **subir y bajar del vehículo** (tecla `E`). A pie se mueve con
WASD; al subir, conduce. El mesh del personaje es opcional: si no se asigna, el
jugador es un cuerpo de prueba.

### Controles

| Tecla | Acción | Detalle |
|---|---|---|
| ↑ | Acelerar | Gana velocidad progresivamente |
| ↓ | Frenar / Reversa | Frena en movimiento; invierte la marcha detenido |
| ← → | Girar | Dirección del vehículo (también funciona durante el drift) |
| Espacio | Drift | Freno electrónico: bloquea las ruedas y hace derrapar |
| E | Subir / bajar del coche | Entra o sale del vehículo |
| WASD | Caminar (a pie) | Movimiento del personaje |

---

## Mecánicas

### Conducción (sin cambios)

La conducción es **idéntica** a la del diseño anterior. Es lo que ya funciona y
no se toca:

- El jugador acelera y gana velocidad **progresivamente** (no instantánea).
- Puede dirigir mientras conduce (giro con flechas izquierda/derecha).
- Colisión con los lados de la calle: detiene o ralentiza el auto → penaliza el
  recorrido y obliga a conducir con precisión.
- **Drift**: al presionar Espacio mientras conduce, se activa el freno
  electrónico: bloquea las ruedas y las hace derrapar. Girar mientras se
  derrapa permite tomar curvas más cerradas conservando impulso.

Física: `VehicleBody3D` + `VehicleWheel3D` (Jolt), tracción trasera y freno
electrónico sobre las ruedas traseras.

### Pedidos

Un pedido tiene cuatro datos:

| Dato | Descripción |
|---|---|
| Tienda de origen | Donde se recoge el pedido |
| Cliente | Donde se entrega |
| Valor base | Lo que paga por completarse |
| Distancia | Distancia en ruta entre la tienda y el cliente |

**Ciclo completo:**

1. **Panel de pedidos.** El jugador abre el panel y ve los pedidos disponibles.
2. **Selección.** Marca el paquete que va a llevar.
3. **Recogida en la tienda.** Habla con el vendedor, que le entrega el paquete
   seleccionado.
4. **Carga en el auto.** El objeto físico **se destruye**: el pedido queda
   guardado como una **variable** del coche (estado `RECOGIDO`).
5. **Entrega en el cliente.** El cliente es un **edificio**; afuera aparece un
   **punto demarcado** donde el jugador deja el paquete.
6. **Cierre del pedido.** La variable vuelve a su estado normal, el punto
   demarcado desaparece tras unos **10 segundos**, el pedido queda marcado como
   `ENTREGADO` y el monto se asigna al panel de dinero.

Pendiente de definir: cómo se generan los pedidos (frecuencia, cuántos a la
vez) y si se puede llevar más de uno por viaje.

### Economía

El pago **escala con la distancia**: cuanto más lejos está la entrega del punto
de recogida, más caro es el pedido.

| Rango | Pago |
|---|---|
| Pedidos cercanos al punto de recogida | **$2 – $4** |
| Pedidos lejanos | **$30 – $60** |

Provisionalmente se implementa como **interpolación lineal** entre esos dos
rangos. La curva exacta (lineal, escalonada por zonas, o con multiplicadores por
barrio) está **tuneable**: ver *Información requerida*.

El dinero es la moneda única del juego, y sirve para skills, bencina y las
mejoras que se definan.

### Combustible

El auto consume **bencina** para funcionar. Sin combustible no arranca.

- En la ciudad hay **2 bencineras** donde repostar.
- El combustible se paga con el dinero ganado en los pedidos.
- Si el depósito se vacía, el coche se detiene hasta repostar (con la reserva,
  ver skill *Tanque de Reserva*).

Los números (capacidad del depósito, consumo por distancia, precio por litro) están
**tuneables**: ver *Información requerida*.

### Skills

Un **panel de skills** donde se activan funcionalidades. Es la pieza que da el
sabor *incremental* al juego. La lista siguiente es la **base**: hay que
afinarla (costes, niveles, efectos) durante el desarrollo.

**A. Rama del Vehículo (Velocidad y Capacidad)**

Enfocada en hacer cada viaje más rápido y rentable.

| Skill | Efecto |
|---|---|
| Motor Tuneado | Aumenta la velocidad máxima y la aceleración del vehículo |
| Maletero Expandido / Mochila Térmica | Aumenta la cantidad de pedidos que puedes llevar en un solo viaje (entregas en cadena) |
| Tanque de Reserva / Batería de Litio | Reduce el tiempo de inactividad por recarga de combustible o batería, o disminuye su costo de mantenimiento |
| Suspensión Todoterreno | Elimina penalizaciones de velocidad en calles rotas, barro, lluvia o tráfico pesado |
| Turbo / Nitro | Habilidad activa con cooldown que duplica la velocidad durante unos segundos |

**B. Rama de Logística y Rutas (Eficiencia y Dinero)**

Enfocada en optimizar el mapa y multiplicar las ganancias.

| Skill | Efecto |
|---|---|
| GPS Inteligente | Calcula atajos automáticamente, reduciendo la distancia recorrida por pedido |
| Algoritmo de Rutas Óptimas | Agrupa pedidos que van hacia el mismo barrio para entregarlos todos de una sola pasada |
| Tarifa Dinámica | Aumenta el pago base durante horas punta o mal clima |
| Seguro de Carga | Evita perder dinero o recibir penalizaciones si el paquete sufre daños en el camino |
| Zonas VIP | Desbloquea barrios exclusivos donde las propinas son mucho más altas |

**C. Rama del Repartidor (Carisma y Habilidades Activas)**

Enfocada en el jugador y en recompensas extra por interacción.

| Skill | Efecto |
|---|---|
| Sonrisa Encantadora | Aumenta la probabilidad y el porcentaje de recibir propinas al entregar a tiempo |
| Entrega Exprés (Parkour) | Reduce el tiempo que tarda el personaje en bajar del vehículo, tocar el timbre y volver a subir |
| Cliente Frecuente | Cada entrega a una misma casa sube su "nivel de lealtad", multiplicando el valor de futuros pedidos ahí |
| Reflejos de Piloto | Permite esquivar obstáculos o multas de tránsito automáticamente |
| Marketing Boca a Boca | Aumenta la velocidad a la que aparecen nuevos pedidos disponibles en el mapa |

**D. Rama de Automatización (Fase Idle / Flota)**

Vital para que el juego pase de ser activo a pasivo. **Fase avanzada.**

| Skill | Efecto |
|---|---|
| Piloto Automático | El vehículo sigue haciendo entregas básicas sin control del jugador |
| Contratar Repartidores (Flota) | Compra vehículos secundarios (bicicletas, motos, autos, drones) que generan dinero por segundo |
| Despachador IA | Asigna automáticamente los pedidos más rentables a tu flota |
| Taller Mecánico Propio | Repara y mantiene toda la flota automáticamente sin costo |

**E. Rama de Prestigio / Renacimiento ("Franquicia")**

Habilidades permanentes que se desbloquean al reiniciar el progreso para
escalar a números gigantes. **End-game.**

| Skill | Efecto |
|---|---|
| Monopolio Local | Multiplica todas las ganancias globales por cada ciudad dominada |
| Drones de Entrega | Desbloquea una flota aérea que ignora por completo el tráfico y las calles |
| Contratos Corporativos | Permite transportar mercancía de alto valor con multiplicadores masivos |
| Teletransporte de Paquetes | Elimina el tiempo de viaje para un porcentaje de los pedidos |

---

## Mundo de juego

Una **ciudad abierta**, no pistas independientes. Es el cambio estructural más
grande respecto al diseño anterior: en vez de 10 pistas cerradas, hay **un mapa
único** con calles, tiendas y clientes.

- Las **calles** forman la red de conducción.
- Las **tiendas** son los puntos de recogida, repartidas por la ciudad.
- Los **clientes** son los puntos de entrega, en edificios.
- La ciudad es un solo mapa, no niveles separados.

### Construcción

Inicialmente la ciudad se construye **a mano**. Más adelante se evalúa si hace
falta generarla procedural o por barrios.

Para construir se usan **blockouts** que tipifican cada elemento del mundo:

| Blockout | Qué representa |
|---|---|
| Edificio | Donde viven los clientes (con punto de entrega demarcado afuera) |
| Casa | Vivienda individual |
| Tienda | Punto de recogida de pedidos, con vendedor |
| Árbol | Vegetación y decoración |
| Bencinera | Punto de repostaje |

Con esos blockouts se puede montar la ciudad completa y sustituirlos luego por
assets finales sin cambiar la lógica.

### Escala inicial

| Elemento | Cantidad |
|---|---|
| Tiendas | **5** |
| Bencineras | **2** |
| Edificios de clientes | Por definir |

---

## Progresión

Dos ejes: el dinero que entra por pedidos y las skills que se compran con él.

- **Corto plazo**: comprar skills (ramas A y C, ver arriba).
- **Medio plazo**: rama B (logística), que optimiza el mapa y multiplica
  ganancias.
- **Largo plazo**: ramas D (flota/automatización) y E (prestigio), que convierten
  el juego de activo a pasivo.

Pendiente de definir: si hay objetivos intermedios visibles (coches mejores,
desbloqueo de barrios, niveles de reputación) además del panel de skills.

---

## Persistencia

El **dinero** se guarda como variable persistente: se necesita para comprar
skills, bencina y las mejoras que se definan más adelante.

Pendiente de definir: formato de guardado (`user://` con JSON), qué más se
persiste (skills compradas, nivel de lealtad de clientes, combustible actual).

---

## Cámara

Sin cambios respecto al diseño anterior:

| Propiedad | Definición |
|---|---|
| Perspectiva | Top-down (cenital) con FOV amplio |
| Seguimiento | Sigue al vehículo del jugador mientras conduce |
| Desvío (look-ahead) | La cámara se desvía según el movimiento del auto, para ver más hacia delante |

Requisitos: posición de cámara = posición del auto + offset suavizado en la
dirección de la velocidad; el desplazamiento es sutil; FOV amplio.

---

## UI

Minimalista y funcional. En pantalla, lo mínimo para jugar:

| Elemento | Comportamiento |
|---|---|
| Dinero | Lo que lleva ganado el jugador; sube al entregar un pedido |
| Pedido activo | Tienda de origen, cliente y valor del pedido en curso |
| Combustible | Nivel de bencina del auto |
| Panel de pedidos | Abre la lista de pedidos disponibles para seleccionar uno |
| Panel de skills | Abre el panel para gastar el dinero |

El layout exacto de cada panel está **por definir**.

---

## MVP

Alcance mínimo para considerar el juego funcional.

| # | Requisito | Criterio de aceptación |
|---|---|---|
| 1 | Conducción | El auto acelera progresivamente, frena/reversa y gira con las flechas |
| 2 | Drift | Espacio activa el freno electrónico; girar durante el drift toma curvas cerradas conservando impulso |
| 3 | Ciudad con blockouts | Calles, edificios, casas, tiendas y árboles tipificados con blockouts, con colisiones correctas |
| 4 | Subir / bajar del coche | Con E el jugador entra y sale del vehículo, y baja por el lado del conductor |
| 5 | 5 tiendas | 5 tiendas repartidas por la ciudad, cada una con vendedor |
| 6 | 2 bencineras | 2 bencineras donde repostar |
| 7 | Panel de pedidos | Se abren los pedidos disponibles (tienda, cliente, valor) y se selecciona uno |
| 8 | Recogida | Hablar con el vendedor entrega el paquete, que queda guardado en el auto |
| 9 | Punto de entrega | El cliente es un edificio con punto demarcado afuera |
| 10 | Entrega | Al dejar el paquete en el punto, el pedido pasa a `ENTREGADO` y el punto desaparece tras ~10 s |
| 11 | Cobro | Al entregar, el monto se suma al panel de dinero |
| 12 | Economía por distancia | El valor escala con la distancia ($2–$4 cerca, $30–$60 lejos) |
| 13 | Combustible | El auto consume bencina; se reposta en las bencineras |
| 14 | Panel de skills | Se puede comprar al menos una skill funcional |
| 15 | HUD | Dinero, pedido activo y combustible visibles |
| 16 | Persistencia | El dinero se guarda entre sesiones |

---

## Fuera del MVP

- **Perks de ciudad**: eliminados del diseño por ahora.
- **Ramas D y E de skills** (flota/automatización y prestigio): son fase avanzada
  y end-game; el MVP solo cubre al menos una skill funcional.
- Audio, day/night cycle, coches alternativos, decoración de la ciudad, misiones
  secundarias.

---

## Información requerida

Decisiones que hay que tomar antes o durante la implementación. **No se
inventan: se preguntan.** Ordenadas por impacto.

1. **Números de combustible.** Capacidad del depósito, consumo por distancia,
   precio por litro, y si existe reserva de emergencia. Define cuántos pedidos
   caben entre repostajes.
2. **Costes y niveles de las skills.** La lista es la base, pero falta cuánto
   cuesta cada una, cuántos niveles tiene y su efecto numérico.
3. **Interacción con el vendedor.** ¿El jugador baja del coche para hablar, o
   interactúa desde dentro? Afecta a la skill *Entrega Exprés*.
4. **Escala de clientes.** ¿Cuántos edificios de clientes en el MVP, y cómo se
   reparten?
5. **Generación de pedidos.** ¿Cada cuánto aparecen? ¿Cuántos disponibles a la
   vez? La skill *Marketing Boca a Boca* depende de esto.
6. **Curva de pago.** La interpolación lineal entre $2–$4 y $30–$60 es
   provisional. ¿Lineal, escalonada por zonas, o con multiplicadores por barrio?
7. **Marca visual del punto de entrega.** Cómo se señala el punto demarcado
   afuera del edificio (marcador en el suelo, luz, flecha) y si hay minimapa.
8. **Qué se persiste.** Además del dinero: ¿skills compradas, combustible actual,
   nivel de lealtad de clientes?

---

## Decisiones tomadas

> Registro breve de las decisiones de "Informacion requerida" ya resueltas con el usuario. El listado numerado de arriba se conserva como historial de cada pregunta.

- **Combustible (2026-12-15):** $2,50/L (deposito lleno ~$30, ~12 L); autonomia de ~6 pedidos entre repostajes; a 0 L el coche no se para: modo reserva con velocidad maxima reducida y aviso en el HUD; repostaje pagado por litro repostado. Detalle y riesgo economico en LOG.md (D-035).
- **Interaccion con el vendedor (2026-12-15):** a pie. El jugador baja del coche, camina al vendedor y pulsa E; el paquete queda en el auto como variable (RECOGIDO), sin objeto fisico. Ver LOG.md (D-036).
- **Curva de pago (2026-12-15):** lineal continua sobre distancia en linea recta tienda-cliente, con banda de +-20% por pedido (el panel muestra el monto final exacto). Anclas tuneables: $2-$4 cerca, $30-$60 lejos; los umbrales en metros se fijan al construir la ciudad. Ver LOG.md (D-037).