# Guion técnico: Death Egg Fall (frame 8, handle 9)

Fuente: `SonicXGClassic-compressed 16by9ONLY.mfa`, frame índice `8` (`handle = 9`, `320 × 480`, fondo RGB `(64, 64, 224)`, 1 capa `Layer 1`).
Datos cruzados con `port/assets/death_egg_fall/escena.json`, `port/assets/audio/audio.json` y `tools/fusion/mfa_reader.py`.
App header del `.mfa`: `window_width = 427`, `window_height = 224`, `framerate = 60`.

> [!NOTE]
> **Tasa de fotogramas:** el evento `#4` ejecuta `Storyboard code=16 [47]` (*Set frame rate* = **47 FPS**, sin confirmar en `mfa_reader.py`, deducido porque `#86`, `#87` y `#113` restauran `[60]`). Los contadores por evento avanzan 1 vez por *tick lógico* (47 veces/s en el original); los `Timer` y transiciones `CCTrans.dll` van en tiempo real (ms). En el port a 60 ticks fijos: `1 tick lógico ≈ 1,277 ticks de 60 Hz` (`21,28 ms`).

---

## 1. Reparto

### 1.1 Objetos que intervienen (se portan)

| Handle | Nombre en `.mfa` | Rol real en la cinemática | Tipo / Tinta | Imágenes y animaciones (`escena.json`) | Posición inicial `(x, y)` (instancias) |
|---:|---|---|---|---|---|
| `842` | `Active object 9` | **Tornado** (avioneta con Tails). Oscila en Y, entra desde la izquierda, recibe ataque y cae girando. | Active, normal (`0`) | 13 imgs (`120×64`, hs `[60,65]`, ap `[0,33]`). `anim[0]`: dir 0 (8 fr, vel 100, bucle, `1192/1124/1193/1141/1152`), dir 8 (4 fr, vel 100, bucle, `3017–3020`). `anim[1]`: dir 0 (29 fr, vel `10–80`, bucle ret `27`, `1190/1180/.../1189/1191`). | `(-68, 193)` (1) |
| `837` | `Active object 5` | **Sonic sobre el Tornado** (oculto al inicio `#66`, visible en `#43`). Cambia a `anim[1]` al ser golpeado (`#77`). | Active, normal (`0`), `pinball.mvx` | 8 imgs (`36×41`, hs `[20,40]`). `anim[0..3]`: 2 fr c/u, vel 24, bucle (`3010–3011`, `7844/7862`, `7856–7857`, `7864/3533`). | `(-36, 137)` (1); fijado a `AO9 + (34, -56)` (`#59`) |
| `831` | `Active 3` | **Sonic sorprendido cayendo** (boca abierta, confirmado en `1062.png`). Reemplaza a `AO5` al final de `AO9.anim[1]`. | Active, normal (`0`), `pinball.mvx` | 1 img (`1062`, `40×28`, hs `[20,40]`, ap `[5,-4]`). | `(453, 374)` (1); detenido en `#44` |
| `808` | `Super Sonic` | **Super Sonic** que entra desde arriba-izquierda hasta `(160, 120)` y detona la transición a caída. | Active, normal (`0`) | 2 imgs (`9648–9649`, `38×37`, hs `[23,25]`). `anim[0]`: vel 86, bucle. | `(19, -21)` (1) |
| `822` | `Super Sonic 2` | Destello/aura de transformación al destruirse `Super Sonic` (`#37`). | Active, OR (`5` → ADD en Godot) | 7 imgs (`3003–3009`, `38×37`–`44×43`). `anim[4]`: vel 100, sin bucle (`rep=1`). | `(-122, -39)` y `(0, 0)` (2) |
| `807` | `Sensor - Mask` | Ancla invisible de `Character` (kcpica). Al ponerse en `Y = 120` activa la secuencia del Tornado (`#41`). En `#68` cae acelerando. | Active, normal (`0`) | 1 img (`2985`, `25×25`, hs `[12,12]`). | `(166, -125)` (1) |
| `820` | `Active 2` | **Sonic cayendo boca abajo** (confirmado en `7590.png`). Sigue a `Character` en `(0, -10)` (`#104`). | Active, normal (`0`) | 5 imgs (`7590, 10230, 7592, 923, 4351`, `60×60`, hs `[30,30]`). `anim[0]`: vel 20, bucle. | `(-312, 157)` (1) |
| `803` | `ME 2` | **Master Emerald** sobre el Tornado; baja hasta él (`#60`), luego cae acelerando (`#69/#75–#76`). | Active, normal (`0`) | 9 imgs (`350–357, 366`, `72×54`–`76×55`, hs `[36,27]`). `anim[0]`: 10 fr, vel 56, bucle. | `(160, -39)` (1) |
| `836` | `ME` | **Master Emerald** en la fase final, sostenida por `AO44` (`#80`). | Active, normal (`0`) | Mismas 9 imgs y anim que `ME 2`. | `(165, 302)` (1) |
| `855` | `Active object 20` | **Metal Sonic embistiendo** con halo de fuego (confirmado en `3188.png`). Cruza diagonal en `#62`. | Active, normal (`0`), Path (`id=5`) | 2 imgs (`3188–3189`, `55×47`/`50×43`, hs `[40,16]`/`[34,13]`). `anim[0]`: vel 100, bucle. | `(-82, 91)` (1); detenido en `#32` |
| `833` | `Active object 7` | **Metal Sonic** fuera de cámara; su ruta sube y en la práctica funciona como temporizador de ataque (`AltVal A`, `#62–#69`). | Active, normal (`0`), Path (`id=5`) | 13 imgs (`1651–1667`, `44×60`). `anim[0]` (4 fr, vel 25), `anim[1]` (2 fr, vel 80), `anim[6]` (4 fr, vel 25), `anim[12]` (4 fr, vel 40). | `(266, -99)` (1) |
| `821` | `MS Laser A 2` | Flash/láser de pantalla completa del primer disparo (`#64–#65`). | Active, normal (`0`) | 3 imgs (`3030, 3031, 3029`, `320×240`, hs `[0,0]`). `anim[0]`: vel 100, bucle. | `(-239, 0)` (1); oculto en `#66` |
| `841` | `MS Laser A` | Flash/láser de pantalla completa del segundo disparo (`#68–#69`). | Active, normal (`0`) | 3 imgs (`3027, 3028, 3029`, `320×240`, hs `[0,0]`). `anim[0]`: vel 100, bucle. | `(-233, 0)` (1); oculto en `#66` |
| `810` | `Rocket` | Cohete lanzado desde el Tornado (`AO9 + (27, -10)`) en `#64`; vuela con aceleración (`#59`). | Active, normal (`0`) | 32 imgs (`3032–3063`, `56×17`–`57×25`). `anim[0]`: vel 100, bucle. | `(-158, -95)` y `(0, 0)` (2); destruidas en `#66` |
| `765` | `Explosion` | Explosiones sobre `Rocket` (`#67`) y Tornado dañado (`#72`). | Active, OR (`5` → ADD en Godot) | 16 imgs (`272..1263`, `16×16`+). `anim[4]`: vel 70, sin bucle (`rep=1`). | `(-173, 64)` y `(0, 0)` (plantillas) |
| `824` | `Smoke` | Humo del Tornado dañado (`#71`). **Código muerto en original** (`Special code=-2` = *Never*). | Active, BLEND `100` (`α = 0,21875`) | 10 imgs (`3064–3073`, `8×6`+). `anim[4]`: 14 fr, vel 33, sin bucle. | `(-12, -97)` y `(0, 0)` (plantillas) |
| `815` | `deathed egg 4` | **Death Egg** cayendo al fondo (`#69`, dir 24, vel 2). | Active, normal (`0`), Bouncing Ball (`id=4`) | 2 imgs (`1380, 1164`, `42×42`, hs `[21,21]`). `anim[0]`: vel 100, bucle. | `(291, 94)` (1) |
| `759` | `Sonic 2 Boss Explosion` | Explosiones creadas cada tick sobre `deathed egg 4` (`#88–#89`). | Active, OR (`5` → ADD en Godot), Bouncing Ball | 112 imgs (`3074–3185`, 16 dirs × 9 fr, vel 20, sin bucle). | `(-156, 140)` y `(0, 0)` (plantillas) |
| `848/832/802/819/846/816` | `D1`..`D6` | **6 trozos** del Death Egg que salen en abanico desde la izquierda-arriba al inicio (ver defecto §6). | Active, normal (`0`), Bouncing Ball (`id=4`) | 1 img c/u: `D1` `3255` (`48×73`), `D2` `3257` (`72×85`), `D3` `3259` (`45×69`), `D4` `3256` (`72×85`), `D5` `3258` (`69×45`), `D6` `3260` (`73×48`). | `D1(-112,-195)`, `D2(-79,-144)`, `D3(-203,-126)`, `D4(-206,-89)`, `D5(-184,26)`, `D6(-188,82)` |
| `741` | `Explosion 2` | Explosiones creadas cada tick sobre `D1`..`D6` (`#95–#100`). | Active, OR (`5` → ADD en Godot) | Mismas 16 imgs y anim que `Explosion` (`765`). | `(-173, 93)` y `(0, 0)` (plantillas) |
| `850` | `Active object 44` | **Metal Sonic** sosteniendo la Master Emerald en la parte final (`#78–#82`). | Active, normal (`0`) | 4 imgs (`2981–2984`, `47×53`–`55×53`, hs `[32,28]`). `anim[0]`: vel 18, bucle. | `(183, 321)` (1) |
| `811` | `Active object 32` | Destellos alrededor de la Master Emerald (`#90–#92`). | Active, OR (`5` → ADD en Godot) | 64 imgs (`3190–3253`, 16 dirs × 6 fr, vel 22, sin bucle). | `(344, -63)` y `(0, 0)` (plantillas) |
| `826` | `ISLAND` | **Angel Island** al fondo; sube `0,7 px/tick` en `#81`. | Active, normal (`0`), Bouncing Ball (`speed=0`) | 2 imgs (`5690, 5695`, `206×108`, hs `[104,54]`). `anim[0]` (vel 2), `anim[1]` (vel 50). | `(161, 289)` (1) |
| `834` | `Small Cloud` | Nubes lejanas (`Qualifier 1`), velocidad `×1`. | Active, normal (`0`) | 1 img (`3024`, `79×8`, hs `[39,4]`). | 6 inst: `(196,321)`, `(664,296)`, `(624,184)`, `(386,110)`, `(111,143)`, `(314,298)` |
| `823` | `Small Medium Cloud` | Nubes media-lejanas (`Qualifier 1`), velocidad `×2,5`. | Active, normal (`0`) | 1 img (`3023`, `136×11`, hs `[68,5]`). | 6 inst: `(188,172)`, `(403,161)`, `(523,74)`, `(47,224)`, `(209,257)`, `(38,305)` |
| `849` | `Medium Cloud` | Nube media (`Qualifier 1`), velocidad `×4`. | Active, normal (`0`) | 1 img (`3025`, `208×15`, hs `[104,7]`). | 1 inst: `(306, 71)` |
| `851` | `Large Cloud` | Nubes cercanas (`Qualifier 1`), velocidad `×6`. | Active, normal (`0`) | 1 img (`3026`, `252×24`, hs `[0,0]`). | 2 inst: `(346, 233)`, `(-82, 12)` |
| `806/845/856` | `Active object 1/3/8` | **Flickies** (pajaritos azules, confirmado en `3261.png`; `Qualifier 5`). Salen volando a la izquierda en `#102`. | Active, normal (`0`), Bouncing Ball | `AO1` (6 imgs `3261–3266`, 8 fr, vel 25), `AO3` (6 imgs `3267–3272`, 8 fr, vel 30), `AO8` (6 imgs `3273–3278`, 8 fr, vel 20). Todos `16×15`, hs `[8,8]`. | 18 inst en `x=336..482, y=132..239` (7× `AO1`, 7× `AO3`, 4× `AO8`) |
| `844` | `Active 12` | Rótulo amarillo **«PRESS P TO SKIP»** (confirmado en `4205.png`). | Active, normal (`0`) | 2 imgs (`4205, 9749`, `122×8`, hs `[13,2]`). `anim[0]`: vel 4, bucle. | `(17, 212)` (1) |
| `813` | `Fade In` | *Fade-in* inicial desde negro-azulado `RGB(0,0,8)`. Destruido en `#32` con `to = CCTrans.dll Fade 500 ms`. | Active, normal (`0`) | 1 img (`8691`, `427×263`, hs `[0,0]`). | `(0, 0)` (1) |
| `838` | `Fade In 2` | *Fade-out* final a `RGB(0,0,8)`. Creado en `#83` con `ti = CCTrans.dll Fade 450 ms`. | Active, normal (`0`) | 1 img (`8694`, `427×263`, hs `[0,0]`). | `(-423, 242)` y `(0, 0)` (plantilla) |
| `809/853/829/817` | `Cloud Speed`, `Cloud Speed Y`, `Cloud Move X`, `Cloud Move Y` | Contadores de velocidad y movimiento de nubes (reemplazar por variables en Godot). | Counter (init `0`) | — | Fuera de vista (`x=-43`) |

### 1.2 Objetos que **no se portan**

| Handle | Nombre | Motivo |
|---:|---|---|
| `8` | `Ini` (`kcini`) | Lee `./Data.sk` (no existe en `original/juego`); solo en `#1–#3`, `#25`, `#123`, `#132–#133`. |
| `13` | `Window Control` (`kcwctrl`) | Sin eventos en este frame. |
| `16` | `Discord Rich Presence` (`DRPC`) | Grupo 13 (`#139–#144`), integración de Discord. |
| `18` | `Text Blitter` (`txtblt`) | Sin eventos en este frame. |
| `39` | `Knuckles Climb 2` | Plantilla/sobra fuera de cámara `(456, -376)`, sin eventos. |
| `81` | `Player_Others` | Resto de gameplay: Grupo 4 (`#114–#119`, sonidos de Tails volando) y Grupo 6 (`#122–#124`, vidas = 3). |
| `801/847/805/825/835` | `.Values`, `.Actions`, `.Character Animation`, `Character Size % X/Y` | Motor de `Character` (`kcpica`), inactivo por falta de `./Sprites/0/` y `./Data.sk` (ver §4). |
| `812` | `Character` (`kcpica`) | Carga `./Sprites/0/<C>.<D-1>.bmp` inexistentes (ver §4). |
| `828` | `MS Laser` (`kcpica`) | Sin eventos en este frame (sustituido por `MS Laser A` y `MS Laser A 2`). |
| `804/814/830/840/852` | `FF 11`..`FF 15` (`KcBoxB`) | Cajas de interfaz fuera de cámara (`x=-336..-110, y=-276..-28`), sin eventos. |
| `818/843/854` | `Counter`, `Final Fall Background`, `Fade` | Contadores sin eventos en este frame. |
| `827` | `Active` | Resto fuera de cámara `(-199, -206)`, sin eventos. |
| `839` | `Active object 6` | Copia de Metal Sonic sin eventos en este frame. |
| — | Grupos `4`–`13` (`#114–#144`) | Tails volando (G4), grupos vacíos (G5, G7–G9, G11–G12), vidas (G6), `flight cancel` (G10), Discord (G13). |

### 1.3 Datos de movimientos integrados decodificados del `.mfa`

| Objeto | Movimiento | Parámetros decodificados (bytes crudos del frame 8) |
|---|---|---|
| `Active object 7` (`833`) | Path (`id=5`, `move_at_start=1`, 5 pasos) | Desde `(266,-99)`: `(-1,-57)` spd 50 dir 8 → `(-4,-22)` spd 30 dir 8 → `(-6,-12)` spd 15 dir 10 → `(-7,-8)` spd 12 dir 11 → `(-8,-6)` spd 6 dir 12. Fin `(240,-204)` (siempre fuera de vista). Flag header `0x0100` (posiblemente *reverse*/*loop*, sin confirmar). |
| `Active object 20` (`855`) | Path (`id=5`, `move_at_start=1`, 1 paso) | Desde `(-82,91)`: `dx=+492, dy=+286` → `(410,377)`, `length=569 px`, `spd=100`, `dir=29`. Detenido en `#32`, arrancado en `#62`. |
| `D1`..`D6` | Bouncing Ball (`id=4`, `move_at_start=1`) | `D1`: dir `27`, spd `60`; `D2`: dir `28`, spd `54`; `D3`: dir `29`, spd `43`; `D4`: dir `28`, spd `51`; `D5`: dir `30`, spd `76`; `D6`: dir `31`, spd `47`. (En Fusion: `0`=E, `8`=N, `16`=W, `24`=S; dir `27–31` = SE → casi E.) |
| `deathed egg 4` (`815`) | Bouncing Ball (`id=4`, `move_at_start=1`) | Inicial: dir `10` (NW), spd `2`. En `#69`: dir `24` (`1<<24`, S), spd `2`. |
| `ISLAND` (`826`) | Bouncing Ball (`id=4`, `move_at_start=1`) | Dir `8` (N), spd `0`. Se mueve por evento en `#81`. |
| `AO1`/`AO3`/`AO8` | Bouncing Ball (`id=4`, `move_at_start=1`) | Inicial: `AO1` dirs `{13,15}` spd `7`; `AO3` dirs `{13,14}` spd `3`; `AO8` dirs `{12,14}` spd `4`. Detenidos en `#32`. En `#102`: dirs `{13,14,15}` (`0xE000`), spd `8 + Random(4)`. |
| `Smoke` (`824`) | Bouncing Ball (`id=4`, `move_at_start=1`) | Inicial: dirs `5..11` spd `9`. En `#71` (inactivo): dirs `10..17` (`0x0003FC00`). |
| `Active 3` (`831`) | `pinball.mvx` (21 B) | Bytes `[0, 46, 0, 0, 0, 1, 0, 0, 0, 16, 0, 0, 0, 0, 16, 0, 0, 1, 0, 0, 0]`. Hipótesis (sin confirmar): velocidad inicial `46`, gravedad `16`. |
| `Active object 5` (`837`) | `pinball.mvx` (21 B) | Bytes `[0, 0, 0, 0, 0, 0, 0, 0, 0, 25, 0, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0]`. Nunca se mueve con física pinball porque `#59` fija su posición cada tick hasta que `#45` lo destruye. |

*(En Clickteam Fusion, la velocidad de Bouncing Ball/Path es `speed / 8` px por tick de 60 Hz ≈ `0,125 × speed` px/tick, sin confirmar exactamente con el multiplicador a 47 FPS.)*

---

## 2. Línea de tiempo (ticks lógicos del original)

Conversión orientativa: `s (47 Hz) = t / 47` | `t (60 Hz escalado) = round(t × 60 / 47)`.
Valores continuos `t = 0`:
- **Audio de fondo (`#4`):** `metal_attacks_cutscene_2007` (`efectos` no, `musica/metal_attacks_cutscene_2007.ogg`), **canal 32**, **volumen 80**.
- **Tornado (`#104`):** `D = (D + 5) mod 360`; `Y = 193 + Sin(D) * 3` (siempre activo). `Active 2` sigue a `Character + (0, -10)`.
- **Nubes (`#50–#56`):** `A -= speed * CloudSpeed`, `B -= speed * CloudSpeedY`, con `speed = {Small: 1, SmallMedium: 2,5, Medium: 4, Large: 6}`. Si `X < -(XLeft - ActionY)` → `A = 320 + (XLeft - ActionY)` (`#52`, ver defecto §6). Si `Y < -50` → `B = 280` (`#56`).
- **Trozos `D1`..`D6` (`#95–#101`):** activos desde `t = 0` por `move_at_start=1`, con `Explosion 2` cada tick hasta `D3.X > 350` (`#101`), que los destruye. `D3` recorre `553 px` (`-203 → 350`) a `~4,5 px/tick` (`43/8 × cos(33,75°)`) → `t ≈ 123` (aprox., depende del factor de velocidad de Fusion).
- **`ME` destellos (`#90–#92`):** cada tick crea `Active object 32` en `ME 2 + (-30+Random(60), -30+Random(60))` (antes de `#93`) o en `ME + (-30+Random(60), -30+Random(60))` (tras `#93`). Se destruye al terminar su `anim[0]`.

| Tick lógico `t` | ≈ s (47 Hz) | Eventos | Qué ocurre / condición / fórmula exacta |
|---:|---:|---|---|
| `0` | `0,0 s` | `#1–#4, #6–#8, #11, #32, #44, #50, #53, #66, #79, #103, #106, #108` | FPS = `47`. Música `metal_attacks_cutscene_2007` canal 32 vol `80`. `Fade In` (`813`) destruido → **fade-in de 500 ms** desde `RGB(0,0,8)`. Ocultos: `Active 12`, `MS Laser A 2`, `MS Laser A`, `AO5`. Detenidos: `AO20`, `Qualifier:5`, `Active 3`. Destruidos: `Rocket` (plantillas). Cámara X = `expr_6 / 2` (`160`). `CloudSpeed = 1`, `CloudSpeedY = 0,1`. `AO9.C = 193`, `AO44.A = 321`, `ME2.H = -39`. |
| `0 → 141` | `0,0 → 3,0 s` | `#34–#35` | `Super Sonic` (`808`): desde `(19, -21)` avanza `X += 1` si `X < 160` y `Y += 1` si `Y < 120` → **141 ticks** exactos hasta `(160, 120)`. |
| `141` (o `180` a 60 Hz) | `3,0 s` | `#12` | `Timer >= 3000 ms` y `< 10000 ms`: se muestra `Active 12` («PRESS P TO SKIP») en `(17, 212)`. |
| `141 → 191` | `3,0 → 4,1 s` | `#36` | `Super Sonic` en `(160, 120)`: `AltVal A += 1` por tick. |
| `192` | `4,1 s` | `#37` | `Super Sonic.A > 50`: mueve `Sensor - Mask` a `(160, 120)`, crea `Super Sonic 2` en `(160, 120)` y destruye `Super Sonic`. Al quedar `Sensor - Mask.Y = 120 > 0`, **arranca `AO9.A += 1`/tick (`#41`)**. |
| `192 → 210` | `4,1 → 4,5 s` | `#40` | `CloudSpeedY` sube `+0,05`/tick de `0,1` a `1,0` (18 ticks). |
| `192 → 392` | `4,1 → 8,3 s` | `#38–#39` | `CloudSpeed` baja `-0,005`/tick de `1,0` a `0,0` (200 ticks). |
| `392` | `8,3 s` | `#102` | `AO9.A >= 200` (solo 1 vez): los 18 Flickies (`Qualifier:5`) arrancan con `speed = 8 + Random(4)`, `dir = 13..15` (`0xE000`, izquierda ligeramente arriba). |
| `443 → 641` | `9,4 → 13,6 s` | `#42` | `250 < AO9.A < 450` (199 ticks): `AO9`, `MS Laser A 2` y `MS Laser A` avanzan **`X += 1`/tick** (`AO9`: `-68 → 131`; `MS Laser A 2`: `-239 → -40`; `MS Laser A`: `-233 → -34`). |
| `470` (o `600` a 60 Hz) | `10,0 s` | `#13` | `Timer >= 10000 ms`: destruye `Active 12` («PRESS P TO SKIP»). |
| `642` | `13,7 s` | `#43, #46–#47` | `AO9.A >= 450`: `.Character Animation.C = 25` y flag `0` ON; muestra `AO5` (en `AO9 + (34, -56) ≈ (165, 137)`); oculta `Active 2`. `CloudSpeedY` baja `-0,05`/tick a `0` (18 ticks) y `CloudSpeed` sube `+0,05`/tick a `1` (20 ticks, mientras `AO9` siga en `anim[0]`). |
| `692` | `14,7 s` | `#58, #60` | `AO9.A >= 500` y `AO9.flag[4]` OFF: `ME 2` (en `X = AO9.X + 22 ≈ 153`, `Y = -39`) empieza a bajar **`Y += 1`/tick** mientras `Y < AO9.Y - 83` (`≈ 110`). Recorrido `≈ 149 px` → **~149 ticks** (±3 px por `Sin(D)*3`). |
| `≈ 841` | `≈ 17,9 s` | `#61, #107, #109` | `ME 2.Y == AO9.Y - 83`: enciende `ME 2.flag[99]` (`ME 2` oscila con el Tornado) y empieza `AO9.B += 1`/tick (hasta `60`). |
| `≈ 901` | `≈ 19,2 s` | `#62, #63` | `AO9.B == 60`: SFX **`son3k_028b`** (`efectos/son3k_028b.wav`); `AO7.flag[0]` ON (`AO7.A += 1`/tick); arranca **`AO20`** (Metal Sonic embiste, Path `(-82,91) → (410,377)`, spd `100`, `~45–57 ticks`). |
| `≈ 1042` | `≈ 22,2 s` | `#64, #59, #67, #77` | `AO7.A > 140` (`141`): muestra `MS Laser A 2`; `AO9 → anim[1]`; crea `Rocket` en `AO9 + (27, -10) ≈ (158, 183)` (ver bug §6: `Rocket.A = -10` antes de `Create`); `AO9.flag[5]` ON (`AO5 → anim[1]`, `AO9.F += 1`); SFX **`son3k_003b`** y **`39short`**. `Rocket` (`#59`): `A += 1`, `Y += A/4`, `X += B/6`, `B -= 1`. Cada `30 ms` (`#67`): `Explosion` en `Rocket + (±25, ±25)`. |
| `≈ 1052` | `≈ 22,4 s` | `#65` | `AO7.A > 150` (`151`): oculta `MS Laser A 2` (visible 10 ticks). |
| (durante `anim[1]`) | — | `#45` | Cuando `AO9.anim[1]` alcanza frame `>= 28`: `Active 3` (Sonic sorprendido) pasa a `AO5 + (0,0)`, al frente (`code=57`), arranca `pinball.mvx`, y destruye `AO5`. *(Duración de `anim[1]` depende de la rampa `velocidad_min=10 → max=80` de Fusion; estimar con prueba visual.)* |
| `≈ 1102` | `≈ 23,4 s` | `#68, #72, #73, #74` | `AO7.A > 200` (`201`): muestra `MS Laser A`; `.Character Animation.C = 18` y flag `0` OFF; `AO9.flag[4]` ON (`#74`: `E += 1`, `X -= E/15`, `Y += 1`, `C += 1` + `#72`: `Explosion` cada `30 ms` en `AO9 + (35±15, -40±15)`); `Sensor - Mask.flag[0]` ON y `A = -20` (`#73`: `A += 1`, `Y += A/4`, `X -= 2`); `ME 2.flag[99]` OFF; oculta `Active 2`; SFX **`son3k_003b`** y **`39short`**. |
| `≈ 1112` | `≈ 23,7 s` | `#69, #75–#76, #88–#89, #94` | `AO7.A > 210` (`211`): oculta `MS Laser A` (visible 10 ticks); `ME 2.flag[1]` ON (`#75–#76`: `A += 1`, `Y += A/25`, cae acelerando); `deathed egg 4` arranca (`code=5`, `speed=2`, `dir=24` abajo) con `Sonic 2 Boss Explosion` cada tick (`±20 px`, destruida en `frame > 7`). |
| `≈ 1199–1210` | `≈ 25,5–25,7 s` | `#93` | `ME 2.Y > 260`: enciende `ME.flag[5]` (destellos pasan de `ME 2` a `ME`). |
| `≈ 1204–1216` | `≈ 25,6–25,9 s` | `#78` | `ME 2.Y > Storyboard.expr_5 + 55` (`279` si alto `224`, `295` si alto `240`): destruye `ME 2`; `AO44.flag[0]` ON. *(Desde `Y≈110`, `k≈92` ticks con división flotante ó `~104` con entera.)* |
| `≈ 1204 → 1324` | `≈ 25,6 → 28,2 s` | `#80–#81` | `AO44.C < 120` (**120 ticks**): `AO44.B = (B + 3) mod 360`, `AO44.A -= 1` (`321 → 201`), `AO44.Y = A + Cos(B) * 4`, `ME.Y = AO44.Y - 18`, `Qualifier:1` (nubes) `B -= 1`, `ISLAND.Y -= 0,7` (`289 → 205`, `84 px`). |
| `≈ 1324 → 1525` | `≈ 28,2 → 32,4 s` | `#82` | `AO44.C == 120`: `AO44` se va en diagonal abajo-derecha (`A += 1`, `X += 1`), `ME.X += 1`, `ME.Y = AO44.Y - 18` (`#80` pisa el `ME.Y += 1` de `#82`), `AO44.D += 1`/tick. |
| `≈ 1525` | `≈ 32,4 s` | `#83, #84` | `AO44.D > 200` (`201`): crea `Fade In 2` (`838`, `427×263`, color `RGB(0,0,8)`, **fade-out `450 ms`**). Mientras `D > 200` y `vol(32) > 0`, **baja volumen canal 32 en `-2`/tick** (`80 → 0` en **40 ticks**, hasta `t ≈ 1565`). |
| `≈ 1571–1572` | `≈ 33,4 s` | `#110–#112` | `AO44.D > 246` / `> 247`: detiene `metal_attacks_cutscene_2007` (3 acciones redundantes). |
| `≈ 1574` | `≈ 33,5 s` | `#85` | `AO44.D > 249`: pone volumen del canal 32 a `100` (ver defecto §6). |
| `≈ 1575` | `≈ 33,5 s` | `#86–#87` | `AO44.D > 250`: `Storyboard code=16 [60]` (FPS = `60`) y cambio de frame (ver §5). |

*(Nota: los tiempos de `Timer` en `#12` y `#13` son independientes del FPS; `every 30 ms` en `#67`/`#72` equivale a `~1,8` ticks a 60 Hz → `2 ticks` si se discretiza o acumulador de `30 ms`.)*

### 2.1 Resumen de audio (`port/assets/audio/audio.json`)

| Evento | Nombre en `.mfa` | `id` en `audio.json` | Archivo | Canal / Vol |
|---|---|---|---|---|
| `#4` | `Metal Attacks Cutscene (2007)` | `metal_attacks_cutscene_2007` | `musica/metal_attacks_cutscene_2007.ogg` | Canal `32`, vol `80` (`-2`/tick en `#84`, `stop` en `#110–#112`, vol `100` en `#85`) |
| `#62` | `son3k_028b` | `son3k_028b` | `efectos/son3k_028b.wav` | SFX (entrada Metal Sonic) |
| `#64`, `#68` | `son3k_003b` | `son3k_003b` | `efectos/son3k_003b.wav` | SFX (láser/impacto 1 y 2) |
| `#64`, `#68` | `39short` | `39short` | `efectos/39short.ogg` | SFX (impacto 1 y 2) |

---

## 3. Cámara y encuadre

- **Frame en el `.mfa`:** `320 × 480`, **ventana de la app:** `427 × 224`.
- **`#66` (`Start of Frame`):** `Storyboard code=8 [Storyboard.expr_6 / 2]` = centra la cámara horizontalmente en `X = 320 / 2 = 160` (`expr_6` = ancho del frame o `XRightFrame` acotado a `320`). Nunca se vuelve a mover la cámara durante la cinemática.
- **Vertical:** la cámara arranca arriba (`Y = 0`), mostrando `y = 0..224` (o `0..240`). `Storyboard.expr_5` = `YBottomFrame` (`224` en ventana `224`, `240` en vista `240`), usado en `#78` para destruir `ME 2` cuando sale por abajo (`> expr_5 + 55`).
- **Encaje en las vistas del port** (decisión *«Escala de las escenas»*, `docs/DECISIONES.md:827`, escala entera `×3` sin estirar ni aplastar):

| Vista del port | Área de frame visible (escala 1:1) | Cómo encuadrar el área activa `320 × 240` (`x = 0..320`, `y = 0..240`) |
|---|---|---|
| `320 × 240` (4:3) | `320 × 240` | Encaje exacto centrado en `x = 160, y = 120`. |
| `384 × 240` (16:10) | `384 × 240` | `x = -32..352`, `y = 0..240` (o bandas laterales de `32 px` color fondo/negro; **recomendado:** mostrar cielo y nubes en esos `32 px` o bandas negras si los *flashes* `MS Laser A / A 2` de `320×240` dejan borde). |
| `427 × 240` (16:9) | `427 × 240` | `x = -53..374`, `y = 0..240` (bandas laterales de `~53 px` o fondo extendido). **Importante:** `MS Laser A / A 2` miden `320×240` (`hs=[0,0]`) y tras `#42` quedan en `X = -34 / -40`; en el port centrar o cubrir el ancho completo de la vista al mostrar el flash. `Fade In` / `Fade In 2` ya miden `427 × 263`, cubren las 3 vistas. |

*(En el original, `y = 240..480` nunca entra en cámara: solo se usa como zona de espera de `ISLAND` (`289`), `AO44` (`321`), `ME` (`302`) y `Active 3` (`374`) antes de subir.)*

---

## 4. El objeto `Character` (`kcpica`) y `./Data.sk`

- **Eventos `#1`, `#14–#29`:** `Ini` intenta abrir `./Data.sk` y `Character` (`kcpica`) carga `'./Sprites/0/' + Str$(C) + '.' + Str$(D - 1) + '.bmp'`, leyendo `Anim.Rotate/Frame/Maximum/Loop/Timer/Pause/Speed` de `[<C>]` en `Data.sk`. Las animaciones que el frame pide son:
  - `C = 20` (`#32`, al inicio, caída/planeo inicial)
  - `C = 25` (`#43`, cuando `AO9.A >= 450`, de pie en el Tornado)
  - `C = 18` (`#68`, al ser golpeado por el segundo láser)
- **Verificación en disco:**
  - `C:/ProyectosNE/SXGPC/original/juego/Sonic XG Classic Community's Cut/` solo contiene `Sonic XG Classic Community's Cut.exe`. No existe carpeta `Sprites/` ni archivo `Data.sk`.
  - `decompiled/.../Packed Data/` solo contiene extensiones (`.mfx`), filtros (`.ift`/`.sft`), `cctrans.dll`, `mmfs2.dll` y `pinball.mvx`. Tampoco hay `Sprites/` ni `Data.sk` ni *binary files* (`binary_files: []` en el header del `.mfa`).
- **Qué se ve realmente en el original:** `Character` no dibuja nada (queda invisible). En su lugar, la escena **ya usa sprites Active nativos**:
  - `Active 2` (`820`, Sonic cayendo boca abajo, `7590.png`) sigue a `Character + (0, -10)` en `#104` y se oculta al llegar al Tornado (`#43`) y al segundo impacto (`#68`).
  - `Active object 5` (`837`, Sonic de pie sobre el Tornado) se muestra en `#43`, cambia a `anim[1]` en `#77` y es sustituido por `Active 3` (`831`, Sonic sorprendido) en `#45`.
- **Propuesta para el port:** **no implementar `Character` (`kcpica`), `Data.sk` ni `.Character Animation`**. Mantener `Sensor - Mask` (o un punto lógico invisible) como ancla de `Active 2`, usando directamente los sprites exportados en `port/assets/death_egg_fall/`. Solo si se desea mostrar una pose adicional para `C = 18` (golpeado, tras `#68`), se puede reutilizar el frame de daño de `PlayerSkin_Sonic` en `port/assets/final_fall/animations.json` (handle `372`), `PlayerSkin_Tails` (`385`) o `Knuckles`, según `GlobalVal(1:B)`; si se busca fidelidad estricta al ejecutable original, basta con `Active 2` + `Active object 5` + `Active 3`.

---

## 5. Final y salto manual

| Evento | Condición | Acciones | Destino en el `.mfa` (índice / handle / nombre) |
|---|---|---|---|
| `#86` | `GlobalVal(1:B) <= 1` (Sonic=`0` o Tails=`1`), `AO44.D > 250` | `Storyboard code=16 [60]`; `Storyboard code=2 [frame(3)]` | Handle `3` → **`Final Fall Act 1`** (índice `9`) |
| `#87` | `GlobalVal(1:B) == 2` (Knuckles), `AO44.D > 250` | `Storyboard code=16 [60]`; `Storyboard code=2 [frame(47)]` | Handle `47` → **`Knuckles' Final Fall Cutscene`** (índice `52`) |
| `#113` | Tecla **`P`** (`key(80)`) | `Storyboard code=2 [frame(3)]`; `Sound code=3` (stop all samples); `Storyboard code=16 [60]` | Handle `3` → **`Final Fall Act 1`** (índice `9`), incluso si el personaje es Knuckles (ver defecto §6) |

---

## 6. Defectos del original encontrados (regla 11b)

| Evento / Objeto | Defecto en el `.mfa` | Corrección propuesta en el port |
|---|---|---|
| `#1, #14–#29` (`Character`, `Ini`, `./Data.sk`) | Carga `./Data.sk` y `./Sprites/0/*.bmp` que no existen en el juego distribuido. Código muerto heredado de un motor antiguo (Sonic Worlds/similar). | No portar `kcpica` ni `Data.sk`; usar `Active 2`, `AO5` y `Active 3` (ver §4). |
| `#52` (`Qualifier:1`, nubes) | Usa `XLeft(...) - ActionY(...)` (el autor puso `ActionY` en lugar de `XRight` o `XAction` para el ancho de la nube). | Confirmar si es `ActionY` real en el `.mfa` o mapa de `OBJECT_EXPR_NAMES` en `mfa_reader.py`; en el port hacer *wrap* horizontal con el ancho real del sprite de cada nube. |
| `#64` (`Rocket`) | Asigna `Rocket.AltVal A = -10` **antes** de `Create('Rocket')`; al no haber instancias previas (se destruyen en `#66`), la nueva nace con `A = 0`. | Decidir si replicar `A = 0` (como se juega en el original) o aplicar `A = -10` para el arco inicial hacia arriba pretendido. |
| `#66` (`MS Laser A`, `MS Laser A 2`) | Los láseres se colocan en `(-233, 0)` y `(-239, 0)` y solo avanzan `+199 px` en `#42` → quedan en `X = -34` y `-40`, recortando ~34–40 px a la derecha de un frame de `320 px`. | En el port, dibujar el flash de láser cubriendo toda la vista (`384×240` / `427×240` / `320×240`). |
| `#71` (`Smoke`) | Condición `Special (ot=-1, code=-2)` = **Never** (código muerto): el humo del Tornado dañado nunca aparece. | No portar salvo decisión de diseño de Zuy para reactivarlo cuando `AO9.flag[4]` esté ON. |
| `#82` (`ME`) | Suma `ME.Y += 1`, pero `#80` ya sobreescribe `ME.Y = AO44.Y - 18` en cada tick (acción redundante). | Ignorar `ME.Y += 1` en `#82`; mantener `ME.Y = AO44.Y - 18`. |
| `#85` (`Sound`) | Al llegar `AO44.D > 249` (tras bajar el volumen a `0` y detener la música en `#110–#112`), restaura el volumen del canal 32 a `100`. | Restablecer el volumen maestro/canal solo al iniciar la siguiente escena; no subirlo justo antes de salir. |
| `#95–#101` (`D1`..`D6`) | Tienen `move_at_start=1` desde `t = 0`, por lo que salen volando a los `~2 s` del inicio (mientras `Super Sonic` aún baja), muy antes de que caiga `deathed egg 4` (`t ≈ 1112`). Parece resto de una versión anterior de la escena. | Comprobar visualmente en el original si los trozos cruzan al principio; decidir si se conservan en `t = 0` o se disparan junto a `deathed egg 4` (`#69`). |
| `#110–#112` (`Sound`) | Tres eventos casi idénticos deteniendo `Metal Attacks Cutscene (2007)` (`D > 246`, `> 247`, `> 247`). | Un único `stop` al terminar el fade-out. |
| `#113` (tecla `P`) | Salta siempre a `frame(3)` (`Final Fall Act 1`), incluso jugando con Knuckles (`GlobalVal(1:B) == 2`), saltándose `Knuckles' Final Fall Cutscene` (`frame(47)`). | Con Knuckles (`GlobalVal(1:B) == 2`), considerar saltar a `frame(47)` como en `#87`. |
| `#44 / #45` (`Active 3`) | El sprite `1062.png` queda visible hasta salir de cámara con `pinball.mvx`; `#45` reutiliza un objeto llamado `Active 3` con movimiento de extensión. | Simular la caída parabólica simple en el port sin depender de `pinball.mvx`. |

---

## 7. Códigos sin confirmar (para verificar si hace falta)

- `Storyboard (ot=-3, code=16) [47 / 60]`: interpretado como *Set frame rate* (sin confirmar en `mfa_reader.py`).
- `Active (ot=2, code=82) []` en `#81` (`ISLAND`) y `#88` (`Sonic 2 Boss Explosion`, `deathed egg 4`): acción sin parámetros no listada en `docs/` ni en `mfa_reader.py`; hipótesis: *Paste/Add backdrop*, *Stop/Restore* o *orden de dibujo*.
- Offsets de `pinball.mvx` (`Active 3`, `Active object 5`) y bit `0x0100` del header de Path Movement (`Active object 7`): hipótesis sin confirmar en documentación de `pinball.mvx`.
- Factor exacto de velocidad de Bouncing Ball/Path a `47 FPS` (referencia estándar Fusion: `speed / 8` px/tick a 60 Hz).
- `Special (ot=-1, code=3)` en `#2–#3` vs `#113` (`Sound code=3` = *Stop all samples*).

---

## Archivos creados y modificados

- **Creado:** `docs/eventos/death-egg-fall.md`
- **Modificado:** ninguno
- *(Nota: guiones temporales de lectura dejados en `port/.scratch/` — ignorados por git.)*
