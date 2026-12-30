# Wood Works: guía de enemigos y jefes (T414 / A424)

Acto 1 = frame 13 del `.mfa` (2604 eventos, `.scratch/ww/ev13.txt`, `out/act1.json`). Acto 2 = frame 14 (2810 eventos, `.scratch/ww/ev14.txt`, `out/act2.json`). Referencia de unidades, variables del jugador y criterios de conversión: `docs/eventos/peak-panic.md` («Cómo leer los datos») y `docs/eventos/wood-works.md`.

- `A1 #n` / `A2 #n`: número de evento exacto en `ev13.txt` / `ev14.txt`.
- Sumandos por evento (`X + 0.75`, `vy + 0.2`): `px/tick` exactos (60 ticks/s).
- Velocidad del movimiento integrado de Fusion (`code=6`, `speed n`): `n / 8` px/tick (**ESTIMADO**, según `peak-panic.md`).
- Temporizadores `every n` (ms) a ticks (**ESTIMADO**, según `peak-panic.md`): `30 ms ≈ 2`, `40 ms ≈ 2`, `60 ms ≈ 4`, `110 ms ≈ 7`, `200 ms = 12`.
- Direcciones de Fusion (`code=23`): `direction(1)` = derecha (0), `direction(65536)` = izquierda (16), `direction(65537)` = izquierda o derecha al azar.
- Códigos de dibujo: `code=26` ocultar, `code=27` mostrar, `code=57` traer al frente de su capa, `code=58` enviar al fondo de su capa, `code=61 [n]` mover a la capa `n` de Fusion (capa `n - 1` del layout), `code=87` escala vertical, `code=88` ángulo en grados.
- Banderas: `-24` = off, `-25` = on, `35` = activar, `36` = desactivar.
- «Plantilla fuera del frame»: instancia colocada con `x < 0`, `y < 0` o más allá de `15000 × 2500`, que no participa en juego salvo que un evento la cree o teletransporte.

---

## Reglas comunes de los badniks de Wood Works

Valen para `sawfly`, `flybot`, `worm`, `monkeypos` y peces (`Active object 28`/`29`), salvo las diferencias anotadas en cada sección:

- **Daño al jugador:** si `Player_CharacterSensor` toca al badnik con `Z == 0` (no ataca) y `R == 0` (no está ya herido), pone `R = 1`.
- **Destrucción:**
  - Atacando (`Z == 1`) o invencible (`EvenMoreValues!.C > 0`): destruye el badnik, crea `Effects_Explosion01` en `(0, 0)` y `badnikkillpoints` en `(0, 0)`, suena `Sound_Destroy`, suma `+1` a `NewVolumeController.B` (cadena de puntos) y rebota al jugador con `vy = min(-vy, -5) + Player_Others.H * 2` (`H = 1` bajo el agua; en `worm` falta el término `+ H * 2`).
  - **Sacudida** (`Player_Others.M > 0`) dentro del rango `±170 X`, `±130 Y`: destruye sin rebote, mismos efectos y cadena.
  - **Pájaro de Super Tails** (`GlobalVal(1:B) == 1`, `Player_Others.A == 1`, `tailsbird` solapa al badnik): destruye sin rebote, mismos efectos y cadena.
  - **Hélices de Tails volando** (`Player_Others.Y == 20`, `Player_SensorTopBig` solapa al badnik): destruye, pone `vy = 3`, mismos efectos y cadena (presente en `flybot`, `monkeypos`, `Active object 28` solo A1 y `Active object 29`; ausente en `sawfly` y `worm`).
- **Parpadeo:** los badniks mueren de 1 golpe y no parpadean.

---

## Enemigos

### 1. `sawfly` y `tinysaw` (avispa con sierra)

**IDs y posiciones** (capa 1 en ambos actos; `sawfly` 33×59, `tinysaw` 28×28):

| Objeto | Acto 1 (`handle` / `id`, `(x, y)`) | Acto 2 (`handle` / `id`, `(x, y)`) |
|---|---|---|
| `sawfly` | `h1745`, 4 instancias: `478` `(1138, 1168)`, `501` `(8384, 1210)`, `520` `(2905, 1270)`, `775` `(12496, 1983)` | `h2107`, 6 instancias: `317` `(8564, 988)`, `374` `(5114, 1173)`, `400` `(11101, 1259)`, `432` `(1012, 1368)`, `486` `(391, 1646)`, `697` `(4183, 2229)` |
| `tinysaw` | `h1944`, 1 instancia: `491` `(1136, 1182)` | `h1944`, 1 instancia: `488` `(390, 1660)` |

**Eventos:** A1 `#1627–#1646`; A2 `#1804–#1823` (idénticos).

**Estados y contadores (`sawfly`):**
- Inicio (A1 `#1628`, A2 `#1805`): `A = x0`, `B = y0`, `C = y0`.
- Bandera `0` = activo/persiguiendo. Se apaga cada tick mientras `Player_Others.I == 0` (jugador vivo, A1 `#1629`, A2 `#1806`) y se vuelve a encender si el jugador entra en `±230 X`, `±130 Y` (A1 `#1631`, A2 `#1808`).
- Variables: `A` = posición X acumulada; `B` = Y base; `D` = velocidad X (`px/tick`); `E` = ángulo de vaivén (`0..359`°); `G` = desplazamiento vertical de picado (`px`).

**Movimiento y ataque:**
- Cada tick (A1 `#1630`, A2 `#1807`): `x = A`, `y = B + cos(E) * 3 + G`, `A += D`, `E = (E + 3) mod 360`.
- Con bandera `0` off: `D = 0` (A1 `#1635`, A2 `#1812`).
- Con bandera `0` on:
  - Si `sawfly.X < px - 16` y `D < 1.5`: `D += 0.05` px/tick² (A1 `#1632`, A2 `#1809`).
  - Si `sawfly.X > px + 16` y `D > -1.5`: `D -= 0.05` px/tick² (A1 `#1633`, A2 `#1810`).
  - Orientación: `D < 0` izquierda, `D > 0` derecha (A1 `#1636–#1637`, A2 `#1813–#1814`).
  - Posiciona `tinysaw` en `(0, +12)` relativo a `sawfly` y lo envía al fondo de la capa (`code=58`, A1 `#1634`, A2 `#1811`).
- **Picado:** si el jugador está vivo (`Player_Others.I == 0`), debajo (`sawfly.Y < py - 32`) y en `±48 X`: `G += 0.5` px/tick sin tope inferior (A1 `#1639`, A2 `#1816`). Si el jugador muere (`Player_Others.I > 0`) y `G > 0`: `G -= 0.5` (A1 `#1638`, A2 `#1815`).

**Daño, muerte, sonido y dibujo:**
- `tinysaw` daña al jugador (`R = 1`) aunque el jugador esté atacando (`Z == 1`), siempre que `R == 0` (A1 `#1640`, A2 `#1817`).
- `sawfly` daña con `Z == 0` y `R == 0` (A1 `#1641`, A2 `#1818`).
- Muere por: ataque (`Z == 1`) **solo si NO toca `tinysaw`** (A1 `#1645`, A2 `#1822`), invencibilidad (`EvenMoreValues!.C > 0`, A1 `#1644`, A2 `#1821`), sacudida en `±170 X / ±130 Y` (A1 `#1643`, A2 `#1820`), o `tailsbird` de Super Tails (A1 `#1642`, A2 `#1819`). No tiene evento de hélices de Tails.
- Al morir: explosión `Effects_Explosion01`, `Sound_Destroy`, `badnikkillpoints`, cadena `+1`, rebote `min(-vy, -5) + H * 2` (en ataque/invencible), y mueve `tinysaw` a `(-38, 1504)`.
- Dibujo: `sawfly` delante de `tinysaw` (`tinysaw` con `code=58`). Animaciones/fotogramas internos: **SIN CONFIRMAR**.

**Defectos del original:**
1. En A1 `#1631` y A2 `#1808`, al activarse `sawfly` ejecuta `flybot (code=5)` y `flybot (code=6) [1]` (arranca todos los `flybot` del acto a velocidad 1; residuo de copiar/pegar). No migrar.
2. En el original existe una sola instancia compartida de `tinysaw` que salta entre `sawfly` activas y al morir una se aparca en `(-38, 1504)`. En el port conviene dar una sierra propia a cada `sawfly` y destruirla con ella.

**Parecido ya portado:** ninguno exacto; la base voladora más cercana es `port/engine/simulation/objects/badniks/buzzbomber.gd` (difiere totalmente en movimiento: `sawfly` persigue con aceleración `±0.05` hasta `±1.5`, oscila en Y con `cos * 3`, pica hacia abajo y lleva sierra mortal debajo).

---

### 2. `flybot` (mosca/robot volador de persecución)

**IDs y posiciones** (capa 1 al colocarse, pasa a capa 3 al iniciar; 31×22):

| Acto | `handle` | Instancias dentro del frame (`id`, `(x, y)`) | Plantillas fuera del frame |
|---|---|---|---|
| Acto 1 | `h1832` (`q[87]`) | 7: `89` `(6565, 148)`, `281` `(9598, 617)`, `445` `(2182, 1018)`, `537` `(2395, 1328)`, `545` `(13310, 1378)`, `596` `(4148, 1474)`, `642` `(9392, 1597)` | ninguna |
| Acto 2 | `h2220` (`q[]`) | 8: `167` `(5766, 448)`, `213` `(7962, 596)`, `343` `(2403, 1079)`, `363` `(2510, 1133)`, `422` `(7620, 1331)`, `438` `(7537, 1391)`, `687` `(11712, 2188)`, `743` `(12242, 2352)` | 1: `25` `(1244, -264)` |

**Eventos:** A1 `#1762–#1785` (y residuo en `#1631`, `#2377`); A2 `#1943–#1966` (y residuo en `#1808`, duplicado de sacudida en `#1994`).

**Estados y contadores:**
- Inicio (A1 `#1763`, `#1776`; A2 `#1944`, `#1957`): detenido (`code=4`), al frente (`code=57`), capa 3 (`code=61 [3]`), `L = Random(30)`.
- **Parado / En marcha** (movimiento integrado de Fusion, tipo Bouncing Ball — **SIN CONFIRMAR**):
  - Se detiene (`code=4`) si sale de `±180 X` o `±150 Y` respecto al jugador (A1 `#1769–#1772`, A2 `#1950–#1953`).
  - Si está detenido (`code=-7`) y el jugador entra en `±170 X`, `±130 Y`: arranca (`code=5`) con `speed = 1` (`≈ 0.125 px/tick`, **ESTIMADO**, A1 `#1773`, A2 `#1954`).
- **Aceleración:** cada `30 ms` (`≈ 2 ticks`, **ESTIMADO**), si `1 <= speed < 13`, sube `speed += 1` (A1 `#1775`, A2 `#1956`, hasta `speed = 13 ≈ 1.625 px/tick` **ESTIMADO**). Nota: en el volcado `code=-15` y `Dir('flybot') + 1` en `code=6` es el lector de velocidad (`speed`), **ESTIMADO** comprobar en `.mfa` si en el original `code=6 [Dir + 1]` acelera con `speed` o lee la dirección (**SIN CONFIRMAR**).
- **Límite bajo el agua:** si `flybot.Y >= Master_Level.B` y `speed > 6`, fija `speed = 6` (`≈ 0.75 px/tick`, **ESTIMADO**, A1 `#1774`, A2 `#1955`).
- **Reapuntado:** mientras el jugador no está muerto (`M != 9`), `K += 1` cada tick (A1 `#1777`, A2 `#1958`). Cuando `K > 40 + L`: `K = 0`, `L = Random(30)` y apunta hacia el jugador (`code=14` «Look at (0,0)» relativo al jugador, A1 `#1778`, A2 `#1959`).

**Daño, muerte, sonido y dibujo:**
- Daña con `Z == 0`, `R == 0` (A1 `#1780`, A2 `#1961`).
- Muere por: hélices de Tails (`Y == 20`, `SensorTopBig`, `vy = 3`, A1 `#1779`, A2 `#1960`), sacudida en `±170 X / ±130 Y` (A1 `#1781`, A2 `#1963`), Super Tails `tailsbird` (A1 `#1782`, A2 `#1962`), invencibilidad (A1 `#1783`, A2 `#1964`) o ataque `Z == 1` (A1 `#1784`, A2 `#1965`). Rebote: `min(-vy, -5) + H * 2`. Sonido `Sound_Destroy`, `Effects_Explosion01`, `badnikkillpoints`, cadena `+1`.
- **Cambio dinámico de capa (dibujo):** normalmente en capa 3 de Fusion (delante del nivel); cuando entra en `±32 X` y `±32 Y` del jugador pasa a capa 2 (`code=61 [2]`, A1 `#1764`, A2 `#1945`), y al salir de ese cuadrado vuelve a capa 3 (A1 `#1765–#1768`, A2 `#1946–#1949`).

**Diferencias entre actos / defectos:**
- A2 `#1994` duplica la muerte por sacudida (dando `+100` directos en lugar de `badnikkillpoints` y sin cadena); es código redundante porque A2 `#1963` ya la maneja antes. No migrar.
- A1 `#2377` (muerte de `Active object 28` por `tailsbird`) tiene un bug que destruye todos los `flybot` (`code=24`); corregido en A2 `#2576`. No migrar.
- En A2, la instancia `25` `(1244, -264)` está fuera del frame; ignorar.

**Parecido ya portado:** ninguno exacto; hereda de `port/engine/simulation/objects/badniks/badnik.gd`. No confundir con el `Fly bot` (con espacio) de Peak Panic, que aquí solo está como plantilla fuera del frame.

---

### 3. `wheelbotR 2`, `wheelbotR 3`, `worm` y `wormglownew` (gusano con topes y chispas)

> **Aclaración clave:** `wheelbotR 2` y `wheelbotR 3` **no son badniks propios**; son los **topes invisibles de patrulla de `worm`** (derecho e izquierdo respectivamente). Sus únicos eventos en todo el juego son A1 `#1665–#1666` y A2 `#1827–#1828`. El verdadero `Wheelbot` (con `wheelbotL`/`wheelbotR`, A1 `#1648–#1660`, A2 `#1907–#1919`) solo existe como plantilla fuera del frame en ambos actos (`A1 (2245, -41)`, `A2 (9630, -327)`), por lo que es contenido muerto.

**IDs y posiciones** (capa 1; cada `worm` 87×19 va flanqueado por un `wheelbotR 3` 25×25 a su izquierda y un `wheelbotR 2` 25×25 a su derecha):

**Acto 1 (`worm` `h1768`, `wheelbotR 3` `h1826`, `wheelbotR 2` `h1808`, 7 grupos):**

| # | `wheelbotR 3` (tope izq.) | `worm` (cuerpo) | `wheelbotR 2` (tope der.) |
|---:|---|---|---|
| 1 | `120` `(4620, 244)` | `122` `(4742, 251)` | `121` `(4845, 249)` |
| 2 | `314` `(5110, 663)` | `320` `(5230, 668)` | `316` `(5340, 666)` |
| 3 | `365` `(9852, 758)` | `368` `(9972, 763)` | `367` `(10082, 761)` |
| 4 | `552` `(8669, 1394)` | `556` `(8789, 1397)` | `553` `(8936, 1394)` |
| 5 | `567` `(1345, 1416)` | `571` `(1465, 1420)` | `569` `(1610, 1419)` |
| 6 | `723` `(12583, 1802)` | `725` `(12703, 1805)` | `724` `(12789, 1803)` |
| 7 | `749` `(1852, 1869)` | `751` `(1983, 1872)` | `750` `(2107, 1871)` |

**Acto 2 (`worm` `h2089`, `wheelbotR 3` `h1826`, `wheelbotR 2` `h1808`, 6 grupos):**

| # | `wheelbotR 3` (tope izq.) | `worm` (cuerpo) | `wheelbotR 2` (tope der.) |
|---:|---|---|---|
| 1 | `224` `(7465, 625)` | `226` `(7586, 628)` | `225` `(7721, 625)` |
| 2 | `401` `(8758, 1262)` | `408` `(8879, 1265)` | `402` `(8997, 1262)` |
| 3 | `443` `(3249, 1408)` | `446` `(3370, 1411)` | `444` `(3488, 1408)` |
| 4 | `457` `(11745, 1501)` | `461` `(11927, 1504)` | `458` `(12103, 1501)` |
| 5 | `522` `(8033, 1747)` | `524` `(8154, 1750)` | `523` `(8272, 1747)` |
| 6 | `525` `(511, 1756)` | `529` `(634, 1757)` | `526` `(772, 1756)` |

- `wormglownew` (`h1963`, 23×23): solo plantilla/efecto creado en ejecución.
- `Active object 5` (`h1763`, 82×27): plantilla fuera del frame (`A1 (665, -100)`), oculta siempre (ver abajo).

**Eventos:** A1 `#1662–#1700`; A2 `#1824–#1862` (idénticos).

**Estados y contadores (`worm`):**
- Inicio (A1 `#1663`, A2 `#1825`): `A = x0` (posición X en coma flotante). `B = 0` (hacia la derecha) o `1` (hacia la izquierda). Bandera `0` = cargando/emitiendo chispas.
- Cada tick (A1 `#1664`, A2 `#1826`): `worm.X = A`.
- **Patrulla** (bandera `0` off):
  - Avanza solo cuando el fotograma de animación es `> 10` (avance a impulsos sincronizado con la animación de arrastre, **SIN CONFIRMAR** total de fotogramas y velocidad): con `B == 0`, `A += 0.75` px/tick (A1 `#1667`, A2 `#1829`); con `B == 1`, `A -= 0.75` px/tick (A1 `#1668`, A2 `#1830`).
  - Al tocar `wheelbotR 2` con `B == 0`: pasa a `B = 1` y mira a la izquierda (A1 `#1665`, A2 `#1827`).
  - Al tocar `wheelbotR 3` con `B == 1`: pasa a `B = 0` y mira a la derecha (A1 `#1666`, A2 `#1828`).
- **Activación del ataque de chispas (`wormglownew`):**
  - Mientras el jugador está en `±170 X`, `±130 Y`: `C += 1` por tick (A1 `#1669`, A2 `#1831`).
  - Cuando `C > 160` y el fotograma de animación es `>= 16`: activa bandera `0` (A1 `#1670`, A2 `#1832`).
- **Ataque (bandera `0` on):**
  - Mientras `D < 120`: animación `1`, `D += 1` por tick (A1 `#1671`, A2 `#1833`).
  - Cada `40 ms` (`≈ 2 ticks`, **ESTIMADO**) crea un `wormglownew` (A1 `#1672`, A2 `#1834`), que en el mismo tick se coloca a lo largo del lomo según `D` y el sentido `B`, con ruido `Random(8) - 4` en X e Y, y marca su bandera `0` (A1 `#1674–#1681`, A2 `#1836–#1843`):
    - `10 < D < 20`: `X ± 27` (`+` si `B == 0`, `−` si `B == 1`).
    - `20 < D < 30`: `X ± 10`.
    - `30 < D < 40`: `X ∓ 10`.
    - `40 < D < 50`: `X ∓ 28`.
  - Al superar `D > 50` con `E == 0`: reinicia `D = 10` y pone `E = 1` para hacer una **segunda pasada** de chispas (A1 `#1685`, A2 `#1847`).
  - En la segunda pasada, cuando `E == 1` y `D >= 80`: `D = 0`, `E = 0`, `C = 0`, animación `0`, bandera `0` off y reanuda animación (`code=16`, A1 `#1684`, A2 `#1846`).
- **Movimiento de `wormglownew`:** sube `Y -= 1` px/tick (A1 `#1683`, A2 `#1845`) y se destruye al alcanzar el fotograma `>= 7` (A1 `#1682`, A2 `#1844`).

**Daño, muerte, sonido y dibujo:**
- `worm` daña con `Z == 0`, `R == 0` (A1 `#1687`, A2 `#1849`).
- `wormglownew` daña con `R == 0` **incluso si el jugador está atacando** (A1 `#1688`, A2 `#1850`).
- `worm` muere por: ataque `Z == 1` (A1 `#1691`, A2 `#1853`), invencibilidad (A1 `#1690`, A2 `#1852`), sacudida en `±170 X / ±130 Y` (A1 `#1692`, A2 `#1854`), o `tailsbird` de Super Tails (A1 `#1689`, A2 `#1851`). Rebote: `min(-vy, -5)` (sin ajuste `+ H * 2` bajo el agua). No tiene evento de hélices de Tails.
- **Residuo `Active object 5`:** A1 `#1690–#1691` (A2 `#1852–#1853`) exigen `Active object 5` oculto (`code=-28`), pero A1 `#1699` (A2 `#1861`) lo oculta **siempre** cada tick al final del grupo, anulando A1 `#1695–#1698` (un antiguo escudo temporal de 60 ticks cada 180). En la práctica `worm` siempre es vulnerable cuando no toca `wormglownew`; no hace falta portar `Active object 5`.
- Dibujo: `worm` y `wormglownew` en capa 1; `wheelbotR 2`/`3` invisibles (solo topes lógicos).

**Parecido ya portado:** ninguno directo (`port/engine/simulation/objects/badniks/motobug.gd` patrulla con coseno sin topes ni chispas). Es un badnik nuevo.

---

### 4. `monkeypos` con sus brazos (`monkeytits`, `armleft 1–3`, `armright 1–3`)

**IDs y posiciones** (capa 1; `monkeypos` 25×31 es el pivote/ancla; `monkeytits` 25×37 es el cuerpo del mono y `armleft 1–3` / `armright 1–3` 8×8 son los 6 eslabones de los dos brazos, colocados como plantillas únicas fuera del frame):

| Acto | `monkeypos` (`h1845`) dentro del frame (`id`, `(x, y)`) | Plantillas fuera del frame |
|---|---|---|
| Acto 1 | 9: `124` `(11828, 257)`, `127` `(5791, 264)`, `339` `(2444, 699)`, `471` `(5437, 1141)`, `573` `(810, 1424)`, `599` `(6692, 1489)`, `627` `(8777, 1560)`, `798` `(3188, 2035)`, `830` `(9939, 2264)` | `monkeytits` `(4852, -94)`, `armleft 1–3` `(4852, -63..-47)`, `armright 1–3` `(4852, -39..-23)` |
| Acto 2 | 6: `136` `(3913, 321)`, `367` `(8233, 1141)`, `372` `(706, 1160)`, `439` `(2400, 1400)`, `465` `(9303, 1561)`, `647` `(11331, 2066)` | `monkeytits` `(581, -92)`, `armleft 1–3` `(581, -61..-45)`, `armright 1–3` `(581, -37..-21)` |

**Eventos:** A1 `#1740–#1761`; A2 `#1863–#1884` (lógica idéntica; solo cambia el orden interno de crear `badnikkillpoints` y sumar cadena en A2 `#1880–#1882`).

**Estados y contadores (`monkeypos`):**
- Inicio (A1 `#1743`, A2 `#1866`): `B = 1.0` (factor de estiramiento vertical de los brazos). `A = 0` (fase angular `0..359`°). `C = 0` (contador de cercanía del jugador). Bandera `0` = muerto.
- **Fase pendular:** cada tick, si `monkeypos.Y < Master_Level.B` (sobre el agua): `A = (A + 2) mod 360` (A1 `#1741`, A2 `#1864`); si `monkeypos.Y > Master_Level.B` (bajo el agua): `A = (A + 1) mod 360` (A1 `#1742`, A2 `#1865`). Además trae `monkeytits` al frente (`code=57`).
- **Estiramiento hacia el jugador:**
  - Vivo (bandera `0` off) y jugador en `±90 X`, `±180 Y`: `C += 1` (A1 `#1749`, A2 `#1872`). Al salir de esa caja: `C = 0` (A1 `#1750–#1753`, A2 `#1873–#1876`).
  - Cuando `C > 80` y `B < 1.7`: `B += 0.05` sobre el agua (A1 `#1748`, A2 `#1871`) o `B += 0.02` bajo el agua (A1 `#1747`, A2 `#1870`).
  - Cuando `C == 0` y `B > 1.0`: `B -= 0.05` sobre el agua (A1 `#1755`, A2 `#1878`) o `B -= 0.02` bajo el agua (A1 `#1754`, A2 `#1877`).

**Cinemática de piezas (A1 `#1744`, A2 `#1867`):**
Mientras está vivo (bandera `0` off) y el jugador está en `±230 X`, `±180 Y`, sea `θ = cos(A) * 80°`:
- `monkeytits`: `x = mx + sin(θ) * 60`, `y = my + cos(θ) * (60 * B)`.
- `armleft 1 / 2 / 3`: `x = (mx - 10) + sin(θ) * r`, `y = my + cos(θ) * (r * B)` con `r = 50, 30, 15`.
- `armright 1 / 2 / 3`: `x = (mx + 10) + sin(θ) * r`, `y = my + cos(θ) * (r * B)` con `r = 50, 30, 15`.
- Orientación de `monkeytits`: `0 < A < 180` mira a la izquierda (`65536`); `A > 180` mira a la derecha (`1`) (A1 `#1745–#1746`, A2 `#1868–#1869`).

**Daño, muerte, sonido y dibujo:**
- Solo `monkeytits` (el cuerpo) tiene colisión con el jugador; los 6 eslabones de brazo son decorativos.
- Daña con `Z == 0` (sin comprobar `R == 0` en el original, aunque el motor del jugador ya tiene invulnerabilidad), vivo y en rango `±230 X / ±180 Y` (A1 `#1760`, A2 `#1883`).
- Muere por: hélices de Tails (`Y == 20`, `SensorTopBig`, `vy = 3`, A1 `#1757`, A2 `#1880`), ataque `Z == 1` (A1 `#1758`, A2 `#1881`), o invencibilidad (A1 `#1759`, A2 `#1882`). No tiene eventos de sacudida ni de `tailsbird`.
- Al morir: activa bandera `0` en `monkeypos` (en el original aparca las piezas compartidas en `(5637, -43)`, A1 `#1756`, A2 `#1879`), crea `Effects_Explosion01`, `Sound_Destroy`, `badnikkillpoints`, cadena `+1`, rebote `min(-vy, -5) + H * 2`, y crea **6 restos `bossexplod 3`** (`h1887`, 8×8, `q[52]`), que salen volando con física de restos de `Qualifier:52` (velocidad `2 + Random(7)` izquierda/derecha, `vy = -3 - Random(8)`, `vy += 0.2` por tick, se borran en `Y > vista_inf + 50`; A1 `#172–#174`, A2 `#338–#340`).
- Dibujo: `monkeypos` (pivote/barra o ancla) y los 6 eslabones detrás; `monkeytits` al frente (`code=57`). En el port cada `monkeypos` debe instanciar su propio cuerpo y brazos en lugar de compartir una sola plantilla global.

**Parecido ya portado:** la geometría pendular recuerda a `port/levels/peak_panic/act_2/objects/pendulum_ball.gd`, pero aquí es un badnik destructible con estiramiento vertical dinámico `B` y dos brazos de 3 eslabones.

---

### 5. Peces (`FishSpawn`, `Fishspawn kill`, `Active object 28` y `Active object 29`)

El grupo A1 `#2372–#2404` / A2 `#2572–#2603` contiene **dos enemigos acuáticos**:
- **A) Pez saltarín** (`Active object 28`, 30×32), creado por `FishSpawn` (32×32) y cuyo generador se desactiva mediante `Fishspawn kill` (32×32).
- **B) Pez nadador perseguidor** (`Active object 29`, 32×30).

**IDs y posiciones** (capa 1):

| Objeto | Acto 1 (`handle`, `id` y `(x, y)`) | Acto 2 (`handle`, `id` y `(x, y)`) |
|---|---|---|
| `FishSpawn` (`h1982`) | 4 dentro: `767` `(5741, 1924)`, `768` `(6527, 1924)`, `816` `(12551, 2175)`, `817` `(3474, 2219)` + 2 fuera: `48` `(1296, -55)`, `498` `(-32, 1206)` | 2 dentro: `754` `(9163, 2413)`, `761` `(4273, 2510)` + 1 fuera: `89` `(2284, -31)` |
| `Fishspawn kill` (`h1767`) | 1 fuera: `835` `(4975, 2536)` (plantilla) | solo plantilla `(0, 0)` |
| `Active object 28` (`h1766`) | creado en ejecución | creado en ejecución |
| `Active object 29` (`h1781`) | 5 dentro: `788` `(4324, 2013)`, `800` `(2909, 2063)`, `809` `(4722, 2105)`, `818` `(12937, 2220)`, `828` `(8896, 2253)` | **0 dentro** (1 fuera: `65` `(2510, -102)`) |

#### A) Generador `FishSpawn` y pez saltarín `Active object 28`

- Inicio: `FishSpawn` y `Fishspawn kill` se ocultan siempre (A1 `#2083`, A2 `#2264`). `Active object 28` preexistente se destruye al cargar (A1 `#2373`, A2 `#2573`).
- **Generación:** mientras `FishSpawn` tiene bandera `0` off y el jugador está en `±200 X`, `±200 Y`: `A += 1` por tick (A1 `#2380`, A2 `#2579`). En `A == 100` crea un `Active object 28` en `(0, 0)` (A1 `#2381`, A2 `#2580`). En `A > 200` reinicia `A = 0` (A1 `#2385`, A2 `#2584`) → 1 pez cada 201 ticks.
- **Movimiento de `Active object 28`:**
  - Al crearse (bandera `0` off): activa bandera `0`, `A = -9` (`vy` inicial en px/tick), `B = y0`, `C = 0` (ángulo en grados) (A1 `#2382`, A2 `#2581`).
  - Cada tick (bandera `0` on): `A += 0.2` px/tick² (gravedad), `B += A`, `y = B`, ángulo = `C` (`code=88`, A1 `#2383`, A2 `#2582`).
  - Giro en el ápice: mientras `A >= -2` y `C > -540`: `C -= 15`°/tick (da vuelta y media hacia abajo, A1 `#2386`, A2 `#2585`).
  - Se destruye al caer bajo la vista con `A >= 0` y `B > Storyboard.expr_5 + 20` (A1 `#2384`, A2 `#2583`).
- **Daño y muerte de `Active object 28`:**
  - Daña con `Z == 0`, `R == 0` (A1 `#2375`, A2 `#2574`).
  - Muere por: sacudida en `±170 X / ±130 Y` (A1 `#2376`, A2 `#2575`), Super Tails `tailsbird` (A1 `#2377`, A2 `#2576`), invencibilidad (A1 `#2378`, A2 `#2577`), ataque `Z == 1` (A1 `#2379`, A2 `#2578`), y hélices de Tails (solo A1 `#2374`). Rebote: `min(-vy, -5) + H * 2`.
  - **Desactivación del generador (`Fishspawn kill`):** al morir por sacudida, `tailsbird`, invencibilidad o ataque, crea un `Fishspawn kill` en `(0, 0)` que cae `Y += 5` px/tick (A1 `#2387`, A2 `#2586`); cuando toca un `FishSpawn`, destruye ambos (A1 `#2388`, A2 `#2587`). Así el generador deja de sacar peces tras matar uno.
- **Diferencias entre actos / defectos:**
  1. A1 `#2374` permite matar `Active object 28` con las hélices de Tails (y olvida crear `Fishspawn kill`); A2 omite `#2374` por completo. **Corrección propuesta:** permitir muerte por hélices en ambos actos y crear `Fishspawn kill` (o marcar muerto el `FishSpawn` dueño).
  2. A1 `#2377` (`tailsbird`) destruye por error todos los `flybot` (`code=24`); A2 `#2576` lo corrige. No migrar el fallo de A1.

#### B) Pez nadador `Active object 29`

- Inicio (A1 `#2373`, A2 `#2573`): `A = x0`, `B = y0`, `E = 60` (amplitud X), `F = 1` (velocidad angular X en °/tick).
- **Patrulla (cada tick, A1 `#2387`, A2 `#2586`):**
  - `C = (C + 2) mod 360`; `y = max(B + sin(C) * 3, Master_Level.B)` (nunca sale por encima del agua).
  - `D = (D + F) mod 360`; `x = A + cos(D) * E`.
  - Orientación: `D >= 180` mira a la derecha (`1`); `0 < D < 180` mira a la izquierda (`65536`) (A1 `#2389–#2390`, A2 `#2588–#2589`).
- **Alerta / persecución (bandera `0`):**
  - Se activa (bandera `0` on) al entrar el jugador en `±60 X`, `±80 Y` (A1 `#2391`, A2 `#2590`). No vuelve a apagarse.
  - Con bandera `0` on: `E` sube `+0.2` por tick hasta `100` (A1 `#2394`, A2 `#2593`), `F` sube `+0.2` por tick hasta `5` °/tick (A1 `#2395`, A2 `#2594`), y `B` sigue la altura del jugador `±1 px/tick` (A1 `#2396–#2397`, A2 `#2595–#2596`).
  - **Burbujas:** con bandera `0` on, cada `60 ms` (`≈ 4 ticks`, **ESTIMADO**) crea `Bubble Small` en `(14, -1)` mirando a la izquierda o `(-15, 2)` mirando a la derecha (A1 `#2392–#2393` exigen `Bubble Small < 100` y jugador en `±130 X / ±120 Y`; A2 `#2591–#2592` omiten ambas comprobaciones — **defecto de A2**, usar la regla de A1).
- **Daño y muerte:** daña con `Z == 0`, `R == 0` (A1 `#2400`, A2 `#2599`). Muere por hélices de Tails (`vy = 3`, A1 `#2398`, A2 `#2597`), Super Tails `tailsbird` (A1 `#2399`, A2 `#2598`), sacudida en `±170 X / ±130 Y` (A1 `#2401`, A2 `#2600`), invencibilidad (A1 `#2402`, A2 `#2601`) o ataque `Z == 1` (A1 `#2403`, A2 `#2602`). Rebote: `min(-vy, -5) + H * 2`.
- **Diferencias entre actos:** en A2 la única instancia de `Active object 29` está fuera del frame `(2510, -102)`, así que solo aparece en el Acto 1.

**Parecido ya portado:** ninguno exacto (nuevo).

---

### 6. `crabfire` y `crabice` (cangrejo de fuego y hielo — contenido muerto en Wood Works)

**IDs y posiciones:**

| Objeto | Acto 1 | Acto 2 |
|---|---|---|
| `Active object 4` (`h1541`, 42×31, el cangrejo) | 1 plantilla fuera del frame `(1363, -135)` | 1 plantilla fuera del frame |
| `crabfire` (`h1562`, 6×6) | 2 plantillas fuera del frame: `282` `(-286, 620)`, `472` `(-38, 1150)` | 2 fuera: `172` `(-434, 490)`, `369` `(-185, 1146)` |
| `crabice` (`h1539`, 6×6) | 2 fuera: `273` `(-294, 595)`, `465` `(-261, 1125)` | 2 fuera: `177` `(-486, 492)`, `357` `(-193, 1121)` |

**Eventos:** A1 `#1857–#1886` y `#2448`; A2 `#2038–#2067` y `#2650` (idénticos entre sí y a Peak Panic A1 `#1878–#1907`).

- **Estado en Wood Works:** **contenido muerto / heredado de Peak Panic.** No hay ninguna instancia de `Active object 4` dentro del frame en ninguno de los dos actos, y ningún otro evento crea `Active object 4`, `crabfire` ni `crabice`. Además, A1 `#1859` / A2 `#2040` destruyen cualquier `Active object 4` con `X < 0`. No debe aparecer en los layouts de Wood Works.
- **Lógica (por referencia, ya portada):** patrulla `B = 0..280` (`+1` en `1..119` anim 1, quieto `121..139` anim 0, `-1` en `141..259` anim 1, quieto `261..279` anim 0; A1 `#1860–#1865`, A2 `#2041–#2046`); jugador en `±130 X / ±130 Y` con `G == 0` suma `E += 1`, `E > 40` inicia ataque `D = 1` (A1 `#1866–#1867`, A2 `#2047–#2048`); `D > 30` anim 6, en fotograma 11 pone `F = 10` (A1 `#1869`, `#1877`), creando 10 pares de `crabice` en `(+17, -12)` y `crabfire` en `(-17, -12)` (A1 `#1878`); `D > 120` vuelve a patrullar con `G = 80` (A1 `#1871`). Proyectiles: `speed = 4 + Random(8)` (`≈ 0.5–1.5 px/tick`, **ESTIMADO**), `vy = -(2 + Random(4))`, `vy += 0.25`, `y += vy / 2`, rebotan en terreno con `vy = -3`, desviables por escudo de fuego (`crabfire`) o eléctrico (`crabice`) con `vy = -8` y `speed += 5` (A1 `#1872–#1882`, A2 `#2053–#2063`). Cuerpo daña sin ataque ni invencibilidad y muere con `Z == 1` (`+100`, rebote `-vy` si `vy >= 0` o `min(vy, -6)` si `vy < 0`, A1 `#1883–#1885`) o sacudida (A1 `#2448`, A2 `#2650`).

**Parecido ya portado:** **ya portado completo** en `port/engine/simulation/objects/badniks/fire_ice_crab.gd`. No requiere código nuevo ni instanciarse en Wood Works.

---

## Jefes

### 7. Eggman del Acto 1 (`Active 64`, 6 golpes — prensa/taladro y discos)

#### ¿Se usan `Boss Cannon L/R` y `bossdisk` en el Acto 1?
- **`Boss Cannon L` (`h883`, id `24`, `(15206, -176)`) y `Boss Cannon R` (`h969`, id `23`, `(14773, -177)`):** **NO se usan** en ningún acto de Wood Works (`0` eventos en `ev13.txt` y `ev14.txt`; restos de Final Fall).
- **`bossdisk` (`h1991`, 64×64):** **SÍ se usa en el Acto 1.** Aunque la instancia del layout (`id 42`, `(14983, -80)`) es una plantilla fuera del frame destruida al cargar (A1 `#2142`), Eggman crea nuevos `bossdisk` durante la pelea en A1 `#2158–#2159` y dañan al jugador en A1 `#2184`. En el Acto 2 **NO se usa** (aunque su plantilla `id 138` esté dentro del frame en `(13668, 348)`, A2 `#2323` la destruye al inicio y nada crea otra).

#### IDs y posiciones (Acto 1, capa 1)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `Activate boss camera` | `h1096` | `303` `(13956, 650)` | inicio del encuadre de jefe |
| `Activate boss camera min` | `h1099` | `302` `(14225, 649)` | centro/mínimo X de la arena |
| `Active 64` | `h1989` | `188` `(14227, 398)` | cuerpo principal de Eggman (67×60) |
| `Active object 3` | `h1800` | `152` `(14194, 328)` | bloque/taladro inferior acoplado (`q[15, 16]`, 58×55) |
| `Active 20` | `h1812` | `190` `(14230, 407)` | pistón vertical extensible (10×1) |
| `Active 21` | `h1893` | decor `(14522, 232)` | pieza auxiliar (58×37, ver nota de defecto) |
| `Active 88` / `Active 89` | `h1769` / `h1773` | `227` `(14369, 498)`, `228` `(14087, 499)` / `186` `(14087, 397)`, `187` `(14369, 397)` | sierras/bloques laterales de la arena (64×64) y sus guías (11×108) |
| `bossdisk` | `h1991` | plantilla `42` `(14983, -80)` | disco/sierra horizontal (64×64) |
| `Active 93–97` (`q[66]`) | `h1869, 1785, 1792, 1796, 1984` | creados en ejecución | 5 esquirlas/proyectiles disparados por `Active object 3` |
| `Active object 12` | `h862` | creado en ejecución | nave de huida (55×50) |
| `bossexplod1`, `3`, `4` (`q[52]`) | `h1811, 1816, 1807` | creados en ejecución | restos giratorios al derrotarlo |
| `Fire Ball`, `Active 65` | `h890`, `h895` | `37` `(15107, -109)`, `38` `(15197, -99)` | **muertos:** `#2142` destruye `Fire Ball` y nada crea otra |
| `Active 44` / `Active object 18` | `h978` / `h1121` | `(14557, 585)` / `(14571, 665)` | cápsula de fin de acto |

#### Cámara y música (A1 `#1921–#1941`, `#1995–#1999`, `#2133–#2141`)
- Cuando `Master_Camera.A > X('Activate boss camera')` (`13956`): `Activate boss camera.A = 1` (`#2133`), bloquea retroceso izquierdo (`#1932`).
- Cuando `Master_Camera.A > X('Activate boss camera min')` (`14225`): `Activate boss camera min.A = 1`, `Activate boss camera.A = 0` (`#2135`), fija la X de la cámara en el borde de arena (`#1937`) y devuelve el adelanto `Master_Camera.G` a 0 (`#1927–#1928`).
- `Activate boss camera.B` sube `+1/tick` hasta `100` (`#2137–#2138`), elevando la vista `B / 2` = hasta `50 px` (`#1938`).
- Música: con `Activate boss camera min.A == 1` y `B > 0`, baja el volumen del canal 32 (`Wood Works Act 1`) `-1/tick` hasta `0` (`#2140`). Cuando llega a `0` **y el jugador está en el suelo (`L == 1`)** y vivo (`M != 9`): detiene el canal 32, pone volumen `70`, reproduce `boss` en bucle y activa el grupo 224 (`#2141`). Nota: en el port, como en Peak Panic (`eggman_cyclone.gd`), no es obligatorio exigir `L == 1` si ya se decidió así en A270.

#### Máquina de estados y contadores (A1 `#2142–#2210`)
- **Carga del acto (`#2142`):** `Active 64` oculto, `O = 6` (golpes), `F = 4`, `G = 38`, destruye `Fire Ball`, `Boss Destroy`, `Boss Explosion`, `Active object 12`, `bossdisk`, `Active 93–97`.
- **Activación del grupo 224 (`#2144`):** guarda `A = y0` (`398`), `B = x0` (`14227`), muestra `Active 64`, fija `U = 260`, `T = 30` (amplitud X del vaivén).
- **Entrada (`#2147`, `#2150–#2151`):**
  - Mientras `D < 120`: `A += 1` px/tick y `D += 1` (baja `120 px`, hasta `y = 518`).
  - Con `D == 120`: `H += 1` y guarda `R = A`; al pasar `H > 60` activa bandera `0` (empieza el combate).
- **Posición en combate (bandera `2` off, `#2148–#2149`):**
  - `x = B + sin(I) * 30` (`T = 30`).
  - `y = A + sin(C) * 3 - cos(K) * 20` (`K` siempre 0 → `-20 px` fijos).
  - Si `X < 136` y bandera `1` off: `C = (C + 2) mod 360`.
  - Piezas acopladas cada tick (`#2210`): `Active object 3` en `(Active 64.X, Active 64.Y + 5 + Active 64.X_altval)`; `Active 20` en `(0, 0)` relativo a `Active 64` (enviado al fondo `code=58`, escala Y = `Active 64.X_altval + 10`); `bossdisk` al fondo (`code=58`).
- **Ciclo de combate (bandera `0` on, `Q` y `S` suben `+1/tick`, `#2152`):**
  - **Fase 1 — Vaivén y discos (`S < 700`):**
    - `I = (I + 1) mod 360` (`#2156`). Orientación de `Active 64`, `Active object 3` y `Active 20`: derecha si `0 < I < 90` o `I > 270`, izquierda si `90 < I < 270` (`#2153–#2155`).
    - Cada `Q > 200` ticks (`#2157`): `Q = 0`, `R = Random(2) + 1`, activa bandera `0` de `Active object 3`:
      - `R == 1` (`#2158`): crea `bossdisk` en `(14018, 639)` dirección derecha (`1`), `speed = 30` (`≈ 3.75 px/tick`, **ESTIMADO**, aunque `#2145` lo sobreescribe cada tick a `speed = 20 ≈ 2.5 px/tick`, **ESTIMADO**).
      - `R == 2` (`#2159`): crea `bossdisk` en `(14459, 639)` dirección izquierda (`65536`), misma velocidad.
      - `bossdisk` se destruye si `X > 14600` o `X < 11350` (`#2160–#2161`).
  - **Fase 2 — Extensión del brazo/taladro (`760 < S < 960`, `#2167`, `#2170`):**
    - Mientras `X < 136`: `X += 4` px/tick (`34 ticks` para extender `136 px`), desactiva bandera `0` de `Active object 3`.
    - Al llegar a `X == 136` (una vez, `#2170`): sacudida `Player_Others.M = 30`, sonidos `Impact1` y `Rumbling`.
  - **Fase 3 — Retracción y disparo (`S > 960`, `#2164–#2166`, `#2172`):**
    - Mientras `X > 0`: `X -= 4` px/tick y `A += 3` px/tick (`34 ticks`, baja `A` en `102 px`!). Al llegar a `X == 0`, activa bandera `0` de `Active object 3` (`#2165`).
    - En `S > 1060` (una vez, `#2164`): `Active object 3.A = 1`, lo que dispara `#2172` (una vez): sonido `Shoot1`, trae `Active 21` al frente y crea 5 esquirlas (`Qualifier:66`) relativas a `Active object 3`: `Active 93` en `(1, 16)`, `Active 94` en `(12, 16)`, `Active 95` en `(-5, 17)`, `Active 97` en `(22, 14)`, `Active 96` en `(-13, 9)`. Su movimiento es integrado de Fusion (**SIN CONFIRMAR**); se destruyen al bajar de `Storyboard.expr_5 + 50` (`#2178`).
    - En `1160 < S < 1210` (`49 ticks`, `#2163`): `A -= 2` px/tick (sube `98 px`, casi compensando los `102 px` bajados en `#2166`).
    - En `S > 1240` (`#2162`): `S = 0`, `Active object 3.A = 0` y repite el ciclo.
- **Peligros laterales de la arena (`Active 88`/`89`, `#1602`, `#1607`, `#1891`):**
  - `Active 88` y `89` oscilan verticalmente alrededor de su `y0`: `B = (B + 1) mod 360`, `y = y0 + cos(B) * 50`. Mientras `Active 64.O > 0`, tocar `Active 88` daña al jugador (`R = 1`, `#1891`).

#### Daño, invulnerabilidad, derrota y fin (A1 `#2173–#2209`, `#168–#178`)
- **Qué daña al jugador** (siempre que `Active 64.O > 0`, no Super `Player_Others.A == 0`, `R == 0`):
  - `Active 93–97` (`#2179–#2183`), `bossdisk` (`#2184`), `Active 88` (`#1891`).
  - `Active 64` si `N == 0` y `Z == 0` (`#2185`).
  - `Active object 3` por debajo (`Player_SensorTopBig`) si `N == 0` y `Active 21.A == 0` (`#2186`; además pone `Active 64.Z = 10`, lo que activa bandera `0` de `Active object 3` durante 10 ticks, `#2168–#2169`).
- **Qué daña al jefe** (`O > 0`, `N == 0`; cada golpe: `O -= 1`, `N = 40` ticks de invulnerabilidad, sonido `2c`):
  - Super (`Player_Others.A == 1`) con `Player_CharacterSensor`: `vy = -5` (`#2191`).
  - Atacando (`Z == 1`) contra `Active 64`: `SensorTopBig` → `vy = 4` (`#2188`); `SensorLeftBig` → `vx = 3, vy = -2` (`#2189`); `SensorRightBig` → `vx = -3, vy = -2` (`#2190`).
  - Cayendo en salto (`vy > 0`, estado `M == 1`) sobre `Active 64`: `SensorLeftBig + SensorBottomBig` → `vx = 4, vy = -5` (`#2192`); `SensorRightBig + SensorBottomBig` → `vx = -4, vy = -5` (`#2193`); solo `SensorBottomBig` → `vy = -5` (`#2194`).
  - `Active object 3` con `SensorTopBig` si `M == 1` y `Active 21.A == 1` (`vy = 4`, `#2187` — **SIN CONFIRMAR** si `Active 21.A` puede ser 1; ningún evento lo escribe, parece código muerto).
- **Parpadeo / animaciones:**
  - `Active 64`: `N > 0` → `N -= 1`, animación `1` (`#2198`); `N == 0` → animación `0` (`#2199`).
  - `Active object 3`: con `A == 0`: anim `0` (`N == 0`, `#2173`) o anim `2` (`N > 0`, `#2175`); con `A == 1`: anim `1` (`N == 0`, `#2176`) o anim `5` (`N > 0`, `#2177`).
- **Derrota (`O == 0`, `#2200–#2209`, `#168–#178`):**
  - Activa bandera `2` (detiene movimiento), fija `M = 2000`, `S = 0`, `Q = 0`, destruye `Fire Ball`/`Active 65`, suma `P += 1` cada tick (`#2171`, `#2200–#2201`).
  - Mientras `0 < P < 80`: cada `110 ms` (`≈ 7 ticks`) sonido `2c` y crea `Boss Explosion` en `Active 64 + (Random(64)-32, 15 + Random(48)-24)` (`#2202`, `#2204`, `#2208–#2209`); cada `200 ms` (`12 ticks`) crea `Effects_Explosion01` en `(0, 0)` (`#2203`).
  - En `P == 80` (`#2205`): sonido `39lo`, detiene canal 32 (`boss`), crea `Boss Destroy` en la esquina superior izquierda de la vista (`Storyboard.expr_2`, `expr_4`).
  - En `P == 120` (`#2206`, `#168`): destruye `Boss Destroy`, `Active 93–97` y `Active 20`; oculta `Active 64` y `Active object 3`; crea `Active object 12` (nave de huida: `y -= 1`, `vx` acelera `+0.05` hasta `3` px/tick, `#2145–#2146`) y `bossexplod4` (`#168`, al caer con `vy > 2` y tocar terreno estalla en `Effects_Explosion01`, `39lo`, sacudida `15`, `bossexplod3` en `(13, 4)` y `bossexplod1` en `(-5, 5)`, `#178`; todos giran `+3°/tick`, `#175–#177`).
  - En `P == 160` (`#2207`): fija `EvenMoreValues!.I = 1`, lo que dispara `#2243` (`EvenMoreValues!.J = 1` en modo cápsula `H == 2`), bajando `Activate boss camera.B -= 5/tick` (`#2136`) y avanzando `Master_Camera.M += 2/tick` hasta `Active object 18` (`#1939–#1940`) para liberar el paso a la cápsula `Active 44`.

**Parecido ya portado:** comparte el armazón de llegada, música, cámara, rebotes y secuencia de derrota `P = 0..160` con `port/levels/final_fall/act_1/boss/eggman_boss.gd` y `port/levels/peak_panic/act_1/boss/eggman_cyclone.gd` (hereda de `BossActor`), pero la mecánica de combate (taladro extensible, `bossdisk` y 5 esquirlas) es nueva.

---

### 8. Fang del Acto 2 (`Active 98`, `fangboss`, 8 golpes — exclusivo de Knuckles)

> **Regla de personaje (A2 `#197`):** al cargar el acto, si `GlobalVal(1:B) != 2` (Sonic o Tails), el original teletransporta `Active 98`, `Active 99`, `fangboss`, `fangstart` y `Active 102` a `Y = -300` y destruye `Active object 30, 32–35`, `Active 100, 101, 103`, `Active 61` y `Active object 26`. **Este sub-jefe solo existe jugando con Knuckles.** (Ver defecto sobre `Active 102` en la sección de Eggman A2.)

#### IDs y posiciones (Acto 2, capa 1)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `fangstart` | `h921` | `202` `(10432, 552)` | disparador izquierdo de entrada (16×208) |
| `fangboss` | `h1062` | `203` `(10622, 558)` | punto donde se detiene el jugador (16×208) |
| `fangboss 2` | `h1014` | `262` `(10351, 731)` | suelo de colisión de los restos `bossmash` (784×38) |
| `Active 98` | `h2028` | `248` `(10712, 679)` | cuerpo de Fang, 8 golpes (60×91) |
| `Active 99` | `h2098` | `205` `(10601, 562)` | módulo superior/torreta eléctrica móvil (62×27) |
| `Active 100`, `101`, `103` | `h2121, 2018, 2064` | plantillas `76, 81, 87` `(10610, -62/-48/-34)` | 3 satélites/esferas orbitando `Active 98` (14×14, `q[84]`) |
| `Active object 30` | `h2030` | `258` `(10728, 715)` | descarga eléctrica fija (54×65) |
| `Active object 32`, `33`, `34` | `h2022, 2013, 2023` | `211` `(10599, 577)`, `206` `(10574, 564)`, `207` `(10625, 564)` | 3 rayos verticales acoplados a `Active 99` (25×160/173) |
| `Active object 35` | `h2029` | `265` `(10630, 732)` | rayo horizontal de suelo (507×25) |
| `Active 61` | `h2230` | `1/2` en `(10713, 670)` | peligro pegado al cuerpo de Fang (23×72) |
| `fangescape` | `h1376` | plantilla `77` `(10990, -61)` | nave de huida (55×57) |
| `bossmash 6–13`, `crabexplode1` | `h2033..2216`, `h1074` | creados en ejecución | restos giratorios (`q[52]`) y explosiones |

#### Entrada, cámara y música (A2 `#200–#217`, `#261–#264`, `#2112–#2116`)
- **Entrada (`fangstart` banderas 0..4):** idéntica a `FangBoss` de Final Fall y Peak Panic:
  - Al tocar `fangstart`: bandera `0` on, quita control al jugador, estado `M = 0`, guarda volumen del canal 32 en `fangstart.G` (`#200`).
  - Camina a la derecha (`vx += 0.08` si `< 2`, `-= 0.2` si `> 3`, `#203–#204`) mientras `fangstart.B` sube `+1/tick` hasta `50` (`#202`).
  - Al tocar `fangboss` (`#201`): bandera `1` on, frena `-0.2/tick` (`#205`), y al bajar a `<= 0.2` (`#206`): bandera `2` on (pelea activa), devuelve control y fija `vx = 0`.
  - Durante la pelea (bandera `2` on): la cámara queda bloqueada (`#2112–#2116` exigen bandera `2` off).
- **Música:** con `fangstart` bandera `0` on y `Active 98.J < 120`, baja el canal 32 (`Wood Works Act 2`) `-1/tick` hasta `0` (`#262`); al llegar a `0` reproduce `Fang Boss 1` en canal 20 a volumen `64` (`#263`). Tras la derrota (`J > 120`), restaura el canal 32 `+1/tick` hasta `fangstart.G` (`#264`).

#### Máquina de estados, movimiento y ataque eléctrico (A2 `#219–#231`, `#246–#251`)
- **Inicio (`#219`):** `Active 99.A = x0` (`10601`), `C = Random(60)`, `D = 4` (velocidad angular en °/tick); `Active 98.H = 8` (golpes); destruye `bossmash 6, 7, 8`.
- **Cada tick (`#220`):**
  - `Active 99.X = Active 99.A`; `Active 99.E = (E + D) mod 360`.
  - Satélites: `Active 100/101/103` en `x = (Active 98.X + 2) + cos(E - {0, 120, 240}) * 26`, `y = Active 98.Y + 14`. Alternan delante/detrás (`code=57`/`58`) según el tramo angular de `E` (`#230–#231`, `#246–#251`: `100` detrás en `0..180`, delante `>180`; `101` detrás `120..300`, delante fuera; `103` delante `60..240`, detrás fuera).
  - Rayos acoplados a `Active 99`: `Active object 32` en `(1, 19)`, `33` en `(-25, 3)`, `34` en `(28, 3)`. `Active 98` mira a la izquierda (`65536`).
- **Ciclo de pelea (`Active 98.H > 0` y `fangstart` bandera `2` on):**
  - `Active 99.B += 1` por tick (`#221`).
  - **Seguimiento (`0 < B < 120 + C`, `#222–#223`):** `Active 99.A` persigue a `px` a `±1 px/tick` con banda muerta `±16 px`.
  - **Aceleración (`180 + C < B < 250 + C`, `#224`):** `D` sube `+0.5` °/tick hasta `15` (`22 ticks`).
  - **Descarga eléctrica (`D == 15`, `#227–#228`):** muestra `Active object 30, 32, 33, 34, 35` y suena `20lightning` una vez (`#228`).
  - **Frenado (`B > 250 + C`, `#225`, `#229`):** `D` baja `-0.5` °/tick hasta `4`; al bajar de `15`, oculta los 5 rayos (`#229`).
  - **Reinicio (`D == 4` y `B > 370 + C`, `#226`):** `B = 0`, `C = Random(60)`.

#### Daño, parpadeo, derrota y salida (A2 `#232–#261`, `#327–#355`)
- **Qué daña al jugador** (`Active 98.H > 0`, sin invencibilidad `EvenMoreValues!.C == 0`):
  - Los 5 rayos `Active object 30, 32, 33, 34, 35` cuando están visibles (`code=-29`) **salvo que el jugador lleve escudo eléctrico** (`Player_Others.B == 3`, `#232–#236`).
  - `Active 61` siempre (`#238`).
  - `Active 98` si `I == 0` y `Z == 0` (`#237`).
- **Qué daña al jefe** (`H > 0`, `I == 0`; cada golpe: `H -= 1`, `I = 40` ticks, sonido `2c`):
  - Atacando (`Z == 1`): `SensorLeftBig + SensorBottomBig` → `vx = max(3, -vx), vy = min(-5, -vy)` (`#239`); `SensorRightBig + SensorBottomBig` → `vx = min(-3, -vx), vy = min(-5, -vy)` (`#240`); solo `SensorBottomBig` → `vy = min(-5, -vy)` (`#241`).
  - Invencible (`EvenMoreValues!.C > 0`) con `CharacterSensor` → `vy = min(-6, -vy)` (`#242`).
- **Parpadeo:** `I > 0` → `I -= 1`, anim `1` en `Active 98` y `Active 99` (`#245`); `I == 0` → anim `0` en ambos (`#244`).
- **Derrota (`H == 0`, `#243`, `#252–#261`):**
  - Destruye los 5 rayos y suma `J += 1` cada tick (`#243`).
  - `0 < J < 80`: cada `110 ms` (`≈ 7 ticks`) sonido `2c`, quita control al jugador y crea `crabexplode1` en `Active 98 + (Random(64)-32, -25 + Random(64)-32)` (`#252–#254`, `#256`); cada `200 ms` (`12 ticks`) crea `Effects_Explosion01` en `(0, -25)` (`#255`).
  - `J == 80` (`#257`): sonido `39lo`, detiene canal 20 (`Fang Boss 1`), crea `Boss Destroy` en la vista.
  - `J == 120` (`#258`): destruye `Boss Destroy`; oculta `Active 98, 99, 100, 101, 103, 61`; coloca `fangescape` en `(0, -30)` relativo a `Active 98` y crea 9 restos: 5 `bossmash 9` en `(24, 10)`, `(1, 11)`, `(-18, 8)`, `(27, 9)`, `(-24, 6)`, 1 `bossmash 6` en `(1, -11)`, 1 `bossmash 10` en `(-1, 10)` y 2 `bossmash 13` en `(0, 31)`, `(0, 57)`. Todos siguen la física `Qualifier:52` (`#338–#340`, giro `+3°/tick`, `#341–#351`); `bossmash 10` tiene tope `vy >= -2` (`#355`); al tocar `fangboss 2` cayendo (`vy > 2`), `bossmash 10` se parte en `bossmash 11` y `12` (`#352`) y `bossmash 6` en `bossmash 7` y `8` (`#353`) con `Effects_Explosion01`, `39lo` y sacudida `15`.
  - `J > 120` (`#259–#261`): `fangescape` acelera a la derecha `+0.2` hasta `3` px/tick; al superar `Storyboard.expr_3 + 60` se destruye, apaga bandera `2` de `fangstart`, enciende `3` y `4` (retorno suave de cámara al jugador a `±2 px/tick` en X e Y y `B -= 1`, devolviendo control al centrar, `#208–#217`).
- **Nota sobre grupo 13 vecino (`A2 #267–#292`):** controla una torreta auxiliar de 4 golpes (`Active object 13`, 3 `Active 96`, `Active 97`, `Active object 26`, `Active object 31`, `door 2`), pero **todas sus piezas están colocadas fuera del frame** (`y = -85` a `-998`, salvo `Active object 31` en `(10247, 241)` que nace oculto y nunca se muestra porque `Active 97` está en `y = -998`). Es contenido muerto; no portar.

**Parecido ya portado:** la entrada, la cámara, la música y el cierre heredan directamente de `port/levels/final_fall/act_1/boss/fang_boss.gd` (como hace `port/levels/peak_panic/act_1/boss/fang_arena.gd`); solo cambia el combate (torreta móvil + rayos eléctricos + satélites).

---

### 9. Eggman del Acto 2 (`Active 64`, 8 golpes — agua que sube y baja, cinta y flotador)

#### IDs y posiciones (Acto 2, capa 1)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `Activate boss camera` | `h1096` | `573` `(13077, 1834)` | inicio del encuadre de jefe |
| `Activate boss camera min` | `h1099` | `570` `(13321, 1833)` | centro/mínimo X de la arena |
| `Activate boss camera min 2` | `h2194` | `474` `(13403, 1607)` | caja de daño superior acoplada a `Active 64` (32×32) |
| `Active 64` | `h2204` | `464` `(13410, 1560)` | cuerpo principal de Eggman, 8 golpes (67×60) |
| `ConveyerRight 2` | `h2083` | `585` `(13128, 1851)` | cinta transportadora reversible del suelo (`q[14]`, 384×32) |
| `Active object 6` | `h2152` | `577` `(13317, 1841)` | objeto/peligro flotante de la cinta y el agua (58×32) |
| `bossbubble` | `h2048` | creado en ejecución | burbujas ascendentes cuando sube el agua (8×8) |
| `Active 102` | `h2245` | `588` `(13511, 1866)` | suelo que rompe `bossmash1` al morir Eggman (440×24) |
| `Active object 12` | `h862` | creado en ejecución | nave de huida (55×50) |
| `bossmash1..4` (`q[52]`) | `h2246, 2242, 2020, 2177` | creados en ejecución | restos giratorios al derrotarlo |
| `switch 2` | `h2000` | `739` `(14162, 2327)` | interruptor huérfano (ver defectos) |
| `bossdisk`, `Fire Ball`, `Active 65` | `h2008, 890, 895` | `138` `(13668, 348)`, `134` `(13212, 319)`, `387` `(12962, 1221)` | **muertos:** destruidos en `#2323`, nada crea otros |
| `Active 44` / `Active object 18` | `h978` / `h1121` | `(13670, 1770)` / cápsula | cápsula de fin de acto |

#### Cámara y música (A2 `#2118–#2122`, `#2176–#2180`, `#2314–#2322`)
- Mismo encuadre de cámara y fundido de música que Eggman del Acto 1 (`Activate boss camera` en `13077`, `min` en `13321`, elevación `B / 2` hasta `50 px`, `Wood Works Act 2` baja `-1/tick` hasta `0`, luego `boss` en canal 32 a volumen `70` y activa grupo 231; `#2321–#2322`). A diferencia de A1 `#2141`, A2 `#2322` **no exige `L == 1`** (jugador en el suelo) para arrancar.

#### Máquina de estados, agua y ciclo de ataque (A2 `#2323–#2380`)
- **Carga del acto (`#2323`, `#322`):** `Active 64` oculto, mirando a la izquierda, `O = 8` (golpes), `F = 4`, `G = 38`; destruye `Fire Ball`, `Boss Destroy`, `Boss Explosion`, `Active object 12`, `bossdisk`, `bossbubble`; detiene animación de `ConveyerRight 2` (`code=15`); oculta `Active object 6` y fija su `A = x0 - 280`.
- **Activación del grupo 231 (`#2325`):** `Active 64` visible, `A = y0` (`1560`), `B = x0` (`13410`), `U = 260`, mira a la izquierda; **fija el agua `Master_Level.B = 1920`** (y `Master_Level.A = 1`, `#2325–#2326`, anulando A2 `#4` porque el grupo 231 está activo); `Active object 6.E = 40`, `G = y0` (`1841`).
- **Entrada (`#2330–#2331`):** mientras `D < 190`: `A += 1` px/tick y `D += 1` (baja `190 px`, hasta `y = 1750`). Al llegar a `D >= 190` activa bandera `0` (combate).
- **Posición base (bandera `2` off, `#2332`, `#2327–#2328`):**
  - `x = B + cos(I) * 30` (`I` nunca cambia en A2 → `x = B + 30`), `y = A + sin(C) * 3 - cos(K) * 20` (`C` y `K` siempre 0 → `y = A - 20`).
  - `Activate boss camera min 2` se pega a `Active 64` en `(-7, 38)` si `px > Active 64.X`, o `(+7, 38)` si `px < Active 64.X` (`#2327–#2328`).
  - Orientación de `Active 64`: izquierda si `B > vista_izq + 160`, derecha si `B < vista_izq + 160` (`#2367–#2368`).
- **Ciclo de combate (bandera `0` on, `S += 1/tick`, `A += T`, `#2333`):**
  1. **Agua inicial (`S < 120`, `#2338`):** sube el agua (`Master_Level.B -= 1` por tick) desde `1920` hasta `1876`.
  2. **Caída sobre la cinta (`S > 120`, bandera `11` off, `#2339–#2340`):** `T` acelera `+0.3` px/tick² hasta `3`. Al tocar `ConveyerRight 2`: bandera `11` on, bandera `12` on (habilita daño de `Active object 6`), `T = 0`, sonido `Impact1`.
  3. **Impulso de la cinta a la derecha (`S < 900` tocando `ConveyerRight 2`, `#2342`, `#2378`):** `ConveyerRight 2.C` sube `+0.2` hasta `+2` px/tick, dirección derecha, emite polvo `Effects_Dust01` en `(-2, 42)` (`speed = 3 + Random(10)`).
  4. **Subida de Eggman (`600 < S < 900`, `#2366`):** si `A > 1680`, `A -= 1` px/tick.
  5. **Desplazamiento a la izquierda (`800 < S < 1600`, `#2370`):** mientras `B > vista_izq + 150`, `B -= 2` px/tick.
  6. **Subida del agua y succión (`120 < S < 1400` y `B < vista_izq + 155`, `#2335`, `#2349–#2364`):**
     - `Master_Level.B` baja `-1 px/tick` (sube el agua) hasta `1700` (`#2335`).
     - Cuando `Master_Level.B <= 1700`: cada tick crea un `bossbubble` en `(Active 64.X + Random(60)-30, vista_inf + 10 + Random(40))` con `speed = 15 + Random(30)` (`≈ 1.9–5.6 px/tick`, **ESTIMADO**) y vaivén `cos(B) * D` (`D = 5 + Random(15)`, `C = 1 + Random(5)` °/tick), que muere al salir del agua (`Y < Master_Level.B`) (`#2349–#2352`).
     - Cuando hay `> 10` `bossbubble`, activa bandera `5` en `Active object 6` (`#2353`):
       - Su velocidad angular `F` acelera `+0.05` hasta `8` °/tick (`#2354`); sube `G -= 0.5` durante 60 ticks (`H: 0→60`, `#2358`); en `H == 60` gira `I = (I + 4) mod 360` y su radio `E` crece `+0.2` hasta `80` (`#2360–#2361`).
       - **Corriente/atracción sobre el jugador (`#2363–#2364`):** atrae `px` hacia `Active 64.X` a `±1 px/tick`.
  7. **Bajada del agua y traslado al borde izquierdo (`S > 1400`, `#2337`, `#2369`, `#2371`):**
     - `Master_Level.B` sube `+1 px/tick` (baja el agua) hasta `1876` y apaga bandera `5` de `Active object 6` (`#2337`). Al apagarse bandera `5`: `F -= 0.1` hasta `0`, `H` baja a `0` (`G += 0.5`), `E` baja `-0.2` hasta `40` (`#2355–#2359`, `#2362`).
     - Con agua ya abajo (`Master_Level.B >= 1876`) y `S < 2300`: `B -= 2` px/tick hasta `vista_izq + 15` (`#2369`).
     - Al llegar a `B <= vista_izq + 15` con `S > 1800` (`#2371`): apaga bandera `11` y `T = 0`, provocando una **segunda caída** sobre la cinta (`#2339–#2340`). Como `S > 1000`, esta vez impulsa `ConveyerRight 2.C` hacia la **izquierda** (`-0.2` hasta `-2` px/tick, `#2341`, `#2379`).
  8. **Retorno a la derecha (`S > 2200`, `#2372–#2374`):**
     - `S > 2200`: sube `A -= 1` hasta `1756` (`#2372`).
     - `S > 2300`: `B += 2` hasta `vista_der - 70` (`#2373`).
     - `S > 2430` y `B >= vista_der - 70` (`#2374`): `S = 0`, `T = 0`, apaga bandera `11` y reinicia el ciclo.
- **Cinta `ConveyerRight 2` y flotador `Active object 6` (`#2333`, `#2343–#2347`, `#2375–#2377`):**
  - En el suelo sobre `ConveyerRight 2` (si `Active 64.O > 0` y ningún sensor lateral bloqueado): desplaza al jugador `px += ConveyerRight 2.C` (`#2375`).
  - Cuando `Active 64` no toca la cinta, `C` frena a `0` (`±0.05/tick` según posición de `Active object 6`, `#2344–#2345`, o `0` directo si `|C| < 0.5`, `#2343`). Velocidad de animación de la cinta = `int(C * 10)` (`#2346–#2347`).
  - `Active object 6` se mueve en `x = A + cos(D) * E`, `A += ConveyerRight 2.C` (dando la vuelta al salir `±80 px` fuera de la vista, `#2376–#2377`), `y = G - sin(I) * 15`, ángulo `360 - I` (`#2333`).

#### Daño, parpadeo, derrota y fin (A2 `#2388–#2411`, `#326–#354`)
- **Qué daña al jugador** (`O > 0`, `N == 0`, `R == 0`):
  - Choque superior con `Active 64` + `Activate boss camera min 2` (`Player_SensorTopBig`, `#2388`).
  - `Active object 6` una vez activada la bandera `12` de `Active 64` (`#2389`).
  - `Active 64` sin atacar (`Z == 0`, `#2390`).
- **Qué daña al jefe** (`O > 0`, `N == 0`; cada golpe: `O -= 1`, `N = 40`, sonido `2c`):
  - Super (`Player_Others.A == 1`) con `CharacterSensor` → `vy = -5` (`#2391`).
  - Cayendo y atacando (`vy > 0`, `Z == 1`): `Bottom + Left` → `vx = 3, vy = min(-vy, -5)` (`#2392`); `Bottom + Right` (no Super) → `vx = -3, vy = min(-vy, -5)` (`#2393`); solo `Left` → `vx = 4, vy = -3` (`#2394`); solo `Right` (no Super) → `vx = -4, vy = -3` (`#2395`); solo `Bottom` (no Super) → `vy = min(-vy, -5)` (`#2396`).
- **Parpadeo:** `N > 0` → `N -= 1`, anim `1` (`#2400`); `N == 0` → anim `0` (`#2401`).
- **Derrota (`O == 0`, `#2336`, `#2402–#2411`, `#326`, `#354`):**
  - El agua baja hasta `1876` (`#2336`); bandera `2` on, `M = 2000`; destruye `Fire Ball`, `Active 65`, `Activate boss camera min 2`, `bossbubble`; detiene `ConveyerRight 2` (`C = 0`); suma `P += 1` (`#2402–#2403`).
  - `0 < P < 80`: explosiones `Boss Explosion` (`110 ms ≈ 7 ticks`), `Effects_Explosion01` (`200 ms = 12 ticks`) y `2c` (`110 ms`) igual que en A1 (`#2404–#2406`, `#2410–#2411`).
  - `P == 80` (`#2407`): `39lo`, detiene canal 32, crea `Boss Destroy`.
  - `P == 120` (`#2408`, `#326`): destruye `Boss Destroy` y `Active object 6`; oculta `Active 64`; crea `Active object 12` (huida: `y -= 1`, `vx += 0.05` hasta `3`, `#2326`, `#2329`), 1 `bossmash2` en `(-2, -21)` y 2 `bossmash1` en `(14, 14)` y `(-27, 17)` (`#326`, física `Qualifier:52` `#338–#340`, giro `+3°/tick`; al tocar `Active 102` con `vy > 2`, cada `bossmash1` se parte en `bossmash3` y `bossmash4` con `Effects_Explosion01`, `39lo` y sacudida `15`, `#354`).
  - `P == 160` (`#2409`): fija `EvenMoreValues!.I = 1`, que activa `EvenMoreValues!.J = 1` (`#2444`), baja `Activate boss camera.B` (`#2317`) y libera la cámara hacia la cápsula `Active 44` en `(13670, 1770)`.

**Defectos del original (Eggman A2):**
1. `switch 2` (`id 739`, `(14162, 2327)`, A2 `#2382–#2386`) está lejos de la arena del jefe y solo escribe `Active 64.G = 0`, variable que ningún evento del jefe lee. No portar.
2. En A2 `#197`, al no jugar con Knuckles se mueve `Active 102` a `Y = -300`, impidiendo que los `bossmash1` del jefe final se rompan contra el suelo en `#354`. En el port, `Active 102` (o el suelo real de la arena) debe quedarse para todos los personajes.
3. `Active 88`/`90` en A2 `#2072–#2073` conservan la condición heredada de A1 `Active 64.O > 0` para hacer daño, aunque están en el resto del acto (`x ≈ 10270`) y no en la arena de Eggman.

**Parecido ya portado:** mismo armazón de entrada, cámara, música y derrota `P = 0..160` que `port/levels/final_fall/act_1/boss/eggman_boss.gd` y `port/levels/peak_panic/act_2/boss/eggman_pendulum.gd` (`BossActor`). La interacción con el nivel de agua, la cinta reversible y el flotador con corriente es nueva.

---

## Escena del puente roto (Acto 2, grupo 16, `#304–#321`)

Objetos: `cutscebe` `(9631, 354)` (caja 32×450), `eggman chase big` `(9753, 732)`, `Active 8` `(9767, 732)` y seis `Active 18` de 57×23 en `y = 781`, `x = 9507–9792`. Implementada en `levels/wood_works/act_2/objects/eggman_bridge_scene.gd` (A562).

`A` es el contador de la escena: vale `1` en el tick en que se toca `cutscebe` (`#304`, `#307`). La bandera que la mueve se apaga con `A > 240` (`#314`).

| `A` | Qué pasa |
|---|---|
| 1 | Sin control (`#307`); la nave se pone en `x` del jugador `+ 120` una sola vez (`#308`) y sustituye a `Active 8`. |
| 1–240 | Freno: `0,5` px/tick si la velocidad pasa de `5`, `1` px/tick si no (`#305`, `#306`). |
| 61–105 | La nave sube a `-4` px/tick (`#309`); gravedad `+0,2` mientras la velocidad sea negativa (`#310`). |
| 131 | La nave pasa al frente (`#312`). |
| 171–179 | Velocidad `1`, que se conserva (`#311`). |
| 201 | Los `Active 18` saltan: `vy = -(Random(6) + 2)`, gravedad `0,3`, sonido `39lo` (`#318`, `#320`, `#321`). |
| 206 | La nave se para (`#313`); sonido `Something is falling` (`#316`). |
| 206–239 | Velocidad del jugador `4` y estado de caída `Y = 9` (`#315`, `#319`). |
| 241 | Vuelve el control y acaba la escena (`#314`, `#317`). |

La velocidad `-4` que `#314` da a la nave no llega a aplicarse: la bandera que la mueve se apaga en el mismo evento.

---

## Resumen de elementos SIN CONFIRMAR

- Fotogramas, duración y velocidad interna de las animaciones de todos los badniks y jefes (en especial los umbrales `> 10` y `>= 16` de `worm`, y `>= 7` de `wormglownew`).
- Tipo de movimiento integrado de Fusion y velocidad exacta (`speed n ≈ n / 8` **ESTIMADO**) en `flybot`, `bossdisk`, `bossbubble`, `crabfire`/`crabice`, `Qualifier:52` y las 5 esquirlas `Active 93–97` (`Qualifier:66`) de Eggman A1.
- En `flybot` A1 `#1775` / A2 `#1956`, si `code=6 [Dir('flybot') + 1]` lee realmente la velocidad actual (como sugiere el `code=-15` de las condiciones) o la dirección.
- Valor inicial de `Active 21.A` en Eggman A1 (`#2186–#2187`; ningún evento lo cambia).
- Puntos por golpe a los jefes (ningún evento suma puntos por golpe; solo la derrota o la cápsula).
