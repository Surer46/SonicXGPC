# Auditoría AUD-A17b — correcciones de AUD-A17 (2026-12-06)

- Rama: `physics` (`acca6a7..06f58bb`, 8 commits; merge `b420bdd` excluido salvo impacto en A17).
- Alcance (`git diff --stat acca6a7..06f58bb`): 9 archivos, todos dentro de los límites del prompt (`docs/DECISIONES.md`, `docs/eventos/final-fall-a17.txt`, `entregas/entrega-2026-12-06-A17.md`, `entregas/entrega-2026-12-06-A17b.md`, `port/engine/level/level.gd`, `port/engine/physics_constants.gd`, `port/engine/player/player.gd`, `port/engine/player/player_health.gd`, `port/engine/tests/test_a17_habilidades.gd`). Sin duplicados (regla 12). Sin `CharacterBody2D`/`Area2D`/`Input`/floats/RNG sin semilla ni números de física fuera de `physics_constants.gd`.
- Suite (`powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/aud-suite.txt 2>&1`): Godot **363 pruebas, 0 fallos** (38 en `test_a17_habilidades.gd`; +19 frente a los 344 de la entrega por el merge `b420bdd` con A16); Python **63 pruebas, OK**; `RESULTADO: OK`; **0 avisos nuevos** frente a `main`. Hashes de `test_replay_a2.gd`, `test_a3_modos.gd` y `test_a12_estados_anim.gd` sin tocar y en verde.
- Mutaciones manuales sobre `test_a17_habilidades.gd` (8 aplicadas y revertidas, `git diff` vacío): todas matadas (8/8):
  - M1 `player.gd:816` (quitar `jumping = false` en `_release_wall`) → fallan `test_pared_no_repega_tras_agotarse`, `test_pared_no_repega_tras_separarse`.
  - M2 `player.gd:783` (quitar `y_sub += C.WALLJUMP_SLIDE_SPEED`) → fallan `test_pared_resbala_1px_por_tick`, `test_pared_resbala_hasta_el_suelo`, `test_pared_cae_al_agotarse`.
  - M3 `player.gd:655-656` (quitar exclusión `left`/`right` en `_looking_up`) → falla `test_peelout_con_direccion_salta`.
  - M4 `player.gd:698` (`_reset_scr_part2()` → `_lookup(input)` en `_peelout_step`) → falla `test_peelout_no_mueve_la_camara`.
  - M5 `level.gd:236` (quitar `p.wall_edge_query = touches_camera_edge` en `add_player`) → fallan `test_level_enlaza_y_suelta_la_consulta`, `test_level_recarga_limpia_habilidades`.
  - M6 `player.gd:748-749` (quitar `wall_side` y `facing_left` en `_try_wall_stick`) → falla `test_pared_mira_a_la_pared_desde_el_primer_tick`.
  - M7 `player_health.gd:173` (quitar `p.reset_abilities()` en `respawn`) → falla `test_respawn_limpia_habilidades`.
  - M8 `player.gd:856` (`Vector2i.ZERO` → `Vector2i(-21, -33)` en `starl 4`) → falla `test_efectos_desfase_y_direccion`.

---

## Hallazgos

### 1. [importante] `port/engine/level/level.gd:251-255` y `port/engine/tests/test_a17_habilidades.gd:462-475,603-618` — `touches_camera_edge()` es inalcanzable para un `Player` real dentro de `Level`, y en el original `Active 27` es un marco de la vista visible (no del nivel)

- **Qué pasa:**
  1. `touches_camera_edge(rect)` comprueba `rect.position.x <= camera.min_x or rect.end.x >= camera.max_x + camera.screen_size().x`. Con los límites que asigna `Level._apply_bounds()` (`level.gd:509-513`), `Player._level_bound()` (`player.gd:886-890`) recorta `pixel_x()` a `>= camera.min_x + LEVEL_BOUND_LEFT_MARGIN` (`min_x + 16`). En esa posición límite, `_wall_sensor_rect(-1)` (`player.gd:723-727`) da `x0 = (min_x + 16) - 10 - 2 = min_x + 4 > min_x`: la condición izquierda `rect.position.x <= camera.min_x` nunca se cumple para un jugador en `Level`. Incluso con una pared sólida en la columna 0 (`x = 0..15`), en `x = 26` (`rect.position.x = 14`) o forzado en `x = 16` (`rect.position.x = 4`), `touches_camera_edge()` devuelve `false` y Sonic se pega. En el borde derecho (`right_edge = map_w`), ante una pared en la última columna (`x = 2032..2047`), Sonic queda en `x = 2021` (`rect.end.x = 2034 < 2048`), así que también devuelve `false` y se pega (y sin pared en la última columna `LevelCollisionMap.get_cell()` devuelve `null` fuera del mapa, por lo que `_wall_touching(1)` ya es `false`).
  2. `test_pared_level_borde_de_camara` y `test_level_enlaza_y_suelta_la_consulta` solo pasan `Rect2i` sintéticos (`x = 0`, `x = 2045`) a `touches_camera_edge()`; nunca prueban `p.step()` de un jugador en `Level` contra una pared en el borde.
  3. **Fidelidad de `Active 27` (duda 1 de la entrega):** en `.scratch/ev9.txt` y `.scratch/ev10.txt` **ningún evento mueve `Active 27`** (solo `#2367/#2368` en F9 y `#2323/#2324` en F10 cambian su animación `0`/`1` según `GlobalVal(29:AD)`). Su instancia en `layer 1` (`scroll_x = 1.0, scroll_y = 1.0`, `.scratch/frame9.json:17647-17652` y `frame10.json:16532-16537`) en `(-72, -485)` / `(-72, -23)` con hotspots `(-67, -53)` / `(-67, -19)` coloca sus barras rojas opacas en `x = -5..-2` y `321..324` (`1961.png`/`377.png`, hueco `320` px, 4:3) o `x = -5..-1` y `429..433`/`430..433` (`8705.png`/`8173.png`, hueco `428..429` px, 16:9). Es un marco del tamaño exacto de la **pantalla visible**, no del nivel completo (en Fusion corresponde a `Follow the frame` desactivado; ver Duda 1 abajo). Además, con varios jugadores (regla 6c), usar `camera.cam_x` de una sola cámara bloquearía el salto de pared a jugadores fuera de pantalla; hoy con `camera.min_x`/`max_x` no los acopla (`PROBE_MULTIPLAYER: cam_x=840 p2_stuck=true`).
- **Cómo comprobarlo:**
  - `& C:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path port --script ../.scratch/aud_a17b_probes.gd` →
    - `PROBE_EDGE_LEFT26: rect=[P: (14, 86), S: (3, 28)] edge=false stuck=true`
    - `PROBE_EDGE_LEFT16: rect=[P: (4, 86), S: (3, 28)] edge=false stuck=true`
    - `PROBE_EDGE_RIGHT2021: rect=[P: (2031, 86), S: (3, 28)] edge=false stuck=true`
    - `PROBE_VIEWPORT_VS_LEVEL: cam_x=480 min_x=0 max_x=1728 at_view_left=false at_view_right=false`
  - `Select-String -Path .scratch/ev9.txt,.scratch/ev10.txt -Pattern "Active 27"` → solo `#595/#596`, `#2367/#2368` (F9) y `#521/#522`, `#2323/#2324` (F10); cero acciones de posición.
  - `python -c "from PIL import Image; ..."` sobre `1961/8705/377/8173.png` → barras opacas en `[0..3]/[326..329]` (330 px) y `[0..4]/[434..438]` o `[0..3]/[435..438]` (439 px).
- **Corrección:** Decisión pendiente de diseño (ver pregunta para Zuy abajo): definir si `touches_camera_edge()` debe comprobar (a) los bordes de la **vista visible** `[camera.cam_x, camera.cam_x + screen_w]` (como `Active 27` en el original, especificando qué pasa con jugadores fuera de cámara bajo regla 6c), o (b) los bordes del nivel teniendo en cuenta `LEVEL_BOUND_LEFT_MARGIN` / columnas extremas del mapa, o (c) eliminarse si el borde del nivel ya no debe bloquear paredes. Añadir prueba de integración con `Level` + `Player.step()` en el borde elegido (no solo `Rect2i` sintéticos).

---

### 2. [menor] `docs/eventos/final-fall-a17.txt:43` — Polaridad invertida de `GlobalVal AD(29)`

- **Qué pasa:** La nota de línea 43 dice `GlobalVal AD(29) = aspecto de pantalla (Ini 'stats','aspect': 0 = 4:3, 1 = 16:9)`. En los eventos es al revés: `1 = 4:3` y `0 = 16:9`. En `.scratch/ev9.txt`, `#2367` (`AD == 1`) selecciona `Active 27 animation(0)` (`1961.png`, 330 px = 4:3) y activa `G252` (`GUI_Pause` en `x=160` = 320/2) y `G254` (`Active 34` en `x=332`), mientras `#2368` (`AD == 0`) selecciona `animation(1)` (`8705.png`, 439 px = 16:9) y activa `G253` (`GUI_Pause` en `x=216` = 432/2) y `G255` (`Active 34` en `x=432`). (Preexistente de A17.)
- **Cómo comprobarlo:** `Select-String -Path .scratch/ev9.txt -Pattern "Event #(2367|2368|2373|2376|2379|2382) " -Context 0,4` y `manifest.json` (`1961` = 330 px, `8705` = 439 px).
- **Corrección:** Cambiar la nota en `docs/eventos/final-fall-a17.txt:43` a `0 = 16:9, 1 = 4:3`.

---

## Verificación de puntos específicos de la orden

- **(c) `#712` y conteo de 30 px (duda 3):** Confirmado contra `.scratch/ev9.txt` (`#568` activa `G85` antes de `#595/#596`, por lo que `G85` empieza en el tick 2; `#712` corre 30 veces mientras `walljump` baja `30 -> 0` y `#713` suelta en el tick 31 tras el 30.º píxel) y `PROBE_SLIDE_SUBPX`: `t1=25664` (`(100 << 8) + 0x40`), `t30=33088` (`diff=7424` = 29 px), `t31=33344` (`diff=7680` = 30 px, `ysp=56`, `wall_stuck=false`). Conserva subpíxeles.
- **(d) `_release_wall()` pone `jumping = false`:** Revisados todos los usos de `jumping` en `port/engine/`. Salto normal (`_jump` pone `jumping = true`), salto de pared (`_wall_leap` vuelve a poner `jumping = true`), control aéreo (`_chg_jump_dir` solo mira `rolljumping`; `PROBE_RELEASE_EFFECTS: air_ctrl=[-48, true]`) y rebote en badniks/monitores (`badnik.gd`, `monitor.gd`, `motobug.gd`, `shooter_bot.gd` miran `rolling`/`spindash`/`invincible`, no `jumping`, y `_release_wall()` mantiene `rolling = true`) sin roturas.
- **(e) `reset_abilities()`:** `player.gd:642-649` limpia exactamente los 7 campos de A17 y no toca `wall_edge_query` ni el resto del jugador (`PROBE_RESET_ABILITIES: a17=[false, 0, false, 0, 0, 0, false] preserved=[true, 768, 12, true, true]`). Invocado en `PlayerHealth.respawn()` (`player_health.gd:173`) y `Level._clear_objects()` (`level.gd:472`).
- **(f) Peel-out:** `_looking_up()` excluye `left`/`right`. `_reset_scr_part2()` en `_peelout_step()` no mueve la cámara en carga (`test_peelout_no_mueve_la_camara`), devuelve a 0 un bias previo (`PROBE_PEELOUT_BIAS: before=[120, 22] after=[true, 120, 0]`) y no tiene efectos fuera del peel-out.
- **(g) Replays y `final-fall-a17.txt`:** Hashes de `test_replay_a2.gd`, `test_a3_modos.gd`, `test_a12_estados_anim.gd` intactos y en verde. Comparación completa de todos los eventos de `docs/eventos/final-fall-a17.txt` frente a `.scratch/ev9.txt` y `.scratch/ev10.txt`: 0 discrepancias.

---

## Dudas (sin comprobar por restricción de `mfa_reader.py`)

1. **Bit `Follow the frame` de `Active 27` en el `.mfa`:** `.scratch/frame9.json` y `frame10.json` no exportan `oc_flags2`/`follow_frame`, y `tools/fusion/mfa_reader.py` no puede ejecutarse aquí. Todos los indicios indirectos (cero eventos de movimiento, capa con `scroll_x = 1.0`, coordenadas `(-5, -4)` / `(-5, -432)`, ancho exacto `320`/`428` px conmutado por `GlobalVal AD`) apuntan a `Follow the frame = OFF`, pero el bit exacto en el `.mfa` queda por verificar si se decide replicar el borde de pantalla visible.

---

## Preguntas para Zuy (decisiones de diseño)

1. **Borde de exclusión del salto de pared (`touches_camera_edge`):** ¿Debe bloquear el pegado en el borde de la **vista visible** `[cam_x, cam_x + screen_w]` (como apunta `Active 27` en el original; definir entonces cómo trata a jugadores secundarios fuera de cámara bajo la regla 6c), en los **bordes del nivel** (ajustando el margen a `LEVEL_BOUND_LEFT_MARGIN` / columna extrema para que sea alcanzable por un jugador real), o eliminarse si las paredes del borde del nivel sí deben permitir pegarse?

---

## Uso del auditor

| Bloque | Ejecutor | Modelo y esfuerzo | Cómo se lanzó | Tokens (total · caché) | Duración |
|---|---|---|---|---|---|
| AUD-A17b | Gemini 4 Neon | `gemini-4-neon-high` (high) | `flujo/ejecutor.py --cli gemini` | 299 607 · 5 337 960 | 8 min 51 s |

## Nota del orquestador

Comprobé que el árbol de `physics` quedó limpio tras las mutaciones temporales: `git diff` vacío, solo archivos sin seguimiento. El hallazgo 2 (polaridad de `AD(29)` en `docs/eventos/final-fall-a17.txt`) se corrigió en `physics` antes del merge. El hallazgo 1, sobre qué bordes cuentan para el salto de pared, cambia cómo se juega, así que quedó en `docs/DECISIONES.md` para que lo decida Zuy. Hasta que decida, `touches_camera_edge()` se deja como está: no bloquea ninguna pared real.
