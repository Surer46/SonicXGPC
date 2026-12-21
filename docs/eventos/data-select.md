# Análisis y propuesta de Data Select (A102)

Documento de análisis del frame 3 (`Data Select`, handle 22, 760×224) de **Sonic XG Classic: Community's Cut** (`SonicXGClassic-compressed 16by9ONLY.mfa`) y propuesta de diseño e integración para el port en Godot 4.7.2.

---

## 1. Qué hace el original

![Composición del frame Data Select original (760×224)](../img/data_select_original.png)

### 1.1. Disposición y navegación

El frame 3 mide **760×224** píxeles (4 capas con scroll `1.0×1.0`) y desplaza una cámara horizontal (`Camera`) sobre **5 columnas** identificadas por el contador `Selection`:

- `Selection == 0`: **NO SAVE** (`Active 4`, `nosavechar`, flechas `Active object 7`/`8`, etiqueta `NO SAVE` en `Active 11`).
- `Selection == 1..3`: **Ranuras 1, 2 y 3** (`Zone Window` 1–3, `levelselect` 1–3, `charselect 1..3`, marcos `Active 10`/`6`/`8`, anillo de esmeraldas `Active 5`/`7`/`9` y flechas de personaje/zona).
- `Selection == 4`: **DELETE** (`Active 3`, Robotnik `Active 2` con cartel `DEL`, etiqueta `DELETE` en `Active 12`).

Al iniciar el frame, `Selection` se fija en `1` (Ranura 1) y `Scroll Speed` en `8` (#136). Con izquierda y derecha (`joystick(4)` y `joystick(8)`) el jugador cambia `Selection` entre `0` y `4` (#21, #23); si el modo borrado está activo (`Active 2` flag 1 encendido), el desplazamiento a la izquierda se detiene en `1` para no llegar a `NO SAVE` (#22). La cámara interpola su posición X a 8 px/tick hacia la columna elegida: `160` para `NO SAVE`, `X('Zone Window')` (219) para la Ranura 1, `X('Zone Window 2') - 3` (385) para la Ranura 2, `X('Zone Window 3') - 3` (545) para la Ranura 3 y `600` para `DELETE` (#137–#153).

Los elementos de las columnas no seleccionadas se atenúan mediante semitransparencia (`AltVal A` entre `0` y `96`/`128` sobre los calificadores `Qualifier:1`, `Qualifier:2` y `Qualifier:4`, #26–#45). El título `DATA SELECT` (`Active object 5` en 16:9 / `Active object 28` en 4:3, #269–#270) va fijo en la parte inferior (`y = 210`). Para volver al menú principal (`Menu`, frame 2) solo responde la tecla **Backspace** (`key(8)`, #244).

### 1.2. Archivo, formato y claves de guardado

Al arrancar el frame, el objeto `Ini` se apunta al archivo **`./Data.sk`** en texto plano formato INI (#12). En el tick 2 (`Counter 3 == 2`, #14–#16) lee los datos de las tres ranuras desde las secciones **`stats1`**, **`stats2`** y **`stats3`**:

| Clave INI | Sección | Tipo / rango | Qué guarda y cómo se usa en Data Select |
|---|---|---|---|
| `save` | `stats1..3` | `0` o `1` | `0` = ranura vacía (`NEW`), `> 0` = partida guardada (#16, #87–#92). |
| `character` | `stats1..3` | `0`, `1`, `2` | Personaje: `0` = Sonic, `1` = Tails, `2` = Knuckles (#16, #110–#112). |
| `emeralds` | `stats1..3` | `0..7` | Cantidad total de esmeraldas (no cuáles). Controla la animación `0..7` de `Active 5`/`7`/`9` (#16, #110–#112) y se copia a `GlobalVal(7:H)` al cargar (#207–#209). |
| `lives` | `stats1..3` | entero (def. `3`) | Vidas restantes. Se lee en `Lives 1..3` (#16) y se carga en `Player lives` al continuar (#207–#209), pero **no se dibuja en pantalla** (los contadores están fuera de cámara en `y = -40..-22`). |
| `frame` | `stats1..3` | entero (frame 1-based) | Número de frame más avanzado alcanzado (escrito por cada nivel con `Storyboard.expr_8` si es mayor al guardado). En Data Select se convierte a zona con `((frame + 1) / 2) - 4` (#16), con techo `13` (#156). |
| `game complete1..3` | `stats1..3` | `0` o `1` | Marca de juego completado para la ranura 1, 2 o 3 (#201–#203). Si está activa al entrar en esa ranura, limpia los anillos gigantes `'0'`..`'56'` (#198–#200). |
| `bs` | `stats1..3` | `0..n` | Índice/estado de fase especial; se reinicia a `0` al borrar (#80). |
| `'0'`..`'56'` | `stats1..3` | `0` o `1` | Banderas de anillos gigantes ya recogidos por acto (ver `docs/DECISIONES.md`). Se ponen a `0` al borrar (`'0'`..`'53'`, #80), al reiniciar partida completada (`'0'`..`'56'`, #198–#200) y al entrar en `NO SAVE` (`'0'`..`'56'`, #204). |
| `aspect`, `flight cancel` | `stats` | `0` o `1` | Preferencias globales leídas también desde `./Data.sk` (#1–#2, #263–#264). |

**Qué NO guarda el original:** no guarda puntuación (`score`), tiempo de juego, anillos del acto, escudos, ni qué esmeraldas concretas se obtuvieron (solo el conteo `0..7`).

Además, los eventos de borrado (#79, #84) y partida nueva (#177, #180) invocan a `Blowfish Object` con clave `'07101989'` sobre `'./Data.ini'`, pero el objeto `Ini` trabaja sobre `'./Data.sk'` (#12), por lo que el cifrado nunca afecta al archivo real.

### 1.3. Elección de personaje, zona, borrado y copia

- **Personaje en `NO SAVE` o ranura vacía (`Save N == 0`):** arriba y abajo (`joystick(1)`/`joystick(2)`) ciclan `0 → 1 → 2` (Sonic, Tails, Knuckles) con vuelta circular (#48–#54 para `NO SAVE`; #95–#109 para las ranuras 1–3).
- **Zona en ranura guardada (`Save N > 0`):** el personaje queda bloqueado al guardado (#110–#112) y arriba/abajo recorren las zonas ya desbloqueadas en `levelselect` (`AltVal 3:D`), sin vuelta circular (#159–#160, #163–#164, #167–#168):
  - Con **Sonic** (`Character == 0`): desde `0` (`The Doomsday`) hasta `Zone N` (#158, #162, #166).
  - Con **Tails o Knuckles** (`Character != 0`): desde `1` (`Final Fall`) hasta `Zone N` (#157, #161, #165), excluyendo `The Doomsday`.
- **Borrado (`DELETE`, `Selection == 4`):**
  1. Pulsar botón 1 (`joystick(16)`) activa el modo borrado (`Active 2` flag 1 ON, #59). Robotnik cambia a animación 1 (#62) y sigue horizontalmente a la cámara sobre las ranuras 1–3 (#68–#71). Botón 2 (`joystick(32)`) cancela (#60).
  2. Sobre una ranura 1–3, botón 1 activa la confirmación (`Active 2` flag 2 ON, animación 2, #73–#74) si `levelselect` no está en animación `10` (ver defecto en §2).
  3. En confirmación, pulsar **derecha** (`joystick(8)`) cancela (#75) y pulsar **izquierda** (`joystick(4)`) confirma el borrado (#76–#78): pone los contadores de la ranura a valores iniciales (`save=0`, `character=0`, `emeralds=0`, `lives=3`, `zone=0`), reproduce el sonido `'54'` y escribe los ceros en `./Data.sk` (#80–#83).
- **Copia de ranura:** el original **no tiene** función de copiar partidas.

### 1.4. Destino al iniciar una partida

Al confirmar con botón 1 (`joystick(16)`), se reproduce el sonido de teletransporte (`WarpRing` o `Warp`), se atenúa la música (`SXGMENUS BLAKE ROBINSON`), se crea `Fade In 3` (#186–#189) y tras 100 ticks se salta al frame correspondiente:

| Caso | Condición | Variables globales fijadas | Frame de destino |
|---|---|---|---|
| **NO SAVE** (#172, #193–#194) | Sonic (`nosavechar.C == 0`) | `GlobalVal(1:B)=0`, `W=0`, `H=0`, `I=1` | Handle `49` → **`The Doomsday`** (índice 7). |
| **NO SAVE** (#172, #194) | Tails / Knuckles (`C != 0`) | `GlobalVal(1:B)=1/2`, `W=0`, `H=0`, `I=1` | Handle `9` → **`Death Egg Fall`** (índice 8). |
| **Partida nueva** (#174–#176, #191–#192) | Sonic (`New 2 == 0`) | `B=0`, `W=1..3`, `H=0`, `I=1`; escribe `frame=9` en INI | Handle `49` → **`The Doomsday`** (índice 7). |
| **Partida nueva** (#174–#176, #192) | Tails / Knuckles (`New 2 != 0`) | `B=1/2`, `W=1..3`, `H=0`, `I=1`; escribe `frame=9` en INI | Handle `9` → **`Death Egg Fall`** (índice 8). |
| **Partida guardada** (#207–#219) | `Zone N > 0` y `AltVal(3:D) == 0` (Sonic) | `B=character`, `H=emeralds`, `W=1..3`, `lives` | Handle `49` → **`The Doomsday`** (índice 7). |
| **Partida guardada** (#207–#219) | `Zone N > 0` y `AltVal(3:D) > 0` (`D = 1..13`) | `B=character`, `H=emeralds`, `W=1..3`, `lives` | Frame 1-based `8 + D * 2` → Acto 1 de la zona `D` (`10`=Final Fall Act 1 … `34`=Furious Finale Act 1). |
| **Partida guardada** (#211, #214, #217) | `Zone N == 0` | Igual que arriba | Frame `5` (defecto; ver §2). |

---

## 2. Defectos del original encontrados (regla 11b de AGENTS.md)

| Evento(s) | Defecto en el `.mfa` | Corrección propuesta en el port |
|---|---|---|
| #79, #84, #177, #180 vs #12 | `Blowfish Object` intenta cifrar/descifrar `./Data.ini`, mientras `Ini` lee y escribe `./Data.sk`. El cifrado nunca opera sobre el archivo real. | No portar `Blowfish`. Guardar directamente en formato limpio de Godot (`user://saves.cfg` o JSON). |
| #72, #73 vs #11, #13 | El modo borrado comprueba si la ranura está vacía mirando `animation(10)` en `levelselect`. Pero `NEW` es la animación `14` (puesta en #11/#13); la animación `10` es **Robotic Resort**. Resultado: permite confirmar el borrado de ranuras vacías y bloquea el borrado si la ranura muestra Robotic Resort. | Comprobar el estado lógico `slot.occupied` (`bool`), nunca el índice de animación. |
| #80–#83 | Al borrar, #80 fija `Counter 2 = 3` al final de sus acciones; los eventos #81–#83 exigen `Counter 2 == 2`, por lo que nunca se ejecutan y `game complete1..3` **nunca se borran**. | Limpiar el registro completo de la ranura en una sola operación atómica. |
| #80 vs #198–#200 | Al borrar (#80) solo se ponen a `0` las claves `'0'`..`'53'`, dejando `'54'`..`'56'` sin limpiar (que sí se usan y limpian en #198–#200 y #204). | Borrar el diccionario/lista completo de anillos especiales de la ranura. |
| #204 | Al iniciar `NO SAVE`, se escriben `'0'`..`'56' = 0` en `'stats' + Str$(GlobalVal(22:W))`, creando una sección basura `stats0` (o sobrescribiendo la ranura previa si `W` aún no era `0`). | En modo `NO SAVE`, mantener el estado solo en memoria y no tocar el archivo de guardado en disco. |
| #16 | La fórmula `Zone = ((frame + 1) / 2) - 4` con división entera convierte un Acto 2 (por ejemplo Final Fall Act 2, frame 1-based `11`) en `(11 + 1) / 2 - 4 = 2`, desbloqueando la zona siguiente antes de llegar a ella. | Guardar `zone_id` y `act_index` explícitos (basados en `ActCatalog`), nunca aritmética de índices de frame. |
| #211, #214, #217 | Si una ranura guardada tiene `Zone N == 0`, salta al número de frame `5` (`Hidden Palace` / `Bonus Stage Controller`) en vez de `The Doomsday` o `Final Fall`. | Resolver siempre el destino mediante `ActCatalog`; si falta o es inválido, caer a la primera escena jugable del personaje. |
| #191–#192 vs #174–#176 | Partida nueva reproduce `'Warp'` (#174–#176) pero espera a que termine `'WarpRing'` (#191–#192); partida guardada reproduce `'WarpRing'` (#207–#209) pero espera a que termine `'Warp'` (#211–#219). Las condiciones están cruzadas. | Controlar el fade-out con un temporizador explícito en ticks (como `ActSelectScreen.FADE_OUT_TICKS = 25`), sin depender del nombre del sample. |
| #16, instancias `Lives 1..3` | `Lives 1..3` se leen y cargan pero sus contadores están fuera de pantalla (`y = -40..-22`), por lo que el jugador nunca ve cuántas vidas tiene cada ranura. | Mostrar las vidas (`1UP 03`, etc.) de forma visible dentro de cada tarjeta de ranura. |
| #131–#133 | Cuando una ranura deja de estar seleccionada (`AltVal A == 128`), su zona elegida (`AltVal D`) se resetea a la primera zona (`AltVal C`), perdiendo la selección al navegar. | Recordar la zona seleccionada por ranura mientras se permanece en Data Select (o iniciar por defecto en la zona más avanzada alcanzada). |
| #75–#78 | Confirmar borrado con **izquierda** y cancelar con **derecha** es contraintuitivo y propenso a borrados accidentales. | Usar diálogo de confirmación explícito (`YES / NO`, con foco inicial en `NO`), navegable con cruceta, ratón y toque. |
| #244 | Solo la tecla Backspace vuelve al menú principal; no funcionan Escape, botón B del mando ni botón táctil de retroceso. | Usar `UiInput.is_back()` (Escape / botón B / botón táctil Back), igual que el resto de menús. |
| #157–#168 y #245–#265 | Grupos vacíos (#251–#252, #256–#261, #266–#267), lógica copiada de niveles sin uso (`Player_Others` para vuelo de Tails #245–#250 y vidas en muerte #253–#255, `flight cancel` sobre grupo vacío #262–#265), contador `New 4` nunca leído (#220–#228) y `Active object 6` creado y destruido en el mismo tick (#159–#169). | No portar ninguno de estos restos muertos. |
| `Active 7` (h=145) vs `Active 5`/`9` | La ranura 2 referencia imágenes distintas (`891`, `894`, `955`) para 1–3 esmeraldas respecto a las ranuras 1 y 3 (`7576`, `7583`, `7578`), y `Active 10` (marco inferior ranura 1) usa otro sprite (`6869`, 92×89) que `Active 6`/`8` (`4114`, 92×93). | Usar una sola escena/componente de tarjeta reutilizado para las 3 ranuras y las 7 Chaos Emeralds de `port/assets/ui/esmeraldas/`. |
| `Active object 5` (y=210) | El título `DATA SELECT` está abajo a la izquierda y pisa el marco inferior del personaje. | Colocar el título arriba centrado con `MenuHeader` (`y = 6`), igual que `MainMenuScreen`, `ActSelectScreen`, `OptionsScreen` y `SoundTestScreen` (A91). |

---

## 3. Propuesta para el port

![Maqueta propuesta de Data Select al estilo S3K + Sonic XG (384×240 escalada ×3)](../img/data_select_propuesta.png)

### 3.1. Disposición horizontal estilo S3K + Sonic XG (10 columnas y 8 ranuras)

La propuesta recupera la **fila horizontal desplazable** de Sonic 3 & Knuckles y del Data Select original de Sonic XG, integrando los elementos comunes del port (`MenuBackground`, `MenuHeader`, `UiText` y `UiInputHints`) y ampliando el espacio de **3 a 8 ranuras de guardado** (como Sonic & Knuckles).

La fila tiene **10 columnas** en orden fijo:

- Índice `0`: **`NO SAVE`** (izquierda). Permite elegir personaje y jugar sin escribir en disco.
- Índices `1..8`: **`SLOT 1` .. `SLOT 8`** (centro). Ocho ranuras persistentes.
- Índice `9`: **`DELETE`** (derecha). Robotnik con el cartel `DEL` para activar el modo borrado.

Al navegar con izquierda/derecha, la cámara centra la columna seleccionada con **desplazamiento horizontal suave y determinista por tick** (sin `Tween` no determinista; velocidad fija tipo `Scroll Speed` del original, p. ej. 8–12 px/tick con freno suave al acercarse al destino). Las columnas no seleccionadas se atenúan ligeramente (`modulate` ~0,58–0,72) y la seleccionada resalta con borde exterior dorado (`#F8D800`) y el cursor (`cursor.png`) junto a su etiqueta (`SLOT N`).

#### Medidas y visibilidad por resolución

Cada columna usa un paso horizontal (`pitch`) de **124 px**: ventana superior de zona de **112×82 px** (borde de 3 px blanco + línea interior de 1 px oscura, recorte 1:1 central de **104×74 px** de la miniatura de 112×112), marco inferior unido de **96×88 px** y hueco de **12 px** entre columnas.

| Resolución | Relación | Columnas visibles a la vez | Distribución horizontal |
|---|---|---|---|
| **384×240** (maquetas) | 16:10 | **3 completas** | Izquierda `12..124`, centro `136..248`, derecha `260..372` (margen de `12 px` por lado). |
| **427×240** | 16:9 | **3 completas + 2 asomando** | Izquierda `33..145`, centro `157..269`, derecha `281..393` (`~21 px` visibles de las vecinas exteriores como pista de scroll). |
| **320×240** | 4:3 | **1 completa + 2 parciales (~82%)** | Centro `104..216`, izquierda `-20..92`, derecha `228..340` (`~92 px` de cada vecina). |

Para ubicarse de un vistazo entre las 8 ranuras se añade:

- **Encabezado arriba centrado (`MenuHeader`):** `encabezado_data_select.png` (sprite original `9254`, `160×14`) en `y = 6`, igual que `MainMenuScreen`, `ActSelectScreen`, `OptionsScreen` y `SoundTestScreen` (decisión A91).
- **Flechas laterales** (`4089` / `4093`) en los bordes izquierdo y derecho (`y = 112`), ocultas en el extremo correspondiente.
- **Indicador de posición de 10 casillas** abajo a la izquierda (`y = 223`): `NO SAVE` (gris), `SLOT 1..8` (azul = en progreso, dorado = `CLEAR`, oscuro = vacía) y `DELETE` (rojo), con la casilla activa destacada.
- **Ayudas de entrada (`UiInputHints`)** abajo a la derecha (`ENTER SELECT  ESC BACK` en teclado, o iconos de mando con `GamepadIcons` al usar mando).

#### Contenido de cada tipo de columna

- **Ranura con partida en progreso (`SLOT 1` en la maqueta):**
  - Ventana superior: miniatura recortada 1:1 (`104×74`) desde `ActCatalog` (`port/assets/ui/zonas/*.png`), insignia `ACT N` arriba a la izquierda y barra oscura inferior con el nombre de la zona (`FINAL FALL`, etc.). Al enfocarla, flechas arriba/abajo (`4012` / `4019` con contorno oscuro de 1 px para leerse sobre cielos claros) permiten elegir entre las zonas ya alcanzadas.
  - Marco inferior unido (`96×88`, estilo `4114`): retrato del personaje (`port/assets/ui/personajes/*.png`), anillo de las **7 Chaos Emeralds por fase** (en color las obtenidas en su fase especial y en gris las pendientes, según la decisión de Zuy en `docs/DECISIONES.md`) y **vidas visibles (`1UP 05`, etc.)**, corrigiendo el original que las mantenía fuera de cámara (`y = -40..-22`).
- **Ranura terminada (`CLEAR`, `SLOT 2` en la maqueta):**
  - Igual que una ranura con partida, pero con insignia dorada **`CLEAR`** en la esquina superior izquierda de la ventana superior y **selector de zona desbloqueado** con todas las zonas del juego (como en S3K).
- **Ranura vacía (`NEW`, `SLOT 3` en la maqueta):**
  - Ventana superior con el sprite original `NEW` (`4010`, recorte centrado `104×74`) y barra inferior `EMPTY`.
  - Marco inferior con retrato y selector de personaje **`< SONIC >`** alimentado por `CharacterCatalog`. Los personajes aún no listos (`"listo": false`, hoy `Tails` y `Knuckles`) se muestran bloqueados igual que en `ActSelectScreen`, sin permitir iniciar partida con ellos hasta que estén portados.
- **`NO SAVE` (índice `0`):** marco oscuro estilo `4105` con retrato y selector de personaje y etiqueta `NO SAVE` (`9701`). Jugar aquí mantiene el estado solo en memoria y no crea secciones basura en disco (corrige #204).
- **`DELETE` (índice `9`):** Robotnik con cartel `DEL` (`9385`) y etiqueta `DELETE` (`9608`).

#### Modo borrado y confirmación

![Maqueta del modo borrado con confirmación NO/YES (384×240 escalada ×3)](../img/data_select_propuesta_borrar.png)

1. Al pulsar confirmar sobre la columna `DELETE` (índice `9`), se activa **`DELETE MODE`**: aparece el banner rojo superior, la cámara solo permite desplazarse por las ranuras `1..8` (bloqueando `NO SAVE` como en #22) y las ranuras ocupadas se resaltan con borde rojo.
2. La comprobación de si una ranura se puede borrar usa `slot.occupied` (`bool`), **nunca** el índice de animación (`10`), corrigiendo el defecto de #72–#73.
3. Al confirmar sobre una ranura ocupada, se oscurece el fondo ligeramente y se muestra el cuadro de confirmación **`DELETE SLOT N`** con el nombre de la zona, Robotnik con el cartel `DEL` (`9385`) apoyado en la esquina superior derecha y dos botones claros: **`NO`** y **`YES`**, con **foco inicial y cursor en `NO`** (evitando el borrado accidental con izquierda/derecha de #75–#78).
4. `ENTER`/botón A ejecuta la opción enfocada (`NO` cancela, `YES` borra); `ESC`/botón B cancela y sale de la confirmación (`UiInput.is_back()`). Al confirmar `YES`, se limpia el registro completo de la ranura en una sola operación atómica (`occupied`, `game_complete` y `special_rings_used` completos, corrigiendo #80–#83).

#### Controles táctiles y de ratón

- **Deslizar horizontalmente (drag/swipe):** desplaza la fila con seguimiento directo del dedo y al soltar encaja suavemente en la columna más cercana.
- **Toque en una columna lateral:** centra la fila en esa columna y la selecciona.
- **Toque en la columna ya centrada:** confirma e inicia la partida (o activa `DELETE MODE` en `DELETE`).
- **Flechas en pantalla / casillas del indicador inferior:** toque directo en las flechas de zona (`↑`/`↓`), personaje (`<`/`>`) o en cualquiera de las 10 casillas inferiores para saltar a una ranura lejana sin deslizar varias veces.
- **Confirmación de borrado:** toque directo en `NO` o `YES`.

#### Gráficos reutilizados del original y del port

| Elemento | Origen | Nota |
|---|---|---|
| Encabezado `DATA SELECT` | `.mfa` handle `9254` (`160×14`) | Exportar a `port/assets/ui/fuente/encabezado_data_select.png` (o `menu/`). |
| Marco de ventana de zona | `port/assets/ui/menu/marco_zona.png` (handle `4011`) | Adaptable en 9-slice / trazado nítido de 3 px + 1 px para `112×82`. |
| Marco inferior / `NO SAVE` / `DELETE` | `.mfa` handles `4114` / `4105` | Un solo componente reutilizado para las 8 ranuras (corrige `Active 10` / `6869`). |
| Cartel `NEW` | `.mfa` handle `4010` (`112×112`) | Recorte centrado `104×74`. |
| Robotnik `DEL` | `.mfa` handle `9385` (`47×72`) | Usado en la columna `DELETE` y en el cuadro de confirmación. |
| Etiquetas `NO SAVE` / `DELETE` | `.mfa` handles `9701` / `9608` | Alternativa directa con `UiText` para unificar gradiente. |
| Flechas de zona, personaje y scroll | `.mfa` handles `4012`, `4019`, `4089`, `4093` | Añadir contorno oscuro de 1 px sobre fondos claros. |
| Anillo de las 7 Chaos Emeralds | `.mfa` handles `7574` / `959` (`12×8` c/u en anillo `71×67`) y `port/assets/ui/esmeraldas/*.png` (`19×14`) | Los sprites `19×14` de `port/assets/ui/esmeraldas/` se diseñaron para los pedestales grandes; en la tarjeta `96×88` encaja el anillo compacto de `12×8` recoloreado con la paleta de `esmeraldas/` por fase (verde, roja, azul, azul claro, morada, dorada y naranja; ver §3.5). |
| Miniaturas de zona y retratos | `port/assets/ui/zonas/*.png` y `port/assets/ui/personajes/*.png` | Fuente única vía `ActCatalog` y `CharacterCatalog`. |
| Fondo, fuente, cursor y ayudas | `MenuBackground`, `UiText`, `cursor.png`, `UiInputHints`, `GamepadIcons` | Mismos componentes de `port/engine/presentation/ui/`. |

### 3.2. Datos por ranura, formato y ruta en Godot

**Ruta propuesta:** `user://saves.json` (con una variable estática `SaveStore.save_path` sobrescribible para que las pruebas headless nunca toquen las partidas reales del usuario). Se propone JSON porque representa de forma directa las 8 ranuras, el array de 7 booleanos de esmeraldas y el diccionario de anillos especiales por acto (manteniendo `user://settings.cfg` con `ConfigFile` para preferencias simples).

**Esquema propuesto (8 ranuras, `slot_1` .. `slot_8`):**

```json
{
  "schema_version": 1,
  "last_slot": 2,
  "slots": [
    {
      "slot": 1,
      "occupied": true,
      "character_id": "sonic",
      "zone_id": "final_fall",
      "act_index": 0,
      "max_zone_index": 1,
      "lives": 5,
      "emeralds": [true, true, true, false, true, false, false],
      "special_rings_used": {
        "final_fall_1": [0, 2]
      },
      "game_complete": false,
      "score": 0
    }
  ]
}
```

- `slot`: índice `1..8` (`slots` contiene siempre 8 entradas ordenadas, o se completa al cargar si el archivo viene de una versión anterior).
- `character_id`: identificador de `CharacterCatalog` (`"sonic"`, `"tails"`, `"knuckles"`).
- `zone_id` y `max_zone_index`: referencian `ActCatalog.ZONES` en lugar de números de frame de Fusion, corrigiendo #16 y #211/#214/#217. `act_index` permite reanudar en el acto exacto si Zuy aprueba guardar progreso por acto.
- `emeralds`: 7 booleanos individuales por fase especial (1 a 7), coherente con la decisión de Zuy (*las Chaos Emeralds se cuentan por fase, no solo por cantidad*).
- `special_rings_used`: anillos gigantes consumidos por acto (reemplaza las claves `'0'`..`'56'` del `.mfa`, alineado con `docs/DECISIONES.md`).
- `game_complete`: activa la insignia `CLEAR`, desbloquea todas las zonas en el selector de esa ranura y reinicia `special_rings_used` al rejugar, sin el bug de #81–#83.

### 3.3. Encaje con `GameProgress`, `ActCatalog`, `CharacterCatalog` y `MenuRoutes`

- **`GameProgress` (`port/menus/game_progress.gd`):**
  - Consulta `SaveStore` manteniendo las sobrescrituras `force_has_save`, `force_completed_acts` y `force_debug_build` para no romper pruebas existentes.
  - `has_save()` devuelve `true` si al menos una de las **8 ranuras** tiene `occupied == true`.
  - `completed_acts()` devuelve el máximo progreso alcanzado entre las 8 ranuras (desbloqueando `ACT SELECT` y `TIME ATTACK` cuando hay al menos un acto completado).
- **`MenuRoutes` (`port/menus/menu_routes.gd`):**
  - Añade `DATA_SELECT_SCENE := "res://menus/data_select/data_select_screen.tscn"` y el estado de ranura activa de sesión (`active_slot_index`: `0` = `NO SAVE`, `1..8` = ranura).
  - `MainMenuScreen`: `START GAME` abre `DATA_SELECT_SCENE` (preseleccionando `meta.last_slot` si existe, o `1` si todas están vacías). `CONTINUE` (visible cuando `GameProgress.has_save()` es `true`) carga directamente la última ranura o abre Data Select enfocada en ella (ver §3.5).
- **`ActCatalog` (`port/menus/act_catalog.gd`):**
  - Toda miniatura, nombre de zona y escena destino sale de `ActCatalog.ZONES`.
  - **`The Doomsday` ya está portada** (`res://levels/the_doomsday/the_doomsday.tscn`), por lo que una partida nueva con Sonic (o `NO SAVE` con Sonic) entra directamente en `The Doomsday` como en el original (#191, #193). Cuando Tails o Knuckles estén marcados como `"listo": true`, comenzarán en `Death Egg Fall` / `Final Fall` como en el original (#192, #194).
- **`CharacterCatalog` (`port/menus/character_catalog.gd`):**
  - Retratos, nombres y estado (`listo: true/false`) salen de `CharacterCatalog`, sin listas duplicadas. No permite iniciar una ranura nueva con personajes con `"listo": false`.

### 3.4. Fiel al original vs. cambios propuestos

**Se mantiene fiel al original:**
- Fila horizontal desplazable: `NO SAVE` a la izquierda, ranuras en el centro y Robotnik con cartel `DEL` al final.
- Estética de doble recuadro blanco (ventana de zona arriba + marco de personaje y anillo de esmeraldas abajo) y sprites originales (`NEW`, Robotnik `DEL`, flechas y encabezado `DATA SELECT`).
- Selección de personaje solo al crear partida (o en `NO SAVE`); una vez guardada, el personaje queda fijo en la ranura.
- En ranuras guardadas se elige entre las zonas ya alcanzadas (con Sonic desde `The Doomsday`); en ranuras `CLEAR` se habilita el selector completo de zonas (estilo S3K).
- Sin función de copia por defecto (igual que el original y S3K).

**Cambios propuestos respecto al original:**
- **8 ranuras de guardado** en lugar de 3 (como Sonic & Knuckles), con indicador inferior de 10 casillas y flechas laterales para ubicarse rápido.
- Encabezado `DATA SELECT` arriba centrado (`MenuHeader`), fondo común (`MenuBackground`) y ayudas abajo (`UiInputHints` / `GamepadIcons`), homogéneos con el resto de menús (A91).
- Vidas visibles (`1UP`) y nombre de zona/acto en cada ranura, además de insignia `CLEAR` en partidas completadas.
- Las 7 Chaos Emeralds se guardan y muestran por fase individual (`bool[7]`), siguiendo la decisión de Zuy en *Historia: esmeraldas y formas*.
- Confirmación de borrado explícita (`NO / YES` con foco inicial en `NO`) con Robotnik `DEL` y borrado atómico sin los bugs de #72–#83.
- Soporte táctil completo (deslizar la fila y tocar columnas, flechas, casillas e interfaz de confirmación).
- Guardado limpio sin cifrado Blowfish en `user://saves.json` con IDs de `ActCatalog` y `CharacterCatalog`.

### 3.5. Preguntas para decidir con Zuy

1. **Cantidad de ranuras (`8` vs otro número):** la propuesta usa **8 ranuras** como Sonic & Knuckles, con indicador inferior de 10 casillas. ¿Confirmas 8 ranuras o prefieres 6 / 10? *(Recomendación: **8 ranuras**, igual que S3K y manejable con el indicador inferior).*
2. **Anillo de mini-esmeraldas (`12×8`) vs piezas grandes (`19×14`):** `port/assets/ui/esmeraldas/*.png` mide `19×14` (pensado para los pedestales) y no cabe bien en anillo alrededor del personaje dentro del marco de `96×88`. ¿Extraemos/recoloreamos los 7 sprites `12×8` del anillo original (`7574`/`959`) con la paleta por fase de `esmeraldas/` (incluyendo `dorada` en lugar del azul oscuro original), o ampliamos el marco para acomodar `19×14`? *(Recomendación: **usar el anillo compacto de `12×8` recoloreado con la paleta de `port/assets/ui/esmeraldas/`**, manteniendo intacta la silueta S3K/XG).*
3. **Botón `CONTINUE` del menú principal:** cuando existe al menos una partida guardada, ¿`CONTINUE` entra directamente al último punto de la última ranura (`last_slot`) o abre `Data Select` enfocada en esa ranura? *(Recomendación: **entrar directo a la última ranura** desde `CONTINUE` y usar `START GAME` para abrir `Data Select`).*
4. **Progreso guardado por zona o por acto:** en el original solo se reanuda desde el Acto 1 de cada zona (`8 + D * 2`). ¿Guardamos también `act_index` para reanudar en el Acto 2 de la zona en curso, manteniendo el selector de zonas anteriores en Acto 1? *(Recomendación: **sí, guardar `act_index`** para la zona en curso).*
5. **Puntuación (`score`) en la ranura:** el original no la guarda. ¿La persistimos en cada ranura para conservar el progreso de vidas extra por puntuación? *(Recomendación: **guardarla en `saves.json`** sin recargar la tarjeta visualmente).*
6. **Personajes aún no portados (`Tails`, `Knuckles`) en `NEW` / `NO SAVE`:** ¿se muestran bloqueados con etiqueta `LOCKED` al ciclar (igual que en `ActSelectScreen`) o se omiten del selector hasta que estén con `"listo": true`? *(Recomendación: **mostrarlos bloqueados**, por coherencia con `ActSelectScreen`).*
7. **Fade de transición y `COPY SLOT`:** ¿confirmas dejar fuera `COPY SLOT` (ni S3K ni XG lo tienen) y usar un temporizador fijo en ticks (como `ActSelectScreen.FADE_OUT_TICKS = 25`) en lugar de esperar al fin de `Warp`/`WarpRing`? *(Recomendación: **sí a ambas**: sin `COPY SLOT` y con fade fijo en ticks).*
8. **Formato en `user://`:** ¿`user://saves.json` para las 8 ranuras (más limpio para arrays de esmeraldas y diccionarios de anillos especiales) manteniendo `user://settings.cfg` para preferencias? *(Recomendación: **sí, `user://saves.json`**).*
