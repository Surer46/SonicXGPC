# Cosmic Chasm: guía de enemigos y jefes (T456 / A463)

Acto 1 = frame 19 del `.mfa` (2554 eventos, `ev19.txt`, `frame19.json`). Acto 2 = frame 20 (2924 eventos, `ev20.txt`, `frame20.json`). Guía general: `docs/eventos/cosmic-chasm.md` (rama `tarea/T444`). Modelo de formato: `docs/eventos/wood-works-jefes.md`. Criterio de conversión de unidades: `docs/eventos/peak-panic.md` («Cómo leer los datos»).

- `A1 #n` / `A2 #n`: número de evento exacto en `ev19.txt` / `ev20.txt`.
- Sumandos por evento (`X + 2`, `A + 0.2`, `Y - 1`): `px/tick` exactos (60 ticks/s).
- Velocidad del movimiento integrado de Fusion (`code=6`, `speed n`): `n / 8` px/tick (**ESTIMADO**, según `peak-panic.md`).
- Temporizadores `every n` (ms) a ticks (**ESTIMADO**, según `peak-panic.md`): `30 ms ≈ 2`, `40 ms ≈ 2`, `70 ms ≈ 4`, `80 ms = 5`, `110 ms ≈ 7`, `200 ms = 12`.
- Direcciones de Fusion (`code=23`): `direction(1)` = derecha (0), `direction(65536)` = izquierda (16), `direction(65537)` = izquierda o derecha al azar.
- Códigos de dibujo: `code=24` destruir, `code=26` ocultar, `code=27` mostrar, `code=39` semitransparencia (`0..128`), `code=57` traer al frente de su capa, `code=58` enviar al fondo de su capa, `code=61 [n]` mover a la capa `n` de Fusion (capa `n - 1` del layout).
- Banderas: `-24` = off, `-25` = on, `35` = activar, `36` = desactivar.
- «Dentro del frame»: `0 ≤ x ≤ 15000`, `0 ≤ y ≤ 2000`. «Plantilla fuera del frame»: instancia colocada fuera de ese rectángulo que solo sirve como prototipo o resto heredado.
- Condición de jugador atacando: `Z == 1` (`Player_MovementValues`); herido: `R == 1`; en suelo: `L == 1`; estado: `M`; Super: `Player_Others.A == 1`; escudo: `Player_Others.B` (`2` fuego, `3` eléctrico); sacudida: `Player_Others.M > 0`; invencibilidad: `EvenMoreValues!.C > 0`; personaje: `GlobalVal(1:B)` (`0` Sonic, `1` Tails, `2` Knuckles).

---

## Reglas comunes de los badniks de Cosmic Chasm

Valen para `Active 10` y `Butterfly 2`, salvo las diferencias anotadas en cada sección:

- **Daño al jugador:** `Player_CharacterSensor` solapa al badnik con `Z == 0` y `R == 0` → `R = 1`.
- **Destrucción:**
  - Atacando (`Z == 1`) o invencible (`EvenMoreValues!.C > 0`): destruye el badnik, crea `Effects_Explosion01` en `(0, 0)` y `badnikkillpoints` en `(0, 0)`, suena `Sound_Destroy`, suma `+1` a `NewVolumeController.B` y rebota con `vy = min(-vy, -5)`.
  - **Sacudida** (`Player_Others.M > 0`) en `±170 X`, `±130 Y`: destruye sin rebote, mismos efectos y cadena.
  - **Pájaro de Super Tails** (`GlobalVal(1:B) == 1`, `Player_Others.A == 1`, `tailsbird` solapa al badnik): destruye sin rebote, mismos efectos y cadena.
  - **Hélices de Tails volando** (`Player_Others.Y == 20`, `Player_SensorTopBig` solapa al badnik): solo en `Butterfly 2` (`vy = 3`); **ausente** en `Active 10`.
- **Parpadeo:** los badniks mueren de 1 golpe y no parpadean.

---

## Enemigos

### 1. `Active 10` con `flyfire` y `trex laser` (torreta/enemigo teletransportador con fuego y láser)

**IDs y posiciones** (capa 1):

| Objeto | `handle` | Acto 1 (`id`, `(x, y)`) | Acto 2 (`id`, `(x, y)`) |
|---|---|---|---|
| `Active 10` | `h3126` | **8 dentro:** `1833` `(1246, 377)`, `1834` `(940, 1610)`, `1835` `(3159, 1942)`, `1836` `(5722, 1189)`, `1837` `(4475, 1015)`, `1838` `(2523, 1173)`, `1847` `(6034, 376)`, `1858` `(8537, 296)` | **7 dentro:** `1817` `(4916, 1476)`, `1818` `(2469, 1134)`, `1820` `(7763, 706)`, `2246` `(11088, 156)`, `2250` `(12220, 393)`, `2285` `(4030, 331)`, `2297` `(6539, 794)` |
| `flyfire` | `h2574` | plantilla `99` `(0, 0)` L0 y `2404` `(-445, 116)` L4 (destruido al cargar, A1 `#1679`) | plantilla `97` `(0, 0)` L0 y `2935` `(-445, 116)` L4 (destruido al cargar, A2 `#1846`) |
| `trex laser` | `h3055` | plantilla `100` `(0, 0)` L0 y `1475` `(208, -19)` L1 (destruido al cargar, A1 `#1701`) | plantilla `98` `(0, 0)` L0 y `1724` `(208, -19)` L1 (destruido al cargar, A2 `#1868`) |

**Eventos:** A1 `#1679–#1710`; A2 `#1846–#1877`.

**Estados y contadores (`Active 10`):**
- `A`: temporizador del ciclo (`0..256` ticks). Solo avanza `+1/tick` mientras el jugador está en `±160 X`, `±140 Y` (A1 `#1684`; A2 `#1851`).
- `C`: índice del paso de teletransporte (`0..3`).
- `0 < A < 80`: espera con animación `1` (A1 `#1697`; A2 `#1864`).
- `80 < A < 230`: fase de disparo de llamas `flyfire` con animación `0` (A1 `#1685–#1686`; A2 `#1852–#1853`).
- `A > 215` (una vez): crea `trex laser` de desaparición en `(-25, -7)` con `B = X('Active 10')` (A1 `#1687`; A2 `#1854`).
- `A > 230` (una vez): crea `trex laser` de reaparición en la nueva X (`+64` si `C == 0` o `3`; `-64` si `C == 1` o `2`, A1 `#1688–#1691`; A2 `#1855–#1858`).
- `A > 240` (una vez): oculta `Active 10` (A1 `#1692`; A2 `#1859`).
- `A > 255` (una vez): teletransporta `X` (`+64` en `C = 0, 3`; `-64` en `C = 1, 2`), vuelve a mostrarlo, reinicia `A = 0` y avanza `C` (`0→1→2→3→0`, A1 `#1693–#1696`; A2 `#1860–#1863`).
- Orientación: mira siempre hacia la X del jugador (`> px` izquierda, `< px` derecha; A1 `#1698–#1699`; A2 `#1865–#1866`).

**Ataques y proyectiles:**
- **`flyfire` (llamas):** cada `70 ms` (`≈ 4 ticks`, **ESTIMADO**) si `80 < A < 230` y el jugador está en `±160 X`, `±140 Y`, crea `flyfire` en `(-6, 0)` con `B = 1` (izquierda) o `(6, 0)` con `B = 2` (derecha).
  - Al crearse (bandera `0` off): `direction(507904)` (`B == 1`) o `direction(3221225479)` (`B == 2`), `speed = 12 + Random(10)` (`≈ 1.5–2.625 px/tick`, **ESTIMADO**), activa bandera `0` (A1 `#1680–#1681`; A2 `#1847–#1848`).
  - Cada `40 ms` (`≈ 2 ticks`, **ESTIMADO**): `speed -= 1` (A1 `#1682`; A2 `#1849`). Nota: en el volcado aparece `Dir('flyfire') - 1`, que es el lector de velocidad del exportador (**SIN CONFIRMAR**).
  - Se destruye al llegar al fotograma `>= 7` (A1 `#1683`; A2 `#1850`).
- **`trex laser` (haz vertical de teletransporte):**
  - Cada tick: `A += 1`, semitransparencia = `D`, `Y = Storyboard.expr_4 - 10` (borde superior de la vista − 10; A1 `#1700`; A2 `#1867`).
  - En `A == 25`: sonido `son3k_003b`, fija `X = B` y `Y = Storyboard.expr_4 - 10` (A1 `#1702`; A2 `#1869`).
  - Desde `A >= 25`: `D += 4` por tick hasta `D >= 128`, donde se destruye (26 ticks de desvanecimiento; A1 `#1703–#1704`; A2 `#1870–#1871`).
  - **No daña al jugador:** es solo efecto visual de teletransporte.

**Daño, muerte, sonido y dibujo:**
- `flyfire` daña al jugador con `R == 0` salvo que lleve escudo de fuego (`Player_Others.B != 2`; A1 `#1705`; A2 `#1872`).
- `Active 10` daña si `A < 230`, visible (`code=-29`), `Z == 0` y `R == 0` (A1 `#1706`; A2 `#1873`).
- Muere por sacudida (A1 `#1707`; A2 `#1874`), `tailsbird` si `A < 230` (A1 `#1708`; A2 `#1875`), invencibilidad si visible y `A < 230` (A1 `#1709`; A2 `#1876`) o ataque `Z == 1` si visible y `A < 230` (A1 `#1710`; A2 `#1877`). Rebote: `min(-vy, -5)`.
- **Sonidos:** `18flame` al disparar hacia la izquierda en A1 `#1685`.
- **Diferencia entre actos / defectos:** A1 `#1685` suena `18flame` cuando mira a la izquierda, pero A1 `#1686` (derecha) y ambos eventos en A2 (`#1852–#1853`) **omiten el sonido**. En el port conviene sonar `18flame` en ambos sentidos y actos.
- Dibujo: `Active 10` en capa 1; animaciones exactas internas: **SIN CONFIRMAR**.

**Parecido ya portado:** ninguno exacto; la base de badnik con disparo es `port/engine/simulation/objects/badniks/shooter_bot.gd` (sin teletransporte ni `trex laser`).

---

### 2. `Butterfly 2` y `fly laser` (mariposa perseguidora con láser vertical al morir)

**IDs y posiciones** (capa 1 al colocarse, pasa a capa 3 al iniciar):

| Objeto | `handle` | Acto 1 (`id`, `(x, y)`) | Acto 2 (`id`, `(x, y)`) |
|---|---|---|---|
| `Butterfly 2` | `h3140` | **12 dentro:** `1470` `(1175, 1085)`, `1501` `(1319, 625)`, `1553` `(3525, 487)`, `1639` `(5927, 1066)`, `1679` `(7811, 1171)`, `1680` `(8356, 1250)`, `1711` `(8265, 591)`, `1752` `(10045, 966)`, `1779` `(8994, 474)`, `1815` `(2455, 213)`, `1853` `(5699, 485)`, `1867` `(8063, 354)` | **14 dentro / 15 tot:** `1738` `(3243, 427)`, `1776` `(7434, 773)`, `1819` `(5466, 1499)`, `1984` `(3715, 1780)`, `1999` `(4304, 878)`, `2042` `(7624, 172)`, `2244` `(9871, 222)`, `2245` `(10760, 177)`, `2248` `(11864, 1119)`, `2249` `(12055, 305)`, `2252` `(9859, 1598)`, `2253` `(9822, 1049)`, `2300` `(6682, 1509)`, `2333` `(10913, 1736)` + 1 fuera: `1798` `(9614, -138)` |
| `fly laser` | `h3105` | plantilla `87` `(0, 0)` L0 y `1474` `(163, -17)` L1 (destruido al cargar, A1 `#1769`) | plantilla `87` `(0, 0)` L0 y `1723` `(163, -17)` L1 (destruido al cargar, A2 `#1914`) |

**Eventos:** A1 `#1747–#1772`, `#2449`; A2 `#1892–#1917`, `#2848`.

**Estados y movimiento (`Butterfly 2`):**
- Inicio (A1 `#1747`; A2 `#1892`): detenida (`code=4`), al frente (`code=57`), capa 3 (`code=61 [3]`).
- **Activación / parada** (movimiento integrado de Fusion, tipo Bouncing Ball — **SIN CONFIRMAR**):
  - Se detiene (`code=4`) si sale de `±180 X` o `±150 Y` respecto al jugador (A1 `#1753–#1756`; A2 `#1898–#1901`).
  - Si está detenida (`code=-7`) y el jugador entra en `±170 X`, `±130 Y`: arranca (`code=5`) con `speed = 1` (`≈ 0.125 px/tick`, **ESTIMADO**; A1 `#1757`; A2 `#1902`).
- **Aceleración:** cada `30 ms` (`≈ 2 ticks`, **ESTIMADO**), si `1 <= speed < 13`, sube `speed += 1` (hasta `13 ≈ 1.625 px/tick`, **ESTIMADO**; A1 `#1759`; A2 `#1904`). Misma nota sobre `Dir('Butterfly 2') + 1` que en `flybot` de Wood Works (**SIN CONFIRMAR**).
- **Límite bajo el agua:** heredado de `flybot`: si `Y >= Master_Level.B` y `speed > 6`, fija `speed = 6` (`≈ 0.75 px/tick`, **ESTIMADO**; A1 `#1758`; A2 `#1903`). No aplica en Cosmic Chasm porque no hay agua.
- **Persecución:** mientras el jugador no está muerto (`M != 9`), cada tick apunta hacia `(0, 0)` del jugador (`code=14`; A1 `#1760`; A2 `#1905`).
- **Cambio dinámico de capa (dibujo):** capa 2 si el jugador está en `±32 X`, `±32 Y` (A1 `#1748`; A2 `#1893`); capa 3 al salir (A1 `#1749–#1752`; A2 `#1894–#1897`).

**Ataque al morir (`fly laser`):**
- Cuando muere por **sacudida**, **invencibilidad** o **ataque `Z == 1`**, crea un `fly laser` en `(-27, -15)` con `B = X('Butterfly 2')`, `C = Y('Butterfly 2')` (A1 `#1765–#1767`; A2 `#1910–#1912`). **No lo crea** al morir por hélices de Tails ni por `tailsbird`.
- Ciclo de `fly laser`:
  - Cada tick: `A += 1`, semitransparencia = `D` (A1 `#1768`; A2 `#1913`), y `Y = Storyboard.expr_4 - 5` (A1 `#2449`; A2 `#2848`).
  - En `A == 25`: fija `X = B`, `Y = Storyboard.expr_4 - 10`, suena `son3k_003b` (A1 `#1770`; A2 `#1915`).
  - Desde `A >= 25`: `D += 4` por tick hasta `D >= 128`, donde se destruye (26 ticks; A1 `#1771–#1772`; A2 `#1916–#1917`).
- **Daño:** `fly laser` daña al jugador con `R == 0` (A1 `#1763`; A2 `#1908`) aunque no comprueba si ya se está desvaneciendo ni si el jugador está atacando.

**Daño y muerte de `Butterfly 2`:**
- Daña con `Z == 0`, `R == 0` (A1 `#1764`; A2 `#1909`).
- Muere por: hélices de Tails (`vy = 3`, A1 `#1761`; A2 `#1906`), `tailsbird` (A1 `#1762`; A2 `#1907`), sacudida (A1 `#1765`; A2 `#1910`), invencibilidad (A1 `#1766`; A2 `#1911`) o ataque `Z == 1` (A1 `#1767`; A2 `#1912`).

**Defectos:**
- En A2, la instancia `1798` `(9614, -138)` está fuera del frame; ignorar.
- `fly laser` está creado en `(-27, -15)` pero se recoloca a `Storyboard.expr_4 - 5` cada tick (`A1 #2449`, `A2 #2848`); solo en `A == 25` fija `X = B` y suena `son3k_003b`.

**Parecido ya portado:** comparte el patrón de vuelo de `flybot` (no portado todavía; difiere de `port/engine/simulation/objects/badniks/butterfly.gd`, que patrulla en onda sin perseguir ni soltar `fly laser`).

---

### 3. `Active object 4`, `crabfire` y `crabice` (cangrejo de fuego y hielo — contenido muerto)

**IDs y posiciones:**

| Objeto | `handle` | Acto 1 | Acto 2 |
|---|---|---|---|
| `Active object 4` | `h1541` | **0 dentro / 1 fuera:** `1434` `(1335, -47)` | **0 dentro / 1 fuera:** `1687` `(1335, -47)` |
| `crabfire` | `h1562` | plantilla `50` `(0, 0)` L0 + 2 fuera: `1337` `(-348, 622)`, `1436` `(-271, 1127)` | plantilla `52` `(0, 0)` L0 + 2 fuera: `1592` `(-348, 622)`, `1689` `(-271, 1127)` |
| `crabice` | `h1539` | plantilla `49` `(0, 0)` L0 + 2 fuera: `1336` `(-356, 597)`, `1435` `(-279, 1102)` | plantilla `51` `(0, 0)` L0 + 2 fuera: `1591` `(-356, 597)`, `1688` `(-279, 1102)` |

**Eventos:** A1 `#1868–#1895`; A2 `#2035–#2062` (idénticos entre sí y a Wood Works A1 `#1857–#1886` / Peak Panic A1 `#1878–#1907`).

- **Estado en Cosmic Chasm:** **contenido muerto / heredado.** No hay ninguna instancia de `Active object 4` dentro del frame en ninguno de los dos actos, y ningún evento crea otra. No debe colocarse en los layouts de Cosmic Chasm.
- **Parecido ya portado:** `port/engine/simulation/objects/badniks/fire_ice_crab.gd` (ya portado completo; sin código nuevo necesario).

---

## Jefes

### 4. Jefe del Acto 1 (`Active 64`, `bosstimerroutines`, 6 golpes — Eggman bombardero)

#### IDs y posiciones (Acto 1, capa 1 salvo indicación)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `Activate boss camera` | `h1096` | `1354` `(10289, 716)` | inicio de encuadre de jefe |
| `Activate boss camera min` | `h1099` | `1355` `(10558, 715)` | borde mínimo X de la arena |
| `Active 64` | `h3092` | `1388` `(10562, 497)` | cuerpo principal de Eggman (6 golpes) |
| `bosstimerroutines` | `h3057` | `1737` `(10570, 211)` | controlador oculto del ciclo de bombas |
| `Active 14` | `h3103` | `95` `(0, 0)` L0, `1738` `(10515, 262)` | bomba que cae en vertical |
| `Active 59` | `h3052` | `1735` `(10680, 687)` (más 4 en el nivel) | **destruido** al llegar a `P == 120` (A1 `#2184`) |
| `Active object 12` | `h862` | `78` `(0, 0)` L0, `1429` `(10573, 113)` | nave de huida |
| `Boss Destroy` | `h1176` | `71` `(0, 0)` L0, `2299` `(-13, -16)` L3 | cartel/explosión final |
| `Boss Explosion` | `h645` | `72` `(0, 0)` L0, `2406` `(-412, 93)` L4 | explosiones aleatorias sobre `Active 64` |
| `Active 44` / `Active object 18` | `h978` / `h1121` | `1358` `(10843, 650)` / `1357` `(10857, 730)` | cápsula de fin de acto y límite de cámara |
| `bgeggman` | `h3113` | `22` `(-37, 97)` L0 | **escena secundaria de fondo**, no del jefe final (ver nota abajo) |
| `Active 15` | `h3119` | `97` `(0, 0)` L0, `1739` `(-29, 333)` | estela/humo de `bgeggman` |
| `cutscebe` | `h3136` | `1879` `(1490, 20)`, `1880` `(2854, 1059)`, `1881` `(6793, 1319)` | disparadores de `bgeggman` a mitad del nivel |
| `Fire Ball`, `Active 65` | `h890`, `h895` | `1390` `(10351, 222)`, `1391` `(10225, 232)` | **muertos:** A1 `#2136` destruye `Fire Ball` y nada crea otra |
| `Boss Cannon L`, `Boss Cannon R` | `h3102`, `h969` | `1225` `(10550, 267)`, `1389` `(10603, 194)` | **muertos / restos** de Final Fall (solo `#208–#209` y `#2137`) |
| `SwitchCrystalA bossr`, `switchBlaser bossr` | `h3118`, `h3121` | `1733` `(10439, 720)`, `24` `(10439, 229)` L0 | cristal de invisibilidad/revelado del jefe (ver defecto 1) |

#### Cámara y música (A1 `#1920–#1949`, `#2003–#2007`, `#2127–#2135`)
- Al cruzar `Master_Camera.A > X('Activate boss camera')` (`10289`): `Activate boss camera.A = 1` (A1 `#2127`), bloquea retroceso izquierdo (`#1940`).
- Al cruzar `Master_Camera.A > X('Activate boss camera min')` (`10558`): `Activate boss camera min.A = 1`, `Activate boss camera.A = 0` (A1 `#2129`), fija la X de la cámara en la arena (`#1945`) y devuelve el adelanto `Master_Camera.G` a 0 (`#1935–#1936`).
- `Activate boss camera.B` sube `+1/tick` hasta `100` (A1 `#2131–#2132`), elevando la vista `B / 2` = hasta `50 px` (`#1946`).
- **Música:** cuando `Activate boss camera min.A == 1` y `B > 0`, baja el volumen del canal 32 (`16 - Cosmic Chasm Act 1`) `-1/tick` hasta `0` (A1 `#2134`). Al llegar a `0`, si `O > 0`, jugador vivo (`M != 9`) y sin `Active 41`: detiene canal 32, pone volumen `70`, reproduce `boss` en bucle y activa el grupo 221 (A1 `#2135`). (A1 `#2007` también arranca `boss` a vol. 60 si `Master_Level.Y == 1`).

#### Máquina de estados y contadores (A1 `#2136–#2187`)
- **Carga del acto (`#2136`):** `Active 64` oculto, `O = 6` (golpes), `F = 4`, `G = 38`, destruye `Fire Ball`, `Boss Destroy`, `Boss Explosion` y `Active object 12`.
- **Activación del grupo 221 (`#2139`):** guarda `A = y0` (`497`), `B = x0` (`10562`) y muestra `Active 64`.
- **Entrada (`#2142`, `#2145–#2146`):**
  - Mientras `D < 140`: `A += 1` px/tick y `D += 1` (baja `140 px`, hasta `y = 637`).
  - Con `D == 140`: `H += 1`; al pasar `H > 60` activa bandera `0` (empieza el combate).
  - **Tiempo invulnerable al aparecer:** **no hay bloqueo explícito** por `D < 140`, pero el golpe por abajo (`#2170`) exige `Q > 120` (120 ticks desde que arranca el combate); por arriba (`#2172`) y como Super (`#2171`) sí puede dañarse en cuanto es visible.
- **Movimiento en combate (`#2143–#2144`, `#2160–#2169`):**
  - Con bandera `2` off: `y = A + sin(C) * 3 - cos(K) * 13` (a `K = 0`, `-13 px` fijos), `x = B`, `B += I`, `E = (E + F) mod 360`.
  - Con bandera `1` off: `C = (C + 2) mod 360`.
  - Orientación: mira siempre a `X('Player')` (`#2160–#2161`).
  - Persecución horizontal (bandera `0` on, bandera `1` off): si `Active 64.X > px` y `I > -2`: `I -= 0.05` px/tick²; si `< px` y `I < 2`: `I += 0.05` px/tick² (`#2162–#2163`).
  - Ciclo vertical `Q` (bandera `0` on, `Q += 1/tick`, `#2164`):
    - `200 < Q < 500` y `R < 32`: `R += 0.5` (`#2166`, **sin efecto**: nada lee `R`).
    - `Q >= 500` y `R > 0`: `R -= 0.5` (`#2165`, sin efecto).
    - `Q > 220` y `K < 180`: `K += 1` (`#2167`, sube `26 px`).
    - `Q > 500` y `K < 360`: `K += 1` (`#2168`, baja de vuelta `26 px`).
    - `Q > 600` y `K >= 360`: `Q = 0`, `K = 0` (`#2169`).
- **Ataque de bombas (`bosstimerroutines`, grupo 222, A1 `#2148–#2158`):**
  - Con `O > 0` y bandera `0` on: `bosstimerroutines.A += 1/tick` (`#2148`).
  - `A > 60` (una vez, `#2149`) y `A > 80` (una vez, `#2150`): sonido `dash`, `B = 5`.
  - `A > 120, 150, 240, 270` (una vez cada una, `#2151–#2154`): crea 4 bombas `Active 14` en posiciones fijas de la arena: `(10453, 483)`, `(10520, 482)`, `(10673, 483)`, `(10616, 479)`.
  - `B > 0`: `B -= 1` (`#2155`). Mientras `N == 0`, `B > 0` → `Active 64` animación `2`; `B == 0` → animación `0` (`#2156–#2157`).
  - `A > 400`: reinicia `A = 0` (`#2158`).
  - Física de `Active 14` (A1 `#87–#89`): cae `Y += 3` px/tick; al tocar terreno se destruye con 2 `Effects_Explosion01` en `(0, 10)` y `(2, 21)` y sonido `2c`.

#### Daño, parpadeo, derrota y fin (A1 `#89`, `#2170–#2187`)
- **Qué daña al jugador:** `Active 14` si `EvenMoreValues!.C == 0` (A1 `#89`). **`Active 64` no tiene evento de daño al jugador en el Acto 1** (ver defecto 2).
- **Qué daña al jefe** (`O > 0`, `N == 0`; cada golpe: `O -= 1`, `N = 40` ticks, sonido `2c`):
  - **Desde abajo** (`#2170`): `Q > 120`, no Super, `R == 0`, `M == 1`, `Player_SensorTopBig` → `vy = 4`.
  - **Super** (`#2171`): `Player_CharacterSensor` → `vy = -5`.
  - **Por arriba** (`#2172`): no Super, `vy > 0`, `M == 1`, `Player_SensorBottomBig` → `vy = -5`.
- **Parpadeo:** `N > 0` → `N -= 1`, animación `1` (`#2176`); `N == 0` → animación `0` (`#2177`).
- **Derrota (`O == 0`, `#2178–#2187`):**
  - Activa bandera `2`, fija `M = 2000`, destruye `Fire Ball`/`Active 65`, suma `P += 1/tick` (`#2178–#2179`).
  - `0 < P < 80`: cada `110 ms` (`≈ 7 ticks`) sonido `2c` y crea `Boss Explosion` en `Active 64 + (Random(64)-32, 15 + Random(48)-24)` (`#2180, #2182, #2186–#2187`); cada `200 ms` (`12 ticks`) `Effects_Explosion01` en `(0, 0)` (`#2181`).
  - `P == 80` (`#2183`): sonido `39lo`, detiene canal 32 (`boss`), crea `Boss Destroy` en la esquina superior izquierda de la vista.
  - `P == 120` (`#2184`): crea `Active object 12` (nave de huida: `y -= 1`, `vx += 0.05` hasta `3` px/tick, `#2140–#2141`), destruye `Active 59` y `Boss Destroy`, oculta `Active 64` y pone `clone.expr_80 = 0`.
  - `P == 160` (`#2185`): fija `EvenMoreValues!.I = 1` (libera la cámara hacia la cápsula `Active 44` / `Active object 18` a `2 px/tick`, `#1947–#1949`, bajando `Activate boss camera.B -= 5/tick`, `#2130`).

#### Nota sobre `bgeggman` (A1 `#73–#89`, A2 `#251–#259`)
No es un jefe peleable: es un **Eggman de fondo** que se activa al tocar `cutscebe` (`1490, 20`, `2854, 1059`, `6793, 1319` en A1; no existe en A2).
- Escala `0.75` en A1 (`#73`), `0.5` en A2 (`#251`).
- Entra desde `vista_izq - 50` con `A = 5` px/tick (`#74, #76`), frena `A -= 0.04/tick` hasta `0` (`#77–#78`), espera `B > 60` ticks (`#79`), acelera `C += 0.05/tick` durante `D = 120` ticks (`#80`) y se reinicia (`#81`).
- Solo en A1: al `D > 10` crea `Active 14` en `(-80, -20)` (`#83`), al `D > 50` en `(80, -20)` (`#82`), al `B > 30` suena `dash` y crea 2 estelas `Active 15` que suben `Y -= 3` px/tick detrás de él (`#84–#86`).

#### Defectos del Acto 1
1. `SwitchCrystalA bossr` (`10439, 720`, A1 `#208–#209`) **oculta `Active 64` y `Boss Cannon L`** mientras el jugador no está encima del cristal. Si el jugador no lo pisa, el jefe es invisible. (En A2 `#378–#379` el cristal está fuera del frame y ya no oculta `Active 64`, solo `switchBlaser bossr`.)
2. **`Active 64` no tiene evento de daño al jugador** en `ev19.txt`: solo `Active 14` daña (`#89`).
3. `Boss Cannon L`/`R`, `Fire Ball` y `Active 65` son restos de Final Fall sin uso real.
4. `Active 64.R` (`#2165–#2166`) sube y baja pero nunca se lee.

**Parecido ya portado:** armazón de cámara, música, entrada, rebotes y secuencia `P = 0..160` de `port/engine/simulation/objects/bosses/boss_actor.gd`, `boss_combat.gd` y `port/levels/final_fall/act_1/boss/eggman_boss.gd`.

---

### 5. Jefe del Acto 2 (`Active 64` + `Mirage Beryl` + `TTFlash` + fases recicladas, 12 golpes totales)

**Concepto:** el jefe del Acto 2 **no se golpea directamente a Eggman**. Eggman (`Active 64`) patrulla de un lado a otro disparando `TTFlash` (destello de viaje temporal) que cambia `background` entre **2..6** (reciclando escenas/sub-jefes de zonas anteriores). Cada sub-jefe recibe **2 golpes**, sumando `+1` a `Mirage Values.A` en cada golpe. Al llegar a `Mirage Values.A >= 12` (o 6 rondas de 2 golpes), en el siguiente `TTFlash` aparecen `Mirage Beryl` y su destrucción final.

#### IDs y posiciones (Acto 2)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `Activate boss camera` | `h1096` | `1609` `(13295, 860)` | inicio encuadre de jefe |
| `Activate boss camera min` | `h1099` | `1610` `(13564, 859)` | mínimo X de la arena |
| `Active 64` | `h3214` | `2175` `(13678, 607)` L1 | Eggman controlador de fases y `TTFlash` |
| `TTFlash` | `h3032` | `84` `(0, 0)` L0, `3079` `(-17, -19)` L5 | destello que cambia de época (`background`) |
| `laser 3` | `h3045` | `26` `(13570, 480)` L0 (+ 2 en nivel, 1 fuera) | haz vertical de `TTFlash` (se muestra/oculta en `#2321–#2332`) |
| `Mirage Beryl` / `Mirage Beryl 2` | `h3315` / `h3247` | `1794` `(14034, 636)` / `1793` `(13570, 718)` L1 | gema central (se rompe al `Mirage Values.A >= 12`) |
| `M. Beryl Shard 1.` / `2` / `3` | `h3203, 3331, 3334` | `2203–2205` `(14653..14691, 696..754)` L1 | 3 esquirlas al romperse `Mirage Beryl` (`#2516`) |
| `Active 55` | `h3156` | `1791` `(13501, 723)` L1 (+ 2 en nivel, 1 fuera) | aura de la gema (semitransp. `0` / `64`, `#2333, #2338–#2340`) |
| `ffboss` | `h3308` | `2176` `(14120, 489)` L1 | **Sub-jefe `bg == 5`:** Final Fall (2 golpes) |
| `laserleft`, `laserright`, `glowthing` | `h3236, 3224, 3319` | `(14264, 843)`, `(14208, 853)`, `(14159, 776)` | rayos y carga de `ffboss` |
| `PP Boss Boulder Mask 2` / `3` | `h3326` / `h3330` | `2191` `(14264, 631)`, `2192` `(14264, 686)` | **Sub-jefe `bg == 4`:** bola de péndulo Peak Panic |
| `bosschain1`, `bosschain 2` | `h1589`, `h1680` | `2195` `(14356, 629)`, `2196` `(14356, 638)` | eslabones de cadena del péndulo |
| `Active object 5` / `Active object 6` | `h3205` / `h3301` | `2193` `(14327, 551)` / `2194` `(14327, 649)` | cuerpo de Eggman péndulo (2 golpes) y su resto al morir |
| `Active 44` / `Active object 18` | `h978` / `h1239` | `1613` `(13849, 794)` / `1612` `(13863, 874)` | cápsula de fin de acto y límite de cámara |
| `Active object 12`, `Boss Destroy`, `Boss Explosion` | `h2587, 1176, 645` | plantillas `(0, 0)` y fuera | nave de huida y explosiones |

#### Clasificación completa de `Active 91`–`131` (41 tipos en Acto 2)

| Rango / objeto | `handle` | Instancias (in/tot) | Eventos | Función real |
|---|---|---|---|---|
| `Active 91` | `h3284` | 2/2 `(8124, 481)`, `(5263, 541)` L1 | A2 `#1452` | **No es jefe:** resorte vertical del nivel (`vy = -11`, `M = 40`, `Sound_Spring`). |
| `Active 92`, `93` | `h3309, 3202` | 3/3 y 2/2 en `(13318..13829, 875)` L1 | `#2582–#2585`, `#2758–#2764` | **Suelo/decorado de la arena:** cambia animación `0..5` según `background` (`0..6`). También colisiona con `Active 47` (animales de la cápsula). |
| `Active 94` | `h3204` | 5/5 en `(13317..13829, 1003)` L1 | **0** | **Decorado puro** (base bajo el suelo de la arena). |
| `Active 95` | `h3277` | 1/1 `(13506, 752)` L1 | `#2333, #2338–#2340` | **Decorado/efecto** de la gema (semitransparencia `0` en `bg=0`, `64` en combate). |
| `Active 96` | `h3279` | 1/1 `(13960, 508)` L0 | `#2758–#2764, #2848` | **Decorado de fondo** (pegado a la esquina sup. izq. de la vista; anim `0..4` según `bg=2..6`). |
| `Active 97`–`108` | `h3283..3307` | 1–6 cada uno en L0 (`108` **fuera** en `y=2075`) | solo `#2758–#2764` | **Decorado por época (`background`):** `99, 100` visibles en `bg=0,1`; `97, 98` en `bg=2`; `101, 102` en `bg=3`; `103, 104` en `bg=4`; `105, 106` en `bg=5`; `107, 108` en `bg=6` (`108` está fuera del frame). |
| `Active 109`, `110` | `h3310, 3314` | 2/2 cada uno | `#2333, #2366, #2377–#2381, #2523` | **Restos/explosión de `ffboss` (`bg == 5`):** `109` se desvanece (`A+=8`) soltando 7 `110`/tick (`speed 5+Random(10)`). |
| `Active 111` | `h3185` | 2/2 `(11460, 613)`, `(11712, 613)` L4 | **0** | **Decorado del nivel** (no es jefe). |
| `Active 112` | `h3206` | 2/2 `(14251, 491)` L1 | `#2303, #2333, #2386–#2407` | **Sub-jefe `bg == 6`:** deslizador de suelo (2 golpes). |
| `Active 113` | `h3312` | 1/1 `(14159, 592)` L1 | `#2303` | **Muerto:** destruido al cargar (`#2303`) y ningún evento lo crea. |
| `Active 114` | `h3285` | 0/1 `(2351, -121)` L1 | **0** | **Muerto / fuera del frame.** |
| `Active 115` | `h3320` | 2/2 `(14159, 615)` L1 | `#2512–#2513, #2517–#2518` | **Partículas de `Mirage Beryl`** al empezar a romperse (`0 < A < 128`). |
| `Active 116`, `117` | `h3282, 3333` | 2/2 cada uno | `#2430, #2432–#2437` | **Partículas de muerte de `Active object 5` (`bg == 4`).** |
| `Active 118`, `119` | `h3313, 3237` | 2/2 cada uno | `#2333, #2401–#2406` | **Restos/partículas de muerte de `Active 112` (`bg == 6`).** |
| `Active 120` | `h3321` | 2/2 `(14203, 753)` L1 | `#2303, #2333, #2336, #2440–#2464, #2522` | **Sub-jefe `bg == 2`:** taladro/gusano que salta del suelo (2 golpes). |
| `Active 121`, `122` | `h3323, 3328` | 2/2 cada uno | `#2333, #2464–#2469, #2522` | **Restos/partículas de muerte de `Active 120` (`bg == 2`).** |
| `Active 123` | `h3332` | 2/2 `(14400, 700)` L1 | `#2303, #2333, #2335, #2472–#2503` | **Sub-jefe `bg == 3`:** cápsula orbital con `laser`/`laser 2` (2 golpes). |
| `Active 124`, `125` | `h3316, 3258` | 2/2 cada uno | `#2303, #2333, #2503–#2508` | **Restos/partículas de muerte de `Active 123` (`bg == 3`).** |
| `Active 126` | `h3286` | 2/2 `(14159, 753)` L1 | `#2515, #2519–#2521` | **Estallido masivo de `Mirage Beryl`** (`16 <= J <= 19`, 28 partículas/tick). |
| `Active 127` | `h3239` | 0/1 `(2424, -120)` L1 | **0** | **Muerto / fuera del frame.** |
| `Active 128` | `h3322` | 3/4 `(11807, 821/664)`, `(4346, 135/-22)` L1 | `#68, #76–#77` | **No es jefe:** zona de gravedad/láser vertical del nivel (`vy += 0.28`, activa `switchBlaser 5`). |
| `Active 129`, `130`, `131` | `h3235, 3295, 3325` | 2/2, 4/5 (`2830` fuera), 4/4 L3/L4 | **0** | **Decorado del nivel** (no es jefe). |

#### Cámara y música (A2 `#2087–#2116`, `#2170–#2174`, `#2294–#2302`)
- Igual al Acto 1: `Activate boss camera` en `x = 13295`, `Activate boss camera min` en `x = 13564`, subida de vista `B / 2` hasta `50 px`.
- Música: baja canal 32 (`Cosmic Chasm Act 2`) `-1/tick` hasta `0` (`#2301`); al llegar a `0`, si `Mirage Values.K == 0` y `O > 0`, reproduce `boss` a vol. `70` en bucle y activa grupo 245 (`#2302`).
- **Carga (`#2303`):** oculta `Active 64`, pone `O = 6`, `F = 4`, `G = 38`, oculta `laser`/`laser 2` y destruye todas las plantillas de los sub-jefes (`ffboss`, `Active 110, 112, 113, 120, 123, 124, 125`, `Active object 5`, `bosschain1/2`, `PP Boss Boulder Mask 2`, `Mirage Beryl`, `laserright/left`, `glowthing`, `Fire Ball`, `Boss Destroy/Explosion`, `Active object 12`).

#### Ciclo principal de `Active 64` y `TTFlash` (A2 `#2306–#2347`)
- **Entrada (`#2306, #2309–#2313`):** baja `D = 140` px (`A += 1/tick`), espera `H > 60` ticks y activa bandera `0`.
- **Vaivén y cambio de época (`Q`, `R`, banderas `5, 6, 7`):**
  - `Q += 1/tick` (`#2315`). Al `Q > 30` y `R == 0`: bandera `5` on (`#2316, #2322`).
  - Acelera horizontalmente `I ± 0.2/tick²` hasta `±3 px/tick` (`#2317, #2323`). Al acercarse a `200 px` del borde opuesto de la vista (`#2318, #2324`): bandera `6` on, frena `I` hacia `0` en `0.2/tick²` (`#2319–#2320, #2325–#2326`).
  - Al llegar a `180 px` del borde (`#2321, #2327`): sonido `its supa time!`, crea `TTFlash` en la esquina de la vista, muestra `laser 3`, activa bandera `7`.
  - Con `Mirage Values.A < 12` y bandera `7` on: `R += 1/tick` (`#2328`). En `R > 50` oculta `laser 3` (`#2329`). En `R > 200` suena `Super Cancel`, crea segundo `TTFlash` y vuelve a mostrar `laser 3` (`#2330`). En `R > 250` oculta `laser 3` (`#2331`). En `R > 300` apaga banderas `5, 6, 7` y reinicia `R = 0, Q = 0` (`#2332`).
  - **Elección de época (`#2334–#2337`):** cuando `TTFlash.A` está en `1..3` y `R < 50`, elige `Mirage Values.R = 2 + Random(5)` (`2..6`; si ya está vivo el sub-jefe de `2, 3` o `4`, fuerza otro número via `stoppeakpanic`). En `TTFlash.A == 4` (`#2338–#2340`): oculta `Active 64`, pone `background = Mirage Values.R`, `Active 55` y `Active 95` semitransp. `64`, e invoca el sub-jefe correspondiente.
  - Cuando `R > 50` y `TTFlash.A == 4`: vuelve a `background = 0`, recoloca a `Active 64` en el borde opuesto (`Storyboard.expr_3 - 40` o `expr_2 + 40`), lo muestra y fija `Z = 5` (temporizador anti-bucle).
  - **Efecto de contacto con `Active 64`:** tocarlo en animación `0` suena `S2_26` y reproduce animación `4` (`#2346–#2347`).

#### Los 5 sub-jefes (cada uno requiere 2 golpes → `+1` a `Mirage Values.A` por golpe, `40 ticks` invulnerabilidad, sonido `2c`)

| `bg` | Objeto | Movimiento y ataque | Daño al jugador / golpes | Muerte (al llegar a 2 golpes) |
|---|---|---|---|---|
| `2` | `Active 120` (A2 `#2440–#2464`) | Nace en `(13570, 975)`. `A += 1/tick`. Si `10 < A < 50`: polvo `Effects_Dust01` en 1 de 3 posiciones (`B = 0, 1, 2`). En `A > 50`: salta desde el suelo con `vy = -7` (sacudida `M = 60`), gravedad `C += 0.2/tick²` hasta `2`. En `A > 200`: baja `D += 1/tick` hasta `975`, reinicia `A = 0, B = Random(3)`. | Daña en el suelo (`L == 1`, no Super) por `CharacterSensor`/`SensorLeftBig`/`SensorRightBig` (`#2459–#2461`). Se golpea atacando por arriba (`SensorBottomBig`, `Z == 1`, rebote `vy = -4, vx = ±3`, `#2453–#2458`). | Crea `Active 121` que suelta 8 `Active 122`/tick (`#2464–#2469`). |
| `3` | `Active 123` (A2 `#2472–#2503`) | Nace en `(13453, 742)`. Órbita elíptica: `x = (vista_izq + 160) - cos(C) * 120`, `y = y0 + sin(C) * 40`, `C = (C + 1) mod 360`. Tras `D > 120 + Random(120)` ticks detiene `C` y carga `F` (`#2478–#2479`): sonido `son3k_028b` (`F > 0`), en `120 < F < 180` muestra `laser` y `laser 2` pegados a él (`#2480, #2485`) y suena `Sound_TeleportFire`; en `F > 200` reinicia (`#2488`). | `laser` y `laser 2` dañan (no Super, `#2501–#2502`). Se golpea con `Z == 1` desde los lados o abajo (`#2491–#2500`; `vy = -4` o `3/4`). | Crea `Active 124` que suelta 5 `Active 125`/tick y oculta `laser`/`laser 2` (`#2503–#2508`). |
| `4` | `Active object 5` + péndulo `PP Boss Boulder Mask 2` (A2 `#2410–#2431`) | Oscila en X alrededor de `x0 = 13571`: `x = x0 + cos(B) * 50`, `B = (B + 1) mod 360`. Cuelga `PP Boss Boulder Mask 2` (`r = 70`), `bosschain1` (`r = 18`) y `bosschain 2` (`r = 32`) con ángulo pendular `θ = cos(A) * 90°`, `A = (A + 1) mod 360` (`#2411`). | `PP Boss Boulder Mask 2` daña (no Super, `#2418`). Se golpea `Active object 5` con `Z == 1` por lados o abajo (`#2419–#2428`). | Crea `Active object 6` y `PP Boss Boulder Mask 3` soltando 7 `Active 116` + 6 `Active 117`/tick hasta `A >= 128` (`#2429–#2437`). |
| `5` | `ffboss` (A2 `#2350–#2381`) | Nace arriba en `vista_der - 50`. Espera `A > 50` ticks, baja `Y += 1/tick` hasta `Y > py - 60` (`#2352, #2356`), se para y carga `C` (`0..120`, sonido `son3k_025b`, `glowthing` cada `40 ms`). En `C >= 90` crea `laserleft`/`laserright` y suena `son3k_003b` (`#2362–#2363`). En `C >= 120` sigue bajando `Y += 1/tick` hasta salir abajo (`vista_inf + 120`), donde reaparece arriba a un lado al azar (`#2353–#2355`). | `laserleft`/`laserright` (`#2382–#2383`) y `ffboss` si no atacas (`#2373`) o por debajo (`#2374`). Se golpea atacando por arriba (`SensorBottomBig`, `#2369–#2372`). | Crea `Active 109` que suelta 7 `Active 110`/tick (`#2366, #2377–#2381`). |
| `6` | `Active 112` (A2 `#2386–#2407`) | Nace en `(13300, 826)`. Espera `A > 50` ticks y patrulla horizontalmente a `±2 px/tick`, rebotando a `100 px` fuera de cada borde de la vista (`#2388–#2391`). Al moverse suelta polvo `Effects_Dust01` (`#2407`). | Daña si lo tocas por debajo (`#2398`). Se golpea atacando por arriba (`SensorBottomBig`, `Z == 1`, `#2392–#2397`). | Crea `Active 118` que suelta 6 `Active 119`/tick (`#2401–#2406`). |

#### Derrota final (`Mirage Values.A >= 12`, A2 `#2333, #2342–#2345, #2510–#2521`)
- Al llegar a `Mirage Values.A >= 12`: `Active 64.R = 1`, crea `TTFlash` (`#2342`) y empieza `Mirage Values.B += 1/tick` (`#2343`).
- En `TTFlash.A == 4` (`#2333`): restaura `background = 0`, apaga semitransp. de `Active 55`/`95`, coloca `Active 64` en `vista_der - 40`, destruye cualquier sub-jefe restante y **crea `Mirage Beryl`**.
- `Mirage Beryl` sube `A += 2/tick` hasta `128` (`#2510`) sonando `son3k_028b` (`#2511`) y soltando 2 `Active 115`/tick (`#2512–#2513`). En `A >= 128` sube `J += 1/tick` (`#2514`); en `16 <= J <= 19` suelta 28 `Active 126`/tick (`#2515`); en `J >= 20` crea las 3 esquirlas `M. Beryl Shard 1.–3`, suena `39lo`, detiene canal 32 y fija `Mirage Values.K = 1` (`#2516`).
- En `Mirage Values.B > 120`: `Mirage Values.C += 0.2/tick` hasta `3` (eleva a `Active 64`, `#2310, #2344`).
- En `Mirage Values.B > 160`: fija `EvenMoreValues!.I = 1` (libera la cámara hacia la cápsula `Active 44` / `Active object 18`, `#2345`).
- Nota: el bloque de derrota clásica de `Active 64` por `O == 0` (A2 `#2527–#2538`, `P = 0..160`) **también sigue copiado** en `ev20.txt`, pero nunca se alcanza porque nada reduce `Active 64.O` en el Acto 2.

#### Defectos del Acto 2
1. En A2 `#2303` se destruye `Active 113` pero nunca se crea ni vuelve a aparecer.
2. En A2 `#2369–#2372` (`ffboss`) los eventos de golpe con `SensorLeftBig` están duplicados (`#2369` = `#2370`, ambos `Player_Others.A == 0`) y los de `SensorRightBig` están duplicados (`#2371` = `#2372`, ambos `Player_Others.A == 1`). Falta el golpe por `SensorLeftBig` siendo Super y por `SensorRightBig` sin ser Super — **bug claro de copiar/pegar**.
3. `Active 64.O == 0` (`#2529–#2538`), `Fire Ball`/`Active 65` (`#2524–#2526`) y `Boss Cannon R` (`#2304`) son restos heredados de Final Fall que nunca se ejecutan.
4. `Active 108` (`(13543, 2075)`) está fuera del frame; `Active 94, 111, 114, 127, 129–131` no tienen eventos.
5. `Active 120` y `Active 123` usan `Active 47` (cápsula) solo en `#2582–#2585` para el rebote de animales sobre `Active 92/93`.

**Parecido ya portado:** comparte el esqueleto de cámara/música/cápsula con `port/engine/simulation/objects/bosses/boss_actor.gd` y `port/levels/final_fall/act_1/boss/eggman_boss.gd`; el péndulo de `bg == 4` reutiliza la lógica de `port/levels/peak_panic/act_2/boss/eggman_pendulum.gd`; los otros 4 sub-jefes (`bg = 2, 3, 5, 6`), `TTFlash` y `Mirage Beryl` son nuevos.
