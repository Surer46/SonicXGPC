# Palm Paradiso: guía de enemigos y jefes (T454 / A461)

Acto 1 = frame 17 del `.mfa` (2993 eventos, `.scratch/pa/ev17.txt`, `frame17.json`, `20000 × 2000`). Acto 2 = frame 18 (2948 eventos, `.scratch/pa/ev18.txt`, `frame18.json`, `16500 × 2000`). Referencia de unidades, variables del jugador y criterios de conversión: `docs/eventos/peak-panic.md` («Cómo leer los datos») y guía general `docs/eventos/palm-paradiso.md` (T443 / A453).

- `A1 #n` / `A2 #n`: número de evento exacto en `ev17.txt` / `ev18.txt`.
- Sumandos por evento (`X + 2`, `vy + 0.2`, `A + 0.75`): `px/tick` exactos (60 ticks/s).
- Velocidad del movimiento integrado de Fusion (`code=6`, `speed n`): `n / 8` px/tick (**ESTIMADO**, según `peak-panic.md`).
- Temporizadores `every n` (ms) a ticks (**ESTIMADO**, según `peak-panic.md`): `40 ms ≈ 2`, `50 ms = 3`, `80 ms = 5`, `100 ms ≈ 6`, `110 ms ≈ 7`, `200 ms = 12`.
- Direcciones de Fusion (`code=23`): `direction(1)` = derecha (0), `direction(65536)` = izquierda (16), `direction(65537)` = izquierda o derecha al azar; `direction(1048576)` = dirección 20 (abajo-izquierda), `direction(268435456)` = dirección 28 (abajo-derecha).
- Códigos de dibujo: `code=26` ocultar, `code=27` mostrar, `code=57` traer al frente de su capa, `code=58` enviar al fondo de su capa, `code=61 [n]` mover a la capa `n` de Fusion (capa `n - 1` del layout), `code=88` ángulo en grados.
- Banderas: `-24` = off, `-25` = on, `35` = activar, `36` = desactivar.
- «Plantilla fuera del frame»: instancia colocada con `x < 0`, `y < 0` o fuera de `0..ancho × 0..alto`, que no participa en juego salvo que un evento la cree o teletransporte.
- Tamaños de sprite en píxeles: no vienen en `frame17.json`/`frame18.json` (**SIN CONFIRMAR** sin abrir las imágenes o `animations.json`).

---

## Reglas comunes de los badniks de Palm Paradiso

Valen para `Robo-wasp`, `bodypiece` y `Active object 13` (palmera/coco), salvo las diferencias anotadas en cada sección:

- **Daño al jugador:** si `Player_CharacterSensor` toca al badnik con `Z == 0` (no ataca) y `R == 0`, pone `R = 1`.
- **Destrucción:**
  - Atacando (`Z == 1`) o invencible (`EvenMoreValues!.C > 0`): destruye (o marca bandera `1` en `bodypiece`), crea `Effects_Explosion01` en `(0, 0)` y `badnikkillpoints` en `(0, 0)`, suena `Sound_Destroy`, suma `+1` a `NewVolumeController.B` (cadena de puntos) y rebota al jugador con `vy = min(-vy, -5)`.
  - **Sacudida** (`Player_Others.M > 0`) dentro del rango `±170 X`, `±130 Y`: destruye sin rebote, mismos efectos y cadena (presente en `Robo-wasp` y `Active object 13`; ausente en `bodypiece` y `Active object 4`).
  - **Pájaro de Super Tails** (`GlobalVal(1:B) == 1`, `Player_Others.A == 1`, `tailsbird` solapa al badnik): mismos efectos y cadena (sin rebote en `Robo-wasp` y `Active object 13`; con rebote `min(-vy, -5)` en `bodypiece`; ausente en `Active object 4`).
  - **Hélices de Tails volando** (`Player_Others.Y == 20`, `Player_SensorTopBig` solapa al badnik): destruye, pone `vy = 3`, mismos efectos y cadena (presente en `Robo-wasp`, `bodypiece` y `Active object 13`; ausente en `Active object 4`).
- **Parpadeo:** los badniks mueren de 1 golpe y no parpadean.

---

## Enemigos

### 1. Avispa (`Robo-wasp`, `Waspbullet` y `Shooterbullet 2`)

**IDs y posiciones** (capa 1; `Robo-wasp` `h2376`, `Waspbullet` `h2465`):

| Acto | `Robo-wasp` dentro del frame (`id`, `(x, y)`) | `Waspbullet` (plantillas) |
|---|---|---|
| Acto 1 | 9: `1638` `(2390, 471)`, `1695` `(4679, 933)`, `1747` `(5866, 786)`, `1748` `(6147, 1352)`, `1752` `(6055, 503)`, `1852` `(7394, 644)`, `1929` `(10808, 863)`, `1946` `(11272, 341)`, `2016` `(9509, 236)` | `126` `(0, 0)` L0, `1639` `(-169, 737)` L1 |
| Acto 2 | 7: `1821` `(9308, 448)`, `2104` `(4187, 544)`, `2114` `(5359, 1732)`, `2126` `(6608, 952)`, `2149` `(10584, 50)`, `2288` `(5605, 315)`, `2300` `(11884, 1456)` | `124` `(0, 0)` L0, `1704` `(-169, 737)` L1 |

**Eventos:** A1 `#2059–#2087`; A2 `#1899–#1927` (idénticos, salvo el orden interno de crear `Waspbullet` y reproducir `Shoot1` en A1 `#2081–#2082` vs A2 `#1921–#1922`).

**Estados y banderas (`Robo-wasp`):**
- Bandera `1`: activo/detectado. Se activa cuando el jugador entra en `±170 X`, `±130 Y` (A1 `#2059`, A2 `#1899`).
- Bandera `3` (ir a la derecha): si `Robo-wasp.X < px` con banderas `1` on, `2` off, `3` off (A1 `#2060`, A2 `#1900`).
- Bandera `2` (ir a la izquierda): si `Robo-wasp.X > px` con banderas `1` on, `2` off, `3` off (A1 `#2061`, A2 `#1901`).
- Bandera `4`: frenado/en fase de disparo. Se activa cuando se acerca a `80 px` en X del jugador (`> px - 80` si va a la derecha, `< px + 80` si va a la izquierda; A1 `#2063`, `#2067`; A2 `#1903`, `#1907`).
- Contador `A`: con bandera `4` on, `A += 1` cada tick (A1 `#2068`, A2 `#1908`).

**Movimiento, ataque y reinicio:**
- Aproximación (bandera `4` off): `±2 px/tick` en X mirando al jugador (`direction(1)` o `direction(65536)`; A1 `#2062`, `#2066`; A2 `#1902`, `#1906`).
- Fase de disparo (`0 < A < 60`): se detiene y pone animación `6` (A1 `#2078`, A2 `#1918`). Con `A == 0` o `A > 60`: animación `0` (A1 `#2079–#2080`, A2 `#1919–#1920`).
- Disparo (una vez, al llegar a `A >= 30`, A1 `#2081–#2082`, A2 `#1921–#1922`): crea `Waspbullet` en `(0, 0)`, sonido `Shoot1`, arranca con `speed = 20` (`≈ 2.5 px/tick`, **ESTIMADO**) en diagonal hacia abajo (`direction(268435456)` = dir 28 si bandera `3` on; `direction(1048576)` = dir 20 si bandera `2` on).
- Retirada (`A >= 60`): `±3 px/tick` en X en la misma dirección fijada (`2` o `3`) (A1 `#2064`, `#2069`; A2 `#1904`, `#1909`).
- Reinicio al salir lejos: si `X > px + 200` (yendo a la derecha) o `X < px - 200` (yendo a la izquierda), apaga banderas `1, 2, 3, 4` y fija `A = 0` (A1 `#2065`, `#2070`; A2 `#1905`, `#1910`).
- `Waspbullet`: mientras exista al menos uno (`code=-32 [> 0]`), crea estela `Shooterbullet 2` (tinta ADD) en `(0, 0)` cada tick (A1 `#2087`, A2 `#1927`). Se destruye fuera de `[vista_izq - 50, vista_der + 50]` o `[vista_sup - 20, vista_inf + 20]` (A1 `#2083–#2086`, A2 `#1923–#1926`).

**Daño, muerte, sonido y dibujo:**
- `Waspbullet` daña con `R == 0` aunque el jugador ataque (A1 `#2071`, A2 `#1911`).
- `Robo-wasp` daña con `Z == 0`, `R == 0` (A1 `#2072`, A2 `#1912`).
- Muere por: hélices de Tails (`vy = 3`, A1 `#2073`, A2 `#1913`), `tailsbird` (A1 `#2074`, A2 `#1914`), sacudida (A1 `#2075`, A2 `#1915`), invencibilidad (A1 `#2076`, A2 `#1916`) o ataque `Z == 1` (A1 `#2077`, A2 `#1917`).
- Dibujo: `Robo-wasp` y `Waspbullet` en capa 1; estela `Shooterbullet 2` en tinta aditiva (`ADD`).

**Parecido ya portado:** `port/engine/simulation/objects/badniks/buzzbomber.gd` + `badnik_projectile.gd`. Diferencias: aquí no patrulla de ida y vuelta sino que se activa por rango, avanza a `±2 px/tick`, frena a `±80 px`, dispara en diagonal hacia abajo a `speed = 20` con estela `Shooterbullet 2`, y huye a `±3 px/tick` hasta `±200 px`.

---

### 2. Gusano orbitante (`bodypiece`, `bodypiece0`–`5`, `bodypiecedie`, `focus`, `smokemask`)

**IDs y posiciones** (capa 1; `bodypiece` `h2816` es el ancla/marcador; el resto son plantillas únicas fuera del frame salvo `smokemask`):

| Acto | `bodypiece` dentro del frame (`id`, `(x, y)`) | Plantillas / auxiliares |
|---|---|---|
| Acto 1 | 3: `1665` `(1222, 926)`, `1680` `(3403, 1032)`, `1715` `(5968, 1810)` | `bodypiece0` (`h2622`) `(1345, -208)`, `bodypiece1` (`h2636`) `(1345, -188)`, `focus` (`h2630`) `(1367, -188)`, `bodypiecedie` (`h2655`) `(0, 0)` L0 y `(1281, -145)` L1, `smokemask` (`h2679`) `(0, 0)` L0 y `(1318, 741)` L1 |
| Acto 2 | 4: `1730` `(1049, 965)`, `1753` `(2327, 1176)`, `2150` `(11200, 457)`, `2243` `(8190, 1706)` | `bodypiece0` `(1345, -208)`, `bodypiece1` `(1345, -188)`, `focus` `(1367, -188)`, `bodypiecedie` `(0, 0)` L0 y `(1281, -145)` L1, `smokemask` (`h2998`) `(0, 0)` L0 y `(1322, 741)` L1 |

- Nota: `bodypiece 2`–`5` tienen eventos en A1 `#2092–#2095` / A2 `#1932–#1935` pero no aparecen como instancias sueltas en el listado inicial de `frame17/18.json` (solo se citan en eventos; revisar en extracción de `.mfa` si su `handle` está oculto o si comparten tipo — **SIN CONFIRMAR**).

**Eventos:** A1 `#2090–#2114`; A2 `#1930–#1954` (idénticos, salvo el orden interno de reproducir `Leaves rustling` en A1 `#2111` vs A2 `#1951`).

**Estados y contadores:**
- Al iniciar: destruye `bodypiecedie` y `smokemask` preexistentes (A1 `#2090`, A2 `#1930`).
- Bandera `1` en `bodypiece`: muerto.
- `focus.A`: ángulo de órbita (`0..359.9°`). Mientras `bodypiece` está vivo (bandera `1` off), `focus.M == 0` y `bodypiece.X < px + 300`, suma `A = (A + 2.5) mod 360` por tick (A1 `#2091`, A2 `#1931`).
- **Pausa en la parte baja de la órbita:** una vez cuando `focus.A == 90`, fija `focus.M = 30 + Random(60)` ticks (A1 `#2108`, A2 `#1948`). Mientras `M > 0`, `M -= 1` cada tick y se detiene la órbita (A1 `#2109`, A2 `#1949`).

**Movimiento orbital y piezas (A1 `#2092–#2095`, A2 `#1932–#1935`):**
- Vivo y jugador en `±300 X`, `±300 Y`: coloca `focus` en `(0, 0)` relativo a `bodypiece`, y cada segmento en un círculo de **radio 80 px** con desfase de **8°**:
  - `bodypiece0` (cabeza vulnerable): `(focus.X + cos(A) * 80, focus.Y + sin(A) * 80)`
  - `bodypiece1`: `A - 8`
  - `bodypiece 2`: `A - 16`
  - `bodypiece 3`: `A - 24`
  - `bodypiece 4`: `A - 32`
  - `bodypiece 5`: `A - 40`
- Muerto (bandera `1` on) dentro de `±300 X`, `±300 Y`: aparca `focus` y los 6 segmentos en `(-37, 1481)` (A1 `#2093`, A2 `#1933`). En el port, destruir/ocultar las piezas propias de cada instancia en vez de compartir una plantilla global.
- Orientación: todos miran a la derecha (`direction(1)`) cada tick (A1 `#2094`, A2 `#1934`).
- **Polvo y hojas al entrar/salir del suelo:** dentro de `±300 X`, `±300 Y`, al cambiar `bodypiece0` entre solapar terreno (`Qualifier:14`) o aire (`code=-23`, fuera de capa/fondo), crea `smokemask` en `(0, 16)` con `A = 20` y mueve polvo `Effects_Dust01` (`speed = 4 ≈ 0.5 px/tick`, **ESTIMADO**, `direction(448)`); al entrar en terreno suena `Leaves rustling` (A1 `#2110–#2112`, A2 `#1950–#1952`). Cada tick con `smokemask.A > 0`: `A -= 1`, crea `Effects_Dust01` (`speed = 4`, `direction(1984)`); en `A <= 0` se destruye (A1 `#2113–#2114`, A2 `#1953–#1954`).

**Daño, muerte, sonido y dibujo:**
- **Cuerpo dañino:** tocar `bodypiece1`, `bodypiece 2`, `bodypiece 3`, `bodypiece 4` o `bodypiece 5` daña al jugador (`R = 1`) si `R == 0`, **incluso si el jugador ataca** (A1 `#2103–#2107`, A2 `#1943–#1947`).
- **Cabeza (`bodypiece0`):** muere al ser tocada por hélices de Tails (`vy = 3`, A1 `#2096`, A2 `#1936`), `tailsbird` (rebote `min(-vy, -5)`, A1 `#2097`, A2 `#1937`), invencibilidad (A1 `#2098`, A2 `#1938`) o ataque `Z == 1` (A1 `#2099`, A2 `#1939`). **No** tiene evento de daño al jugador por tocar `bodypiece0` ni evento de sacudida (`M > 0`).
- **Restos (`bodypiecedie`):** al morir crea 5 `bodypiecedie`, sonido `Sound_Destroy`, `Effects_Explosion01`, `badnikkillpoints` y cadena `+1`. Cada `bodypiecedie` arranca con dirección al azar izq/der (`65537`), `speed = Random(8)` (`0..0.875 px/tick`, **ESTIMADO**), `vy = -Random(8)` px/tick (A1 `#2100`, A2 `#1940`), cae con `vy += 0.2` px/tick² (A1 `#2101`, A2 `#1941`) y se destruye en `Y > vista_inf + 20` (A1 `#2102`, A2 `#1942`).
- **Orden de dibujo (A1 `#2095`, A2 `#1935`):** trae al frente en este orden (`code=57`): `bodypiece 5`, `4`, `3`, `2`, `1`, `bodypiece`, `bodypiece0` (la cabeza queda delante de todo). `focus` siempre oculto (`code=26`).

**Defecto del original:** usa un único `focus` y un único juego de 6 segmentos compartidos entre todos los `bodypiece` del acto. En el port conviene instanciar un juego propio de piezas por cada `bodypiece`.

**Parecido ya portado:** ninguno directo (nuevo).

---

### 3. Cangrejo fuego/hielo (`Active object 4`, `crabfire`, `crabice`)

**IDs y posiciones** (capa 1; `Active object 4` `h1541`, `crabfire` `h1562`, `crabice` `h1539`):

| Acto | `Active object 4` dentro del frame (`id`, `(x, y)`) | Fuera / plantillas |
|---|---|---|
| Acto 1 | 5: `1637` `(1632, 647)`, `1746` `(5361, 115)`, `1749` `(6471, 484)`, `1851` `(7984, 812)`, `1930` `(10020, 752)` | 1 fuera: `1483` `(6557, -73)`; `crabfire`/`crabice`: `(0, 0)` L0 + 2 fuera |
| Acto 2 | 7: `1703` `(1570, 281)`, `2086` `(4324, 1895)`, `2098` `(4913, 1244)`, `2144` `(9201, 970)`, `2148` `(10003, 329)`, `2157` `(12378, 246)`, `2297` `(13671, 1505)` | 1 fuera: `1575` `(6557, -73)`; `crabfire`/`crabice`: `(0, 0)` L0 + 2 fuera |

**Eventos:** A1 `#2117–#2146`; A2 `#1957–#1986` (idénticos a Wood Works y Peak Panic, salvo una diferencia menor en `Shoot1`: A1 `#2136` reproduce `Shoot1` al disparar, mientras que A2 `#1976` omite la acción de sonido — **defecto de A2**, mantener `Shoot1` en ambos actos).

**Resumen de lógica (ya portada):**
- Destruye instancias con `X < 0` al inicio (A1 `#2118`, A2 `#1958`).
- Patrulla `B = 0..280`: `1..119` suma `X += 1` (anim 1), `121..139` quieto (anim 0), `141..259` resta `X -= 1` (anim 1), `261..279` quieto (anim 0), `> 280` vuelve a `0` (A1 `#2119–#2124`, A2 `#1959–#1964`).
- Detección: con `G == 0` y jugador en `±130 X`, `±130 Y`, `E += 1` (A1 `#2125`, A2 `#1965`). Si `E > 40`, inicia ataque `D = 1` (A1 `#2126`, A2 `#1966`).
- Ataque: `D > 30` animación `6`; en fotograma `11` fija `F = 10` (y `Shoot1` en A1 `#2136`), creando 10 pares de `crabice` en `(+17, -12)` y `crabfire` en `(-17, -12)` (A1 `#2137`, A2 `#1977`). En `D > 120` vuelve a patrullar con `G = 80` (A1 `#2130`, A2 `#1970`).
- Proyectiles: `speed = 4 + Random(8)` (`≈ 0.5–1.5 px/tick`, **ESTIMADO**), `vy = -(2 + Random(4))`, `vy += 0.25`, `y += vy / 2`, rebotan en suelo con `vy = -3`, desviables con escudo de fuego (`crabfire`) o eléctrico (`crabice`) con `vy = -8` y `speed += 5` (A1 `#2131–#2139`, A2 `#1971–#1979`).
- Daño y muerte: cuerpo daña sin ataque ni invencibilidad; muere con ataque `Z == 1` o invencibilidad (`Effects_Explosion01`, `Sound_Destroy`, `badnikkillpoints`, cadena `+1`, rebote `min(-vy, -5)`, A1 `#2144–#2146`, A2 `#1984–#1986`). No tiene evento de sacudida ni de hélices de Tails.

**Parecido ya portado:** **ya portado completo** en `port/engine/simulation/objects/badniks/fire_ice_crab.gd`.

---

### 4. Badnik palmera / coco (`Active 12`, `Active object 13`, `Active 13`)

Aquí `Active 12` (`h2881`) es la base/tronco invisible (o ancla que tiembla), `Active object 13` (`h2653`) es la copa/cuerpo destructible del badnik (gira y apunta), y `Active 13` (`h2900`) es el coco proyectil que cae.

**IDs y posiciones** (capa 1):

| Acto | `Active 12` (ancla) | `Active object 13` (copa) | `Active 13` (coco plantilla) |
|---|---|---|---|
| Acto 1 | 6 dentro: `1728` `(3489, 396)`, `1950` `(9752, 857)`, `1952` `(10632, 824)`, `1954` `(6926, 660)`, `1969` `(8019, 368)`, `2014` `(9761, 233)` | 6 dentro: `1729` `(3487, 398)`, `1951` `(9751, 863)`, `1953` `(10631, 830)`, `1955` `(6925, 666)`, `1970` `(8018, 374)`, `2015` `(9760, 239)` | `95` `(0, 0)` L0, `1681` `(-156, 714)` L1 |
| Acto 2 | 7 dentro: `1819` `(10532, 1025)`, `2151` `(5205, 782)`, `2153` `(7423, 111)`, `2155` `(12092, 122)`, `2238` `(8101, 173)`, `2263` `(9182, 1367)`, `2298` `(12952, 1777)` | 6 dentro: `1820` `(10531, 1031)`, `2152` `(5204, 788)`, `2154` `(7422, 117)`, `2156` `(12091, 128)`, `2264` `(9181, 1373)`, `2299` `(12951, 1783)` | `83` `(0, 0)` L0, `1745` `(-156, 714)` L1 |

- **Defecto en Acto 2:** la instancia `id=2238 (8101, 173)` de `Active 12` **no tiene** un `Active object 13` emparejado en `frame18.json`. En el original, sin `Active object 13` solapándola, `Active 12` nunca dispara cocos ni se activa (`#1998–#2003`, `#2012`). En el port, ignorar `Active 12` sin copa o verificar en el mapa si falta el badnik.

**Eventos:** A1 `#2149–#2173`; A2 `#1989–#2013` (100 % idénticos).

**Estados, movimiento y ataque:**
- Inicio (A1 `#2156`, A2 `#1996`): `Active 12.A = x0`, `Active 12.F = Random(40) + 20`, destruye `Active 13` preexistentes.
- Cada tick (A1 `#2157`, A2 `#1997`):
  - `Active object 13` mira hacia el jugador (`code=14` «Look at (0,0)») y va al frente (`code=57`).
  - `Active 12.X = A + D` (temblor horizontal al agitarse).
  - `Active object 13.E = (E + F) mod 360` y ángulo `code=88 = E` (nota: `A, B, F` de `Active object 13` quedan en 0 en estos eventos).
  - `Active object 13` se pega a `(0, 0)` de `Active 12` si la solapa (A1 `#2159`, A2 `#1999`).
- **Ciclo de sacudida y caída de cocos** (mientras `Active object 13` siga solapando `Active 12` y el jugador esté en `±170 X`, `±130 Y`):
  - `Active 12.B += 1` cada tick (A1 `#2158`, A2 `#1998`).
  - Cuando `B > 100`: `C += 1` y `E += 1` por tick (A1 `#2160`, A2 `#2000`).
  - Cuando `C > 4`: `C = 0`, `D = Random(6) - 3` (sacude la palmera `±3 px` en X; A1 `#2161`, A2 `#2001`).
  - Cuando `B > 200`: reinicia `B = 0`, `C = 0`, `D = 0` (A1 `#2162`, A2 `#2002`).
  - Cuando `E > F`: `F = Random(40) + 20`, `E = 0`, suena `Leaves rustling` y crea un coco `Active 13` en `(2, -11)` (A1 `#2163`, A2 `#2003`).
- **Física del coco (`Active 13`):**
  - Al crearse (bandera `0` off): bandera `0` on, `A = x0`, `C = y0`, `F = Random(8)` (A1 `#2164`, A2 `#2004`).
  - Si `B == 0`: fija `B = (Random(3) - 1) * 19` (puede quedar en `0`, `-19` o `+19`; mientras sea `0` no cae hasta que el azar dé distinto de 0; A1 `#2165`, A2 `#2005`).
  - Si `B != 0`: `D += 0.2` px/tick² (gravedad), `y = C`, `C += D` (A1 `#2166`, A2 `#2006`). (Nota: `B` no se suma a X en ningún evento; solo actúa como retardo/disparador).
  - Al tocar terreno (`code=-13`) la primera vez (bandera `1` off): bandera `1` on, rebote `D = -5` px/tick, `F += Random(6)` (A1 `#2169`, A2 `#2009`). Suena `Coconut` una sola vez (`S == 0` → `S = 1`, A1 `#2170`, A2 `#2010`).
  - Se destruye si `Y > vista_inf + 20` (A1 `#2171`, A2 `#2011`).
  - Orden de capas del coco: si no toca `Active 12`, al frente (`code=57`); si la toca, coco al fondo (`code=58`), `Active 12` y `Active object 13` al frente (A1 `#2167–#2168`, A2 `#2007–#2008`).
- Cuando `Active object 13` muere (deja de solapar `Active 12`), reinicia `Active 12.B = 0` (A1 `#2172`, A2 `#2012`).
- **Sonido suelto:** a los `2 s` de empezar el frame (`Timer == 2000`), detiene `Coconut` (A1 `#2173`, A2 `#2013`).

**Daño y muerte:**
- `Active 13` (coco) daña con `R == 0` aunque el jugador ataque (A1 `#2149`, A2 `#1989`).
- `Active object 13` (copa) daña con `Z == 0`, `R == 0` (A1 `#2150`, A2 `#1990`).
- `Active object 13` muere por: hélices de Tails (`vy = 3`, A1 `#2151`, A2 `#1991`), `tailsbird` (A1 `#2152`, A2 `#1992`), sacudida (A1 `#2153`, A2 `#1993`), ataque `Z == 1` (A1 `#2154`, A2 `#1994`) o invencibilidad (A1 `#2155`, A2 `#1995`).

**Parecido ya portado:** ninguno (nuevo).

---

### 5. Badniks heredados fuera del frame (`FishSpawn`, `crocodile`, `Fly bot`)

No hay **ninguna instancia dentro del frame** en ninguno de los dos actos; son contenido muerto heredado de otras zonas y **no se portan en Palm Paradiso**:

| Objeto | Acto 1 | Acto 2 | Eventos |
|---|---|---|---|
| `FishSpawn` (`h2571`), `Fishspawn kill` (`h2564`), `Active object 28` (`h2556`), `flyfire` (`h2574`) | 2 `FishSpawn` fuera (`(10443, 2249)`, `(10534, 2214)`); resto plantillas | 2 `FishSpawn` fuera (mismas pos.); resto plantillas | A1 `#1858–#1871`; A2 `#1698–#1711` |
| `crocodile` (`h2644`) | 1 fuera `(9590, -81)` | 1 fuera `(9590, -81)` | A1 `#1894–#1916`; A2 `#1734–#1756` |
| `Fly bot` (`h1362`), `Active object 27` (`h1368`) | 1 `Fly bot` fuera `(1259, -277)`; resto plantillas | 1 `Fly bot` fuera `(1223, -71)`; resto plantillas | A1 `#2026–#2040`; A2 `#1866–#1880` |

---

## Jefes

### 6. Sub-jefe Serpiente y persecución (solo Acto 1, `Snakehead!`, 5 golpes)

El encuentro tiene dos partes en el Acto 1 (no existe en el Acto 2):
- **Parte A — Arena** (`A1 #214–#295`): batalla contra `Snakehead!` (`AltVal C = 5` golpes) sobre una elipse lateral y dos embestidas.
- **Parte B — Persecución** (`A1 #296–#415`): 3 serpientes gigantes (`snakechase`, `snakechase 4`, `snakechase 6`) que emergen al correr a la derecha.

#### IDs y posiciones (Acto 1)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `fangstart` | `h921` | `1894` `(11781, 516)` L1 | disparador izquierdo de arena |
| `fangboss` | `h1062` | `1895` `(11980, 522)` L1 | punto de parada del jugador |
| `snakemask1` | `h2727` | `1897` `(12249, 759)` L1 | ancla vertical central (toma `X(Player)` al iniciar) |
| `snakemaskrotateleft` | `h2735` | `1898` `(12233, 743)` L1 | centro elipse izquierda (`snakemask1 + (-400, 0)`) |
| `snakemaskrotateright` | `h2875` | `1899` `(12233, 770)` L1 | centro elipse derecha (`snakemask1 + (+390, 0)`) |
| `Active object 15` | `h2363` | `1896` `(12082, 619)` L1 | pieza/señuelo que entra al inicio y se destruye en `B` 120..155 |
| `Snakehead!` | `h2632` | `1885` `(12344, -112)` L1 | cabeza (5 golpes, `C = 5`) |
| `Active 77, 78, 83, 84` | `h2744, 2656, 2595, 2792` | `1279, 1264, 1277, 1278` `(12401..12428, -54..-126)` | 4 segmentos del cuerpo |
| `snakechase` / `snakechase 2` | `h2776` / `h2624` | `1886` `(12878, 827)` / `1889` `(12927, 972)` L1 | serpiente persecución 1 y su pivote |
| `snakechase 4` / `snakechase 3` | `h2874` / `h2713` | `1887` `(14489, 957)` / `1890` `(14495, 1093)` L1 | serpiente persecución 2 y su pivote |
| `snakechase 6` / `snakechase 5` | `h2586` / `h2865` | `1888` `(15476, 1160)` / `1891` `(15481, 1379)` L1 + `2401` `(15482, 1379)` L3 | serpiente persecución 3 y su pivote (**duplicado en L3**) |
| `chasetail1`–`12` | varios | plantillas `1265..1276` `(12795..13184, -51..-206)` | 4 colas por cada serpiente persecutora |
| `stopsnakes!` | `h2780` | `2262` `(12664, -32)` L1 | bandera global de parada (`A = 1` al golpear una) |
| `wormexplode1`–`3` | `h2785, 2793, 2570` | plantillas `114..115`, `2537..2539` | explosiones propias de persecución |
| `bossmash1..5` (`q[52]`) | varios | plantillas `116..122`, `2263..2269` | restos giratorios (`vy += 0.2`, giro `+3°/tick`, `A1 #309–#324`) |

#### Parte A: Entrada, cámara y música (A1 `#215–#236`)
- Al tocar `fangstart` (`#215`): bandera `0` on, quita control, `M = 0`, guarda volumen del canal 32 en `fangstart.G`.
- Avanza a la derecha (`vx += 0.08` si `< 2`, `vx -= 0.2` si `> 3`, `#218–#219`) mientras `fangstart.B` sube `+1/tick` hasta `50` (`#217`).
- Al tocar `fangboss` (`#216`): bandera `1` on, frena `vx -= 0.2/tick` (`#220`), y al bajar a `vx <= 0.2` (`#221`): bandera `2` on, devuelve control, `vx = 0`, coloca `snakemask1.X = X(Player)`, activa `snakemask1` bandera `0` (inicia la pelea), `snakemaskrotateleft` en `(-400, 0)` y `snakemaskrotateright` en `(390, 0)` relativos a `snakemask1`.
- **Música (`#233–#236`):** con `fangstart` bandera `0` on y `Snakehead!.C > 0`, baja el canal 32 (`Palm Paradiso Act 1`) `-1/tick` hasta `0` (`#233`). Al llegar a `0`: detiene canal 32, reproduce `Fang Boss 2` en canal 16 a volumen `95` (`#234`). Al derrotarla (`C == 0`), baja canal 16 `-1/tick` hasta `0` (`#235`) y luego restaura canal 32 al volumen `fangstart.G` (`#236`).

#### Parte A: Máquina de estados de la arena (A1 `#238–#261`, `#287–#292`)
- Inicio (`#240`): `Active object 15.B = y0`, `Snakehead!.C = 5` (golpes).
- `Active object 15` (mientras viva la serpiente y `snakemask1` bandera `0` on, `#241–#242`): acelera `A += 0.1` hasta `3` px/tick a la derecha, oscila `y = B + cos(C) * 3` (`C += 2°/tick`). Se destruye cuando `Snakehead!.B` está en `120..155` (`#243`).
- `Snakehead!.B` sube `+1/tick` cada tick de combate (`#242`), recorriendo un ciclo de **820 ticks** (`#260` reinicia `B = 0` y apaga bandera `1`):
  - **`0..245` — Elipse izquierda (`#238`, `#243–#248`):**
    - `A` sube `+1/tick` (tope `35`) en `120 < B < 155` (`#243`).
    - `Snakehead!` y los 4 segmentos `Active 77/78/83/84` (con desfases `-6, -12, -18, -24`) recorren `x = left.X + cos(A - d) * 525`, `y = snakemask1.Y - sin(A - d) * 250`, mirando a la izquierda (`65536`) y enviados al fondo (`code=58`).
    - `B > 100` (una vez, `#244`): sonido `Rumbling`, sacudida `M = 55`.
  - **`245..340` — Retracción izquierda (`#245–#246`):** `A -= 1/tick` (hasta `0`), sonido `Rumbling` y sacudida `M = 35`.
  - **`340..445` — Embestida vertical hacia arriba (`#249–#251`):** en `B > 340` (una vez) activa bandera `1`, `Rumbling`, sacudida `M = 120`, salta a `(-130 + Random(120), 0)` mirando a la derecha. En `360 < B < 445`: `Snakehead!.Y -= 5` px/tick; los 4 segmentos le siguen verticalmente en `(-5, 32/64/96/128)` (`code=58`).
  - **`490..600` — Embestida vertical hacia abajo (`#252–#254`):** en `B > 490` (una vez) `Rumbling`, sacudida `M = 120`, salta a `(120 - Random(120), -300)` mirando a la izquierda. En `510 < B < 600`: `Snakehead!.Y += 5` px/tick; los 4 segmentos le siguen en `(5, -32/-64/-96/-128)`.
  - **`660..820` — Elipse derecha (`#255–#261`):**
    - `A` sube `+1/tick` (tope `35`) en `660 < B < 695` (`#256`).
    - Recorre la elipse simétrica: `x = right.X - cos(A - d) * 525`, `y = snakemask1.Y - sin(A - d) * 250`, mirando a la derecha (`1`), `code=58`, sacudida `M = 55` (`#257`).
    - En `B > 785`: `A -= 1/tick`, `Rumbling`, sacudida `M = 35` (`#259`, `#261`).
    - En `B > 820` (`#260`): `B = 0`, bandera `1` off, repite ciclo.
- Polvo de arena (`#287–#292`): emite `Effects_Dust01` (`speed = 9 ≈ 1.125 px/tick`, **ESTIMADO**, `direction(32764)`) en los tramos `B ∈ (90..155)`, `(245..650)` con `A > 0`, `(355..405)`, `(530..580)`, `(650..695)` y `(> 775)`.

#### Parte A: Daño, parpadeo y derrota (A1 `#265–#285`)
- **Qué daña al jugador** (si `C > 0` y `D == 0`):
  - Cualquiera de los 4 segmentos `Active 77/78/83/84` incluso atacando (`#265–#268`).
  - `Snakehead!` si `Z == 0` (`#269`).
- **Qué daña a `Snakehead!`** (`C > 0`, `D == 0`, atacando `Z == 1`; cada golpe: `C -= 1`, `D = 40` ticks, sonido `2c`):
  - `SensorTopBig` → `vy = 4` (`#270`); `SensorBottomBig` → `vy = -6` (`#271`); `SensorLeftBig` → `vx = 3, vy = -2` (`#272`); `SensorRightBig` → `vx = -3, vy = -2` (`#273`).
- **Parpadeo:** `D > 0` → `D -= 1`, anim `1` en cabeza y 4 segmentos (`#274`); `D == 0` → anim `0` en los 5 (`#275`).
- **Derrota (`C == 0`, `#280–#285`):** `E += 1` cada tick. Mientras `0 < E < 80`, si estaba en una embestida (`250 < B < 445` o `445 < B < 590`), la cabeza y sus 4 segmentos retroceden `±5 px/tick` en Y (`#278–#279`); si estaba en elipse, `A -= 1` (`#276–#277`). Explosiones: `Boss Explosion` en `Snakehead!` (`#281`) y `crabexplode1` en `Active 78` (`#282`). En `E == 110` (`#285`): destruye cabeza, 4 segmentos y `Boss Destroy`, apaga `fangstart` bandera `2`, enciende `3` y `4` (retorno suave de cámara y control en `#222–#232`).

#### Parte B: Persecución (3 serpientes, A1 `#296–#415`)
- **Activación de cada pivote** (todos con `B = 225` inicial y ocultos al cargar; `#297`, `#355`, `#366`):
  - **Serpiente 1 (`snakechase` + `chasetail1`–`4`, pivote `snakechase 2`):** `py < 1475` y `px > pivote.X - (300 + vx * 10)` (`#299`). Radio elipse **170 × 130**.
  - **Serpiente 2 (`snakechase 4` + `chasetail 5`–`8`, pivote `snakechase 3`):** `stopsnakes!.A == 0`, `py < 1475` y `px > pivote.X - (300 + vx * 15)` (`#357`). Radio **170 × 130**.
  - **Serpiente 3 (`snakechase 6` + `chasetail 9`–`12`, pivote `snakechase 5`):** `stopsnakes!.A == 0`, `py < 1475` y `px > pivote.X - (300 + vx * 20)` (`#368`). Radio **170 × 250**.
- **Defecto en Acto 1:** `snakechase 5` tiene una instancia duplicada en la capa 3 (`id=2401` `(15482, 1379)`); dejar solo la instancia de capa 1 (`id=1891`).
- **Movimiento:** una vez activado el pivote (bandera `0` on), `C += 1` cada tick, suena `Rumbling` con sacudida `M = 60` (`#300`/`#358`/`#369`, y otra vez en `C > 90`, `#303`/`#361`/`#372`). Tras `C > 15` y mientras `B > -90` (y la cabeza no tenga bandera `9`), `B -= 2°/tick` (`#302`/`#360`/`#371`). La cabeza y sus 4 colas (`+8, +16, +24, +32°`) se colocan con `x = pivote.X + cos(B + d) * 170`, `y = pivote.Y - sin(B + d) * ry` (`ry = 130` en 1 y 2; `250` en 3; `#298`/`#356`/`#367`), enviadas al fondo (`code=58`). Emite polvo en `C ∈ (25..60)` y `(98..135)` (`#305–#306`, `#363–#364`, `#374–#375`).
- **Daño al jugador (`#378–#392`):** mientras `stopsnakes!.A == 0`, tocar cualquier cola `chasetail` daña incluso atacando; tocar la cabeza (`snakechase`, `4` o `6`) daña si `Z == 0`.
- **Un golpe vence a la serpiente y detiene a las demás (`#394–#411`):** golpear cualquiera de las 3 cabezas con `Z == 1` (`SensorTopBig` → `vy = 4`; `SensorBottomBig` → `vy = -6`; `SensorLeftBig` → `vx = max(4, -vx), vy = -2`; `SensorRightBig` → `vx = min(-4, -vx), vy = -2`) suena `2c`, fija `D = 40` (parpadeo anim `1` en cabeza y 4 colas), activa bandera `9` en esa cabeza y fija `stopsnakes!.A = 1`.
- **Derrota de cada serpiente perseguutora (`#326–#352`):** con bandera `9` on, `J += 1` cada tick. En `0 < J < 80`: cada `110 ms` (`≈ 7 ticks`) sonido `2c` y crea `wormexplode 2` (sobre la 3.ª cola) y `wormexplode1` (sobre la cabeza); cada `200 ms` (`12 ticks`) `Effects_Explosion01`. En `J > 80`: `39lo` y `Boss Destroy`. En `J > 120`: destruye `Boss Destroy`, cabeza y 4 colas, y suelta 10 restos `bossmash` (`2 × bossmash 3`, `4 × bossmash1`, `4 × bossmash 2`; `Qualifier:52`, `#309–#324`).

**Parecido ya portado:** la entrada, la cámara y la música de la arena comparten estructura con `port/levels/final_fall/act_1/boss/fang_boss.gd` (y `peak_panic/act_1/boss/fang_arena.gd`); tanto el movimiento elíptico/embestida como la persecución son nuevos.

---

### 7. Jefe final del Acto 1: Eggman con garra y bloques (`Active 64`, 6 golpes)

#### IDs y posiciones (Acto 1, capa 1)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `Activate boss camera` | `h1096` | `1403` `(16563, 1640)` | inicio del encuadre de jefe |
| `Activate boss camera min` | `h1099` | `1404` `(16832, 1639)` | centro/mínimo X de la arena |
| `Active 64` | `h2846` | `1437` `(16836, 1374)` | cuerpo principal de Eggman (6 golpes, `O = 6`) |
| `Active 87` | `h2681` | `1258` `(16835, 1402)` | garra extensible que agarra y rompe bloques |
| `chain1`–`chain 5` | `h2700..2740` | `1251..1255` `(17242, 1240..1272)` | 5 eslabones de la cadena de la garra |
| `Active 88` | `h2689` | 11 piezas: `1256..1257`, `2045..2053` `(16688..17008, 1386..1462)` | sensores/topes de alineación sobre los bloques |
| `bossblock1` / `2` / `3` (`q[68]`) | `h2762, 2692, 2883` | 10 bloques en `y = 1656`, `x = 16672..16992` (paso 32 px) | bloques del suelo rompibles por la garra |
| `bossfire`, `bossfire 2`, `bossfire 3` | `h2563, 2287, 2291` | plantillas `1585..1587` `(-226, 1560..1584)` + `92..93` L0 | llamas disparadas/propagadas en el suelo |
| `FireL`, `FireR` | `h2730, 2877` | `1602` `(17410, 2072)`, `1603` `(17357, 2023)` | emisores de fuego lateral al ser golpeados por `bossfire` |
| `Active 89` | `h2604` | `2054` `(16672, 1864)` | marcador que aparece al vencer y fija `Force score tally` |
| `Force score tally` | `h2823` | `1423` `(17057, 2095)` | fuerza conteo de puntos si se toca en la zona de `Active 41` |
| `Active object 12` | `h2587` | `76` `(0, 0)` L0, `1475` `(18331, 227)` L1 | nave de huida |
| `Fire Ball`, `Active 65` | `h890, 895` | `1440` `(18274, 240)`, `1441` `(18148, 250)` | **muertos** (`#2413` destruye `Fire Ball` y nada crea otra) |
| `Active 41`, `42` | — | creados en `#2481`, `#2514` | letrero de fin de acto y chispas (A1 sí lo usa) |
| `Active 43`–`47`, `Active object 18` | varios | `(17189..17243, 1523..1655)` | cápsula colocada en A1 (pero `#2523` exige `H == 2`) |

#### Cámara, música e inmunidad inicial (A1 `#2404–#2415`, `#2418–#2422`, `#2457–#2461`)
- Cuando `Master_Camera.A > X('Activate boss camera')` (`16563`): `Activate boss camera.A = 1` (`#2404`).
- Cuando `Master_Camera.A > X('Activate boss camera min')` (`16832`): `Activate boss camera min.A = 1`, `Activate boss camera.A = 0` (`#2406`), bloqueando retroceso (`#2405`).
- `Activate boss camera.B` sube `+1/tick` hasta `100` (`#2408–#2409`), fijando `EvenMoreValues!.F = 1` (`#2410`).
- **Música (`#2411–#2412`):** baja canal 32 `-1/tick` hasta `0`; cuando llega a `0`, jugador en suelo (`L == 1`), vivo (`M != 9`) y no hay `Active 41`: detiene canal 32, pone volumen `70`, reproduce `boss` en bucle y activa el grupo 237 (combate).
- **Rato visible sin poder dañarlo:**
  - Al activar el grupo 237 (`#2415`), muestra `Active 64` y `Active 87`. Baja `140 px` (`A += 1/tick`, `#2418`, de `y = 1374` a `1514`) y espera `H > 60` ticks (`#2421–#2422`), total **201 ticks** antes de activar bandera `0`.
  - Los golpes laterales y por la cabeza (`#2457–#2459`) exigen `Q > 120`, y `Q` solo empieza a subir cuando bandera `0` está on (`#2429`). Total: **~321 ticks** de inmunidad lateral/cabeza desde que aparece.
  - Por el contrario, los golpes de Super (`#2460`) y cayendo por arriba con `SensorBottomBig` (`#2461`) **no** exigen `Q > 120`, así que sí pueden dañarlo en cuanto entra.

#### Máquina de estados y contadores (A1 `#2413–#2443`, `#2478`)
- **Carga (`#2413`):** `Active 64` oculto, `O = 6`, `F = 4`, `G = 38`, destruye `Fire Ball`, `Boss Destroy`, `Boss Explosion`, `Active object 12`, `bossfire`; `Active 89` oculto con bandera `0` on.
- **Movimiento de Eggman (bandera `2` off, `#2419–#2420`, `#2428`):**
  - `x = B + sin(I) * 120`; `y = A + sin(C) * 3 - cos(K) * 20` (`K` siempre `0` → `-20 px`).
  - Con banderas `1` y `5` off: `C = (C + 2) mod 360`.
  - Con bandera `0` on y bandera `5` off: `I = (I + 0.75) mod 360` (vaivén horizontal).
  - Con bandera `0` on: `Q += 1` y `W += 1` cada tick (`#2429`).
- **Acoplamiento de garra y cadena (`#2478`):** cada tick, `Active 87` en `(Eggman.X, Eggman.Y + 28 + Active 87.B)`, `chain1..4` en `0.8, 0.6, 0.4, 0.2 × Active 87.B` y `chain 5` en `1.0 × Active 87.B`.
- **Ciclo de la garra (`#2430–#2443`):**
  - Si un `Active 88` deja de solapar un bloque `Qualifier:68`, ese `Active 88` se destruye (`#2430`).
  - **Disparo:** cuando `W > 120`, el jugador está en `±30 X` de Eggman y la garra `Active 87` toca un `Active 88` (`#2431`): activa bandera `5` de Eggman (frena vaivén y suena `Sound_Release`, `#2435`), y `Active 87.A += 1/tick` (`#2432`).
  - **Descenso:** con `Active 87.A > 30`, `C == 0` y bandera `0` off (`#2438`): baja `Active 87.B += 5` px/tick.
  - **Si toca el suelo sin bloque (`code=-10`, `#2434`):** suena `Arrow Land`, reinicia `W = 0`, `A = B = C = 0`, apaga bandera `0` de `Active 87` y `5` de Eggman.
  - **Si agarra un bloque `Qualifier:68` (`#2439`):** activa bandera `0` en la garra y bandera `1` en el bloque, sacudida `M = 60`, suena `45`. Con bandera `0` on, `Active 87.C += 1/tick` (`#2433`):
    - `60 < C < 120` (`#2436–#2437`): sube la garra (`B -= 1/tick`) y el bloque (`Y -= 1/tick`).
    - `C > 140` (una vez, `#2440`): sacudida `M = 30`.
    - `C > 170` (una vez, `#2441`): suena `39short`, crea 2 `smashgrey` (`(8,8)`, `(24,24)`) y 2 `smashblue` (`(24,8)`, `(8,24)`), y destruye el bloque.
    - `C > 200` (`#2442–#2443`): retrae `B -= 2/tick` hasta `B <= 0`, y luego reinicia `C = 0`, `A = 0`, `B = 0`, `W = 0`, bandera `0` de garra off y bandera `5` de Eggman off.
- **Llamas laterales (`#2444–#2456`):**
  - `bossfire` / `bossfire 2` / `bossfire 3` frenan `-1` de `speed` cada `40 ms` (`≈ 2 ticks`, **ESTIMADO**) y se destruyen al llegar al fotograma `>= 7`.
  - Si `bossfire` toca `FireL` o `FireR`, fija su `A = 120` (`#2453–#2454`), emitiendo `bossfire 2`/`3` cada tick mientras `A > 0` (`#2455–#2456`).
  - Nota: en A1 nada crea `bossfire` por sí mismo; las llamas de suelo parecen resto compartido con A2 o activables solo si existiera `bossfire` (**SIN CONFIRMAR** si algún evento fuera de este rango en `ev17.txt` lo crea).

#### Daño, parpadeo, derrota y fin de acto (A1 `#2423–#2427`, `#2457–#2476`, `#2481–#2485`, `#2517–#2523`)
- **Qué daña al jugador** (si `R == 0`):
  - `Active 87` (garra) si `W < 120` (`#2423`) o si `A > 30` y bandera `0` off (`#2424`).
  - `bossfire`, `bossfire 2`, `bossfire 3` si el jugador **no** lleva escudo de fuego (`Player_Others.B != 2`, `#2425–#2427`).
- **Qué daña a Eggman** (`O > 0`, `N == 0`; cada golpe: `O -= 1`, `N = 40` ticks, sonido `2c`):
  - Lateral/cabeza (`M == 1`, no Super, `Q > 120`): `SensorLeftBig` → `vx = 4, vy = -3` (`#2457`); `SensorRightBig` → `vx = -4, vy = -3` (`#2458`); `SensorTopBig` → `vy = 4` (`#2459`).
  - Super (`#2460`): `vy = -5`.
  - Cayendo (`vy > 0`, `M == 1`, `SensorBottomBig`, `#2461`): `vy = -5`.
- **Parpadeo:** `N > 0` → `N -= 1`, anim `1` (`#2465`); `N == 0` → anim `0` (`#2466`).
- **Derrota (`O == 0`, `#2467–#2476`, `#2517`):**
  - Activa bandera `2`, fija `M = 2000`, muestra `Active 89` y apaga su bandera `0` (`#2467`, duplicado exacto en `#2517`).
  - `P += 1/tick` (`#2468`). Mientras `0 < P < 80`: cada `110 ms` (`≈ 7 ticks`) sonido `2c` y `Boss Explosion` (`±32 X`, `15 ± 24 Y`); cada `200 ms` (`12 ticks`) `Effects_Explosion01` (`#2469–#2471`, `#2475`).
  - `P == 80` (`#2472`): `39lo`, detiene canal 32 (`boss`), crea `Boss Destroy`.
  - `P == 120` (`#2473`): oculta `Active 64`, destruye `Boss Destroy`, `Qualifier:82`, `chain1..5` y `Active 87`; crea nave de huida `Active object 12` (`y -= 1/tick`, `vx += 0.05` hasta `3` px/tick, `#2416–#2417`).
  - `P == 160` (`#2474`): fija `EvenMoreValues!.I = 1`. Con `H == 1` (`#2481`), crea el letrero `Active 41` (que además detiene `Fang Boss 2`, resto innecesario). Con `Active 41` en zona `[16671..17056, 1360..1963]`, tocar `Force score tally` (colocado en `Active 89` en `#2519`) fuerza el conteo de puntos (`EvenMoreValues!.D = 1`, `#2518`).

**Parecido ya portado:** comparte armazón de cámara, música, rebotes y secuencia `P = 0..160` con `port/levels/final_fall/act_1/boss/eggman_boss.gd` y `port/levels/peak_panic/act_1/boss/eggman_cyclone.gd` (`BossActor`). La garra extensible con bloques rompibles es nueva.

---

### 8. Jefe final del Acto 2: Eggman con lanzallamas y palmeras (`Active 64`, 8 golpes)

#### IDs y posiciones (Acto 2, capa 1)

| Objeto | `handle` | `id` y `(x, y)` | Papel |
|---|---|---|---|
| `Activate boss camera` | `h1096` | `1497` `(14783, 848)` | inicio del encuadre de jefe |
| `Activate boss camera min` | `h1099` | `1498` `(15052, 847)` | centro/mínimo X de la arena |
| `Active 64` | `h2989` | `1529` `(15050, 548)` | Eggman (8 golpes, `O = 8`) |
| `Active 90` | `h3023` | `1834` `(15049, 556)` | escudo/defensa lateral pegada a `Eggman + (0, 9)` (`#2492`) |
| `palmbossvalues` | `h3003` | `1829` `(15487, 403)` | objeto de estado del ciclo (`A..I`) |
| `Active 86` | `h3010` | `1832` `(15053, 908)` | plataforma/base bajo Eggman en la fase final del ciclo |
| `Active 88` | `h2971` | `91` `(0, 0)` L0 | proyectil lateral que lanza Eggman en `H ∈ (130..300)` |
| `Active 89` | `h2604` | `1825` `(14851, 1225)` | oculto al cargar (`#2254`) |
| `burntree1`, `burntree2` | `h3018, 3022` | `1370` `(14966, 863)`, `1369` `(15159, 863)` | las 2 palmeras que pueden incendiarse |
| `treefire1`, `treefire2` | `h3025, 3027` | plantillas `89..90` L0, `1664..1665` `(-226, 1596..1608)` | fuego de las palmeras |
| `fireball`, `fireball 2` | `h2981, 3021` | `1833` `(15047, 644)` L1 + plantillas `93..94`, `1667` | bola de fuego teledirigida y sus chispas |
| `firespin` | `h3014` | plantillas `92` L0, `1666` `(-226, 1620)` | llamas giratorias en la base `Active 86` |
| `bossfire`, `bossfire 2`, `bossfire 3` | `h2563, 2287, 2291` | plantillas `80..81, 88` L0, `1661..1663` | chorros de lanzallamas |
| `Active object 12` | `h862` | `64` `(0, 0)` L0, `1567` `(16339, 279)` | nave de huida |
| `Active 43`–`47`, `Active object 18` | varios | `(15376..15430, 731..863)` | **cápsula de fin de acto (ver §9)** |

#### Cámara, música e inmunidad inicial (A2 `#2245–#2263`, `#2406–#2410`)
- Cámara y música idénticas a A1 (`#2245–#2253`), con `x` en `14783` / `15052`.
- **Rato visible sin poder dañarlo:**
  - Al activar el grupo 229 (`#2256`), muestra `Active 64` (baja `140 px` en `#2259`, espera `H > 60` ticks en `#2262–#2263`, total **201 ticks** antes de bandera `0`).
  - A diferencia de A1, en A2 `#2260` incrementa `Q += 1` **desde el primer tick** que bandera `2` está off (no espera bandera `0`). Por tanto, `Q > 120` ya se cumple antes de que Eggman termine de bajar (`120 < 201`), así que en la práctica es vulnerable en cuanto entra (salvo los lados si el jugador choca contra `Active 90`, `#2403–#2407`).

#### Máquina de estados (`palmbossvalues`, A2 `#2254–#2397`)
- **Carga (`#2254`):** `Active 64` oculto, `O = 8` golpes, `F = 4`, `G = 38`, destruye `Fire Ball`, `Boss Destroy`, `Boss Explosion`, `Active object 12`, `bossfire`, `fireball`; `Active 89` oculto.
- **Fase 1 — Vaivén y triple lanzallamas (`Active 64.I < 360`, `#2272–#2276`):**
  - `I += 0.75/tick` (`480 ticks`), `H += 1/tick` (reinicia en `> 240`, `#2276`).
  - Cada `50 ms` (`3 ticks`, **ESTIMADO**):
    - `H < 40` (`#2273`): `18flame`, `bossfire` en `(23, 50)` (`direction(2080374784)`, `speed = 15 + Random(14)`, `#2383`).
    - `80 < H < 120` (`#2274`): `18flame`, `bossfire 2` en `(-26, 48)` (`direction(8126464)`, `speed = 15 + Random(14)`, `#2386`).
    - `160 < H < 200` (`#2275`): `18flame`, `bossfire 3` en `(3, 52)` (`direction(130023424)`, `speed = 15 + Random(14)`, `#2380`).
- **Transición a Fase 2 (`I >= 360`, `#2277–#2284`):**
  - Cuando `I >= 360` y `Eggman.Y < vista_sup - 200` (`#2279`): activa bandera `5` y sortea `palmbossvalues.C = Random(2)`.
  - **Defecto del primer ciclo (A2 `#2279` vs `#2337`):** `#2279` usa `Random(2)` (0 o 1), dejando inalcanzable la rama `C == 2` (`#2289–#2290`) en el primer ciclo. En los siguientes ciclos, `#2337` sí usa `Random(3)`.
  - Con bandera `5` on, `palmbossvalues.E += 1/tick` (`#2280`). En `E > 45` (una vez, `#2281`): salta a `Y = vista_sup_min + 150`, `D = -8`, y con gravedad `D += 0.2` hasta `2` (`#2282–#2284`) baja y activa bandera `6`.
  - Posición X según `C` (`#2285`, `#2287`, `#2289`): `C == 0` → `min.X - 100`; `C == 1` → `min.X`; `C == 2` → `min.X + 100` (con sacudida `M = 60` y polvo `Effects_Dust01`).
  - **`160 < E < 240` (`#2291–#2292`):** cada `50 ms` (`3 ticks`), dispara hacia el jugador `bossfire 2` en `(-24, -20)` si `px < Eggman.X` o `bossfire` en `(24, -20)` si `px > Eggman.X`.
- **Fase 2 — Terremoto y giro en `E > 260` (`#2293–#2322`):**
  - Según `C` (`0` = `#2293–#2302`, `1` = `#2303–#2312`, `2` = `#2313–#2322`): acelera `F += 0.2` hasta `1.5`, sacudida `M = 190`, `G += F` hasta `358°`, y desplaza Eggman en arco con `±100 * cos/sin(G)`.
  - Al llegar a `G >= 358`: `palmbossvalues.H += 1/tick`. En `40 < H < 90`: `M = 60` y baja `A += 2/tick`.
- **Fase 3 — Proyectiles `Active 88`, base `Active 86`, `firespin` y `fireball` (`#2323–#2347`):**
  - `H > 130`: sortea `I = Random(2)` (`#2323`). En `130 < H < 300`, cada `100 ms` (`≈ 6 ticks`, **ESTIMADO**) crea `Active 88` en `(-130, 60)` (`#2324`), que sale en arco (`vy = -4`, `vy += 0.2` hasta `6`, sonido `Gotcha!`, `#2349–#2354`).
  - `H > 260` (`#2326`): sacudida `M = 60`, sortea `Active 86.D = Random(3)`, sube Eggman a `vista_sup - 100`.
  - `H > 300` (`#2338–#2345`): muestra `Active 86` en `min.X - 100` (`D == 0`), `min.X` (`D == 1`) o `min.X + 100` (`D == 2`) con `C = -4` (`C += 0.2` hasta `0`), y Eggman baja `A += 2/tick` hasta `y = 675`.
  - `370 < H < 810` (`#2327`, `#2329–#2334`): crea `firespin` cada tick con `18flame` (en `Active 86 + (Random(62)-32, -16)`, `#2378–#2379`), y ráfagas de `bossfire`/`bossfire 2`/`bossfire 3` cada `50 ms` en ventanas de 40 ticks (`370..410`, `450..490`, `530..570`, `610..650`, `690..730`, `770..810`).
  - `H > 500` (una vez, `#2328`): crea `fireball` en `(0, 90)`. Emite chispas `fireball 2` cada `40 ms` (`#2357`, `#2375–#2377`); tras `A > 200` ticks apunta al jugador con `speed = 15` (`≈ 1.875 px/tick`, **ESTIMADO**, `#2359`); al chocar con el suelo activa bandera `1` con sacudida `M = 30` y muere tras `B > 50` ticks (`#2360–#2362`).
  - **Palmeras incendiables (`burntree1`/`2`, `#2365–#2374`, `#2389–#2397`):** al ser tocadas por llamas (`Qualifier:61`), acumulan `A += 1` (si no, `A -= 1`); al pasar `A > 100` activan bandera `0` (anim `1`) y durante `B = 1..500` ticks emiten `treefire1`/`2` cada `40 ms` (`≈ 2 ticks`, **ESTIMADO**).
  - **Reinicio (`H > 840` y `Eggman.Y < vista_sup - 200`, `#2336–#2337`):** sube `A -= 2/tick`, luego reinicia `palmbossvalues A..I = 0`, sortea `C = Random(3)` y apaga bandera `6` de Eggman.

#### Daño, parpadeo y derrota (A2 `#2264–#2271`, `#2403–#2425`)
- **Qué daña al jugador** (si `R == 0`):
  - `Active 88` (`#2264`).
  - `fireball 2`, `firespin`, `treefire1`, `treefire2`, `bossfire`, `bossfire 2`, `bossfire 3` si **no** lleva escudo de fuego (`Player_Others.B != 2`, `#2265–#2271`).
  - `Active 64` con `SensorLeftBig`/`RightBig` si toca `Active 90` (no Super, `#2403–#2404`), o cuerpo de `Active 64` si `Z == 0` (`#2405`).
- **Qué daña a Eggman** (`O > 0`, `N == 0`; cada golpe: `O -= 1`, `N = 40` ticks, sonido `2c`):
  - Lateral (`M == 1`, no Super, `Q > 120`, **sin** tocar `Active 90`): `SensorLeftBig` → `vx = 4, vy = -3` (`#2406`); `SensorRightBig` → `vx = -4, vy = -3` (`#2407`).
  - Cabeza (`M == 1`, no Super, `Q > 120`, `SensorTopBig`, `#2408`): `vy = 4`.
  - Super (`#2409`): `vy = -5`.
  - Cayendo (`vy > 0`, `M == 1`, `SensorBottomBig`, `#2410`): `vy = -5`.
- **Derrota (`O == 0`, `#2416–#2425`):**
  - Idéntica secuencia `P = 0..160` que A1: limpia `palmbossvalues` y destruye `Active 90` (`#2417`), explosiones cada `110 ms` (`Boss Explosion` con rango `15 ± 48 Y`, más ancho que A1) y `200 ms` (`Effects_Explosion01`), `P == 80` → `39lo`, para canal 32 y crea `Boss Destroy`; `P == 120` → destruye `Active 86`, `Boss Destroy`, `Qualifier:82`, `chain1..5`, oculta `Active 64` y crea `Active object 12`; `P == 160` → `EvenMoreValues!.I = 1`.

**Parecido ya portado:** mismo armazón `BossActor` que `final_fall/act_1/boss/eggman_boss.gd` y `peak_panic/act_1/boss/eggman_cyclone.gd`. La lógica de `palmbossvalues`, `burntree1/2`, `firespin`, `fireball` y `Active 86/90` es nueva.

---

### 9. ¿Termina el Acto 2 con cápsula? (aclaración de T443)

**SÍ: el Acto 2 termina con cápsula (`Active 43`–`47`, `Active object 18`).**

Pruebas directas en los volcados:
1. En `A2 #2429`, el letrero `Active 41` exige `EvenMoreValues!.I == 1` **y** `EvenMoreValues!.H == 1`. En el Acto 2 `EvenMoreValues!.H` vale `2` (confirmado por `A2 #2521–#2522`, donde `H == 1` elige animación `0` y `H == 2` elige animación `1` en `Act`/`Active 37`), así que `Active 41` es evento muerto en A2.
2. En `A2 #2468`, la apertura del cierre exige `EvenMoreValues!.I == 1` **y** `EvenMoreValues!.H == 2`, lo que fija `EvenMoreValues!.J = 1` (libera la cámara hacia la cápsula).
3. En `frame18.json`, la cápsula completa está colocada dentro del frame justo a la derecha de la arena de Eggman (`x = 15376..15430`, `y = 731..863`), y toda su lógica (romper con `SensorBottomBig`, `Active 45/46` volando, `Active 47` saltando, `EvenMoreValues!.D = 1` a los `120 ticks` en `A2 #2471`) está activa en `A2 #2467–#2489`.

En cambio, el Acto 1 (`H == 1`) termina con el letrero `Active 41` (`A1 #2481`) y `Force score tally` (`A1 #2518–#2519`).

---

## Resumen de defectos encontrados en enemigos y jefes (regla 11b)

| # | Acto | Dónde | Defecto | Corrección propuesta |
|---|---|---|---|---|
| 1 | 1, 2 | `bodypiece*` (A1 `#2092–#2093`; A2 `#1932–#1933`) | Todos los `bodypiece` comparten un único `focus` y 6 segmentos globales. | Dar a cada instancia su propio pivote y sus 6 segmentos. Obvia. |
| 2 | 2 | `Active 12` `id=2238` `(8101, 173)` | Sin `Active object 13` (copa) emparejada en `frame18.json`; nunca se activa ni dispara cocos. | Omitir o revisar en mapa si falta la copa. Zuy. |
| 3 | 2 | `Active object 4` (A2 `#1976` vs A1 `#2136`) | A2 omite el sonido `Shoot1` al disparar `crabfire`/`crabice`. | Usar `Shoot1` en ambos actos (como `fire_ice_crab.gd`). Obvia. |
| 4 | 1 | `snakechase 5` (`id=2401`, L3) | Instancia duplicada de `snakechase 5` en capa 3 `(15482, 1379)`. | Dejar solo `id=1891` en capa 1. Obvia. |
| 5 | 1 | A1 `#2467` y `#2517` | Evento duplicado exacto al llegar a `Active 64.O == 0` (bandera `2`, `M = 2000`, `Active 89`). | Una sola regla. Obvia. |
| 6 | 1 | A1 `#2481` | Al crear `Active 41` detiene `Fang Boss 2`, aunque ya se paró en A1 `#236`. | No repetir la parada. Obvia. |
| 7 | 2 | A2 `#2279` vs `#2337` | Primer ciclo de Eggman A2 usa `Random(2)` dejando inalcanzable `C == 2` hasta el segundo ciclo (`Random(3)`). | `Random(3)` desde el primer ciclo (o fiel si Zuy lo pide). |
| 8 | 2 | A2 `#2429` | Letrero `Active 41` exige `H == 1` en Acto 2 (`H == 2`); evento muerto. | Cerrar A2 solo con cápsula (`A2 #2468–#2489`). Orquestador. |
| 9 | 1, 2 | `FishSpawn`, `crocodile`, `Fly bot` | 0 instancias activas dentro del frame en ambos actos. | No portar en Palm Paradiso. Orquestador. |
