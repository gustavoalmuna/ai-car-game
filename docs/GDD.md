# GDD — AICarGame (Delivery)

> Documento de diseño del juego. Sustituye a `GDD-arcade.html`, que se conserva
> como referencia del diseño anterior (arcade time-attack).
>
> La premisa cambió: el juego pasa de arcade de vueltas a **delivery cozy con
> simulación ligera e incremental**. La conducción y sus físicas se mantienen.

---

## Premisa

Un juego de delivery en auto. El jugador conduce de forma trepidante por las
calles de una ciudad, desde el **punto de pedidos** hasta el **punto de
entrega**. En la ciudad hay varios puntos que son **tiendas**, donde se recogen
los pedidos.

Cada pedido completado se paga en dinero, en función de su **valor por
distancia**. Ese dinero se invierte en un **panel de skills** que activa
funcionalidades del vehículo, del personaje y perks en la ciudad.

No hay fracaso: se conduce para disfrutar, no para competir. La sensación es la
de un juego **cozy con simulación ligera**, donde la conducción trepidante es el
"caminar" del juego.

---

## Datos clave

| Campo | Valor |
|---|---|
| Género | Cozy delivery · simulación ligera · incremental |
| Vista | Top-down cenital, FOV amplio |
| Sesión | Pedidos sueltos (minutos por pedido), sin sesión fija |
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
Tienda → Conducción → Cliente → Cobro → Skills → Tienda → ...
```

1. **Recoger el pedido** en una tienda de la ciudad.
2. **Conducir** hasta el punto de entrega del cliente.
3. **Entregar** el pedido y **cobrar** según valor por distancia.
4. **Invertir** el dinero en el panel de skills.
5. Repetir.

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

**Recoger**: al llegar a la tienda, el jugador recoge el pedido.
**Entregar**: al llegar al cliente, se cobra el pedido.

Los valores concretos (cuántas tiendas, cómo se generan los pedidos, si se
puede llevar más de uno a la vez) están **por definir**: ver *Información
requerida*.

### Economía

Cada pedido completado gana dinero según **valor por distancia**: a mayor
distancia recorrida hasta el cliente, mayor pago.

El dinero es la moneda única del juego, y sirve para comprar skills.

La fórmula concreta (valor base, bonos por distancia, penalización por tiempo,
propinas) está **por definir**: ver *Información requerida*.

### Skills

Un **panel de skills** donde se activan funcionalidades, repartidas en tres
ramas:

| Rama | Qué mejora (ejemplos orientativos) |
|---|---|
| **Vehículo** | Velocidad máxima, aceleración, agarre, capacidad de carga |
| **Personaje** | Rapidez de recogida/entrega, propinas |
| **Ciudad** | Perks del entorno (a evaluar) |

La lista concreta de skills, su coste y su efecto están **por definir**: ver
*Información requerida*. Es la pieza que da el sabor *incremental* al juego.

---

## Mundo de juego

Una **ciudad abierta**, no pistas independientes. Es el cambio estructural más
grande respecto al diseño anterior: en vez de 10 pistas cerradas, hay **un mapa
único** con calles, tiendas y clientes.

- Las **calles** forman la red de conducción.
- Las **tiendas** son los puntos de recogida, repartidas por la ciudad.
- Los **clientes** son los puntos de entrega.
- La ciudad es un solo mapa, no niveles separados.

Cómo se construye la ciudad (a mano, procedural, por barrios) está **por
definir**: ver *Información requerida*.

---

## Progresión

Dos ejes: el dinero que entra por pedidos y las skills que se compran con él.

Pendiente de definir: si hay objetivos a largo plazo (coches mejores,
desbloqueo de barrios, niveles de reputación) o si la progresión es solo el
panel de skills. Ver *Información requerida*.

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
| Dinero | Lo que lleva ganado el jugador en esta sesión/partida |
| Pedido activo | Tienda de origen, cliente y valor del pedido en curso |
| Panel de skills | Abre el panel para gastar el dinero |

El layout exacto y si el panel de skills es una vista aparte o un overlay está
**por definir**.

---

## MVP

Alcance mínimo para considerar el juego funcional. **Provisional**: depende de
las decisiones pendientes en *Información requerida*.

| # | Requisito | Criterio de aceptación |
|---|---|---|
| 1 | Conducción | El auto acelera progresivamente, frena/reversa y gira con las flechas |
| 2 | Drift | Espacio activa el freno electrónico; girar durante el drift toma curvas cerradas conservando impulso |
| 3 | Ciudad con calles | Un mapa único con calles transitables y colisiones correctas |
| 4 | Subir / bajar del coche | Con E el jugador entra y sale del vehículo, y baja por el lado del conductor |
| 5 | Tiendas | Varios puntos de recogida repartidos por la ciudad, visibles |
| 6 | Clientes | Varios puntos de entrega repartidos por la ciudad, visibles |
| 7 | Pedidos | Se recoge un pedido en una tienda y se entrega a un cliente |
| 8 | Economía | Al entregar, se cobra dinero según valor por distancia |
| 9 | Panel de skills | Se puede gastar el dinero en al menos una skill funcional |
| 10 | HUD | Dinero y pedido activo visibles en pantalla |

---

## Fuera del MVP

Audio, day/night cycle, coches alternativos, decoración de la ciudad, misiones
secundarias, guardado entre sesiones: queda para después del MVP.

---

## Información requerida

Decisiones que hay que tomar antes o durante la implementación. **No se
inventan: se preguntan.** Están ordenadas por impacto en el diseño.

1. **Loop de pedidos.** ¿Cómo se consigue el pedido? ¿Se acepta en la tienda
   (interacción) o es automático al pasar? ¿Se puede llevar más de un pedido a
   la vez?
2. **Punto de entrega.** ¿El cliente es una casa/edificio concreto, o un punto
   en la calle? ¿Cómo se marca en el mundo y en el minimapa?
3. **Fórmula de pago.** ¿Valor base + bono por distancia? ¿Bonus por
   rapidez? ¿Penalización por daños? Define el ritmo de la economía entera.
4. **Lista de skills.** Cuántas, qué hacen, cuánto cuestan. Es la pieza que da
   el sabor *incremental*: sin lista, no se puede implementar el panel.
5. **Construcción de la ciudad.** ¿A mano, procedural, por barrios? ¿Cómo se
   generan las calles, tiendas y clientes?
6. **Escala.** ¿Cuántas tiendas y cuántos clientes en el MVP?
7. **Persistencia.** ¿El dinero y las skills se guardan entre sesiones?
8. **Tensión trepidante vs. cozy.** La conducción es trepidante pero el juego
   es cozy. ¿Hay límite de tiempo por pedido (soft deadline), o ninguno?
9. **Perks de ciudad.** El usuario los marca como "a evaluar". ¿Qué significa
   un perk de ciudad en la práctica?
