# Peak Panic: objetos por familia (T147 / A156)

Unidades, variables y conversiones: ver `peak-panic.md`, «Cómo leer los datos». `A1`/`A2` = acto. «Instancias» cuenta solo las colocadas dentro del frame (las de fuera son plantillas que los eventos copian).

## Reglas comunes a los badniks de la zona

Valen para conejos, spikers y cangrejo, salvo que se diga otra cosa.

- **Se activan** cuando están a ±170 px en X y ±130 px en Y del jugador.
- **Daño:** tocar sin estar atacando pone `R = 1`.
- **Se destruyen** atacando (rodar, salto, spindash), siendo invencible o Super, con el ataque de Tails, o con la **sacudida** (`Player_Others` M > 0) si están en el rango de activación.
- Al morir: `Effects_Explosion01`, `badnikkillpoints`, sonido `Sound_Destroy`, contador de puntos encadenados (+1 en `NewVolumeController` B). Los valores de la cadena son los ya portados.
- Rebote: saltando hacia abajo invierte `vy`; hacia arriba, `vy = min(vy, −5) + 2 × bajo_el_agua` (con variaciones menores según el objeto).

## Conejos (nuevo)

`bounceyrabbit`, `bounceyrabbitbaby`, `bounceyrabbitbabyggg`; topes `rabbitleft`, `rabbitright` (invisibles).

| Objeto | A1 | A2 |
|---|---:|---:|
| `bounceyrabbit` | 8 | 6 |
| `bounceyrabbitbaby` | 9 | 7 |
| `bounceyrabbitbabyggg` | — | 1 |
| `rabbitleft` / `rabbitright` | 5 / 5 | 7 / 7 |

- Eventos: A1 #1661–#1700. A2: grupo homólogo (mismas reglas); `…ggg` en #332.
- Estados: en suelo (bandera 1 off) y en salto (on).
- En suelo espera `C > 20 + azar(20)` ticks. Luego `vy = −5`, `vx = ±1` hacia el jugador, animación 1.
- En el aire `vy += 0.15` hasta 4; con `vy > 3` vuelve a animación 0. `x += vx`.
- `rabbitleft` fuerza el salto a la derecha; `rabbitright`, a la izquierda.
- Aterriza al solapar terreno bajando: `vy = 0`, animación 0. Si queda hundido sube 1 px hasta 10 veces.
- Colisión y daño: reglas comunes. Puntos `badnikkillpoints` en y −15 (adulto) o −10 (pequeño).

## Icer y congelación (nuevo)

| Objeto | A1 | A2 | Qué es |
|---|---:|---:|---|
| `icer1` | 6 | 2 | emisor de hielo |
| `icer2` | 5 | 1 | emisor (sin eventos propios) |
| `icerup1` / `icerup2` | 3 / 3 | 1 / 2 | emisor bajo el pistón de hielo |
| `iceblow2` | (creado) | (creado) | soplo hacia arriba |
| `icesblow1` | (creado) | (creado) | soplo hacia abajo |
| `freezeblock` | 1 lógico | 1 | bloque que encierra al jugador |
| `freezeblockbreak1`–`4` | (creados) | (creados) | trozos, decoración |

Eventos: A1 #2424–#2441; A2 #35–#52.

- Reloj común `freezeblock` C: +1 por tick, vuelve a 0 al pasar de 240.
- Sopla cada 60 ms (≈ 4 ticks) mientras `20 < C < 100` o `140 < C < 220`: crea `icesblow1` en (0, +5) e `iceblow2` en (0, −5) respecto del emisor. **SIN CONFIRMAR** qué objeto es el emisor: el volcado solo da el desplazamiento.
- Soplo: velocidad `12 + azar(12)` (unidad `speed`, ESTIMADO: 1.5–3 px/tick), direcciones 7–9 (arriba) o 23–25 (abajo). Edad A: +8 cada vez que la animación pasa del fotograma 4; A es también la transparencia; se destruye con A > 128.
- **Congela** si el jugador toca un soplo con A < 32, no está ya congelado y no está sobre una base del pistón.
- Al congelar: jugador oculto, bloque encima, sonido `IcerFreeze`, `R = 1`, animación del jugador 8.
- Con `R = 1` y congelado: retroceso (`vx = −2.2 × lado`, `vy = −4.2`, estado 8) **sin perder anillos** (A1 #895; A2 #1060).
- Dura `> 120` ticks. Al romper: sonido `2c`, cuatro trozos en (−11, −4), (14, −6), (−11, 7), (14, 6), jugador visible.
- También lo libera el estado 45.
- Puntos: ninguno. No se destruyen los emisores.

## Pistón de hielo (nuevo; `Wrecking Ball base1/2`)

Pese al nombre, no es una bola: es un bloque que los soplos de `icerup` levantan.

| Objeto | A1 | A2 |
|---|---:|---:|
| `Wrecking Ball base1` / `base2` | 3 / 3 | 2 / 3 |
| `Wrecking Ball cover1` / `cover2` | 1 / 1 | 1 / 1 (decoración) |

Eventos: A1 #2424, #2425, #2443–#2458; A2 #35, #36, #54–#69.

- Posición `y = A`, `A += C` por tick.
- Un soplo `iceblow2` con A < 32 que lo toque: bandera 1 y `C −= 1.5`. El soplo se frena (`speed 1`).
- Con bandera 1 y `C < 5`: `C += 0.15`.
- Al volver a tocar `icerup`: `C = 0`, `y` = origen, golpe `Impact1` (solo si está a ±500 en Y y ±250 en X).
- **Aplasta:** jugador en suelo, `C > 0` y el sensor superior toca la base → muerte (`R = 2`).
- `cover1/2` se colocan cuando la base está a ±250 px en X.

## Cangrejo (nuevo; `Active object 4`, `crabfire`, `crabice`)

| Objeto | A1 | A2 |
|---|---:|---:|
| `Active object 4` | 5 | 5 |
| `crabfire`, `crabice` | (creados) | (creados) |

Eventos: A1 #1878–#1907; A2 #2060–#2089.

- Patrulla con contador B de 0 a 280: 0–120 camina +1 px/tick (animación 1); 120–140 quieto (0); 140–260 −1 px/tick; 260–280 quieto.
- Con el jugador a ±130 y sin recarga (G = 0): E + 1; con E > 40 pasa a ataque (D = 1).
- D sube 1 por tick: > 30 animación 6; en el fotograma 11 de esa animación, F = 10; > 120 vuelve a patrullar con recarga G = 80.
- Mientras F > 0 crea cada tick un `crabice` en (+17, −12) y un `crabfire` en (−17, −12): 10 pares.
- Proyectil: rapidez `4 + azar(8)` (unidad `speed`, ESTIMADO), `vy = −(2 + azar(4))`, `vy += 0.25`, `y += vy / 2`. `crabice` va a la derecha, `crabfire` a la izquierda.
- Al chocar con terreno rebota con `vy = −3`.
- Escudos: el de fuego desvía `crabfire`; el eléctrico desvía `crabice` (`vy = −8`, dirección + 5). Con ese escudo no dañan.
- El cuerpo y los proyectiles dañan; el cuerpo se destruye con las reglas comunes.
- `crabexplode1` (A1 #195–#197) y las demás `crabexplode*` son explosiones de los jefes, no de este badnik.

## Spiker A (nuevo)

Instancias: `spikerA` 6 / 6; `spikeAleft`, `spikeAright` (zonas de daño) y `spike{left,right}fire{A,B}` son plantillas. Eventos: A1 #1703–#1731; A2 #1841–#1869.

- Sin activar: persigue: `x ±= 0.4` y `y ±= 0.6` por tick hacia el jugador (Y con banda muerta ±15). Lleva dos pinchos a ±18 px que dañan.
- Con Y a ±30 y X a ±170: cuenta C. `C > 30` animación 1; `C > 50` pasa a disparo (animación 2).
- Dispara una vez dos pinchos horizontales (a −12 y +9 px; espejados si mira a la izquierda), sonido `Shoot1`.
- Pinchos: ±3 px/tick. Dañan.

## Spiker B (nuevo)

Instancias 5 / 7. Proyectil `Active 85` (A1) / `Active 86` (A2). Eventos: A1 #1734–#1754; A2 #1872–#1892.

- Quieto hasta activarse; elige lado según el jugador (bandera 1 = va a la izquierda, 2 = a la derecha).
- Vuela `x ∓ 1`, `y −= 0.25` por tick.
- A menos de ±50 px en X: animación 1, cuenta C; con `C > 30` suelta el proyectil en (0, −4) (A1) o (0, +4) (A2), sonido `Shoot1`, animación 2.
- Proyectil: `y += 3` (2 bajo el agua). Daña. Se borra a 100 px bajo la vista.
- Se borra al pasar 100 px por encima de la vista.
- Solo tras soltar el proyectil se le puede pisar con el ataque de Tails (#1747).

## Pinchos oscilantes (`spikerup`, `spikerdown`, `spikerup 2`; nuevo, solo A1)

Instancias 2 / 2 / 1. Eventos #53, #61–#64.

- `y = y0 ± cos(t) × 48`. t + 1 por tick (`spikerup 2`: + 2). `spikerdown` va en oposición.
- Daño al tocar si no es Super. No se destruyen.

## Carámbano (`Spike`; nuevo)

Instancias 10 / 15. Eventos: A1 #2411–#2415; A2 #2586–#2591. No confundir con los pinchos fijos `Hazard_Spikes_Up 3`.

- Cae si el jugador está debajo: hasta 300 px en Y y ±50 px en X.
- `vy += 0.15` por tick (0.05 bajo el agua), `y += vy`.
- Si toca un `collapsebridge` con `vy > 0`: `vy = −4` (−2 bajo el agua en A2), lo derrumba, sonido `39lo`.
- Daño: SIN CONFIRMAR. Ningún evento hace daño nombrando `Spike`; puede venir de un cualificador, que el volcado muestra como `Qualifier:n` sin decir qué objetos agrupa.

## Puente que se cae (`collapsebridge`, `d1`, `d2`; nuevo)

Instancias 15 / 18. Eventos: A1 #2415, #2417; A2 #2377–#2379, #2590–#2593.

- **No se rompe al pisarlo.** Solo lo rompen un carámbano, o el derrumbe de la arena del jefe del A2.
- Al romperse crea 8 trozos (`d1`, `d2`) cada 16 px (0 a 112) y se destruye.
- A2, jefe: se rompen los que estén por encima de y = 4672 (flag 21), de 4911 (flag 22) y todos (flag 23).
- Trozos: decoración.

## Bloque flotante (`floatingblock`; nuevo, solo A1)

6 instancias a y ≈ 1647, la línea del agua. Eventos #53–#61.

- Vaivén `y = A + cos(t) × 3`, t + 2 por tick, fase inicial al azar.
- Con el jugador encima (en suelo): se detiene el vaivén y baja 1 px por tick hasta topar con terreno, contando D.
- Al bajarse el jugador: sube 1 px por tick hasta D = 0 y vuelve el vaivén.

## Nube esponjosa (`Fluffy cloud`; nuevo, solo A2)

7 instancias. Eventos #346–#358.

- Jugador cayendo encima: `vy = −6`, sonido `Bounce`.
- La nube se hunde: velocidad 2, frenando 0.2 por tick hasta −5; luego vuelve con +0.4 por tick.
- Se gasta: C + 26 por rebote; con C ≥ 128 pasa 120 ticks desactivada y se recupera. Su tinta depende de C (semitransparencia).
- Bajo su altura original sube o baja 1 px por tick hasta recolocarse.

## Bola péndulo (`Wrecking Ball`, `Chain Link 1`–`3`; nuevo, solo A2)

2 instancias (la del A1 está fuera del frame). Eventos: A1 #1911–#1913; A2 #2093–#2095.

- Ángulo C + 1 por tick. `θ = cos(C) × 90°`.
- Bola en `centro + (sin θ, cos θ) × 120`; el centro está 120 px sobre su posición inicial. Eslabones a 25, 45 y 67 px.
- Daña al tocar. Indestructible. Cadena: decoración.

## Columpio (`Wrecking Ball 2`, `3`, `4`, `Chain Link 4`, `5`; nuevo, solo A2)

3 instancias. Eventos #1820–#1832.

- Se sube encima (en suelo sobre `Wrecking Ball 3`, con el borde en `Wrecking Ball 4`): el jugador queda sujeto, `vx = 0`, X = la de la bola.
- `x = x0 + cos(C) × 124`; cadenas a 35 y 63 px, 10 px arriba. Empieza en C = 180.
- Velocidad angular D: 0.5 inicial, +0.02 por tick hasta 3.
- Con D > 1 sube `D − 1` px por tick durante 320 ticks.
- Cuando C ≥ 355 tras esos 320 ticks, se detiene en 0.
- `Active 62`/`63` cambian de capa según la media vuelta (decoración de orden).

## Corrientes y burbujas (nuevo, solo A2)

| Objeto | Instancias | Efecto | Eventos |
|---|---:|---|---|
| `Active 55` | 7 | corriente ascendente: `vy −= 0.4` hasta −4, estado 0, animación 112 | #383, #384 |
| `Active 59` | 3 | corriente a la derecha: `vx += 0.2` hasta 5, estado 0 | #382 |
| `tubebubble`, `tubebubble 2` | (creadas) | burbujas, decoración | #385–#393 |

- Burbujas: hasta 50 de cada tipo. Verticales: suben `2 + azar(5)` px/tick con vaivén `cos` de radio `2 + azar(4)`. Horizontales: avanzan `4 + azar(6)`. Azar del dibujo, no de la simulación.
- Todas se borran a los 2000 ms de arrancar el acto (#317) y vuelven a crearse.

## Lanzadera (`Active 58`, `SuperNewValues`; nuevo, solo A2)

19 instancias. Eventos #375–#378, #1033–#1037.

- Tocarla con `|vy| ≥ 2` y sin recarga: estado 50, guarda `vy`, el jugador queda fijo a su Y, `vx = vy = 0`, animación 50.
- A los 25 ticks sale con `vy guardada × 1.5`, tope −15 hacia arriba y 10 hacia abajo; estado 40, recarga de 10 ticks, sonido `Phut!`.

## Tabla de nieve (nuevo)

| Objeto | A1 | A2 |
|---|---:|---:|
| `Snowboard`, `Create snowboard`, `Embedded Snowboard` | 1 cada uno | — |
| `snowboard trick` (rampa de truco) | — | 6 |
| `Active 20` (obstáculo) | — | 5 |
| `snowtrail` | — | (creado) |
| `SnowValues` (estado) | — | 1 |

**A1:** tras el jefe, con Sonic, cae la tabla (sonido `Something is falling`) y se clava en `Embedded Snowboard` (sonido `S3K_6B`). Solo es escena (#35–#38).

**A2** (#8, #9, #281–#311, #2204):

- Empieza solo con Sonic, con x < 14000, entre 0.5 y 1.5 s de acto (SIN CONFIRMAR el instante exacto).
- Sin frenar ni mandar (estado de control S = 0).
- `vx < 3`: + 0.5 por tick. `vx > 12`: vuelve a 10. Cuesta arriba (ángulo entre 0 y 90): − 0.09.
- Puede saltar. En tabla no hay spindash, rodar ni peel-out (#784–#799 exigen `SnowValues` A = 0).
- Animaciones: 33 plano (ángulo 0 o `−2 ≤ vy < 1`), 34 bajada (ángulo > 325 o `vy ≥ 1`), 35 bajada fuerte (270–325), 36 subida (0–45 o `vy < −2`), 37 truco.
- Truco: con `vx > 4`, pulsando salto sobre `snowboard trick`: `vx × 1.2`, animación 37 (velocidad 15).
- Estela `snowtrail`: en suelo llano con `vx > 4`; se desvanece (+4 por tick, borra a 128).
- **Caída** (tocar `Active 20` de frente, o el ataque de Metal): `vx = −2`, `vy = −4`, animación 9, la tabla sale despedida (`Active 19`: `vy = −(6 + azar(4))`, +0.3, girando 8°/tick), se apaga la música en 80 ticks. Con `Active 20` suena `Impact1` y con Metal `Sound_Hurt`. SIN CONFIRMAR que quite anillos.

## Nieve (decoración)

- A2 `Snow` (#361–#370): con el jugador por encima de `agua + 120`, un copo cada 80 ms hasta 40. Caen `2–3` px/tick con vaivén de radio `2–6` y giro `3–7°`; se reciclan al salir de la vista; mueren bajo el agua.
- A1 `Snow 2`: solo son las partículas del ciclón.

## Fang, Acto 1 (`Active 25`; reutiliza `FangBoss` solo en la arena)

Eventos #109–#209 (bloques repetidos #109–#126 y #127–#144).

- Arena y cámara: igual base que Final Fall (`fangstart`, `fangboss`).
- **8 golpes** (#149). Invulnerable 40 ticks tras cada uno, animación 1.
- Vuela en `x = fangboss.x + cos(a) × 90`, a + 1 por tick (medio ciclo mirando a cada lado), con vaivén `sin × 3`.
- Cada `160 + azar(120)` ticks suelta una bomba (`Active 26`) y se para 40 ticks.
- Bomba: cae con `+0.1` por tick, sonido `Impact1`, asienta y cuenta 120; rueda si se golpea girando (`vx` del jugador × −0.8, bomba ±4, frena 0.1).
- A los 120: cuatro explosiones, `fangbomb` (daña 10 ticks), olas `leftattack`/`rightattack` con estela que daña mientras su alfa < 64; sacudida 25; sonido `39short`.
- Golpe: `vy = min(−5, −vy)` (−6 siendo invencible), sonido `2c`.
- Muerte: explosiones; a 80 `Boss Destroy` y `39lo`; a 120 huye (`fangescape`, acelera 0.2 hasta 3).

## Fang, Acto 2 (`Active 21`, `clawL/R`, `fangvehicle`; nuevo)

Eventos #144–#236.

- **6 golpes** (#163). Invulnerable 40 ticks.
- Vehículo con dos pinzas; `clawL` oscila `cos × 10`, `sin × 40` (ángulos + 2 y + 0.5 por tick).
- Cada `180 + azar(240)` ticks (primera vez `120 + azar(180)`) baja y golpea: el cuerpo desciende y al tocar fondo sube (`A = −4`, +0.2), sonido `Impact1`, sacudida 30.
- Las pinzas descienden 2 px/tick más allá de y = 4800 y disparan `crab bullet` / `crab bullet 2` (sonido `Shoot1`): suben, y 400 px sobre la vista vuelven a caer en `x = jefe − 100 + azar(3) × 100`. Estallan contra `Active 69`, sacudida 30, sonido `39lo`.
- Dañan: cuerpo, `Active 73`/`75` (chispas de las balas), `Active 80` (onda).
- Golpe al jefe: rebote según lado, sonido `2c`.
- Muerte: explosiones cada 110/200/370/410 ms; a 80 `Boss Destroy`; a 120 restos (`bossmash 6`, `7`, `8`) y fin de arena.
- `bossmash 9`, `10`: restos; decoración (ángulo + 3 por tick).

## Eggman, Acto 1 (`Active 64` con esferas y ciclón; nuevo)

Eventos #2147–#2226.

- **6 golpes.** Invulnerable 40 ticks (animación 1). Golpe con rodar/salto: rebote `vx ∓ 4`, `vy −5`, sonido `2c`.
- Entra descendiendo 140 ticks. Vaivén `sin × 3` en Y; acelera en X hacia el jugador ±0.05 por tick hasta ±2.
- Escudo de esferas (`Qualifier 82`) en órbita: radio 42 (`C`), velocidad angular `D` entre 2 y 10°/tick, radio X hasta 50; se abre y cierra con un contador de 0 a 600. Dañan.
- Cada ciclo (W = 140 con bandera 9) crea un `cyclone` en (0, +100).
- `Fire Ball` bajo la nave: al morir y tocar terreno se rompe en 4 trozos (`Active 65`), decoración.
- Muerte: explosiones ±32 × ±24; P = 120 `Active object 12` (nave que huye); P = 160 fin.

## Ciclón (`cyclone`; nuevo, solo ataque del jefe A1)

Eventos #2154–#2167.

- Crece 60 ticks (soltando nieve) y vive hasta B = 160.
- Entre B = 50 y 160 se mueve 1 px/tick hacia el jugador.
- Atrapa (B 21–159, en suelo, sin estado 5 ni 6): `vy = −4`, animación 112.
- Se deshace si el jugador lo toca en estado 5 o 6.
- Polvo cada 70 ms: decoración.

## Eggman, Acto 2 (`Active 64` con péndulo; nuevo)

Eventos #2343–#2394 y #269–#274.

- **8 golpes.** Tres fases T: 0; 1 cuando quedan < 6; 2 cuando quedan < 3.
- Péndulo de roca (`PP Boss Boulder Mask`): `θ = cos(a) × 90°`, a + 1 por tick; roca a 70 px, cadena a 18 y 32 px; centro 20 px bajo la nave (15 en fase 2). Daña.
- En fase 1 desciende hasta y = 4650 y en fase 2 hasta 4920, 1 px/tick; el balanceo horizontal (S = 200) se reduce 0.2 por tick hasta 130.
- Cambios de fase: restos `bossmash 2` con explosión. Al caer por y > 4450, 4769 y 5029 marcan las banderas 21, 22 y 23, que derrumban los puentes por pisos.
- Muerte: como en A1, sin esferas.

## Metal Sonic (nuevo, solo A2)

| Objeto | Instancias | Papel |
|---|---:|---|
| `create metal sonic` | 4 | disparadores |
| `Destroy Metal Sonic` | 2 | apagan los disparadores |
| `metalsonicthro`, `metalbomb`, `bombexplode` | 1 lógico | persecución y bomba |
| `metalsonicattackbegin`, `metal attack!` | 1 | embestida |

Eventos #109–#140, #296, #297, #313–#318, #2731, #2734.

- Disparador: Metal entra (`x + 2`, `y + 1` por tick, 200 ticks, sonido `dash`).
- Se coloca: `x − 1` por tick 70 ticks; a los 40 más suelta la bomba (`Something is falling`).
- Bomba: `vy = −3`, +0.2 hasta 10, `y += vy / 2`, `x − 1`, gira acelerando hasta 8°/tick.
- Al tocar terreno: sacudida 150, sonido `S3K_4E`, 5 restos (`bossmash 11`), onda `bombexplode`.
- La onda lanza al jugador: `vy = −10` y marca truco.
- Metal se va (`x − 4`) y sale a los 80 ticks.
- Embestida (#297, #313–#318): `metal attack!` avanza 8 px/tick por la altura de la vista + 50; si toca al jugador en tabla, caída.
- No tiene golpes ni puntos: no se le puede dañar.

## Secretos, anillos, letrero, cápsula (ya portados)

`Active 28` = anillo gigante (`giant_ring.gd`); `Active 41` = letrero (`signpost.gd`); `Active 43`–`47` = cápsula (`capsule.gd`); `Lamp Post`, anillos, monitores (incluido el de pluma, ya en `monitor.gd`), resortes, `Hazard_Spikes_Up 3`, `LayerChange_*`, `Gimmick_HangingIdle_Sensor` (18 / 6). Sin cambios de regla que se hayan visto.

## Decoración y contenido sin eventos

No los nombra ningún evento (no hay que portar lógica; dibujarlos según el layout o ignorarlos):

- A1: `Active 8`, `10`–`15`, `17`, `43`, `49`, `55`, `58`–`63`, `67`–`69`, `84`, `86`–`96`, `icer2`.
- A2: `Active 10`–`15`, `17`, `25`, `60`, `61`, `76`–`79`, `82`–`84`, `87`, `Active object 3`, `5`, `icer2`.
- `Gimmick_Teleporter_Orb01`, `Boss_MechaSonic`, `Boss Cannon L/R`: fuera del recorrido o restos de otra zona.

`icer2` no tiene eventos propios, pero puede ser uno de los emisores de hielo (SIN CONFIRMAR).

## Contenido muerto

`Fly bot` (con su bala `Active object 27`) y `Active object 19` tienen reglas completas (A1 #1838–#1875) pero ninguna instancia dentro del frame y nada las crea. No portar.

## SIN CONFIRMAR (resumen)

- Tipo de movimiento de Fusion de soplos, proyectiles de cangrejo y balas de pinzas; la conversión `n / 8` es ESTIMADA.
- Padre de los `Create` de `icesblow1`/`iceblow2`.
- Daño del carámbano.
- Instante de arranque de la tabla y pérdida de anillos al caer.
- Animaciones de cada objeto: solo se conocen los números que los eventos cambian; fotogramas y velocidad están en los datos del objeto, sin extraer.
- Puntos por golpe a los jefes: no hay acción de puntos en sus eventos.
