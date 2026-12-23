# Introducción (escena 0) y transición del Título (escena 1)

Volcado fuente: `SonicXGClassic-compressed 16by9ONLY.mfa` (solo lectura).
Conversión de referencia: 60 ticks/s (`1 tick ≈ 16,67 ms`; `ticks ≈ ms × 0,06`).

---

## Escena 0: `Introduction` (427×240, 83 eventos)

### Inicio de escena (tick 0)

| Evento | Condición | Acción |
| --- | --- | --- |
| `#1` | Inicio de escena (`Storyboard -1`) | `GlobalVal(27:AB) = 0`, detiene muestras (`Sound code=1`), `Application Priority`, destruye `Presents` y `Sega`, abre `./Data.sk`. |
| `#2`, `#3` | `Run once` (`!File` / `File 'Data.sk'`) | Escribe `[stats] aspect = 0` en `Data.sk`. |
| `#4`, `#5` | `Once`, `[stats] window` (`0` / `1`) | Modo ventana / pantalla completa (`Storyboard 15` / `14`). |
| `#6`, `#7` | `Once`, `[stats] keyboard` (`0` / `1`) | Configura control (`Player code=8`). |
| `#8` | `Once`, `[stats] aspect == 0` | `GlobalVal(29:AD) = 0` (16:9). |
| `#18` | Inicio de escena | Detiene `Credits` y fija `bad guys! = Random(20)` (`0..19`; `0` ocurre **1 de cada 20 veces**, 5%). |
| `#20` | `bad guys! != 0` | `Active`, `Active 2`, `Active 3` → animación `0` (héroes). |
| `#21` | `bad guys! == 0` | `Active`, `Active 2`, `Active 3` → animación `1` (villanos) y traer al frente (`code=57`). |
| `#73` | `GlobalVal(29:AD) == 1` (4:3) | `Sega` en `(160, 120)`; `Background`, `Presents`, `Presents 2` → animación `0` (320×240). |
| `#74` | `GlobalVal(29:AD) == 0` (16:9) | `Sega` en `(215, 120)`; `Background`, `Presents`, `Presents 2` → animación `1` (427×240). |

### Línea de tiempo en ticks

| Tiempo (ms) | Tick aprox. | Evento | Qué ocurre |
| --- | ---: | --- | --- |
| `0` | `0` | `#1`, `#18`, `#20`/`#21`, `#73`/`#74` | Inicialización, sorteo de corredores (`bad guys!`), selección 16:9/4:3. |
| `250` | `15` | `#9` | Crea `Sega` en `(160, 120)` (`#73`/`#74` la reposicionan según `AD`). Fija volumen del **canal 32 a 100** (`Sound code=17 [32, 100]`). Reproduce `sonic 3d blast (...` (`Sound code=0`). **SIN CONFIRMAR:** el volcado no indica si `code=0` usa el canal 32 o un canal libre. |
| `250` (`comp=56`) | `15` | `#10` | Con `Special code=-26 [1, 16]` (probabilidad 1/16, 6,25%), detiene `sonic 3d blast (...` y reproduce `SEGA!`. **SIN CONFIRMAR:** significado exacto de `comparison=56` en el volcado de `mfa_reader.py`. |
| `500` | `30` | `#22` | Empieza a sumar `+1` por tick a `Background.AltVal(A)`. |
| `750` | `45` | `#11` (héroes) | Arrancan hacia la **derecha** (`direction(1)` = dir 0): `Active` vel. **90**, `Active 2` vel. **70**, `Active 3` vel. **80**. |
| `750` | `45` | `#12` (villanos) | Arrancan hacia la **derecha** (`direction(1)` = dir 0): `Active` vel. **75**, `Active 2` vel. **50**, `Active 3` vel. **60**. |
| `1500` | `90` | `#13` (ambos) | `Active` cambia a la **izquierda** (`direction(65536)` = dir 16). |
| `1640` | `98` | `#14` (héroes) | `Active 3` cambia a la **izquierda** (`direction(65536)` = dir 16). |
| `1800` | `108` | `#15` (héroes) | `Active 2` cambia a la **izquierda** (`direction(65536)` = dir 16). |
| `1800` | `108` | `#16` (villanos) | `Active 3` cambia a la **izquierda** (`direction(65536)` = dir 16). |
| `2200` | `132` | `#17` (villanos) | `Active 2` cambia a la **izquierda** (`direction(65536)` = dir 16). |
| `~2583` (`AltVal(A) == 125`) | `~155` | `#23` | `Background` activa el flag 0 (`code=35 [0]`) para `#26` y destruye `Sega` (`code=24`). |
| `~2583+` (flag 0) | `~155+` | `#26` | `Background` sube su semitransparencia en `+5` por tick (`code=39`, `0` opaco a `128` invisible) y multiplica su escala uniforme por **`1.07`** cada tick (`code=85`, param `0`, desde su esquina superior izquierda). |
| `~3250` (`AltVal(A) == 165`) | `~195` | `#24` (4:3) / `#25` (16:9) | Activa `Group 3` (truco `HOPE`, `#50`), destruye `Background`, pone `Counter 2 = 1` y crea `Presents` (4:3) o `Presents 3` (16:9) en `(0, 0)`. |
| `AltVal(A)==165` + 60 ticks | `~255` | `#31` | Reproduce `Titlescreen` en el **canal 32** (`Sound code=11`). |
| `AltVal(A)==165` + 150 ticks | `~345` | `#27` | Destruye `Presents` y `Presents 3`. |
| `AltVal(A)==165` + 180 ticks | `~375` | `#28` (4:3) / `#29` (16:9) | Crea `Presents 2` (4:3) o `Presents 4` (16:9) en `(0, 0)`. |
| `AltVal(A)==165` + 340 ticks | `~535` | `#30` | Destruye `Presents 2` y `Presents 4`. |
| `AltVal(A)==165` + 400 ticks | `~595` | `#32` | Pasa a la siguiente escena (`Title Screen`, `Storyboard code=0`). |

### Fundidos propios de los objetos (leídos del `.mfa`)

| Objeto | Fundido de entrada | Fundido de salida |
| --- | ---: | ---: |
| `Sega` (logo) | `300 ms` (`18 ticks`) | `250 ms` (`15 ticks`) |
| `Presents 3` (autores 16:9, imagen `8181`) | `500 ms` (`30 ticks`) | `500 ms` (`30 ticks`) |
| `Presents 4` (personajes 16:9, imagen `8888`) | `500 ms` (`30 ticks`) | `500 ms` (`30 ticks`) |

### Atajo de salto (`#34`–`#36`) y truco (`#37`, `#50`)

- `#34`: si `60 < Counter 2 < 360`, `Counter 3 == 0` y el jugador pulsa `joystick(16)`, pone `Counter 2 = -1` y `Counter 3 = 1`.
- `#35`–`#36`: `Counter 3` suma `+1` por tick; al superar `40`, salta a `Title Screen` (`Storyboard code=0`).
- `#37`: si `GlobalString(A) == 'SAVE TAILS'`, reproduce `blast from the past` y fija `Counter 3 = 40` (salta en el siguiente tick).
- `#50` (`Group 3`, activado por `#24`/`#25`): mantener `H+O+P+E` (`72, 79, 80, 69`) reproduce `Sound_Ring` y fija `GlobalVal(27:AB) = 1`.

### Corredores (posiciones iniciales y velocidades de animación)

Posiciones iniciales en `Layer 1` (frame 0):
- `Active` (obj 1): `(-42, 125)` — anim `0` (héroes): 8 cuadros dir 0 y 8 dir 16, vel. `50`; anim `1` (villanos): 2 cuadros dir 0 y 2 dir 16, vel. `36`.
- `Active 2` (obj 7): `(-88, 124)` — anim `0` (héroes): 8 cuadros dir 0 y 8 dir 16, vel. `35`; anim `1` (villanos): 4 cuadros dir 0 (`9988, 9992, 9993, 9992`) y 4 dir 16 (`9994, 9996, 9995, 9996`), vel. `30`.
- `Active 3` (obj 6): `(-58, 119)` — anim `0` (héroes): 4 cuadros dir 0 y 4 dir 16, vel. `32`; anim `1` (villanos): 4 cuadros dir 0 y 4 dir 16, vel. `40`.

**SIN CONFIRMAR:** equivalencia exacta de la velocidad de movimiento de Fusion (`code=6`, escala 0–100) en px/tick, e identidad nominal de los tres personajes de la animación `1` (villanos).

---

## Escena 1: `Title Screen` (antes del aviso / `PRESS START`, 48 eventos)

| Evento / Objeto | Detalle |
| --- | --- |
| `#1` (`Start of Frame`) | Arranca el scroll horizontal hacia la izquierda (`direction(65536)`) en capas `4` (vel. `1`), `3` (vel. `2`), `2` (vel. `3`) y `1` (vel. `4`). Destruye `LevelCard_Fade 2` (imagen `8643`, blanco `#F8FCF8` 444×254). Abre `./Data.sk` y detiene `Credits`. |
| `#2`, `#3` | Lee `[stats] aspect` y fija `GlobalVal(29:AD)`. |
| `#4` | `Timer == 400 ms` (`~24 ticks`) con `!4`: desplaza `5` (`X - 1`). |
| `#5`–`#11` | Scroll continuo de nubes (`Active object 3`, 1 px/tick, wrap `+640`; `Active object 4`, 1 px/2 ticks, wrap `+320`; `Active object 5`, 1 px/6 ticks, wrap `+320`). |
| `#12`–`#15` | Cuando `1` llega a `X == -760`, cada `200 ms` (`12 ticks`) reduce la dirección de `1`–`5` hasta detenerlos (`code=4`) en dir `1`. |
| `#19` | Si `Titlescreen` no está sonando, reproduce `twinkie star`. |
| `#40` (4:3) / `#41` (16:9) | Coloca emblema `Active object 21` (imágenes `4307`, `358`, vel. `100`, `repeat_frame=1`) en `(16, -7)` / `(69, -7)`, logo `Active` en `(160, 149)` / `(213, 149)`, aviso `Active 2` en `(160, 214)` / `(213, 214)`, y créditos `Active 3` en `(80, 224)` / `(133, 224)`. |
| Destellos (`Active object 19`, obj 22) | Instancia en `(332, -4)` (`Layer 0`), imágenes `3995` y `3996` (11×11, hotspot `[5, 5]`), velocidad `36`, bucle infinito (`repeat=0`). Sin eventos propios en esta escena. |
| `#16`–`#18` (al pulsar tecla) | Cuando `Active object 21.AltVal(A) == 0`, fija `AltVal(A) = 1`, crea `LevelCard_Fade 3` (imagen `8674`, blanco `#F8FCF8` 445×254) en `(-6, -9)` y cambia `Active 2` a animación `1` (vel. `50` vs `4`). Cada tick suma `+2` a `AltVal(A)` y baja volumen del canal `32` (`100 - AltVal(A) * 2`) hasta `>= 50` (**25 ticks**, `~0,42 s`), pasando a la siguiente escena (`Storyboard code=0`). |

---

## Defectos del original (regla 11b)

1. **Escena 0, `#2` y `#3`:** ambas ramas (`!File 'Data.sk'` y `File 'Data.sk'`) escriben `[stats] aspect = 0`, sobrescribiendo la preferencia 4:3 si el archivo ya existía. En el port no debe pisarse la relación de aspecto guardada.
2. **Escena 0, `#9`:** crea `Sega` en `(160, 120)` mientras `#74` la mueve a `(215, 120)` en 16:9; además, en el frame ya existen dos instancias de `Sega` en `(89, 278)` y `(0, 0)` que `#1` destruye al inicio.
3. **Escena 0, `#24`–`#25` y `#28`–`#29`:** `Presents`/`Presents 2` ya tienen animación `1` para 16:9 (que `#74` selecciona), pero `#25` y `#29` crean objetos aparte (`Presents 3` y `Presents 4`).
4. **Escena 1, `LevelCard_Fade 3`:** existe una instancia estática en `Layer 0` en `(0, 0)` (además de la instancia en `Layer 2` en `(-10, 245)`), y `#16` crea una tercera en `(-6, -9)`. En el port basta un único fundido blanco sobre la escena.
5. **Escena 1, `#1` y `#19`:** la música `Titlescreen` se inicia en la escena 0 (`#31`); si el jugador entra directo a la escena 1 o el bucle termina, `#19` reproduce `twinkie star` en lugar de reiniciar la música.
