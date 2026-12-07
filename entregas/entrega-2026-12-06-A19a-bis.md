# Entrega A19a-bis — Fang: hallazgos de AUD-A19a y decisiones de Zuy

Rama `anim`. Sin merge ni push.

## Commits

- `f8930b2` 1. Sexto resto de Fang (#167)
- `4ac4116` 2. Constantes de límites y del resto grande
- `972deda` 3. Prueba de #131 sin atacar
- `eb26593` 4. #92 antes que #93 al terminar el paneo
- `ad149de` 5. Pasar por encima de fangstart empieza la pelea (#75)
- `518edf6` 6. Decisiones de Zuy sobre Fang
- Esta entrega, en un commit aparte.

## Archivos (regla 12)

Creados: `entregas/entrega-2026-12-06-A19a-bis.md`.

Modificados:
- `port/engine/objects/fang_boss.gd`
- `port/engine/physics_constants.gd` (solo sección Fang)
- `port/engine/tests/test_a19a_fang.gd`
- `docs/DECISIONES.md` (solo sección A19a)

`level_triggers.gd` sin cambios. Queda `.scratch/arena_scan.py` (ignorado por git, sin ejecutar; ver Pendiente).

## Puntos

1. `[77, -11, 23]` al final de `FANG_DEBRIS`. La prueba espera 6 restos y comprueba que los cuatro `77` tienen velocidad, suben al salir y no giran, igual que entre sí.
2. `FANG_TRIGGER_LIMIT_LEFT`, `FANG_TRIGGER_LIMIT_RIGHT`, `FANG_DEBRIS_BIG_OBJECT := 76`, usadas en `fang_boss.gd`.
3. Prueba nueva `test_d_invencible_sin_atacar` (aire y suelo): 7 golpes restantes, `D = 40`, `ysp = -0x600`, sin daño, anillo intacto.
4. El decremento de `camera_rise` (#93) pasa de `_step_entry` a `_step_camera`, después de #92. `arena_offset_y` se asigna después, con B ya actualizado (#1769, G189). Prueba `test_f_control_un_tick_despues_de_b_cero`: con B = 1 y la cámara en rango, el tick 1 deja B = 0 con control bloqueado; el tick 2 lo devuelve.
5. `FangBoss.crosses_start(box, start)`: solape horizontal y `box.position.y < start.end.y`, con `rect_of`. Pruebas `test_b_salto_por_encima_de_fangstart` (arranca sin tocar la caja y llega a `fight_on`) y `test_b_por_debajo_de_fangstart_no` (borde en la parte alta de la caja del jugador o más arriba: no; 1 px más abajo: sí). Fila añadida en DECISIONES.md.
6. Marcadas `- [x] Zuy, 2026-12-06`: reaparición, salir de la arena, una sola bala, velocidad de la bala (también la fila "Bala" de Preguntas, que repite ambas), entrada con varios jugadores y #130 con #134.

## Mutaciones

- Punto 3 (`if p.invincible` detrás de `if not is_attacking(p)`): falló `test_d_invencible_sin_atacar -> suelo=false: [false, 8, 0, 256, false, 1]` (420 pruebas, 1 fallo). Revertida.
- Punto 4 (orden viejo, #93 antes de #92): falló `test_f_control_un_tick_despues_de_b_cero -> fin del paneo: [[0, false, false, 0], [0, false, false, 0]]` (421 pruebas, 1 fallo). Revertida.

## Suite

Final: **423 pruebas Godot, 68 Python, 0 fallos**. En verde antes de cada commit. Ningún valor esperado ajeno ni hash de replay cambiado; en A19a solo cambia el 5 → 6 de restos.

## Pendiente para el orquestador

1. **Riesgo de bloqueo por el punto 5 (deducido del código, sin reproducir).** `#76` sigue exigiendo solapar `fangboss` (borde superior y = 2451). Si el jugador entra desde muy arriba y cruza x 6236..6251 por encima de esa caja (por ejemplo, sobre una plataforma alta), `stop_reached` no se activa: `#78` lo sigue empujando a la derecha sin control. No comprobé si Act 1 tiene suelo por encima de la arena que lo permita (la ejecución del script de barrido fue denegada). Opción propuesta: aplicar a `#76` la misma regla de `crosses_start`. No lo hice porque el bloque solo cambia `#75`.
2. Por la misma regla, cualquier ruta que pase por x 6046..6061 por encima de la arena, a cualquier altura, arranca la pelea. Sin comprobar en el mapa.
3. DECISIONES.md, fila "Saltarse la pelea" (Preguntas para Zuy) sigue sin marcar y dice "como el original": quedó superada por la fila nueva de `#75`. No la toqué ("No cambies el resto").
