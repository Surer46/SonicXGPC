# Auditoría AUD-A12b — Correcciones de AUD-A12

Rama `anim`, commits `801bd91..e7d3158` (base bloque `f165edb`, base `main` `64c5dbb`).
Suite (`tests/correr_pruebas.ps1`, salida en `.scratch/aud-suite.txt`): `272` pruebas Godot (`0` fallos, mismos 22 mensajes `ERROR:` de pruebas negativas que `main`, sin avisos ni fugas nuevos), `63` pruebas Python (`OK`). `RESULTADO: OK`.

Comprobaciones de la orden (sin hallazgos aparte de los listados abajo):
- Alcance (`git diff --stat f165edb..HEAD`): 5 archivos (`port/engine/player/player.gd`, `port/engine/player/player_animator.gd`, `port/engine/tests/test_a12_estados_anim.gd`, `docs/DECISIONES.md`, `entregas/entrega-2026-12-05-A12b.md`). Sin cambios en `level.gd`, `objects/`, `physics_constants.gd` ni `project.godot`; sin duplicados ni números mágicos nuevos.
- Cambio 5 (`player.gd:318-346,444-476`): `_update_balance()` solo escribe `balance` (no toca posición, velocidades, ángulo, `grounded` ni `_angle_slots`). Orden en `_move()` coincide con `Sonic_Move` -> `Sonic_Balance` -> `Sonic_Lookup`/`Sonic_Duck`/`Obj01_ResetScr` antes de fricción, tracción, paredes, `ObjectMove` y `AnglePos`. Comprobado contra `main` (`.scratch/aud_a12b_check.gd`): fuera del borde no cambia poder agacharse (pendientes suaves `0x08`, `0x10`, `0x1F`, `0xE0`, `0xF0`, pendiente `0x20`, centro de `Monitor` con `standing_on`, agua en `x = 240`, frenado al borde); solo impide agacharse en bordes de terreno (`>= 12 px` sin celda en sensor lateral) y en los `2 px` exteriores de `standing_on` (`Sonic_BalanceOnObj`).
- Replays contra `main` (`C:\ProyectosNE\SXGPC`, `.scratch/aud_a12b_check.gd`):
  - `test_solo_dibujo_replay` (200 ticks): hash `-462065200394634802` y final `[73469, 27400, -512, 204, 1360, 0, 0, 1, 1, 0]` idénticos en `main` y `anim`.
  - `test_solo_dibujo_replay_borde_resorte_parpadeo` (300 ticks): hash `-9137497867518216679` y final `[103375, 199888, 0, 0, 0, 0, 1, 0, 0, 0]` idénticos en `main` y `anim`.
  - Suite de `main` (`248` pruebas Godot, incluidos hashes de `test_replay_a2.gd` y `test_a3_modos.gd`): pasa sin cambios.
- Mutaciones sobre copia en `.scratch/mut_port` (`.scratch/run_mutations.ps1`, salida en `.scratch/mut-results.txt`):
  - Revertir hallazgo 1 (`_reset_on_floor`): fallan `test_resorte_aterriza_en_objeto_y_salta` y `test_resorte_dano_pinchos_mismo_tick`.
  - Revertir hallazgo 3 en `player_animator.gd:157`: falla `test_muerte_con_invulnerabilidad_visible`.
  - Revertir hallazgo 4 (`spring.gd` diagonal, añadir marca en `down`, quitar cada exclusión de `_update_balance`): fallan `test_resorte_diagonal_marca`, `test_resorte_down_no_marca` y `test_equilibrio_exclusiones` (1 fallo por mutación).
  - Revertir bloque de cambio 5 en `_move()`: fallan `test_equilibrio_agachado` y `test_equilibrio_borde_sin_agacharse_ni_camara`.
- `blink_time` con Time Over (`.scratch/aud_a12b_check.gd`): tick 1 `dead=true blink_time=10 invuln=9 anim=4 sprite_vis=true anim_vis=true`; ticks 2-3 `blink_time=0 sprite_vis=true`. Sin efecto visible.

## Hallazgos

### 1. [menor] `port/engine/tests/test_a12_estados_anim.gd:111-136` — `test_equilibrio_borde_sin_agacharse_ni_camara` no falla si se elimina `_reset_scr()`, `ducking = false` o la retirada de `ducking` en `_update_balance()`

- **Qué pasa:** La prueba inicia ambos jugadores (`pd` y `pu`) con `camera_bias_offset = 0`, `look_delay_counter = 0` y `ducking = false`. Por ello:
  1. Eliminar `_reset_scr()` en `port/engine/player/player.gd:466` no rompe ninguna prueba: el sesgo sigue en `0` simplemente por no llamar a `_lookup()`, sin comprobar la regla «el sesgo de cámara vuelve a 0 (`Obj01_ResetScr`)».
  2. Eliminar `ducking = false` en `port/engine/player/player.gd:465` o volver a excluir `ducking` en `port/engine/player/player.gd:320` (`if not grounded or rolling or ducking or spindash or drowning:`) tampoco rompe ninguna prueba, porque nunca se entra a `_move()` en el borde con `ducking == true`.
- **Cómo comprobarlo:** Ejecutar `powershell -NoProfile -ExecutionPolicy Bypass -File .scratch/run_mutations.ps1` (`.scratch/mut-results.txt`, casos `M6b`, `M6c`, `M6d`): las tres mutaciones dan `272 pruebas, 0 fallos`.
- **Corrección propuesta:** Ampliar `test_equilibrio_borde_sin_agacharse_ni_camara` (o añadir un caso) con un jugador en `x = 324` al que se le fija `camera_bias_offset = 40`, `look_delay_counter = 120` y `ducking = true` antes de `step()` con `down` sostenido, comprobando que tras 1 tick `ducking == false`, `balance == 1`, `look_delay_counter == 0` y `camera_bias_offset == 38`.

### 2. [menor] `port/engine/tests/test_a12_estados_anim.gd:588-605` — Ninguna prueba cubre la guarda `blink_time = 0 if (dead or hurt) else invulnerable_time` en `player.gd:287`

- **Qué pasa:** `test_muerte_con_invulnerabilidad_visible` solo prueba Time Over, donde `Level._step_act_times()` activa `dead` *después* de `p.step()`; en ese tick `player.gd:287` todavía ve `dead == false` y escribe `blink_time = 10`, y la visibilidad depende únicamente de `player_animator.gd:157`. Ninguna prueba ejercita una muerte ocurrida dentro de `step()` (como caída por `_level_bound()` con `driven_by_level = true`) ni comprueba `p.blink_time == 0`.
- **Cómo comprobarlo:** En `.scratch/mut-results.txt`, caso `M2b` (revertir `port/engine/player/player.gd:287` a `blink_time = invulnerable_time`): `272 pruebas, 0 fallos`.
- **Corrección propuesta:** Añadir en `test_muerte_con_invulnerabilidad_visible` (o en un caso hermano) una caída fuera del borde inferior dentro de `Level` con `invulnerable_time = 10`, comprobando en el tick de la muerte `p.dead == true`, `p.blink_time == 0`, `a.anim == 4` y `a.sprite.visible == true`.

### 3. [menor] `port/engine/player/player.gd:47-49,95-97,302-306` y `port/engine/player/player_animator.gd:260-261` — Comentarios desactualizados tras el cambio 5

- **Qué pasa:**
  - `port/engine/player/player_animator.gd:260-261` dice «`Player no da balance agachado ni con move_lock`», pero A12b quitó `ducking` de `_update_balance()` (`player.gd:320`): ahora `_move()` impide agacharse en el borde.
  - `port/engine/player/player.gd:47-49`, `95-97` y `302-306` siguen describiendo `balance` y `_update_balance()` como «SOLO DIBUJO», «al final del tick» y «sin tocar la física», mientras que `player.gd:455-469` llama a `_update_balance()` antes del movimiento para decidir el salto de `Sonic_Lookup`/`Sonic_Duck` (`ducking`, `spindash`, `look_delay_counter` y `camera_bias_offset`).
- **Cómo comprobarlo:** Lectura directa de `port/engine/player/player.gd:47-49,95-97,302-306,455-469` y `port/engine/player/player_animator.gd:259-265`.
- **Corrección propuesta:** Actualizar esos cuatro comentarios para reflejar que `_update_balance()` también corre en `_move()` antes de arriba/abajo para impedir agacharse/spindash y mover la cámara en el borde, sin modificar posición, velocidades, ángulo ni sensores.

## Uso del auditor

| Bloque | Ejecutor | Modelo y esfuerzo | Cómo se lanzó | Tokens (total · caché) | Duración |
|---|---|---|---|---|---|
| AUD-A12b | Gemini 4 Neon | `gemini-4-neon-high` (high) | `flujo/ejecutor.py --cli gemini`, conversación nueva `1fd341b5` | 229 887 · 3 692 462 | 9 min 25 s |

- **AUD-A12b:** entrada 185 875, salida 44 012, razonamiento 29 927; estado `SUCCESS`, código 0; +241 -0 líneas en 3 archivos.
