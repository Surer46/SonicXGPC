# Auditoría AUD-A9e

- Rama: `physics` (`8c0f681..ca754d7` sobre `8af70ca`)
- Suite completa (`tests/correr_pruebas.ps1`): Godot 228 pruebas / 0 fallos, Python 63 pruebas / OK, sin `resources still in use` ni avisos nuevos frente a `main`.
- Mutaciones comprobadas (árbol restaurado limpio):
  - b) Comentar asignación de `p.act_time` en `Level._respawn`: 5 fallos (incluye `test_reloj_muerte_normal_restaura_checkpoint`).
  - d) Ignorar `was_time_over` en `Level._respawn`: 1 fallo (`test_reloj_time_over_con_poste_reinicia_a_cero`).
  - e) Quitar `p.time_over = true` en `Level._step_act_times`: 2 fallos (`test_reloj_time_over_con_poste_reinicia_a_cero` y `test_reloj_dos_jugadores_independientes`).

## Hallazgos

### 1. [importante] El reloj sigue contando y puede disparar Time Over mientras el jugador se ahoga
- **Ubicación:** `port/engine/level/level.gd:354`
- **Qué pasa:** `_step_act_times()` omite solo `p.dead or p.gone`. En el port (`port/engine/player/player.gd:1091-1112`), `_drown()` activa `p.drowning = true` y mantiene `p.dead = false` durante `DROWN_FREEZE_FRAMES` (120 ticks) hasta que `_drown_timer == 0`. Durante esos 120 ticks `p.act_time` sigue sumando y, si alcanza `TIME_OVER_TICKS`, marca `p.time_over = true` y llama a `PlayerHealth.kill(p)`, interrumpiendo el ahogo y borrando el tiempo del checkpoint al reaparecer aunque la muerte fue por ahogo. En el original (Final Fall 1), `#1812` fija `R = 2` y `EvenMoreValues!.N = 1`, y `#842` pone `Player_MovementValues.M = 9` de inmediato, por lo que `#1860` (`M != 9`) deja de sumar desde el primer tick del ahogo.
- **Cómo comprobarlo:** Inspeccionar `port/engine/level/level.gd:352-359` y `port/engine/player/player.gd:1091-1115`, o crear una prueba con `p.drowning = true` y `p.act_time = C.TIME_OVER_TICKS - 1` y avanzar 1 tick: `p.act_time` sube a `35940`, `p.time_over` pasa a `true` y `p.dead` pasa a `true` antes de agotarse `_drown_timer`.
- **Corrección propuesta:** Cambiar la condición en `port/engine/level/level.gd:354` a `if p.dead or p.gone or p.drowning: continue` y añadir una prueba que verifique que el reloj se detiene durante `drowning`.

### 2. [menor] Desfase de 1 tick en `cp.time` por orden entre `lp.step()` y `_step_act_times()`
- **Ubicación:** `port/engine/level/level.gd:273-279`
- **Qué pasa:** `Level.tick()` ejecuta `lp.step(self)` (línea 274) antes de `_step_act_times()` (línea 279). Al activar un Lamp Post en el tick `T`, `cp.time` guarda `p.act_time` del tick anterior (`T - 1`), mientras que el reloj termina ese mismo tick en `T` (visible en `port/engine/tests/test_a9_lamp_post.gd:240-255`: tras 600 ticks se mueve al poste, se corre 1 tick más y `cp.time == 600` mientras `p.act_time == 601`). En el original (Final Fall 1), `#1860` (G202) suma 1 a `General Time 2` antes de `#1926`/`#1927` (G210), que copia `CounterValue('General Time 2')` a `GlobalVal(9:J)`, guardando el valor ya incrementado de ese mismo tick.
- **Cómo comprobarlo:** Comparar el orden de eventos `#1860` (G202) y `#1926`/`#1927` (G210) en Final Fall 1 contra `port/engine/level/level.gd:273-279`.
- **Corrección propuesta:** Mover `_step_act_times()` justo antes de `for lp: LampPost in lamp_posts:` (manteniéndolo después de `p.step()`, `TouchResponse.run()`, `Spikes`, `Badnik` y proyectiles para que una muerte en ese tick no sume, y fuera de `if has_layout` o corriendo igualmente cuando `not has_layout`), y ajustar el valor esperado en `test_reloj_muerte_normal_restaura_checkpoint` (601 en vez de 600). No afecta a ningún replay existente.

### 3. [menor] Sin pruebas de Time Over con escudo, invencibilidad, invulnerabilidad o estado `hurt`
- **Ubicación:** `port/engine/tests/test_a9_lamp_post.gd:280-303`
- **Qué pasa:** `PlayerHealth.kill(p)` sí mata ignorando `shield`, `invincible`, `invulnerable_time` y `hurt` (como `#1864` -> `#841`), pero `test_reloj_time_over_con_poste_reinicia_a_cero` solo prueba con `p.rings = 15`. Si alguien cambiara `_step_act_times()` para pasar por `PlayerHealth.hurt()` o comprobar `can_be_hurt()`, la suite no fallaría.
- **Cómo comprobarlo:** Revisar `port/engine/tests/test_a9_lamp_post.gd:280-303`.
- **Corrección propuesta:** Añadir aserciones o un caso en `test_a9_lamp_post.gd` que dispare Time Over con escudo activo, `invincible = true`, `invulnerable_time > 0` y `hurt = true`, verificando que mata en todos los casos sin derramar anillos.

## Dudas (sistemas aún no existentes en el port)

- **Condiciones de `#1860` sin equivalente todavía en `port/engine/`:**
  - `EvenMoreValues!.D == 0`: en el original, `D = 1` marca fin de acto (G215/G216 `#2048`/`#2064`, seguido de G217 con `zoneend`, `RingBonus` y `TimeBonus`). El port no tiene aún sistema de fin de acto; cuando se implemente, `_step_act_times()` deberá detener el reloj en ese estado.
  - `LevelCard_Fade 2.B >= 128`: en el original, la tarjeta de título del acto (G203/G204 `#1867-#1868`, `#1877-#1878`) retiene el reloj hasta que empieza a desvanecerse (`B >= 128`). El port no tiene aún tarjeta de título ni pausa; cuando existan, deberán pausar `_step_act_times()`.


## Uso del auditor

| Bloque | Ejecutor | Modelo y esfuerzo | Cómo se lanzó | Tokens (total · caché) | Duración |
|---|---|---|---|---|---|
| AUD-A9e | Gemini 4 Neon | `gemini-4-neon-medium` (medium) | `flujo/ejecutor.py --cli gemini`, conversación nueva `04114538` | 100 959 · 1 017 554 | 3 min 34 s |

- **AUD-A9e:** entrada 88 077, salida 12 882, razonamiento 8 049; estado `SUCCESS`, código 0; +34 -0 líneas en 1 archivo.
