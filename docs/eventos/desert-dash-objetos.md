# Desert Dash: mecanismos uno por uno (T423 / A433)

Guía general de los actos: `docs/eventos/desert-dash.md`. Unidades, conversiones y criterio de constantes en px/tick y ticks: ver `docs/eventos/peak-panic.md`, «Cómo leer los datos». Modelo de formato: `docs/eventos/wood-works-objetos.md`.

Convenciones de este documento:
- `A1 #n` = evento `#n` de `.scratch/dd/ev15.txt` (frame 15, Acto 1).
- `A2 #n` = evento `#n` de `.scratch/dd/ev16.txt` (frame 16, Acto 2).
- Posiciones, capas e identificadores de imagen (`images[...]`) salen de `.scratch/dd/frame15.json` y `frame16.json`. «Dentro» = `0 ≤ x ≤ 15000` y `0 ≤ y ≤ 4000`.
- Capas del frame (ambos actos): `L0` = `Level (Low) Layer`, `L1` = `Level (Middle) Layer`, `L2` = `Level (MiddleFront) Layer`, `L3` = `Level (High) Layer`, `L4` = `Object Composition Layer`, `L5` = `GUI`, `L6` = `Level Card`. En las acciones `code=61 [n]` de Fusion, la capa `n` empieza en `1` (`n - 1` en el layout: `code=61 [2]` → `L1`, `code=61 [3]` → `L2`, `code=61 [5]` → `L4`).
- Variables del jugador: `x`/`y` = `Player_MovementValues` X (23) e Y (24); `vx`/`vy` = B (1) y G (6); `L` (11) = en suelo (`1` sí, `0` no); `M` (12) = estado (`0` normal, `1` salto/aire, `5` ataque/spindash o golpe según grupo, `20`/`21` planeo/escalada); `N` (13) = ángulo del suelo; `P` (15) = capa de colisión (0/1); `R` (17) = daño (`1` golpe, `2` muerte); `S` (18) = control/habilidad; `Z` (25) = en ataque/sensor activo. En `Player_Others`: `A` (0) = forma Super; `I` (8) = estado de inmersión/bloqueo (ver aceite); `Y` (24) = animación/estado visual. En `EvenMoreValues!`: `C` (2) = invencibilidad; `I` (8) = jefe derrotado.
- Banderas en objetos: `code=-25` (encendida), `code=-24` (apagada), `code=35` (encender), `code=36` (apagar).
- Orden y dibujo en Fusion: `code=24` = destruir, `code=26` = ocultar, `code=27` = mostrar, `code=39 [n]` = semitransparencia `0..128` (`0` opaco, `128` invisible; alfa = `(128 − n) / 128`), `code=57` = traer al frente de su capa, `code=58` = enviar al fondo de su capa, `code=61 [n]` = mover a capa `n` (1-indexed).
- Los tamaños de sprite, hotspots y número/velocidad de fotogramas de animación no están en `frame15.json`/`frame16.json` ni existe aún `port/assets/desert_dash/`: se marcan **SIN CONFIRMAR**.

---

## 1. Arenas movedizas (`Quicksand`)

### Posiciones por acto
Objeto `handle=2460` en ambos actos, 3 imágenes (`[3587, 3588, 3589]`). Todas las instancias están colocadas en `L3` y dentro del frame. Se apilan en columnas verticales con paso de `160 px` en Y.

- **Acto 1 (42 dentro, 0 fuera):**
  - Columna `x=29`: `y = 1099, 1259, 1419` (3).
  - Columna `x=1279`: `y = 1068, 1228` (2).
  - Foso `x=2030` y `2133`: `y = 401, 561, 721, 881` (4 + 4 = 8).
  - Columna `x=2443`: `y = 378, 538, 698` (3).
  - Columna `x=2574`: `y = 178, 338` (2).
  - Columna `x=4450`: `y = 495, 655, 815` (3).
  - Columna `x=4765`: `y = 430, 590, 750` (3).
  - Columna `x=5903`: `y = 1109, 1269, 1429, 1589, 1749, 1909` (6).
  - Foso `x=8889`, `9013`, `9136`: `y = 881, 1041, 1201, 1361` (4 + 4 + 4 = 12).
- **Acto 2 (6 dentro, 0 fuera):**
  - Columna `x=29`: `y = 1099, 1259, 1419` (3).
  - Columna `x=8717`: `y = 2741, 2901, 3061` (3).

### Estados y variables
- No usa variables alterables ni banderas propias.
- Interacción por solapamiento con `PlayerSkin_Sonic` (A1 #789–#790, #1506–#1507; A2 #612–#613, #1330–#1331). **Nota:** el volcado nombra `PlayerSkin_Sonic`, pero en Clickteam/Sonic Worlds suele usarse como máscara común o puede fallar con Tails/Knuckles; **SIN CONFIRMAR** si aplica a todos los personajes o solo Sonic.

### Qué lo activa y movimiento tick a tick
- Es un volumen estático (sin movimiento propio).
- **Cada tick** (A1 #1508; A2 #1332): mueve `Quicksand` a la capa 3 (`code=61 [3]`, es decir `L2`) y al frente de esa capa (`code=57`).

### Efecto en el jugador
- **Freno de caída:** mientras `PlayerSkin_Sonic` solapa `Quicksand` y `vy > 3`, resta `0.3 px/tick` a `vy` (`vy -= 0.3`) (A1 #1507; A2 #1331).
- **Salto dentro de la arena:** al pulsar salto (`joystick(16)`) solapando `Quicksand`: fija `vy = -4 px/tick` y reproduce `jump` (A1 #1506; A2 #1330).
- **Bloqueo de planeo/habilidad de Knuckles/Tails (G90 en A1 / G78 en A2):** las transiciones a estado `M = 21` (si personaje `A == 2`) y `M = 20` (si personaje `A == 1`) exigen **no** estar tocando `Quicksand` (ni `Oil Ocean`) (A1 #789–#790; A2 #612–#613).
- No daña al jugador directamente; no cambia `vx` en los eventos de `Quicksand`.

### Diferencias y defectos entre actos
- **Diferencia en el salto dentro de arena:** A1 #1506 exige `M != 20`; A2 #1330 **omite** esa condición. Conviene mantener la guarda `M != 20` de A1 para evitar reiniciar el salto en ese estado (defecto menor en A2 #1330).
- **Contradicción de capa:** en `frame15/16.json` todas las instancias están en `L3` (`Level (High)`), pero A1 #1508 / A2 #1332 fuerzan `code=61 [3]` (`L2`, `Level (MiddleFront)`) y `code=57` en cada tick.

### Sonido y dibujo
- Sonido: `jump` al saltar dentro de la arena (A1 #1506; A2 #1330).
- Dibujo: 3 imágenes `[3587, 3588, 3589]`, delante de `L2` tras el movimiento de capa. Animación y hotspot **SIN CONFIRMAR**.

### Base reutilizable
- Nuevo (no hay arena movediza en `port/engine/simulation/objects/`). Se puede modelar como subclase de `ZoneObject` (`port/engine/simulation/objects/zone_object.gd`) con comprobación de solapamiento de área.

---

## 2. Aceite (`Oil Ocean`, `oilval`)

### Posiciones por acto
- **`Oil Ocean`** (`handle=2379` en A1, `handle=2529` en A2; 9 imágenes; en A1 `[9574, 7116, 9578, 9579, 9580, 9581, 9609, 9628, 9629]`, en A2 cambia solo la primera a `9631`):
  - **Acto 1 (25 dentro, 0 fuera):**
    - `L1` (13): `(350,858)`, `(993,1454)`, `(1756,793)`, `(3319,2099)`, `(4468,2032)`, `(5999,2109)`, `(6114,2109)`, `(7008,2365)`, `(7134,2365)`, `(7136,2365)`, `(7264,2365)`, `(7520,2357)`, `(7635,2357)`.
    - `L3` (2): `(350,858)`, `(1832,824)`.
    - `L4` (10): `(993,1454)`, `(3319,2099)`, `(4468,2032)`, `(5999,2109)`, `(6114,2109)`, `(7007,2365)`, `(7125,2366)`, `(7251,2366)`, `(7520,2357)`, `(7635,2357)`.
  - **Acto 2 (21 dentro, 0 fuera):**
    - `L1` (11): `(860,314)`, `(986,314)`, `(1242,323)`, `(4306,1507)`, `(4434,1507)`, `(4561,1507)`, `(5958,3051)`, `(6085,3051)`, `(6211,3051)`, `(8631,1406)`, `(10025,2223)`.
    - `L3` (10): `(860,314)`, `(986,314)`, `(1242,323)`, `(4306,1507)`, `(4434,1507)`, `(4561,1507)`, `(5958,3051)`, `(6085,3051)`, `(6211,3051)`, `(8631,1406)`.
- **`oilval`** (`handle=2248` en ambos actos, 1 imagen `[5471]`, controlador lógico fuera del frame):
  - **Acto 1:** 1 instancia fuera `(608, -110)` en `L3`.
  - **Acto 2:** 1 instancia fuera `(624, -109)` en `L1`.

### Estados y variables
`oilval` centraliza el estado del jugador en el aceite y en las tuberías de aceite (sección 3):
- `oilval A` (`AltVal(0:A)`): contador de inmersión/hundimiento en aceite (en ticks). Sube `+1`/tick cuando `N == 0`, el jugador solapa `Oil Ocean` y `Player_SensorBottomBig.Z == 1` (A1 #282; A2 #66). Se reinicia a `0` si el jugador **no** solapa `Oil Ocean` (A1 #283; A2 #67) o si `Player_SensorBottomBig.Z == 0` (A1 #284; A2 #68).
- `oilval B` (`AltVal(1:B)`): `0` fuera de tubería de aceite, `1` dentro (ver sección 3).
- `oilval C` (`AltVal(2:C)`): subestado de dirección dentro de la tubería (`0..5`, ver sección 3).

### Qué lo activa y efecto en el jugador
Cuando el jugador solapa `Oil Ocean` y `Player_Others I == 0`:
- **Arrastre horizontal:** si `vx < -3`, suma `vx += 0.3 px/tick` (A1 #278; A2 #62). Si `vx > 3`, resta `vx -= 0.3 px/tick` (A1 #279; A2 #63).
- **Límite de caída:** si `vy > 1`, fija `vy = 1 px/tick` (A1 #280; A2 #64).
- **Salto en aceite:** con botón de salto (`joystick(16)`) y `vy > -1`: fija `vy = -5 px/tick`, `M = 1`, `L = 0`, reproduce `jump` (A1 #281; A2 #65).
- **Muerte por hundimiento:** si `!Player` solapa `oiltube` y `oilval A > 30` (30 ticks = 0,5 s a 60 Hz), dispara `R = 2` (muerte) una sola vez (`code=-7`) (A1 #285; A2 #69). Si está en `oiltube`, en vez de morir entra en la tubería (sección 3).
- **Bloqueo de planeo/habilidad:** al igual que `Quicksand`, A1 #789–#790 y A2 #612–#613 exigen no solapar `Oil Ocean`.
- **Interacción con otros objetos (solo A1 en los volcados):**
  - A1 #86: si `!Player` solapa `oiltube`, `I == 0`, `fangstart` banderas `0 on / 1 off / 4 off`, `vy > 1` y toca `Oil Ocean`: fija `vy = -5`, `M = 1`, `L = 0`, suena `jump` (rebote automático en el aceite durante el sub-jefe Rexon).
  - A1 #97–#107: frena proyectiles/piezas (`Qualifier:52` y `bossmash*`) al tocar `Oil Ocean`.
  - A1 #151: afecta a `Active 103` (del sub-jefe Rexon).
  - A1 #223–#225: afecta a `Active 81` (chispas/fuego).
- **Cambio de capa visual:** cuando `Player_Others I > 0` y `Fixed('Oil Ocean') >= 4`, mueve `Oil Ocean` a capa `2` (`L1`, `code=61 [2]`) (A1 #286; A2 #70).

### Diferencias y defectos entre actos
- **Defecto en A2 #66:** además de incrementar `oilval A + 1`, incrementa `Active 12 A + 1`. En A2 `Active 12` es un badnik móvil (ver A2 #1651–#1668) donde `A` es su **velocidad horizontal**: tocar aceite en A2 altera la velocidad de un badnik por error (copia/reuso de objeto).
- **Defecto de capa inicial:** en A1 las copias superiores de los charcos están en `L4` (10) y `L3` (2); en A2 solo en `L3` (10). La copia `(10025, 2223)` en A2 no tiene par en `L3`.
- **Nota:** `Desert Dash` no lleva agua real (`docs/DECISIONES.md`, 2026-12-04: el valor `3500` de `Master_Level` se ignora).

### Sonido y dibujo
- Sonido: `jump` al saltar en el aceite (A1 #281; A2 #65) y en el rebote de A1 #86.
- Dibujo: 9 imágenes por objeto, superficie duplicada en `L1` y `L3`/`L4`. Animación y hotspot **SIN CONFIRMAR**.

### Base reutilizable
- Nuevo (no existe aceite en `port/engine/simulation/objects/`). Reutilizable como `ZoneObject` con estado por jugador (no en un único `oilval` global si hay más de un jugador, regla 6c).

---

## 3. Tuberías de aceite (`oiltube`, `tubeleft`, `tubeleft 2`–`4`, `tubeout`, `tubedown`)

### Posiciones por acto (todas dentro del frame, todas en `L1`)

**Acto 1 (20 nodos):**
- `oiltube` (3, img `5475`): `(1819, 873)`, `(4532, 2113)`, `(7584, 2446)`.
- `tubeleft` (4, img `5476`): `(1760, 44)`, `(4467, 1690)`, `(7338, 1092)`, `(7519, 2141)`.
- `tubeleft 2` (3, img `5472`): `(1506, 169)`, `(4156, 447)`, `(7713, 456)`.
- `tubeleft 3` (4, img `5486`): `(3853, 1704)`, `(6885, 1094)`, `(7238, 597)`, `(7367, 2138)`.
- `tubeleft 4` (3, img `5489`): `(3790, 293)`, `(6852, 582)`, `(7103, 311)`.
- `tubeout` (3, img `5478`): `(1508, 40)`, `(4047, 307)`, `(7604, 316)`.
- `tubedown`: 0 en A1.

**Acto 2 (27 nodos):**
- `oiltube` (3, img `5475`): `(1049, 403)`, `(4433, 1596)`, `(4625, 1599)`.
- `tubeleft` (4, img `3506`): `(996, 118)`, `(4290, 762)`, `(4567, 1164)`, `(4688, 1036)`.
- `tubeleft 2` (3, img `5619`): `(1756, 1624)`, `(4060, 888)`, `(5157, 807)`.
- `tubeleft 3` (5, img `3502`): `(791, 530)`, `(4323, 1046)`, `(4407, 1162)`, `(4798, 1328)`, `(4964, 897)`.
- `tubeleft 4` (6, img `5621`): `(550, 759)`, `(867, 1014)`, `(1384, 1583)`, `(4376, 1306)`, `(4397, 895)`, `(4839, 669)`.
- `tubeout` (3, img `5478`): `(1643, 1479)`, `(4054, 748)`, `(5044, 672)`.
- `tubedown` (3, img `5619`): `(525, 253)`, `(940, 803)`, `(1458, 1095)`.

### Estados y variables (`oilval`)
- `B == 0`: fuera de tubería.
- `B == 1`: dentro de tubería. Al activarse (A1 #291; A2 #75):
  - Bloquea controles del jugador (`Player code=2`).
  - Mueve `tubeout` a capa `5` (`L4`, `code=61 [5]`).
  - Pone semitransparencia `128` (invisible) a todas las skins (`PlayerSkin_Sonic`, `PlayerSkin_Sonic 2`, `Knuckles`, `Super Knuckles`, `PlayerSkin_Tails`, `PlayerSkin_SuperTails`, `PlayerSkin_Tails'Tails`, `PlayerSkin_TailsSuperTails`).
  - Enciende bandera `0` en `Active 72, 73, 75, 76, 77` (A1 #291) o `Active 55, 72, 75` (A2 #75); los apaga cuando `B == 0` (A1 #304; A2 #91).
- `C` (dirección de viaje, en px/tick exactos):
  - `C == 0`: centrando en X hacia `oiltube` (`±2 px/tick`, A1 #289–#290; A2 #73–#74).
  - `C == 1`: sube — `vx = 0`, `vy = -8`, `L = 0` (A1 #293; A2 #77). Además enciende bandera `0` de `Active 68` y `Active 69`.
  - `C == 2`: izquierda — `vx = -7`, `vy = 0`, `L = 0` (A1 #296; A2 #81).
  - `C == 3`: baja y **sale** — `M = 1`, `vx = 0`, `vy = 7`, restaura opacidad `0` a todas las skins y apaga bandera `0` de `Active 68`/`69` (A1 #299; A2 #86).
  - `C == 4`: derecha — `M = 1`, `vx = 7`, `vy = 0` (A1 #300; A2 #87).
  - `C == 5` (**solo A2**): baja dentro de la tubería — `M = 1`, `vx = 0`, `vy = 7`, mantiene invisible al jugador (A2 #85).

### Qué lo activa y transiciones entre nodos
1. **Entrada (`oiltube`):** si `oilval B == 0`, `oilval A > 30` (30 ticks hundido en aceite) y el jugador solapa `oiltube`, pone `B = 1` una sola vez (A1 #288; A2 #72). Mientras `C == 0`, mueve `x` a `±2 px/tick` hacia `X('oiltube')` (A1 #289–#290; A2 #73–#74). Cuando `X('oiltube')` está en `[player.x - 4, player.x + 4]`, fija `C = 1` y suena `Sound_Spindash` (A1 #292; A2 #76).
2. **`tubeleft`:** `C == 1` → `C = 2` (izquierda) (A1 #295; A2 #80).
3. **`tubeleft 4`:**
   - A1 #294: `C == 1` → `C = 4` (derecha).
   - A2 #78–#79: `C == 5` → `C = 4` y `C == 1` → `C = 4` (derecha).
4. **`tubeleft 3`:** `C == 4` o `C == 2` → `C = 1` (arriba) (A1 #302–#303; A2 #89–#90).
5. **`tubedown` (solo A2 #82):** `C > 0` y `C != 5` → `C = 5` (abajo).
6. **`tubeleft 2` (codo de salida):** `C == 4` o `C == 2` → `C = 3` (baja + visible) y suena `dash` (A1 #297–#298; A2 #83–#84).
7. **Fin al aterrizar:** cuando `L == 1` y `C == 3`, restaura controles (`Player code=3`), pone `A = 0, B = 0, C = 0`, y mueve `tubeout` a capa `2` (`L1`, `code=61 [2]`) y al fondo (`code=58`) (A1 #301; A2 #88).

### Recorridos por acto (separados)

**Acto 1 (3 recorridos):**
1. `oiltube (1819,873)` → sube (`C=1`) → `tubeleft (1760,44)` → izq (`C=2`) → `tubeleft 2 (1506,169)` → baja/sale (`C=3`) por `tubeout (1508,40)`.
2. `oiltube (4532,2113)` → sube (`C=1`) → `tubeleft (4467,1690)` → izq (`C=2`) → `tubeleft 3 (3853,1704)` → sube (`C=1`) → `tubeleft 4 (3790,293)` → der (`C=4`) → `tubeleft 2 (4156,447)` → baja/sale (`C=3`) por `tubeout (4047,307)`.
3. `oiltube (7584,2446)` → sube (`C=1`) → `tubeleft (7519,2141)` → izq (`C=2`) → `tubeleft 3 (7367,2138)` → sube (`C=1`) → `tubeleft (7338,1092)` → izq (`C=2`) → `tubeleft 3 (6885,1094)` → sube (`C=1`) → `tubeleft 4 (6852,582)` → der (`C=4`) → `tubeleft 3 (7238,597)` → sube (`C=1`) → `tubeleft 4 (7103,311)` → der (`C=4`) → `tubeleft 2 (7713,456)` → baja/sale (`C=3`) por `tubeout (7604,316)`.

**Acto 2 (3 recorridos):**
Los nodos usan imágenes distintas en A2 (`tubeleft 2` y `tubedown` comparten `img=5619`) y sus coordenadas llevan desfase por tamaño/hotspot no incluido en `frame16.json` (**SIN CONFIRMAR** el desfase exacto en píxeles de cada codo). El grafo lógico de cada red por proximidad espacial es:
1. **Red oeste** (entrada `oiltube (1049,403)` → salida `tubeout (1643,1479)` / `tubeleft 2 (1756,1624)`):
   - Sube por `oiltube (1049,403)` (`C=1`) → `tubeleft (996,118)` (`C=2`, izq) → `tubedown (525,253)` (`C=5`, baja) → `tubeleft 4 (550,759)` (`C=4`, der) → `tubedown (940,803)` (`C=5`, baja) → `tubeleft 4 (867,1014)` (`C=4`, der) → `tubedown (1458,1095)` (`C=5`, baja) → `tubeleft 4 (1384,1583)` (`C=4`, der) → `tubeleft 2 (1756,1624)` (`C=3`, baja/sale por `tubeout (1643,1479)`).
   - **Nota sobre `tubeleft 3 (791,530)`:** se encuentra en medio del mismo sector (entre `x=525` y `x=996`, `y=530`), pero está `~229 px` por encima de `tubeleft 4 (550,759)`. Queda **SIN CONFIRMAR** si su caja alta alcanza el trayecto o es un nodo sobrante/mal alineado.
2. **Red central-izquierda** (entrada `oiltube (4433,1596)` → salida `tubeout (4054,748)` / `tubeleft 2 (4060,888)`):
   - Sube por `oiltube (4433,1596)` (`C=1`) → `tubeleft (4567,1164)` / `tubeleft 3 (4407,1162)` / `tubeleft 4 (4376,1306)` / `tubeleft 3 (4323,1046)` / `tubeleft 4 (4397,895)` / `tubeleft (4290,762)` → `tubeleft 2 (4060,888)` (`C=3`, baja/sale por `tubeout (4054,748)`).
   - **Ambigüedad por hotspot:** en la zona `x ≈ 4290..4964` las redes de `oiltube (4433,1596)` y `oiltube (4625,1599)` están muy juntas (`~192 px` en X) y sin los tamaños/hotspots de `3506/3502/5621/5619` el orden exacto de cada giro intermedio de la red central queda **SIN CONFIRMAR** (hay que medir los sprites al exportar `port/assets/desert_dash/`).
3. **Red central-derecha** (entrada `oiltube (4625,1599)` → salida `tubeout (5044,672)` / `tubeleft 2 (5157,807)`):
   - Sube por `oiltube (4625,1599)` (`C=1`) y conecta con el grupo `tubeleft 3 (4798,1328)` → `tubeleft (4688,1036)` / `tubeleft 3 (4964,897)` → `tubeleft 4 (4839,669)` → `tubeleft 2 (5157,807)` (`C=3`, baja/sale por `tubeout (5044,672)`). **SIN CONFIRMAR** el enlace exacto de cada nodo intermedio hasta extraer las máscaras/hotspots.

### Efecto en el jugador
- Velocidad fijada en `±7` (horizontal y bajada) o `-8` (subida); sin gravedad mientras dure el estado.
- Jugador invisible (`semitransparencia 128`) y sin control desde `B == 1` hasta `C == 3` (`L == 1` restaura el control; `C == 3` ya lo hace visible antes de tocar suelo).
- No daña al jugador.

### Diferencias y defectos entre actos
- **Defecto/incompatibilidad de objetos `Active 55/68/69/72/73/75/76/77`:** los eventos de tubería encienden/apagan la bandera `0` de estos IDs genéricos, pero en A1 y A2 son objetos **completamente distintos** (p. ej. en A2 `Active 68` es un suelo/peldaño dañino en `(6477,3100)` que sube en A2 #110–#111 y daña en A2 #2028; `Active 69` es una pieza de jefe de 14 imágenes en `(12668,1692)` que se destruye en A2 #2272 y #2281; `Active 77` es un proyectil del jefe walker en A2 #2162–#2186). Son restos de otra zona/copia: no reproducir esas escrituras de bandera al portar.
- **Defecto de estado global:** usar un único `oilval` impide tener más de un jugador en tuberías distintas (regla 6c).

### Sonido y dibujo
- Sonidos: `Sound_Spindash` al empezar a subir (A1 #292; A2 #76) y `dash` en `tubeleft 2` (A1 #297–#298; A2 #83–#84).
- Dibujo: todos los nodos en `L1`; `tubeout` salta temporalmente a `L4` (`code=61 [5]`) al entrar y vuelve a `L1` al fondo (`code=61 [2]`, `code=58`) al aterrizar. Sprites y hotspots **SIN CONFIRMAR**.

### Base reutilizable
- `port/engine/simulation/objects/gimmicks/roll_tunnel.gd` (como referencia de transporte guiado que bloquea entrada), pero la lógica de nodos y ocultación de sprite se adapta en una clase propia de `simulation/objects/gimmicks/`.

---

## 4. Tuberías verticales (`tubeupbegin`, `tubeupbegin 2`, `tubedownbegin`, `tubedownbegin 2`, `uppipecover`, `downpipecover`)

### Posiciones por acto (todas dentro del frame)

**Acto 1 (42 instancias):**
- **Subida (`tubeupbegin` en `L1`, `tubeupbegin 2` en `L1`, `uppipecover` en `L3`):**
  1. `x=907`: entrada `(907,630)`, salida `(907,190)`, tapas `(859,190)`, `(859,390)`. (recorrido `440 px`)
  2. `x=2737`: entrada `(2737,1854)`, salida `(2737,1614)`, tapa `(2689,1614)`. (recorrido `240 px`)
  3. `x=2889`: entrada `(2889,799)`, salida `(2889,359)`, tapas `(2841,359)`, `(2841,559)`. (recorrido `440 px`)
  4. `x=4029`: entrada `(4029,1869)`, salida `(4029,1629)`, tapa `(3981,1629)`. (recorrido `240 px`)
  5. `x=4150`: entrada `(4150,1890)`, salida `(4150,1450)`, tapas `(4102,1450)`, `(4102,1650)`. (recorrido `440 px`)
  6. `x=5574`: entrada `(5574,2198)`, salida `(5574,1758)`, tapas `(5526,1758)`, `(5526,1958)`. (recorrido `440 px`)
- **Bajada (`tubedownbegin` en `L1`, `tubedownbegin 2` en `L1`, `downpipecover` en `L3`):**
  1. `x=3113`: entrada `(3113,776)`, salida `(3115,1216)`, tapas `(3066,776)`, `(3066,976)`. (recorrido `440 px`)
  2. `x=3208`: entrada `(3208,412)`, salida `(3210,851)`, tapas `(3161,412)`, `(3161,612)`. (recorrido `439 px`)
  3. `x=3272`: entrada `(3272,1558)`, salida `(3274,1998)`, tapas `(3225,1558)`, `(3225,1758)`. (recorrido `440 px`)
  4. `x=5425`: entrada `(5425,1413)`, salida `(5427,1764)`, tapas `(5378,1413)`, `(5378,1525)`. (recorrido `351 px`)
  5. `x=6409`: entrada `(6409,602)`, salida `(6411,1041)`, tapas `(6362,602)`, `(6362,802)`. (recorrido `439 px`)

**Acto 2 (36 instancias):**
- **Subida (`tubeupbegin` en `L1`, `tubeupbegin 2` en `L1`, `uppipecover` en `L3`):**
  1. `x=1451`: entrada `(1451,2303)`, salida `(1451,1863)`, tapas `(1403,1863)`, `(1403,2063)`. (recorrido `440 px`)
  2. `x=2351`: entrada `(2351,1957)`, salida `(2351,1717)`, tapa `(2303,1717)`. (recorrido `240 px`)
  3. `x=3859`: entrada `(3859,1680)`, salida `(3859,1440)`, tapa `(3811,1440)`. (recorrido `240 px`)
  4. `x=5279`: entrada `(5279,2497)`, salida `(5279,2057)`, tapas `(5231,2057)`, `(5231,2257)`. (recorrido `440 px`)
  5. `x=8702`: entrada `(8702,2137)`, salida `(8702,1697)`, tapas `(8654,1697)`, `(8654,1897)`. (recorrido `440 px`)
- **Bajada (`tubedownbegin` en `L1`, `tubedownbegin 2` en `L1`, `downpipecover` en `L3` y duplicados en `L1`):**
  1. `x=5544`: entrada `(5544,1715)`, salida `(5546,2154)`, tapas `(5497,1715)`, `(5497,1915)` (duplicadas en `L1` y `L3`). (recorrido `439 px`)
  2. `x=5915`: entrada `(5915,2111)`, salida `(5917,2950)`, tapas `(5868,2111)`, `(5868,2311)`, `(5868,2511)`, `(5868,2711)` (`L3`). (recorrido `839 px`)
  3. `x=9461`: entrada `(9461,1407)`, salida `(9463,1846)`, tapas `(9414,1407)`, `(9414,1607)` (duplicadas en `L1` y `L3`). (recorrido `439 px`)

### Estados y variables
Usa `ExtraValues`:
- `ExtraValues A` (`AltVal(0:A)`): `1` mientras sube por una tubería vertical, `0` fuera (A1 #1807–#1811; A2 #1631–#1635).
- `ExtraValues B` (`AltVal(1:B)`): `1` mientras baja por una tubería vertical, `0` fuera (A1 #1813–#1817; A2 #1637–#1641).
- `tubedownbegin` bandera `0`: se enciende al entrar (A1 #1813; A2 #1637) y se apaga al salir (A1 #1816; A2 #1640).

### Qué lo activa y movimiento tick a tick
- **Subida:**
  - Entrada: `Player_SensorBottomBig` solapa `tubeupbegin`, `L == 1`, `-2 < vx < 2` y `ExtraValues A == 0` → desactiva `G256` (A1 #1807) / `G246` (A2 #1631), pone `ExtraValues A = 1`.
  - Una sola vez al entrar (`code=-7`): centra `player.x = X('tubeupbegin')` y reproduce `Sound_Spin` (A1 #1808; A2 #1632).
  - Cada tick con `ExtraValues A == 1`: `vx = 0`, `vy = -6 px/tick`, `L = 0`, `M = 1`, muestra `uppipecover` (`code=27`) (A1 #1809; A2 #1633).
  - Salida: `Player` solapa `tubeupbegin 2` y `ExtraValues A == 1` → reactiva `G256`/`G246`, pone `ExtraValues A = 0` (A1 #1810; A2 #1634).
  - Al tocar suelo (`L == 1`) con `ExtraValues A == 0`: oculta `uppipecover` (`code=26`) (A1 #1811; A2 #1635).
- **Bajada:**
  - Entrada: `Player_SensorBottomBig` solapa `tubedownbegin`, `L == 1`, `-2 < vx < 2` y `ExtraValues B == 0` → desactiva `G256` (A1 #1813) / `G246` (A2 #1637), pone `ExtraValues B = 1`, bandera `0` de `tubedownbegin` on.
  - Una sola vez al entrar (`code=-7`): centra `player.x = X('tubedownbegin')` y reproduce `Sound_Spin` (A1 #1814; A2 #1638).
  - Cada tick con `ExtraValues B == 1`: `vx = 0`, `vy = +7 px/tick`, `L = 0`, `M = 1`, muestra `downpipecover` (`code=27`) (A1 #1815; A2 #1639).
  - Salida: `Player_SensorBottomBig` solapa `tubedownbegin 2` y `ExtraValues B == 1` → reactiva `G256`/`G246`, pone `ExtraValues B = 0`, bandera `0` de `tubedownbegin` off (A1 #1816; A2 #1640).
  - Al tocar suelo (`L == 1`) con `ExtraValues B == 0`: oculta `downpipecover` (`code=26`) (A1 #1817; A2 #1641).

### Efecto en el jugador
- Cancela velocidad horizontal (`vx = 0`), fija `vy = -6 px/tick` (subida) o `+7 px/tick` (bajada), `M = 1` (bola/salto), `L = 0`.
- Desactiva el grupo `G256` (A1 #2597–#2599) / `G246` (A2 #2505–#2507), que en estos frames solo contiene la cancelación de Super con tecla `P` (`key(80)`).
- No daña al jugador.

### Diferencias y defectos entre actos
- **Defecto de capa en A2:** `downpipecover` tiene copias duplicadas en `L1` y `L3` en los tramos `x=5497` y `x=9414`; en A1 todas están únicamente en `L3`.
- **Defecto de alcance en ambos actos:** la condición `code=26`/`27` oculta/muestra **todas** las tapas del mismo tipo del acto a la vez, no solo la tubería usada. En el port debe mantenerse `uppipecover`/`downpipecover` como cubierta visual de la propia tubería.
- **Defecto de estado global:** `ExtraValues A`/`B` son únicos para todo el nivel (si hay 2 jugadores, regla 6c).

### Sonido y dibujo
- Sonido: `Sound_Spin` al entrar (A1 #1808, #1814; A2 #1632, #1638).
- Dibujo: todas las bocas usan 1 imagen (`tubeupbegin`/`tubedownbegin`/`tubedownbegin 2` = `3585`, `tubeupbegin 2` = `3577`, tapas = `3582`). Las tapas van en `L3` (`x_tapa = x_boca - 48 px`). Tamaño y hotspot **SIN CONFIRMAR**.

### Base reutilizable
- `port/engine/simulation/objects/gimmicks/roll_tunnel.gd` (referencia conceptual de túnel). Se recomienda un componente simple `vertical_pipe` por jugador.

---

## 5. Soportes de rizo (`loopbr`, `loopbr 2`)

### Posiciones por acto (todas dentro del frame)
- **Acto 1:**
  - `loopbr` (4, `img=5428`, `L1`): `(1816, 1381)`, `(2329, 202)`, `(4073, 712)`, `(7310, 845)`.
  - `loopbr 2` (2, `img=5487`, `L3`): `(1857, 1420)`, `(7351, 884)`.
- **Acto 2:**
  - `loopbr` (1, `img=5428`, `L1`): `(4089, 1089)`.
  - `loopbr 2` (6, `img=5487`, 3 pares duplicados en `L1` y `L3`): `(2263, 2127)`, `(4557, 2863)`, `(8506, 3125)`.

### Estados, eventos y efecto en el jugador
- **No tienen eventos propios** en `ev15.txt` ni en `ev16.txt`.
- Según `docs/objetos-por-zona.md`, `loopbr` está marcado como **sólido** (probable soporte de colisión/decorado del rizo; en `frame15/16.json` `qualifiers` no viene poblado).
- Coinciden espacialmente con los `LayerChange_Switch` del mapa:
  - A1: `LayerChange_Switch` en `(1857,1335)`, `(2368,156)`, `(4114,666)`, `(7349,794)` — cada uno a `(+41, -46)` / `(+39, -51)` px de un `loopbr`!
  - A2: `LayerChange_Switch` en `(2263,2046)`, `(4128,1057)`, `(4557,2778)`, `(8502,3037)` — tres coinciden en X con los `loopbr 2` y `(4128,1057)` está a `(+39, -32)` px de `loopbr (4089,1089)`.
- El cambio de capa del jugador lo ejecutan `LayerChange_To0`, `LayerChange_To1` y `LayerChange_Switch` (A1 #714–#717; A2 #537–#540), no `loopbr`.

### Diferencias y defectos entre actos
- **Diferencia de capas:** en A1 `loopbr 2` está solo en `L3` (2 instancias); en A2 está duplicado en `L1` y `L3` (3 pares = 6 instancias). **SIN CONFIRMAR** si el duplicado en A2 es intencional o error de edición.
- En A1 `(1857,1420)` y `(7351,884)` tienen `loopbr` + `loopbr 2`; en A2 tres rizos usan solo `loopbr 2` sin `loopbr`.

### Sonido y dibujo
- Sonido: ninguno.
- Dibujo: `loopbr` en `L1` (`img=5428`), `loopbr 2` en `L3` (y `L1` en A2, `img=5487`). Tamaño y hotspot **SIN CONFIRMAR**.

### Base reutilizable
- La conmutación de plano de rizo ya existe en `port/engine/simulation/objects/gimmicks/layer_switcher.gd`. El soporte visual/sólido puede ser un tile/decorado estático o `SolidObject` (`port/engine/simulation/objects/solid_object.gd`) si la máscara de sprite lo requiere.

---

## 6. Interruptores y puertas del Acto 1 (`switch`, `switch 2`, `switchdoor1`, `switchdoor 2`, `Active 2`, `Active 8`, `Active 11`)

### Posiciones por acto
- **`switch`** (`handle=2368`, 3 imágenes `[3691, 3690, 3692]`):
  - A1: 1 fuera `(9217, -29)` `L1`.
  - A2: 1 fuera `(8426, -58)` `L1`.
- **`switch 2`** (`handle=2000`, 3 imágenes `[3691, 3690, 3692]`):
  - A1: 1 dentro `(9263, 2101)` `L1`.
  - A2: 14 dentro (ver sección 7).
- **`switchdoor1`** (`handle=2445`, 1 imagen `[3495]`):
  - A1: 1 fuera `(9251, -260)` `L1`.
  - A2: 1 fuera `(8458, -147)` `L1`.
- **`switchdoor 2`** (`handle=2252`, 1 imagen `[3696]`):
  - A1: 1 dentro `(9341, 1974)` `L1`.
  - A2: 1 fuera `(8588, -155)` `L1`.
- **`switchdoor 3`** (`handle=2542`, 1 imagen `[3810]`):
  - A1: no existe.
  - A2: 1 dentro `(11430, 1979)` `L1` (sin eventos en `ev16.txt`).
- **Mecanismo asociado a `switch` (bola/proyectil `Active 2`):**
  - `Active 2` (`img=3693`): A1 `(9156, -35)` (fuera); A2 `(8337, -83)` (fuera).
  - `Active 8` (`img=3693`): A1 `(0,0)` `L0` + `(8657, -38)` `L1` (fuera); A2 igual.
  - `Active 11` (`img=3695`): A1 `(8410, 1370)` `L1` (dentro); A2 `(8201, -183)` `L1` (fuera).

### Estados y variables
- **`switch 2` (A1 #325–#326, #330–#332):**
  - Bandera `1`: `on` cuando `Player_SensorSlopes` solapa `switch 2` y `L == 1`; `off` cuando deja de solapar.
  - Con bandera `1 on`: `animation(1)`, reproduce `Blip` una sola vez (`code=-7`), enciende bandera `1` de `switchdoor 2`.
  - Con bandera `1 off`: `animation(0)`, apaga bandera `1` de `switchdoor 2`.
- **`switchdoor 2` (A1 #339–#340):**
  - `A` (`AltVal(0:A)`): contador de apertura (`0` cerrada, `60` abierta).
  - Bandera `1 on` y `A < 60`: `y -= 2 px/tick`, `A += 1` (abre `120 px` en `60 ticks` = `1 s`).
  - Bandera `1 off` y `A > 0`: `y += 2 px/tick`, `A -= 1` (cierra `120 px` en `60 ticks` = `1 s`).
- **`switch` / `Qualifier:36` / `switchdoor1` (A1 #311, #314–#320, #327–#329, #333–#338; A2 #102–#109):**
  - `Active 2` se guarda `B = Y('Active 2')` y enciende `Active 11` bandera `0` al inicio (A1 #314; A2 #103).
  - Si el jugador golpea `Active 2` con `M == 5` y `Player_SensorRightBig`, enciende bandera `1` de `Active 2` (A1 #311; A2 #102).
  - Cuando `M != 5`, bandera `1 on` y `2 off`: `A = -2`, bandera `2 on`, `C = 2`, suena `dash` (A1 #315; A2 #104).
  - Luego cada tick (`1 on, 2 on`): `A += 0.15 px/tick²`, `y = B`, `B += A`, bandera `3 on` (A1 #316; A2 #105). Con bandera `3 on`, rota `+15°`/tick (A1 #320; A2 #109). Si `C == 2`, `x += 3 px/tick` (A1 #317; A2 #106). Al chocar con obstáculo (`code=-13`), `C = 0` y suena `Impact1` (A1 #318; A2 #107).
  - Al chocar `Active 2` con `switch`: enciende bandera `2` de `switch`, crea `Active 8` en `(8690, 1079)`, destruye `Active 2`, suena `Impact1` y `Blip`, apaga bandera `0` de `Active 11` (A1 #319; A2 #108).
  - Cuando `switch` bandera `2` está `on`: pone `Qualifier:36` en `animation(1)` y enciende bandera `1` de `switchdoor1` (A1 #336).
  - `switchdoor1`: `A` (`0..30`). Bandera `1 on` y `A < 30`: `y -= 6 px/tick`, `A += 1` (abre `180 px` en `30 ticks` = `0,5 s`, A1 #338). Bandera `1 off` y `A > 0`: `y += 6 px/tick`, `A -= 1` (cierra en `30 ticks`, A1 #337).
  - `Qualifier:36` (calificador genérico de interruptores, en A1 #327–#329, #333–#335): al pisarlo con `L == 1` enciende bandera `1` y reproduce `Blip` (A1 #334); solo abre `switchdoor1` si bandera `2` también está `on` (A1 #335), y la cierra si ambas `1` y `2` están `off` (A1 #333). **SIN CONFIRMAR** qué objetos exactos tienen el calificador 36 (no viene en `frame15.json`).

### Diferencias y defectos entre actos
- **Contenido muerto fuera del frame:** `switch`, `switchdoor1` y `Active 2` están **fuera del frame** en ambos actos (`A1`: `(9217,-29)`, `(9251,-260)`, `(9156,-35)`; `A2`: `(8426,-58)`, `(8458,-147)`, `(8337,-83)`). `Active 11` está dentro en A1 `(8410, 1370)` pero nunca se apaga porque `Active 2` está fuera.
- **Defecto en A1 #326:** a diferencia de `Qualifier:36` (A1 #329) y de A2 #118, A1 #326 no apaga la bandera `1` de `switch 2` cuando `L == 0` (si el jugador salta sin salir del solapamiento, `switch 2` queda pulsado en el aire).
- **Defecto en A2:** `switchdoor 2` está fuera del frame `(8588, -155)` y `switchdoor 3` `(11430, 1979)` está dentro pero no tiene ningún evento en `ev16.txt`.
- **Diferencia funcional entre actos:** en A1 `switch 2` abre `switchdoor 2`; en A2 todos los `switch 2` reinician el temporizador de luces `ExtraValues O = 0` (sección 7).

### Sonido y dibujo
- Sonidos: `Blip` (A1 #319, #331, #334; A2 #108), `Impact1` (A1 #318, #319; A2 #107, #108), `dash` (A1 #315; A2 #104).
- Dibujo: todo en `L1`. `switch`/`switch 2` alternan `animation(0)` (suelto) y `animation(1)` (pulsado). Tamaños y hotspots **SIN CONFIRMAR**.

### Base reutilizable
- Nuevo para el interruptor + puerta vertical (`SolidObject` en `port/engine/simulation/objects/solid_object.gd` con desplazamiento acotado por `A`). En el Acto 1 solo hace falta portar `switch 2` y `switchdoor 2`; el resto está fuera del mapa.

---

## 7. Interruptores y luces del Acto 2 (`switch 2`, `ExtraValues O`, `Boss Destroy 2`, `batL`, `batR`, `Butterfly`)

### Posiciones (solo Acto 2; en Acto 1 `Boss Destroy 2`, `batL` y `batR` no existen)
- **`switch 2` (14 dentro, `L1`, `img=[3691, 3690, 3692]`):**
  `(334,820)`, `(835,1901)`, `(1692,394)`, `(2747,1534)`, `(2996,2619)`, `(3124,1726)`, `(3696,1050)`, `(5135,2768)`, `(5232,1734)`, `(6414,3007)`, `(7967,1420)`, `(8566,1242)`, `(9078,3030)`, `(11108,2721)`.
- **`Boss Destroy 2`** (`handle=2527`, `img=7906`): 1 instancia fuera `(-11, -24)` en `L5` (`GUI`).
- **`ExtraValues`** (`handle=2488`, `img=1`): 1 instancia fuera `(-9, -78)` en `L4`.
- **`batL`** (`handle=2530`, `img=3753`): 1 instancia fuera `(59, -10)` en `L1`.
- **`batR`** (`handle=2486`, `img=3753`): 1 instancia fuera `(259, -12)` en `L1` (**sin eventos en `ev16.txt`**).
- **`Butterfly`** (`handle=2407`, 5 imágenes `[3540..3544]`):
  - En A2: plantilla `(0,0)` `L0` + `(1244,-83)` `L1` fuera. Se destruye al iniciar el frame (A2 #1740) y la genera `batL` a oscuras.
  - En A1: 9 instancias dentro + 1 fuera (`(480,1654)`, `(760,1831)`, `(1249,701)`, `(3873,1894)`, `(5649,2076)`, `(5829,1625)`, `(7223,1461)`, `(7476,1327)`, `(8626,650)`), destruidas también al inicio en A1 #1916 (mismo grupo badnik `G202` en A1 / `G190` en A2).

### Estados y variables
- **`ExtraValues O` (`AltVal(14:O)`):** temporizador de oscuridad en ticks.
  - Valor inicial al arrancar el frame: `900` (equivale a `15 s` transcurridos, A2 #124).
  - Mientras `O < 1800`: suma `+1`/tick (A2 #122).
  - Mientras Super (`Player_Others A == 1`): resta `-2`/tick (A2 #123). (Con Super y `O < 1800`, el efecto neto es `-1`/tick.)
- **`Boss Destroy 2` A (`AltVal(0:A)`):** semitransparencia del velo negro en `0..128` (`128` invisible/luz total, `0` negro opaco).
  - Cada tick (`code=-3 [0, == 0]`): aplica semitransparencia `A` (`code=39`) y envía el velo al fondo de su capa `L5` (`code=58`) (A2 #135).
- **`batL` A y B:**
  - `A`: contador de ticks en oscuridad total (`0` si `O < 1800`, A2 #130; `+1`/tick si `O ≥ 1800`, A2 #131).
  - `B`: selector aleatorio de aparición (`1` o `2`, A2 #132–#134).

### Qué lo activa y movimiento tick a tick
1. **Pisada de `switch 2` (A2 #116–#121):**
   - `Player_SensorSlopes` solapa `switch 2` y `L == 1` → bandera `1 on` (A2 #116).
   - No solapa o `L == 0` → bandera `1 off` (A2 #117–#118).
   - Bandera `1 off` → `animation(0)` (A2 #119).
   - Bandera `1 on` → `animation(1)` (A2 #121) y, una sola vez (`code=-7`), suena `Blip` y fija `ExtraValues O = 0` (A2 #120).
2. **Transición del velo `Boss Destroy 2` (`±4`/tick; grupo `G225` = jefe final activo, A2 #2103–#2341):**

   | Fase | Condición | Destino de `A` | Velocidad | Alfa `(128−A)/128` | Eventos |
   |---|---|---:|---:|---:|---|
   | Luz total | `G225` activo o `O < 900` (0–15 s) | `128` | `+4`/tick | `0%` | A2 #125, #126 |
   | Penumbra | `900 ≤ O < 1800` (15–30 s) | `80` | `±4`/tick | `37,5%` | A2 #127, #128 |
   | Oscuridad | `O ≥ 1800` (≥ 30 s) y `G225` inactivo | `30` | `−4`/tick | `76,6%` | A2 #129 |

   - De `A = 128` a `80`: `12 ticks` (0,2 s). De `A = 80` a `30`: `13 ticks` (~0,22 s, queda en `28` o `32`; `A > 30` resta 4, así que baja `80→76→…→32→28` y se detiene en `28`).
   - El nivel arranca en `O = 900`: tarda `900 ticks` (`15 s`) en llegar a oscuridad. Tras pisar un `switch 2` (`O = 0`), tarda `1800 ticks` (`30 s`).
3. **Aparición de `Butterfly` a oscuras (A2 #130–#134):**
   - Mientras `O < 1800`, `batL A = 0` (A2 #130).
   - Cuando `O ≥ 1800`, `batL A += 1`/tick (A2 #131).
   - Cuando `batL A > 300` (`5 s`) y `O == 1800`: reinicia `batL A = 0` y asigna `batL B = Random(2) + 1` (A2 #132).
   - Con `G225` inactivo: si `batL B == 1`, pone `B = 0` y crea `Butterfly` en `(0, 14)` (A2 #133); si `B == 2`, en `(0, 13)` (A2 #134).
   - Comportamiento de `Butterfly` (A1 #1916–#1935, #1964; A2 #1740–#1759, #1788): destruye al inicio (`#1740`), ajusta capa entre `L1`/`L2` según cercanía `±32 px` al jugador (`#1741–#1745`), se destruye a `±180 px` en X o `±150 px` en Y (`#1746–#1749`), activa velocidad `1` y mira al jugador dentro de `±170 × ±130 px` (`#1750`), cambia dirección `+1` cada `30 ms` (~2 ticks, **ESTIMADO**) en `1 ≤ dir < 13` (`#1752`), daña si `Z == 0` y `R == 0` (`#1756`) y es destruible como badnik estándar (`#1754–#1759`, `#1788`, sonido `Sound_Destroy`, explosión `Effects_Explosion01` y `badnikkillpoints`).

### Diferencias y defectos entre actos
- **Defecto en A2 #123:** con Super, `ExtraValues O` resta `2`/tick **sin cota inferior (`O >= 0`)**, por lo que puede volverse negativo indefinidamente.
- **Defecto en A2 #129:** la guarda `A > 30` con paso `-4` sobrepasa `30` (baja de `32` a `28` desde `80`).
- **Defecto en A2 #132:** exige `O == 1800` exacto (frágil si `O` salta o cambia en Super).
- **Defecto en A2 #133–#134:** crea `Butterfly` en coordenadas absolutas `(0, 14)` / `(0, 13)` (esquina superior izquierda del frame) y acto seguido A2 #1746–#1749 la destruyen por estar a más de `180 px` del jugador. Qué sprite/posición de spawn se pretendía: **SIN CONFIRMAR**.
- **Defecto en `batR`:** colocado en `(259, -12)` y sin ningún evento en `ev16.txt`.
- **Defecto en A1 vs A2 (`Active 13`/`15` y `switch 2`):** en A1 `switch 2` abre `switchdoor 2`; en A2 resetea la iluminación.

### Sonido y dibujo
- Sonido: `Blip` al pisar `switch 2` (A2 #120); `Sound_Destroy` al destruir `Butterfly` (A2 #1754–#1759, #1788).
- Dibujo: velo `Boss Destroy 2` en `L5` (`GUI`) al fondo de su capa (`code=58`), cubriendo pantalla completa. `switch 2` en `L1` (`animation(0)` / `animation(1)`). Animación exacta y color del velo (**SIN CONFIRMAR** si es negro puro en `img=7906`).

### Base reutilizable
- Nuevo (no hay sistema de oscuridad temporizada en `port/engine/`). Separar simulación (`ExtraValues O`, estado de `switch 2`, disparo de `Butterfly`) de `presentation/` (`ColorRect` o capa `CanvasLayer` leyendo el alfa normalizado `(128 - A) / 128`).

---

## 8. `Active 13` y `Active 15` del Acto 1 (y advertencia sobre sus homónimos del Acto 2)

### Posiciones y metadatos (diferentes entre actos)
- **Acto 1 (sensores de fondo exterior/interior):**
  - `Active 13` (`handle=2440`, `img=[3773]`): 1 instancia dentro `(8806, 1176)` `L1`.
  - `Active 15` (`handle=2374`, `img=[3774]`): 1 instancia dentro `(8802, 1223)` `L1`.
- **Acto 2 (¡OBJETOS DISTINTOS, NO REUTILIZAR!):**
  - `Active 13` (`handle=2487`, `img=[2335]`): 7 instancias dentro en `L1`: `(1498,463)`, `(2771,1824)`, `(5071,1322)`, `(5908,1586)`, `(7999,1265)`, `(9447,2661)`, `(10505,2106)`.
  - `Active 15` (`handle=2489`, `img=[2145]`): 8 instancias dentro en `L1`: `(735,2237)`, `(1498,1296)`, `(2771,2621)`, `(5071,1736)`, `(5908,1752)`, `(7999,2440)`, `(9447,3308)`, `(10505,2723)`.

### Acto 1: qué hacen (`Active 13` y `Active 15`)
- **A1 #323:** si `Player` solapa `Active 13` → pone la variable global/objeto `background = 0` (exterior).
- **A1 #324:** si `Player` solapa `Active 15` → pone `background = 1` (interior).
- **Efecto sobre el parallax (A1 #2555–#2556):**
  - `background == 0`: muestra `Level_Parallax_Piece 0, 1, 2, 3, 15, 16`, oculta `Level_Parallax_Piece 6, 7, 8, 9, 10, 11` y pone `Rotate Block` en `animation(0)`.
  - `background == 1`: invierte la visibilidad (oculta `0–3, 15, 16`, muestra `6–11`) y pone `Rotate Block` en `animation(1)`.
- **Otros activadores de `background` en A1:**
  - `outside` → `background = 0` (A1 #2557; las 2 instancias están fuera del frame).
  - `inside` → `background = 1` (A1 #2558; 1 instancia dentro en `(9538, 1459)`).
  - Si `player.y > 1500` (una sola vez, `code=-2`) → `background = 1` (A1 #2551).
- Sin sonido, sin daño, sin movimiento.

### Advertencia sobre los homónimos del Acto 2
En el Acto 2, `Active 13` y `Active 15` **no son sensores de fondo**, sino una trampa/bloque que cae sobre el jugador (no comparte `handle` ni imagen con A1):
- **A2 #143:** ejecuta un `ForEach` `'main'` sobre `Active 13` cada tick.
- **A2 #144:** si bandera `4` está `off` y `player.x > X('Active 13')`, enciende bandera `5`.
- **A2 #145:** si bandera `5` está `on`, mueve `Active 13` hacia abajo a **`+1 px/tick`** (`y += 1`).
- **A2 #146:** cuando `Active 13` solapa `Active 15`, apaga bandera `5` y enciende bandera `4` (se detiene).
- **A2 #136–#137:** si `Player_SensorTopBig` toca `Active 13`: con `L == 1` causa muerte (`R = 2`, aplastamiento); con `L == 0` causa daño normal (`R = 1`).
- **Nota:** `Active 15` de `(735, 2237)` no tiene ningún `Active 13` encima con la misma X.

### Base reutilizable
- En Acto 1: equivalente a un disparador de cambio de fondo (`outside`/`inside`), sin lógica propia más allá de escribir `background`.
- En Acto 2: bloque/techo descendente aplastante (`SolidObject` / `ZoneObject` con tope inferior en su marcador `Active 15`).

---

## Resumen de defectos y diferencias entre actos

| # | Acto | Evento / objeto | Descripción | Criterio / responsable |
|---|---|---|---|---|
| 1 | 2 | A2 #1330 (`Quicksand`) | Omite la guarda `M != 20` presente en A1 #1506 al saltar dentro de la arena. | Usar la guarda de A1. |
| 2 | 1, 2 | A1 #1508; A2 #1332 (`Quicksand`) | Colocado en `L3` en el frame, pero los eventos lo mueven cada tick a `L2` (`code=61 [3]`) al frente. | Unificar capa al portar. |
| 3 | 2 | A2 #66 (`Oil Ocean`) | Además de `oilval A += 1`, suma `Active 12 A += 1`, alterando la velocidad de un badnik. | Error claro: no tocar `Active 12`. |
| 4 | 1, 2 | A1 #291, #293, #299, #304; A2 #75, #77, #86, #91 | Las tuberías de aceite tocan banderas de `Active 55/68/69/72/73/75/76/77`, que en esta zona son objetos distintos/de jefe. | Ignorar esas escrituras de bandera. |
| 5 | 2 | `oiltube`/`tubeleft*`/`tubedown` | En A2 las dos redes centrales están juntas y faltan hotspots/tamaños en `frame16.json` para confirmar cada giro intermedio (`tubeleft 3 (791,530)` incluido). | Medir al exportar sprites. |
| 6 | 1, 2 | A1 #1809, #1811, #1815, #1817; A2 #1633, #1635, #1639, #1641 | `uppipecover`/`downpipecover` se ocultan/muestran de forma global, y en A2 `downpipecover` se duplica en `L1` y `L3`. | Actuar por tubería. |
| 7 | 1, 2 | `oilval`, `ExtraValues A/B` | Variables únicas globales: rompen multijugador si hay dos jugadores (regla 6c). | Guardar estado por jugador. |
| 8 | 1 | A1 #326 (`switch 2`) | No apaga la bandera `1` cuando `L == 0` (a diferencia de A1 #329 y A2 #118). | Añadir `L == 0` como en A2. |
| 9 | 1, 2 | `switch`, `switchdoor1`, `Active 2` (y `switchdoor 2` en A2) | Colocados fuera del frame en ambos actos; `switchdoor 3` en A2 está dentro pero sin eventos. | Contenido muerto / revisar con Zuy. |
| 10 | 2 | A2 #123 (`ExtraValues O`) | Con Super resta `-2`/tick sin cota inferior `>= 0`. | Acotar `O >= 0`. |
| 11 | 2 | A2 #129 (`Boss Destroy 2`) | Con paso `-4` y guarda `A > 30`, baja de `32` a `28` en lugar de detenerse en `30`. | Fijar tope `max(30, A - 4)` si se busca `30` exacto. |
| 12 | 2 | A2 #132–#134 (`batL` → `Butterfly`) | Exige `O == 1800` exacto y crea `Butterfly` en `(0, 14)` / `(0, 13)`, donde A2 #1746–#1749 la destruyen por distancia. | Revisar spawn con Zuy. |
| 13 | 1, 2 | `Active 13` / `Active 15` | En A1 son sensores de fondo (`background = 0/1`); en A2 son una trampa descendente aplastante (`+1 px/tick`). | No compartir código entre actos. |
