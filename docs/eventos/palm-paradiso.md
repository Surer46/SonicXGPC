# Palm Paradiso: guía de los dos actos (T443 / A453)

Acto 1 = frame 17 del `.mfa` (2993 eventos). Acto 2 = frame 18 (2948 eventos). `A1 #n` / `A2 #n` es el número de evento del volcado de ese acto (`.scratch/pa/ev17.txt` y `ev18.txt`). Los conteos salen de `frame17.json` y `frame18.json` como `total (dentro del frame)`. El detalle de cada familia y de los jefes va en otra guía.

## Cómo leer los datos

- Unidades: posiciones en píxeles del frame (`0 ≤ x ≤ ancho`, `0 ≤ y ≤ alto`). Los sumandos por evento son px/tick exactos.
- Banderas de objeto: condiciones `-25` (on) / `-24` (off), acciones `35` (on) / `36` (off). «Letra» (`A`, `B`…) = variable alterable.
- Variables del jugador: `vx`/`vy` = `Player_MovementValues` B y G; en suelo = L = 1; estado = M (0 normal, 1 bloqueo de tragaperras, 6 rodar, 41 colgado); daño = R (1 golpe); ataque/bola = Z = 1; animación = `Player_Others` Y; personaje = `G(1:B)` (0 Sonic, 1 Tails, 2 Knuckles); acto = `EvenMoreValues!` H.

## 1. Datos por acto

| Dato | Acto 1 | Acto 2 | Eventos / fuente |
|---|---|---|---|
| Tamaño del frame | 20000 × 2000 | 16500 × 2000 | `frame17/18.json` |
| Color de fondo | (123, 123, 192) | (123, 123, 192) | `frame17/18.json` |
| Inicio de Sonic y Tails | (336, 821) | (315, 823) | marcador + 16 px: A1 #574–#575; A2 #414–#415 |
| Inicio de Knuckles | (360, 821) | (344, 824) | marcador + 16 px: A1 #576; A2 #416 |
| Agua (`Master_Level` B) | 2500 (borra agua si A = 0) | 2500 (borra agua si A = 0) | A1 #4, #497; A2 #4, #337 |
| Límite de cámara | todo el frame (ancho − 1, alto − 1) | igual | A1 #500; A2 #340 |
| Cámara de jefe: activación / mínimo | x 16563 / 16832 (y ≈ 1640) | x 14783 / 15052 (y ≈ 848) | `Activate boss camera` / `… min`; A1 #2404–#2410; A2 #2245–#2251 |
| Postes (`Lamp Post`) | 4 (3 dentro: (11469, 568), (16351, 1656), (19715, 1377)) | 3 (1 dentro: (14571, 864); (19715, 1377) fuera) | `frame17/18.json` (más 1 plantilla en (−139, −71)) |
| Anillos sueltos (`Object_Ring`) | 263 (253 dentro) | 328 (318 dentro) | `frame17/18.json` |
| Monitores de 10 anillos | 11 (8 dentro) | 15 (12 dentro) | `frame17/18.json` |
| Anillos gigantes (`Active 28`) | 3 (3 dentro): (5383, 384), (6975, 1323), (8917, 1623); ids 24–26 | 3 (2 dentro): (5377, −56), (3844, 1799), (8256, 370); ids 27–29 | A1 #2383–#2391; A2 #2224–#2232 |
| Música de acto | `Palm Paradiso Act 1` (vol. 90) | `Palm Paradiso Act 2` (vol. 100) | A1 #2281; A2 #2121 |
| Música de jefe | Sub-jefe `Fang Boss 2` (vol. 95); final `boss` (vol. 60/70) | Final `boss` (vol. 60/70) | A1 #234, #2285, #2412; A2 #2125, #2253 |
| Sub-jefe | Serpiente (`Snakehead!`, 5 golpes, `AltVal C = 5`). Arena en `fangstart` (11781, 516) / `fangboss` (11980, 522); persecución `snakechase*` | Ninguno | A1 #215–#292, #296–#415 |
| Jefe final (Eggman) | `Active 64` en (16836, 1374), 6 golpes (`AltVal O = 6`): garra `Active 87` que destruye `bossblock*` | `Active 64` en (15050, 548), 8 golpes (`AltVal O = 8`): lanzallamas, `burntree1/2`, `palmbossvalues` | A1 #2413–#2478; A2 #2254–#2425 |
| Fin de acto | Letrero `Active 41` (`I == 1` y `H == 1`), `Force score tally`, bonos y `next frame` | `Active 41` exige `H == 1` (muerto en A2); bonos y `next frame` | A1 #2481, #2518, #2574; A2 #2429, #2520 |

- Otros saltos de frame: pausa/salir `frame(32)` (A1 #30, A2 #27), tiempo de muerte `frame(0)` (A1 #954, A2 #794), game over `frame(2)` (A1 #2396, A2 #2237).
- **Falta extraer** (no aparecen en `port/assets/audio/audio.json`): `Palm Paradiso Act 1`, `Palm Paradiso Act 2`, `Coconut`, `Leaves rustling`, `Water gush`, `S2_26`, `S3K_77`, `S3K_88`, `S3K_8F` (A2), `S3K_B7`, `Gotcha!` (A2), más referencias de frecuencia heredadas (`Music_TestLevel`, `Music_SuperSonic`, `sk_robotnik1`).
- Cápsula (`Active 43`–`47`): colocada en ambos actos (A1 en x ≈ 17207, A2 en x ≈ 15394); **SIN CONFIRMAR** si el Acto 2 cierra por cápsula o por el jefe.
- `Secret Sensor` está en `(2007, −440)` (fuera del frame) en ambos actos (A1 #2593, A2 #2539).

## 2. Mecánica propia de la zona

No hay mecánica ambiental global (ni agua jugable, ni cambio de gravedad, ni oscuridad, ni vehículo): `Master_Level B` se fija 500 px por debajo del frame y `General_Water*` se destruyen si `A == 0` (A1 #4, #497; A2 #4, #337). Las mecánicas propias que alteran al jugador son de objeto:

- **Tragaperras de casino (`casinofloorstart`, `casinowalls`, `casinovalues`, `slot1`–`3`):** al pisar `casinofloorstart` con `L == 1` y `casinovalues A == 0` (A1 #100; A2 #99), fija `A = 1`, centra al jugador en `X(casinofloorstart)`, detiene su control, fija `M = 1`, `vx = 0`, `vy = 0`, acelera su animación a 15 y suma `C += 1`/tick (A1 #102–#103; A2 #101–#102). En `C > 50` sortea `F = Random(160) + 1` (A1 #107; A2 #106); los rodillos paran en `C > 60, 100, 140` (sonido `S3K_B7` cada 350 ms, A1 #141; A2 #140) y se crean `CasinoRing` (+1 anillo) o `casinolose` (−1 anillo, hasta −100 con triple Eggman y sonido `S2_26`) cada 80 ms desde `casinorewardspawn`/`… 2` (A1 #129–#146; A2 #128–#145). Al acabar (`E == 0`), pone `A = −30`, `C = 0`, abre `casinofloorstart` (bandera 0 on) y devuelve el control (A1 #147, #151, #211; A2 #146, #150, #210).
- **Globos (`Balloon`, `Balloon 3`, `makeballoon egg`):** oscilan verticalmente (`y0 ± cos(K) × 3`, `K += 2 mod 360`; A1 #83–#84; A2 #82–#83). Los normales (`C != 6`) estallan (`S3K_77`, `balloon poof`) y rebotan al jugador con `vy = −6` (A1 #85–#86; A2 #84–#85); los marcados con `makeballoon egg` (`C = 6`, anim. 5) dañan con `R = 1` (A1 #87–#88, #92, #94; A2 #86–#87, #91, #93).
- **Géiseres (`Gushing water`):** ocultos hasta que el jugador los toca; bajan 300 px, se muestran, suenan `Water gush` y suben con `B = −12` (+0.3/tick) hasta caer fuera de pantalla (A1 #2866–#2871; A2 #2827–#2832). Si el jugador los toca siendo visibles con `B > −10`, lanzan hacia arriba: `L = 0`, `vy = −10`, `M = 0`, `Y = 112` (A1 #2872; A2 #2833).
- **Barra deslizante (`Active 60` + `EnemyHang 2`):** `EnemyHang 2` engancha al jugador en estado `M = 41` (sonido `25`, A1 #1625–#1627; A2 #1465–#1467) y `Active 60` lo arrastra en X con su `vx` previa entre los topes `Active 80` y `Active 81` (A1 #2816–#2825; A2 #2760–#2769).

## 3. Fondo y parallax

Factor horizontal = `D` (`1` = pegado al nivel), factor vertical = `E`, desplazamiento propio por tick = `G` (A1 #492; A2 #332).

**Acto 1** (A1 #492):

| Pieza `Level_Parallax_Piece` | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| D (E = 1) | 0.96 (G −0.05) | 0.85 | 0.75 | 0.97 | 0.98 | 0.95 | 0.92 (G −0.1) | 0.92 | 0.89 | 0.80 | 0.97 |

Interior A1: `hp1.2` D = 0.70, E = 0.70; `hp1.4` D = 0.85, E = 0.85.

**Acto 2** (A2 #332):

| Pieza `Level_Parallax_Piece` | 0 | 3 | 4 | 6 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|
| D (E = 1) | 0.96 (G −0.05) | 0.97 | 0.98 | 0.92 (G −0.1) | 0.95 | 0.90 | 0.80 |

Interior A2: `hp1.2` D = 0.70, E = 0.70; `hp1.4` D = 0.85, E = 0.85.

**Cambio exterior ↔ interior:**
- Al bajar de `Y > 1500` (una vez al entrar en el bucle, `code=-2`), fija `background = 1` (A1 #2661; A2 #2607).
- Tocar `outside` pone `background = 0` y tocar `inside` pone `background = 1` (A1 #2668–#2669; A2 #2614–#2615), pero **todas** las instancias de `outside` (4) e `inside` (3) están fuera del frame en ambos actos.
- Con `background == 0` muestra piezas exteriores (`0, 1, 2, 4, 5, 6, 15, 16` en A1; `0, 4, 6, 15, 16` en A2) y oculta `hp1.2`/`hp1.4`; con `background == 1` invierte (A1 #2665–#2666; A2 #2611–#2612). Las piezas `3, 7–10` (A1) y `3, 10–12` (A2) no cambian de visibilidad, y `15`/`16` están en el frame pero sin inicializar en #492/#332.

## 4. Familias de objetos

Conteos: `total (dentro del frame)`.

| Familia / mecánica | Objetos que la forman | A1 | A2 | Eventos | ¿Ya portado / parecido? |
|---|---|---|---|---|---|
| Tragaperras de casino | `casinofloorstart`, `casinowalls`, `casinovalues`, `slot1`–`3`, `CasinoRing`, `casinolose`, `casinorewardspawn`/`2` | 3+3+1+9+1+1+2 (3+3+0+9+1+1+0) | 3+3+1+9+2+2+2 (3+3+0+9+1+1+0) | A1 #99–#212; A2 #98–#211 | Nuevo |
| Globos (rebote / Eggman) | `Balloon`, `Balloon 2`–`4`, `makeballoon egg`, `balloon poof` | 20+20+11+11+5+2 (67+1) | 18+18+12+12+7+2 (67+1) | A1 #83–#96; A2 #82–#95 | Nuevo |
| Bloques rompibles | `smashtop`, `smashbottom`, `smashsensor`, `smashblue`, `smashgrey` | 21+21+2+2+2 (40+6) | 46+46+2+2+2 (90+6) | A1 #420–#433; A2 #262–#275 | Parecido a `port/engine/simulation/objects/gimmicks/knux_rock.gd` (y rompible rodando) |
| Géiser de agua | `Gushing water` | 6 (6) | 4 (4) | A1 #2866–#2872; A2 #2827–#2833 | Parecido a `port/engine/simulation/objects/gimmicks/spring.gd` |
| Barra colgante deslizante | `Active 60`, `Active 80`, `Active 81`, `EnemyHang 2` | 5+5+5+1 (16) | 6+6+5+2 (16) | A1 #1625–#1627, #2816–#2837; A2 #1465–#1467, #2760–#2782 | Parecido a `port/levels/peak_panic/act_2/objects/swing.gd` (colgado `M = 41`) |
| Peligro oscilante vertical | `Active 25`, `Active 68`, `Active 71` | 4+4+4 (12) | 3+3+3 (9) | A1 #2839–#2843; A2 #2784–#2788 | Parecido a `port/levels/peak_panic/act_1/objects/oscillating_spikes.gd` |
| Obstáculos de pincho / pared (A2) | `Active 72`, `Active 85`, `Active 8`, `Active 92`–`94`, `Active 109` | `Active 72`: 2 (2), resto 0/sin ev. | 4+7+6+2+2+1+3 (25) | A2 #227–#235, #2789–#2798 | `Active 72`: `oscillating_spikes.gd`; `Active 8`: `anglethroughground` en `wood-works-objetos.md` (§3); `Active 85/92–94`: `gimmicks/spikes.gd` |
| Interruptores anillo gigante (A2) | `switch 2`, `activespecialring`/`2`/`3`, `Softlock sensor` | 0 | 2+1+1+1+1 (6) | A2 #214–#224 | Parecido a `switch 2` (Desert Dash) + `Active 93`/`94` (muro/puerta) |
| Badnik palmera / coco | `Active 12`, `Active object 13`, `Active 13` | 6+6+2 (13) | 7+6+2 (14) | A1 #2149–#2173; A2 #1989–#2013 | Nuevo |
| Badnik gusano orbitante | `bodypiece`, `bodypiece0`–`5`, `bodypiecedie`, `focus`, `smokemask` | 3+6+2+1+2 (6) | 4+6+2+1+2 (7) | A1 #2090–#2114; A2 #1930–#1954 | Nuevo |
| Badnik avispa | `Robo-wasp`, `Waspbullet` | 9+2 (10) | 7+2 (8) | A1 #2059–#2087; A2 #1899–#1927 | Parecido a `port/engine/simulation/objects/badniks/buzzbomber.gd` + `badnik_projectile.gd` |
| Cangrejo fuego/hielo | `Active object 4`, `crabfire`, `crabice` | 6+3+3 (7) | 8+3+3 (9) | A1 #2117–#2146; A2 #1957–#1986 | Ya portado: `port/engine/simulation/objects/badniks/fire_ice_crab.gd` |
| Badnik pez / cocodrilo / volador (fuera) | `FishSpawn`/`kill`/`Active object 28`/`flyfire`, `crocodile`, `Fly bot`/`Active object 27` | 0 activos dentro | 0 activos dentro | A1 #1858–#1916, #2026–#2040; A2 #1698–#1756, #1866–#1880 | Contenido heredado fuera del frame (no portar en esta zona) |
| Colgadores y cuerdas (fuera) | `hanger*`, `polehanger*`, `handle*`, `robotresortvalues*`, `ropeplatform*` | 0 dentro (salvo plantillas) | 0 dentro | A1 #2707–#2801; A2 #2653–#2747 | Heredados de Robotic Resort; todas sus instancias están fuera del frame |
| Decorado / bloques sin eventos | `sonicspinhead`, `tailsspinhead`/`2`, `Active object 1`/`2`, `Active 86/90–102` (A1), `Active 91/95–108/110` (A2) | 33+8+16 (54) | 39+10+29 (78) | sin eventos directos | **SIN CONFIRMAR** si usan calificadores de terreno/decorado (revisar en extracción) |
| Sub-jefe Serpiente + persecución (A1) | `Snakehead!`, `Active 77/78/83/84`, `snakemask*`, `snakechase*`, `chasetail*`, `stopsnakes!`, `wormexplode*`, `bossmash*` | presente | 0 | A1 #214–#415 | Nuevo (ver guía de jefes) |
| Jefe final A1 (garra + bloques) | `Active 64`, `Active 87`–`89`, `chain1`–`5`, `bossblock1`–`3`, `bossfire*`, `FireL`/`R`, `Force score tally*` | presente | — | A1 #2413–#2478, #2517–#2519 | Nuevo (ver guía de jefes) |
| Jefe final A2 (lanzallamas + palmeras) | `Active 64`, `palmbossvalues`, `burntree1`/`2`, `treefire1`/`2`, `fireball`/`2`, `firespin`, `bossfire*`, `Active 86/88/89/90` | — | presente | A2 #2254–#2425 | Nuevo (ver guía de jefes) |

- Restos heredados fuera del frame sin uso en juego: `collapsebridge`, `Spike`, `d1`/`d2` (A1 #2672–#2681, A2 #2618–#2627), `PlatformFall 2`, `Active object 19` (A1 #2043–#2056, A2 #1883–#1896). `ZoneSkipDebug` y tecla 53 (`Knuckles Climb 2`, A1 #417, A2 #259) / tecla 80 (A2 #287) son código de prueba que no se porta.

## 5. Defectos del original (regla 11b)

| # | Acto | Dónde | Defecto | Corrección propuesta |
|---|---|---|---|---|
| 1 | 2 | A2 #2429 | El letrero `Active 41` exige `EvenMoreValues! H == 1` en el Acto 2: evento muerto. | Cerrar Acto 2 por cápsula o jefe sin exigir `H == 1`. Orquestador. |
| 2 | 2 | `Lamp Post` (19715, 1377) | Poste fuera del ancho del frame (16500 px), copiado de A1. | Omitir esa instancia en A2. Obvia. |
| 3 | 2 | `Active 28` (5377, −56) | Anillo gigante por encima del frame (y marcadores `Active 31`/`33` fuera en ambos actos). | Zuy: recolocar u omitir. |
| 4 | 1, 2 | `Secret Sensor` (2007, −440) | Sensor secreto por encima del frame en ambos actos (A1 #2593, A2 #2539). | Zuy: omitir o recolocar. |
| 5 | 1, 2 | `outside`, `inside`; A1 #2665–#2669; A2 #2611–#2615 | Todas las instancias de `outside` e `inside` están fuera del frame; `Y > 1500` activa `background = 1` una vez sin vuelta atrás, y las piezas `3, 7–10` (A1) / `3, 10–12` (A2) no se ocultan mientras `15`/`16` se alternan sin inicializarse en #492/#332. | Revisar en mapa si la zona usa fondo interior y unificar visibilidad. Zuy. |
| 6 | 1 | A1 #5–#6 | Escriben `casinovalues Z = 1` cuando `G(1:B) == 0` (con Super 0 y 1), pero `Z` no se lee en ningún evento y no existe en A2. | No portar (código muerto). Obvia. |
| 7 | 2 | A2 #2279 vs #2289/#2337 | En el primer ciclo del jefe A2, `palmbossvalues C` se sortea con `Random(2)` (0 o 1), dejando inalcanzable la rama `C == 2` (#2289–#2290) hasta el segundo ciclo (#2337 usa `Random(3)`). | Usar `Random(3)` desde el primer ciclo o mantener fiel si Zuy lo prefiere. |
| 8 | 2 | A2 #216–#217, #2789–#2795 | Eventos duplicados exactos: `switch 2` off (`#216`/`#217`), daño de `Active 93` (`#2789`/`#2790`), `Active 94` (`#2791`/`#2792`) y reset de `Active 94` (`#2794`/`#2795`). | Una sola regla por objeto. Obvia. |
| 9 | 1, 2 | `hanger*`, `ropeplatform*`, `FishSpawn`, `crocodile`, `Fly bot`, `collapsebridge`, `Spike`, `Active object 19` | Tienen grupos de eventos completos pero 0 instancias activas dentro del frame en ambos actos. | No portar en esta zona. Orquestador. |
| 10 | 1, 2 | A1 #4, #497; A2 #4, #337 | `Master_Level B = alto + 500` y borra el agua si `A == 0`, aunque conserva los eventos de ahogo (A1 #2249–#2274; A2 #2089–#2114). | Zona sin agua; omitir nivel de agua. Obvia. |
| 11 | 1 | `Active 72` (2 dentro); `Active 8` (1 dentro) | Existen en `frame17.json` pero solo tienen eventos en A2 (`A2 #227–#235`). | Revisar en mapa si en A1 son decorado o faltan eventos. Zuy. |
| 12 | 1, 2 | A1 #2481 | La creación del letrero en A1 detiene `Fang Boss 2` (aunque el sub-jefe ya la detuvo en A1 #236); en A2 #2429 no existe esa acción. | Parar música de sub-jefe al vencerlo (ya en A1 #236). Obvia. |
