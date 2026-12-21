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

![Maqueta propuesta de Data Select (384×240 escalada ×3)](../img/data_select_propuesta.png)

### 3.1. Diseño de pantalla homogéneo con Main Menu y Act Select

La pantalla reutiliza las mismas piezas de `port/engine/presentation/ui/`:

- **Fondo (`MenuBackground`):** `fondo.png` y las cintas animadas `cuadros_0..7.png`, igual que `MainMenuScreen` y `ActSelectScreen`.
- **Encabezado (`MenuHeader`):** `encabezado_data_select.png` (extraído del sprite `9254`, 160×14) centrado arriba en `y = 6`.
- **Tres tarjetas de ranura visibles a la vez (sin scroll horizontal):**
  - En la vista base de `384×240` (y con márgenes más amplios en `427×240`; en `320×224` se estrechan los huecos o se reduce ligeramente el ancho de tarjeta a `98 px`), las 3 tarjetas caben en una sola fila sin obligar a desplazar la cámara.
  - Borde estilo `SlotBorder` (el mismo de `ActSelectScreen`): relleno oscuro semitransparente, borde `1 px` gris azulado en reposo y `2 px` dorado (`#F8D800`) en la tarjeta seleccionada, con el cursor (`cursor.png`) junto a `SLOT N`.
  - **Ranura ocupada:**
    - Miniatura de la zona seleccionada (de `ActCatalog`, `port/assets/ui/zonas/*.png`), atenuada ligeramente cuando no tiene el foco.
    - Nombre de la zona (`FINAL FALL`, etc.). Al seleccionar la ranura, arriba/abajo (o flechas táctiles) permiten elegir entre las zonas ya alcanzadas en esa ranura.
    - Retrato del personaje (`port/assets/ui/personajes/*.png`), nombre, vidas (`1UP 05`) y acto actual (`ACT 1`).
    - Fila de las **7 Chaos Emeralds** (`port/assets/ui/esmeraldas/*.png`): en color cada esmeralda obtenida en su fase especial y en gris apagado (`gris.png`) las pendientes, siguiendo la decisión de Zuy en `docs/DECISIONES.md` (*Historia: esmeraldas y formas*).
  - **Ranura vacía (`NEW GAME`):**
    - Recuadro con `NEW GAME` y etiqueta `EMPTY` en `UiStyle.COLOR_LOCKED`.
    - Retrato y selector de personaje (`< SONIC >`), limitado a los personajes con `"listo": true` en `CharacterCatalog` (los no portados aún pueden mostrarse bloqueados como en `ActSelectScreen` u omitirse hasta que estén listos; ver §3.5).
- **Fila inferior de acciones secundarias:**
  - Dos botones con el mismo marco `SlotBorder`: **`NO SAVE`** y **`DELETE SLOT`**, accesibles bajando desde las tarjetas con cruceta/teclado o tocando directamente en pantalla táctil / ratón.
  - Al pulsar `DELETE SLOT` sobre una ranura ocupada (o entrando en modo borrado y eligiendo ranura), aparece una confirmación clara (`DELETE SLOT N?` con `NO` / `YES`, foco inicial en `NO`).
- **Ayudas de entrada y soporte táctil/mando:**
  - En PC (`UiInputHints` abajo a la derecha): `ENTER SELECT` / `ESC BACK` con teclado, o iconos de botón `A SELECT` / `B BACK` cuando se usa mando (detección automática por marca con `GamepadIcons`).
  - En móvil / táctil: `MenuTouchControls` (como en `MainMenuScreen` y `ActSelectScreen`) más **toque directo** sobre cualquier tarjeta (primer toque selecciona, segundo toque abre; o toque directo en `< >` / `NO SAVE` / `DELETE SLOT`).

### 3.2. Datos por ranura, formato y ruta en Godot

**Ruta propuesta:** `user://saves.cfg` (usando `ConfigFile` de Godot, el mismo mecanismo que `user://settings.cfg` en `ScreenMode` y `UserSettings`, con una variable estática `SaveStore.save_path` sobrescribible para que las pruebas nunca toquen las partidas reales del usuario).

> Alternativa: `user://saves.json` si se prefieren arrays/diccionarios anidados sin serialización manual. `ConfigFile` tiene la ventaja de tolerar claves faltantes y mantener un único formato de persistencia en todo el proyecto, aunque `JSON` es más cómodo para diccionarios de anillos especiales por acto. Se deja como decisión ligera en §3.5.

**Esquema propuesto por ranura (`slot_1`, `slot_2`, `slot_3`):**

```ini
[meta]
schema_version = 1
last_slot = 1

[slot_1]
occupied = true
character_id = "sonic"
zone_id = "final_fall"
act_index = 0
max_zone_index = 1
lives = 5
emeralds = [true, true, true, true, false, false, false]
special_rings_used = {"final_fall_1": [0, 2]}
game_complete = false
score = 0
```

- `character_id`: identificador de `CharacterCatalog` (`"sonic"`, `"tails"`, `"knuckles"`).
- `zone_id` y `max_zone_index`: referencian `ActCatalog.ZONES` en lugar de números de frame de Fusion. `max_zone_index` indica la zona más avanzada alcanzada para el selector de zona de la ranura; `act_index` permite reanudar en el acto exacto si Zuy decide guardar progreso por acto y no solo por zona.
- `emeralds`: 7 booleanos por fase especial (1 a 7), coherente con la decisión de Zuy (*las Chaos Emeralds se cuentan por fase, no solo por cantidad*).
- `special_rings_used`: anillos gigantes ya consumidos por acto (reemplaza las claves `'0'`..`'56'` del `.mfa`, alineado con `docs/DECISIONES.md` línea 596).
- `game_complete`: desbloquea el selector completo de zonas en esa ranura y reinicia anillos especiales al rejugar, sin el bug de #81–#83.

### 3.3. Encaje con `GameProgress`, `ActCatalog`, `CharacterCatalog` y `MenuRoutes`

- **`GameProgress` (`port/menus/game_progress.gd`):**
  - Deja de devolver `false` / `0` fijos y consulta el almacén de guardado (`SaveStore`), manteniendo `force_has_save`, `force_completed_acts` y `force_debug_build` para no romper ninguna prueba existente.
  - `has_save()` devuelve `true` si al menos una de las 3 ranuras tiene `occupied == true`.
  - `completed_acts()` devuelve el máximo progreso alcanzado entre las ranuras guardadas (desbloqueando `ACT SELECT` y `TIME ATTACK` cuando hay al menos un acto completado).
- **`MenuRoutes` (`port/menus/menu_routes.gd`):**
  - Añade `DATA_SELECT_SCENE := "res://menus/data_select/data_select_screen.tscn"` y el estado de ranura activa de sesión (`active_slot_index`: `0` = `NO SAVE`, `1..3` = ranura).
  - `MainMenuScreen`:
    - `START GAME` pasa a abrir `DATA_SELECT_SCENE` (como ya anticipa el comentario de `MenuRoutes.start_game_scene()`).
    - `CONTINUE` (visible solo cuando `GameProgress.has_save()` es `true`) puede cargar directamente la última ranura jugada (`meta.last_slot`) o abrir `DATA_SELECT_SCENE` preseleccionada en esa ranura (ver pregunta en §3.5).
- **`ActCatalog` (`port/menus/act_catalog.gd`):**
  - Toda miniatura, nombre de zona y escena destino sale de `ActCatalog.ZONES`.
  - Si una ranura nueva con Sonic intenta abrir `The Doomsday` mientras esa escena siga sin existir (`ActState.PENDIENTE`), el arranque cae con seguridad a `ActCatalog.first_act_scene()` (`Final Fall Act 1`) hasta que `The Doomsday` esté portado.
- **`CharacterCatalog` (`port/menus/character_catalog.gd`):**
  - Los retratos, nombres y disponibilidad (`listo: true/false`) salen de `CharacterCatalog`, sin listas duplicadas. No permite iniciar una ranura nueva con Tails o Knuckles mientras sigan con `"listo": false`.

### 3.4. Fiel al original vs. cambios propuestos

**Se mantiene fiel al original:**
- 3 ranuras de guardado persistentes + modo `NO SAVE` + borrado de ranuras.
- Selección de personaje solo al crear partida (o en `NO SAVE`); una vez guardada, el personaje queda fijo en la ranura.
- En ranuras guardadas se puede elegir cualquiera de las zonas ya alcanzadas (y con Sonic, también `The Doomsday` cuando esté portado; Tails y Knuckles empiezan en `Final Fall` / `Death Egg Fall`).
- Muestra miniatura de zona, retrato del personaje y las 7 esmeraldas.
- Uso del encabezado gráfico `DATA SELECT` original (`9254`).

**Cambios propuestos respecto al original:**
- Las 3 ranuras se muestran a la vez en pantalla (sin scroll horizontal de 760 px), con `NO SAVE` y `DELETE SLOT` como botones inferiores claros y tocables.
- Encabezado arriba centrado (`MenuHeader`), fondo común (`MenuBackground`) y ayudas de botones abajo (`UiInputHints` / `MenuTouchControls`), homogéneos con el menú principal y Act Select.
- Mostrar vidas (`1UP`) y nombre de zona/acto dentro de cada tarjeta (en el original se guardaban pero no se veían).
- Las 7 esmeraldas se muestran por fase individual (color si está obtenida, gris si falta), siguiendo la decisión de Zuy en *Historia: esmeraldas y formas*.
- Confirmación de borrado explícita (`NO / YES` con foco en `NO`) en lugar de la animación de Robotnik con izquierda=borrar / derecha=cancelar.
- Sin función de copia por defecto (igual que el original), salvo que Zuy quiera añadirla.
- Guardado sin cifrado Blowfish, en `user://` y usando IDs de `ActCatalog`/`CharacterCatalog` en lugar de números de frame.

### 3.5. Preguntas para decidir con Zuy

1. **Botón `CONTINUE` del menú principal:** cuando ya existe al menos una partida guardada, ¿`CONTINUE` entra directamente al último acto de la última ranura jugada (estilo moderno) o abre `Data Select` con esa ranura enfocada? *(Recomendación: entrar directo a la última ranura, y dejar `START GAME` / `DATA SELECT` para elegir o gestionar ranuras).*
2. **Progreso guardado por zona o por acto:** en el original solo se reanuda desde el Acto 1 de cada zona (`8 + D * 2`). ¿Quieres guardar también el `act_index` para poder reanudar en el Acto 2 de la zona actual, manteniendo el selector de zonas anteriores en Acto 1? *(Recomendación: sí, guardar `act_index` para la zona en curso).*
3. **Puntuación (`score`) en la ranura:** el original no guarda la puntuación. ¿La guardamos en cada ranura o la dejamos a 0 al cargar, como el original? *(Recomendación: guardarla en el archivo de guardado para no perder el progreso de vidas extra por puntuación, aunque no hace falta saturar la tarjeta si no la quieres visible).*
4. **Personajes aún no portados (`Tails`, `Knuckles`) en ranuras vacías:** ¿se muestran bloqueados con silueta/etiqueta `LOCKED` (igual que en `ActSelectScreen`) o se ocultan del selector `< SONIC >` hasta que estén marcados como `listo: true`? *(Recomendación: mostrarlos bloqueados para mantener coherencia con Act Select).*
5. **Confirmación de borrado y Robotnik:** ¿prefieres un cuadro de confirmación limpio (`DELETE SLOT N? NO / YES`) o conservar el sprite de Robotnik con el cartel `DEL` como detalle visual dentro del modo borrado? *(Recomendación: cuadro limpio `NO / YES`, opcionalmente con el icono pequeño de Robotnik como guiño).*
6. **¿Añadir opción `COPY SLOT`?** El original no la tiene. ¿La dejamos fuera para mantener la pantalla limpia o la añadimos junto a `DELETE SLOT`? *(Recomendación: dejarla fuera).*
7. **Formato de archivo en `user://`:** ¿`user://saves.cfg` (`ConfigFile`, mismo formato que `settings.cfg`) o `user://saves.json` (más directo para listas de esmeraldas y anillos especiales por acto)? *(Recomendación: `user://saves.json` para datos estructurados de partida, manteniendo `user://settings.cfg` para preferencias).*
