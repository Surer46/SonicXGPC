# Desert Dash: guía de enemigos y jefes (T424 / A434)

Acto 1 = frame 15 del `.mfa` (2715 eventos, `.scratch/dd/ev15.txt`, `frame15.json`). Acto 2 = frame 16 (2630 eventos, `.scratch/dd/ev16.txt`, `frame16.json`). Tamaño de ambos frames: `15000 × 4000`. Referencia de unidades, variables del jugador y criterios de conversión: `docs/eventos/peak-panic.md` («Cómo leer los datos») y `docs/eventos/desert-dash.md`.

- `A1 #n` / `A2 #n`: número de evento exacto en `ev15.txt` / `ev16.txt`.
- Sumandos por evento (`X + 2`, `vy + 0.2`): `px/tick` exactos (60 ticks/s).
- Velocidad del movimiento integrado de Fusion (`code=6`, `speed n`): `n / 8` px/tick (**ESTIMADO**, según `peak-panic.md`).
- Temporizadores `every n` (ms) a ticks (**ESTIMADO**, según `peak-panic.md`): `30 ms ≈ 2`, `40 ms ≈ 2`, `70 ms ≈ 4`, `80 ms ≈ 5`, `110 ms ≈ 7`, `200 ms = 12`, `210 ms ≈ 13`, `330 ms ≈ 20`.
- Direcciones de Fusion (`code=23`): `direction(1)` = derecha (0°), `direction(65536)` = izquierda (180°), `direction(65537)` = izquierda o derecha al azar, `direction(16777216)` = abajo (270°, dir 24), `direction(1048576)` = diagonal abajo-izquierda (225°, dir 20), `direction(268435456)` = diagonal abajo-derecha (315°, dir 28).
- Códigos de dibujo: `code=26` ocultar, `code=27` mostrar, `code=39` semitransparencia (`0` opaco, `128` invisible), `code=57` traer al frente de su capa, `code=58` enviar al fondo de su capa, `code=61 [n]` mover a la capa `n` de Fusion (capa `n - 1` del layout), `code=88` ángulo en grados.
- Banderas: `-24` = off, `-25` = on, `35` = activar, `36` = desactivar.
- «Plantilla fuera del frame» o `(0, 0)` en capa 0: instancias auxiliares de Fusion (`Create at start` falso o depósito fuera de `15000 × 4000`) que no participan en el mapa salvo que un evento las cree.

---

## Reglas comunes de los badniks de Desert Dash

Valen para `moskito`, `Robo-wasp` y `crocodile` (`Active 12` en A2), salvo las diferencias indicadas en cada sección:

- **Daño al jugador:** si `Player_CharacterSensor` solapa al badnik con `Z == 0` (no ataca) y `R == 0` (no está herido), fija `R = 1`.
- **Destrucción:**
  - **Atacando** (`Z == 1`) o **invencible** (`EvenMoreValues!.C > 0`): destruye el badnik, crea `Effects_Explosion01` en `(0, 0)` y `badnikkillpoints` en `(0, 0)`, suena `Sound_Destroy`, suma `+1` a `NewVolumeController.B` (cadena de puntos) y rebota al jugador con `vy = min(-vy, -5)` (sin término de agua).
  - **Sacudida** (`Player_Others.M > 0`) dentro de `±170 X`, `±130 Y`: destruye sin rebote, mismos efectos y cadena.
  - **Pájaro de Super Tails** (`GlobalVal(1:B) == 1`, `Player_Others.A == 1`, `tailsbird` solapa al badnik): destruye sin rebote, mismos efectos y cadena.
  - **Hélices de Tails volando** (`Player_Others.Y == 20`, `Player_SensorTopBig` solapa al badnik): destruye, pone `vy = 3`, mismos efectos y cadena (presente en `moskito` y `Robo-wasp`; **ausente en `crocodile` / `Active 12`**).
- **Parpadeo:** los badniks mueren de 1 golpe y no parpadean.

---

## Enemigos

### 1. `moskito` (mosquito volador que se lanza en picado)

**IDs y posiciones** (capa 1 en ambos actos; `h2301`, 30 imágenes):

- **Acto 1 (21 instancias dentro del frame, en 7 grupos):**
  - Grupo 1: `1685` `(2078, 226)`, `1694` `(2129, 226)`, `1695` `(2179, 226)`, `1696` `(2228, 226)`.
  - Grupo 2: `1723` `(2761, 50)`, `1724` `(2810, 50)`.
  - Grupo 3: `1742` `(646, 1383)`, `1743` `(697, 1383)`, `1744` `(747, 1383)`, `1745` `(796, 1383)`.
  - Grupo 4: `1823` `(4260, 998)`, `1824` `(4309, 998)`.
  - Grupo 5: `1859` `(6980, 878)`, `1860` `(7031, 878)`, `1861` `(7081, 878)`, `1862` `(7130, 878)`.
  - Grupo 6: `1863` `(6654, 949)`, `1864` `(6705, 949)`.
  - Grupo 7: `1909` `(5205, 1289)`, `1910` `(5255, 1289)`, `1911` `(5304, 1289)`.
- **Acto 2 (25 instancias dentro del frame, en 8 grupos):**
  - Grupo 1: `1800` `(1103, 720)`, `1803` `(1154, 720)`, `1804` `(1204, 720)`, `1805` `(1253, 720)`.
  - Grupo 2: `1848` `(4873, 2852)`, `1849` `(4923, 2852)`, `1850` `(4972, 2852)`.
  - Grupo 3: `1932` `(3504, 1834)`, `1933` `(3555, 1834)`, `1934` `(3605, 1834)`, `1935` `(3654, 1834)`.
  - Grupo 4: `2031` `(7773, 2989)`, `2032` `(7823, 2989)`, `2033` `(7872, 2989)`.
  - Grupo 5: `2034` `(8205, 3130)`, `2035` `(8255, 3130)`, `2036` `(8304, 3130)`.
  - Grupo 6: `2103` `(9771, 3139)`, `2104` `(9821, 3139)`, `2105` `(9870, 3139)`.
  - Grupo 7: `2109` `(5018, 2130)`, `2110` `(5069, 2130)`.
  - Grupo 8: `2174` `(9503, 2052)`, `2175` `(9553, 2052)`, `2176` `(9602, 2052)`.

**Eventos:** A1 `#1847–#1860`; A2 `#1671–#1684` (**idénticos**).

**Máquina de estados (banderas `1`, `2`, `3`, `4`):**
1. **Espera (`flag 1 == off`):** quieto en su posición inicial.
   - Si el jugador entra en `±130 Y` y `px - 170 < moskito.X < px` (el mosquito está a la izquierda del jugador): activa `flag 1` y `flag 3` (volará hacia la derecha, A1 `#1847`, A2 `#1671`).
   - Si el jugador entra en `±130 Y` y `px < moskito.X < px + 170` (el mosquito está a la derecha del jugador): activa `flag 1` y `flag 2` (volará hacia la izquierda, A1 `#1848`, A2 `#1672`).
2. **Vuelo horizontal (`flag 1 == on`, `flag 4 == off`):**
   - Con `flag 2 == on`: mira a la izquierda (`direction(65536)`) y avanza `x -= 2` px/tick (A1 `#1849`, A2 `#1673`).
   - Con `flag 3 == on`: mira a la derecha (`direction(1)`) y avanza `x += 2` px/tick (A1 `#1850`, A2 `#1674`).
3. **Preparación de picado (`flag 4 == on`, `animation(1)`):**
   - Cuando está volando (`flag 1 == on`, `flag 4 == off`) y entra en `|moskito.X - px| < 20`: activa `flag 4`, suena `Something is falling`, cambia a `animation(1)` y se detiene en X (A1 `#1851`, A2 `#1675`).
   - Al terminar `animation(1)` (`code=-2`): pasa a `animation(2)` (A1 `#1852`, A2 `#1676`). Duración exacta en ticks de `animation(1)`: **SIN CONFIRMAR**.
4. **Picado vertical (`flag 4 == on`, `animation(2)`):**
   - Baja recto a `y += 5` px/tick (A1 `#1853`, A2 `#1677`).
   - Al chocar con terreno sólido (`code=-23`, backdrop): crea `Effects_Explosion01` en `(0, 0)`, suena `Sound_Destroy` y se destruye (sin dar puntos ni cadena, A1 `#1854`, A2 `#1678`).

**Daño, muerte, sonidos y dibujo:**
- Daña con `Z == 0`, `R == 0` (A1 `#1857`, A2 `#1681`).
- Muere por hélices de Tails (`vy = 3`, A1 `#1855`, A2 `#1679`), Super Tails `tailsbird` (A1 `#1856`, A2 `#1680`), sacudida en `±170 X / ±130 Y` (A1 `#1858`, A2 `#1682`), invencibilidad (A1 `#1859`, A2 `#1683`) o ataque `Z == 1` (A1 `#1860`, A2 `#1684`). Rebote: `min(-vy, -5)`.
- Piezas dibujadas: 1 sprite (`moskito`), animaciones `0` (vuelo/espera), `1` (giro hacia abajo), `2` (picado). Fotogramas y velocidades internas: **SIN CONFIRMAR**.

**Diferencias entre actos:** ninguna.

**Parecido ya portado:** hereda de `port/engine/simulation/objects/badniks/badnik.gd`. Es un comportamiento nuevo (no es `buzzbomber.gd`: no dispara proyectiles, se lanza en picado vertical a `+5 px/tick` y explota al tocar el suelo).

---

### 2. `Robo-wasp` con `Waspbullet` (y estela `Shooterbullet 2`)

**IDs y posiciones** (capa 1 en ambos actos):

| Objeto | `handle` | Acto 1 (`id`, `(x, y)`) | Acto 2 (`id`, `(x, y)`) |
|---|---|---|---|
| `Robo-wasp` | `h2376` (10 imgs) | 5 dentro: `1686` `(2158, 649)`, `1731` `(2696, 1242)`, `1754` `(1232, 1949)`, `1916` `(6322, 1510)`, `1954` `(8537, 1003)` | 5 dentro: `1806` `(2021, 1692)`, `2054` `(9246, 1388)`, `2059` `(8928, 1220)`, `2060` `(4113, 2290)`, `2179` `(10218, 2010)` |
| `Waspbullet` | `h2465` (3 imgs) | creado en ejecución (plantillas: `70` `(0, 0)` capa 0 y `1687` `(-51, 602)`) | creado en ejecución (plantillas: `67` `(0, 0)` capa 0 y `1801` `(-566, 304)`) |
| `Shooterbullet 2` | `h1149` (8 imgs, mezcla `ADD`) | creado en ejecución (plantillas: `54` `(0, 0)` capa 0 y `1588` `(-49, 623)`) | creado en ejecución (plantillas: `53` `(0, 0)` capa 0 y `1717` `(-564, 325)`) |

**Eventos:** A1 `#1863–#1891` (estela en `#1970`); A2 `#1687–#1715` (estela en `#1794`).

**Máquina de estados (`Robo-wasp`, banderas `1`, `2`, `3`, `4` y contador `A`):**
1. **Espera (`flag 1 == off`, `animation(0)`):**
   - Si el jugador entra en `±170 X`, `±130 Y`: activa `flag 1` (A1 `#1863`, A2 `#1687`).
   - Elige sentido una vez (con `flag 2` y `flag 3` off): si `wasp.X < px`, activa `flag 3` (irá a la derecha, A1 `#1864`, A2 `#1688`); si `wasp.X > px`, activa `flag 2` (irá a la izquierda, A1 `#1865`, A2 `#1689`).
2. **Acercamiento (`flag 1 == on`, `flag 4 == off`, `animation(0)`):**
   - Con `flag 3 == on`: `x += 2` px/tick, mira derecha (`direction(1)`). Al cruzar `wasp.X > px - 80`, activa `flag 4` (A1 `#1866–#1867`, A2 `#1690–#1691`).
   - Con `flag 2 == on`: `x -= 2` px/tick, mira izquierda (`direction(65536)`). Al cruzar `wasp.X < px + 80`, activa `flag 4` (A1 `#1870–#1871`, A2 `#1694–#1695`).
3. **Pausa y disparo (`flag 4 == on`, `0 < A < 60`, `animation(6)`):**
   - Cada tick con `flag 4 == on`: `A += 1` (A1 `#1872`, A2 `#1696`).
   - Mientras `0 < A < 60`: quieta en X, muestra `animation(6)` (A1 `#1882`, A2 `#1706`).
   - **Disparo en `A == 30`** (`A >= 30`, una vez por ciclo, A1 `#1885–#1886`, A2 `#1709–#1710`): suena `Shoot1` y crea `Waspbullet` en `(0, 0)` relativo a `Robo-wasp` con `speed = 20` (`≈ 2.5 px/tick`, **ESTIMADO**):
     - Con `flag 3 == on` (mira derecha): `direction(268435456)` = dir 28 (diagonal abajo-derecha, 315°).
     - Con `flag 2 == on` (mira izquierda): `direction(1048576)` = dir 20 (diagonal abajo-izquierda, 225°).
4. **Huida (`flag 4 == on`, `A >= 60`, `animation(0)` en `A > 60`):**
   - Con `flag 3 == on`: `x += 3` px/tick, mira derecha (A1 `#1868`, A2 `#1692`). Al superar `wasp.X > px + 200`, reinicia: apaga `flag 1, 2, 3, 4` y pone `A = 0` (A1 `#1869`, A2 `#1693`).
   - Con `flag 2 == on`: `x -= 3` px/tick, mira izquierda (A1 `#1873`, A2 `#1697`). Al superar `wasp.X < px - 200`, reinicia: apaga `flag 1, 2, 3, 4` y pone `A = 0` (A1 `#1874`, A2 `#1698`).
   - `animation(0)` al estar `A == 0` o `A > 60` (A1 `#1883–#1884`, A2 `#1707–#1708`).

**Proyectil `Waspbullet` y estela `Shooterbullet 2`:**
- Se destruye al salir de la vista con margen `±50 X` o `±20 Y` (`Storyboard.expr_2..5`, A1 `#1887–#1890`, A2 `#1711–#1714`).
- Cada tick mientras existe (`code=-32 [> 0]`), crea `Shooterbullet 2` en `(0, 0)` relativo a `Waspbullet` (A1 `#1891`, A2 `#1715`); cada `Shooterbullet 2` se destruye al terminar su `animation(0)` (A1 `#1970`, A2 `#1794`).
- `Waspbullet` daña al jugador con `R == 0` **incluso si ataca (`Z == 1`)** (no comprueba `Z`, A1 `#1875`, A2 `#1699`; tampoco comprueba escudo ni invencibilidad en este evento, aunque el jugador invencible ignora `R = 1` en el núcleo).

**Daño, muerte, sonidos y dibujo (`Robo-wasp`):**
- Daña con `Z == 0`, `R == 0` (A1 `#1878`, A2 `#1700`).
- Muere por hélices de Tails (`vy = 3`, A1 `#1876`, A2 `#1701`), `tailsbird` (A1 `#1877`, A2 `#1702`), sacudida en `±170 X / ±130 Y` (A1 `#1879`, A2 `#1703`), invencibilidad (A1 `#1880`, A2 `#1704`) o ataque `Z == 1` (A1 `#1881`, A2 `#1705`). Rebote: `min(-vy, -5)`.
- Dibujo: 1 sprite (`Robo-wasp`, anims `0` y `6`), 1 sprite por proyectil (`Waspbullet`) y partículas de estela (`Shooterbullet 2`, mezcla `ADD`).

**Diferencias entre actos:** solo cambia el orden interno de tres eventos de daño/muerte (`A1 #1876–#1878` vs `A2 #1700–#1702`) y el orden de `Sound('Shoot1')` vs `Create('Waspbullet')` (`A1 #1885–#1886` vs `A2 #1709–#1710`). Comportamiento idéntico.

**Parecido ya portado:** muy parecido a `port/engine/simulation/objects/badniks/buzzbomber.gd` + `badnik_projectile.gd`. Diferencias: `Robo-wasp` se activa por proximidad (`±170 X, ±130 Y`), vuela hacia el jugador a `2 px/tick`, frena a `80 px` en X durante `60 ticks`, dispara a `A == 30` en diagonal 45° abajo (`speed = 20 ≈ 2.5 px/tick`) con estela `Shooterbullet 2`, y luego acelera de frente a `3 px/tick` hasta alejarse `200 px` (donde se reinicia).

---

### 3. `crocodile` (Acto 1) / `Active 12` (Acto 2) — cocodrilo que patrulla y embiste

> **Nota entre actos:** en el Acto 2 el mismo badnik se llama `Active 12` (`h2476`), pero comparte exactamente las 4 imágenes (`[3575, 3579, 3580, 3581]`), los mismos topes invisibles (`Active 59` izquierdo y `Active 61` derecho) y la misma lógica evento por evento que `crocodile` (`h2468`) en el Acto 1.

**IDs y posiciones** (capa 1 en ambos actos; cada cocodrilo va entre un `Active 59` a su izquierda y un `Active 61` a su derecha):

| Acto | # | `Active 59` (tope izq., `h2472`) | `crocodile` / `Active 12` | `Active 61` (tope der., `h2322`) |
|---|---:|---|---|---|
| Acto 1 | 1 | `1690` `(1194, 259)` | `1689` `(1243, 261)` (`h2468`) | `1691` `(1511, 263)` |
| Acto 1 | 2 | `1768` `(2450, 1889)` | `1767` `(2499, 1890)` (`h2468`) | `1769` `(2697, 1892)` |
| Acto 2 | 1 | `1817` `(2185, 2010)` | `1816` `(2256, 2010)` (`h2476`) | `1818` `(2325, 2010)` |
| Acto 2 | 2 | `2124` `(9183, 2806)` | `2123` `(9232, 2807)` (`h2476`) | `2125` `(9322, 2809)` |
| Acto 2 | 3 | `2164` `(10217, 2746)` | `2163` `(10266, 2747)` (`h2476`) | `2165` `(10369, 2749)` |

**Eventos:** A1 `#1827–#1844`; A2 `#1651–#1668` (**idénticos** salvo el orden de `tailsbird` `#1664` antes de daño `#1665`).

**Estados y contadores:**
- **Inicio (A1 `#1827`, A2 `#1651`):** `B = x0` (posición X real en punto flotante), `A = 1` (velocidad X inicial en `px/tick`), `D = 0.1` (aceleración en `px/tick²`), activa `flag 2` (sentido derecha), oculta `Active 59` y `Active 61`.
- **Banderas:** `flag 2` = sentido de patrulla (`on` = derecha, `off` = izquierda); `flag 1` = jugador cerca (embestida).
- **Cada tick (A1 `#1828–#1829`, A2 `#1652–#1653`):**
  - Apaga `flag 1`, suma `B += A` y fija `x = B`.
  - Si el jugador está en `±80 X`, `±130 Y`: enciende `flag 1`.
- **Aceleración hacia la velocidad objetivo (A1 `#1830–#1835`, A2 `#1654–#1659`):**
  - Con `flag 2 == on` (sentido derecha): velocidad objetivo `+3 px/tick` si `flag 1 == on`, o `+1 px/tick` si `flag 1 == off`; `A` se acerca al objetivo en pasos de `±D` (`±0.1 px/tick²`).
  - Con `flag 2 == off` (sentido izquierda): velocidad objetivo `-3 px/tick` si `flag 1 == on`, o `-1 px/tick` si `flag 1 == off`; `A` se acerca en pasos de `±0.1 px/tick²`.
- **Topes y orientación (A1 `#1836–#1839`, A2 `#1660–#1663`):**
  - Tocar `Active 61` apaga `flag 2` (gira a la izquierda); tocar `Active 59` enciende `flag 2` (gira a la derecha). Nota: como frena con `±0.1 px/tick²`, rebasa brevemente el marcador antes de invertir el signo de `A`.
  - `A > 0` mira a la derecha (`direction(1)`); `A < 0` mira a la izquierda (`direction(65536)`).

**Daño, muerte, sonidos y dibujo:**
- Daña con `Z == 0`, `R == 0` (A1 `#1840`, A2 `#1665`).
- Muere por: invencibilidad (A1 `#1841`, A2 `#1666`), ataque `Z == 1` (A1 `#1842`, A2 `#1667`), `tailsbird` (A1 `#1843`, A2 `#1664`) o sacudida en `±170 X / ±130 Y` (A1 `#1844`, A2 `#1668`). Rebote: `min(-vy, -5)`. **No tiene evento de hélices de Tails.**
- Dibujo: 1 sprite (4 imágenes), sin cambio de animación por código (usa `animation(0)`). Fotogramas y velocidad interna: **SIN CONFIRMAR**.

**Diferencias entre actos / defectos:** solo el nombre del objeto en A2 (`Active 12` en vez de `crocodile`). No es un defecto de juego; en el port ambos actos instancian el mismo badnik `crocodile`.

**Parecido ya portado:** ninguno exacto; la base más cercana es `port/engine/simulation/objects/badniks/motobug.gd` o `crabmeat.gd` (difiere en que patrulla en plano entre dos marcadores invisibles con inercia `±0.1 px/tick²` y acelera de `1` a `3 px/tick` al acercarse el jugador en `±80 X, ±130 Y`).

---

### 4. `crabfire` y `crabice` (cangrejo de fuego y hielo — contenido muerto en Desert Dash)

**IDs y posiciones:**

| Objeto | `handle` | Acto 1 | Acto 2 |
|---|---|---|---|
| `Active object 4` (el cangrejo) | `h1541` (8 imgs) | **0 dentro** (1 fuera: `1646` `(1335, -47)`) | **0 dentro** (1 fuera: `1768` `(1467, -473)`) |
| `crabfire` | `h1562` (2 imgs) | 1 plantilla capa 0 `(0, 0)` + 2 fuera: `(-71, 620)`, `(-38, 1150)` | 1 plantilla capa 0 `(0, 0)` + 2 fuera: `(-586, 322)`, `(-38, 1150)` |
| `crabice` | `h1539` (2 imgs) | 1 plantilla capa 0 `(0, 0)` + 2 fuera: `(-79, 595)`, `(-46, 1125)` | 1 plantilla capa 0 `(0, 0)` + 2 fuera: `(-594, 297)`, `(-46, 1125)` |

**Eventos:** A1 `#2009–#2036`; A2 `#1833–#1860` (**idénticos** entre sí y a Peak Panic / Wood Works).

- **Estado en Desert Dash:** **contenido muerto / heredado de Peak Panic.** No existe ninguna instancia de `Active object 4` dentro del frame en ninguno de los dos actos y ningún evento crea una; no debe colocarse en los layouts de Desert Dash.
- **Lógica (por referencia):** patrulla `B = 0..280` (`+1 px/tick` en `1..119` anim `1`, quieto `121..139` anim `0`, `-1 px/tick` en `141..259` anim `1`, quieto `261..279` anim `0`; A1 `#2011–#2016`, A2 `#1835–#1840`). Con jugador en `±130 X / ±130 Y` y `G == 0`, suma `E += 1`; en `E > 40` inicia ataque `D = 1` (A1 `#2017–#2018`, A2 `#1841–#1842`). En `D > 30` pasa a `animation(6)`; en fotograma `11` fija `F = 10` (A1 `#2020`, `#2028`, A2 `#1844`, `#1852`), creando 10 pares de `crabice` en `(+17, -12)` y `crabfire` en `(-17, -12)` (A1 `#2029`, A2 `#1853`); en `D > 120` vuelve a patrullar con `G = 80` (A1 `#2022`, A2 `#1846`). Proyectiles: `speed = 4 + Random(8)` (`≈ 0.5–1.5 px/tick`, **ESTIMADO**), `vy = -(2 + Random(4))`, `vy += 0.25`, `y += vy / 2`, rebotan en suelo con `vy = -3`, desviables por escudo de fuego (`crabfire`, `B == 2`) o eléctrico (`crabice`, `B == 3`) con `vy = -8` y `speed += 5` (A1 `#2023–#2031`, A2 `#1847–#1855`). Cuerpo daña sin ataque ni invencibilidad y muere con `Z == 1` (`+100`, rebote `-vy` si `vy >= 0` o `min(vy, -6)` si `vy < 0`, A1 `#2034–#2036`, A2 `#1858–#1860`). **Sin evento de sacudida ni hélices.**

**Parecido ya portado:** **ya portado completo** en `port/engine/simulation/objects/badniks/fire_ice_crab.gd`. No requiere código nuevo ni instanciarse en Desert Dash.

---

## Jefes

### 5. Sub-jefe del Acto 1: Rexon (`Active 80`, `RexonValues`, `RexonHead`, `RexonBody1–5` — 6 golpes)

> **Nota de diseño:** Rexon es una serpiente mecánica de 5 segmentos de cuello + cabeza que emerge del aceite a izquierda y derecha de una plataforma flotante (`Active 80`). Aunque las etiquetas de cámara y música se llaman `fangstart` / `fangboss` / `Fang Boss 2` (heredadas del sub-jefe Fang), en Desert Dash Acto 1 el sub-jefe real es **Rexon**.

#### IDs y posiciones (Acto 1, capa 1 salvo `Active 81` en capa 3)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `fangstart` | `h921` | `2089` `(6988, 2199)` | disparador de entrada a la arena |
| `fangboss` | `h1062` | `2090` `(7182, 2176)` | punto de frenado del jugador y bloqueo de arena |
| `Active 80` | `h2289` | `1433` `(7192, 2396)` | plataforma flotante del jugador; guarda la vida (`E = 6`), invulnerabilidad (`F`) y contador de derrota (`H`) |
| `RexonFocusPoint` | `h2350` | `1432` `(7331, 2400)` | pivote base de la serpiente (se teletransporta a `vista_izq + 42` o `vista_der - 42`) |
| `RexonValues` | `h2320` | `2128` `(7489, 3412)` | controlador oculto de ángulos, fase y temporizador `N` |
| `RexonHead` | `h2333` | `1437` `(7556, 3139)` | cabeza golpeable y dañina (12 imgs) |
| `RexonBody1–5` | `h2342, 2347, 2375, 2403, 2434` | `1427–1431` `(7559, 3164..3344)` | 5 segmentos del cuello (4 imgs cada uno); `RexonBody1.S` controla la lluvia de rocas |
| `Bullet` | `h2314` | plantilla `2127` `(7191, 3239)` | proyectil guía del chorro de fuego |
| `FireL` | `h2284` | `2093` `(7197, 2372)` | generador de llamas sobre el suelo/aceite al impactar `Bullet` |
| `RexonFire` | `h2326` | plantilla `2136` `(7040, 3144)` | estela de fuego del proyectil `Bullet` (daña al jugador) |
| `RexonFloorFire` | `h2330` | plantilla `2137` `(7040, 3156)` | llamas que se extienden desde `FireL` (dañan al jugador) |
| `RexonFloorFire 2` | `h2335` | `2138` `(7040, 3168)` | llamas de `firespinspawn` (dañan al jugador en `#153`, pero ningún evento las crea) |
| `RexonFloorFire 3` | `h2371` | `2139` `(7040, 3180)` | fuego decorativo de derrota (ningún evento lo crea) |
| `firespinspawn` | `h2353` | `2148` `(7190, 2371)` | marcador que se coloca en la X del jugador y lanza 7 bombas `Active 103` |
| `Active 103` | `h2336` | plantilla `2129` `(7444, 3232)` | bomba que rebota sobre `Active 80` y se hunde en `Oil Ocean` (no existe objeto llamado literalmente `Bomb` en `frame15.json`) |
| `rexonoil` / `rexonoil 2` | `h2373` / `h2319` | plantillas `2131` `(7435, 3028)` / `2132` `(7435, 3046)` | salpicaduras de aceite decorativas |
| `Active 81` | `h2318` | plantilla `2456` `(6917, 2545)` capa 3 | rocas que caen del techo durante el temblor (`RexonBody1.S > 0`) |
| `Active object 15` | `h2363` | `2101` `(7264, 2252)` | objeto que asciende al cielo al bloquearse la arena (`A1 #271–#274`) |
| `bossfire 4` | `h2293` | plantilla `2135` `(7040, 3132)` | explosiones/fuego en la cabeza durante la derrota |
| `bossmash 2, 3, 6–9`, `bossmash3`, `bossmash4` | varios | plantillas en `(6916..7348, 2596..3133)` | restos giratorios (`Qualifier:52`) de rocas y derrota |
| `BombBulletLeft/Right`, `BombTrailNew`, `BombTrailNew 2` | `h2337, 2354, 2349, 2345` | `(7203..7344, 3395..3548)` | **muertos:** destruidos en `A1 #146`, nunca creados |
| `Active 78`, `Active 85`, `Active 86` | `h2281, 2401, 2307` | `(7382..7595, 2961..3008)` | **residuos de otro jefe:** nunca suben a la arena (ver defectos) |

#### Cámara, entrada y música (`A1 #68–#86`, `#265–#267`, `#2080–#2087`)
- **Entrada (`A1 #68–#74`):**
  - Al tocar `fangstart` (`(6988, 2199)`): activa `fangstart.flag 0`, quita control al jugador (`Player code=2`), fija `M = 0` y guarda el volumen actual del canal 32 en `fangstart.G` (`#68`).
  - Mientras `flag 0 == on` y `flag 1 == off`: lleva `vx` del jugador a `[2, 3]` (`+0.08` si `< 2`, `-0.2` si `> 3`, `#71–#72`) y sube `fangstart.B` `+1/tick` hasta `50` (eleva la vista `50 px`, `#70`, `#2087`). Si el jugador cae al `Oil Ocean` durante la entrada con `vy > 1`, salta automáticamente con `vy = -5` y sonido `jump` (`#86`).
  - Al tocar `fangboss` (`(7182, 2176)`): activa `fangstart.flag 1` (`#69`), frena al jugador `-0.2/tick` hasta `vx <= 0.2`, mirando a la derecha (`S = 1`, `#73`).
  - Cuando `vx <= 0.2` (`#74`): activa `fangstart.flag 2` (bloquea la cámara en su posición actual, `#2080–#2084`), devuelve el control al jugador (`Player code=3`) y fija `vx = 0`. Al mismo tiempo `Active object 15` acelera hacia arriba (`+0.2` hasta `3 px/tick` con vaivén `cos * 2`) y se destruye sobre `vista_sup - 100` (`#271–#274`).
- **Música (`A1 #265–#267`):** con `fangstart.flag 0 == on` y `Active 80.H < 120`, baja el volumen del canal 32 (`Desert Dash Act 1`) `-1/tick` hasta `0` (`#265`); al llegar a `0`, reproduce `Fang Boss 2` en bucle en el canal 20 a volumen `95` (`#266`). Al morir (`H == 80`), detiene el canal 20 (`#268`); en `H > 120`, vuelve a subir el volumen del canal 32 `+1/tick` hasta `fangstart.G` (`#267`).

#### Cinemática de la serpiente (`A1 #112–#118`)
- Al cargar (`#112`, `#115`): `Active 80.A = y0` (`2396`), `Active 80.E = 6` (6 golpes). La plataforma `Active 80` oscila cada tick: `y = A + cos(B) * 3`, `B = (B + 1) mod 360` mientras `E > 0` (`#113`, `#256`).
- Radios de los 6 segmentos (`AltVal A` de cada uno, `#115`): `RexonBody1 = 16`, `RexonBody2 = 38`, `RexonBody3 = 60`, `RexonBody4 = 82`, `RexonBody5 = 104`, `RexonHead = 126`.
- `RexonValues` inicial (`#115`): `A = 1` (lado derecho, mira izquierda), `B = 0` (ángulo principal del cuello en grados), `E = Y(RexonFocusPoint)` (`2400`), `H = 4` (velocidad angular de ondulación `D`).
- **Cada tick (`#116–#118`):**
  - `D = (D + H) mod 360`, `C = B + cos(D) * 3` (`C` no se lee luego), `RexonFocusPoint.Y += G`, `B += K`.
  - Posición de cada segmento `i` (`1..5` + cabeza) con ángulo `B` y fase `D`:
    - `x = Focus.X - cos(B) * radio + s * offset_x + cos(D + fase) * amp_x`, donde `s = +1` si `A == 1` (mira izquierda, `direction(65536)`) o `s = -1` si `A == -1` (mira derecha, `direction(1)`):
      - `Body1`: `radio=16`, `offset_x=5`, `fase=0°`, `amp_x=2`, escala Y `1.00`.
      - `Body2`: `radio=38`, `offset_x=8`, `fase=20°`, `amp_x=3`, escala Y `1.10`.
      - `Body3`: `radio=60`, `offset_x=10`, `fase=40°`, `amp_x=4`, escala Y `1.20`.
      - `Body4`: `radio=82`, `offset_x=8`, `fase=60°`, `amp_x=5`, escala Y `1.26`.
      - `Body5`: `radio=104`, `offset_x=5`, `fase=80°`, `amp_x=6`, escala Y `1.32`.
      - `Head`: `radio=126`, `offset_x=0`, `fase=100°`, `amp_x=7`, escala Y `1.37`.
    - `y = Focus.Y - sin(B) * (radio * escala_y)`.

#### Máquina de estados, ciclo y ataques (`A1 #120–#205`, `#220–#231`)
Mientras `fangstart.flag 2 == on`, `RexonValues.N` suma `+1/tick` (`#196`). El guion es un ciclo fijo de `2152` ticks (reinicia `N = 119` al pasar de `2270`, `#205`):

| Tick `N` | Acción (`A1`) | Qué ocurre |
|---|---|---|
| `> 120` | `J = 1` (`#197`) | **Emerge a la derecha** (`A = 1`, `B: 0° → ~90°`) |
| `> 260` | `L = 1` (`#198`) | **Ataque de fuego** (`M: 0 → 250`, 250 ticks) |
| `> 700` | `F = 1` (`#199`) | **Se hunde en el aceite** y dispara **oleada de bombas** (`firespinspawn`) |
| `> 900` | `Focus.X = vista_izq + 42`, `A = -1`, `B = 180`, `J = 0`, `K = 0` (`#200`) | **Teletransporte al lado izquierdo** |
| `> 1200` | `J = 1` (`#201`) | **Emerge a la izquierda** (`A = -1`, `B: 180° → ~90°`) |
| `> 1340` | `L = 1` (`#202`) | **Ataque de fuego** hacia la derecha |
| `> 1770` | `F = 1` (`#203`) | **Se hunde** y elige al azar entre **oleada de bombas** o **lluvia de rocas** |
| `> 1970` | `Focus.X = vista_der - 42`, `A = 1`, `B = 0`, `J = 0`, `K = 0` (`#204`) | **Teletransporte al lado derecho** |
| `> 2270` | `N = 119` (`#205`) | Reinicia el ciclo |

Detalle de cada subfase (todas exigen `Active 80.E > 0`):
1. **Emerger (`J == 1`, `#120–#127`):**
   - Lado derecho (`B < 90`): `K` acelera `+0.05` hasta `2` mientras `B < 37`, luego frena `-0.05` hasta `0` (`#120–#121`). Lado izquierdo (`B > 90`): simétrico (`-0.05` hasta `-2` si `B > 143`, frena `+0.05` si `B < 143`, `#122–#123`).
   - Al entrar en `80 < B < 100`: detiene `J = 0` (y `K = 0` si `|K| < 0.1`, `#124–#125`).
   - Mientras emerge cerca del aceite (`B < 20` en der. o `B > 160` en izq., `#126–#127`), crea `rexonoil` en `(∓80, -25)` relativo a `RexonFocusPoint` con `flag 1 = on` (salpicaduras con gravedad `+0.2` hasta `5`, `vy0 = -(2 + Random(3))`, `speed = Random(15)` izq/der, anim aleatoria `0..2`, `#128–#132`).
2. **Ataque de fuego (`L == 1`, `M += 1/tick`, `#172–#192`):**
   - `M < 50`: inclina el cuello hacia atrás (`B -= 0.4` si `A == 1`, `B += 0.4` si `A == -1`, `#174`, `#176`).
   - `85 < M < 230`: `RexonHead` usa `animation(5)` (boca abierta), avanzando su fotograma a `(M - 85) / 12` (`#173`, `#236`).
   - En `M > 100` (una vez): crea `Bullet` en `(-8, 8)` con `direction(1048576)` (abajo-izq, 225°) si `A == 1`, o en `(8, 8)` con `direction(268435456)` (abajo-der, 315°) si `A == -1` (`#179–#180`). Velocidad de `Bullet` en movimiento integrado: **SIN CONFIRMAR**.
   - Mientras existe `Bullet`, cada `40 ms` (`≈ 2 ticks`, **ESTIMADO**) suena `18flame` y crea `RexonFire` en `Bullet + (±8, ±8)` que muere al acabar `animation(0)` (`#183`, `#188–#189`).
   - Al chocar `Bullet` con `FireL` (`y = 2372`): mueve `FireL.X = Bullet.X`, destruye `Bullet` y activa `FireL.flag 0` (`#182`). Con `flag 0 == on`, `FireL.A` sube `+1/tick` hasta `512` (donde se apaga y reinicia `A = 0`, `#190`, `#192`); mientras `A < 400`, cada `30 ms` (`≈ 2 ticks`, **ESTIMADO**) crea `RexonFloorFire` en `(FireL.X ± FireL.A, FireL.Y)` subiendo lento (`direction(1984)`, `speed = 2 + Random(3)`) hasta fotograma `>= 7` (`#186–#187`, `#191`).
   - `150 < M < 200`: recupera el ángulo del cuello (`B += 0.4` si `A == 1`, `B -= 0.4` si `A == -1`, `#175`, `#177`).
   - `M > 250`: reinicia `M = 0`, `L = 0` (`#178`).
3. **Hundirse (`F == 1`, `#135–#141`):**
   - Sube frecuencia de ondulación `H` de `4` a `8` (`+0.2/tick`, `#135`). Al llegar a `H >= 8`, suma `I += 1` (`#136`). En `I >= 30`, acelera hundimiento `G` de `0` a `4 px/tick` (`+0.2/tick`, `#137`), generando `rexonoil` cada tick (`#138`).
   - Al bajar `RexonHead.Y > vista_inf + 50`: reinicia `I = 0`, `H = 4`, `G = 0`, `F = 0`, `J = 0`, devuelve `RexonFocusPoint.Y = E` (`2400`) y:
     - Si `A == 1` (`#139`): siempre activa `firespinspawn.flag 0` (bombas).
     - Si `A == -1` (`#140–#141`): **1 entre 3** activa `firespinspawn.flag 0` (`#140`); **1 entre 3** fija `RexonBody1.S = 625` (lluvia de rocas, `#141`); si no sale ninguno de los dos, no lanza ataque extra.
4. **Oleada de bombas (`firespinspawn.flag 0 == on`, `#142–#169`):**
   - `firespinspawn.A += 1/tick` (`#142`). En `A > 60` (una vez) mueve `firespinspawn.X = px` (`#143`). Mientras `60 < A < 290`, crea `rexonoil 2` cada tick (`#144`, `#166–#169`, aviso visual de dónde saldrán las bombas).
   - Lanza 7 bombas `Active 103` en abanico desde `firespinspawn` con `Sound('Something is falling')` (falta sonido en la 7.ª, `#164`):
     - `A > 150`: izq `speed 15` (`≈ 1.9 px/tick`), `vy0 = -6` (`#158`).
     - `A > 170`: izq `speed 10` (`≈ 1.25`), `vy0 = -7` (`#159`).
     - `A > 190`: izq `speed 5` (`≈ 0.625`), `vy0 = -8` (`#160`).
     - `A > 210`: `speed 0`, `vy0 = -9` (`#161`).
     - `A > 230`: der `speed 5`, `vy0 = -8` (`#162`).
     - `A > 250`: der `speed 10`, `vy0 = -7` (`#163`).
     - `A > 270`: der `speed 15`, `vy0 = -6` (`#164`).
   - En `A > 300`: `A = 0`, apaga `flag 0` (`#165`).
   - Física de `Active 103` (`#147–#152`, `#156`): gravedad `+0.2` hasta `7 px/tick`; al tocar `Active 80` cayendo (`B > 0`), rebota `B *= -0.8` y suma `C += 1` (la velocidad de animación sube `5 + C * 5`, `#148`, `#150`); al superar `C > 4` (5 rebotes) explota con `Explosion` y `Effects_Explosion01` (`#152`). Al tocar `Oil Ocean` cayendo, activa `flag 1`, fija `B = 0.5` y frena X (`code=4`, se hunde lento, `#151`).
5. **Lluvia de rocas (`RexonBody1.S > 0`, `#221–#231`):**
   - Al empezar (una vez): temblor de cámara `Player_Others.M = 320` y sonido `Rumbling` (4 repeticiones, `#227`).
   - Cada tick (con `RexonBody1.T == 0`, siempre 0): `#230` y `#231` restan `1` cada uno → `S` baja `-2/tick` desde `625` (~313 ticks).
   - Cada `330 ms` (`≈ 20 ticks`, **ESTIMADO**, `#221`): suena `Something is falling` y crea `Active 81` en `((vista_izq + 85) + Random(170), vista_sup - 20)` con ángulo aleatorio, cayendo (`direction(16777216)`, `speed = 25 + Random(5) ≈ 3.1–3.75 px/tick`, giro `+3°/tick`; en `Oil Ocean` frena a `speed = 10` y giro `+1°/tick`, `#222–#225`).
   - Al tocar `Active 80` (`#228`) o `Player` (`#229`, fija `R = 1`): se parte en `bossmash 6..9` en `(6, 7), (-5, 6), (7, -7), (-8, -6)` y se destruye.

#### Daño, parpadeo, derrota y fin (`A1 #153–#156`, `#208–#217`, `#234–#241`, `#251–#270`, `#75–#85`)
- **Qué daña al jugador:**
  - `RexonHead` sin atacar (`Z == 0`, `E > 0`, `F == 0`, `#209`). Los segmentos `RexonBody1–5` **no dañan ni reciben daño**.
  - `RexonFire`, `RexonFloorFire`, `RexonFloorFire 2` (si `R == 0` y no invencible `EvenMoreValues!.C == 0`, `#153–#155`).
  - `Active 103` (si `R == 0`, `C == 0`; además explota con `Explosion` + `Effects_Explosion01`, `#156`).
  - `Active 81` (fija `R = 1` sin comprobar `R == 0` ni invencibilidad en el evento, `#229`).
- **Qué daña a Rexon (`Active 80.E > 0`, `Active 80.F == 0`; cada golpe: `E -= 1`, `F = 40`, sonido `2c`):**
  - Solo sobre **`RexonHead`**:
    - Hélices de Tails (`Y == 20`, `vy <= 0`, `SensorTopBig`): `vy = 3` (`#208`).
    - Atacando (`Z == 1`): `ExtraBossSensorTR` → `vy = 3, vx = min(-3, vx * -0.8)` (`#210`); `ExtraBossSensorTL` → `vy = 3, vx = max(3, vx * -0.8)` (`#211`); `SensorTopBig` → `vy = 4` (`#212`); `ExtraBossSensorBL` (`vy > 0`) → `vy = min(-5, -vy), vx = max(3, vx * -0.8)` (`#213`); `ExtraBossSensorBR` (`vy > 0`) → `vy = min(-5, -vy), vx = min(-3, vx * -0.8)` (`#214`); `SensorLeftBig` → `vy = min(-2, -vy), vx = max(3, vx * -0.8)` (`#215`); `SensorRightBig` → `vy = min(-2, -vy), vx = min(-3, vx * -0.8)` (`#216`); `SensorBottomBig` (`vy > 0`) → `vy = min(-5, -vy)` (`#217`).
- **Parpadeo (`A1 #234–#241`, `#251`):** `Active 80.F` decrece `-1/tick` (`#251`). Con `F > 0`: `RexonBody1–5` pasan a `animation(1)` (`#235`), `RexonHead` a `animation(3)` si `85 < M < 230` (boca abierta herida, `#237`) o `animation(2)` el resto del tiempo (`#238`, `#240`). Con `F == 0`: `RexonBody1–5` en `animation(0)` (`#234`), `RexonHead` en `animation(5)` si `85 < M < 230` (`#236`) o `animation(0)` (`#239`, `#241`).
- **Derrota (`Active 80.E == 0`, `#257–#270`):**
  - Cada tick: `Active 80.H += 1`, `RexonValues.H = 0`, `RexonValues.G = 0` (congela la serpiente, `#257`).
  - `0 < H < 80`: sonido `2c` cada `110 ms` (`≈ 7 ticks`), `Effects_Explosion01` cada `200 ms` (`12 ticks`), `bossfire 4` en `RexonHead ± 32 px` cada `110 ms` (`#260–#264`).
  - `H == 80` (`#268`): sonido `39lo`, detiene música de sub-jefe (canal 20), crea `Boss Destroy` en `(vista_izq, vista_sup)`.
  - `H == 120` (`#269`): destruye `Boss Destroy`, `RexonHead`, `RexonBody1–5` (y `Active 78`), oculta `Active 85`/`86` y crea 10 restos giratorios (`Qualifier:52`, `#89–#108`): 1 `bossmash 3`, 1 `bossmash 2`, 4 `bossmash3`, 4 `bossmash4`. Física `Qualifier:52`: `speed = 2 + Random(7)` izq/der, `vy0 = -3 - Random(8)`, gravedad `+0.2`, giro `+3°/tick`, tope `vy = 1` en `Oil Ocean` (`#94–#97`).
  - `H > 160` **y el jugador pisando `Active 80`** (`Player_SensorBottomBig`, `#270`): apaga `fangstart.flag 2`, enciende `flag 3` y `flag 4`, quita control al jugador para retornar la cámara suavemente a `±2 px/tick` en X e Y mientras baja `fangstart.B -= 1` hasta `0`, devolviendo el control al centrarse (`#76–#85`).

#### Dibujo (orden y piezas)
- `RexonBody1–5` + `RexonHead` en capa 1 (orden de instancias del layout: `Body1` → `Body5` → `Head` delante). `Active 80` (plataforma), `rexonoil`/`rexonoil 2`, `RexonFire`, `RexonFloorFire`, `Active 103` en capa 1; `Active 81` en capa 3; `Boss Destroy` en capa 3. Fotogramas y velocidad interna de animaciones: **SIN CONFIRMAR**.

#### Defectos del original (Rexon)
1. **Grupo 17 (`A1 #243–#248`):** contiene controles de depuración por teclado (teclas 102, 100, 39, 37) para mover `RexonValues.B` y teletransportar a Rexon. No portar.
2. **`Active 78`, `Active 85`, `Active 86`, `BombBulletLeft/Right`, `BombTrailNew/2`:** restos de otro diseño de jefe colocados en `y ≈ 2960–3548` bajo el escenario; nunca entran en juego (`#250`, `#252–#255` son código muerto). No portar.
3. **`#230–#231` duplicados:** ambos restan `1` a `RexonBody1.S` cada tick y escriben `Active 80.C = 651` / `1321` (variable sin lectores), haciendo que la lluvia de rocas dure 313 ticks en lugar de 625. Mantener ~313 ticks reales o ajustar con criterio explícito.
4. **`#270` exige pisar `Active 80`:** si el jugador está saltando o fuera de la plataforma al cumplirse `H > 160`, la cámara espera hasta que vuelva a tocar `Active 80`. En el port conviene mantenerlo o liberar al tocar cualquier suelo si el jugador saltó a la orilla.

**Parecido ya portado:** la entrada, la cámara (`fangstart`/`fangboss`), la música y el cierre heredan de `port/levels/final_fall/act_1/boss/fang_boss.gd` y `port/levels/peak_panic/act_1/boss/fang_arena.gd`; el cuerpo articulado y ataques de Rexon son nuevos.

---

### 6. Jefe final del Acto 1: Metal Sonic (`Active 64` + `Dashsonic` — 8 golpes)

#### IDs y posiciones (Acto 1, capa 1 salvo `metalflash` capa 6 y `Boss Destroy` capa 3)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `Activate boss camera` | `h1096` | `1566` `(9604, 1507)` | inicio del encuadre de jefe |
| `Activate boss camera min` | `h1099` | `1567` `(9873, 1506)` | centro/mínimo X de la arena |
| `Active 64` | `h2420` | `1601` `(9877, 1265)` | cuerpo principal de Metal Sonic (22 imgs; 8 golpes `O = 8`) |
| `metalsonicvalues` | `h2334` | `1568` `(10713, 311)` | controlador oculto de ataques y contadores |
| `Dashsonic` | `h2271` | plantilla `1983` `(10263, 1097)` | Metal Sonic embistiendo en horizontal (6 imgs) |
| `laser` / `laser 2` | `h2411` / `h2266` | `1969` `(10732, 916)` / `1970` `(11323, 952)` | haz láser vertical/horizontal que dispara `Active 64` (3 imgs c/u) |
| `throw1` / `throw 2` | `h2251` / `h2369` | plantillas `1672` `(10560, 441)` / `1673` `(10650, 458)` | proyectil giratorio lanzado hacia el jugador y su estela (3 / 8 imgs) |
| `metalflash` | `h2278` | plantilla `2774` `(107, -385)` capa 6 | destello a pantalla completa al volver Metal Sonic tras `Dashsonic` |
| `Active object 12` | `h2274` | plantilla `1641` `(10594, 257)` | sprite de huida al derrotarlo (8 imgs) |
| `Fire Ball`, `Active 65`, `Boss Cannon L/R` | `h890, 895, 883, 969` | `(10241..10624, 270..339)` | **muertos:** `Fire Ball` se destruye en `#2277` y nada crea otra |
| `MetalSonicRingSteal` | `h2442` | `1737` `(1487, 2350)` | **no pertenece al jefe:** pertenece a `Active object 8` (grupo 25, `#367–#386`) |

#### Cámara y música (`A1 #2070–#2090`, `#2144–#2148`, `#2268–#2276`)
- Cuando `Master_Camera.A > X(Activate boss camera)` (`9604`): fija `Activate boss camera.A = 1` (`#2268`), bloqueando el retroceso izquierdo.
- Cuando `Master_Camera.A > X(Activate boss camera min)` (`9873`): fija `Activate boss camera min.A = 1`, `Activate boss camera.A = 0` (`#2270`), fija la X de la cámara en el borde de la arena y devuelve el adelanto `Master_Camera.G` a `0`.
- `Activate boss camera.B` sube `+1/tick` hasta `100` (`#2272–#2273`), elevando la vista `B / 2` = hasta `50 px` (`#2087`).
- **Música (`#2275–#2276`):** con `Activate boss camera min.A == 1` y `B > 0`, baja el volumen del canal 32 (`Desert Dash Act 1`) `-1/tick` hasta `0` (`#2275`). Al llegar a `0` con el jugador en el suelo (`L == 1`), vivo (`M != 9`), `Active 64.O > 0` y sin `Active 41`: detiene canal 32, pone volumen `70`, reproduce `VS Metal Sonic` en bucle y activa el grupo 237 (`#2276`). (Nota: si `Master_Level.Y == 1`, `#2148` también la reproduce a volumen `60`).

#### Máquina de estados, movimiento y ataques (`A1 #2277–#2352`)
- **Carga del acto (`#2277`, `#2326`, `#2343`):** `Active 64` oculto, `O = 8` (golpes), `F = 4`, `G = 38`; destruye `Fire Ball`, `Boss Destroy`, `Boss Explosion`, `Active object 12`, `Dashsonic`, `throw1`.
- **Activación del grupo 237 (`#2279`):** `A = y0` (`1265`), `B = x0` (`9877`), muestra `Active 64`, oculta `laser`.
- **Entrada (`#2282–#2283`, `#2286–#2287`):**
  - `D` sube `0 → 140` (`+1/tick`); mientras `70 < D < 140`, `A += 2` px/tick (baja `138 px`, hasta `y ≈ 1403`).
  - Con `D == 140`: `H += 1/tick`; en `H > 60` activa `Active 64.flag 0` (empieza el combate).
- **Flotación y persecución (`flag 0 == on`, `flag 2 == off`, `#2284–#2285`, `#2290–#2297`, `#2364`):**
  - Posición: `x = B`, `B += I`; `y = A + sin(C) * 3 - cos(K) * 20 - metalsonicvalues.H`.
  - Oscilación vertical: `C = (C + 2) mod 360` (`#2285`). Ciclo vertical `Q`: sube `+1/tick`; en `220 < Q` sube `K` `0 → 180` (`+1/tick`, baja `+40 px` en Y), en `Q > 500` sube `K` `180 → 360` (`+1/tick`, vuelve arriba), en `Q > 600` y `K >= 360` reinicia `Q = 0, K = 0` (`#2292–#2297`).
  - Persecución X: acelera `I` `±0.1 px/tick²` hacia `Player.X` con tope `±3 px/tick` (`#2290–#2291`). Al activarse `flag 2` (inicio de ataque), frena `I` hacia `0` a `±0.05 px/tick²` (`#2288–#2289`).
  - Orientación: cada tick mira hacia el jugador (`Active 64 code=14`, `#2364`).
- **Escudo eléctrico de proximidad (`A1 #2303–#2306`):**
  - Si `Active 64.flag 4 == off` (no está cargando el láser) y el jugador entra en `±40 X`, `±50 Y` de `Active 64`: `metalsonicvalues.G = 1` (se resetea a `0` cada tick en `#2303`), suena `15` (1 repetición, `#2305`) y `Active 64` cambia a **`animation(5)`** (escudo eléctrico, `#2306`), que **bloquea ataques y daña al jugador**.
- **Selector de ataque (`A1 #2299–#2302`, `#2307`):**
  - Al empezar `flag 0 == on`, fija `metalsonicvalues.B = Random(160)` (`#2299`). Cada tick `metalsonicvalues.A += 1` (`#2300`).
  - Cuando `A > B + 120` (`121..280` ticks): activa `Active 64.flag 2` (frena persecución, `#2301`) y suma `metalsonicvalues.C += 1/tick` (`#2302`).
  - En `C == 10` (`#2307`): elige `metalsonicvalues.D = Random(3)` (`0`, `1` o `2`) y activa `Active 64.flag 3`:

  1. **`D == 0`: Láser (`A1 #2308–#2315`):**
     - Solo arranca si `metalsonicvalues.G == 0` (jugador fuera del rango de escudo eléctrico): pasa a `animation(2)`, suena `son3k_028b` (carga) y activa `flag 4` (`#2308–#2309`).
     - Con `flag 4 == on` (`#2310`): `metalsonicvalues.E += 1/tick`, coloca `laser` en `(0, -151)` y `laser 2` en `(350, 0)` (referencia relativa de `laser`/`laser 2` en el `.mfa`: **SIN CONFIRMAR** si es relativa a `Active 64` o a `laser`) y activa **`flag 5`** (vuelve vulnerable a `Active 64` a jugador normal en `#2358`).
     - En `E == 195`: suena `son3k_003b` (disparo) y activa `laser.flag 1` (`#2311`).
     - Mientras `laser.flag 1 == on`: `laser` y `laser 2` son visibles durante `50` ticks (`laser.A: 0 → 50`, `#2313–#2315`).
     - En `E > 260`: vuelve a `animation(0)`, apaga `flag 2, 3, 4, 5` y pone `metalsonicvalues.A..E = 0` (`#2312`).

  2. **`D == 1`: Embestida `Dashsonic` (`A1 #2317–#2333`):**
     - `Active 64` asciende fuera de pantalla: `metalsonicvalues.H` acelera `+0.5` hasta `5` (`#2317`) y resta `Active 64.Y -= H` hasta `Y <= vista_sup - 100` (`#2318`).
     - Contador `metalsonicvalues.I` sube `0 → 100` (`#2319`). En `I == 100`: elige `J = Random(4) + 1` (`1..4`, `#2320`), suena `dash` y crea `Dashsonic` con `speed = 30` (`≈ 3.75 px/tick`, **ESTIMADO**) en una de 4 trayectorias fijas (`#2321–#2324`):
       - `J == 1`: `(9567, 1494)` hacia derecha (`direction(1)`, ras de suelo).
       - `J == 2`: `(10168, 1492)` hacia izquierda (`direction(65536)`, ras de suelo).
       - `J == 3`: `(10165, 1423)` hacia izquierda (`direction(65536)`, altura media).
       - `J == 4`: `(9623, 1423)` hacia derecha (`direction(1)`, altura media).
     - Cada tick `Dashsonic.A += 1` (`#2325`). En `A > 145`: crea `metalflash` en `(vista_izq, vista_sup)` y suena `Sound_TeleportFire` (`#2328`). En `A > 150`: destruye `Dashsonic` y `metalflash`, reinicia `metalsonicvalues.A..E, H..J = 0`, apaga `flag 2, 3, 4, 5` y vuelve `Active 64` a `animation(0)` (`#2327`).
     - `Dashsonic` tiene su propio contador de invulnerabilidad `Dashsonic.B` (`40` ticks, `animation(1)` al parpadear, `animation(0)` normal, `#2329–#2330`).

  3. **`D == 2`: Proyectiles `throw1` (`A1 #2336–#2350`):**
     - `metalsonicvalues.M += 1/tick`, `Active 64` en **`animation(5)`** (escudo eléctrico activo, `#2336`) y suena `son3k_025b` al inicio (`#2337`).
     - En `M == 80`: detiene `son3k_025b`, suena `Sound_TeleportFire` y crea `throw1` en `(0, 0)` relativo a `Active 64` (`#2338`).
     - En `M == 100`: vuelve a sonar `son3k_025b` (`#2339`).
     - En `M == 180`: detiene `son3k_025b`, suena `Sound_TeleportFire` y crea un segundo `throw1` (`#2340`).
     - En `M == 200`: vuelve a `animation(0)`, apaga `flag 2, 3, 4, 5` y reinicia `metalsonicvalues.A..E, M = 0` (`#2341`).
     - Física de `throw1`: al crearse apunta al jugador (`code=14`) con `speed = 20` (`≈ 2.5 px/tick`, **ESTIMADO**, `#2342`), gira `-10°/tick` (`#2325`), deja cada tick una estela `throw 2` que vive `6` ticks (`D > 5`, `#2303`, `#2344–#2345`), y se destruye fuera de la vista (`±50 X`, `±20 Y`, `#2346–#2349`).

#### Daño, parpadeo, derrota y fin (`A1 #2331–#2333`, `#2353–#2379`, `#2642`)
- **Qué daña al jugador (`Active 64.O > 0`):**
  - `Active 64` mientras muestra `animation(5)` (escudo eléctrico) con `R == 0` (`#2361`).
  - `laser` y `laser 2` mientras están visibles (`code=-29`) con `R == 0` (`#2359–#2360`).
  - `throw1` al tocar `Player` (fija `R = 1`, `#2350`).
  - `Dashsonic` si el jugador no es Super (`Player_Others.A == 0`), está en estado normal (`M == 0`) y `Dashsonic.B == 0` (`#2333`).
- **Qué daña a Metal Sonic (`O > 0`; sonido `2c`, `O -= 1`):**
  - **Contra `Active 64` (`N == 0`):**
    - **Jugador normal (`Player_Others.A == 0`):** solo puede golpearlo cuando `flag 5 == on` (durante el ataque de láser) y el jugador está saltando (`M == 1`, `#2358`): rebota `vx = -vx, vy = -5`, pone `N = 60` (60 ticks de invulnerabilidad).
    - **Super (`Player_Others.A == 1`):** si `Active 64` está en `animation(5)` (escudo), rebota sin dañarlo (`vx = ±4, vy = -vy`, `#2353–#2354`); si NO está en `animation(5)`, lo daña con `CharacterSensor`/`SensorLeftBig`/`SensorRightBig`, rebote `vy = -vy` (y `vx = ±4` en laterales) y `N = 40` (`#2355–#2357`).
  - **Contra `Dashsonic` (`Dashsonic.B == 0`):**
    - Jugador normal atacando (`Z == 1`): `vx = -vx, vy = -5`, `O -= 1`, `Dashsonic.B = 40` (`#2332`).
    - Super (`Player_Others.A == 1`): `vy = -5`, `O -= 1`, `Dashsonic.B = 40` (`#2331`).
- **Parpadeo:** `Active 64.N > 0` decrece `-1/tick` y fija `animation(1)` (`#2642`); al llegar a `N == 0` vuelve a `animation(0)` (`#2366`).
- **Derrota (`O == 0`, `#2367–#2379`):**
  - Activa `flag 2`, fija `M = 2000`, destruye `metalsonicvalues`, `Fire Ball`, `Active 65` y suma `P += 1/tick` (`#2367–#2368`).
  - `0 < P < 80`: sonido `2c` cada `110 ms` (`≈ 7 ticks`), `Effects_Explosion01` cada `200 ms` (`12 ticks`) y `Boss Explosion` cada `110 ms` en `Dashsonic` si existe o en `Active 64` (`±32 X`, `+15 ± 24 Y`, `#2369–#2373`, `#2377–#2379`).
  - `P == 80` (`#2374`): sonido `39lo`, detiene canal 32, crea `Boss Destroy` en `(vista_izq, vista_sup)`.
  - `P == 120` (`#2375`): destruye `Boss Destroy`, oculta `Active 64`, crea `Active object 12` en `(0, 0)` con `A = x0` (huye subiendo `y -= 1` y acelerando `B += 0.05` hasta `3 px/tick` a la derecha, `#2280–#2281`).
  - `P == 160` (`#2376`): fija `EvenMoreValues!.I = 1`. Como en el Acto 1 `EvenMoreValues!.H == 1`, dispara el **letrero `Active 41`** (`#2381`, ver sección 8).

#### Defectos del original (Metal Sonic A1)
1. En `#2381` (al aparecer el letrero), intenta detener `Fang Boss 2` en vez de `VS Metal Sonic` (ya detenido en `#2374`).
2. `Fire Ball`, `Active 65` y `Boss Cannon L/R` están en el frame y tienen eventos residuales (`#2363–#2365`) heredados de Final Fall; nunca se usan en esta pelea. No portar.
3. En `#2367` si Metal Sonic muere durante `Dashsonic`, `Dashsonic` nunca se destruye en `P == 120` (solo oculta `Active 64` en `#2375`). En el port destruir/ocultar `Dashsonic` junto con `Active 64` en `P == 120`.

**Parecido ya portado:** mismo armazón de cámara, música y derrota `P = 0..160` que `port/levels/final_fall/act_1/boss/eggman_boss.gd`. **No se parece** a `port/levels/peak_panic/act_2/boss/metal_sonic.gd` (aquel es una persecución con bomba en snowboard sin vida ni ataques de láser/embestida).

---

### 7. Jefe final del Acto 2: Eggman Walker (`Active 64`, `bossmiddle`, `bossgun*`, `bossleg*`, `laser 3/4` — 8 golpes)

#### IDs y posiciones (Acto 2, capa 1)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `Activate boss camera` | `h1096` | `1693` `(11415, 2706)` | inicio del encuadre de jefe |
| `Activate boss camera min` | `h1099` | `1695` `(11684, 2705)` | centro/mínimo X de la arena |
| `Active 64` | `h2497` | `2217` `(11811, 2420)` | nodo raíz invisible/colisión de suelo del Walker (`O = 8` golpes, `N` invulnerabilidad, `Z` reloj maestro) |
| `bossmiddle` | `h2482` | `2336` `(12004, 2331)` | cabina/torso golpeable (4 imgs; guarda altura de agachado `A`, ángulo de cañones `C`, y banderas de ataque `2, 4, 10, 15`) |
| `bossgunback` / `bossgunfront` | `h2536` / `h2539` | `2230` `(12069, 2391)` / `2231` `(12069, 2407)` | cañones trasero y delantero que rotan `±30°` (4 imgs c/u) |
| `bosslegback` / `bosslegfront` | `h2551` / `h2490` | `1558` `(12045, 2382)` / `2337` `(12013, 2382)` | piernas trasera y delantera, dañan al contacto (4 imgs c/u) |
| `bosslegback 2` | `h2531` | plantilla `1559` `(12045, 2429)` | onda de choque al aterrizar o pisar; deja estelas `snowtrailright`/`snowtrailleft` |
| `snowtrailright` / `snowtrailleft` | `h2532` / `h2475` | plantillas `2338–2339` `(12271, 2291/2316)` | estela dañina de la onda de choque (se desvanece `+4/tick` hasta `128`) |
| `laser 3` / `laser 4` | `h2483` / `h2543` | `1864` `(12782, 2409)` / `1865` `(12782, 2413)` | rayos láser de los dos cañones (6 imgs c/u) |
| `Active 77` / `Active 81` | `h2519` / `h2535` | plantillas `2340, 2343` `(12462..12484, 2400..2439)` | partículas de carga que convergen hacia `bossgunfront` (9 imgs c/u) |
| `debricause` | `h2537` | plantilla `2341` `(12462, 2423)` | disparador invisible que crea `Effects_Explosion01` al tocar suelo en cada disparo láser |
| `Active 70` / `Active 71` | `h2517` / `h2521` | `1560` `(12783, 1760)` / `1561` `(12783, 1781)` | piezas acopladas a `bossmiddle` en `(0, 1)` y `(±9, 1)` (`#2284–#2285`; destruidas al morir `#200`) |
| `Active object 12` | `h2501` | plantilla `1763` `(12700, 1483)` | nave de huida de Eggman (6 imgs) |
| `bossmash1..4`, `bossmash 3` | `h2523, 2506, 2528, 2526, 2510` | plantillas `2225–2229` `(12542..12631, 2482..2567)` | restos giratorios (`Qualifier:52`) al derrotarlo |
| `Activate boss camera 2`, `laser`, `laser 2`, `laserl`, `laserR`, `Active 69`, `Active 80`, `Fire Ball`, `Active 65`, `Boss Cannon L/R`, `metalsonicvalues`, `metalsonicvalues 2` | varios | ver `frame16.json` | **muertos / residuos** (ver defectos) |

#### Cámara y música (`A2 #1910–#1914`, `#1968–#1972`, `#2093–#2101`)
- Mismo encuadre de cámara que el Acto 1 (`Activate boss camera` en `11415`, `min` en `11684`, elevación `B / 2` hasta `50 px`, `#2093–#2098`, `#1911`).
- **Música (`#2100–#2101`):** al llegar a `Activate boss camera min`, baja `Desert Dash Act 2` `-1/tick` hasta `0`; cuando llega a `0` con `L == 1`, `M != 9`, `Active 64.O > 0` y sin `Active 41`: detiene canal 32, pone volumen `70`, reproduce `boss` en bucle y activa el grupo 225 (`#2101`).

#### Ensamblaje visual y orden de capas (`A2 #2105`, `#2117–#2124`, `#2181–#2182`, `#2284–#2285`)
- `Active 64` se oculta cada tick (`code=26`, `#2105`) y actúa como pivote en el suelo (`x = B`, `y = A`, `B += I`, `A += K`, `#2108`).
- Orientación de `Active 64` cuando está erguido (`bossmiddle.A == 5`, `I == 0`, `flag 0 == on`, `#2117–#2118`): mira a la izquierda (`65536`) si `X > vista_der - 160`, o a la derecha (`1`) si `X < vista_der - 160`.
- Posiciones relativas de las piezas (con `s = -1` mirando izquierda, `s = +1` mirando derecha):
  - `bossmiddle`: `(Active 64.X + s * (bossmiddle.A / 2), Active 64.Y - 56 + bossmiddle.A)`.
  - `bossgunback`: `(bossmiddle.X, bossmiddle.Y - 16)`.
  - `bossgunfront`: `(bossmiddle.X - s * 26, bossmiddle.Y - 16)`.
  - `bosslegfront` (si `flag 1 == off`): `(Active 64.X - s * 7, Active 64.Y + bosslegfront.A)`.
  - `bosslegback` (si `flag 1 == off`): `(Active 64.X + s * 15, Active 64.Y + bosslegback.A)`.
  - `Active 70`: `(0, 1)` y `Active 71`: `(+s * 9, 1)` relativos a `bossmiddle` (`#2284–#2285`).
  - `laser 3` y `laser 4`: anclados en `(0, 0)` relativo a `bossgunfront`/`bossgunback` (objeto padre exacto **SIN CONFIRMAR**), con ángulo `bossmiddle.C` (izq.) o `-bossmiddle.C` (der.) (`#2181–#2182`).
- **Orden de dibujo (de atrás hacia delante, `#2119–#2120`, `#2181–#2182`):** las llamadas `code=58` (enviar al fondo en ese orden) dejan al fondo `bosslegback` → `bossgunback` → `bossmiddle` → `bossgunfront` → `bosslegfront` (delante). Cuando disparan los láseres, `laser 4` va detrás (`code=58`) y `laser 3` delante.

#### Máquina de estados, reloj maestro y 4 ataques (`A2 #2102–#2252`)
- **Carga (`#2102`):** `Active 64` oculto, `O = 8`, `bossmiddle.A = -3`, destruye `Fire Ball`, `Boss Destroy`, `Boss Explosion`, `Active object 12`, `laserl`, `laserR`, `bosslegback 2`.
- **Entrada (`#2104`, `#2110–#2116`):**
  - Con `flag 0 == off` y sin tocar suelo (`!code=-23`): baja `Active 64.A += 1 px/tick` mirando a la izquierda (`#2110`).
  - Al tocar suelo (`code=-23`, `#2115`): ejecuta fastloop `bossground` (sube `Active 64.Y -= 1` hasta salir del suelo, `#2116`), activa `Active 64.flag 0` y `bossmiddle.flag 1`.
  - `bossmiddle.A` sube `-3 → 5` (`+1/tick`, `#2111–#2112`) y apaga `bossmiddle.flag 1`.
- **Reloj maestro (`Active 64.Z`, `#2239–#2252`):** mientras `O > 0` y `Active 64.flag 0 == on`, `Z` suma `+1/tick` en un ciclo determinista de `3341` ticks (vuelve a `0` al pasar de `3340`, `#2252`):

| Tick `Z` | Bandera activada en `bossmiddle` | Ataque (`A2`) |
|---|---|---|
| `> 60` | `flag 10` (`#2240`) | **1. Barrido de láser** |
| `> 500` | `flag 2` (`#2241`) | **2. Embestida terrestre** |
| `> 750` | `flag 4` (`#2242`) | **3. Salto con onda de choque** |
| `> 880` | `flag 4` (`#2243`) | **3. Salto con onda de choque** (2.º) |
| `> 1010` | `flag 2` (`#2244`) | **2. Embestida terrestre** |
| `> 1260` | `flag 15` (`#2245`) | **4. Caminata aérea con pisotones** |
| `> 1820` | `flag 10` (`#2246`) | **1. Barrido de láser** |
| `> 2260` | `flag 4` (`#2247`) | **3. Salto con onda de choque** |
| `> 2390` | `flag 4` (`#2248`) | **3. Salto con onda de choque** (2.º) |
| `> 2520` | `flag 15` (`#2249`) | **4. Caminata aérea con pisotones** |
| `> 3080` | `flag 4` (`#2250`) | **3. Salto con onda de choque** |
| `> 3210` | `flag 4` (`#2251`) | **3. Salto con onda de choque** (2.º) |
| `> 3340` | `Z = 0` (`#2252`) | Reinicia el ciclo |

Detalle de los 4 ataques:

1. **Barrido de láser (`bossmiddle.flag 10`, `#2157–#2189`):**
   - Suena `son3k_028b` (carga, `#2159`). Durante `120` ticks (`E: 0 → 120`, `#2160`): cada `210 ms` (`≈ 13 ticks`) crea `Active 81` y cada `70 ms` (`≈ 4 ticks`) crea `Active 77` a `±80 - Random(32) X`, `±32 Y` de `bossgunfront`, apuntando hacia el cañón a `speed = 15` (`≈ 1.9 px/tick`) hasta fotograma `>= 8` (`#2161–#2166`, `#2184`, `#2186`).
   - En `E >= 120` activa `flag 11` (`#2167`): inclina `bossmiddle.C` de `0°` a `+30°` (`+2°/tick`, `#2168`); en `C == 30°` espera `50` ticks (`D: 0 → 50`, `#2169`) y luego barre `C` de `+30°` a `-30°` (`-0.5°/tick` mientras `G == 0`, `#2170`).
   - **5 disparos fijos** en `C == +30°, +15°, +1°, -15°, -30°` (`#2171–#2175`): cada uno pone `G = 30` (pausa el barrido 30 ticks). Mientras `G > 0` (`#2179–#2180`, `#2183`): muestra `laser 3` y `laser 4`, sacudida `Player_Others.M = 5`, suena `son3k_003b` (detiene `son3k_028b`) y lanza `debricause` hacia el jugador (al tocar suelo crea `Effects_Explosion01`, `#2187`).
   - Al llegar a `C <= -30°` espera `50` ticks (`F: 0 → 50`, `#2176`), devuelve `C` a `0°` (`+2°/tick`, `#2177`) y al llegar a `0°` reinicia `D = E = F = 0` y apaga `flag 10, 11` (`#2178`).

2. **Embestida terrestre (`bossmiddle.flag 2`, `#2126–#2139`):**
   - Activa `flag 3`. Se agacha `bossmiddle.A: 5 → 15` (`+0.5/tick`, `#2127`). Con `A == 15`, sube `bossmiddle.B += 1/tick` (`#2128`):
     - `40 < B < 102`: suelta polvo `Effects_Dust01` en `(0, -10)` con `speed = 5 + Random(10)` (`#2129–#2130`, enviado al fondo `#2139`).
     - `B > 80`: suena `Sound_Release` (una vez, `#2131`) y fija `Active 64.I = ±4 px/tick` en la dirección a la que mira (`#2132–#2133`).
     - `B > 102`: frena `I` hacia `0` a `±0.05 px/tick²` (snap a `0` si `|I| < 0.2`, `#2134–#2136`).
   - Al detenerse (`I == 0`), vuelve a erguirse `bossmiddle.A: 15 → 5` (`-0.5/tick`, `#2137`) y al llegar a `5` apaga `flag 2, 3` y pone `B = 0` (`#2138`).

3. **Salto con onda de choque (`bossmiddle.flag 4`, `#2147–#2154`, `#2113–#2114`, `#2140–#2144`):**
   - Se agacha `bossmiddle.A: 5 → 15` (`+0.5/tick`, `#2147`). Al llegar a `15`, salta con `Active 64.K = -5 px/tick` (una vez, `#2148`) y gravedad `+0.15 px/tick²` hasta `+4 px/tick` (`#2149`).
   - Al aterrizar (`K > 0` y toca suelo, `#2114`): ejecuta `bossground`, `K = 0`, activa `bossmiddle.flag 5`, sacudida `Player_Others.M = 30`, suena `Impact1` (`#2113`) y crea `bosslegback 2` en `(0, 0)` con dirección `ActionX(Active 64)` (velocidad de movimiento integrado de `bosslegback 2`: **SIN CONFIRMAR**).
   - Cada tick mientras existe `bosslegback 2`, deja estelas `snowtrailright` (si mira der.) o `snowtrailleft` (si mira izq.) que suben semitransparencia `+4/tick` hasta destruirse en `>= 128` (`32` ticks, `#2140–#2144`). `bosslegback 2` se destruye al salir `±50 px` de la vista (`#2153–#2154`).
   - Con `flag 5 == on`, se yergue `bossmiddle.A: 15 → 5` (`-0.5/tick`) y apaga `flag 4, 5` (`#2151–#2152`).

4. **Caminata aérea con pisotones (`bossmiddle.flag 15`, `#2195–#2236`):**
   - `bossmiddle.M += 1/tick` (`#2195`). Si `Active 64` mira a la derecha al empezar (`M < 10`), activa `bossmiddle.flag 17` (avanzará a la derecha; si no, a la izquierda, `#2196`).
   - Mientras `M < 400`: se agacha `A: 5 → 15` (`+0.5/tick`, `#2197`), salta en `A == 15` con `K = -6 px/tick` (`#2198`), frena con `+0.15/tick²` hasta detenerse en el aire (`K = 0` al llegar a `K > -0.2`, `#2199–#2200`).
   - Con `M > 80` y `bossmiddle.N == 0`: se desplaza horizontalmente a `1 px/tick` (`B += 1` hasta `vista_der - 40` si `flag 17 == on`, o `B -= 1` hasta `vista_izq + 40` si `flag 17 == off`, `#2201–#2202`).
   - **Dos pisotones** al cruzar `vista_izq + 120` y `vista_izq + 240` (`#2203–#2206`): cada cruce pausa el avance `30` ticks (`bossmiddle.N = 30`, decrece `-1/tick`, `#2211`). Al llegar a `N == 1`, extiende una pierna según lado respecto al centro `vista_izq + 160` (`flag 1` en `bosslegback` o `bosslegfront`, `#2207–#2210`).
   - La pierna extendida baja `5 px/tick` (fastloop de 5 pasos `+1 px` hasta `Y >= 2721`, `#2212–#2213`, `#2217–#2218`). Al tocar `Y >= 2721`: suena `Impact1`, sacudida `M = 30`, crea **2** `bosslegback 2` (uno a la izquierda y otro a la derecha, `#2215–#2216`, `#2220–#2221`).
   - Con `M > 400` (`#2222–#2236`): vuelve a bajar `Active 64` (`A += 1 px/tick` hasta `Y >= 2721`, recogiendo `bosslegback.A` y `bosslegfront.A` `-1/tick` hasta `0`, `#2234–#2236`), recoge las piernas en X a su sitio (`#2222–#2229`), gira la orientación (`#2232–#2233`), se yergue `bossmiddle.A: 15 → 5` y al terminar apaga `flag 15, 17`, `M = 0` y `flag 1, 2` de ambas piernas (`#2230–#2231`).

#### Daño, parpadeo, derrota y fin (`A2 #2255–#2280`, `#200–#212`)
- **Qué daña al jugador (`Active 64.O > 0`, `R == 0`):**
  - `bossmiddle` sin atacar (`Z == 0`, `#2260`).
  - `bosslegback` y `bosslegfront` siempre, incluso atacando (`#2261–#2262`).
  - `laser 3` y `laser 4` mientras `bossmiddle.G > 0` (`#2263–#2264`).
  - `snowtrailright` y `snowtrailleft` (`#2265–#2266`).
- **Qué daña al Walker (`Active 64.O > 0`, `N == 0`, `R == 0`, `Z == 1`; cada golpe: `O -= 1`, `N = 40`, sonido `2c`):**
  - Solo sobre **`bossmiddle`**:
    - `SensorRightBig + SensorBottomBig`: `vx = -3`, `vy = min(-vy, -5)` (`#2255`).
    - `SensorLeftBig + SensorBottomBig`: `vx = 3`, `vy = min(-vy, -5)` (`#2256`).
    - Solo `SensorLeftBig`: `vx = 3`, `vy = -2` (`#2257`).
    - Solo `SensorRightBig`: `vx = -3`, `vy = -2` (`#2258`).
    - `SensorTopBig`: `vy = 4` (`#2259`).
  - Nota: no tiene eventos separados para Super Sonic; Super lo daña con `Z == 1` igual que normal.
- **Parpadeo (`#2269–#2270`):** `Active 64.N > 0` decrece `-1/tick` y pone `animation(1)` en las 5 piezas (`bosslegback`, `bosslegfront`, `bossmiddle`, `bossgunback`, `bossgunfront`); en `N == 0` todas vuelven a `animation(0)`.
- **Derrota (`O == 0`, `#2271–#2280`, `#200–#212`):**
  - Activa `flag 2`, `M = 2000`, `bossmiddle.G = 0` (apaga láseres), destruye `metalsonicvalues`, `Fire Ball`, `Active 65`, `Active 69` y suma `P += 1/tick` (`#2271–#2272`).
  - `0 < P < 80`: sonido `2c` cada `110 ms` (`≈ 7 ticks`), `Effects_Explosion01` en `(0, -64)` cada `200 ms` (`12 ticks`), `Boss Explosion` cada `110 ms` en `(Active 64.X ± 32, Active 64.Y - 10 - Random(40))` (`#2273–#2275`, `#2279–#2280`).
  - `P == 80` (`#2276`): sonido `39lo`, detiene canal 32, crea `Boss Destroy` en `(vista_izq, vista_sup)`.
  - `P == 120` (`#2277`, `#200`): destruye `Boss Destroy`, `Active 70`, `Active 71`; oculta `Active 64`, `bosslegback`, `bosslegfront`, `bossmiddle`, `bossgunback`, `bossgunfront`; crea `Active object 12` (huida `y -= 1`, `vx += 0.05` hasta `3`, `#2105–#2106`), fija **`EvenMoreValues!.I = 1`** (repetido en `P == 160`, `#2278`) y crea 6 restos (`Qualifier:52`, `#200–#212`): 2 `bossmash 3` en `(15, -14)` y `(-25, -12)`, 2 `bossmash2` en `(-24, 23)` y `(14, 20)`, y 2 `bossmash1` en `(-9, 38)` y `(19, 38)`. Al caer `bossmash1` sobre suelo (`vy > 2`, `#212`), se parte en `bossmash3` + `bossmash4` con `Effects_Explosion01`, sonido `39lo` y sacudida `15`.
  - Al fijarse `EvenMoreValues!.I = 1` en el Acto 2 (`H == 2`), se abre la cámara hacia la **cápsula `Active 44`** (ver sección 8).

#### Defectos del original (Walker A2)
1. **Objetos muertos en el frame:** `Activate boss camera 2` (0 eventos), `laser`, `laser 2`, `laserl`, `laserR`, `Active 69`, `Active 80`, `Explosion 2`, `Fire Ball`, `Active 65`, `Boss Cannon L/R`, `metalsonicvalues`, `metalsonicvalues 2` no participan en la pelea (`#2190–#2192` sobre `Explosion 2` son código muerto). No portar.
2. En `#2214` (fastloop de `bosslegback` al llegar a `Y >= 2721`) detiene por error el fastloop `'bosslegfront'` en vez de `'bosslegback'` (inofensivo porque la condición `Y < 2721` ya impide seguir bajando).
3. En `#208` la rotación de `bossmash 3` lee el ángulo de `bossmash2` (`expr_83('bossmash2') + 3`) en vez del suyo propio. Corregir girando cada resto con su propio ángulo (`+3°/tick`).
4. En `#2277` fija `EvenMoreValues!.I = 1` ya en `P == 120` (40 ticks antes que en el resto de jefes) y vuelve a fijarlo en `P == 160` (`#2278`).

**Parecido ya portado:** mismo armazón de cámara, música y derrota `P = 0..160` que `port/levels/final_fall/act_1/boss/eggman_boss.gd` y `port/levels/peak_panic/act_2/boss/eggman_pendulum.gd` (`BossActor`). El Walker articulado con sus 4 ataques es nuevo.

---

## 8. Fin de acto: letrero (`Active 41`) vs cápsula (`Active 44`)

> **Conclusión directa:** **El Acto 1 acaba con letrero (`Active 41`) y el Acto 2 acaba con cápsula (`Active 44` + `Active object 18`).**

| Objeto | Acto 1 (`frame15.json`) | Acto 2 (`frame16.json`) |
|---|---|---|
| `Active 41` (letrero) | plantilla fuera `(-12 Y)` + capa 0; **creado en `A1 #2381`** | plantilla fuera `(-12 Y)` + capa 0; **nunca creado** |
| `Active 44` (botón de cápsula, `h978`) | `1571` `(10192, 1440)` capa 1 (**inalcanzable** tras el borde derecho de la arena en `x = 10033`) | `1700` `(12069, 2641)` capa 1 (**alcanzable** al desbloquearse la cámara) |
| `Active object 18` (cuerpo de cápsula) | `1570` `(10206, 1520)` capa 1 (inalcanzable) | `1699` `(12083, 2721)` capa 1 (objetivo del desplazamiento de cámara) |
| `Active 45` / `Active 46` (puertas) y `Active 47` (10 animales) | presentes junto a `Active 44` (sin uso) | `1701–1712` en `(12060..12105, 2589..2690)` capa 1 |

**Cómo lo decide el original:**
- Ambos actos comparten la misma pareja de grupos de fin de acto (`A1 #2381–#2422`, `A2 #2287–#2328`), diferenciados por `EvenMoreValues!.H` (número de acto: `1` en A1, `2` en A2; valor inicial de propiedades de objeto en el `.mfa`, **SIN CONFIRMAR** por texto de evento pero coherente con `A1 #2464–#2465` y `A2 #2374–#2375`).
- **Acto 1 (`H == 1`):** al fijarse `EvenMoreValues!.I = 1` tras vencer a Metal Sonic (`A1 #2376`), dispara **`A1 #2381`** (`I == 1` y `H == 1`), que crea el **letrero `Active 41`** en `(0, vista_sup - 32)` cayendo a la arena. `A1 #2412` (`H == 2`) no se dispara, así que `EvenMoreValues!.J` nunca vale `1`, la cámara nunca avanza hasta `(10192, 1440)` y `Active 44` queda fuera de juego.
- **Acto 2 (`H == 2`):** al fijarse `EvenMoreValues!.I = 1` tras vencer al Walker (`A2 #2277–#2278`), `A2 #2287` (`H == 1`) no se dispara. En su lugar dispara **`A2 #2318`** (`I == 1` y `H == 2`), que fija `EvenMoreValues!.J = 1`. Eso hace que:
  1. `Activate boss camera.B` baje `-5/tick` hasta `0` (`A2 #2096`).
  2. La cámara se desbloquee hacia la derecha a `+2 px/tick` hasta `X(Active object 18)` (`12083`, `A2 #1912–#1914`).
  3. Al pisar `Active 44` con `Player_SensorBottomBig` (`A2 #2319`): activa `Active 44.flag 0`, cambia `Active object 18` a `animation(12)`, suena `Sound_Destroy`, detiene canal 32, quita forma Super (`Player_Others.A = 0`), mueve `Active 47` a capa 2, crea las puertas `Active 45` en `(-17, -38)` (izq. `speed 7`) y `Active 46` en `(18, -37)` (der. `speed 7`) con `vy0 = -4` y gravedad `+0.2` (`A2 #2323–#2325`) en capa 3, y libera los 10 animales `Active 47` con retardo `Random(60) + 60` (`A2 #2320`, `#2326–#2328`).
  4. Al llegar `Active 44.A == 120` (`A2 #2321`): fija `EvenMoreValues!.D = 1` (inicia la pantalla de bonos de fin de acto).

**Nota sobre `docs/eventos/desert-dash.md`:** ese documento marcaba `A2 #2287` como «evento muerto» y dejaba `Active 44` como `SIN CONFIRMAR`; confirmado aquí que no es un defecto de A2, sino el diseño estándar de Fusion compartido entre actos (A1 usa `#2381` = letrero, A2 usa `#2318–#2321` = cápsula). En el port, `Active 44` solo se coloca en el Acto 2.

---

## Resumen de elementos SIN CONFIRMAR

- Fotogramas, duración exacta y velocidad interna de las animaciones de todos los badniks y jefes (en especial `moskito` `animation(1)`, `Robo-wasp` `animation(6)`, `RexonHead` `animation(5)`, y los cortes por fotograma `>= 7` / `>= 8` de `RexonFloorFire`, `Active 77` y `Active 81`).
- Velocidad de movimiento integrado de Fusion (`speed n ≈ n / 8` **ESTIMADO**) en `Waspbullet`, `crabfire`/`crabice`, `rexonoil`, `Active 103`, `Active 81` (rocas de Rexon y partículas del Walker), `Dashsonic`, `throw1`, `Qualifier:52`, `Active 45/46`, y la velocidad por defecto de `Bullet` (Rexon), `debricause` y `bosslegback 2` (Walker), que no tienen acción `code=6` en los eventos.
- Objeto padre exacto de las acciones `Create('...' at x, y)` y `Pos(x, y)` cuando el volcado no imprime el nombre del objeto relativo (en especial `laser` `(0, -151)` / `laser 2` `(350, 0)` en Metal Sonic A1 `#2310`, y `laser 3` / `laser 4` en Walker A2 `#2181–#2182`).
- Valor inicial de propiedades de objeto en el `.mfa` para `EvenMoreValues!.H` (`1` en A1, `2` en A2, inferido por `A1 #2381/#2412` y `A2 #2287/#2318`).
- Puntos por golpe a los jefes (ningún evento suma puntuación por golpe; solo la pantalla de bonos o la cápsula).
