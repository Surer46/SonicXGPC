# Auditoría A10b (orquestador)

Bloque pequeño (256 líneas, 3 archivos, sin física del jugador): auditado por el orquestador, leyendo el diff `f960ed2..af26635` y la entrega.

| Hallazgo de AUD-A10 | Corrección | Estado |
|---|---|---|
| 1. Anim de empujar pegada | 23/24 solo con `pushing`, `gsp == 0` y pulsando hacia donde mira (`_pressing_forward`). La causa raíz en `player.gd` va en A9h. | OK |
| 2. Frenar y mirar arriba con move_lock | Ambas exigen `move_lock == 0`; mirar arriba también suelo plano, con la misma condición que `player.gd:370`. | OK |
| 3. La imagen 0 duraba un tick menos | No se llama a `advance()` el tick del cambio de animación (`# ESTIMADO`, B7 sección 2). | OK |
| 4. Un target que no es Player fallaba | `target as Player`; si es null, se oculta. | OK |
| 5. Pruebas que faltaban | Cargador con objeto o archivo inexistente, rotación aplicada, repeat 2. | OK |

- Sin hallazgos nuevos. Solo dibujo: no toca `player.gd` ni archivos de física.
- Suite del orquestador en `anim`: Godot OK (239), Python OK (63), `RESULTADO: OK`.
