# Desert Dash: guía tick a tick de los enemigos (T619 / A626)

Guía general de los actos: `docs/eventos/desert-dash.md`. Mecanismos de la zona: `docs/eventos/desert-dash-objetos.md`.

Convenciones de este documento:
- `A1 #n` = evento `#n` de `C:/ProyectosNE/SXGPC/.scratch/dd/ev15.txt` (frame 15, Acto 1).
- `A2 #n` = evento `#n` de `C:/ProyectosNE/SXGPC/.scratch/dd/ev16.txt` (frame 16, Acto 2).
- Posiciones, capas e identificadores de imagen (`images[...]`) salen de `C:/ProyectosNE/SXGPC/.scratch/dd/frame15.json` y `frame16.json`. «Dentro» = `0 ≤ x ≤ 15000` y `0 ≤ y ≤ 4000`.
- Dimensiones, hotspots y action points de imagen salen de `port/assets/desert_dash/images/manifest.json`; secuencias de fotogramas, velocidades (`min_speed == max_speed`, acumulador Fusion `+speed`/tick con paso `100`) y bucles (`repeat`, `repeat_frame`) salen de `port/assets/desert_dash/animations.json`.
- Variables del jugador: `px`/`py` = `Player_MovementValues` X (23) e Y (24); `vy` = G (6); `R` (17) = daño (`0` sin daño, `1` golpe); `Z` (25) = atacando (`0` no, `1` sí). En `Player_Others`: `A` (0) = Super; `M` (12) = onda expansiva de golpe Super/temblor (`> 0` limpia badniks en pantalla, p. ej. A1 #960–#961); `Y` (24) = estado visual (`20` = vuelo de Tails). En `EvenMoreValues!`: `C` (2) = invencibilidad (`> 0`). `GlobalVal(1:B)` = personaje (`1` = Tails).
- Banderas en objetos: `code=-25` (encendida), `code=-24` (apagada), `code=35` (encender), `code=36` (apagar). Dirección de Fusion (`code=23`): máscara de 32 direcciones (`1` = dir 0 derecha, `65536` = dir 16 izquierda, `1048576` = dir 20 abajo-izquierda 225°, `268435456` = dir 28 abajo-derecha 315°).
- Acciones comunes de destrucción: `code=24` = destruir; `Create('Effects_Explosion01' at 0,0)` = explosión (tinta ADD); `Create('badnikkillpoints' at 0,0)` + `NewVolumeController B += 1` = cadena de puntos `100 → 200 → 500 → 1000 → 10000` (A1 #2577–#2584). Ninguno de los tres enemigos crea un objeto animal independiente en sus eventos.

---

## 1. Mosquito (`moskito`)

### Posiciones por acto
Objeto `handle=2301` en ambos actos, 30 imágenes (`3545`–`3574`, tamaños de `39×22` a `12×39` en `manifest.json`). Todas las instancias están en `L1` y dentro del mapa, agrupadas en bandadas horizontales de 2 a 4 mosquitos separados ~50 px a la misma `y`.

- **Acto 1 (21 dentro, 0 fuera):**
  - `y=50` (2): `(2761, 50)`, `(2810, 50)`.
  - `y=226` (4): `(2078, 226)`, `(2129, 226)`, `(2179, 226)`, `(2228, 226)`.
  - `y=878` (4): `(6980, 878)`, `(7031, 878)`, `(7081, 878)`, `(7130, 878)`.
  - `y=949` (2): `(6654, 949)`, `(6705, 949)`.
  - `y=998` (2): `(4260, 998)`, `(4309, 998)`.
  - `y=1289` (3): `(5205, 1289)`, `(5255, 1289)`, `(5304, 1289)`.
  - `y=1383` (4): `(646, 1383)`, `(697, 1383)`, `(747, 1383)`, `(796, 1383)`.
- **Acto 2 (25 dentro, 0 fuera):**
  - `y=720` (4): `(1103, 720)`, `(1154, 720)`, `(1204, 720)`, `(1253, 720)`.
  - `y=1834` (4): `(3504, 1834)`, `(3555, 1834)`, `(3605, 1834)`, `(3654, 1834)`.
  - `y=2052` (3): `(9503, 2052)`, `(9553, 2052)`, `(9602, 2052)`.
  - `y=2130` (2): `(5018, 2130)`, `(5069, 2130)`.
  - `y=2852` (3): `(4873, 2852)`, `(4923, 2852)`, `(4972, 2852)`.
  - `y=2989` (3): `(7773, 2989)`, `(7823, 2989)`, `(7872, 2989)`.
  - `y=3130` (3): `(8205, 3130)`, `(8255, 3130)`, `(8304, 3130)`.
  - `y=3139` (3): `(9771, 3139)`, `(9821, 3139)`, `(9870, 3139)`.

### Estados y variables
No usa variables alterables; todo el estado va en 4 banderas:
- **Bandera 1:** activado (`off` en reposo; se enciende al entrar el jugador en rango, A1 #1847–#1848; A2 #1671–#1672).
- **Bandera 2:** vuelo hacia la izquierda (A1 #1848–#1849; A2 #1672–#1673).
- **Bandera 3:** vuelo hacia la derecha (A1 #1847, #1850; A2 #1671, #1674).
- **Bandera 4:** en picado (frena el avance horizontal e inicia el giro + caída vertical, A1 #1851–#1854; A2 #1675–#1678).

### Movimiento tick a tick
1. **Reposo (bandera 1 `off`):** inmóvil. Se activa cuando el jugador entra en `|y - py| < 130` y `|x - px| < 170` (estricto):
   - Si `px - 170 < x < px` y `py - 130 < y < py + 130`: enciende banderas 1 y 3 (vuela a la derecha; A1 #1847; A2 #1671).
   - Si `px < x < px + 170` y `py - 130 < y < py + 130`: enciende banderas 1 y 2 (vuela a la izquierda; A1 #1848; A2 #1672).
2. **Vuelo horizontal (bandera 1 `on`, bandera 4 `off`):**
   - Bandera 2 `on`: orienta a izquierda (`direction(65536)`) y suma `x -= 2 px/tick` (A1 #1849; A2 #1673).
   - Bandera 3 `on`: orienta a derecha (`direction(1)`) y suma `x += 2 px/tick` (A1 #1850; A2 #1674).
   - No gira ni se detiene si no cruza sobre el jugador.
3. **Giro para picado (bandera 1 `on`, bandera 4 `off`):**
   - Al entrar en `px - 20 < x < px + 20`: enciende bandera 4 (detiene el avance en X), reproduce `Something is falling` y cambia a `animation(1)` (A1 #1851; A2 #1675).
   - Cuando termina `animation(1)` (`code=-2`): cambia a `animation(2)` (A1 #1852; A2 #1676). Con 9 cuadros, `speed=80` y `repeat=1` (`port/assets/desert_dash/animations.json`), `animation(1)` dura `11,25 ticks` teóricos (**12 ticks** con acumulador Fusion `+80/tick`, paso `100`).
4. **Caída en picado (bandera 4 `on`, `animation(2)` reproduciéndose `code=-3`):**
   - Avanza `y += 5 px/tick` constantes, sin gravedad (A1 #1853; A2 #1677).
   - Al tocar terreno sólido (`code=-23`, solapamiento con backdrop): crea `Effects_Explosion01` en `(0, 0)`, reproduce `Sound_Destroy` y se destruye (`code=24`), sin dar puntos ni sumar a la cadena (A1 #1854; A2 #1678).

### Cuándo ataca y qué dispara
No dispara proyectiles. Su único ataque es el picado vertical al quedar dentro de `|x - px| < 20` una vez activado (A1 #1851–#1853; A2 #1675–#1677).

### Choque con el jugador, cómo muere y qué suelta
- **Daña al jugador:** si `Player_CharacterSensor` solapa `moskito`, `Z == 0` y `R == 0` → fija `R = 1` (golpe) (A1 #1857; A2 #1681).
- **Muere por ataque o invencibilidad:** si `Player_CharacterSensor` solapa `moskito` y (`EvenMoreValues! C > 0` o `Z == 1`): crea `Effects_Explosion01`, suena `Sound_Destroy`, se destruye, rebota al jugador con `vy = min(-vy, -5)`, crea `badnikkillpoints` y suma `NewVolumeController B += 1` (A1 #1859–#1860; A2 #1683–#1684).
- **Muere por vuelo de Tails desde abajo:** si `Player_Others Y == 20` y `Player_SensorTopBig` solapa `moskito`: explosión, `Sound_Destroy`, `vy = 3` (empuja a Tails hacia abajo), se destruye, `badnikkillpoints` y `NewVolumeController B += 1` (A1 #1855; A2 #1679).
- **Muere por los flickies de Super Tails:** si `GlobalVal(1:B) == 1`, `Player_Others A == 1` y `tailsbird` solapa `moskito`: explosión, `Sound_Destroy`, se destruye, `badnikkillpoints` y `NewVolumeController B += 1` (A1 #1856; A2 #1680).
- **Muere por onda expansiva (`Player_Others M > 0`):** si está en `|x - px| < 170` y `|y - py| < 130`: explosión, `Sound_Destroy`, se destruye, `badnikkillpoints` y `NewVolumeController B += 1` (A1 #1858; A2 #1682).
- **Autodestrucción contra el suelo:** explosión y `Sound_Destroy`, sin puntos (A1 #1854; A2 #1678).

### Animaciones y sonidos
- **Animaciones (`port/assets/desert_dash/animations.json`, `handle=2301`, `frames=[15, 16]`):**
  - `animation(0)` (reposo/vuelo horizontal): dir 0 `[3545, 3546, 3547, 3546, 3548, 3546]`, dir 16 `[3549, 3550, 3551, 3550, 3552, 3550]`; 6 cuadros, `speed=100` (`1 tick/cuadro`, ciclo de **6 ticks**), `repeat=0`, `repeat_frame=0` (bucle infinito). Action point (`manifest.json`, no usado en eventos): dir 0 `dx=-29..-35, dy=-21..-24`; dir 16 `dx=+29..+35, dy=-21..-24`.
  - `animation(1)` (giro hacia abajo, A1 #1851–#1852; A2 #1675–#1676): dir 0 `[3546, 3557, 3558, 3559, 3560, 3561, 3562, 3563, 3564]`, dir 16 `[3573, 3574, 3565, 3566, 3567, 3568, 3569, 3570, 3571]`; 9 cuadros, `speed=80` (`1,25 ticks/cuadro`, **12 ticks** totales hasta terminar), `repeat=1`, `repeat_frame=8`. Action point (no usado): de `(-35, -24)` a `(+24, -34)` en dir 0 y de `(+35, -24)` a `(-24, -34)` en dir 16.
  - `animation(2)` (picado vertical, A1 #1852–#1853; A2 #1676–#1677): dir 0 `[3572]`, dir 16 `[3571]`; 1 cuadro (`12×39`, `hs=[0, 20]`, `ap=[-24, -14]`, `dx=-24, dy=-34`), `speed=50` (`2 ticks/cuadro`), `repeat=0`, `repeat_frame=0` (bucle infinito).
  - `animation(12)` (sin uso en eventos): dir 0 `[3553, 3554]`, dir 16 `[3555, 3556]` (`32×27` `hs=[16, 13]` `ap=[16, 13]`, `18×32` `hs=[9, 16]` `ap=[-9, -17]`/`[27, -17]`); 2 cuadros, `speed=36` (~2,78 ticks/cuadro, ciclo ~5,56 ticks), `repeat=0`, `repeat_frame=1`.
- **Sonidos:** `Something is falling` al iniciar el picado (A1 #1851; A2 #1675); `Sound_Destroy` al morir o estrellarse contra el suelo (A1 #1854–#1856, #1858–#1860; A2 #1678–#1680, #1682–#1684).

### Diferencias y defectos entre actos
- Los 14 eventos de A1 (#1847–#1860) y A2 (#1671–#1684) son **idénticos** en orden, condiciones y acciones.
- **Defecto menor en ambos actos:** si `x == px` exacto al entrar el jugador en rango vertical, ni #1847 ni #1848 se disparan hasta que `x != px`. Además, el picado no exige que el mosquito esté por encima del jugador (`|x - px| < 20` basta) ni tiene límite de caída si no encuentra suelo (en el port, la descarga fuera de vista evita fugas).

### Base reutilizable
Se parece a `port/engine/simulation/objects/badniks/buzzbomber.gd` (ambos heredan de `Badnik` y vuelan horizontalmente). Difiere en que `moskito` no patrulla ni gira en un rango fijo, arranca solo al acercarse el jugador, no dispara proyectiles y entra en un picado vertical que lo destruye al tocar terreno sólido.

---

## 2. Avispa (`Robo-wasp` y `Waspbullet`)

### Posiciones por acto
- **`Robo-wasp`** (`handle=2376` en ambos actos; 10 imágenes `[1836, 1837, 1838, 1880, 1881, 1882, 1865, 1863, 1867, 1884]`, todas las instancias en `L1` y dentro del mapa):
  - **Acto 1 (5 dentro, 0 fuera):** `(1232, 1949)`, `(2158, 649)`, `(2696, 1242)`, `(6322, 1510)`, `(8537, 1003)`.
  - **Acto 2 (5 dentro, 0 fuera):** `(2021, 1692)`, `(4113, 2290)`, `(8928, 1220)`, `(9246, 1388)`, `(10218, 2010)`.
- **`Waspbullet`** (`handle=2465` en ambos actos; 3 imágenes `[1835, 1860, 1861]`, `7×7`, hotspot `[3, 3]`):
  - **Acto 1:** 1 instancia plantilla dentro en `(0, 0)` `L0` (y 1 fuera en `(-51, 602)` `L1`).
  - **Acto 2:** 1 instancia plantilla dentro en `(0, 0)` `L0` (y 1 fuera en `(-566, 304)` `L1`).
  - La instancia `(0, 0)` se destruye en el primer tick por estar fuera de la vista (A1 #1887–#1890; A2 #1711–#1714); los proyectiles reales se crean al disparar.

### Estados y variables
- **`Robo-wasp`:**
  - `AltVal(0:A)`: contador de pausa/disparo en ticks (`0` en reposo/acercamiento; sube `+1`/tick con bandera 4 `on`, A1 #1872; A2 #1696; vuelve a `0` al reiniciar, A1 #1869, #1874; A2 #1693, #1698).
  - **Bandera 1:** activada (A1 #1863; A2 #1687).
  - **Bandera 2:** sentido izquierda (A1 #1865; A2 #1689).
  - **Bandera 3:** sentido derecha (A1 #1864; A2 #1688).
  - **Bandera 4:** fase de frenado, disparo y retirada (A1 #1867, #1871–#1873; A2 #1691, #1695–#1697).
- **`Waspbullet`:** sin variables alterables ni banderas; usa movimiento integrado de Fusion (dirección + arranque `code=5` + velocidad `code=6 [20]`, A1 #1885–#1886; A2 #1709–#1710).

### Movimiento tick a tick
1. **Reposo (bandera 1 `off`):** inmóvil. Se activa cuando `|x - px| < 170` y `|y - py| < 130` (enciende bandera 1; A1 #1863; A2 #1687).
2. **Elección de sentido (bandera 1 `on`, banderas 2 y 3 `off`):**
   - Si `x < px`: enciende bandera 3 (derecha; A1 #1864; A2 #1688).
   - Si `x > px`: enciende bandera 2 (izquierda; A1 #1865; A2 #1689).
3. **Acercamiento (bandera 1 `on`, bandera 4 `off`):**
   - Bandera 3 (derecha): `x += 2 px/tick`, `direction(1)` (A1 #1866; A2 #1690). Al llegar a `x > px - 80`, enciende bandera 4 (A1 #1867; A2 #1691).
   - Bandera 2 (izquierda): `x -= 2 px/tick`, `direction(65536)` (A1 #1870; A2 #1694). Al llegar a `x < px + 80`, enciende bandera 4 (A1 #1871; A2 #1695).
4. **Pausa y disparo (bandera 4 `on`, `0 < A < 60`):**
   - Cada tick: `A += 1` (A1 #1872; A2 #1696).
   - Quieta en X durante 59 ticks (`A = 1..59`), con `animation(6)` (A1 #1882; A2 #1706).
   - En `A == 30` (0,5 s tras frenar) dispara una vez (ver sección siguiente).
5. **Retirada rápida (bandera 4 `on`, `A >= 60`):**
   - Bandera 3 (derecha): `x += 3 px/tick`, `direction(1)` (A1 #1868; A2 #1692).
   - Bandera 2 (izquierda): `x -= 3 px/tick`, `direction(65536)` (A1 #1873; A2 #1697).
   - En `A > 60` vuelve a `animation(0)` (A1 #1884; A2 #1708); en `A == 60` exacto ya se mueve 1 tick antes de cambiar la animación.
6. **Reinicio (vuelve a reposo):**
   - Si bandera 3 `on` y `x > px + 200` (A1 #1869; A2 #1693), o bandera 2 `on` y `x < px - 200` (A1 #1874; A2 #1698): apaga banderas 1, 2, 3 y 4 y pone `A = 0` (vuelve a `animation(0)`, A1 #1883; A2 #1707). Si el jugador vuelve a entrar en `±170 × ±130`, repite el ciclo.

### Cuándo ataca y qué dispara
- **Disparo (A1 #1885–#1886; A2 #1709–#1710):** una sola vez mientras dure la condición (`code=-7`), cuando `A >= 30`:
  - Crea `Waspbullet` en `(0, 0)` respecto al punto de acción de `Robo-wasp` (`port/assets/desert_dash/animations.json` + `manifest.json`). En `animation(6)` (`speed=80`, `repeat=0`, `repeat_frame=0`), dir 0 alterna `1865` (`hs=[14, 13]`, `ap=[20, 35]` → `dx=+6, dy=+22`) y `1863` (`hs=[17, 8]`, `ap=[22, 30]` → `dx=+5, dy=+22`); dir 16 alterna `1867` (`hs=[22, 13]`, `ap=[16, 35]` → `dx=-6, dy=+22`) y `1884` (`hs=[22, 8]`, `ap=[17, 30]` → `dx=-5, dy=+22`). Al entrar en `animation(6)` en `A == 1` y disparar en `A == 30`: tras 29 avances (`29×80=2320` → cuadro 1) sale en `(±5, +22)`; tras 30 avances (`30×80=2400` → cuadro 0) sale en `(±6, +22)`.
  - Reproduce `Shoot1`, arranca el movimiento (`code=5`) y fija velocidad `20` (`code=6 [20]`). En movimiento Ball de Fusion (`velocidad / 8`), equivale a `2,5 px/tick` en diagonal a 45° hacia abajo (`vx ≈ ±1,768 px/tick`, `vy ≈ +1,768 px/tick`, sin gravedad):
    - Bandera 3 (derecha): `direction(268435456)` = dir 28 = 315° (abajo-derecha; A1 #1885; A2 #1709).
    - Bandera 2 (izquierda): `direction(1048576)` = dir 20 = 225° (abajo-izquierda; A1 #1886; A2 #1710).
- **Vida del proyectil:** sin temporizador; se destruye al salir de la vista con margen `x < left - 50`, `x > right + 50`, `y < top - 20` o `y > bottom + 20` (A1 #1887–#1890; A2 #1711–#1714). No se destruye al chocar con terreno ni al golpear al jugador.
- **Estela visual:** cada tick que haya al menos un `Waspbullet` (`code=-32 [> 0]`), crea `Shooterbullet 2` en `(0, 0)` (tinta ADD; A1 #1891; A2 #1715), que se destruye al terminar su `animation(0)` (A1 #1970; A2 #1794).

### Choque con el jugador, cómo muere y qué suelta
- **`Waspbullet` daña al jugador:** si `Player_CharacterSensor` solapa `Waspbullet` y `R == 0` → `R = 1` (A1 #1875; A2 #1699). No comprueba `Z == 0`, así que daña incluso atacando (la inmunidad Super/invencible se resuelve en la lógica general de daño).
- **`Robo-wasp` daña al jugador:** si `Player_CharacterSensor` solapa `Robo-wasp`, `Z == 0` y `R == 0` → `R = 1` (A1 #1878; A2 #1700).
- **Muere por ataque o invencibilidad:** `EvenMoreValues! C > 0` o `Z == 1` tocando `Player_CharacterSensor`: `Effects_Explosion01`, `Sound_Destroy`, `code=24`, rebote `vy = min(-vy, -5)`, `badnikkillpoints`, `NewVolumeController B += 1` (A1 #1880–#1881; A2 #1704–#1705).
- **Muere por vuelo de Tails desde abajo:** `Player_Others Y == 20` y `Player_SensorTopBig` tocando `Robo-wasp`: explosión, `Sound_Destroy`, `vy = 3`, `code=24`, `badnikkillpoints`, `NewVolumeController B += 1` (A1 #1876; A2 #1701).
- **Muere por flickies de Super Tails:** `GlobalVal(1:B) == 1`, `Player_Others A == 1`, `tailsbird` tocando `Robo-wasp`: explosión, `Sound_Destroy`, `code=24`, `badnikkillpoints`, `NewVolumeController B += 1` (A1 #1877; A2 #1702).
- **Muere por onda expansiva (`Player_Others M > 0`):** dentro de `±170 × ±130`: explosión, `Sound_Destroy`, `code=24`, `badnikkillpoints`, `NewVolumeController B += 1` (A1 #1879; A2 #1703).

### Animaciones y sonidos
- **Animaciones de `Robo-wasp` (`port/assets/desert_dash/animations.json`, `handle=2376`, `frames=[15, 16]`):**
  - `animation(0)` (vuelo, `A == 0` o `A > 60`, A1 #1883–#1884; A2 #1707–#1708): dir 0 `[1836, 1837, 1838, 1837]`, dir 16 `[1880, 1881, 1882, 1881]`; 4 cuadros (`52×30`, `50×32`, `50×33`), `speed=80` (`1,25 ticks/cuadro`, ciclo de **5 ticks**), `repeat=0`, `repeat_frame=0` (bucle infinito). Action point (`manifest.json`, no usado en vuelo): `(0, 0)`, `(∓24, -12)`, `(∓1, -2)` en dir 0/16.
  - `animation(6)` (postura de disparo, `0 < A < 60`, A1 #1882; A2 #1706): dir 0 `[1865, 1863]`, dir 16 `[1867, 1884]`; 2 cuadros (`37×37` y `40×32`), `speed=80` (`1,25 ticks/cuadro`, ciclo de **2,5 ticks**; 5 ticks cada 2 ciclos), `repeat=0`, `repeat_frame=0` (bucle infinito). Action point (`manifest.json`): cuadro 0 `(±6, +22)`, cuadro 1 `(±5, +22)` (signo `+` en dir 0, `-` en dir 16).
- **Animaciones de `Waspbullet` (`port/assets/desert_dash/animations.json`, `handle=2465`, `frames=[15, 16]`):** `animation(0)`, dir 0 `[1835, 1860, 1861]` (`7×7`, `hs=[3, 3]`, `ap=[-5, -7]` → `dx=-8, dy=-10`); 3 cuadros, `speed=25` (`4 ticks/cuadro`, ciclo de **12 ticks**), `repeat=0`, `repeat_frame=0` (bucle infinito). Estela `Shooterbullet 2` (`handle=1149`): `animation(0)`, dir 0, 11 cuadros `[5581, 5581, 5581, 5583, 5583, 5584, 5585, 5586, 5587, 5588, 4651]` (8 imágenes únicas, tinta ADD), `speed=100` (`1 tick/cuadro`, **11 ticks** totales), `repeat=1`, `repeat_frame=0`.
- **Sonidos:** `Shoot1` al disparar (A1 #1885–#1886; A2 #1709–#1710); `Sound_Destroy` al morir (A1 #1876–#1877, #1879–#1881; A2 #1701–#1705).

### Diferencias y defectos entre actos
- **Orden de eventos de daño en A2 (defecto):** en A1, los eventos de Tails volando (#1876) y `tailsbird` (#1877) van **antes** que el daño con `Z == 0` (#1878); en A2, el daño con `Z == 0` (#1700) va **antes** que Tails volando (#1701) y `tailsbird` (#1702), por lo que Tails volando puede recibir golpe en A2 en vez de destruir la avispa si ambos sensores solapan en el mismo tick. En el port debe prevalecer el ataque desde abajo de Tails (como A1).
- **Condición global `code=-7` en el disparo (defecto en ambos actos):** `Special code=-7` en A1 #1885–#1886 / A2 #1709–#1710 es por evento y no por instancia; si dos avispas comparten sentido y solapan su ventana `A >= 30`, la segunda no dispara. En el port, el disparo debe ser por instancia (al pasar `A` por 30).
- **Instancia plantilla `(0, 0)` de `Waspbullet`:** presente en `L0` en ambos actos; no debe colocarse como proyectil real en el port.

### Base reutilizable
Muy parecido a `port/engine/simulation/objects/badniks/buzzbomber.gd` (con `BadnikProjectile`). Difiere en:
- `Buzzbomber` patrulla continuamente a `±3 px/tick` en un rango fijo `±320 px` y dispara usando la diagonal `(x - px) - (y - py) < 4` tras una pausa fija; `Robo-wasp` espera quieta hasta `±170 × ±130`, avanza a `2 px/tick`, frena a `80 px` en X del jugador, espera 60 ticks disparando en el tick 30 (velocidad `2,5 px/tick` en diagonal 45°, con estela `Shooterbullet 2`), acelera a `3 px/tick` y se reinicia al alejarse `200 px` en X del jugador.

---

## 3. Cocodrilo (`crocodile` en A1 / `Active 12` en A2)

> **Hallazgo importante entre actos:** en el Acto 2 no desaparece el cocodrilo; está renombrado como **`Active 12`** (`handle=2476`) con exactamente las mismas 4 imágenes (`[3575, 3579, 3580, 3581]`), los mismos marcadores de giro (`Active 59` y `Active 61`) y los mismos 18 eventos (A2 #1651–#1668).

### Posiciones por acto
Objeto `handle=2468` (`crocodile`) en A1 y `handle=2476` (`Active 12`) en A2; 4 imágenes `[3575, 3579, 3580, 3581]` (`56×23` y `56×22`, hotspots `[25, 12]`/`[25, 11]` mirando a un lado y `[30, 12]`/`[30, 11]` al otro). Todas las instancias y sus topes invisibles `Active 59` (`handle=2472`, tope izquierdo) y `Active 61` (`handle=2322`, tope derecho) están en `L1` y dentro del mapa:

- **Acto 1 (2 dentro, 0 fuera):**
  - `(1243, 261)` entre `Active 59` `(1194, 259)` y `Active 61` `(1511, 263)` (tramo de `317 px`).
  - `(2499, 1890)` entre `Active 59` `(2450, 1889)` y `Active 61` `(2697, 1892)` (tramo de `247 px`).
- **Acto 2 — como `Active 12` (3 dentro, 0 fuera):**
  - `(2256, 2010)` entre `Active 59` `(2185, 2010)` y `Active 61` `(2325, 2010)` (tramo de `140 px`).
  - `(9232, 2807)` entre `Active 59` `(9183, 2806)` y `Active 61` `(9322, 2809)` (tramo de `139 px`).
  - `(10266, 2747)` entre `Active 59` `(10217, 2746)` y `Active 61` `(10369, 2749)` (tramo de `152 px`).

### Estados y variables
Al inicio del frame (A1 #1827; A2 #1651): oculta `Active 59` y `Active 61` (`code=26`) e inicializa:
- `AltVal(0:A)`: velocidad horizontal actual en `px/tick` (float; valor inicial `1`).
- `AltVal(1:B)`: posición X acumulada en coma flotante (valor inicial `X` del objeto).
- `AltVal(3:D)`: aceleración por tick (`0,1 px/tick²`).
- **Bandera 1:** jugador en rango de embestida (`off` al principio de cada tick, A1 #1828; A2 #1652; `on` si el jugador está dentro de `|x - px| < 80` y `|y - py| < 130`, A1 #1829; A2 #1653).
- **Bandera 2:** sentido objetivo de patrulla (`on` = derecha, valor inicial en A1 #1827 / A2 #1651; `off` = izquierda).

### Movimiento tick a tick
En cada tick (A1 #1828–#1839; A2 #1652–#1663):
1. **Avance y limpieza de bandera 1 (A1 #1828; A2 #1652):** apaga bandera 1, suma `B += A` y coloca `X = B`.
2. **Detección del jugador (A1 #1829; A2 #1653):** si `px - 80 < x < px + 80` y `py - 130 < y < py + 130`, enciende bandera 1.
3. **Ajuste de velocidad `A` con paso `D = 0,1 px/tick²`:**
   - **Bandera 2 `on` (hacia la derecha):**
     - Bandera 1 `on` y `A < 3`: `A += 0,1` (acelera hasta `+3 px/tick`, A1 #1830; A2 #1654).
     - Bandera 1 `off` y `A > 1`: `A -= 0,1` (frena hasta `+1 px/tick`, A1 #1831; A2 #1655).
     - Bandera 1 `off` y `A < 1`: `A += 0,1` (recupera hasta `+1 px/tick`, A1 #1832; A2 #1656).
   - **Bandera 2 `off` (hacia la izquierda):**
     - Bandera 1 `on` y `A > -3`: `A -= 0,1` (acelera hasta `-3 px/tick`, A1 #1833; A2 #1657).
     - Bandera 1 `off` y `A > -1`: `A -= 0,1` (recupera hasta `-1 px/tick`, A1 #1834; A2 #1658).
     - Bandera 1 `off` y `A < -1`: `A += 0,1` (frena hasta `-1 px/tick`, A1 #1835; A2 #1659).
   - Tiempo para acelerar de `1` a `3 px/tick` (o frenar de `3` a `1`): `20 ticks` (`0,33 s`). Al invertir sentido de `+1` a `-1` sin embestida: `20 ticks`; de `+3` a `-3` con embestida: `60 ticks`.
4. **Rebote en topes invisibles:**
   - Al solapar `Active 61` (tope derecho): apaga bandera 2 (pasa a ir a la izquierda; A1 #1836; A2 #1660).
   - Al solapar `Active 59` (tope izquierdo): enciende bandera 2 (pasa a ir a la derecha; A1 #1837; A2 #1661).
   - Como el cambio es por aceleración (`±0,1`), el cocodrilo frena suavemente más allá del tope antes de dar la vuelta.
5. **Orientación visual:** `A > 0` → `direction(1)` derecha (A1 #1838; A2 #1662); `A < 0` → `direction(65536)` izquierda (A1 #1839; A2 #1663).

### Cuándo ataca y qué dispara
No dispara proyectiles. Su ataque es la aceleración de patrulla (`±1 px/tick`) a embestida (`±3 px/tick`) mientras el jugador permanezca dentro de `|x - px| < 80` y `|y - py| < 130` (A1 #1829–#1835; A2 #1653–#1659).

### Choque con el jugador, cómo muere y qué suelta
- **Daña al jugador:** si `Player_CharacterSensor` solapa `crocodile`/`Active 12`, `Z == 0` y `R == 0` → `R = 1` (A1 #1840; A2 #1665).
- **Muere por ataque o invencibilidad:** `EvenMoreValues! C > 0` o `Z == 1` tocando `Player_CharacterSensor`: `Effects_Explosion01`, `Sound_Destroy`, `code=24`, rebote `vy = min(-vy, -5)`, `badnikkillpoints`, `NewVolumeController B += 1` (A1 #1841–#1842; A2 #1666–#1667).
- **Muere por flickies de Super Tails:** `GlobalVal(1:B) == 1`, `Player_Others A == 1`, `tailsbird` tocando el objeto: explosión, `Sound_Destroy`, `code=24`, `badnikkillpoints`, `NewVolumeController B += 1` (A1 #1843; A2 #1664).
- **Muere por onda expansiva (`Player_Others M > 0`):** dentro de `±170 × ±130`: explosión, `Sound_Destroy`, `code=24`, `badnikkillpoints`, `NewVolumeController B += 1` (A1 #1844; A2 #1668).
- **Sin evento de Tails volando desde abajo:** a diferencia de `moskito` y `Robo-wasp`, no tiene evento para `Player_Others Y == 20` con `Player_SensorTopBig` (enemigo de suelo).

### Animaciones y sonidos
- **Animaciones (`port/assets/desert_dash/animations.json`, `crocodile` `handle=2468` en frame 15 y `Active 12` `handle=2476` en frame 16, idénticas):** `animation(0)`, dir 0 `[3575, 3579]`, dir 16 `[3580, 3581]` (`56×23`/`56×22`); 2 cuadros, `speed=8` (`12,5 ticks/cuadro`, ciclo de **25 ticks**: 13 ticks cuadro 0 y 12 cuadro 1), `repeat=0`, `repeat_frame=0` (bucle infinito). Action point (`manifest.json`, no usado en eventos): dir 0 `(-51, -43)` / `(-56, -50)`; dir 16 `(+51, -43)` / `(+56, -50)`.
- **Sonidos:** `Sound_Destroy` al morir (A1 #1841–#1844; A2 #1664, #1666–#1668). Sin sonido de embestida.

### Diferencias y defectos entre actos
- **Renombrado en A2:** `crocodile` (`handle=2468`) pasa a llamarse `Active 12` (`handle=2476`) en A2, con 3 instancias dentro del mapa.
- **Defecto grave en A2 #66 (regla 11b, NO migrar):** al pisar aceite (`Oil Ocean`, `N == 0`, `Player_SensorBottomBig Z == 1`), A2 #66 suma `+1` por tick a `Active 12 A` (su velocidad horizontal) además de `oilval A`, disparando al cocodrilo a velocidades absurdas cuando el jugador pisa cualquier charco de aceite.
- **Orden de `tailsbird`:** en A1 #1843 va después de daño/ataque (#1840–#1842); en A2 #1664 va antes (#1665–#1667). Sin impacto salvo en el tick exacto en que un flicky y el jugador sin atacar coinciden.

### Base reutilizable
Se parece a `port/engine/simulation/objects/badniks/motobug.gd` solo en ser un badnik terrestre horizontal con rango de reacción al jugador y herencia de `Badnik`. Difiere en todo lo demás: `Motobug` oscila con tabla de coseno `±30 px`, se detiene al acercarse el jugador y actúa como bumper; `crocodile` patrulla entre dos marcadores (`Active 59`/`Active 61`) con inercia (`±0,1 px/tick²`), acelera de `1` a `3 px/tick` cuando el jugador está en `±80 × ±130`, y usa las reglas estándar de contacto de `Badnik`.

---

## Números para el port

| Enemigo | Constante | Valor | Evento |
|---|---|---|---|
| `moskito` | Rango de activación X | `±170 px` (estricto) | A1 #1847–#1848; A2 #1671–#1672 |
| `moskito` | Rango de activación Y | `±130 px` (estricto) | A1 #1847–#1848; A2 #1671–#1672 |
| `moskito` | Velocidad de vuelo horizontal | `2 px/tick` | A1 #1849–#1850; A2 #1673–#1674 |
| `moskito` | Ventana X de inicio de picado | `±20 px` (estricto) | A1 #1851; A2 #1675 |
| `moskito` | Velocidad de caída en picado | `5 px/tick` (sin gravedad) | A1 #1853; A2 #1677 |
| `moskito` | Animación `animation(0)` (vuelo) | 6 cuadros, `speed=100`, `repeat=0`, `repeat_frame=0` → **6 ticks/ciclo** (`1 tick/cuadro`) | `animations.json` (`handle=2301`) |
| `moskito` | Animación `animation(1)` (giro a picado) | 9 cuadros, `speed=80`, `repeat=1`, `repeat_frame=8` → **12 ticks** totales (`11,25` teóricos) | `animations.json` (`handle=2301`) |
| `moskito` | Animación `animation(2)` (picado) | 1 cuadro (`3572`/`3571`), `speed=50`, `repeat=0`, `repeat_frame=0` → **2 ticks/ciclo** (bucle) | `animations.json` (`handle=2301`) |
| `moskito` | Animación `animation(12)` (sin uso) | 2 cuadros, `speed=36`, `repeat=0`, `repeat_frame=1` → **~5,56 ticks** (fija en cuadro 1) | `animations.json` (`handle=2301`) |
| `moskito` | Rebote del jugador al matarlo | `vy = min(-vy, -5)` (`+3` si Tails `Y == 20`) | A1 #1855, #1859–#1860; A2 #1679, #1683–#1684 |
| `Robo-wasp` | Rango de activación X / Y | `±170 px` / `±130 px` | A1 #1863; A2 #1687 |
| `Robo-wasp` | Velocidad de acercamiento | `2 px/tick` | A1 #1866, #1870; A2 #1690, #1694 |
| `Robo-wasp` | Distancia X de frenado para disparar | `80 px` antes de `px` | A1 #1867, #1871; A2 #1691, #1695 |
| `Robo-wasp` | Duración de pausa antes de acelerar | `60 ticks` (1,0 s) | A1 #1868, #1872–#1873, #1882; A2 #1692, #1696–#1697, #1706 |
| `Robo-wasp` | Tick de disparo dentro de la pausa | `30 ticks` (0,5 s) | A1 #1885–#1886; A2 #1709–#1710 |
| `Robo-wasp` | Velocidad de retirada tras disparar | `3 px/tick` | A1 #1868, #1873; A2 #1692, #1697 |
| `Robo-wasp` | Distancia X de reinicio a reposo | `200 px` pasado `px` | A1 #1869, #1874; A2 #1693, #1698 |
| `Robo-wasp` | Animación `animation(0)` (vuelo) | 4 cuadros, `speed=80`, `repeat=0`, `repeat_frame=0` → **5 ticks/ciclo** (`1,25 ticks/cuadro`) | `animations.json` (`handle=2376`) |
| `Robo-wasp` | Animación `animation(6)` (disparo) | 2 cuadros (`1865`/`1863` dir 0; `1867`/`1884` dir 16), `speed=80`, `repeat=0`, `repeat_frame=0` → **2,5 ticks/ciclo** | `animations.json` (`handle=2376`) |
| `Robo-wasp` | Rebote del jugador al matarlo | `vy = min(-vy, -5)` (`+3` si Tails `Y == 20`) | A1 #1876, #1880–#1881; A2 #1701, #1704–#1705 |
| `Waspbullet` | Velocidad y dirección | `20` Fusion = `2,5 px/tick` a 45° abajo (`dir 28`/`20`, `vx ≈ ±1,768`, `vy ≈ +1,768`, gravedad `0`) | A1 #1885–#1886; A2 #1709–#1710 |
| `Waspbullet` | Punto de salida exacto (action point `Robo-wasp` `animation(6)`) | Cuadro 0 (`1865`/`1867`): `dx = ±6 px, dy = +22 px`; cuadro 1 (`1863`/`1884`): `dx = ±5 px, dy = +22 px` (`+` dir 0, `-` dir 16; en `A == 30`, 29 avances desde `A == 1` → cuadro 1) | A1 #1885–#1886; `animations.json`; `manifest.json` |
| `Waspbullet` | Animación `animation(0)` | 3 cuadros (`1835`, `1860`, `1861`), `speed=25`, `repeat=0`, `repeat_frame=0` → **12 ticks/ciclo** (`4 ticks/cuadro`) | `animations.json` (`handle=2465`) |
| `Shooterbullet 2` | Animación `animation(0)` (estela de `Waspbullet`) | 11 cuadros, `speed=100`, `repeat=1`, `repeat_frame=0` → **11 ticks** totales (`1 tick/cuadro`) | A1 #1891, #1970; `animations.json` (`handle=1149`) |
| `Waspbullet` | Márgenes de destrucción fuera de vista | `±50 px` en X, `±20 px` en Y | A1 #1887–#1890; A2 #1711–#1714 |
| `crocodile` / `Active 12` | Velocidad inicial y de patrulla | `1 px/tick` (sentido inicial derecha) | A1 #1827, #1831–#1832, #1834–#1835; A2 #1651, #1655–#1656, #1658–#1659 |
| `crocodile` / `Active 12` | Velocidad de embestida | `3 px/tick` | A1 #1830, #1833; A2 #1654, #1657 |
| `crocodile` / `Active 12` | Aceleración horizontal | `0,1 px/tick²` | A1 #1827, #1830–#1835; A2 #1651, #1654–#1659 |
| `crocodile` / `Active 12` | Rango de embestida X / Y | `±80 px` / `±130 px` | A1 #1829; A2 #1653 |
| `crocodile` / `Active 12` | Animación `animation(0)` | 2 cuadros (`3575`/`3579` dir 0; `3580`/`3581` dir 16), `speed=8`, `repeat=0`, `repeat_frame=0` → **25 ticks/ciclo** (`12,5 ticks/cuadro`) | `animations.json` (`handle=2468`/`2476`) |
| `crocodile` / `Active 12` | Rebote del jugador al matarlo | `vy = min(-vy, -5)` | A1 #1841–#1842; A2 #1666–#1667 |
| Todos | Rango de limpieza por onda (`Player_Others M > 0`) | `±170 px` X / `±130 px` Y | A1 #1844, #1858, #1879; A2 #1668, #1682, #1703 |
