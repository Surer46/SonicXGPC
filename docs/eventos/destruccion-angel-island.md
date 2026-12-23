# Guion técnico: The Destruction of Angel Island (frame 53 de la completa y frame «Untitled» de la demo de 2007)

Extracción y documentación para la escena posterior a **Final Fall Act 2**. Esta tarea solo extrae y
documenta; la escena se construye después.

## 0. Fuentes y método

| Versión | Fuente | Identificación |
|---|---|---|
| Completa | `SonicXGClassic-compressed 16by9ONLY.mfa` | frame índice `53`, `handle 54`, «The Destruction of Angel Island», `640 × 480`, 7 capas |
| Demo 2007 | `Sonic XG (Demo 1)/Sonic XG DEMO 1.exe` (runtime Multimedia Fusion 2) | primer frame «Untitled», índice `10` (objetos «Death egg», «Death egg 2», «Sonic 3 Boss Explosion», 31 instancias) |
| Vídeo de la demo | `YTSave.to_YouTube_Media__TJKXUNocBo_..._720p.mp4`, segundos 728–744 | solo referencia; no procesado (ver §7) |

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
| `5479` | `Active 8` | **Emisor central** (núcleo del Death Egg): dispara los rayos y estalla al terminar su animación (`#9`) | normal | 4 imágenes 95×95: `9661, 9690, 9697, 9694`. `anim[0]` vel 10, bucle (retorno 1) | `(49, 49)` capa 3 |
| `5473` | `Active 11` | **Rayo/chispa** disparada por `Active 8` (`#34`); 32 cuadros pequeños | normal | 32 imágenes `9758`–`9789` (11–14 px). `anim[0]` vel 100, sin bucle | `(46, -109)` capa 3 |
| `5475` | `Active 10` | Chispa pequeña creada al apagarse `Active 11` (`#36`); se destruye al acabar (`#37`) | normal | 8 imágenes 30×30 `9750`–`9757`. `anim[0]` vel 20, bucle | `(0, 0)` capa 3 |
| `1040` | `Active 81` | **Fuego** creado sobre `Active 8` cada 250 ms (`#41`), se destruye al acabar (`#42`) | ADD (`9`) | 9 imágenes `5562, 5566, 5567, 5576`–`5580, 1857` (19×19 … 1×1). `anim[4]` vel 50, sin bucle | `(-124, -48)` capa 3 |
| `5471` | `Active 3` | **Explosión de 150×150** creada cuando acaba la animación de `Active 8` (`#9`) | ADD (`9`) | 5 imágenes 150×150 `9704, 9706`–`9709`. `anim[0]` vel 60, sin bucle | `(2, 1)` capa 0 |
| `5468` | `Effects_Explosion 2` | Explosión pequeña pegada al Tornado (`#25–#26`) | normal (`10`) | 4 imágenes `78, 187, 312, 193` (16×16 … 31×32). `anim[4]` vel 5, bucle | `(-98, -116)` capa 3 |
| `5480` | `Active 4` | **Tornado** (avioneta): ver §4 | normal | `anim[0]` = `9797` (14×11), `anim[1]` = `4141` (14×11) | `(207, 124)` capa 3 |
| `5481` | `Active 5` | sprite grande junto al Tornado (Sonic/Tails?), sube desde `t ≈ 2,2 s` (`#19`) | normal | 1 imagen `9653` (111×108) | `(193, 140)` capa 3 |
| `5478` | `Active` | sprite de 110×72, sube desde `t ≈ 2,0 s` (`#18`) | normal | 1 imagen `9650` (110×72) | `(115, 172)` capa 3 |
| `5474` | `Active 6` | sprite de 87×57, sube desde `t ≈ 2,4 s` (`#20`) | normal | 1 imagen `9656` (87×57) | `(271, 204)` capa 3 |
| `5472` | `Active 7` | sprite de 87×52, sube desde `t ≈ 2,6 s` (`#21`) | normal | 1 imagen `9657` (87×52) | `(184, 215)` capa 3 |
| `5469` | `Active 2` | sprite de 104×69, sube desde `t ≈ 2,8 s` (`#22`) | normal | 1 imagen `9699` (104×69) | `(296, 115)` capa 3 |
| `5484` | `Active 13` | objeto alto `32×250` con el que choca el Tornado y que lo destruye (`#69`) | normal | 1 imagen `1198` (32×250) | `(457, 165)` capa 3 |
| `844` | `Active 12` | **«PRESS P TO SKIP»** | normal | `4205` (122×8), `9749` (123×8). `anim[0]` vel 4, bucle | `(17, 211)` capa 4 |
| `5477` | `Fade In 2` | **Fundido a negro final**: se crea en `#45` con transición de entrada `CCTrans.dll Fade 450 ms` | normal | 1 imagen `9003` (427×263) | `(-23, -324)` capa 6 (plantilla) |
| `5470` | `Fade Out 2` | Fundido inicial; se destruye en `#5` con transición de salida `Fade 500 ms` | normal | 1 imagen `8182` (427×263) | `(0, 0)` capa 6 |
| `5464/5465/5466` | `Active object 1/2/3` | **Panorama de las islas**: tiras de `1280×99` (imagen `2275`) que cubren el fondo | normal | `2275` (1280×99) c/u | 6 inst: `(320,144)`, `(319,90)`, `(320,42)`, `(960,144)`, `(959,90)`, `(960,42)` capa 1 |
| `5467` | `Level_Parallax_Piece0` (`KcBoxB`) | pieza de parallax de 30×26 (imagen `9642`) | normal | `9642` | `(0, -9)` capa 0 |
| `5482/5483` | `Perspective`, `Perspective 3` (`Perspective`) | efectos de perspectiva de pantalla; `#66–#67` destruyen uno u otro según `GlobalVal(29:AD)` | — | sin dibujo | `(-1, 0)` y `(0, 0)` capa 2 |
| `8` | `Ini` (`kcini`) | lee `./Data.sk` (`#1–#3`) | — | sin dibujo | `(-200, -48)` capa 1 |
| `13/16/18` | `Window Control`, `Discord Rich Presence`, `Text Blitter` | extensiones de sistema (`#71–#74` Discord) | — | sin dibujo | `(-176,-8)`, `(-72,-56)`, `(-376,336)` capa 3 |

### 1.2 Movimientos iniciales

No hay movimientos de extensión en este frame: las posiciones cambian solo por eventos (`#18–#22`,
`#34` disparo, `#69`). Las tiras de islas y el fondo son estáticos.

---

## 2. La completa: línea de tiempo (60 Hz)

Conversión: `t = ms × 60 / 1000`.

| Tiempo | ms | Eventos | Qué ocurre |
|---:|---:|---|---|
| `t = 0` | 0 | `#1–#3` | `Ini` abre `./Data.sk`; `GlobalVal(29:AD)` = 0 o 1 según `stats/aspect` (aspecto de pantalla). |
| `t = 0` | 0 | `#5` (Start of Frame) | Se detiene la música (`Sound code=1`); `Fade Out 2`: transición y destrucción; `Active 4` (Tornado) `code=4` *(hipótesis: parar)*; se desactivan los grupos `4` y `5`; se oculta `Active 12`; se destruyen `Active 9`, `Active 81`, `Active 3` y `Effects_Explosion 2`; `Active 8` `code=6 [1]` *(hipótesis: fijar cuadro de animación 1)*; `Active object 2` `code=39 [10]` y `Active object 3` `code=39 [54]` *(hipótesis: fijar valor alterable)*. |
| `t = 0` | 0 | `#8` (Always, `Special -1`) | `Active object 1/2/3` (panorama) `code=6 [40 / 30 / 20]` cada tick. |
| `t = 0` | 0 | `#12` (Start of Frame) | Suena **`boom`** (handle `169`), volumen `40`. |
| `t = 0` | 0 | `#13–#15` | `GlobalVal(1:B)` = 0/1/2 (Sonic/Tails/Knuckles) → animación del Tornado `0`, `1`, `0`. |
| `t = 0` | 0 | `#25–#26` (grupo 2) | Explosión sobre el Tornado: suena `boom`; se crea `Effects_Explosion 2` sobre `Active 4`; cada tick `code=85 [0.2, 1]` *(hipótesis: escala 0,2)* y se pega a `Active 4 + (0, 4)`. |
| `t = 0` | 0 | `#66–#67` | `AD == 1` destruye `Perspective 3`; `AD == 0` destruye `Perspective`. |
| `t = 120` | 2000 | `#18` | `Active.Y -= 1` por tick (el grupo `1` no tiene condición de fin: sigue). |
| `t = 132` | 2200 | `#19` | `Active 5.Y -= 1`. |
| `t = 144` | 2400 | `#20` | `Active 6.Y -= 1`. |
| `t = 150` | 2500 | `#6` | Se muestra `Active 12` («PRESS P TO SKIP»). |
| `t = 156` | 2600 | `#21` | `Active 7.Y -= 1`. |
| `t = 168` | 2800 | `#22` | `Active 2.Y -= 1`. |
| `t = 300` | 5000 | `#11` | `Active 4` (Tornado) `code=6 [8]` *(hipótesis: cuadro de animación 8)*. |
| `t = 600` | 10000 | `#7` | Se destruye `Active 12` (se esconde el aviso). |
| `t = 795` | 13250 | `#29` | `Timer >= 13250` y cada 200 ms: suena **`2c`** (`59`). |
| `t = 795` | 13250 | `#34` | `Timer >= 13250` y cada 1000 ms: `Active 8` **dispara** `Active 11` con `dir = 286330897`, `speed = 1310720` (20 px/tick en coma fija 16.16) y lo coloca en `Active 8 + (Random(50)-35, Random(50)-35)`. |
| `t = 795` | 13250 | `#41` | `Timer >= 13250` y cada 250 ms: se crea `Active 81` (fuego ADD) en `Active 8 + (Random(50)-35, Random(40)-20)`. |
| `t = 796` | 13260 | `#30` | `Timer >= 13260` + *trigger once*: suena **`34`** (`170`). |
| `t = 796` | 13270 | `#31` | `Timer >= 13270` y **`34` ya no suena** + *trigger once*: suena **`Sound_TeleportFire`** (`2`) y se crea `Active 9` (el resplandor) en `(159, 112)` capa 5. |
| continuo | — | `#35–#38` | `Active 11`: si sale de pantalla se destruye; si su cuadro supera 30, crea `Active 10` y se destruye; `Active 10` se destruye con cuadro > 7 y, con `Special -3 [0,0]`, recibe `code=39 [32]`. |
| continuo | — | `#42` | `Active 81` se destruye con cuadro > 8. |
| `t = 960` | 16000 | `#45` | `Timer >= 16000` y la animación 0 de `Active 9` terminó: se crea `Fade In 2` en la capa 6 (fundido a negro de 450 ms). |
| `t = 1080` | 18000 | `#46` | `Storyboard code=2 [frame(4)]`: salta de frame. **Literal**: `frame(4)`. Si el parámetro es un handle, `4` = `Peak Panic Act 1` (índice 11); si es índice 0-based, `4` = `Hidden Palace` (índice 4). Sin confirmar (ver §8). |
| — | — | `#47` | Tecla `P`: mismo salto `frame(4)` (atajo de saltar). |
| — | — | `#69` | Cuando `Active 4` (Tornado) choca con `Active 13`: se destruye el Tornado, se activa el grupo 2 (explosión) y `Active 4 code=39 [128]` *(hipótesis: fijar valor alterable)*. |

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

`320 × 240`, fondo negro `(0,0,0)`, 31 instancias. El runtime no guarda nombres de capa.
Los 873 objetos del `FrameItems` son globales; aquí se listan los que usa el frame.

| oi | Nombre | Rol deducido | Instancias `(x, y)` |
|---:|---|---|---|
| `847` | `Death egg` | **Death Egg estático** (núcleo que estalla) | `(172, 155)` |
| `848` | `Death egg 2` | **Death Egg que se mueve** en diagonal (+1,+1 cada 200 ms) hasta chocar | `(174, 233)` |
| `860` | `Sonic 3 Boss Explosion` | Explosiones: 2 instancias iniciales; se crean más (`#15`) | `(-190, 0)` ×2 |
| `859` | `Active object 6` | Foco móvil de explosiones: se crea cada 150 ms y sube `Y -= A` | `(-43, 1)`, `(-96, 0)` |
| `861` | `Active object 19` | Estela/explosión final creada por `Active object 6` (`#17`, `#22`) | `(120, 1)`, `(0, 1)` |
| `853` | `streek` | Estela del Death Egg 2: se recoloca cada tick (`#2`) | `(-122, 0)`, `(-219, 0)` |
| `866–870` | `deb1`–`deb5` | **Escombros** que suben en oleadas (`#18–#21`) | `(-261,0)`, `(191,0)`, `(146,0)`, `(165,0)`, `(212,0)` |
| `854` | `Active object 1` | sprite de apoyo | `(-190, 0)` |
| `855` | `Active object 2` | objeto que choca con Death egg 2 (`#4`) | `(0, 0)` |
| `856` | `Active object 3` | sprite de apoyo | `(-113, 0)`, `(0, -10)` |
| `857` | `Active object 4` | se destruye con su animación (`#6`) | `(110, 0)`, `(3, 3)` |
| `858` | `Active object 5` | se destruye al inicio (`#7`); el creado en `#9` termina la escena (`#10`) | `(-333, 0)`, `(0, -10)` |
| `863` | `Perspective object` | efecto de perspectiva | `(318, 30)` |
| `850/851/852/862` | `3`, `1`, `2`, `5` | actives auxiliares con velocidades de animación 20/30/10 | `(321,135)`, `(320,26)`, `(320,93)`, `(159,95)` |
| `864` | (sin nombre) | active auxiliar | `(-434, 3)` |

> **Corte.** Las animaciones, la tinta y las imágenes por objeto de la demo viven en las
> propiedades `0x4446` del runtime y **no se decodificaron** en esta sesión. Por eso este reparto no
> lleva imágenes ni animaciones, y el rol de cada objeto es el que se deduce de los eventos.

---

## 4. La demo: línea de tiempo

El runtime usa el mismo formato `Evts`: grupo (tamaño `i16`, condiciones, acciones), condición de
16 bytes de cabecera y acción de 14. Las comparaciones de `Timer` y «Every» están en ms.

| Tiempo | Evento | Qué ocurre |
|---:|---|---|
| cada tick | `#2` (`Special -1` = Always *(hipótesis)*) | `streek` se pega a `Death egg 2` (`#2`, posición), su acción = `ActionX + 16`; `deb1.A += 1`; `1/3/5` fijan velocidad de animación 30/20/10. El `deb1.A` creciente dispara las oleadas de escombros de `#18–#21`. |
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

---

## 5. Tornado en miniatura

### 5.1 Completa (handle `5480`, «Active 4»)

- **Cuándo aparece:** desde `t = 0`. Es el único objeto del frame con dos animaciones de dibujo:
  `anim[0]` = imagen `9797` (`14×11`, hotspot `[8,3]`), `anim[1]` = imagen `4141` (`14×11`,
  hotspot `[8,3]`). La animación activa depende del personaje (`#13–#15`): `0` para Sonic y
  Knuckles, `1` para Tails; a los 5 s (`#11`) se fuerza el cuadro `8`.
- **Recorrido:** está fijo en `(207, 124)` capa 3. En este frame no se mueve por sí mismo: solo
  cambia de animación. Cuando `Active 4` termina su animación (`#10`) se activa el grupo 2
  (`Effects_Explosion 2` pegado a él) y `code=6 [5]`.
- **Orden de dibujo:** capa 3, en el orden de instancias del `escena.json` (entre `Active object 3`
  y `Active 5`); `Fade In 2` va en la capa 6, por encima.
- **Su única explosión:** `Effects_Explosion 2` (`#25–#26`), pegada a `Active 4 + (0, 4)`, con
  `code=85 [0.2, 1]` *(hipótesis: escala 0,2)* y animación `anim[4]` (vel 5, bucle).
- **Cómo termina:** `#69`: al chocar con `Active 13` (objeto alto `32×250`, imagen `1198`) el Tornado se
  destruye. No hay una animación de caída propia.

### 5.2 Demo

En el frame 10 de la demo el Tornado no se puede identificar con certeza: el nombre «Tornado» no
aparece en el `FrameItems` y las animaciones por objeto no se decodificaron. Los objetos pequeños
candidatos son `Active object 1/3/4/5/6/8/19`; la identificación queda pendiente hasta poder leer
`0x4446`. **No se inventa.**

---

## 6. Qué tiene una versión y no la otra

| Aspecto | Demo 2007 | Completa |
|---|---|---|
| Eventos en el frame | **22** | **75** |
| Instancias | 31 (320×240) | 52 (640×480, 7 capas) |
| Objetos con nombre propio | `Death egg`, `Death egg 2`, `Sonic 3 Boss Explosion`, `streek`, `deb1..deb5`, `Perspective object` | `Active 4` (Tornado), `Active 9` (resplandor), `Active 8` (emisor), `Active 11` (rayo), `Active 10`, `Active 81` (fuego), `Active 3`, `Effects_Explosion 2`, `Active 13` |
| Death Egg | **Se mueve** (`Death egg 2`: +1,+1 cada 200 ms) y tiene estado A/B | Estático; no hay movimiento del Death Egg en los eventos |
| Rayos | No hay objeto rayo; el fuego sale de `Death egg 2` con estelas | **Sí**: cada 1000 ms se dispara `Active 11` con `dir = 286330897`, `speed = 1310720` (20 px/tick) y dispersión `±35` |
| Explosiones | Ritmo 70 ms (`#15`) mientras vive `Death egg 2`; 150 ms crea el foco (`#14`) | Ritmo 250 ms (`#41`) para el fuego y una explosión grande `Active 9` a los ~13,27 s |
| Escombros | `deb1..deb5` suben por oleadas (`#18–#21`) | 6 trozos de isla no: `Active object 1/2/3` son el panorama de las islas |
| Humo | No hay objeto humo | No hay humo en los eventos |
| Resplandor | No hay resplandor grande | `Active 9`: 38 cuadros que crecen hasta 3360×240 |
| Blanco final | No hay blanco: fundido/transición a la siguiente escena | `Active 9` (ADD) termina cubriendo; `Fade In 2` de 450 ms a los 16 s |
| Tornado | No identificado | `Active 4`, 14×11, imágenes `9797/4141` |
| Panorama de islas | `Perspective object` + fondo | 6 tiras de `1280×99` (imagen `2275`) |
| Paso a la escena siguiente | `#10`: `Storyboard code=0` (siguiente frame) | `#46`: `Storyboard code=2 [frame(4)]` a los 18 s; `#47` tecla P |
| Parpadeo de color | Ninguno por eventos | Ninguno por eventos: no hay acciones de tinta en el volcado; el destello sale de las imágenes ADD (`Active 9`, `Active 81`, `Active 3`) |
| Humo | No hay objeto humo | No hay objeto humo en los eventos |

---

## 7. Contraste con el vídeo

El vídeo (`YTSave.to_YouTube_Media__TJKXUNocBo_..._720p.mp4`, segundos 728–744) no se pudo
analizar: no hay herramientas de vídeo en el entorno y no se abren archivos que la tarea no pida.
No se anota ninguna diferencia visual inventada. Lo que sí cuadra con la duración: la demo tiene
condiciones de tiempo de hasta `18 000 ms` (18 s) y el tramo del vídeo son 16 s.

Pendiente: comparar con el vídeo cuando el orquestador pueda extraer fotogramas.

---

## 8. Defectos del original encontrados (regla 11b)

| Versión | Evento / objeto | Defecto | Corrección propuesta (no aplicada) |
|---|---|---|---|
| Completa | `#46` `Storyboard code=2 [frame(4)]` | Salta a `frame(4)` a los 18 s; con la tabla de `INVENTARIO.md`, el handle `4` es `Peak Panic Act 1` (índice 11), no una escena posterior a Final Fall. Revisar si el salto es intencional. | Confirmar con Zuy el destino correcto; si es un error, apuntar al frame de continuación real. |
| Completa | `#5` / `#8` / `#25` | Acciones «Always» que se repiten cada tick (`Active object 1/2/3 code=6`, `Explosion 2 code=85` y posición) sin condición de fin. | Mantener solo si la animación lo necesita; si no, pasar a un evento de inicio. |
| Completa | `#45` | El `Fade In 2` depende de que la animación 0 de `Active 9` haya terminado, pero `Active 9` tiene `anim[0]` en bucle (`repeticion = 0`): la condición «animación terminada» puede no cumplirse nunca y el fundido no saldría. Además el grupo 5 está desactivado desde `#5` hasta que `#9` lo activa. | Dejar el fundido atado a un `Timer` fijo. |
| Completa | `#9` | Se activa el grupo 5 y se crea `Active 3` sobre `Active 8` cuando acaba su animación; `Active 8` sigue vivo (no se destruye). | Destruir `Active 8` o comprobar si debe quedar visible bajo la explosión. |
| Demo | `#10` | Termina la escena solo si `Active object 5` (creado en `#9`) acaba su animación 0. Si `#9` no llegara a dispararse, no hay salida. | Añadir un `Timer` de respaldo que salte de frame. |
| Demo | `#12` + `#22` | `#12` deja `A25 = 1` cada tick *(si `code 32` fuera «set»)*; `#22` pide `A25 == 30`. Con «sumar» sí funciona; con «set» sería código muerto. | Confirmar el significado de `code 32` antes de portar. |
| Demo | `#7` | Destruye `Active object 5` al inicio y `#10` depende de esa misma clase creada después en `#9`. Correcto solo si se crea una instancia nueva. | Documentar la dependencia; en el port usar un objeto distinto para cada papel. |
| Demo | `#5` | Crea `Active object 3` pegado a `Death egg 2` pero la condición es de una sola vez: si `Death egg 2.B` no avanza, no hay más. | Revisar el flujo con el `code 32` confirmado. |
| Demo | `#2` | `deb1.A += 1` en cada tick sin freno: las oleadas de `#18–#21` se repiten en bucle indefinido. | Decidir si es intencional (bucle) o limitar a una pasada. |

---

## 9. Códigos sin confirmar (para verificar si hace falta)

- `Special (ot=-1, code=-1)` = «Always» (cada tick): hipótesis por coherencia con `deb1.A` de la demo.
- `Special (ot=-1, code=-7)` = «Trigger once while true»: hipótesis por `#30–#31` de la completa.
- `Special (ot=-1, code=-3)` con dos expresiones en `#38`: sin confirmar.
- Acciones `code 31` = fijar valor alterable, `code 32` = sumar, `code 33` = restar: hipótesis por el
  uso de `#8–#9` y `#12–#13` y `#18–#21`.
- `code 39 [n]` = fijar valor alterable de un objeto (usado en `#5`, `#69`).
- `code 6 [n]` = fijar cuadro de animación (usado en `#5`, `#8–#11`).
- `dir = 286330897` y `speed = 1310720` del disparo `#34`: el ángulo se guarda empaquetado en 32
  bits y la velocidad en coma fija 16.16 (`1310720 / 65536 = 20` px/tick). El desglose de `dir` sin
  confirmar.
- Comparaciones de `Timer` con valor `36` (`#29`, `#34`, `#41`): interpretado como `>=`; `14` en
  `death-egg-fall.md` era `>=` también.

---

## 10. Pendiente de extracción (lo que falta)

1. Animaciones, tinta e imágenes por objeto de la demo: el bloque `0x4446` del runtime no se
   decodificó. Sin eso, `export_demo_scene` no puede listar imágenes ni identificar el Tornado.
2. Ejecutar los generadores en un entorno con Python:

```
python -I -B tools/fusion/export_demo_scene.py "C:/ProyectosNE/SXGPC/decompiled/_nebula/Dumps/Sonic XG Classic Community's Cut/SonicXGClassic-compressed 16by9ONLY.mfa" 53 port/assets/angel_island_destruction/completa
python -I -B tools/fusion/export_demo_scene.py "C:/ProyectosNE/SXGPC/original_demo_2007/juego/Sonic XG (Demo 1)/Sonic XG DEMO 1.exe" 10 port/assets/angel_island_destruction/demo
```

3. Comparar la línea de tiempo con el vídeo de 728–744 s.

---

## Archivos creados y modificados

- **Creados:** `tools/fusion/demo_reader.py`, `tools/fusion/export_demo_scene.py`,
  `tests/fusion/test_demo_reader.py`, `docs/eventos/destruccion-angel-island.md`.
- **Modificados:** ninguno.
