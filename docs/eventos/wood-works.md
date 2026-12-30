# Wood Works: guía de los dos actos (T408 / A418)

Acto 1 = frame 13 del `.mfa` (2604 eventos). Acto 2 = frame 14 (2810 eventos). `#n` es el número de evento del volcado de ese acto (`A1 #n`, `A2 #n`). Los datos de posición salen de `frame13.json` y `frame14.json`. El detalle de los jefes y de cada familia de objetos va en otra guía.

## Cómo leer los datos

- Unidades: posiciones en píxeles del frame. Los sumandos por evento (`X + 2`, `AltVal(1:B) ± 0.42`) son px/tick exactos.
- En los objetos, bandera «on/off» = condiciones `-25`/`-24` y acciones `35`/`36`. «Letra» (`A`, `B`…) = variable alterable.
- Variables del jugador usadas abajo: `vx`/`vy` = `Player_MovementValues` B y G; estado = M; en suelo = L = 1; daño = R (1 = golpe, 2 = muerte); personaje = `GlobalVal(1:B)` (0 Sonic, 1 Tails, 2 Knuckles). Nivel de agua = `Master_Level.B`.

## 1. Datos por acto

| Dato | Acto 1 | Acto 2 | Eventos / origen |
|---|---|---|---|
| Tamaño del frame | 15000 × 2500 | 15000 × 2500 | `frame13/14.json` |
| Color de fondo | (60, 179, 113) | (210, 180, 140) | `frame13/14.json` |
| Inicio de Sonic y Tails | (294, 1578) | (129, 1729) | marcador + 16 px: A1 #310–#311; A2 #485–#486 |
| Inicio de Knuckles | (324, 1578) | (109, 1729) | marcador + 16 px: A1 #312; A2 #487 |
| Límites de cámara | todo el frame; sujeción a `Activate boss camera min` al activarse el jefe | igual | A1 #1937–#1941, #2133–#2139; A2 #2119 |
| Cámara de jefe: activación / mínimo | x 13956 (y 650) / x 14225 (y 649) | x 13077 (y 1834) / x 13321 (y 1833); `min 2` en (13403, 1607) | marcadores `Activate boss camera` y `… min` |
| Postes (`Lamp Post`) | 3 en el frame: (5603, 1837), (7383, 683), (13833, 666) + 2 fuera | 3 en el frame: (11190, 623), (12829, 1850), (14540, 1157) + 1 fuera | `frame13/14.json` |
| Anillos sueltos (`Object_Ring`) | 218 total (209 dentro del frame) | 188 total (178 dentro del frame) | `frame13/14.json` |
| Anillos gigantes (`Active 28`) | 3 (2 dentro: 6255, 1435 y 9270, 601; 1 fuera: 2081, −91), ids 51–53 | 3 (1 dentro: 3908, 110; 2 fuera: 11607, −47 y 9787, −282), ids 15–17 | A1 #2118–#2120; A2 #2299–#2301 |
| Música de acto | `Wood Works Act 1` | `Wood Works Act 2` | A1 #1995; A2 #2176 |
| Música de sub-jefe / jefe | `boss` (jefe final) | `Fang Boss 1` (sub-jefe) y `boss` (jefe final) | A1 #1999, #2140; A2 #263, #2180, #2321 |
| Fin de acto / salto de frame | Cápsula `Active 44` en (14557, 585); `frame(15)` en `G == 150` | Cápsula `Active 44` en (13670, 1770); `frame(7)` en `G == 150` | A1 #2290; A2 #2495 |
| Sub-jefe Fang (`Active 98` / `fangboss`) | no hay | `Active 98` en (10712, 679), `fangboss` en (10622, 558), 8 golpes (`AltVal(7:H) = 8`) | A2 #201, #219 |
| Jefe final Eggman (`Active 64`) | (14227, 398), 6 golpes (`AltVal(14:O) = 6`) | (13410, 1560), 8 golpes (`AltVal(14:O) = 8`) | A1 #2142; A2 #2323 |

- En ambos actos el destino real de `frame(15)` (A1 #2290) y `frame(7)` (A2 #2495) queda **SIN CONFIRMAR** (los índices de Fusion no siempre coinciden con el número de frame).
- **Audio que falta extraer** (no aparece en `port/assets/audio/audio.json`): `Wood Works Act 1`, `Wood Works Act 2`, `Arrow Launch`, `Arrow Land`, `Launched`. Ya están presentes `Fang Boss 1`, `boss` y `Something is falling`.
- **Sensor secreto (`Secret Sensor`):** A1 (2056, −443), A2 (2007, −440), ambos fuera del frame; reproducen `54` y marcan `'s' = 1` en el INI (A1 #2312; A2 #2517).

## 2. Agua

La superficie y el cuerpo usan `General_Water_Horizon` y `General_Water` (A1 #1963–#1964, #2507–#2508; A2 #2144–#2145). La cuenta de ahogo empieza en 1280 (muestra dígito 5 y reproduce `drown`; A1 #1966–#1983, A2 #2147–#2164). La gravedad/salto del agua se conmuta contra `Master_Level.B` en A1 #2529–#2530 y A2 #2733–#2734.

### Niveles y cambios de agua

**Acto 1 (2 cambios sobre el nivel inicial):**

| Momento | Evento | Disparo y posición | Nivel (`Master_Level.B`) | Velocidad |
|---|---|---|---|---|
| Inicio | A1 #6 | `waterrise` flag 1 off y `waterlower` flag 1 off | 1907 | fijo |
| Cambio 1 (subida) | A1 #1604, #5 | Jugador toca `waterrise` en (6078, 1775) → flag 1 on (también muestra `Active 86` y apaga su flag 0) | baja `Master_Level.B` (sube el agua) hasta 1200 | 1 px/tick |
| Cambio 2 (bajada) | A1 #1603, #4 | `waterlower` en (7358, 608) queda a `X < player.X - 50` → flag 1 on | 2142 | instantáneo |

**Acto 2 (8 reglas sobre `Master_Level.B` / cámara):**

| Momento | Evento | Disparo y posición | Nivel (`Master_Level.B`) | Velocidad |
|---|---|---|---|---|
| Inicio (`x < 10800`) | A2 #9 | `waterrise` flag 1 off y `waterlower` flag 1 off | 2455 | fijo |
| Subida + ascensor | A2 #1781, #7 | `waterrise` en (10204, 2337) a `X < player.X - 50` → flag 1 on (`x < 10800`) | sube hasta 739 y mueve `liftchamber` (`Y - 1`) | 1 px/tick |
| Compensación de cámara al subir | A2 #6, #8 | Mientras `waterrise` flag 1 on y `liftchamber.Y > 780`, suma `waterrise.A` hasta 60; al llegar a `<= 780` la baja a 0 | se resta a la Y de cámara (A2 #2119) | ±2 px/tick |
| Corte de compensación | A2 #291 | `player.X > 10800` | `waterrise.A = 0` | instantáneo |
| Bajada por `waterlower` | A2 #1780, #5 | `waterlower` en (11417, −117) a `X < player.X - 50` y `x < 10800`, `Active 64` flag 0 off | 2455 | instantáneo (ver defecto 2) |
| Tramo previo al jefe | A2 #4 | `player.X > 11449` fuera del grupo del jefe (G231) | 2455 | instantáneo |
| Jefe: subida | A2 #2335 | `Active 64` vivo, `120 < S < 1400`, `boss.Y < tope_vista + 155` y `B > 1700` | sube hasta 1700 | 1 px/tick |
| Jefe: bajada | A2 #2337 | `Active 64` vivo, `S > 1400` y `B < 1876` | baja hasta 1876 | 1 px/tick |
| Jefe: subida baja | A2 #2338 | `Active 64` vivo, `S < 120` y `B > 1876` | sube hasta 1876 | 1 px/tick |
| Jefe derrotado | A2 #2336 | `Active 64` con `O == 0` y `B < 1876` | baja hasta 1876 | 1 px/tick |

- Además, en el jefe del Acto 2 se generan burbujas `bossbubble` en (13843, 1530) cuando `Master_Level.B <= 1700` (A2 #2349, #2353) y se destruyen al subir por encima de `Master_Level.B` (A2 #2352).

### Plataformas que suben con el agua y chorros que alzan al jugador

1. **Plataformas que suben con el agua:** `liftchamber` en el Acto 2 — 2 instancias en (10155, 2446) y (10271, 2446). En A2 #7 suben a `Y - 1` a la par que el agua baja `Master_Level.B` hasta 739. Aplastar al jugador bajo ellas mata (`R = 2`, A2 #189). Además generan polvo `Effects_Dust01` bajo la superficie cuando cruzan el agua (A2 #190–#191). En el Acto 1 no hay `liftchamber`.
2. **Toboganes/corrientes de agua con salto al final:** `Rushing water` (derecha), `Rushing water 2` (izquierda), `WaterslideLeftEnd` y `WaterSlideRightEnd` (A1 #1610–#1619; A2 #1787–#1796). Mientras `vy >= 0`, aceleran `vx` en ±0.42 px/tick hacia ±4 (tope ±6 si ya se iba rápido) y ponen animación 9. Al llegar al extremo (`WaterslideLeftEnd` / `WaterSlideRightEnd`) lanzan al jugador con `vx = ±4`, **`vy = -4`** y en el aire (`L = 0`).
3. **Chorros que alzan al jugador (`Active 55`):** 9 instancias en A1 y 4 en A2 (3 dentro del frame). Al solapar `Player_CharacterSensor` con `Active 55`, ponen `vy = -5`, `anim = 112` y estado `M = 0` (A1 #87; A2 #92). **SIN CONFIRMAR** por el volcado si `Active 55` es visualmente un chorro o un rebote/ventilador (el nombre es genérico; hay 9 en A1: x 205, 247, 580, 1803, 2707, 4302, 4941, 11683, 13203; y 3 dentro del frame en A2: x 6816, 6881, 8405).

## 3. Fondo y parallax

Factor = variable `D` de cada pieza (1 = pegada al nivel). `G` = desplazamiento propio por tick.

**Acto 1** (A1 #228):

| Pieza | 0 | 1 | 2 | 3 | 4 | 15 | 16 |
|---|---|---|---|---|---|---|---|
| `Level_Parallax_Piece` (`D`) | 0.99 | 0.93 | 0.86 | 0.79 | 0.72 | 0.96 (`G -0.2`) | 0.96 (`G -0.4`) |

Interior: `hp1.1` = 0.80, `hp1.2` = 0.90, `hp1.3` = 0.85, `hp1.4` = 0.95 (todas `G = 0`). `hp1.3` avanza `Z + 1` y `Y + 5` con `background == 1` y reinicia al pasar `Z > 47` (A1 #2429–#2430).

**Acto 2** (A2 #402–#403):

| Pieza | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|
| `Level_Parallax_Piece` (`D`) | 1.00 | 0.92 | 0.83 | 0.73 | 0.96 (`G -0.2`) | 0.98 (`G -0.1`) | 1.00 | 0.96 (`G -0.2`) | 0.96 (`G -0.4`) |

Interior: `hp1.1` = 0.80, `hp1.2` = 0.90, `hp1.4` = 0.95 (todas `G = 0`; no se inicializa `hp1.3` en A2 #403 aunque existe fuera del frame).

**Cambio exterior ↔ interior:** tocar `outside` pone `background = 0` (muestra `Level_Parallax_Piece*`, oculta `hp1.*`, `Rotate Block` animación 0); tocar `inside` pone `background = 1` (al revés, `Rotate Block` animación 1) (A1 #2427–#2428, #2431–#2432; A2 #2626–#2630). En A2, el modo exterior distingue `Ini 'stats'/'aspect'` == 1 (muestra `Piece0`, oculta `Piece 6`) vs == 0 (al revés) (A2 #2626–#2627).

## 4. Familias de objetos

Conteos = total (dentro del frame). La columna «Similar ya portado» indica el archivo de referencia más cercano.

| Familia / mecánica | Objetos que la forman | A1 | A2 | Eventos principales | Similar ya portado |
|---|---|---|---|---|---|
| Cintas transportadoras | `ConveyerRight`, `ConveyerLeft`, `ConveyerRight 2` (jefe A2) | 18 (17) / 7 (7) / 0 | 12 (11) / 10 (10) / 1 (1) | A1 #1428–#1429; A2 #1603–#1604, #2341–#2342 (±2 px/tick) | nuevo (sin cinta en `gimmicks/`) |
| Ruedas giratorias | `spinwheelright`, `spinwheelleft`, `spinwheelright 2`, `spinwheelrleft 2` | 11 (11) / 1 (1) / 0 / 0 | 4 (4) / 1 (0) / 4 (4) / 1 (0) | A1 #102–#123; A2 #40–#66 | `gimmicks/rotate_wheel.gd` |
| Agarres que suben y bajan | `Active 4` (imagen 146) sobre `Start Hang Down 50 Cos/Sin`, `100 Cos/Sin`; barras `Backdrop 71`/`73` | 14 marcadores | 7 marcadores | A1 #2074–#2087 (crear y mover), #1376, #1315, #810 (colgarse) | `gimmicks/hang_bar.gd`; `wood_works/common/objects/moving_hang_grip.gd` |
| Suelo atravesable por ángulo | `anglethroughground`, `Active 69` | 5 (5) / 1 (1) | 4 (4) / 2 (2) | A1 #88–#92; A2 #93–#95 | nuevo |
| Puertas verticales | `door`, `door 2` (jefe A2) | 10 (10) / 0 | 7 (3) / 1 (0) | A1 #1602, #1605–#1606; A2 #288 | `gimmicks/moving_block.gd` (parcial) |
| Disparadores de flechas | `arrowleft`, `arrowright`, `arrowleftmask`, `arrowrightmask`, `arrowrightspawn`, `arrowrightspawn 2` | 2 (1)/2 (1)/3 (2)/3 (3)/3 (3)/3 (2) | 2 (1)/2 (1)/2 (2)/2 (2)/2 (2)/2 (2) | A1 #124–#165; A2 #97–#138 | nuevo (flechas y spawners) |
| Sierras y cuchillas | `movingdown`, `movingup`, `movingsawdown`, `movingsawup`, `razor1`, `razor 2`, `razorleft`, `razorright` | 14/10/5/4/5/4/0/0 (todas dentro) | 10/5/3/2/7/1/4/3 (todas dentro) | A1 #94–#101; A2 #180–#186 | `gimmicks/spikes.gd` / `spiked_ram.gd` (solo daño) |
| Toboganes de agua y chorros | `Rushing water`, `Rushing water 2`, `WaterslideLeftEnd`, `WaterSlideRightEnd`, `Active 55` | 9 (9)/4 (4)/2 (2)/4 (4)/9 (9) | 19 (18)/10 (9)/5 (4)/9 (8)/4 (3) | A1 #87, #1610–#1619; A2 #92, #1787–#1796 | nuevo (ver `gimmicks/spring.gd` solo para impulso) |
| Cascadas y salpicaduras | `Waterfall`, `Waterfall 3`, `Splashback`, `Splashback 2` | 59 (57)/39 (36)/13 (13)/4 (4) | 112 (94)/56 (51)/11 (10)/1 (1) | sin eventos propios (decoración) | nuevo (solo dibujo) |
| Plataforma inclinable | `specialplatform` | 0 | 18 (18) | A2 #67–#90 (báscula con ángulo ±90°) | nuevo |
| Ascensor de agua | `liftchamber` | 0 | 2 (2) | A2 #6–#8, #189–#191 | `gimmicks/moving_block.gd` (parcial) |
| Tubos curvos | `tubeupleft`, `tubeupleft 2`, `tubeupleft 3` | 0 | 1 (1)/2 (2)/2 (2) | A2 #139–#146, #2735 | `gimmicks/roll_tunnel.gd` (parcial) |
| Badnik `sawfly` / `tinysaw` | `sawfly`, `tinysaw` | 4 (4) / 1 (1) | 6 (6) / 1 (1) | A1 #1627–#1646; A2 #1804–#1823 | `badniks/buzzbomber.gd` (base voladora) |
| Badnik `flybot` | `flybot` | 7 (7) | 9 (8) | A1 #1762–#1785; A2 #1943–#1966 | `badniks/buzzbomber.gd` (base voladora) |
| Badnik `wheelbotR 2`/`3` | `wheelbotR 2`, `wheelbotR 3` | 7 (7) / 7 (7) | 6 (6) / 6 (6) | A1 #1662–#1700; A2 #1824–#1862 | `badniks/motobug.gd` (base terrestre) |
| Badnik `worm` | `worm`, `wormglownew` | 7 (7) / 3 (1) | 6 (6) / 2 (1) | A1 #1673–#1686; A2 #1835–#1848 | nuevo |
| Badnik `monkeypos` | `monkeypos`, `monkeytits`, `armleft 1–3`, `armright 1–3` | 9 (9) + 1 (0) + brazos (0) | 6 (6) + 1 (0) + brazos (0) | A1 #1740–#1761; A2 #1863–#1884 | nuevo (mono con brazos articulados) |
| Generador de peces | `FishSpawn`, `Fishspawn kill`, `Active object 29` | 6 (4) / 2 (1) / 5 (5) | 3 (1) / 1 (1) / 1 (0) | A1 #2380–#2388; A2 #2579–#2587 | nuevo |
| Cangrejo de fuego/hielo | `crabfire`, `crabice` | 3 (1) / 3 (1) | 3 (1) / 2 (0) | A1 #1857–#1886; A2 #2038–#2067 | `badniks/fire_ice_crab.gd` |
| Objetos de Peaks/FF en reposo | `spikebot`, `Wheelbot`, `Fly bot`, `Mantis Badnik`, `EnemyHang`, `Shooter bot`, `Asteron 3`, `collapsebridge`, `MovingBlock1`/`2`, `PoleUpLarge`, `Wrecking Ball`, `Active object 19` | solo plantillas fuera del frame | solo plantillas fuera del frame | heredados de otras zonas | `badniks/asteron.gd`, `shooter_bot.gd`, `peak_panic/common/objects/collapsing_bridge.gd` |

- Las piezas `Active 86`, `Active 88`–`91`, `Active 93`–`94`, `Active 96`–`97`, `Active 100`–`132` no se identifican solo por nombre; en A1 #1602, #1607 `Active 14/60/88–91` oscilan con `Cos(B)` verticalmente y `Active 86` se oculta al inicio y aparece al tocar `waterrise` (A1 #1604). En A2 #298–#301 `Active 93`/`94` oscilan ±32 px y dañan al jugador.

### Agarres de las barras verticales (A555)

- `Active 4` (30×9, `Qualifier:46`) se crea al segundo 1,0 / 1,1 / 1,2 / 1,3 (A1 #2074–#2077). Al tocar un marcador `Start Hang Down *` toma su tipo `C` (#2084–#2087) y guarda su Y en `A` (#2078).
- `B` sube 1 grado por tick. `Y = A + cos(B)·55` (50 Cos), `A − cos(B)·55` (50 Sin), `A + cos(B)·110` (100 Cos), `A − cos(B)·110` (100 Sin).
- Se cuelga como en cualquier `Qualifier:46`: sensor superior, cayendo y sin «abajo» (#1376); `Y = agarre + 28` (#1315), `X = agarre` (#810); suena `25`. Se suelta saltando (−6 px/tick; −3,6 bajo el agua, #805/#806) o al recibir daño (#807).
- El marcador es el centro del recorrido y cae en el centro de su barra.

## 5. Defectos del original (regla 11b)

| # | Acto | Dónde | Defecto | Corrección propuesta |
|---|---|---|---|---|
| 1 | 1, 2 | `inside` y `outside` | Todas sus instancias están fuera del frame (`y = -145`, `x = -128/-82`): el cambio a fondo interior (A1 #2431–#2432; A2 #2629–#2630) nunca se dispara con ellas. | Revisar en el mapa si Wood Works usa solo exterior o si faltan marcadores. Zuy / orquestador. |
| 2 | 2 | `waterlower` (11417, −117) y A2 #5 | `waterlower` está fuera del frame; además A2 #5 exige `player.X < 10800` a la vez que A2 #1780 se activa con `player.X > 11467`, así que #5 solo tendría efecto si el jugador volviera atrás. | Ignorar `waterlower` o unificar con el límite de `x > 11449` (A2 #4). Orquestador. |
| 3 | 2 | `watervanish` (11631, −139) | Colocado fuera del frame y sin ningún evento que lo use. | No portar. |
| 4 | 1, 2 | `Secret Sensor` (A1 2056, −443; A2 2007, −440) | Ambos sensores secretos están por encima del frame: inalcanzables. | Zuy: omitir o recolocar. |
| 5 | 1, 2 | `Active 28` (anillos gigantes) | 1 de 3 en A1 (2081, −91) y 2 de 3 en A2 (11607, −47; 9787, −282) están fuera del frame. | Zuy: omitir o recolocar. |
| 6 | 1, 2 | `WaterSlideRightEnd` | A1 #1617 no exige `vy >= 0` al lanzar en `WaterSlideRightEnd`, mientras que A2 #1794 sí lo exige (igual que `WaterslideLeftEnd` en ambos actos). | Igualar ambos actos exigiendo `vy >= 0`. Obvia. |
| 7 | 2 | `Active 82/84/85/86/87/110/111/112/114` | Restos de Peak Panic (A2 #192–#194) colocados fuera del frame (`y = -242` a `-414`). | No portar en Wood Works A2. |
| 8 | 1, 2 | `Boss_MechaSonic` y restos de FF/PP | `Boss_MechaSonic` en (15220, 1279), `spikebot`, `Wheelbot`, `Fly bot`, `Mantis Badnik`, `EnemyHang`, `Shooter bot`, `Asteron 3`, `collapsebridge`, `MovingBlock1`/`2`, `PoleUpLarge`, `Wrecking Ball` y `Active object 19` están fuera del frame o solo como plantilla `(0,0)`. | No portar en esta zona. |
| 9 | 1, 2 | `Lamp Post` | A1 tiene 2 instancias fuera del frame (15021, −27 y plantilla −139, −71); A2 tiene 1 plantilla (−139, −71). | Ignorar las fuera del frame. |
| 10 | 1, 2 | `Active 41` (letrero) | Existe en plantilla/fuera del frame (4228, −12) y tiene eventos (A1 #2224–#2225; A2 #2425–#2426), pero ambos actos tienen cápsula `Active 44`. | Usar solo la cápsula `Active 44`. |
| 11 | 2 | `hp1.3` | Instanciado fuera del frame (3, −497) y no se inicializa ni muestra en A2 #403, #2626–#2628 (en A1 sí, #228, #2428–#2430). | No usar `hp1.3` en A2. |
| 12 | 1 | `Boss Cannon L`/`R`, `bossdisk` | En A1 están fuera del frame (`y = -176/-177/-80`); en A2 sí están dentro (`y = 251/252/348`). | Confirmar en la guía de jefes si A1 los usa o son restos de A2. |
| 13 | 1 | `ConveyerRight` / `ConveyerLeft` | A1 #1428–#1429 comprueban los dos sensores laterales (`LeftBig == 0` y `RightBig == 0`); A2 #1603–#1604 comprueban solo el sensor del lado hacia el que empujan. | Usar la comprobación del lado de avance (A2) para no atascarse contra muros. Obvia. |
| 14 | 1, 2 | `Active 4` (A1 #2074–#2077) | HIPÓTESIS (los volcados no dicen respecto a qué objeto se crea): el original crea un solo agarre por tipo (4 en total) para 14 y 7 marcadores, y la mayoría de las barras queda sin agarre. También es HIPÓTESIS qué fase de creación (segundo 1,0 a 1,3) va con cada tipo. | Un agarre por cada marcador dentro del mapa, con las fases 50 Cos, 50 Sin, 100 Cos y 100 Sin en ese orden. Hecho en A555. |
