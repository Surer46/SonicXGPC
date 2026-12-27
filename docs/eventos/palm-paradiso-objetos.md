# Palm Paradiso: mecanismos uno por uno (T453 / A460)

Guía general de los actos: `docs/eventos/palm-paradiso.md` (en `tarea/T443` si aún no está en esta rama). Unidades, conversiones y criterio de constantes en px/tick y ticks: ver `docs/eventos/peak-panic.md`, «Cómo leer los datos».

Convenciones de este documento:
- `A1 #n` = evento `#n` de `.scratch/pa/ev17.txt` (frame 17, Acto 1, `20000 × 2000`, 2993 eventos).
- `A2 #n` = evento `#n` de `.scratch/pa/ev18.txt` (frame 18, Acto 2, `16500 × 2000`, 2948 eventos).
- Ids, posiciones y capas (`L0`–`L4`, 0-indexed) salen de `.scratch/pa/frame17.json` y `frame18.json`, donde el `id` es el índice en `instances`. «Dentro» = `0 ≤ x ≤ 20000` (A1) o `0 ≤ x ≤ 16500` (A2) y `0 ≤ y ≤ 2000`.
- Conversiones a ticks (60 Hz) con el criterio de `peak-panic.md` (**ESTIMADO**): `every 80 ms ≈ 5 ticks`, `every 120 ms ≈ 7 ticks`, `every 350 ms ≈ 21 ticks`, `timer = 1000 ms = 60 ticks`. Velocidad de movimiento integrado de Fusion (`code=6`): `n / 8` px/tick (**ESTIMADO**).
- Variables del jugador: `vx`/`vy` = `Player_MovementValues` B y G; `x`/`y` = X e Y; `L` = en suelo (`1` sí, `0` no); `M` = estado (`0` normal, `1` aire/bloqueo, `6` rodar, `41` colgado); `N` = ángulo del suelo; `R` = daño (`1` golpe); `Y` = `Player_Others` Y (estado de animación); `Super` = `Player_Others` A (`1` sí, `0` no); personaje = `GlobalVal(1:B)` (`0` Sonic, `1` Tails, `2` Knuckles); `Speed Sneakers` = `EvenMoreValues!` L (`900` ticks = 15 s, A1 #1445–#1446; A2 #1285).
- Banderas en objetos: condiciones `-25` (on) / `-24` (off); acciones `35` (poner on) / `36` (poner off). En `Qualifier:14` (sólidos), bandera 0 off = sólido, bandera 0 on = atravesable (A2 #456–#527).
- Dibujo en Fusion: `code=26` ocultar, `code=27` mostrar, `code=57` al frente de su capa, `code=58` al fondo de su capa, `code=59` detrás de otro objeto.
- Los tamaños en píxeles, hotspots, velocidades de animación internas y pertenencia exacta a calificadores no figuran en `frame17/18.json` ni en `ev17/18.txt`; donde no se deducen de los eventos se marcan **SIN CONFIRMAR**.

---

## 1. Tragaperras de casino (`casinofloorstart`, `casinowalls`, `casinovalues`, `slot1`–`3`, `CasinoRing`, `casinolose`, `casinorewardspawn`, `casinorewardspawn 2`)

### Posiciones por acto
- **Acto 1** (3 máquinas completas dentro del frame; controlador y generadores fuera):
  - `casinofloorstart` (3 dentro): `1246:(9701,699,L1)`, `2088:(1759,444,L1)`, `2113:(5920,1221,L1)`.
  - `casinowalls` (3 dentro, 4 imágenes): `2406:(5895,1189,L3)`, `2407:(9675,667,L3)`, `2616:(1732,412,L4)`.
  - `slot1` (3 dentro, 18 imágenes): `1243:(9654,596,L1)`, `1249:(1712,347,L1)`, `2110:(5873,1108,L1)`.
  - `slot2` (3 dentro, 18 imágenes): `1244:(9686,596,L1)`, `1250:(1744,347,L1)`, `2111:(5905,1108,L1)`.
  - `slot3` (3 dentro, 18 imágenes): `1242:(9718,596,L1)`, `1248:(1776,347,L1)`, `2109:(5937,1108,L1)`.
  - `CasinoRing` (1 plantilla dentro en `(0,0)`): `104:(0,0,L0)`.
  - `casinolose` (1 plantilla dentro en `(0,0)`): `103:(0,0,L0)`.
  - `casinovalues` (1 fuera): `2089:(1544,-120,L1)`.
  - `casinorewardspawn` (1 fuera): `2090:(1513,-35,L1)`.
  - `casinorewardspawn 2` (1 fuera): `2091:(1513,-19,L1)`.
- **Acto 2** (3 máquinas completas dentro del frame):
  - `casinofloorstart` (3 dentro): `1351:(13388,628,L1)`, `2462:(5414,806,L1)`, `2479:(6464,1526,L1)`.
  - `casinowalls` (3 dentro, 1 imagen): `1350:(13341,601,L1)`, `2461:(5367,779,L1)`, `2478:(6417,1499,L1)`.
  - `slot1` (3 dentro, 18 imágenes): `1348:(13342,531,L1)`, `2459:(5367,709,L1)`, `2476:(6312,1476,L1)`.
  - `slot2` (3 dentro, 18 imágenes): `1349:(13374,531,L1)`, `2460:(5399,709,L1)`, `2477:(6344,1476,L1)`.
  - `slot3` (3 dentro, 18 imágenes): `1347:(13406,531,L1)`, `2458:(5431,709,L1)`, `2475:(6376,1476,L1)`.
  - `CasinoRing` (1 dentro + 1 fuera): `109:(0,0,L0)`; fuera `2466:(5257,-25,L1)`.
  - `casinolose` (1 dentro + 1 fuera): `110:(0,0,L0)`; fuera `2465:(5303,-74,L1)`.
  - `casinovalues` (1 fuera): `2470:(4952,-74,L1)`.
  - `casinorewardspawn` (1 fuera): `2463:(5197,-46,L1)`.
  - `casinorewardspawn 2` (1 fuera): `2464:(5197,-30,L1)`.

### Estados y variables
- `casinovalues` (estado global compartido por las 3 máquinas del acto):
  - `A`: fase/enfriamiento (`0` lista; `1` en marcha; `-30` al terminar, sube `+1`/tick hasta `0` en A1 #140 / A2 #139).
  - `C`: contador de ticks desde que se activa (`+1`/tick mientras `A == 1`, A1 #103 / A2 #102; vuelve a `0` al terminar).
  - `D`: resultado elegido (`0..16`, asignado en `C > 55`).
  - `E`: premio o penalización restante en anillos (`> 0` anillos a entregar, `< 0` anillos a quitar, `0` listo para soltar al jugador).
  - `F`: tirada aleatoria (`Random(160) + 1`, rango `1..160`, sorteada en `C > 50`, A1 #107 / A2 #106).
  - `K`: ángulo compartido con los globos (`(K + 2) mod 360`, ver §2).
  - `Z`: en A1 #5–#6 se escribe `1` con Sonic normal/Super, pero no se lee en ningún evento (código muerto, ausente en A2).
- `casinofloorstart`: suelo sólido (`Q14` **SIN CONFIRMAR**, deducido por bandera 0): bandera 0 off = cerrado/sólido (A1 #101, #105; A2 #100, #104), bandera 0 on = abierto/atravesable para dejar caer al jugador al terminar la tirada (A1 #147–#211; A2 #146–#210).
- `casinorewardspawn`: `A` = ángulo en grados (`+5 mod 360` por tick, A1 #130 / A2 #129; se fija en `45` al resolver `D`, A1 #109–#126 / A2 #108–#125); `B = 160` px de radio (A1 #129 / A2 #128).
- `CasinoRing` / `casinolose`: bandera 0 off = recién creado (fija dirección hacia el jugador y velocidad `30` ≈ `3.75 px/tick` **ESTIMADO**, A1 #138–#139 / A2 #137–#138); bandera 0 on = en vuelo.

### Qué lo activa
- El jugador está en el suelo (`L == 1`), `casinovalues A == 0` y `Player_SensorBottomBig` toca `casinofloorstart` (A1 #100; A2 #99).
- Al activarse fija `casinovalues A = 1` y centra al jugador en `x = X(casinofloorstart)`.

### Movimiento tick a tick y tabla de premios
1. **Inicio del acto** (A1 #106, #129; A2 #105, #128): `slot1`–`3` muestran animación `GlobalVal(1:B) + 2` (2 Sonic, 3 Tails, 4 Knuckles); `casinorewardspawn B = 160`; `casinowalls` se envía al fondo de su capa (A1 #83; A2 #82).
2. **Al empezar (`A == 1`, una sola vez, A1 #102; A2 #101):** bloquea el control del jugador (`Player code=2`), fija `M = 1`, `vx = 0`, `vy = 0`, velocidad de animación del sprite del jugador en `15`, `slot1`–`3` a animación `0` (girando) y `casinowalls` a animación `1`.
3. **Cada tick con `A == 1` (A1 #103; A2 #102):** mantiene el control bloqueado, `M = 1`, `vx = 0`, `vy = 0`, velocidad de animación `15`, y suma `C += 1`.
4. **Órbita de generadores (siempre, A1 #130; A2 #129):** `casinorewardspawn` avanza `A = (A + 5) mod 360` y se coloca en `(Player.x + cos(A) × 160, Player.y + sin(A) × 160)`; `casinorewardspawn 2` se coloca en el punto opuesto `(Player.x − cos(A) × 160, Player.y − sin(A) × 160)`; ambos ocultos.
5. **Sorteo (`C > 50`, una vez, A1 #107; A2 #106):** `F = Random(160) + 1` (1 a 160).
6. **Asignación de `D` (`C > 55`, una vez, A1 #109–#126; A2 #108–#125):** fija `casinorewardspawn A = 45` y elige `D` según `F`. Los rodillos se detienen en `C > 60` (`slot1`), `C > 100` (`slot2`) y `C > 140` (`slot3`, donde también se carga `E` o `EvenMoreValues! L`). En la tabla, `R5` = `2 + Random(5)` (animaciones 2..6), `R6` = `1 + Random(6)` (animaciones 1..6), y el significado visual exacto de las animaciones `1..8` de `slot1`–`3` queda **SIN CONFIRMAR** (salvo `1` = Eggman por la penalización de −100, `2` = Sonic por A1 #2911–#2920, `3` = Tails, `4` = Knuckles por A1 #106, `7` = barra/anillo parcial, `8` = Speed Sneakers por `D = 13`):

| `F` (rango efectivo) | `D` | `slot1` / `slot2` / `slot3` (anim.) | Efecto en `C > 140` | Fin (`C > …` y `E == 0`) | Eventos (A1 / A2) |
|---|---:|---|---|---|---|
| `1..14` y `125..139` | `0` | `1` / `1` / `1` | `E = −100` (pierde hasta 100 anillos) | `C > 420` | A1 #109,#124,#143–#147 / A2 #108,#123,#142–#146 |
| `40..49` | `1` | `2` / `2` / `2` | `E = +30` | `C > 260` | A1 #112,#148–#151 / A2 #111,#147–#150 |
| `50..59` | `2` | `3` / `3` / `3` | `E = +20` | `C > 230` | A1 #113,#152–#155 / A2 #112,#151–#154 |
| `60..69` | `3` | `4` / `4` / `4` | `E = +25` | `C > 245` | A1 #114,#156–#159 / A2 #113,#155–#158 |
| `70..79` | `4` | `5` / `5` / `5` | `E = +10` | `C > 215` | A1 #115,#160–#163 / A2 #114,#159–#162 |
| `120..124` | `5` | `6` / `6` / `6` | `E = +100` (jackpot) | `C > 420` | A1 #123,#164–#167 / A2 #122,#163–#166 |
| `80..89` | `6` | `7` / `7` / `7` | `E = +8` | `C > 212` | A1 #116,#168–#171 / A2 #115,#167–#170 |
| `90..94` | `7` | `7` / `R5` / `R5` | `E = +2` | `C > 205` | A1 #117,#172–#175 / A2 #116,#171–#174 |
| `95..99` | `8` | `R5` / `7` / `R5` | `E = +2` | `C > 205` | A1 #118,#176–#179 / A2 #117,#175–#178 |
| `100..104` | `9` | `R5` / `R5` / `7` | `E = +2` | `C > 205` | A1 #119,#180–#183 / A2 #118,#179–#182 |
| `105..109` | `10` | `7` / `7` / `R5` | `E = +4` | `C > 210` | A1 #120,#184–#187 / A2 #119,#183–#186 |
| `110..114` | `11` | `R5` / `7` / `7` | `E = +4` | `C > 210` | A1 #121,#188–#191 / A2 #120,#187–#190 |
| `115..119` | `12` | `7` / `R5` / `7` | `E = +4` | `C > 210` | A1 #122,#192–#195 / A2 #121,#191–#194 |
| `35..39` | `13` | `8` / `8` / `8` | `EvenMoreValues! L = 900` (Speed Sneakers) | `C > 180` | A1 #111,#196–#199 / A2 #110,#195–#198 |
| `15..34` | `14` | `R6` / `R6` / `Max((AnimFrame(slot2)+1+Random(2)) mod 6, 1)` | Nada (fallo) | `C > 180` | A1 #110,#200–#203 / A2 #109,#199–#202 |
| `140..149` | `15` | `8` / `R6` / `R6` | Nada (fallo) | `C > 180` | A1 #125,#204–#207 / A2 #124,#203–#206 |
| `150..160` | `16` | `R6` / `R6` / `8` | Nada (fallo) | `C > 180` | A1 #126,#208–#211 / A2 #125,#207–#210 |

7. **Entrega de premio/penalización (cada `80 ms ≈ 5 ticks` **ESTIMADO**, A1 #131–#139; A2 #130–#138):**
   - Si `E > 2` o `E == 2`: resta `2` a `E` y crea 2 `CasinoRing` (uno en `casinorewardspawn` y otro en `casinorewardspawn 2`, origen exacto de cada `Create` **SIN CONFIRMAR** en el volcado). Si `E == 1`: resta `1` y crea 1 `CasinoRing`.
   - Si `E < 0`: suma `2` a `E` y crea 2 `casinolose`.
   - Al crearse (bandera 0 off), `CasinoRing` y `casinolose` activan bandera 0, miran hacia el jugador (`code=14`) y vuelan en línea recta a velocidad `30` (`≈ 3.75 px/tick` **ESTIMADO**).
   - Al tocar `Player_CharacterSensor` (si son visibles, `code=-34`): `CasinoRing` se destruye, suma `+1` anillo, suena `Sound_Ring` y crea el destello `Active 24`; `casinolose` se destruye y resta `1` anillo si `GUI_Rings > 0` (si es `0`, solo se destruye).
8. **Salida y enfriamiento (A1 #147–#211, #140, #101, #104–#105; A2 #146–#210, #139, #100, #103–#104):**
   - Cuando `C` supera el umbral de su `D` y `E == 0`: pone `casinofloorstart` bandera 0 **on** (abre el suelo para que el jugador caiga), `casinovalues A = −30`, `C = 0`, `casinowalls` anim. `0` y devuelve el control al jugador (`Player code=3`).
   - Mientras `A < 0`, suma `A += 1` por tick (30 ticks de enfriamiento). Si el jugador pisa suelo con `−20 < A < 0` o al llegar a `A == 0`, vuelve a cerrar `casinofloorstart` (bandera 0 off). Al volver a `A == 0`, un evento de una vez fija `M = 1` (A1 #104; A2 #103).

### Efecto en el jugador
- Centra en X sobre `casinofloorstart`, bloquea entrada, fija `M = 1`, `vx = 0`, `vy = 0` y velocidad de animación `15` durante toda la tirada.
- Otorga entre `+2` y `+100` anillos, quita hasta `100` anillos (sin dañar ni matar; tope en 0) o concede Speed Sneakers (`900` ticks = 15 s).
- Al terminar abre el suelo y devuelve el control sin impulso propio.

### Diferencias y defectos entre actos
- **Defecto en A1 #110–#111 / A2 #109–#110:** el rango `F < 40 y F >= 15` (`D = 14`) se solapa con `F < 40 y F >= 35` (`D = 13`), de modo que #111/#110 sobrescribe a #110/#109 para `35..39`. En código conviene usar intervalos disjuntos (`15..34` y `35..39`).
- **Defecto en A2 `casinowalls`:** en A1 tiene 4 imágenes (`[6245, 6243, 6246, 6249]`) y está en `L3`/`L4`; en A2 tiene 1 sola imagen (`[6248]`) y está en `L1` (por lo que cambiar a `animation(1)` en A2 #101 no alterna gráficos).
- **Defecto en A1 #5–#6:** escribe `casinovalues Z = 1` sin uso (ya listado en `palm-paradiso.md` §5 #6). No portar.
- **Nota de instancia única:** `casinovalues` es único por acto, por lo que al activar una máquina cambian de animación los rodillos `slot1`–`3` y `casinowalls` de las 3 máquinas a la vez.

### Sonido y dibujo
- Sonidos:
  - `S3K_B7` cada `350 ms` (`≈ 21 ticks` **ESTIMADO**) mientras `A == 1` y `C < 140` (A1 #141; A2 #140). **Falta extraer** en `audio.json`.
  - `S2_26` cada `120 ms` (`≈ 7 ticks` **ESTIMADO**) cuando `D == 0` y `170 < C < 410` (A1 #146; A2 #145). **Falta extraer** en `audio.json`.
  - `Sound_Ring` al recoger cada `CasinoRing` (A1 #137; A2 #136). Ya existe en `audio.json`.
- Dibujo: `slot1`–`3` y `casinofloorstart` en `L1`; `casinowalls` en `L3`/`L4` (A1) o `L1` (A2), enviado al fondo de su capa al inicio. Con Sonic (`GlobalVal(1:B) == 0`) y `slot1`–`3` en animación `2`: dirección `256` (arriba/variante Super) si `Super == 1`, dirección `1` (derecha/normal) si `Super == 0` (A1 #2911–#2920; A2 #2851–#2860). Velocidad de giro de animación `0` **SIN CONFIRMAR**.

### Base reutilizable
- Nuevo (`port/engine/simulation/objects/solid_object.gd` para el suelo `casinofloorstart` con solidez conmutable; destello `Active 24` equivalente a la recogida de `port/engine/simulation/objects/items/ring.gd`).

---

## 2. Globos (`Balloon`, `Balloon 2`, `Balloon 3`, `Balloon 4`, `makeballoon egg`, `balloon poof`)

### Posiciones por acto
Todos los globos y cuerdas están en `L1`. `Balloon` va emparejado con `Balloon 2` (cuerda/base, 6 px arriba: `y − 6`, salvo A1 `2197` que está a `y − 5`) y `Balloon 3` con `Balloon 4` (cuerda/base, 6 px arriba, salvo A2 `2382` a `y − 10`).
- **Acto 1**:
  - `Balloon` (20 dentro): `2134:(6019,921)`, `2137:(6148,947)`, `2139:(6214,913)`, `2142:(4097,787)`, `2146:(6450,392)`, `2149:(6585,395)`, `2160:(8035,307)`, `2161:(8102,376)`, `2164:(8112,244)`, `2165:(8178,210)`, `2167:(8039,193)`, `2170:(8840,772)`, `2182:(10821,349)`, `2186:(10998,332)`, `2190:(1031,542)`, `2199:(779,658)`, `2202:(5466,643)`, `2246:(9852,265)`, `2250:(9988,222)`, `2252:(10048,172)`.
  - `Balloon 2` (20 dentro): `2132:(6019,915)`, `2136:(6148,941)`, `2138:(6214,907)`, `2140:(4097,781)`, `2144:(6450,386)`, `2148:(6585,389)`, `2158:(8035,301)`, `2159:(8102,370)`, `2162:(8112,238)`, `2163:(8178,204)`, `2166:(8039,187)`, `2168:(8840,766)`, `2180:(10821,343)`, `2184:(10998,326)`, `2188:(1031,536)`, `2197:(779,653)`, `2201:(5466,637)`, `2245:(9852,259)`, `2249:(9988,216)`, `2251:(10048,166)`.
  - `Balloon 3` (11 dentro): `2135:(6086,902)`, `2143:(4164,751)`, `2147:(6514,373)`, `2151:(6656,389)`, `2171:(8898,719)`, `2183:(10901,321)`, `2187:(11109,336)`, `2191:(1094,564)`, `2200:(843,640)`, `2248:(9916,240)`, `2254:(10114,140)`.
  - `Balloon 4` (11 dentro): `2133:(6086,896)`, `2141:(4164,745)`, `2145:(6514,367)`, `2150:(6656,383)`, `2169:(8898,713)`, `2181:(10901,315)`, `2185:(11109,330)`, `2189:(1094,558)`, `2198:(843,634)`, `2247:(9916,234)`, `2253:(10114,134)`.
  - `makeballoon egg` (5 dentro): `2217:(1070,511)`, `2218:(6123,896)`, `2219:(11085,286)`, `2220:(6488,338)`, `2255:(8015,144)`.
  - `balloon poof` (1 plantilla dentro + 1 fuera): `113:(0,0,L0)`; fuera `2131:(6329,-43,L1)`.
- **Acto 2**:
  - `Balloon` (18 dentro): `2373:(678,431)`, `2380:(508,436)`, `2383:(342,409)`, `2390:(4286,309)`, `2396:(6496,181)`, `2398:(6645,195)`, `2400:(6715,177)`, `2402:(6783,195)`, `2407:(11870,1513)`, `2411:(13675,986)`, `2415:(11342,186)`, `2417:(11489,199)`, `2424:(7974,1509)`, `2426:(8137,1600)`, `2491:(3149,292)`, `2495:(3281,275)`, `2499:(3563,274)`, `2500:(3685,222)`.
  - `Balloon 2` (18 dentro): `2371:(678,425)`, `2379:(508,430)`, `2381:(342,403)`, `2388:(4286,303)`, `2395:(6496,175)`, `2397:(6645,189)`, `2399:(6715,171)`, `2401:(6783,189)`, `2406:(11870,1507)`, `2410:(13675,980)`, `2414:(11342,180)`, `2416:(11489,193)`, `2423:(7974,1503)`, `2425:(8137,1594)`, `2489:(3149,286)`, `2494:(3281,269)`, `2496:(3563,268)`, `2497:(3685,216)`.
  - `Balloon 3` (12 dentro): `2374:(741,453)`, `2378:(593,452)`, `2384:(425,411)`, `2391:(6568,204)`, `2393:(4215,320)`, `2405:(11965,1472)`, `2409:(13747,1009)`, `2413:(11414,209)`, `2419:(11557,231)`, `2422:(8052,1544)`, `2492:(3212,314)`, `2501:(3621,249)`.
  - `Balloon 4` (12 dentro): `2372:(741,447)`, `2377:(593,446)`, `2382:(425,401)`, `2389:(6568,198)`, `2392:(4215,314)`, `2404:(11965,1466)`, `2408:(13747,1003)`, `2412:(11414,203)`, `2418:(11557,225)`, `2421:(8052,1538)`, `2490:(3212,308)`, `2498:(3621,243)`.
  - `makeballoon egg` (7 dentro): `2375:(717,400)`, `2385:(567,403)`, `2386:(399,361)`, `2403:(6759,146)`, `2420:(11465,149)`, `2493:(3188,261)`, `2502:(3597,196)`.
  - `balloon poof` (1 plantilla dentro + 1 fuera): `104:(0,0,L0)`; fuera `2387:(666,-14,L1)`.

### Estados y variables
- Todos los globos y sus cuerdas pertenecen a `Qualifier:59` (`Q59`):
  - `A`: `Y` inicial guardada al arrancar el acto (A1 #83; A2 #82).
  - `B`: signo de fase vertical (`+1` en `Balloon` y `Balloon 2`; `−1` en `Balloon 3` y `Balloon 4`, A1 #83; A2 #82).
- `Balloon` y `Balloon 3`:
  - `C`: tipo/color del globo. Al inicio se sortea `Random(5)` (`0..4`, A1 #83; A2 #82). Si `C == 1` y no toca `makeballoon egg`, vuelve a sortear `Random(5)` cada tick hasta que salga distinto de `1` (A1 #91, #93; A2 #90, #92), porque la animación `1` corresponde a otro aspecto reservado (**SIN CONFIRMAR**). Si solapa con `makeballoon egg`, fija `C = 6` (globo de Eggman, A1 #92, #94; A2 #91, #93).
- `casinovalues K`: ángulo común de oscilación en grados (`0..358`, paso `+2 mod 360`, A1 #84; A2 #83).

### Qué lo activa y movimiento tick a tick
- Al inicio del acto (A1 #83; A2 #82): guarda `A = Y` en `Q59`, fija `B = +1` (`Balloon`/`Balloon 2`) o `B = −1` (`Balloon 3`/`Balloon 4`), destruye `balloon poof` de plantilla y sortea `C = Random(5)`.
- Cada tick (A1 #84; A2 #83):
  - `y = A + cos(K) × 3 × B` (oscilación vertical de ±3 px, periodo 180 ticks = 3 s).
  - `casinovalues K = (K + 2) mod 360`.
  - Oculta `makeballoon egg` (`code=26`).
- Contacto con `Player` (`code=-4`, A1 #85–#88; A2 #84–#87): destruye el globo (`Balloon` o `Balloon 3`), crea `balloon poof` en `(-9, -20)` respecto al globo y suena `S3K_77`. Al solapar `balloon poof` con `Balloon 2` o `Balloon 4`, destruye la cuerda/base correspondiente (A1 #89–#90; A2 #88–#89).

### Efecto en el jugador
- **Globo normal (`C != 6`):** fija `vy = −6` px/tick (no cambia `vx`, `L`, `M` ni `Y`; no daña; A1 #85–#86; A2 #84–#85).
- **Globo de Eggman (`C == 6`):** aplica daño (`R = 1`; no cambia `vy` directamente; A1 #87–#88; A2 #86–#87).

### Diferencias y defectos entre actos
- Eventos idénticos entre A1 (#83–#96) y A2 (#82–#95).
- `Balloon` en A2 usa un conjunto distinto de imágenes (`[6290, 6301, 6303, 6302, 6305, 6259]` frente a `[6290, 2150, 2148, 2149, 2151, 2147]` en A1), probablemente recoloreado de zona (**SIN CONFIRMAR**).

### Sonido y dibujo
- Sonido: `S3K_77` al estallar cualquier globo (A1 #85–#88; A2 #84–#87). **Falta extraer** en `audio.json`.
- Dibujo: capa `L1`. `Balloon` y `Balloon 3` se traen al frente de su capa cada tick (`code=57`, delante de `Balloon 2`/`4`) y usan animación `C` (`0, 2, 3, 4` para normales; `5` cuando `C == 6`, A1 #84, #95–#96; A2 #83, #94–#95). `balloon poof` tiene 5 imágenes; su velocidad y autodestrucción al acabar la animación son propias de Fusion (**SIN CONFIRMAR**).

### Base reutilizable
- Nuevo (`port/engine/simulation/objects/zone_object.gd` + `touch_response.gd`).

---

## 3. Bloques rompibles (`smashtop`, `smashbottom`, `smashsensor`, `smashblue`, `smashgrey`)

### Posiciones por acto
Colocados en parejas verticales (`smashtop` arriba y `smashbottom` 32 px debajo, `y + 32`), todos en `L1`.
- **Acto 1**:
  - `smashtop` (20 dentro + 1 fuera): grupos de 4 u 8 bloques en `(7660..7756, 791)` (ids `1956..1959`), `(8597..8821, 1386)` (ids `1854, 1856, 1858, 1859, 1862..1865`), `(8981..9077, 1673)` (ids `1871..1874`) y `(16415..16511, 1592)` (ids `2029, 2028, 1599, 1598`). Fuera: `1551:(10305,-124,L1)`.
  - `smashbottom` (20 dentro + 1 fuera): mismas X en `y + 32` (`823`, `1418`, `1705`, `1624`; ids `1960..1963`, `1855, 1857, 1860, 1861, 1866..1869`, `1875..1878`, `2031, 2030, 1601, 1600`). Fuera: `1552:(10305,-92,L1)`.
  - Plantillas (destruidas al inicio, A1 #421): `smashsensor` (`88:(0,0,L0)`, `1541:(186,1253,L1)`), `smashblue` (`90:(0,0,L0)`, `1543:(222,1216,L1)`), `smashgrey` (`89:(0,0,L0)`, `1542:(203,1209,L1)`).
- **Acto 2**:
  - `smashtop` (45 dentro + 1 fuera): grupos en `(2487..2583, 243)` (`1863..1866`), `(1815..2039, 1106)` (`1871..1874, 1879..1882`), `(4323..4515, 1479)` (`1907..1913`, 7 bloques), `(3907..4003, 1810)` (`1934..1937`), `(4450..4546, 204)` (`1944..1947`), `(7688..7784, 1554)` (`1958, 1959, 1954, 1955`), `(7495..7591, 1298)` (`1966, 1967, 1962, 1963`), `(8739..8771, 1087)` (`1980, 1981`), `(10945, 10976..11040, 1166)` (`2026..2029`), `(3847..3943, 100)` (`2503..2506`). Fuera: `1638:(10305,-124,L1)`.
  - `smashbottom` (45 dentro + 1 fuera): mismas X (salvo `2030` en `10944` frente a `2026` en `10945`) en `y + 32` (`275`, `1138`, `1511`, `1842`, `236`, `1586`, `1330`, `1119`, `1198`, `132`). Fuera: `1639:(10305,-92,L1)`.
  - Plantillas (destruidas al inicio, A2 #263): `smashsensor` (`76:(0,0,L0)`, `1628:(186,1253,L1)`), `smashblue` (`78:(0,0,L0)`, `1630:(222,1216,L1)`), `smashgrey` (`77:(0,0,L0)`, `1629:(203,1209,L1)`).

### Estados y variables
- `smashtop` y `smashbottom`: sólidos (`Q14`, bandera 0 off = sólido, bandera 0 on = atravesable).
  - Con Sonic o Tails (`GlobalVal(1:B) != 2`): bandera 0 **on** mientras ruedan (`M == 6`, A1 #422 / A2 #264), **off** en cualquier otro estado (A1 #423 / A2 #265).
  - Con Knuckles (`GlobalVal(1:B) == 2`): bandera 0 siempre **on** (atraviesa y rompe sin rodar, A1 #425 / A2 #267).
- Escombros `smashblue` y `smashgrey` (`Qualifier:67`, compartidos también por el jefe A1 #2441 y por `activespecialring 3` en A2 #224):
  - Bandera 1: off = recién creado, on = en caída.
  - `A`: velocidad angular (`−20 + Random(40)` grados/tick, rango `−20..+19`).
  - `B`: `vy` en px/tick (inicial `−2 − Random(3)`, rango `−4..−2`; gravedad `+0.12` px/tick²).
  - `C`: posición `Y` acumulada en punto flotante.

### Qué lo activa y movimiento tick a tick
- Al inicio del acto (A1 #421; A2 #263): destruye las plantillas de `smashsensor`, `smashgrey` y `smashblue`.
- **Rotura:**
  - Con Knuckles (`GlobalVal(1:B) == 2`): si `Player_CharacterSensor` toca `smashtop`, crea `smashsensor` en `(15, 49)` respecto al bloque (alcanza tanto al bloque superior como al inferior, A1 #424 / A2 #266); si toca `smashbottom`, crea `smashsensor` en `(16, 16)` (A1 #426 / A2 #268).
  - Con cualquier personaje rodando (`M == 6`): si `Player_CharacterSensor` toca `smashbottom`, crea `smashsensor` en `(16, 16)` (A1 #427 / A2 #269). Nótese que Sonic/Tails rodando solo rompen al tocar `smashbottom`, aunque `smashsensor` destruye ambos si los solapa.
  - Cada `smashbottom` o `smashtop` que solape con `smashsensor` se destruye y genera 4 fragmentos en sus cuatro cuadrantes: `smashgrey` en `(8, 8)` y `(24, 24)`, `smashblue` en `(24, 8)` y `(8, 24)` (A1 #428–#429; A2 #270–#271).
  - Cuando existe `smashsensor` (`code=-32 [> 0]`), han pasado más de 1000 ms (60 ticks) desde el inicio del frame y ya no solapa ni `smashbottom` ni `smashtop`, se destruye y reproduce `39lo` (A1 #430; A2 #272).
- **Física de los fragmentos (`Q67`, A1 #431–#433; A2 #273–#275):**
  - Al nacer (bandera 1 off): fija velocidad horizontal integrada `Random(8)` (`0..0.875 px/tick` **ESTIMADO**) en dirección izquierda o derecha (`direction(65537)`), `A = −20 + Random(40)`, `B = −2 − Random(3)`, `C = Y`, bandera 1 on.
  - Cada tick (bandera 1 on): rota su ángulo en `+A` (`code=88`), fija `y = C`, actualiza `C += B` y `B += 0.12`.
  - Se destruye al caer por debajo de la vista: `y > borde_inferior + 16` (`Storyboard.expr_5 + 16`).

### Efecto en el jugador
- Sólidos mientras bandera 0 está off; atravesables sin frenar ni cambiar velocidad cuando el jugador los rompe (Knuckles siempre, Sonic/Tails rodando `M == 6`). No dañan.

### Diferencias y defectos entre actos
- Eventos idénticos entre A1 (#420–#433) y A2 (#262–#275).
- En A1 #427 / A2 #269, `M == 6` solo dispara `smashsensor` al tocar `smashbottom` (no `smashtop`), aunque `smashtop` también tenga bandera 0 on al rodar; si Sonic/Tails tocan rodando solo `smashtop` sin rozar `smashbottom`, pasan a través sin romperlo. Comportamiento original, a mantener o decidir en port.
- En A2, `smashtop` `2026` está en `x = 10945` y su `smashbottom` `2030` en `x = 10944` (desfase de 1 px).

### Sonido y dibujo
- Sonido: `39lo` al destruirse `smashsensor` tras romper bloques (A1 #430; A2 #272). Ya existe en `audio.json`.
- Dibujo: capa `L1`, 1 imagen por objeto; tamaños exactos y hotspots **SIN CONFIRMAR** (la separación de `32 px` y los desplazamientos de escombros `(8,8)/(24,24)` indican bloques de `32×32`).

### Base reutilizable
- `port/engine/simulation/objects/gimmicks/knux_rock.gd` (roca rompible por Knuckles; aquí se añade la condición `M == 6` para Sonic/Tails y la pareja superior/inferior).

---

## 4. Géiser de agua (`Gushing water`)

### Posiciones por acto
Todos dentro del frame, en `L1`, 4 imágenes.
- **Acto 1** (6 dentro): `1790:(6357,1826,L1)`, `1791:(6990,1107,L1)`, `1881:(9594,1471,L1)`, `1883:(11240,1118,L1)`, `1884:(11070,876,L1)`, `1932:(8937,886,L1)`.
- **Acto 2** (4 dentro): `1779:(3612,1419,L1)`, `1896:(3867,1386,L1)`, `2235:(7459,1502,L1)`, `2236:(11496,1681,L1)`.

### Estados y variables
- `A`: `Y` original de reposo/disparador, guardada al inicio del acto (A1 #2866; A2 #2827).
- `B`: velocidad vertical del chorro en px/tick (arranca en `−12`, gravedad `+0.3` px/tick²).
- Bandera 1: off = oculto esperando al jugador en `y = A`; on = activo en erupción.

### Qué lo activa y movimiento tick a tick
1. **Inicio del acto** (A1 #2866; A2 #2827): guarda `A = Y` y se oculta (`code=26`).
2. **Disparo** (A1 #2869; A2 #2830): con bandera 1 off y `Player` solapando `Gushing water`, activa bandera 1 (`code=35 [1]`).
3. **Arranque de erupción** (una vez al activarse bandera 1, A1 #2867–#2868; A2 #2828–#2829):
   - Baja `300 px` (`y += 300`), fija `B = −12` y se hace visible (`code=27`).
   - Si no está sonando `Water gush` (`Sound code=-1`), reproduce `Water gush`.
4. **Trayectoria cada tick** (bandera 1 on, A1 #2870; A2 #2831):
   - `y += B`
   - `B += 0.3`
   - (Sube 40 ticks hasta `B = 0`, alcanzando `240 px` por encima de `A + 300`, es decir `A + 60`, y luego cae.)
5. **Reinicio** (A1 #2871; A2 #2832): cuando bandera 1 está on, `B > 5` y `y > Storyboard.expr_5 + 200` (200 px por debajo del borde inferior de la cámara): se oculta (`code=26`), apaga bandera 1 (`code=36 [1]`), vuelve a `y = A` y pone `B = 0`.

### Efecto en el jugador
- Si `Player` toca `Gushing water` mientras es visible (`code=-29`) y `B > −10` (es decir, a partir del tick 7 de la erupción, A1 #2872; A2 #2833):
  - `L = 0` (en el aire), `vy = −10` px/tick, `Player_Others Y = 112` (animación de impulso aéreo/muelle: anim. 31 Sonic, 27 Super Sonic, 32 Tails/Super Tails, 35 Knuckles, 34 Super Knuckles; A1 #1170 / A2 #1012).
  - En A1 #2872 también fija `M = 0`; en A2 #2833 falta esa acción.
  - No modifica `vx` ni daña.

### Diferencias y defectos entre actos
- **Defecto en A2 #2833:** omite `Player_MovementValues M = 0` al lanzar al jugador (presente en A1 #2872). Usar la regla de A1 (`M = 0`) para cancelar rodar u otros estados al salir impulsado.

### Sonido y dibujo
- Sonido: `Water gush` al iniciar la erupción si no está sonando ya (A1 #2868; A2 #2829). **Falta extraer** en `audio.json`.
- Dibujo: capa `L1`, 4 imágenes; animación y dimensiones **SIN CONFIRMAR**.

### Base reutilizable
- `port/engine/simulation/objects/gimmicks/spring.gd` (lanzamiento vertical con `vy = -10` y animación de impulso).

---

## 5. Barra colgante deslizante (`Active 60`, `Active 80`, `Active 81`, `Active 82`, `EnemyHang 2`)

### Posiciones por acto
Todos en `L1` (salvo la plantilla `(0,0)` de `Active 82` en `L0`). Cada barra (`Active 60`) corre entre un tope izquierdo (`Active 80`) y un tope derecho (`Active 81`). Un único `EnemyHang 2` dentro del frame se teletransporta a la barra más cercana al jugador.
- **Acto 1** (5 barras completas dentro):
  - `Active 60` (5 dentro, 3 imágenes): `1262:(10326,670)`, `1282:(8390,1397)`, `1285:(3104,823)`, `1835:(8414,840)`, `2285:(1344,533)`.
  - `Active 80` (tope izq., 5 dentro): `1261:(10274,673)`, `1283:(7631,1386)`, `1286:(2957,809)`, `1793:(1228,528)`, `1834:(8362,843)`.
  - `Active 81` (tope der., 5 dentro): `1284:(8511,1382)`, `1287:(3884,808)`, `1794:(2155,527)`, `1836:(8729,831)`, `1939:(10889,684)`.
  - `EnemyHang 2` (1 dentro): `1795:(1306,503)`.
  - `Active 82` (escombro de barra rota, 1 plantilla dentro + 1 fuera): `98:(0,0,L0)`; fuera `1792:(1244,-9,L1)`.
- **Acto 2** (5 barras completas dentro + 1 copia fuera):
  - `Active 60` (5 dentro + 1 fuera): `1359:(13109,448)`, `1380:(5961,675)`, `1953:(4837,324)`, `1995:(6878,844)`, `2290:(7766,217)`. Fuera: `1780:(2281,-353)`.
  - `Active 80` (5 dentro + 1 fuera): `1358:(13027,442)`, `1379:(5899,678)`, `1952:(4692,302)`, `1994:(6714,838)`, `2289:(7686,220)`. Fuera: `1782:(2165,-367)`.
  - `Active 81` (5 dentro): `1360:(13853,451)`, `1792:(6247,681)`, `1996:(7541,847)`, `1998:(5098,320)`, `2291:(8096,215)`.
  - `EnemyHang 2` (1 dentro + 1 fuera): `1943:(6048,699)`. Fuera: `1783:(2243,-392)`.
  - `Active 82` (1 plantilla dentro + 1 fuera): `86:(0,0,L0)`; fuera `1781:(1393,-40,L1)`.

### Estados y variables
- `EnemyHang 2` (`Qualifier:46`): `M = 1` al inicio del acto (A1 #1625; A2 #1465), lo que permite agarrarse desde cualquier `vy` (sin exigir `vy > 0` como cuando `M == 0`, A1 #1626–#1627; A2 #1466–#1467). `Q = 1` mientras el jugador está colgado, `0` al soltar.
- `Active 60`:
  - `A`: posición `X` en punto flotante (inicializada a `X(Active 60)` al arrancar, A1 #2816 / A2 #2761; aplicada cada tick en A1 #2817 / A2 #2762).
  - `C`: velocidad horizontal de deslizamiento en px/tick (toma la `vx` del jugador al colgarse).
  - `D`: temporizador de inercia tras soltar (`40` ticks mientras el jugador está colgado, baja `−1`/tick siempre que `D > 0`; A1 #2829–#2830 / A2 #2774–#2775).
  - Bandera 1: off = intacta y agarrable; on = rota/usada tras soltar el jugador (`M != 41` y `D > 0`, A1 #2831 / A2 #2776).
  - Bandera 2 (solo A1 #2833): off = aún no ha soltado escombro `Active 82`; on = ya lo soltó.
- `Active 82` (escombro que cae):
  - Bandera 1: off = recién creado, on = cayendo.
  - `A`: `Y` acumulada; `B`: `vy` en px/tick (gravedad `+0.14` px/tick²).

### Qué lo activa y movimiento tick a tick
1. **Inicio del acto** (A1 #1625, #2816; A2 #1465, #2761): `EnemyHang 2 M = 1`, `Active 60 A = X`, destruye `Active 82` de plantilla.
2. **Posicionamiento del enganche `EnemyHang 2`** (A1 #2818–#2819; A2 #2763–#2764):
   - Para la `Active 60` dentro de la ventana `|Active 60.x − Player.x| < 200` y `|Active 60.y − Player.y| < 160`:
     - Si bandera 1 está **off**: coloca `EnemyHang 2` en `(0, 0)` respecto a `Active 60`.
     - Si bandera 1 está **on**: aparta `EnemyHang 2` para impedir reenganche — en A1 #2819 lo mueve a `(0, +150)` respecto a `Active 60`, en A2 #2764 a `(0, −82)` (y en A2 incluye el mismo filtro de proximidad).
3. **Enganche** (`Qualifier:46` con `M == 1`, A1 #1627; A2 #1467): cuando `Player_SensorTopBig` toca `EnemyHang 2` y el jugador no pulsa arriba/abajo (`Player_Input B == 0`):
   - Fija `Player M = 41`, `Player.x = X(EnemyHang 2)`, `Player.y = Y(EnemyHang 2) + 28`, `EnemyHang 2 Q = 1` y reproduce el sonido `25`.
4. **Arrastre mientras cuelga (`M == 41` y `Player` toca `Active 60`):**
   - Una vez al colgarse (A1 #2820; A2 #2765): copia `Active 60 C = Player.vx` (`Player_MovementValues B`).
   - Cada tick con `C > 0` y sin tocar `Active 81` (A1 #2821; A2 #2766), o con `C < 0` y sin tocar `Active 80` (A1 #2822; A2 #2767): `Active 60 A += C` y `Player.x += C`.
   - Al tocar `Active 81` con `C > 0` o `Active 80` con `C < 0` (A1 #2823–#2824; A2 #2768–#2769): fija `C = 0`.
   - Recarga `D = 40` cada tick (A1 #2829; A2 #2774).
5. **Soltar y rotura (`M != 41` y `D > 0`):**
   - Activa bandera 1 en `Active 60` (cambia a animación `2`, A1 #2831–#2832; A2 #2776–#2777).
   - Mientras `D > 0` (hasta 40 ticks), frena `C` hacia `0` a razón de `0.04` px/tick² (`C −= 0.04` si `C > 0`, `C += 0.04` si `C < 0`; pone `C = 0` si `−0.3 < C < 0.3`) y sigue moviendo `A += C` (A1 #2825–#2828; A2 #2770–#2773).
   - Al activarse bandera 1 dentro de `|Active 60.x − Player.x| < 200`, crea `Active 82` en `(0, 0)` respecto a `Active 60` (A1 #2833 con bandera 2 de guarda; A2 #2778 solo con `code=-7`).
   - `Active 82` cae con `x += Active 60.C`, `A += B`, `B += 0.14` px/tick² y se destruye al superar `Storyboard.expr_5 + 50` (A1 #2834–#2836; A2 #2779–#2781).

### Efecto en el jugador
- Al colgarse (`M = 41`, grupo `G111` en A1 #1056–#1065; `G103` en A2 #896–#905):
  - Fija `Player_Others Y = 41` (animación colgado), `vx` limitada a `[-4, 4]` (al pulsar izquierda `vx = −2`, derecha `vx = +2`, nada `vx = 0`; A1 #1059–#1060, #1063–#1064). Nótese que `Active 60 C` solo captura `vx` en el primer tick del agarre (A1 #2820; A2 #2765).
  - Al pulsar salto (`Player_Input K == 1`, A1 #1061): sale a `M = 1` con `vy = −6` px/tick y `Q = 0`.
  - Si recibe daño (`R == 1`, A1 #1062): suelta con `M = 1` y `Q = 0`.
- No daña al jugador.

### Diferencias y defectos entre actos
- **Defecto en A2 #2778:** omite la bandera 2 de guarda que sí tiene A1 #2833 (`!flag 2` → poner `flag 2`). Si el jugador sale y vuelve a entrar en el rango `±200 px` de una barra ya rota (`flag 1 on`), A2 #2778 volvería a dispararse y crear otro `Active 82`. Usar la guarda de A1.
- **Diferencia A1 #2819 vs A2 #2764:** al quedar rota (`flag 1 on`), A1 mueve `EnemyHang 2` a `y + 150` (donde podría estorbar debajo) y A2 a `y − 82`. En el port basta con desactivar el enganche de esa barra cuando `flag 1` está activa.
- **Defecto en A2:** una barra completa (`1780`, `1782`, `1783`) quedó fuera del frame (`y ≈ −353..−392`), sin tope derecho. Omitir.

### Sonido y dibujo
- Sonido: `25` al agarrarse (A1 #1627; A2 #1467). Ya existe en `audio.json`.
- Dibujo: capa `L1`. `Active 60` tiene 3 imágenes (cambia a `animation(2)` al romperse, A1 #2832 / A2 #2777); `Active 82` tiene 1 imagen. `Active 80`, `Active 81` y `EnemyHang 2` son sensores/topes (visibilidad inicial en el editor **SIN CONFIRMAR**).

### Base reutilizable
- `port/levels/peak_panic/act_2/objects/swing.gd` (colgado en estado `M = 41` y suelta con salto).

---

## 6. Peligro oscilante vertical (`Active 25`, `Active 68`, `Active 71`)

### Posiciones por acto
Todos dentro del frame, en `L1`. Cada conjunto consta de un anclaje superior (`Active 71`), un soporte/palo (`Active 68`) y el peligro con pinchos (`Active 25`, 4 imágenes).
- **Acto 1** (4 conjuntos dentro):
  - `Active 71`: `1280:(4888,620)`, `1853:(7125,578)`, `1931:(9090,610)`, `2278:(10504,168)`.
  - `Active 68`: `1281:(4889,697)`, `2283:(7126,657)`, `1241:(9090,709)`, `2279:(10505,278)`.
  - `Active 25`: `1826:(4903,693)`, `2284:(7140,654)`, `2281:(9104,707)`, `2280:(10519,274)`.
- **Acto 2** (3 conjuntos dentro):
  - `Active 71`: `1366:(3146,404)`, `1352:(7201,62)`, `1355:(10948,7)`.
  - `Active 68`: `1381:(3147,498)`, `1353:(7202,156)`, `1356:(10949,100)`.
  - `Active 25`: `1784:(3161,494)`, `1354:(7216,152)`, `1357:(10963,96)`.

### Estados y variables
- `Active 68`: `A` = ángulo en grados (`(A + 2) mod 360` cada tick, periodo 180 ticks = 3 s; A1 #2839 / A2 #2784).
- `Active 25`: bandera 0 off = sólido (`Q14` **SIN CONFIRMAR**, deducido por el uso de bandera 0 al dañar); bandera 0 on = atravesable tras golpear al jugador hasta que este pise suelo (`L == 1`, A1 #2841–#2843 / A2 #2786–#2788).

### Qué lo activa y movimiento tick a tick
- `Active 68 A` avanza `+2 mod 360` siempre (A1 #2839; A2 #2784).
- Cuando `|Active 71.x − Player.x| < 300` (A1 #2840; A2 #2785):
  - `Active 68.x = Active 71.x`
  - `Active 68.y = (Active 71.y + 55) + cos(Active 68.A) × 35` (amplitud ±35 px centrada 55 px debajo de `Active 71`, rango `y + 20..y + 90`).
  - `Active 25` se coloca en `(+12, −3)` respecto a `Active 68` (en A1 #2840 además envía `Active 68` detrás de `Active 25`, `code=59`).

### Efecto en el jugador
- Al tocar `Active 25`: aplica daño (`R = 1`) y pone `Active 25` bandera 0 **on** (desactiva solidez). Cuando el jugador pisa suelo (`L == 1`), vuelve a poner bandera 0 **off** (A1 #2841–#2843; A2 #2786–#2788).
- Sensores que dañan: en A1 #2841–#2842 son `Player_SensorBottomBig` y `Player_SensorTopBig`; en A2 #2786–#2787 son `Player_SensorBottomBig` y `Player_CharacterSensor` (todo el cuerpo).

### Diferencias y defectos entre actos
- **Diferencia A1 #2842 vs A2 #2787:** A1 solo daña por arriba y abajo (`TopBig`/`BottomBig`), mientras A2 daña con cualquier contacto (`CharacterSensor` + `BottomBig`). A2 #2788 añade `code=-7` al reset de bandera 0 y A2 #2785 omite `code=59` (orden `Active 68` detrás de `Active 25`).
- `Active 71` usa una imagen distinta en A2 (`[5629]` frente a `[5136]` en A1).

### Sonido y dibujo
- Sonido: ninguno propio (solo el daño estándar del jugador).
- Dibujo: capa `L1`, `Active 68` detrás de `Active 25` (A1 #2840). `Active 25` tiene 4 imágenes; animación y tamaño exacto **SIN CONFIRMAR**.

### Base reutilizable
- `port/levels/peak_panic/act_1/objects/oscillating_spikes.gd`.

---

## 7. Obstáculos de pincho y pared (`Active 72`, `Active 85`, `Active 8`, `Active 92`, `Active 93`, `Active 94`, `Active 109`)

Todos estos eventos existen **solo en el Acto 2**. En el Acto 1 existen objetos con los nombres `Active 72` (`2086:(1416,548,L1)`, `2093:(1812,547,L1)`, 1 imagen `[4994]`), `Active 8` (`2317:(2245,1038,L2)`, 1 imagen `[5249]`) y `Active 92`–`94` (`109:(1712,592,L0)`, `106:(1709,405,L0)`, `24:(5715,1166,L0)`, 1 imagen cada uno `[6260]`, `[6242]`, `[6251]`), pero con **handles e imágenes distintos** a los de A2 y **0 eventos** en `ev17.txt` (en A1 son otros objetos/decorado; ver `palm-paradiso.md` §5 #11).

### 7.1 Pinchos oscilantes horizontales (`Active 72`) y pinchos laterales fijos (`Active 85`)
- **Posiciones en A2** (todos dentro, `L1`, 4 imágenes):
  - `Active 72` (4 dentro): `1367:(2881,605)`, `1897:(3391,557)`, `1985:(8499,1390)`, `2511:(3410,308)`.
  - `Active 85` (7 dentro): `1368:(3030,368)`, `1984:(8294,1275)`, `1989:(8735,1213)`, `1990:(8926,1293)`, `2336:(13510,1295)`, `2337:(13527,1042)`, `2338:(13896,1094)`.
- **Estados y movimiento tick a tick:**
  - `Active 72`: al inicio guarda `A = X` (A2 #227). Cada tick actualiza `x = A + cos(B) × 32` y `B = (B + 1) mod 360` (oscilación horizontal ±32 px, periodo 360 ticks = 6 s; A2 #228).
  - `Active 85`: fijo, sin variables.
- **Efecto en el jugador:** ambos dañan (`R = 1`) al tocar `Player_SensorLeftBig` o `Player_SensorRightBig` (pinchos laterales; A2 #229–#230 para `Active 72`, A2 #231–#232 para `Active 85`). Si además son sólidos por arriba/abajo (`Q14`), **SIN CONFIRMAR**.
- **Sonido y dibujo:** sin sonido propio; capa `L1`, 4 imágenes (animación **SIN CONFIRMAR**).
- **Base reutilizable:** `port/levels/peak_panic/act_1/objects/oscillating_spikes.gd` (`Active 72`, en eje X) y `port/engine/simulation/objects/gimmicks/spikes.gd` (`Active 85`).

### 7.2 Suelo/pared atravesable por pendiente (`Active 8`)
- **Posiciones en A2** (6 dentro, 1 imagen `[1094]`): `1933:(5251,1288,L1)`, `2591:(5251,1288,L3)` (duplicado en capa alta), `1993:(6815,1070,L1)`, `1997:(7722,532,L1)`, `2022:(9535,980,L1)`, `2082:(13902,1517,L1)`.
- **Reglas de solidez (bandera 0 off = sólido, on = atravesable; A2 #233–#235):**
  - `L == 1` y `N != 0` (en pendiente o pared): bandera 0 **on** (atravesable).
  - `L == 0` y `vy >= 0` (cayendo): bandera 0 **off** (sólido).
  - `L == 1` y `N == 0` (suelo plano): bandera 0 **off** (sólido).
- **Efecto en el jugador, sonido y dibujo:** no daña ni altera velocidad; sin sonido; capa `L1` (más copia en `L3` en `(5251,1288)`).
- **Base reutilizable:** `port/engine/simulation/objects/solid_object.gd` (mismo patrón que `Active 69` / `anglethroughground` en `docs/eventos/wood-works-objetos.md` §3).

### 7.3 Barreras con pinchos (`Active 92`, `Active 93`, `Active 94`)
Los tres comparten exactamente las mismas 4 imágenes (`[5143, 5144, 5145, 5146]`) y están en `L1`.
- **Posiciones en A2** (todos dentro, `L1`):
  - `Active 92` (2 dentro): `1977:(8113,1376)`, `1991:(9025,1489)`.
  - `Active 93` (2 dentro): `2014:(8214,295)`, `2015:(8214,433)` (compuerta destruida por `switch 2` / `Softlock sensor`, ver §8).
  - `Active 94` (1 dentro): `2020:(9056,720)` (compuerta móvil activada por `switch 2`, ver §8).
- **Estados y movimiento:**
  - `Active 92` y `Active 93`: fijos (`Active 93` se destruye en A2 #220 o #223).
  - `Active 94`: cuando bandera 1 está **on** y `A < 42`, cada tick suma `A += 1` y mueve `x −= 2` (se desplaza **84 px a la izquierda** en 42 ticks; A2 #222).
- **Efecto en el jugador (A2 #2789–#2798):**
  - `Active 92`: daña (`R = 1`) al tocar `Player_SensorBottomBig` (#2797) o `Player_CharacterSensor` (#2798).
  - `Active 93`: daña (`R = 1`) al tocar `Player_SensorBottomBig` (#2789–#2790).
  - `Active 94`: daña (`R = 1`) al tocar `Player_CharacterSensor` (#2791–#2792).
- **Defectos en A2:**
  - Eventos duplicados exactos: #2789/#2790 (`Active 93`), #2791/#2792 (`Active 94`) y #2794/#2795 (reset de `Active 94`). Una sola regla por objeto.
  - Los tres ponen **bandera 2** on al dañar y bandera 2 off cuando `L == 1` (#2789–#2798), pero la bandera 2 no se lee en ningún evento de `ev18.txt` (probable error de copia desde `Active 25`, que usa bandera 0 para desactivar solidez).
- **Base reutilizable:** `port/engine/simulation/objects/gimmicks/spikes.gd` + `solid_object.gd` (`Active 94` con desplazamiento horizontal).

### 7.4 Decorado de fondo de casino (`Active 109`)
- **Posiciones en A2** (3 dentro, `L3`, 4 imágenes): `2577:(5389,774,L3)`, `2578:(6438,1495,L3)`, `2605:(13362,598,L3)` (situados exactamente sobre las 3 máquinas tragaperras de A2).
- **Comportamiento:** únicamente se envía al fondo de su capa (`code=58`) cada tick dentro de A2 #228. Sin colisión, daño ni sonido.

---

## 8. Interruptores de anillo gigante en A2 (`switch 2`, `activespecialring`, `activespecialring 2`, `activespecialring 3`, `Softlock sensor`)

Exclusivos del **Acto 2** (no existen en A1). Controlan el acceso al anillo gigante `Active 28` en `(8256, 370)`.

### Posiciones en Acto 2
Todos dentro del frame, en `L1`:
- `switch 2` (2 dentro, 3 imágenes): `2018:(8830,702,L1)` (sobre `activespecialring`), `2021:(9200,700,L1)` (sobre `activespecialring 2`).
- `activespecialring` (1 dentro, marcador del botón 1): `1365:(8831,669,L1)`.
- `activespecialring 2` (1 dentro, marcador del botón 2): `1363:(9202,689,L1)`.
- `activespecialring 3` (1 dentro, techo rompible visual): `1364:(8697,446,L1)`.
- `Softlock sensor` (1 dentro, protección junto a `Active 93`): `2522:(8215,326,L1)`.

### Estados y variables
- `switch 2`: bandera 1 off = sin pisar (`animation(0)`), bandera 1 on = pisado (`animation(1)`).
- `activespecialring` / `activespecialring 2` / `Softlock sensor`: sin variables; actúan como disparadores de un solo uso y se destruyen al activarse.
- `Active 93` y `Active 94`: ver §7.3.

### Qué lo activa y secuencia tick a tick
1. **Botón `switch 2` (A2 #214–#219):**
   - Si `L == 1` y `Player_SensorSlopes` toca `switch 2`: pone bandera 1 **on**, cambia a `animation(1)` y reproduce `Blip` una vez (`code=-7`, A2 #214, #218–#219).
   - Cuando `Player_SensorSlopes` deja de tocar `switch 2`: pone bandera 1 **off** y vuelve a `animation(0)` (A2 #215–#217).
2. **Interruptor 1 (`switch 2` con bandera 1 on solapando `activespecialring`, una vez, A2 #220):**
   - Destruye `activespecialring`, reproduce `S3K_8F` y **destruye `Active 93`** (abre el paso vertical en `x = 8214`).
3. **Interruptor 2 (`switch 2` con bandera 1 on solapando `activespecialring 2`, una vez, A2 #221–#222):**
   - Reproduce `S3K_8F`, destruye `activespecialring 2` y pone **`Active 94` bandera 1 on** (desliza `Active 94` 84 px a la izquierda a `−2 px/tick` durante 42 ticks).
4. **Protección contra bloqueo (`Softlock sensor`, A2 #223):**
   - Si todavía existe `activespecialring 2` (`code=-32 [> 0]`) y `Player` toca `Softlock sensor`: destruye `Softlock sensor` y destruye `Active 93` (evita quedarse encerrado tras `Active 93`).
5. **Efecto de techo (`activespecialring 3`, una vez, A2 #224):**
   - Si `vy < −6` y `Player_SensorTopBig` toca `activespecialring 3`: reproduce `39lo` y crea 9 escombros en coordenadas fijas del frame: `smashgrey` en `(8682,456)` ×3, `(8698,470)`, `(8715,453)` y `smashblue` en `(8683,470)`, `(8699,457)`, `(8714,468)`, `(8732,454)` (caen con la física `Q67` de §3). No destruye `activespecialring 3` ni cambia la velocidad del jugador.

### Efecto en el jugador
- Ninguno directo sobre velocidad o daño; los interruptores abren el paso eliminando `Active 93` o desplazando `Active 94`.

### Defectos en Acto 2
- **Defecto en A2 #216–#217:** evento duplicado exacto (`switch 2` bandera 1 off → `animation(0)`). Una sola regla.

### Sonido y dibujo
- Sonidos: `Blip` al pisar `switch 2` (A2 #218, ya existe en `audio.json`); `S3K_8F` al activar cada compuerta (A2 #220–#221, **falta extraer** en `audio.json`); `39lo` en `activespecialring 3` (A2 #224, ya existe en `audio.json`).
- Dibujo: capa `L1`. `switch 2` alterna `animation(0)` / `animation(1)` (3 imágenes). `activespecialring` 1–3 y `Softlock sensor` son sensores (visibilidad inicial **SIN CONFIRMAR**).

### Base reutilizable
- `port/engine/simulation/objects/zone_object.gd` (`switch 2`, mismo interruptor ya documentado en Desert Dash) + `solid_object.gd` para `Active 93`/`Active 94`.
