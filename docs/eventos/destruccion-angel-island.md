# Guion técnico: The Destruction of Angel Island (frame 53 de la completa y frame «Untitled» de la demo de 2007)

Extracción y documentación para la escena posterior a **Final Fall Act 2**. Esta tarea solo extrae y
documenta; la escena se construye después.

## 0. Fuentes y método

| Versión | Fuente | Identificación |
|---|---|---|
| Completa | `SonicXGClassic-compressed 16by9ONLY.mfa` | frame índice `53`, `handle 54`, «The Destruction of Angel Island», `640 × 480`, 7 capas |
| Demo 2007 | `Sonic XG (Demo 1)/Sonic XG DEMO 1.exe` (runtime Multimedia Fusion 2) | primer frame «Untitled», índice `10` (objetos «Death egg», «Death egg 2», «Sonic 3 Boss Explosion», 31 instancias) |
| Vídeo de la demo | `YTSave.to_YouTube_Media__TJKXUNocBo_..._720p.mp4`, segundos 728–744 | 5 fotogramas extraídos con `ffmpeg` (ver §7) |

Método: los dos binarios se leyeron en modo solo lectura. La completa se documenta con su escena
exportada (`escena.json`: objetos, animaciones, imágenes e instancias) y el volcado de sus eventos
(`EventEntry` de `mfa_reader.py`). La demo se documenta con el lector de runtime (`demo_reader.py`):
tabla PAME, objetos, instancias y eventos `ER>>` (que resultan ser el mismo formato `Evts` del `.mfa`,
con cabecera y terminador propios).

> **Unidades.** La completa corre a 60 FPS (`framerate = 60` en la cabecera de la app). Los `Timer` y
> «Every N ms» del original son tiempo real en milisegundos; a 60 ticks/s, `ms × 60 / 1000` ticks.
> En la demo el framerate del runtime no se decodificó: se asume 60 Hz para los periodos «Every»
> (marcado como hipótesis).

> **Notación de eventos.** `#n` es el índice del evento en el volcado. Los códigos se escriben tal
> cual salen del lector (`ot`, `code`) y la interpretación va marcada con *(hipótesis)* cuando no está
> confirmada en `mfa_reader.py`.

---

## 1. La completa: reparto del frame 53

`FrameSummary`: `640 × 480`, fondo blanco `(255,255,255)`, 7 capas `Layer 1..7`. 29 objetos,
52 instancias.

### 1.1 Objetos que intervienen

| Handle | Nombre | Rol deducido | Tinta | Imágenes / animación | Instancia `(x, y)` capa |
|---:|---|---|---|---|---|
| `5476` | `Active 9` | **Resplandor/explosión grande que crece** hasta cubrir la pantalla | ADD (`9`) | 38 imágenes: `8898` (105×10) … `8940` (430×10) … `8957` (3360×40) … `8966`–`8972` y `8979`–`8987` (3360×240). `anim[0]` vel 50, bucle | `(-76, 28)` capa 5 |
| `5479` | `Active 8` | **Death Egg**: se mueve por trayectoria tipo 5 (nodo `(+87, +50)`, longitud 100, sin bucle) a vel 1 (100 px en 800 ticks ≈ 13,33 s); dispara fragmentos (`#34`) y estalla al acabar la trayectoria (`#9`) | normal | 4 imágenes 95×95: `9661, 9690, 9697, 9694`. `anim[0]` vel 10, bucle (retorno 1) | `(49, 49)` capa 3 |
| `5473` | `Active 11` | **Fragmentos** disparados por el Death Egg (`#34`); 32 cuadros pequeños | normal | 32 imágenes `9758`–`9789` (11–14 px). `anim[0]` vel 100, sin bucle | `(46, -109)` capa 3 |
| `5475` | `Active 10` | Chispa pequeña creada al apagarse `Active 11` (`#36`); se destruye al acabar (`#37`) | normal | 8 imágenes 30×30 `9750`–`9757`. `anim[0]` vel 20, bucle | `(0, 0)` capa 3 |
| `1040` | `Active 81` | **Fuego** creado sobre `Active 8` cada 250 ms (`#41`), se destruye al acabar (`#42`) | ADD (`9`) | 9 imágenes `5562, 5566, 5567, 5576`–`5580, 1857` (19×19 … 1×1). `anim[4]` vel 50, sin bucle | `(-124, -48)` capa 3 |
| `5471` | `Active 3` | **Explosión de 150×150** creada cuando el Death Egg llega al final de su trayectoria (`#9`) | ADD (`9`) | 5 imágenes 150×150 `9704, 9706`–`9709`. `anim[0]` vel 60, sin bucle | `(2, 1)` capa 0 |
| `5468` | `Effects_Explosion 2` | Explosión pequeña con humo pegada al Tornado (`#25–#26`) | normal (`10`) | 4 imágenes `78, 187, 312, 193` (16×16 … 31×32). `anim[4]` vel 5, bucle | `(-98, -116)` capa 3 |
| `5480` | `Active 4` | **Tornado** (avioneta): trayectoria tipo 5 (nodos `(+44, 0)` y `(+194, +32)`, longitudes 44 y 196, sin bucle). Ver §5.1 | normal | `anim[0]` = `9797` (14×11), `anim[1]` = `4141` (14×11) | `(207, 124)` capa 3 |
| `5481` | `Active 5` | **Isla flotante central** (mismo tamaño que `deb5` en la demo); sube 1 px cada 2,2 s (`#19`) | normal | 1 imagen `9653` (111×108) | `(193, 140)` capa 3 |
| `5478` | `Active` | **Isla flotante** (mismo tamaño que `deb1` en la demo); sube 1 px cada 2,0 s (`#18`) | normal | 1 imagen `9650` (110×72) | `(115, 172)` capa 3 |
| `5474` | `Active 6` | **Isla flotante** (mismo tamaño que `deb3` en la demo); sube 1 px cada 2,4 s (`#20`) | normal | 1 imagen `9656` (87×57) | `(271, 204)` capa 3 |
| `5472` | `Active 7` | **Isla flotante** (mismo tamaño que `deb2` en la demo); sube 1 px cada 2,6 s (`#21`) | normal | 1 imagen `9657` (87×52) | `(184, 215)` capa 3 |
| `5469` | `Active 2` | **Isla flotante** (mismo tamaño que `deb4` en la demo); sube 1 px cada 2,8 s (`#22`) | normal | 1 imagen `9699` (104×69) | `(296, 115)` capa 3 |
| `5484` | `Active 13` | Disparador invisible `32×250` con el que choca el Tornado y que lo destruye (`#69`) | normal | 1 imagen `1198` (32×250) | `(457, 165)` capa 3 |
| `844` | `Active 12` | **«PRESS P TO SKIP»** | normal | `4205` (122×8), `9749` (123×8). `anim[0]` vel 4, bucle | `(17, 211)` capa 4 |
| `5477` | `Fade In 2` | **Fundido a negro final**: se crea en `#45` con transición de entrada `CCTrans.dll Fade 450 ms` | normal | 1 imagen `9003` (427×263) | `(-23, -324)` capa 6 (plantilla) |
| `5470` | `Fade Out 2` | Fundido inicial; se destruye en `#5` con transición de salida `Fade 500 ms` | normal | 1 imagen `8182` (427×263) | `(0, 0)` capa 6 |
| `5464/5465/5466` | `Active object 1/2/3` | **Panorama de las islas**: tiras de `1280×99` (imagen `2275`) que cubren el fondo | normal | `2275` (1280×99) c/u | 6 inst: `(320,144)`, `(319,90)`, `(320,42)`, `(960,144)`, `(959,90)`, `(960,42)` capa 1 |
| `5467` | `Level_Parallax_Piece0` (`KcBoxB`) | pieza de parallax de 30×26 (imagen `9642`) | normal | `9642` | `(0, -9)` capa 0 |
| `5482/5483` | `Perspective`, `Perspective 3` (`Perspective`) | efectos de perspectiva de pantalla; `#66–#67` destruyen uno u otro según `GlobalVal(29:AD)` | — | sin dibujo | `(-1, 0)` y `(0, 0)` capa 2 |
| `8` | `Ini` (`kcini`) | lee `./Data.sk` (`#1–#3`) | — | sin dibujo | `(-200, -48)` capa 1 |
| `13/16/18` | `Window Control`, `Discord Rich Presence`, `Text Blitter` | extensiones de sistema (`#71–#74` Discord) | — | sin dibujo | `(-176,-8)`, `(-72,-56)`, `(-376,336)` capa 3 |

### 1.2 Movimientos iniciales

En MMF2, la velocidad de un movimiento `v` equivale a `v / 8` píxeles por tick a 60 Hz.
Las trayectorias (movimiento tipo `5`) de la completa son:

| Objeto | Movimiento | Nodos `(dx, dy)` | Longitudes | Bucle | Velocidad y duración |
|---|---|---|---|---|---|
| `Active 8` (Death Egg) | Trayectoria (tipo 5) | 1 nodo: `(+87, +50)` | `100` px | no | Empieza en `#5` a vel `1` (`0,125` px/tick): `100 / 0,125 = 800` ticks (`13,33` s), que cuadra con `Timer >= 13250` ms (`795` ticks). |
| `Active 4` (Tornado) | Trayectoria (tipo 5) | 2 nodos: `(+44, 0)` y `(+194, +32)` | `44` y `196` px | no | Parado en `#5` (`code=4`) en `(207, 124)`; en `#11` (`5 s`) sale a vel `8` (`1` px/tick); en el nodo 1 (`#10`, `x = 251`) baja a vel `5` (`0,625` px/tick). |

Las 5 islas (`Active`, `Active 5`, `Active 6`, `Active 7`, `Active 2`) no usan movimiento de
trayectoria: suben `1` px por evento periódico (`#18–#22`). El panorama de cielo (`Active object 1/2/3`)
recibe velocidad `40 / 30 / 20` cada tick en `#8` (`code=6`).

---

## 2. La completa: línea de tiempo (60 Hz)

Conversión: `t = ms × 60 / 1000`.

| Tiempo | ms | Eventos | Qué ocurre |
|---:|---:|---|---|
| `t = 0` | 0 | `#1–#3` | `Ini` abre `./Data.sk`; `GlobalVal(29:AD)` = 0 o 1 según `stats/aspect` (aspecto de pantalla). |
| `t = 0` | 0 | `#5` (Start of Frame) | Se detiene la música (`Sound code=1`); `Fade Out 2`: transición y destrucción; `Active 4` (Tornado) se **para** (`[2, 4]`); se **activan** los grupos `4` y `5` (`[-1, 6]`); se oculta `Active 12`; se destruyen `Active 9`, `Active 81`, `Active 3` y `Effects_Explosion 2`; `Active 8` (Death Egg) fija **velocidad `1`** (`[2, 6]`, `0,125` px/tick); `Active object 2` `code=39 [10]` y `Active object 3` `code=39 [54]`. |
| `t = 0` | 0 | `#8` (Always, `Special -1`) | `Active object 1/2/3` (panorama) fijan velocidad `[2, 6]` = `40 / 30 / 20` cada tick. |
| `t = 0` | 0 | `#12` (Start of Frame) | Suena **`boom`** (handle `169`), volumen `40`. |
| `t = 0` | 0 | `#13–#15` | `GlobalVal(1:B)` = 0/1/2 (Sonic/Tails/Knuckles) → animación del Tornado `0`, `1`, `0`. |
| `t = 0` | 0 | `#66–#67` | `AD == 1` destruye `Perspective 3`; `AD == 0` destruye `Perspective`. |
| cada 2,0 s | cada 2000 | `#18` (Grupo 1) | `Active` (isla): `Y -= 1`. **Sin condición de parada**: las 5 islas (`#18–#22`) suben continuamente hasta el final de la escena (`#17–#23` no tienen evento que desactive el grupo 1). |
| cada 2,2 s | cada 2200 | `#19` (Grupo 1) | `Active 5` (isla central): `Y -= 1`. |
| cada 2,4 s | cada 2400 | `#20` (Grupo 1) | `Active 6` (isla): `Y -= 1`. |
| `t = 150` | 2500 | `#6` | Se muestra `Active 12` («PRESS P TO SKIP»). |
| cada 2,6 s | cada 2600 | `#21` (Grupo 1) | `Active 7` (isla): `Y -= 1`. |
| cada 2,8 s | cada 2800 | `#22` (Grupo 1) | `Active 2` (isla): `Y -= 1`. |
| `t = 300` | 5000 | `#11` | `Active 4` (Tornado) arranca su trayectoria fijando **velocidad `8`** (`[2, 6]`, `1` px/tick). |
| `t ≈ 344` | ~5733 | `#10` (`[2, -20]`) | El Tornado alcanza el **nodo 1** (`+44, 0`, `x = 251`): baja a **velocidad `5`** (`[2, 6]`, `0,625` px/tick) y **activa el grupo `2`** (`[-1, 6]`). |
| desde `#10` | — | `#25–#26` (grupo 2) | Única explosión sobre el Tornado: suena `boom`; se crea `Effects_Explosion 2` sobre `Active 4`; cada tick escala `0,2` (`code=85 [0.2, 1]`) y se pega a `Active 4 + (0, 4)`. |
| `t = 600` | 10000 | `#7` | Se destruye `Active 12` (se esconde el aviso). |
| `t = 795` | 13250 | `#29` | `Timer >= 13250` y cada 200 ms: suena **`2c`** (`59`). |
| `t = 795` | 13250 | `#34` | `Timer >= 13250` y cada 1000 ms: `Active 8` (Death Egg) **dispara** `Active 11` (fragmentos) con `dir = 286330897`, `speed = 1310720` (20 px/tick en coma fija 16.16) y lo coloca en `Active 8 + (Random(50)-35, Random(50)-35)`. |
| `t = 795` | 13250 | `#41` | `Timer >= 13250` y cada 250 ms: se crea `Active 81` (fuego ADD) en `Active 8 + (Random(50)-35, Random(40)-20)`. |
| `t = 796` | 13260 | `#30` | `Timer >= 13260` + *trigger once*: suena **`34`** (`170`). |
| `t = 796` | 13270 | `#31` | `Timer >= 13270` y **`34` ya no suena** + *trigger once*: suena **`Sound_TeleportFire`** (`2`) y se crea `Active 9` (el resplandor) en `(159, 112)` capa 5. |
| `t ≈ 800` | ~13333 | `#9` (`[2, -21]`) | `Active 8` (Death Egg) llega al **fin de trayectoria** (100 px a `0,125` px/tick): se **desactiva el grupo `5`** (`[-1, 7]`) y se crea `Active 3` (explosión 150×150) sobre `Active 8`. |
| continuo | — | `#35–#38` | `Active 11` (fragmentos): si sale de pantalla se destruye; si su cuadro supera 30, crea `Active 10` y se destruye; `Active 10` se destruye con cuadro > 7 y, con `Special -3 [0,0]`, recibe `code=39 [32]`. |
| continuo | — | `#42` | `Active 81` se destruye con cuadro > 8. |
| `t ≈ 658` | ~10967 | `#69` | Cuando `Active 4` (Tornado) choca con `Active 13` (`x = 457`): se destruye el Tornado, se **desactiva el grupo `2`** (`[-1, 7]`), se oculta (`code=26`) y `code=39 [128]`. |
| `t = 960` | 16000 | `#45` | `Timer >= 16000` y la animación 0 de `Active 9` terminó: se crea `Fade In 2` en la capa 6 (fundido a negro de 450 ms). |
| `t = 1080` | 18000 | `#46` | `Storyboard code=2 [frame(4)]`: salta al frame con **handle `4` = `Peak Panic Act 1`** (índice `11`), destino correcto. |
| — | — | `#47` | Tecla `P`: mismo salto `frame(4)` (`Peak Panic Act 1`, atajo de saltar). |

### 2.1 Audio de la completa

| Evento | Sonido | Handle | Volumen |
|---|---|---:|---|
| `#5` | `Sound code=1` (detener música) | — | — |
| `#12` | `boom` | `169` | `40` |
| `#25` | `boom` | `169` | por defecto |
| `#29` | `2c` | `59` | por defecto |
| `#30` | `34` | `170` | por defecto |
| `#31` | `Sound_TeleportFire` | `2` | por defecto |

No hay música propia de la escena: `#5` detiene la que venía sonando.

---

## 3. La demo de 2007: reparto del frame «Untitled» (índice 10)

`320 × 240`, fondo negro `(0,0,0)`, 31 registros de instancia (todos válidos en `FrameItems`, sin el
falso `oi=21450` que producía leer los registros desplazados 4 bytes). El runtime no guarda nombres
de capa. Los 873 objetos del `FrameItems` son globales; aquí se listan los que usa el frame, ya
decodificados desde `0x4444` (tinta) y `0x4446` (animaciones e imágenes).

Cada registro de `0x3338` ocupa 20 bytes desde el byte 4 (tras `u32 count`): `handle u16`,
`objeto u16`, `x i32`, `y i32`, `tipo_padre u16`, `padre u16`, `capa u16`, `relleno u16`.

| oi | Nombre | Rol deducido | Tinta | Imágenes / animación | Instancias `(x, y)` |
|---:|---|---|---|---|---|
| `847` | `Death egg` | Death Egg estático (base) | normal | `1089` (97×93) | `(-6, -122)` |
| `848` | `Death egg 2` | **Death Egg animado** que se mueve (+1,+1 cada 200 ms) hasta chocar | normal | 6 cuadros 95×95: `1412, 1790, 1791, 1792, 1791, 1790`, vel 19, bucle | `(71, 55)` |
| `853` | `streek` | **Rayos blancos** en 32 ángulos rotados | ADD (`9`) | 32 dirs × 13 cuadros (194×7 en dir 0), vel 100, bucle desde 11 | `(-84, 32)`, `(-118, -43)` *(plantilla)* |
| `856` | `Active object 3` | **Bola de resplandor blanca** que crece sobre el Death Egg | ADD (`9`) | `anim[0]`: 7 cuadros 341×341 (`2495–2499`), vel 50; `anim[3]`: 2 cuadros (`2500, 2495`) | `(-256, 110)`, `(0, 0)` *(plantilla)* |
| `857` | `Active object 4` | **Destello blanco** de pantalla completa | ADD (`9`) | 10 cuadros 320×240 (`510` ×4, `2501–2502`…), vel 100 | `(250, -333)`, `(0, 0)` *(plantilla)* |
| `858` | `Active object 5` | **Franja de resplandor horizontal** (misma familia de 38 cuadros que `Active 9` de la completa); al terminar su animación acaba la escena (`#10`) | ADD (`9`) | 38 cuadros: `2506` (10×10) → `2507` (41×10) → … → ancho pantalla | `(-164, -219)`, `(160, 120)` *(plantilla)* |
| `859` | `Active object 6` | **Fragmentos/chispas** lanzados desde el Death Egg (`Y -= A`) | normal | 32 cuadros 11×11–12×13 (`2543–2574`), vel 100, bucle | `(126, -190)`, `(0, 0)` *(plantilla)* |
| `860` | `Sonic 3 Boss Explosion` | **Explosiones pequeñas** sobre los fragmentos (`#15`) | OR (`5`), param `128` | 6 cuadros 6×6–13×12 (`2575–2580`), vel 25 | `(159, -190)`, `(3, 3)` *(plantilla)* |
| `861` | `Active object 19` | **Estela/humo redondo** creado sobre `Active object 6` (`#17`, `#22`) | OR (`5`) | `2581` (30×30) | `(85, -96)`, `(0, 0)` *(plantilla)* |
| `865` | `Active object 8` | **Velo/fundido** semitransparente de pantalla completa | BLEND (`1`), param `30` | `510` (320×240) | `(275, -261)` |
| `866–870` | `deb1`, `deb4`, `deb5`, `deb3`, `deb2` | **Las 5 islas flotantes de Angel Island** (mismos tamaños que en la completa) | normal | `2584` (110×72), `2585` (104×69), `2586` (111×108), `2587` (87×57), `2588` (87×52) | `(92, 191)`, `(291, 146)`, `(188, 165)`, `(254, 212)`, `(174, 233)` |
| `862/850/852/851` | `5`, `3`, `2`, `1` | **Tiras de nubes/cielo** del fondo | normal (`5` con param `40`) | `2582` (640×99), `1794` (640×99), `1797` (640×40), `1796` (640×120) | `(321, 135)`, `(320, 93)`, `(320, 26)`, `(318, 30)` |
| `854` | `Active object 1` | sprite de apoyo animado | normal | 8 cuadros 208×108 (`2490–2492`), vel 20, bucle | `(-138, -113)` |
| `855` | `Active object 2` | disparador invisible de colisión con `Death egg 2` (`#4`) | normal | 2 cuadros 32×32 (`2493, 2494`) | `(172, 155)` |
| `863` | `Perspective object` | efecto de perspectiva (`Extension:40`) | — | sin dibujo | `(0, 0)` |
| `864` | (sin nombre) | `Backdrop` auxiliar | normal | `2583` (6×20) | `(159, 95)` |
| `849` | (sin nombre) | `Backdrop` auxiliar | normal | — | `(-50, 3)` |

> **Nota de exportación.** Todas las imágenes de los objetos anteriores (493 PNGs) se decodificaron
> y exportaron a `port/assets/angel_island_destruction/demo/images/` y `escena.json`.

### 3.1 Movimientos en la demo (`ocMovements` en `0x4446`)

Decodificados en `tools/fusion/demo_reader.py`: cabecera común de 12 bytes (`control`, `type`,
`move_at_start`, `dir_at_start`); para trayectoria (`type = 5`), cabecera de 10 bytes (`num_nodes`,
`min_speed`, `max_speed`, `loop`, `reposition_at_end`, `reverse_at_end`, `pad`) y nodos de 18 bytes
(`prev`, `next`, `speed`, `dir`, `dx`, `dy`, `cos`, `sin`, `length`, `pause`).

| oi | Objeto | Tipo | Detalle |
|---:|---|---|---|
| `851` | `1` (nube) | Trayectoria (`5`) | 1 nodo: `speed=10` (`1,25` px/tick), `dir=16` (izq), `dx=-320, dy=0`, `length=320`, `loop=si`, `reposición=si`, `inversa=no` |
| `852` | `2` (nube) | Trayectoria (`5`) | 1 nodo: `speed=8` (`1,0` px/tick), `dir=16` (izq), `dx=-320, dy=0`, `length=320`, `loop=si`, `reposición=si`, `inversa=no` |
| `850` | `3` (nube) | Trayectoria (`5`) | 1 nodo: `speed=7` (`0,875` px/tick), `dir=16` (izq), `dx=-320, dy=0`, `length=320`, `loop=si`, `reposición=si`, `inversa=no` |
| `862` | `5` (nube) | Trayectoria (`5`) | 1 nodo: `speed=4` (`0,5` px/tick), `dir=16` (izq), `dx=-320, dy=0`, `length=320`, `loop=si`, `reposición=si`, `inversa=no` |
| `854` | `Active object 1` | Bouncing Ball (`4`) | `speed=20`, `decel=0`, `randomizer=2`, `dir=0x100` (arriba) |
| `859` | `Active object 6` (fragmentos) | Bouncing Ball (`4`) | `speed=20`, `decel=14`, `randomizer=2`, `dir=0xE00FE01F` (abanico) |
| `847/848` | `Death egg`, `Death egg 2` | Estático (`0`) | Sin movimiento de motor: `Death egg 2` avanza `+1, +1` cada 200 ms por evento (`#3`) |
| `866–870` | `deb1..deb5` (5 islas) | Estático (`0`) | Sin movimiento de motor: suben en oleadas por eventos (`#18–#21`) |

---

## 4. La demo: línea de tiempo

El runtime usa el mismo formato `Evts`: grupo (tamaño `i16`, condiciones, acciones), condición de
16 bytes de cabecera y acción de 14. Las comparaciones de `Timer` y «Every» están en ms.

| Tiempo | Evento | Qué ocurre |
|---:|---|---|
| cada tick | `#2` (`Special -1` = Always *(hipótesis)*) | `streek` toma la dirección «hacia `Death egg 2` + 16», es decir, apunta hacia fuera (de 32); `deb1.A += 1`; `1/3/5` fijan velocidad de **movimiento** 30/20/10 (`v / 8` = `3,75 / 2,5 / 1,25` px/tick, ver §4.2). El `deb1.A` creciente dispara las oleadas de escombros de `#18–#21`. |
| cada tick | `#12` | `Active object 6.Y = Y - AltVal A`; `Active object 6` alt 25 `+= 1`. |
| cada 200 ms | `#3` | Mientras `Death egg 2.A == 0`: `Death egg 2.X += 1`, `Y += 1`; `streek.X += 1`, `Y += 1`. |
| cada 200 ms | `#13` | `Active object 6.A -= 1`. |
| cada 800 ms | `#1` | `Death egg 2.A == 0`: se crea `streek` en `(-118, -43)` y se coloca en `Death egg 2 + (±33, ±33)` con `Random(66)`. |
| cada 150 ms | `#14` | `Death egg 2.A == 0`: se crea `Active object 6` en `(-17, -179)`, en `Death egg 2 + (-40..40, -40..40)`; `A = Random(5)`; suena **`39`** (`1`). |
| cada 70 ms | `#15` | `Death egg 2.A == 0`: se crea `Sonic 3 Boss Explosion` sobre `Active object 6` y se desplaza `X = AO6.X - 5 + Random(10)`. |
| colisión | `#4` | `Death egg 2` choca con `Active object 2` → `Death egg 2.A = 1`. |
| una vez | `#5` | `A == 1` + *trigger once*: se crea `Active object 4`, se crea `Active object 3` sobre `Death egg 2` y suena **`34`** (`68`). |
| desde ahí, cada tick | `#8` | `Death egg 2.A == 1`: `Death egg 2.B += 1` *(hipótesis: `code 32` = sumar)*. |
| `B = 101…119` → ≈ 1,7 s tras la colisión | `#9` | `Death egg 2.B > 100` y `< 120`: `B = 222`, se crea `Active object 5` en `(160, 120)`, suena **`35`** (`69`), `Active object 8` a `(0,0)`. |
| tras `#9` | `#10` | Cuando `Active object 5` termina su animación 0: `Storyboard code=0` *(hipótesis: siguiente frame)*. |
| continuo | `#11` | `Sonic 3 Boss Explosion` con animación 0 → se destruye. |
| continuo | `#16` | `Active object 19` con animación terminada → se destruye. |
| al crear AO6 | `#17` | `Active object 6.A2 == 0`: se crea `Active object 19` sobre él y `A2 = 1`. |
| `deb1.A = 30 / 45 / 60 / 90` | `#18–#21` | Suben escombros: `deb4` y `deb5` (`#18`), `deb3` (`#19`), `deb2` y `deb4` (`#20`), `deb1`, `deb3` y `deb5`; a los 90, `deb1.A = 0` (ciclo). |
| `AO6.A25 = 30` | `#22` | Se destruye `Active object 6` y se crea `Active object 19` sobre él. |

> **Nota sobre `#22`.** `#12` suma 1 a `A25` en cada tick, así que `A25 = 30` se alcanza a los 30
> ticks de nacer: el evento sí se ejecuta. Si `#12` fuera también «set a 1», sería código muerto.

### 4.1 Objetos creados en ejecución

| Evento | Objeto creado | Dónde |
|---|---|---|
| `#1` | `streek` (`853`) | `Death egg 2 ± 33` con azar |
| `#5` | `Active object 4` (`857`) y `Active object 3` (`856`) | uno en `(0,0)` con padre nulo; otro pegado a `Death egg 2` |
| `#9` | `Active object 5` (`858`) | `(160, 120)` |
| `#14` | `Active object 6` (`859`) | `(-17, -179)` y luego `Death egg 2 ± 40` |
| `#15` | `Sonic 3 Boss Explosion` (`860`) | `Active object 6 + (Random(10)-5, 0)` |
| `#17` y `#22` | `Active object 19` (`861`) | sobre `Active object 6` |

### 4.2 Medido en el vídeo de la demo (A250)

Cuadro a cuadro a 60 fps, `t0` = primer cuadro tras el fundido de entrada.

- **Resplandor:** el Death Egg choca con `Active object 2` en el paso 66 (`t = 792`). El choque es
  por píxeles; con rectángulos saldría en el paso 54. Del resplandor al rayo final hay ~100 ticks.
- **Nubes:** la velocidad de `#2` es de movimiento y manda sobre la de la trayectoria de §3.1: `1`
  (`851`) `3,75`, `3` (`850`) `2,5` y `5` (`862`) `1,25` px/tick. En pantalla se midió `3,75–3,9`,
  `~2,2` y `~0,7` con la perspectiva aplicada. `2` (`852`) no sale en el evento y conserva `1,0`.
- **Rayos:** cada uno nace dentro del Death Egg y apunta desde su centro hacia fuera.
- **Velo (`865`):** queda detrás del Death Egg y de las islas y delante de las nubes.
- **Final:** tras el rayo, el blanco se mantiene hasta que acaba el sonido `35` (1,42 s).
- **Tornado (port):** cruza por delante de las cinco islas y por detrás del resplandor, del destello
  y del rayo final (decisión de Zuy; en la demo no existe).

---

## 5. Tornado en miniatura

### 5.1 Completa (handle `5480`, «Active 4»)

- **Cuándo aparece:** desde `t = 0`, parado (`#5`, `[2, 4]`) en `(207, 124)` capa 3, detrás de la
  isla central (`Active 5` en `(193, 140)`). Tiene dos animaciones de dibujo:
  `anim[0]` = imagen `9797` (`14×11`, hotspot `[8,3]`), `anim[1]` = imagen `4141` (`14×11`,
  hotspot `[8,3]`). La animación activa depende del personaje (`#13–#15`): `0` para Sonic y
  Knuckles, `1` para Tails.
- **Recorrido:** trayectoria tipo `5`, sin bucle, con dos nodos: `(+44, 0)` (longitud `44` px) y
  `(+194, +32)` (longitud `196` px).
  - A los `5 s` (`t = 300`, `#11`) arranca a velocidad `8` (`1,0` px/tick).
  - Al llegar al **primer nodo** (`#10`, `[2, -20]`, `x = 251`, `t ≈ 344`), baja a velocidad `5`
    (`0,625` px/tick) y se **activa el grupo `2`** (`[-1, 6]`).
  - Sigue dañado hasta `x = 457`, donde choca con `Active 13` (a `0,625` px/tick, ~`314` ticks
    después de `#10`, `t ≈ 658`, ~`11 s`).
- **Orden de dibujo:** capa 3, en el orden de instancias del `escena.json` (entre `Active object 3`
  y `Active 5`); `Fade In 2` va en la capa 6, por encima.
- **Su única explosión:** grupo `2` (`#25–#26`), activado en `#10` al alcanzar el primer nodo:
  suena `boom` (`169`) y se crea `Effects_Explosion 2` pegado a `Active 4 + (0, 4)`, con escala
  `0,2` (`code=85 [0.2, 1]`) y animación `anim[4]` (vel 5, bucle).
- **Cómo termina:** `#69`: al chocar con `Active 13` (objeto alto `32×250`, imagen `1198`, en
  `(457, 165)`) el Tornado se destruye, se oculta y se **desactiva el grupo `2`** (`[-1, 7]`).

### 5.2 Demo

Tras decodificar `0x4446` para todos los objetos del frame 10, se confirma que **el Tornado no
aparece en la demo de 2007**: todos los sprites del frame corresponden al Death Egg, rayos
`streek`, resplandores, explosiones, nubes y las 5 islas (`deb1..deb5`). La escena objetivo de Zuy
combina la explosión de la demo con el Tornado en miniatura de la completa (`Active 4`, imágenes
`9797`/`4141`).

---

## 6. Qué tiene una versión y no la otra

| Aspecto | Demo 2007 | Completa |
|---|---|---|
| Eventos en el frame | **22** | **75** |
| Instancias | 31 registros (30 válidos, 320×240) | 36 exportadas (640×480, 7 capas) |
| Objetos con nombre propio | `Death egg`, `Death egg 2`, `Sonic 3 Boss Explosion`, `streek`, `deb1..deb5` (5 islas), `1/2/3/5` (nubes), `Perspective object` | `Active 4` (Tornado), `Active 9` (resplandor), `Active 8` (Death Egg), `Active 11` (fragmentos), `Active 10`, `Active 81` (fuego), `Active 3`, `Effects_Explosion 2`, `Active 13`, `Active`/`Active 2`/`Active 5`/`Active 6`/`Active 7` (5 islas) |
| Death Egg | **Se mueve por eventos** (`Death egg 2`: 95×95, 6 cuadros, +1,+1 cada 200 ms) y tiene estado A/B | **Se mueve por trayectoria tipo 5** (`Active 8`: nodo `(+87, +50)`, long. `100` px, vel `1` = 100 px en 800 ticks ≈ 13,33 s) |
| Rayos | **Sí**: `streek` (ADD, 32 direcciones × 13 cuadros, 194×7) creado cada 800 ms | No hay rayos `streek`: solo fragmentos `Active 11` disparados cada 1000 ms (`#34`, `dir = 286330897`, `speed = 1310720` = 20 px/tick, dispersión `±35`) |
| Explosiones | Ritmo 70 ms (`#15`, `Sonic 3 Boss Explosion` OR param 128) y 150 ms (`#14`, foco `Active object 6` + `Active object 19` OR 30×30) | Ritmo 250 ms (`#41`) para el fuego y una explosión grande `Active 3` (150×150) al fin de trayectoria de `Active 8` (`#9`) |
| Islas flotantes | `deb1..deb5` (5 islas: 110×72, 104×69, 111×108, 87×57, 87×52) que se mueven en oleadas (`#18–#21`) | Los mismos 5 tamaños (`Active`, `Active 2`, `Active 5`, `Active 6`, `Active 7`), suben `1` px cada 2,0–2,8 s (`#18–#22`) sin condición de parada |
| Humo | `Active object 19` (30×30, OR) como estela de los fragmentos | `Effects_Explosion 2` pegada al Tornado (`#25–#26`, grupo 2) |
| Resplandor | `Active object 3` (341×341, ADD, bola blanca) + `Active object 5` (38 cuadros, ADD, franja horizontal) | `Active 9`: 38 cuadros (ADD) que crecen hasta 3360×240 |
| Blanco final | `Active object 4` (320×240, ADD) + `Active object 8` (320×240, BLEND 30) hasta pantalla blanca | `Active 9` (ADD) cubre la pantalla; `Fade In 2` de 450 ms a los 16 s |
| Tornado | **No existe** en la demo | `Active 4`, 14×11, imágenes `9797/4141`, trayectoria tipo 5 (`(+44, 0)`, `(+194, +32)`) |
| Panorama de nubes/cielo | Tiras `1/2/3/5` (trayectoria tipo 5 a vel `10/8/7/4`, `dx=-320`, bucle) + `Perspective object` | 6 tiras de `1280×99` (imagen `2275`) con vel `40/30/20` (`#8`) |
| Paso a la escena siguiente | `#10`: `Storyboard code=0` (siguiente frame) | `#46`: `Storyboard code=2 [frame(4)]` = `Peak Panic Act 1` (handle 4) a los 18 s; `#47` tecla P |
| Parpadeo de color | Ninguno por eventos: el ciclo viene de los 6 cuadros de `Death egg 2` y las mezclas ADD/OR | Ninguno por eventos: el destello sale de las imágenes ADD (`Active 9`, `Active 81`, `Active 3`) |

---

## 7. Contraste con el vídeo

Se extrajeron 5 fotogramas del vídeo (`YTSave.to_YouTube_Media__TJKXUNocBo_..._720p.mp4`, tramo
728–744 s) con `ffmpeg` a `port/.scratch/vid_01.png`–`vid_05.png`:

| Fotograma | Tiempo aprox. | Qué se ve | Contraste con los datos |
|---|---|---|---|
| `vid_01.png` | ~728 s | Death Egg arriba-izquierda rodeado de bolas de explosión/humo, 3–4 rayos `streek` blancos/celestes en distintos ángulos; 5 islas flotantes abajo sobre cielo azul con tiras de nubes blancas | Coincide con `Death egg 2`, `streek` (ADD), `deb1..deb5` y las tiras `1/2/3/5`. Las 5 islas están completas y quietas en la parte inferior. |
| `vid_02.png` | ~731 s | Fragmentos saliendo hacia arriba-izquierda con estelas redondas rosadas/blancas (`Active object 19` + `Sonic 3 Boss Explosion`); más rayos `streek` saliendo en abanico | Coincide con `#14–#15` y `#17`: cada `Active object 6` deja un rastro de `Active object 19` (OR) y `Sonic 3 Boss Explosion` (OR). |
| `vid_03.png` | ~734 s | Lluvia densa de rayos `streek` en todas las direcciones y múltiples explosiones alrededor del Death Egg | Confirma el ritmo alto de `#1` (rayos), `#14` (150 ms) y `#15` (70 ms). |
| `vid_04.png` | ~737 s | Gran resplandor circular blanco (ADD) cubriendo el Death Egg y tiñendo las 5 islas mientras los rayos siguen saliendo del centro | Coincide con `Active object 3` (341×341, ADD) creado en `#5`. |
| `vid_05.png` | ~740–743 s | Pantalla completamente blanca | Coincide con `Active object 4` (320×240, ADD) y `Active object 5` (38 cuadros, ADD) antes de `#10`. |

Diferencia principal frente a lo supuesto solo por eventos antes de decodificar `0x4446`:
`deb1..deb5` son las **5 islas flotantes**, no escombros del Death Egg, y `streek` son los **rayos
radiales** en 32 ángulos, no una estela lineal.

---

## 8. Defectos del original encontrados (regla 11b)

| Versión | Evento / objeto | Defecto | Corrección propuesta (no aplicada) |
|---|---|---|---|
| Completa | `#18–#22` (Grupo 1) | Las 5 islas suben `1` px cada `2,0 / 2,2 / 2,4 / 2,6 / 2,8` s sin ninguna condición que detenga o desactive el grupo `1`. | Decidir si deben parar en una altura o seguir subiendo toda la escena. |
| Completa | `#8` / `#26` | Acciones «Always» que se repiten cada tick (`Active object 1/2/3` velocidad `40/30/20`, `Effects_Explosion 2` escala `0,2` y posición). | Mantener solo si se necesita; la velocidad del panorama podría fijarse una vez en `#5`. |
| Completa | `#45` | El `Fade In 2` depende de que la animación 0 de `Active 9` haya terminado, pero `Active 9` tiene `anim[0]` en bucle (`repeticion = 0`): la condición «animación terminada» puede no cumplirse nunca y el fundido no saldría. | Dejar el fundido atado a un `Timer` fijo. |
| Completa | `#9` | Al terminar la trayectoria de `Active 8` (Death Egg), se desactiva el grupo `5` y se crea `Active 3`, pero `Active 8` sigue vivo (no se destruye). | Destruir `Active 8` o comprobar si debe quedar visible bajo la explosión. |
| Demo | `#10` | Termina la escena solo si `Active object 5` (creado en `#9`) acaba su animación 0. Si `#9` no llegara a dispararse, no hay salida. | Añadir un `Timer` de respaldo que salte de frame. |
| Demo | `#12` + `#22` | `#12` deja `A25 = 1` cada tick *(si `code 32` fuera «set»)*; `#22` pide `A25 == 30`. Con «sumar» sí funciona; con «set» sería código muerto. | Confirmar el significado de `code 32` antes de portar. |
| Demo | `#7` | Destruye `Active object 5` al inicio y `#10` depende de esa misma clase creada después en `#9`. Correcto solo si se crea una instancia nueva. | Documentar la dependencia; en el port usar un objeto distinto para cada papel. |
| Demo | `#5` | Crea `Active object 3` pegado a `Death egg 2` pero la condición es de una sola vez: si `Death egg 2.B` no avanza, no hay más. | Revisar el flujo con el `code 32` confirmado. |
| Demo | `#2` | `deb1.A += 1` en cada tick sin freno: las oleadas de `#18–#21` se repiten en bucle indefinido. | Decidir si es intencional (bucle) o limitar a una pasada. |

> **Corrección de lectura (`0x3338`).** En la primera extracción los registros de instancia de la
> demo se leyeron desde el byte 8 con `x, y` al principio, lo que desplazaba cada registro y
> producía un falso objeto `oi=21450` y `Perspective object` en `(318, 30)`. Corregido el lector
> (20 bytes desde el byte 4: `handle u16, objeto u16, x i32, y i32, tipo_padre u16, padre u16,
> capa u16, relleno u16`), las 31 instancias son válidas y `Perspective object` está en `(0, 0)`.

> **Nota.** `frame(4)` en `#46` y `#47` de la completa **no** es un defecto: el handle `4`
> corresponde a `Peak Panic Act 1` (índice `11`), el destino correcto tras la cinemática.

---

## 9. Códigos confirmados y sin confirmar

**Confirmados en esta revisión (completa, frame 53):**
- Movimiento tipo `5` = trayectoria (`Path`), velocidad `v = v / 8` px/tick a 60 Hz.
- Acción `[2, 6]` = fijar velocidad; acción `[2, 4]` = parar.
- Condición `[2, -20]` = nodo alcanzado; condición `[2, -21]` = fin de trayectoria.
- Acción `[-1, 6]` = activar grupo; acción `[-1, 7]` = desactivar grupo.
- `frame(4)` en `Storyboard code=2` usa el handle de frame (`4` = `Peak Panic Act 1`).

**Sin confirmar:**
- `Special (ot=-1, code=-1)` = «Always» (cada tick): hipótesis por coherencia con `deb1.A` de la demo.
- `Special (ot=-1, code=-7)` = «Trigger once while true»: hipótesis por `#30–#31` de la completa.
- `Special (ot=-1, code=-3)` con dos expresiones en `#38`: sin confirmar.
- Acciones `code 31` = fijar valor alterable, `code 32` = sumar, `code 33` = restar: hipótesis por el
  uso de `#8–#9`, `#12–#13` y `#18–#21` en la demo.
- `code 39 [n]` = fijar valor alterable / efecto de un objeto (usado en `#5`, `#69`).
- `dir = 286330897` y `speed = 1310720` del disparo `#34`: el ángulo se guarda empaquetado en 32
  bits y la velocidad en coma fija 16.16 (`1310720 / 65536 = 20` px/tick). El desglose de `dir` sin
  confirmar.
- Comparaciones de `Timer` con valor `36` (`#29`, `#34`, `#41`): interpretado como `>=`; `14` en
  `death-egg-fall.md` era `>=` también.

---

## 10. Estado de la extracción

1. `0x4444` (tinta) y `0x4446` (animaciones e imágenes) de la demo ya están decodificados en
   `tools/fusion/demo_reader.py`.
2. Exportaciones generadas con `tools/fusion/export_demo_scene.py`:
   - `port/assets/angel_island_destruction/completa/escena.json` (27 objetos, 36 instancias, 113 PNGs).
   - `port/assets/angel_island_destruction/demo/escena.json` (23 objetos, 31 instancias, 493 PNGs).
3. Vídeo contrastado con 5 fotogramas (728–744 s, §7).

---

## Archivos creados y modificados

- **Creados:** `tools/fusion/demo_reader.py`, `tools/fusion/export_demo_scene.py`,
  `tests/fusion/test_demo_reader.py`, `docs/eventos/destruccion-angel-island.md`,
  `port/assets/angel_island_destruction/completa/`, `port/assets/angel_island_destruction/demo/`.
- **Modificados:** ninguno.
