# Peak Panic: guía de los dos actos (T147 / A156)

Acto 1 = frame 11 del `.mfa` (2611 eventos). Acto 2 = frame 12 (2750 eventos). `#n` es el número de evento del volcado de ese acto. Los objetos, familia por familia, están en `peak-panic-objetos.md`.

## Cómo leer los datos

- Unidades: posiciones en píxeles del frame. Los sumandos por evento (`X + 1`, `vy + 0.15`) son px/tick exactos.
- Temporizadores `every n` en milisegundos. A ticks, con el criterio ya usado en `docs/DECISIONES.md` (80 ms = 5 ticks, 40 ms = 2 ticks, **ESTIMADO**): 60 ms ≈ 4, 70 ms ≈ 4, 100 ms ≈ 6, 110 ms ≈ 7, 150 ms = 9, 200 ms = 12, 1 s = 60.
- Velocidad del movimiento integrado de Fusion (`speed n`): `n / 8` px/tick, **ESTIMADO** (`docs/DECISIONES.md`, «Redondeo y velocidades» y «`Knux Rocks 2`»).
- En los objetos, bandera «on/off» = condiciones `-25`/`-24` y acciones `35`/`36`. «Letra» (`A`, `B`…) = variable alterable.
- Variables del jugador usadas abajo: `vx`/`vy` = `Player_MovementValues` B y G; estado = M; en suelo = L = 1; daño = R (1 = golpe, 2 = muerte); invencibilidad = `EvenMoreValues!` C; Super = `Player_Others` A = 1; sacudida = `Player_Others` M; escudo = `Player_Others` B; personaje = `G(1:B)` (0 Sonic, 1 Tails, 2 Knuckles); acto = `EvenMoreValues!` H.

## Datos por acto

| Dato | Acto 1 | Acto 2 | Eventos |
|---|---|---|---|
| Tamaño del frame | 15000 × 2000 | 30000 × 6000 | `frame11/12.json` |
| Color de fondo | (157, 124, 94) | (181, 140, 45) | `frame11/12.json` |
| Inicio de Sonic y Tails | (394, 802) | (13, 201) | marcador + 16 px: #356 / #524 |
| Inicio de Knuckles | (762, 274) | (14878, 5094) | #356 / #524 |
| Agua | 1648 fijo | 7000 si x < 14600; 5285 si x > 14600 | #4; #277, #278 |
| Límite de cámara | todo el frame (ancho − 1, alto − 1) | igual | #281 / #449; aplicación #1956 (A1) |
| Cámara de jefe: activación / mínimo | x 13709 / 13978 (y ≈ 1381) | x 27925 / 28194 (y ≈ 4429) | marcadores `Activate boss camera` y `… min` |
| Sub-jefe Fang | (1235, 151) | (21114, 4583) | marcadores `fangboss` |
| Jefe final (Eggman) | (13982, 1140), 6 golpes | (28198, 4158), 8 golpes | A1 #2148; A2 #2344 |
| Postes (Lamp Post) | 6 dentro del frame | 5 | |
| Anillos sueltos | 263 (incluye plantillas) | 288 (incluye plantillas) | |
| Música de acto | `Peak Panic Act 1` | `Peak Panic Act 2`; `Snowboard` sobre la tabla | A1 #2015; A2 #2205, #2204 |

## Cámara

- Sujeción al frame: `x = clamp(x, C + 160, E − 160)`, `y = clamp(y, D + 120, F − 120)` (#1956 en A1). El port ya tiene su propia sujeción.
- Adelanto horizontal por velocidad (`Master_Camera` G, ±100 con factor 0.03 a partir de |vx| 4 y 6.5): A1 #1941–#1944, A2 #2129–#2132. A2 añade el adelanto en estado 5 (#2133, #2134) y el retorno en la zona de jefe (#2135, #2136).
- Cámara de jefe final: #1959–#1961 (A1), #2147–#2150 (A2).
- Arena de Fang: la cámara se centra poco a poco en el jugador y se bloquea (A1 #117–#125 y repetidos #135–#143; A2 #152–#160).
- Morir por caída: `y > límite inferior + 32` (#898 en A1).

## Agua

- Física de agua de Sonic 2/3 (`DECISIONES.md`, Zuy 2026-12-04). Superficie `General_Water_Horizon`.
- Ahogo: cuenta desde 1280 (aviso `drown`), dígitos 5→0 en 1280, 1420, 1560, 1680, 1800, 1920; muerte en 2040. A1 #1986–#2002; A2 #2175–#2191. Igual que en Final Fall.
- A2: el `#4` pone 5797 y `#277`/`#278` lo pisan en el mismo tick (defecto ya registrado).
- Corrientes y burbujas del A2: ver objetos (`Active 55`, `Active 59`).

## Parallax y fondos

Factor = variable D de cada pieza (1 = pegada al nivel). G = desplazamiento propio por tick. Cómo aplica Fusion D a la posición: igual que en Final Fall, ya portado.

**Acto 1** (#273):

| Pieza `Level_Parallax_Piece` | 0 | 1 | 2 | 3 | 4 | 15 | 16 |
|---|---|---|---|---|---|---|---|
| D | 0.99 | 0.90 | 0.85 | 0.75 | 0.97 | 0.96 (G −0.2) | 0.96 (G −0.4) |

Interior `hp1.1` 0.80, `hp1.2` 0.90, `hp1.3` 0.85, `hp1.4` 0.95 (G 0).

**Acto 2** (#441):

| Pieza | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| D | 0.99 | 0.94 | 0.91 | 0.91 | 0.98 | 0.88 | 0.85 | 0.83 | 0.80 | 0.75 | 0.70 | 0.65 | 0.96 (G −0.2) | 0.96 (G −0.4) |

Interior `hp1.1` 0.97, `hp1.2` 0.85, `hp1.4` 0.70.

**Exterior e interior:** tocar `outside` pone el fondo 0; `inside` (y `outside 2` en A2) pone el fondo 1. Con 0 se ven las `Level_Parallax_Piece` y se ocultan las `hp1.*`; con 1, al revés. `Rotate Block` cambia de animación (0/1). A1 #2403, #2404, #2407, #2408; A2 #2572, #2573, #2576–#2578.

## Música y sonidos

| Momento | Pista | Evento |
|---|---|---|
| Acto 1 | `Peak Panic Act 1` (volumen 70) | A1 #2015 |
| Acto 2 | `Peak Panic Act 2` (70) | A2 #2205 |
| Tabla de nieve (A2, `SnowValues` A = 1) | `Snowboard` (64); se apaga al caer (B = 80) | A2 #2204, #306 |
| Sub-jefe A1 | `Fang Boss 1` | #146 |
| Sub-jefe A2 | `Fang Boss 2` | #225 |
| Jefe final | `boss` (volumen 60) | A1 #2019, #2147; A2 #2209, #2343 |
| Invencible / botas / Super | como en Final Fall | A1 #2016–#2018; A2 #2206–#2208 |

Efectos propios de la zona: `IcerFreeze`, `Shoot1`, `Impact1`, `39lo`, `39short`, `2c`, `Phut!`, `Bounce`, `twinkie star`, `S3K_4E`, `S3K_6B`, `Something is falling`, `Sound_Destroy`, `dash`.

**Falta extraer** (no aparecen en `port/assets/audio/audio.json`): `Peak Panic Act 1`, `Peak Panic Act 2`, `Snowboard`, `Fang Boss 2`, `IcerFreeze`, `S3K_6B`, `S3K_4E`, `Something is falling`. SIN CONFIRMAR si están con otro nombre.

## Jefes

Detalle en `peak-panic-objetos.md`.

- A1: Fang a pie (`Active 25`, 8 golpes, #109–#202, #207–#225) junto al inicio de Knuckles; Eggman con esferas y ciclones (`Active 64`, 6 golpes, #2147–#2226).
- A2: Persecución de Metal Sonic sobre la tabla (#109–#140, #313–#318); Fang en vehículo con pinzas (`Active 21`, 6 golpes, #144–#236); Eggman con péndulo de roca y derrumbe de la arena (`Active 64`, 8 golpes, #2343–#2394, #269–#274).

SIN CONFIRMAR: si Sonic y Tails alcanzan la arena de Fang del A1 (está en y ≈ 150, a la altura del inicio de Knuckles). Hay que mirarlo en el mapa.

## Fin de acto y transiciones

| Paso | Acto 1 | Acto 2 |
|---|---|---|
| Jefe muerto: contador P; P = 120 sale `Active object 12`; P = 160 marca `I = 1` | #2224, #2225 | #2386, #2387 |
| Letrero `Active 41` (requiere I = 1 y H = 1) | #2229–#2255 (= FF #2030 y siguientes) | #2397 no se cumple nunca (H = 2) |
| Cápsula `Active 44`–`47` | #2261–#2270 | ver defecto 1 |
| Bonos, `Jingle` | #2308 | #2476 |
| Cambio de frame (`G = 150`): anillos a 0, borra postes | #2311 → `frame(8)` | #2479 → `frame(10)` |
| Tabla que cae tras el jefe y se clava (solo Sonic) | #36–#38 | — |

- `EvenMoreValues!` H es el número de acto: decide la animación de la tarjeta (#2312/#2313 en A1, #2480/#2481 en A2, iguales a FF #2113/#2114).
- SIN CONFIRMAR a qué frame apuntan `frame(8)` y `frame(10)` (Final Fall 1 usa `frame(6)` desde el frame 9, así que no es el índice).
- Otros saltos: pausa/salir `frame(32)` (A1 #29, A2 #32), game over `frame(2)` (A1 #2131, A2 #2327), tiempo de muerte `frame(0)` (A1 #746, A2 #904).
- SIN CONFIRMAR: qué acto usa cápsula. Los eventos de la cápsula están en los dos frames; el volcado no permite saber cuál la coloca en el recorrido (hay instancias de `Active 43`–`47` en ambos).

## Secretos y anillos gigantes

| | Acto 1 | Acto 2 |
|---|---|---|
| Anillos gigantes (`Active 28`), ids de guardado | 6, 7, 8 (#2118–#2126) | 9, 10, 11 (#2314–#2322) |
| Posiciones | (11809, 930), (1762, 59), (2987, 1800) | (23600, 3969), (16206, 4535), (13346, −138) |
| Condición | menos de 7 esmeraldas | igual |
| Sensor secreto | `Secret Sensor` en (2007, −440): fuera del frame (#2330) | (7063, −458) y (14204, −284): fuera del frame (#2498, #2499, sonido `You are one dedicated player`) |

## Eventos iguales a Final Fall y eventos que cambian

- Entre los dos actos de Peak Panic hay 2263 eventos (A1) y 2254 (A2) con texto idéntico: jugador, escudos, anillos, monitores, resortes, HUD y mecanismos comunes. Los propios son 348 (A1) y 496 (A2).
- `ev9.txt` y `ev10.txt` no estaban disponibles para este encargo. La comparación se hizo contra los extractos de Final Fall de `docs/eventos/final-fall-*.txt` y `negadas-f9-f10.txt` (731 eventos distintos). **Un evento que no sale aquí no es por fuerza distinto:** puede no estar en los extractos.
- Coincidencias exactas (sin contar eventos vacíos): 532 en A1 y 500 en A2. Bloques principales:

| Contenido | Peak Panic A1 | Final Fall |
|---|---|---|
| Arranque y grupos | #13–#18, #23–#25, #41–#44, #49–#50 | #12–#17, #22–#24, #2277–#2280, #2285–#2286 |
| Motor común | #1058–#1072, #1075–#1088, #1091–#1097 | #997–#1011, #1014–#1027, #1030–#1036 |
| Objetos comunes | #1150–#1249 (por tramos), #1269–#1353 | #1091–#1208, #1229–#1321 |
| Mecanismos | #1779–#1832 | #1666–#1723 |
| Cámara y Fang (base) | #1951–#1961 | #1762–#1772 |
| Letrero y bonos | #2229–#2338 | #2030–#2115 (con huecos) |
| Monitores y HUD | #2358–#2396, #2463–#2476 | #2087–#2200, #2250–#2263 |

En A2: #1222–#1261 = #997–#1036; #1301–#1518 = #1078–#1321; #1959–#2013 = #1666–#1723; #2133–#2145 = #1756–#1768; #2397–#2482 = #2030–#2115; #2485–#2565 = #2036–#2200 (por tramos).

**Cambia respecto a lo portado de Final Fall:**

- Todo lo de `peak-panic-objetos.md` marcado «nuevo».
- Fang: misma máquina de arena y cámara (#109–#144), pero ataques y golpes propios. `FangBoss` del port usa `FANG_HITS = 8`; A2 usa 6 y otro patrón.
- Cambio de frame al acabar el acto (tabla de arriba).
- Parallax, música, agua y el cambio interior/exterior con otros valores.

## Código de prueba del original que no se porta

- Tecla 80: teletransporte a `ZoneSkipDebug` (A2 #396).
- Tecla 53: crea `Knuckles Climb 2` (A2 #341).
- A2 #10 y #342 fijan puntos, vidas, anillos y tiempo al arrancar (7600/4/38/2000 y 6700/2/3000). SIN CONFIRMAR si su grupo está activo.
- El objeto `ZoneSkipDebug` es solo de prueba (oculto en #4).

## Defectos del original (regla 11b)

| # | Acto | Dónde | Defecto | Corrección propuesta |
|---|---|---|---|---|
| 1 | 2 | #2397 | El letrero exige H = 1 en el acto 2: evento muerto. | No crear letrero en A2; acabar por cápsula o por el jefe. Orquestador. |
| 2 | 1 | #2260 | La parada de `Fang Boss 1` exige H = 2 en el acto 1: no se cumple. | Parar la música del sub-jefe al vencerlo. Obvia. |
| 3 | 1, 2 | `Secret Sensor`; #2330, #2498 | Los sensores están por encima del frame. | Zuy: omitir o recolocar. |
| 4 | 2 | anillo (13346, −138) | Anillo gigante fuera del frame. | Zuy: recolocarlo u omitirlo (quedarían 5 en la zona). |
| 5 | 1, 2 | A1 #62/#64 | Evento de daño de `spikerup` repetido. | Una sola regla. |
| 6 | 1, 2 | A1 #1723–#1726 | Los pinchos lanzados a la izquierda solo se borran al salir por la derecha; #1726 borra además el pincho equivocado. | Borrar al salir de la vista por cualquier lado. |
| 7 | 1, 2 | A1 #1729–#1731 | Destruir `spikerA` destruye `Butterfly`. | Quitar. |
| 8 | 1, 2 | A1 #1736, #1749, #1750 | Condiciones de `spikerA` usadas para `spikerB`; #1750 destruye los dos. | Cada uno el suyo. |
| 9 | 1, 2 | A1 #1687–#1690 | El conejo adulto usa el azar (F) del conejo pequeño. | Azar propio. |
| 10 | 1 | `Wrecking Ball` (#1911–#1913); `Active 55`/`59` | La bola tiene eventos pero está fuera del frame; las corrientes están colocadas pero no tienen eventos. | No portarlas en A1. |
| 11 | 1, 2 | `Fly bot`, `Active object 19` | Ninguna instancia dentro del frame en ninguno de los dos actos y ningún evento los crea: contenido muerto. | No portar. |
| 12 | 2 | #4 y #277/#278 | Agua fijada dos veces; en x = 14600 no se cumple ninguna. | Ya decidido. |

## Comprobación con segunda lectura

10 eventos elegidos al azar (semilla 147) y releídos en el volcado original; los diez coinciden con lo escrito:

| Acto | Evento | Comprobado |
|---|---|---|
| 1 | #2571 | personaje 0 → `Tails / Sonic Tornado check` animación 0 |
| 1 | #2179 | Eggman: I > 0 con bandera 9 → I − 0.05 |
| 1 | #2164 | ciclón (20 < B < 160), estado ≠ 5 y 6, en suelo → `vy = −4`, animación 112 |
| 1 | #165 | bomba de Fang con bandera 1 → C + 1 |
| 1 | #2226 | explosiones del jefe: ±32 en X, +15 ± 24 en Y |
| 2 | #2190 | ahogo > 2040 → muerte |
| 2 | #132 | restos de la bomba de Metal: explosión cada 70 ms |
| 2 | #332 | `bounceyrabbitbabyggg`: bucle de suelo de 10 pasos |
| 2 | #258 | `bossmash 9`: ángulo + 3 por tick |
| 2 | #2316 | anillo gigante con marcador `Active 31` → id 9 |

## Reparto para portar la zona

Tandas de 3 tareas con archivos distintos. En cada tanda solo una toca el jugador. `object_loader.gd` y `physics_constants.gd` los tocan todas: la tanda 0 deja en ellos un bloque vacío por familia para que no choquen.

| Tanda | Tarea A | Tarea B | Tarea C | Depende de |
|---|---|---|---|---|
| 0 (previa) | Extraer terreno, capas y layout de frames 11 y 12 (`port/levels/peak_panic/`) | Extraer sprites, animaciones y audio que faltan (`port/assets/`) | Escenas de los dos actos, registro de tipos y bloques de constantes | — |
| 1 | Puente que se cae + carámbano | Bloque flotante + nube esponjosa | Conejos | 0 |
| 2 | Spiker A y B | Badnik cangrejo y sus proyectiles | Icer + congelación + pistón de hielo (toca jugador) | 0 |
| 3 | Bola péndulo + columpio `Wrecking Ball 3` | Corrientes, burbujas y lanzadera `Active 58` (toca jugador) | Parallax, interior/exterior y nieve (`presentation/`) | 0 |
| 4 | Tabla de nieve: modo, obstáculos, trucos (toca jugador) | Fang A1 con bombas y olas | Fang A2 con pinzas | 0; Fang A2 usa proyectiles de la tanda 2 |
| 5 | Eggman A1 + ciclón | Eggman A2 + derrumbe de arena | Metal Sonic | puente (1), péndulo (3), tabla (4) |
| 6 | Fin de acto, transiciones y tabla que cae | Música, tarjetas, secretos y anillos gigantes | Replays de referencia de los dos actos | todas |

Sistemas nuevos del motor:

- **Modo tabla de nieve** del jugador (física propia, animaciones 33–37, caída).
- **Estado congelado** (jugador oculto dentro del bloque 121 ticks).
- **Zonas de fuerza** (corriente vertical y horizontal).
- **Lanzadera** que guarda y devuelve la velocidad vertical (estado 50).
- **Superficies que ceden** (bloque flotante, nube) y **que transportan** (columpio).
- **Aplastamiento** por el pistón de hielo (muerte).
- **Intercambio de fondos** interior/exterior.
- **Partículas de nieve** (solo dibujo, con azar propio).
- **Controladores de jefe** (cuatro) y la secuencia de Metal Sonic.
- La **sacudida** ya existe; confirmar que destruye badniks a la vista (objetos, «Reglas comunes»).
