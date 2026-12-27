# Desert Dash: guía de los dos actos (T420 / A431)

Acto 1 = frame 15 del `.mfa` (2715 eventos). Acto 2 = frame 16 (2630 eventos). `A1 #n` / `A2 #n` es el número de evento del volcado de ese acto (`.scratch/dd/ev15.txt` y `ev16.txt`). Los conteos salen de `frame15.json` y `frame16.json` (total / dentro del frame). El detalle de cada familia y de los jefes va en otra guía.

## Cómo leer los datos

- Unidades: posiciones en píxeles del frame. Los sumandos por evento (`X + 1`, `vy + 0.15`) son px/tick exactos.
- Bandera «on/off» de objeto: condiciones `-25`/`-24` y acciones `35`/`36`. «Letra» (`A`, `B`…) = variable alterable.
- Variables del jugador: `vx`/`vy` = `Player_MovementValues` B y G; estado = M; en suelo = L = 1; Super = `Player_Others` A = 1; personaje = `G(1:B)` (0 Sonic, 1 Tails, 2 Knuckles); acto = `EvenMoreValues!` H.
- Semitransparencia de Fusion (`code=39`, `0..128`): `0` opaco, `128` invisible; alfa = `(128 − n) / 128`.
- **Nota:** `docs/eventos/wood-works-objetos.md` no existe en este worktree; las comparaciones de objetos se hacen contra `port/engine/simulation/objects/` y `port/levels/peak_panic/`.

## 1. Datos por acto

| Dato | Acto 1 | Acto 2 | Eventos / fuente |
|---|---|---|---|
| Tamaño del frame | 15000 × 4000 | 15000 × 4000 | `frame15/16.json` |
| Color de fondo | (127, 127, 127) | (127, 127, 127) | `frame15/16.json` |
| Inicio de Sonic y Tails | (319, 818) | (269, 816) | marcador + 16 px: A1 #518–#519; A2 #341–#342 |
| Inicio de Knuckles | (289, 818) | (299, 816) | marcador + 16 px: A1 #520; A2 #343 |
| Nivel de agua (`Master_Level` B) | 3500 (borra agua si A = 0) | 3500 (borra agua si A = 0) | A1 #4, #441; A2 #4, #264 |
| Límite de cámara | todo el frame (ancho − 1, alto − 1) | igual | A1 #444; A2 #267 |
| Cámara de jefe: activación / mínimo | x 9604 / 9873 (y ≈ 1507) | x 11415 / 11684 (y ≈ 2706); `… 2` en (11476, 2738) | marcadores `Activate boss camera` |
| Postes (`Lamp Post`) | 3 dentro (1466, 1900), (9539, 1520), (14875, 1417) + 1 plantilla | 4 dentro (6372, 3007), (7462, 1671), (10824, 2657), (14875, 1417) + 1 plantilla | `frame15/16.json` |
| Anillos sueltos (`Object_Ring`) | 155 (145 dentro) | 232 (222 dentro) | `frame15/16.json` |
| Monitores de 10 anillos | 24 (23 dentro) | 20 (19 dentro) | `frame15/16.json` |
| Anillos gigantes (`Active 28`) | 3 dentro: (3079, 57), (5124, 296), (8093, 575); ids 18–20 | 3 (2 dentro): (1692, 333), (5644, 2625), (10746, −58); ids 21–23 | A1 #2247–#2255; A2 #2072–#2080 |
| Música de acto | `Desert Dash Act 1` (vol. 90) | `Desert Dash Act 2` (vol. 60) | A1 #2144; A2 #1968 |
| Música de jefe | Sub-jefe `Fang Boss 2` (vol. 95); final `VS Metal Sonic` (vol. 60/70) | Final `boss` (vol. 60/70) | A1 #266, #2148, #2276, #2381; A2 #1972, #2101 |
| Sub-jefe | Rexon (`Active 80` + `RexonValues`/`RexonHead`/`RexonBody1–5`), 6 golpes (`AltVal E = 6`). Marcador `fangstart` (6988, 2199) / `fangboss` (7182, 2176) | — | A1 #112–#118, #255–#270 |
| Jefe final | `Active 64` en (9877, 1265) + `Dashsonic` (Metal Sonic), 8 golpes (`AltVal O = 8`) | `Active 64` en (11811, 2420) + `bossmiddle`/`bossgun*`/`bossleg*`/`laser*`, 8 golpes (`AltVal O = 8`) | A1 #2277, #2368–#2377; A2 #2102, #2103–#2137 |
| Fin de acto | Letrero `Active 41` (exige `H == 1`), bonos y salto a `frame(16)` | `Active 41` exige `H == 1` (muerto en A2); `Storyboard next frame` en `G == 150` | A1 #2381, #2463; A2 #2287, #2373 |

- Otros saltos de frame: pausa/salir `frame(32)` (A1 #27, A2 #27), tiempo de muerte `frame(0)` (A1 #898, A2 #721), game over `frame(2)` (A1 #2260, A2 #2085).
- Las muestras nombradas en A1 y A2 ya están todas registradas en `port/assets/audio/audio.json` (0 faltantes por nombre exacto).
- Posición de `Active 41` (letrero) y uso exacto de cápsula (`Active 44`, 1 instancia en cada acto): **SIN CONFIRMAR** en cuál termina el Acto 2.
- Los marcadores `Active 31`–`33` (ids de anillos gigantes) están fuera del frame en ambos actos.

## 2. Luces e interruptores del Acto 2 (original)

El oscurecimiento se hace con una capa negra a pantalla completa reutilizando el objeto `Boss Destroy 2` (capa 5 GUI, enviado al fondo de su capa con `code=58` y semitransparencia `code=39` = su `AltVal A`, A2 #135). Posición inicial en el frame: `(−11, −24)`.

**Interruptores `switch 2` (14 instancias en A2, todas dentro del frame):**

| # | x | y | # | x | y | # | x | y |
|---|---|---|---|---|---|---|---|---|
| 1 | 334 | 820 | 6 | 3696 | 1050 | 11 | 7967 | 1420 |
| 2 | 1692 | 394 | 7 | 3124 | 1726 | 12 | 8566 | 1242 |
| 3 | 835 | 1901 | 8 | 5232 | 1734 | 13 | 9078 | 3030 |
| 4 | 2996 | 2619 | 9 | 5135 | 2768 | 14 | 11108 | 2721 |
| 5 | 2747 | 1534 | 10 | 6414 | 3007 | | | |

- **Qué hace cada `switch 2` (A2 #116–#121):** al pisarlo en el suelo (`Player_SensorSlopes` toca `switch 2` y `L == 1`), enciende su bandera 1, pasa a `animation(1)` y, una sola vez por pisada, reproduce `Blip` y pone `ExtraValues O = 0` (reinicia las luces). Al salir de él o estar en el aire (`L == 0`), apaga la bandera 1 y vuelve a `animation(0)`. **Todos hacen exactamente lo mismo** (no están ligados a puertas).
- **Otros interruptores en A2:** `switch` (1 instancia en `(8426, −58)`, fuera del frame; A2 #108 le activa la bandera 2 al golpearlo `Active 2`, crea `Active 8` en `(8690, 1079)`, suena `Impact1` + `Blip` y apaga bandera 0 de `Active 11`). `switchdoor1` `(8458, −147)` y `switchdoor 2` `(8588, −155)` están fuera del frame. `switchdoor 3` `(11430, 1979)` está dentro del frame pero no tiene eventos en `ev16.txt`.
- **Temporizador de luces `ExtraValues O` (60 ticks/s):**
  - Al iniciar el frame vale `900` (15 s ya transcurridos; A2 #124).
  - Mientras `O < 1800`, suma `+1`/tick (A2 #122).
  - Mientras Super (`Player_Others A == 1`), resta `2`/tick (A2 #123).
- **Cómo se apagan y qué se ve a oscuras (A2 #125–#129, #135):**

| Fase | Condición | `Boss Destroy 2` A (destino) | Velocidad | Alfa aprox. `(128−A)/128` | Qué se ve |
|---|---|---|---|---|---|
| Luz total | `G225` activo (jefe final, A2 #2101) o `O < 900` (0–15 s) | `128` | `+4`/tick | 0% | Escena normal |
| Penumbra | `900 ≤ O < 1800` (15–30 s) | `80` | `±4`/tick | 37,5% | Velo gris/negro medio |
| Oscuridad | `O ≥ 1800` (≥ 30 s) y `G225` inactivo | `30` | `−4`/tick | 76,6% | Muy oscuro, pero sigue viéndose silueta/fondo (no negro puro) |

- **Enemigo a oscuras (A2 #130–#134):** mientras `O < 1800`, `batL` A vale `0`. Cuando `O ≥ 1800`, `batL` A suma `+1`/tick; al pasar de `300` (5 s) con `O == 1800`, reinicia `batL` A, elige `batL` B = `Random(2) + 1` y, si `G225` está inactivo, crea `Butterfly` en `(0, 14)` o `(0, 13)`. Qué sprite usa `Butterfly` en Desert Dash: **SIN CONFIRMAR**.
- En la transición desde el arranque (`O = 900`) hasta `O = 1800` pasan 900 ticks (15 s); desde pisar un `switch 2` (`O = 0`) hasta oscuridad total pasan 1800 ticks (30 s), más ~12 ticks para bajar de `A = 80` a `A = 30`.

## 3. Fondo y parallax

Factor horizontal = variable `D` de cada pieza (`1` = pegada al nivel). `G` = desplazamiento propio por tick. `E = 1` en todas las piezas.

**Acto 1** (A1 #436; sin objetos `hp1.*` en `frame15.json`):

| Pieza `Level_Parallax_Piece` | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| D | 1 | 0.92 | 0.83 | 0.73 | 0.97 | 0.99 | 0.92 | 0.83 | 0.83 | 0.68 | 0.62 | 0.55 | 0.96 (G −0.2) | 0.96 (G −0.4) |

**Acto 2** (A2 #259):

| Pieza `Level_Parallax_Piece` | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|
| D | 1 | 0.92 | 0.83 | 0.73 | 0.68 | 0.62 | 0.55 | 0.96 (G −0.2) | 0.96 (G −0.4) |

Interior en A2 (`hp1.*`): `hp1.1` = 0.80, `hp1.2` = 0.90, `hp1.3` = 0.85, `hp1.4` = 0.95 (todas `F = 0`, `G = 0`). Además, cuando `background == 1`, `hp1.3` suma `Z + 1` y `Y + 5` hasta `Z > 47` y vuelve a `0` (A2 #2467–#2468).

**Cambio exterior ↔ interior:**
- **Acto 1 (A1 #2555–#2558):** tocar `outside` pone `background = 0` (muestra piezas `0–3, 15, 16`, oculta `6–11`, `Rotate Block` animación 0); tocar `inside` pone `background = 1` (muestra `6–11`, oculta `0–3, 15, 16`, `Rotate Block` animación 1). En A1 también existen `Active 13`/`Active 15` que escriben `background = 0`/`1` (A1 #323–#324). Solo 1 `inside` está dentro del frame `(9538, 1459)`; las 2 `outside` están fuera.
- **Acto 2 (A2 #2465–#2470):** tocar `outside` pone `background = 0` (muestra `Level_Parallax_Piece 0–3, 15, 16`, oculta `hp1.1–hp1.4`); tocar `inside` pone `background = 1` (invierte). **Todas** las instancias de `outside` y `inside` en A2 están fuera del frame (ver defectos).

## 4. Familias de objetos

Conteos: `total (dentro del frame)`.

| Familia / mecánica | Objetos que la forman | A1 | A2 | Eventos | ¿Ya portado / parecido? |
|---|---|---|---|---|---|
| Arenas movedizas | `Quicksand` | 42 (42) | 6 (6) | A1 #789–#790, #1506–#1508; A2 #612–#613, #1330–#1332 | Nuevo (no en `objects/` ni `peak_panic/`) |
| Aceite / charcos | `Oil Ocean`, `oilval` | 25+1 (25+0) | 21+1 (21+0) | A1 #86, #97–#107, #278–#286; A2 #62–#70 | Nuevo |
| Tuberías de aceite | `oiltube`, `tubeleft 1–4`, `tubeout`, `tubedown` | 17 (17) | 22 (22) | A1 #288–#303; A2 #72–#91 | Parecido a `port/engine/simulation/objects/gimmicks/roll_tunnel.gd` (tubería guiada) |
| Tuberías verticales | `tubeupbegin/2`, `tubedownbegin/2`, `uppipecover`, `downpipecover` | 42 (42) | 36 (36) | A1 #1807–#1817; A2 #1631–#1641 | Parecido a `roll_tunnel.gd` (lanzadera vertical) |
| Soportes de rizo | `loopbr`, `loopbr 2` | 4+2 (4+2) | 1+6 (1+6) | sin eventos propios (sólidos) | Parecido a `layer_switcher.gd` (junto a `LayerChange_Switch`) |
| Badnik mosquito | `moskito` | 21 (21) | 25 (25) | A1 #1847–#1860; A2 #1671–#1684 | Nuevo (patrón aéreo como `buzzbomber.gd`) |
| Badnik avispa | `Robo-wasp`, `Waspbullet` | 5+2 (5+1) | 5+2 (5+1) | A1 #1863–#1891; A2 #1687–#1715 | Parecido a `badniks/buzzbomber.gd` + `badnik_projectile.gd` |
| Badnik cocodrilo | `crocodile` | 2 (2) | 0 | A1 #1827–#1844 | Nuevo |
| Cangrejo fuego/hielo | `Active object 4`, `crabfire`, `crabice` | 1+3+3 (0+1+1) | 1+3+3 (0+1+1) | A1 #2023–#2033; A2 #1847–#1857 | Ya portado: `badniks/fire_ice_crab.gd` |
| Badnik volador con bomba | `Fly bot`, `Active object 27` | 1+2 (0+1) | 1+2 (0+1) | A1 #1976–#1990; A2 #1800–#1814 | Nuevo (contenido muerto fuera del frame) |
| Interruptores y puertas | `switch`, `switch 2`, `switchdoor1`, `switchdoor 2`, `switchdoor 3` | 1+1+1+1+0 (0+1+0+1+0) | 1+14+1+1+1 (0+14+0+0+1) | A1 #319–#340; A2 #108, #116–#121 | Nuevo (en A1 abre puerta; en A2 reinicia luces) |
| Luces y oscuridad (A2) | `Boss Destroy 2`, `ExtraValues` (O), `batL`, `batR`, `Butterfly` | — | 1+1+1+1 (0 dentro) | A2 #122–#135 | Nuevo |
| Puente derrumbable + pincho | `collapsebridge`, `Spike`, `d1`, `d2` | 1+1+2+2 (0+0+1+1) | 1+1+2+2 (0+0+1+1) | A1 #2564–#2571; A2 #2476–#2483 | Parecido a `peak_panic/common/objects/collapsing_bridge.gd` (y `gimmicks/crumbling_block.gd`) |
| Sub-jefe Rexon (A1) | `Active 80`, `RexonValues`, `RexonHead`, `RexonBody1–5`, `RexonFire*`, `rexonoil*`, `Active 103`, `Active 85/86`, `Bomb*` | presente | 0 | A1 #112–#155, #255–#270 | Nuevo (ver guía de jefes) |
| Jefe final A1 (Metal Sonic) | `Active 64`, `Dashsonic`, `Boss Cannon L/R`, `Fire Ball`, `laser*`, `throw1/2`, `metalsonicvalues` | presente | — | A1 #2274–#2379 | Parecido a `peak_panic/act_2/boss/metal_sonic.gd` |
| Jefe final A2 (Walker) | `Active 64`, `bossmiddle`, `bossgun*`, `bossleg*`, `bossmash*`, `laser*` | — | presente | A2 #2098–#2137+ | Nuevo (ver guía de jefes) |

- `Active object 19`: 2 instancias fuera del frame en ambos actos (`(−47, 1054)`, `(1311, −130)`); sin uso en juego.
- `ZoneSkipDebug`: 1 instancia dentro en cada acto, oculta en A1 #4 y A2 #4 (código de prueba, no se porta).

## 5. Defectos del original (regla 11b)

| # | Acto | Dónde | Defecto | Corrección propuesta |
|---|---|---|---|---|
| 1 | 2 | A2 #2287 | El letrero `Active 41` exige `EvenMoreValues! H == 1` en el Acto 2: evento muerto. | Terminar por cápsula o jefe sin depender de `H == 1`. Orquestador. |
| 2 | 1, 2 | A1 #2463; A2 #2373 | A1 salta a `frame(16)` fijo; A2 usa `Storyboard next frame` (`code=0`). | Unificar transiciones del port. Obvia. |
| 3 | 2 | `Active 28` (10746, −58) | Anillo gigante fuera del frame (más `Active 31`–`33` fuera en ambos actos). | Zuy: recolocar u omitir. |
| 4 | 1, 2 | `Secret Sensor` (2007, −440) | Sensor secreto por encima del frame en ambos actos (A1 #2482, A2 #2392). | Zuy: omitir o recolocar. |
| 5 | 1, 2 | `collapsebridge`, `Spike`, `Active object 4`, `Active object 19`, `Fly bot`, `switch`, `switchdoor1` | 0 instancias dentro del frame en ambos actos, aunque conservan eventos (p. ej. A1 #2564–#2571, A2 #2476–#2483, A1 #1976–#1984). | No portar en esta zona salvo confirmación visual. Orquestador. |
| 6 | 2 | `switchdoor 2` (8588, −155); `switchdoor 3` (11430, 1979) | `switchdoor 2` está fuera del frame; `switchdoor 3` está dentro pero no tiene ningún evento en `ev16.txt`. | Revisar en mapa si `switchdoor 3` es decorado o falta lógica. Zuy. |
| 7 | 2 | `batR` (259, −12) | Fuera del frame y sin eventos en `ev16.txt`. | No portar. Obvia. |
| 8 | 2 | `outside`, `inside` | En A2 todas las instancias están fuera del frame (`(5252, −145)`, `(−128, 1223)`, `(5130, −146)`, `(−82, 1218)`): A2 #2469–#2470 nunca se disparan. En A1 las 2 `outside` están fuera. | Revisar en mapa si el Acto 2 debe arrancar en interior o exterior. Zuy. |
| 9 | 2 | `hp1.3` (0, −240) | Pieza de fondo interior fuera de posición en Y, pero A2 #2467–#2468 la animan si `background == 1`. | Ajustar solo si se usa fondo interior. |
| 10 | 2 | A2 #123, #132 | Con Super, `ExtraValues O` resta 2/tick sin cota inferior; además #132 exige `O == 1800` exacto para spawnear `Butterfly` en `(0, 14)`/`(0, 13)` (A2 #133–#134). | Acotar `O >= 0` y revisar posición de spawn. |
| 11 | 1, 2 | A1 #4, #441; A2 #4, #264 | Fija `Master_Level B = 3500`, pero destruye `General_Water` y `General_Water_Horizon` cuando `A == 0`. | Confirmar si la zona lleva agua o no. Orquestador. |
| 12 | 1, 2 | `oilval` + `oiltube` | En A2 #72–#91 se añade `tubedown` (3 instancias) y `tubeleft 4` cambia el enrutado respecto a A1 #288–#303. | Documentar cada acto según sus eventos; sin unificar a ciegas. |
