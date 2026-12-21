# Diseño del menú de pausa (A107)

Propuesta de diseño para el menú de pausa durante el *gameplay* de **Sonic XG+ Classic**, previa a su implementación. Combina la distribución compacta centrada de *Sonic 3 A.I.R.* (recuadro sobre el nivel congelado y oscurecido, lista vertical y submenú de ajustes en el mismo recuadro) con la identidad visual y los componentes de interfaz existentes en Sonic XG (`GUI_Pause`, `UiText`, `UiTabBar`, `UiOptionRow`, `UiBar`, `UiStyle`, `cursor.png` y `UiInputHints`).

---

## 1. Qué hace el original al pausar

Análisis realizado con `tools/fusion/mfa_reader.py` sobre `SonicXGClassic-compressed 16by9ONLY.mfa`, frame índice **9** (`Final Fall Act 1`), y comparado con el frame **10** (`Final Fall Act 2`) y el frame **7** (`The Doomsday`).

### 1.1. Gráficos y activación

- **Objeto `GUI_Pause`** (handle `404`, tipo `Active`, capa `5` `GUI`): contiene una sola imagen (handle `7684`, **49×17 px**, hotspot `(24, 8)`, action point `(34, 15)`), el rótulo pixel-art **`PAUSED`** blanco con sombreado inferior azulado y contorno negro grueso.
- Posición inicial en el editor: `(160, 120)`. En ejecución, según la relación de aspecto (`GlobalVal(29:AD)`):
  - **4:3** (`AD == 1`, grupo `G252`, evento `#2373`): `(160, 120)`.
  - **16:9** (`AD == 0`, grupo `G253`, evento `#2376`): `(216, 114)`.
- El grupo de pausa **`G199`** no está activo desde el primer tick: lo activa el evento **`#1850`** (`G200`) cuando termina la tarjeta de nivel (`LevelCard_Base AltVal A == 294`).

### 1.2. Eventos de pausa y reanudación en Frame 9

- **Pausar — Evento `#1840` (`G199`):**
  - Condición: `Keyboard/Mouse key(13)` (**Enter**).
  - Acciones:
    1. `GUI_Pause` `code=27` (mostrar sprite `PAUSED`).
    2. `Storyboard code=17 [key(13)]` (pausa nativa de Clickteam Fusion hasta volver a pulsar **Enter**).
    3. `Sound code=13 [31]`, `[32]`, `[16]` (pausar canales 31, 32 —música del nivel— y 16).
    4. `Sound code=7 [Sample('Preview 4')]` (pausar `Preview 4`, tema de Super Sonic usado junto al jefe Fang).
    5. `Sound code=24` (pausar todos los sonidos).
- **Reanudar — Evento `#1841` (`G199`):**
  - Condición: `Storyboard code=-8` (fin de la pausa nativa de Fusion).
  - Acciones:
    1. `GUI_Pause` `code=26` (ocultar sprite `PAUSED`).
    2. `Sound code=14 [31]`, `[32]`, `[16]` (reanudar canales 31, 32 y 16).
    3. `Sound code=8 [Sample('Preview 4')]` (reanudar `Preview 4`).
    4. `Sound code=25` (reanudar todos los sonidos).

El original **no tiene menú**: solo congela el fotograma, muestra `PAUSED` y espera otra pulsación de Enter. No oscurece el fondo, no permite reiniciar ni salir, no abre ajustes y no responde a Escape, mando ni pantalla táctil.

### 1.3. Diferencias con Frame 10 y Frame 7

- **Frame 10 (`Final Fall Act 2`):** misma lógica y posiciones (`(160, 120)` en 4:3 y `(216, 114)` en 16:9), incluido `Preview 4`.
- **Frame 7 (`The Doomsday`):** grupo `G26` (eventos **`#311`** y **`#312`**) con la misma mecánica sobre `key(13)` y canales `31`, `32` y `16` + pausa global, pero **sin** `Sample('Preview 4')`. Además coloca `GUI_Pause` en `(161, 114)` en 4:3 y `(216, 114)` en 16:9.

### 1.4. Defectos del original (regla 11b de `AGENTS.md`)

| Evento / frame | Defecto | Corrección propuesta en el port |
|---|---|---|
| F9 `#1840`, F10, F7 `#311` | Solo responde a `key(13)` (Enter); ignora Escape, botón Start de mando y toque. | Acción dedicada `&"pause"` en `project.godot` (Escape, Start y botón táctil), más Enter opcional solo durante el *gameplay* (ver §4 y §6). |
| F9 `#1850` / `G199` | El grupo `G199` nunca se desactiva tras la tarjeta de acto: permite pausar durante la muerte, Time Over o transiciones de fin de acto. | Bloquear la pausa durante `ActCard`, secuencias de muerte/Game Over y transiciones de fin de acto/victoria. |
| F9 `#2373`/`#2376`, F7 | Centro inconsistente entre frames y vistas: `(160, 120)` en 4:3 de F9/F10 (8 px bajo el centro `y = 112` de 224 px), `(161, 114)` en 4:3 de F7, y `(216, 114)` en 16:9 (`427 / 2 = 213,5`). | Centrar dinámicamente el recuadro y el rótulo `PAUSED` respecto a `view_size` en 4:3, 16:10 y 16:9. |
| F9 `#1840`–`#1841` | Acciones de audio redundantes: pausa explícitamente canales `31`, `32`, `16` y `Preview 4`, y además llama a pausar/reanudar todos los sonidos (`code=24`/`25`). | Gestionar la pausa de audio en un solo punto (`GameAudio`), pausando y reanudando música y efectos de *gameplay* con `stream_paused`. |
| `GUI_Pause` (7684) | Sin oscurecimiento ni fondo detrás del texto blanco: pierde legibilidad sobre cielos o fondos claros. | Atenuar el juego congelado con un velo `#000008` (~58% alfa) y enmarcar el menú en un recuadro oscuro `#000008` con borde dorado `#F8D800` y `PAUSED` apoyado sobre el borde superior. |
| Diseño general | No existe menú de pausa con opciones de reiniciar, checkpoint, ajustes ni salir. | Añadir las 5 opciones solicitadas por Zuy en un recuadro centrado con submenú de ajustes integrado. |

---

## 2. Maquetas y textos propuestos

![Maqueta del menú principal de pausa (384×240 escalada ×3)](../img/pausa_propuesta.png)

![Maqueta del submenú de ajustes dentro de la pausa (384×240 escalada ×3)](../img/pausa_ajustes_propuesta.png)

### 2.1. Restricción de glifos en la fuente de interfaz

El atlas `port/assets/ui/fuente/fuente.json` solo incluye:

`0123456789:<>ABCDEFGHIJKLMNOPQRSTUVWXYZ` (más el espacio).

No existen `?`, `-`, `.`, `/`, `!` ni `%`. Todos los textos propuestos usan **inglés en mayúsculas** y únicamente glifos ya disponibles en `fuente.json`, para reutilizar `UiText` sin tocar la fuente.

### 2.2. Opciones del menú principal (en el orden pedido por Zuy)

| # | Opción en pantalla | Acción |
|---|---|---|
| 1 | **`CONTINUE`** | Cierra el menú y reanuda la partida en el mismo tick y posición de audio. |
| 2 | **`OPTIONS`** | Abre el submenú de ajustes aplicables en vivo dentro del mismo recuadro. |
| 3 | **`RESTART`** | Reinicia el acto desde el principio (pide confirmación previa). |
| 4 | **`CHECKPOINT`** | Reinicia desde el último Lamp Post activado (ver alternativas y casos sin checkpoint abajo). |
| 5 | **`EXIT`** | Sale del acto actual (pide confirmación previa). |

El encabezado del recuadro es el sprite original **`GUI_Pause` (`PAUSED`, 49×17 px, imagen `7684`)** apoyado centrado sobre el borde superior del marco, para mantener la identidad directa de Sonic XG sin duplicar un encabezado de pantalla completa (`MenuHeader` con `y = 6`, usado en pantallas de menú como `OptionsScreen`).

#### Alternativas cortas para «último checkpoint»

| Texto | Largo (px en `UiText`) | Valoración |
|---|---|---|
| **`CHECKPOINT`** *(recomendado)* | 80 px | Corto, claro, inmediato en Sonic; encaja con holgura incluso en 320×224 y mantiene el recuadro compacto. |
| `LAST CHECKPOINT` | 120 px | Más explícito, pero obliga a ensanchar el recuadro principal ~36 px más. |
| `RETRY CHECKPOINT` | 128 px | Deja explícita la acción, pero resulta largo junto a `RESTART` y ocupa demasiado en 320×224. |

**Recomendación:** **`CHECKPOINT`**.

### 2.3. Textos de confirmación

Como `fuente.json` no contiene `?`, los títulos de confirmación son frases cortas en mayúsculas:

- Reiniciar acto: **`RESTART ACT`** con opciones **`NO`** y **`YES`** (foco inicial en **`NO`**).
- Salir del nivel: **`EXIT LEVEL`** con opciones **`NO`** y **`YES`** (foco inicial en **`NO`**).
- Checkpoint (si Zuy pide confirmación): **`LOAD CHECKPOINT`** con **`NO`** y **`YES`** (foco inicial en **`NO`**).

### 2.4. Destino de `EXIT`

- **Recomendación:** volver a la **pantalla de origen** registrada en `MenuRoutes` al lanzar el acto:
  - Desde `ACT SELECT` → `MenuRoutes.ACT_SELECT_SCENE`.
  - Desde `START GAME` / `CONTINUE` (y en el futuro `DATA SELECT`, A102) → `MenuRoutes.MAIN_MENU_SCENE` (o `DATA_SELECT_SCENE` cuando exista).
  - Si se lanzó el nivel directamente (editor o depuración) → `MenuRoutes.MAIN_MENU_SCENE`.
- Antes de cambiar de escena, detener música y efectos de *gameplay* (`GameAudio.stop_all()`) y liberar los controles táctiles (`release_all()`).

### 2.5. Estilo visual del recuadro

- **Velo de fondo:** rectángulo `#000008` con alfa `~0,58` (`148/255`) sobre toda la vista.
- **Recuadro principal (en `384×240`):** `152×118 px`, centrado (`x = 116, y = 61`), relleno `#000008` (`232/255`), contorno exterior oscuro de 1 px, borde dorado `#F8D800` de 1 px (con píxeles de esquina claros `#F8F8F8`), bisel interior `#383860` de 1 px y sombra desplazada `(2, 2)`.
- **Recuadro de ajustes (en `384×240`):** `216×154 px`, centrado (`x = 84, y = 43`), mismo estilo de marco y mismo sprite `PAUSED` arriba.
- **Fila elegida:** banda sutil `#282858` con líneas superior/inferior doradas translúcidas, texto en degradado amarillo (`UiStyle.gradient_selected()`), y `cursor.png` a la izquierda en la lista principal (o flechas `<` / `>` en filas ciclistas de ajustes).

---

## 3. Qué ajustes de `OPTIONS` entran en la pausa y cuáles no

Revisión completa de todas las opciones existentes hoy en `port/menus/options/options_screen.gd`, `options_controls_tab.gd`, `options_touch_page.gd` y `port/engine/settings/user_settings.gd`.

### 3.1. Pestaña `VIDEO`

| Opción (`id`) | ¿Entra en pausa? | Motivo |
|---|---|---|
| `screen_size` (`SCREEN SIZE`: `16:9` / `16:10` / `4:3`) | **No** | Cambia `PixelCamera.screen_size()` y la proporción de cámara en mitad del acto; altera límites visibles, parallax, layout del HUD, controles táctiles y el tamaño de vista del replay. Debe cambiarse fuera del nivel. |
| `fullscreen` (`FULLSCREEN`: `ON` / `OFF`) | **Sí** *(solo PC)* | `ScreenMode.apply_display()` cambia entre ventana y pantalla completa sin tocar la simulación ni `screen_size`. Oculta en móvil (`_is_mobile`), igual que en `OptionsScreen`. |
| `scaling` (`SCALING`: `FILL` / `SHARP`) | **Sí** | Solo alterna `content_scale_stretch` (`FRACTIONAL` / `INTEGER`) en la ventana; efecto inmediato y seguro. |
| `scanlines` (`SCANLINES`: `ON` / `OFF`) | **Sí** | `ScreenOverlay` se suscribe a `UserSettings` y activa/desactiva las líneas de barrido al instante, sin tocar la simulación. |
| `fps_counter` (`FPS COUNTER`: `ON` / `OFF`) | **Sí** | `ScreenOverlay` muestra u oculta el contador de FPS al instante. |
| `hud_style` (`HUD STYLE`: `PLUS` / `CLASSIC`) | **Sí** *(condicional)* | `LevelHud` se suscribe a `UserSettings` y actualiza las púas del emblema en vivo. Hoy permanece **oculta** mientras `UserSettings.has_multiple_playable_characters()` sea `false` (solo Sonic jugable). Aparecerá automáticamente cuando haya más personajes. |
| `back` (`BACK`) | **Sí** | Regresa al menú principal de pausa (mismo efecto que `Escape` / `B`). |

### 3.2. Pestaña `CONTROLS` y subpágina `TOUCH CONTROLS`

| Opción (`id`) | ¿Entra en pausa? | Motivo |
|---|---|---|
| `up`, `down`, `left`, `right`, `jump`, `jump_2` (reasignación teclado/mando) | **No** | Requiere una tabla de 3 columnas (`LABEL`, `KEYBOARD`, `GAMEPAD`) demasiado ancha para el recuadro centrado en 320/384 px, y un modo de captura (`PRESS KEY` / `PRESS BUTTON`) que choca con `Escape`/`Enter` durante la pausa. Queda en `OPTIONS` del menú principal. |
| `reset` (controles) | **No** | Pertenece a la tabla de reasignación anterior. |
| `button_size` (`BUTTON SIZE`: barra `50..150`) | **Sí** *(si hay táctil)* | `TouchControls` se suscribe a `UserSettings` y reescala los controles táctiles en vivo (`UiBar` de 16 segmentos). |
| `opacity` (`OPACITY`: barra `0..100`) | **Sí** *(si hay táctil)* | `TouchControls` aplica `modulate.a` en vivo al instante. |
| `stick_mode` (`STICK`: `FREE` / `DIRECTIONAL`) | **Sí** *(si hay táctil)* | Cambia el modo de la palanca en tiempo real sin reiniciar el nivel. |
| `move_controls` (`MOVE CONTROLS`) | **No** *(por defecto)* | Abre el editor modal a pantalla completa (`LayoutEditor`), que oculta menús y toma toda la pantalla. *Nota:* en una iteración futura podría aprovechar el nivel actual congelado como fondo real en vez de crear un nivel de vista previa. |
| `move_hud` (`MOVE HUD`) | **No** *(por defecto)* | Igual que `move_controls`: abre `LayoutEditor` a pantalla completa. |
| `reset` (táctil/HUD) | **No** *(por defecto)* | Evita un toque accidental que deshaga la disposición personalizada en mitad de un nivel; permanece en `OPTIONS` del menú principal. |

### 3.3. Pestaña `GAME`

| Opción (`id`) | ¿Entra en pausa? | Motivo |
|---|---|---|
| `doomsday_form` (`DOOMSDAY FORM`: `HYPER` / `SUPER`) | **No** | Define una elección de historia/forma del prólogo `The Doomsday`; no debe cambiarse a mitad de un combate ni en actos normales. |
| `animation` (`ANIMATION`: `SMOOTH` / `CLASSIC`) | **Sí** | Solo afecta a presentación (`PlayerAnimator` consulta `UserSettings.is_classic_animation()`); no altera físicas ni replays. |

### 3.4. Audio (aún no existe en `options_screen.gd` ni en `user_settings.gd`)

`GameAudio` (`port/engine/audio/game_audio.gd`) ya separa los buses **`Music`** y **`Effects`** bajo **`Master`**, pero **ni `UserSettings` ni `OptionsScreen` tienen hoy ajustes de volumen**. Cuando se añada la pestaña `AUDIO` con barras de volumen de música y efectos (`MUSIC` / `SFX`), **ambas deberán entrar en vivo en el submenú de pausa**.

### 3.5. Organización propuesta del submenú dentro del recuadro

Usando un `UiTabBar` compacto dentro del mismo recuadro (ver `pausa_ajustes_propuesta.png`):

- **`GENERAL`** (siempre visible): `FULLSCREEN` *(solo PC)*, `SCALING`, `SCANLINES`, `FPS COUNTER`, `HUD STYLE` *(cuando haya > 1 personaje)*, `ANIMATION` *(y en el futuro `MUSIC` y `SFX`)*.
- **`TOUCH`** (solo visible si `_has_touch()` es `true`): `BUTTON SIZE` (`UiBar`), `OPACITY` (`UiBar`), `STICK` (`FREE` / `DIRECTIONAL`).

Si no hay soporte táctil (PC sin pantalla táctil), `TOUCH` puede ocultarse o directamente no mostrarse la barra de pestañas, dejando solo la lista plana de `GENERAL` + `BACK`.

---

## 4. Comportamiento

### 4.1. Cómo se abre y se cierra

- **Acción de entrada `&"pause"`:** hoy `TouchLayout` ya define el botón táctil `pause` con `"action": &"pause"` (`res://assets/ui/tactil/pausa.png`, `14×15 px`), pero **la acción `"pause"` aún no existe en `port/project.godot`**. Al implementarse la pausa se debe declarar en `project.godot` con:
  - Teclado: **`Escape`** (estándar en PC). *(Pregunta a Zuy en §6 si `Enter` también abre la pausa durante el gameplay como `key(13)` del original).*
  - Mando: **`JOY_BUTTON_START`**.
  - Táctil: botón **`pause`** de `TouchControls` (y `LevelHud.pause_button` en layout `movil` cuando `TouchControls` no esté activo, hoy solo dibujo).
- **En el menú de pausa abierto:**
  - `Escape` / `B` / `Start`:
    - En la lista principal → cierra pausa (`CONTINUE`).
    - En `OPTIONS` → vuelve a la lista principal de pausa.
    - En un cuadro de confirmación → cancela (`NO`) y vuelve a la lista principal.
  - `Enter` / `A` / toque directo → ejecuta la opción elegida.
  - Al abrir o cerrar, se **consume** el evento de entrada (`set_input_as_handled()`) para que no dispare un salto, un ataque ni una segunda pausa/reanudación en el mismo fotograma.
- **Estados donde NO se permite pausar:**
  - Mientras la tarjeta de acto (`ActCard`) está activa (ya deshabilita `level.process_mode` y oculta `TouchControls`).
  - Durante muerte / Game Over o cinemática de fin de acto / victoria.
  - Durante el fundido de entrada o salida de escena.

### 4.2. Qué se congela y qué sigue activo

Se propone seguir el mismo patrón que ya usa `ActCard` en `final_fall_1.gd` y `the_doomsday.gd` (evita efectos secundarios globales de `get_tree().paused` sobre `ScreenOverlay` y pruebas headless):

- **Se congela:**
  - Simulación del nivel (`level.process_mode = Node.PROCESS_MODE_DISABLED`), tanto para `Level` como para `FlightLevel`. Como `parallax`, `objects_view`, `hud`, `backdrop`, `hazards_view`, `boss_view` y `player_view` avanzan en `_after_level_tick()` conectado a `level.ticked`, quedan congelados automáticamente.
  - Audio de *gameplay*: añadir `set_gameplay_paused(paused: bool)` en `GameAudio` aplicando `stream_paused = paused` a `_music_player` y a los `_effect_players` activos, conservando su posición exacta de reproducción para reanudar sin saltos.
  - Controles táctiles de *gameplay*: al pausar, poner `touch_controls.suppressed = true` y llamar `touch_controls.release_all()` para que ninguna dirección ni el salto queden pegados al reanudar.
- **Sigue activo:**
  - El propio `PauseMenu` (navegación, cursor, toques, confirmaciones, submenú `OPTIONS`).
  - `ScreenOverlay` (`SCANLINES` y `FPS COUNTER` responden al instante).
  - `UserSettings` (guardado en `user://settings.cfg` y aplicación en vivo).
  - `UiInputHints` (cambia entre teclado y mando según la última entrada pulsada).
  - Futuros sonidos de navegación de menú (si se reproducen en un reproductor/bus separado no afectado por `stream_paused`).

### 4.3. Reinicio y checkpoint en la simulación

- Hoy `FlightLevel` ya expone `restart_level()`, pero `Level` (`port/engine/simulation/level/level.gd`) aún **no** tiene métodos públicos `restart_act()` ni `restart_from_checkpoint()` (solo el privado `_respawn(p)` usado al perder una vida, que además conserva el checkpoint y deja objetos como monitores/badniks según su lógica de respawn).
- Al implementar este bloque convendrá exponer en `Level`:
  - `restart_act()`: recarga o reinicia el estado del acto desde `start_position`, borra `checkpoints`, `act_time = 0`, anillos/objetos y cámara.
  - `restart_from_checkpoint()`: reutiliza el flujo de `_respawn(p)` sobre el `LampPost.Checkpoint` guardado (`x`, `y`, `time`) sin descontar una vida (o pregunta a Zuy si debe descontar vida; recomendación: **no descontar vida** en menú de pausa).

### 4.4. Confirmaciones

- **`RESTART`:** sí pide confirmación (`RESTART ACT` / `NO` / `YES`, foco inicial en **`NO`**).
- **`EXIT`:** sí pide confirmación (`EXIT LEVEL` / `NO` / `YES`, foco inicial en **`NO`**).
- **`CHECKPOINT`:** recomendación **no** pedir confirmación (o preguntar a Zuy en §6, ya que se pierden los anillos y el tiempo desde el último Lamp Post).

### 4.5. Qué pasa con `CHECKPOINT` cuando no está disponible

Dos casos distintos:

1. **Acto con checkpoints (p. ej. `Final Fall`) antes de tocar ningún Lamp Post** (`level.checkpoints` vacío para el jugador):
   - Opción A — **Apagado / deshabilitado (`UiText.disabled = true`, color `COLOR_LOCKED #484854`)**: se salta con arriba/abajo y no responde al toque. Mantiene fijas las posiciones de las 5 filas (memoria muscular intacta para `EXIT`).
   - Opción B — **Oculto**: deja 4 filas y mueve `EXIT` hacia arriba al tocar el primer Lamp Post.
   - Opción C — **Igual que `RESTART`**: confuso (dos botones consecutivos harían exactamente lo mismo).
2. **`The Doomsday` (`FlightLevel`, no tiene checkpoints nunca)**:
   - Ocultarlo evita mostrar permanentemente una opción inútil durante toda la fase.

**Recomendación:** en actos normales sin Lamp Post activado todavía, mostrar **`CHECKPOINT` apagado (`COLOR_LOCKED`) y saltarlo al navegar**; en **`The Doomsday`**, **ocultarlo** (solo `CONTINUE`, `OPTIONS`, `RESTART` y `EXIT`).

---

## 5. Táctil, ratón y mando

### 5.1. Pantalla táctil y ratón

- Durante la pausa, la palanca y los botones táctiles de *gameplay* se ocultan (`suppressed = true`), dejando despejado todo el recuadro centrado.
- **Toque / clic directo:**
  - En cada fila del menú principal (área generosa con `HIT_PAD_Y = 4`, igual que `UiOptionRow`).
  - En las pestañas `GENERAL` / `TOUCH` (`UiTabBar.hit_test()`).
  - En filas de `OPTIONS` y directamente en sus flechas `<` / `>` (`UiOptionRow.left_arrow_hit_rect()` / `right_arrow_hit_rect()`), así como en las barras `UiBar` de `TOUCH`.
  - En los botones `NO` y `YES` de la confirmación.
- Se ignoran eventos de ratón emulados desde toques con `UiInput.is_emulated_mouse(event)` (igual que `OptionsScreen`).
- Tocar fuera del recuadro (sobre el velo oscuro) **no** cierra la pausa por defecto para evitar reanudaciones accidentales en móvil.

### 5.2. Mando y teclado

- **Arriba / abajo** (cruceta o stick izquierdo): mueven la selección entre filas habilitadas (saltando `CHECKPOINT` si está deshabilitado).
- **Izquierda / derecha:** cambian valores de `OPTIONS` (`<` / `>`), cambian pestaña con foco en tabs o alternan `NO` / `YES` en confirmación.
- **`LB` / `RB`:** cambian entre pestañas `GENERAL` y `TOUCH` en `OPTIONS` (misma convención que `OptionsScreen`).
- **`A` / `Enter`:** acepta la opción seleccionada.
- **`B` / `Escape` / `Start`:** retrocede o reanuda el juego.

### 5.3. Ayudas de entrada (`UiInputHints`)

- En **PC**, reutilizar `UiInputHints` en la esquina inferior derecha (`MARGIN = 4`):
  - Con teclado: `ENTER SELECT  ESC BACK`.
  - Con mando: iconos de `GamepadIcons` según marca detectada (`Xbox`, `PlayStation` o `Nintendo`) + `SELECT` y `BACK`.
- En **móvil / controles táctiles activos**, `UiInputHints` se oculta automáticamente, igual que en `OptionsScreen` y el resto de menús.

---

## 6. Preguntas para Zuy

1. **Texto corto para «último checkpoint»:** ¿confirmas **`CHECKPOINT`** o prefieres `LAST CHECKPOINT` / `RETRY CHECKPOINT`? *(Recomendación: **`CHECKPOINT`**).*
2. **`CHECKPOINT` sin Lamp Post previo y en `The Doomsday`:** ¿apagado (`COLOR_LOCKED`) antes de tocar el primer Lamp Post y oculto en `The Doomsday`, o prefieres ocultarlo en ambos casos? *(Recomendación: **apagado en actos normales sin Lamp Post y oculto en `The Doomsday`**).*
3. **Tecla para pausar en PC:** además de `Escape` y `Start` (mando), ¿mantenemos también `Enter` para abrir la pausa durante el *gameplay* como `key(13)` en el original? *(Recomendación: **sí, `Escape` y `Enter` abren pausa durante el gameplay**; dentro de pausa, `Enter` selecciona y `Escape`/`Start`/`B` reanudan).*
4. **Destino de `EXIT`:** ¿volver a la pantalla de origen (`ACT SELECT` o `MAIN MENU` / futuro `DATA SELECT`), o ir siempre a `MAIN MENU`? *(Recomendación: **volver a la pantalla de origen**, con fallback a `MAIN MENU`).*
5. **Confirmaciones:** ¿confirmar **`RESTART`** y **`EXIT`** (con foco inicial en `NO`) y dejar **`CHECKPOINT`** directo sin confirmación, o confirmar también `CHECKPOINT`? *(Recomendación: **confirmar `RESTART` y `EXIT`; `CHECKPOINT` directo sin confirmación**).*
6. **Reasignación de controles y editor táctil/HUD en pausa:** ¿confirmas dejar `CONTROLS` (teclado/mando) y `MOVE CONTROLS` / `MOVE HUD` fuera del menú de pausa (solo en `OPTIONS` del menú principal)? *(Recomendación: **sí, fuera en la primera versión**).*
7. **Pestañas en `OPTIONS` de pausa:** ¿separar `GENERAL` y `TOUCH` en dos pestañas compactas dentro del recuadro (listo para añadir `MUSIC`/`SFX` sin crecer en alto), o una sola lista vertical? *(Recomendación: **dos pestañas `GENERAL` / `TOUCH` cuando haya táctil; lista plana en PC sin táctil**).*
8. **Marco visual:** ¿te convence el marco oscuro `#000008` con borde dorado `#F8D800` y el rótulo original `PAUSED` apoyado arriba (como en las maquetas), o prefieres la malla en damero `placa` del HUD? *(Recomendación: **marco dorado `#F8D800` + `PAUSED` original**, más legible sobre niveles oscuros y coherente con los menús).*
9. **Audio durante la pausa:** ¿pausar música y efectos en el punto exacto (`stream_paused`), o dejar la música sonando más baja? *(Recomendación: **pausar música y efectos**, igual que el original y *Sonic 3 A.I.R.*).*
10. **Volumen de audio en `OPTIONS`:** hoy no existen ajustes de volumen en `UserSettings` ni en `OptionsScreen` (aunque `GameAudio` ya tiene los buses `Music` y `Effects`). ¿Se añaden en un bloque aparte antes de implementar la pausa o después? *(Recomendación: **bloque aparte de audio en `OPTIONS`** y luego incluirlos en vivo en la pestaña `GENERAL` de pausa).*
11. **Toque fuera del recuadro:** ¿no hace nada (evita reanudaciones accidentales en móvil) o reanuda la partida? *(Recomendación: **no hace nada**).*
12. **¿Descontar vida en `CHECKPOINT`?** *(Recomendación: **no descontar vida** al usar `CHECKPOINT` ni `RESTART` desde el menú de pausa).*

---

## Archivos de esta propuesta

- **Creados:**
  - `docs/eventos/menu-pausa.md`
  - `docs/img/pausa_propuesta.png`
  - `docs/img/pausa_ajustes_propuesta.png`
- **Modificados:** ninguno (tarea de diseño, sin cambios de código).
