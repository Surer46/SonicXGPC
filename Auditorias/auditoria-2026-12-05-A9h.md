# Auditoría A9h (orquestador)

Bloque pequeño (198 líneas, 5 archivos): auditado por el orquestador, leyendo el diff `ca754d7..8111af3` y la entrega. El cambio en `player.gd` solo limpia `pushing`, que no es física: ningún código del motor fuera de las pruebas lee `p.pushing`, como confirma un grep en `port/engine`. Los objetos usan su propio `_pushing`.

| Hallazgo | Corrección | Estado |
|---|---|---|
| AUD-A9e 1: el reloj avanzaba durante el ahogo | `_step_act_times` salta `p.drowning`. Coincide con #1812, #842 y #1860 (M == 9 detiene General Time 2). Mutación probada. | OK |
| AUD-A9e 2: `cp.time` iba un tick atrás | `_step_act_times` corre antes de los Lamp Posts (G202 antes de G210) y también sin layout. Las pruebas se ajustaron a 601 y 1. | OK |
| AUD-A9e 3: faltaban pruebas de Time Over con protecciones | Escudo, invencible, invulnerable y hurt: los 4 casos mueren sin soltar anillos. | OK |
| AUD-A10 1 (causa raíz): `pushing` no se limpiaba al girar | `_move_left` y `_move_right` limpian `pushing` cuando cambia `facing_left`, como `Sonic_MoveLeft`/`Sonic_MoveRight` de Sonic 2. Mutación probada. | OK |

- Sin hallazgos nuevos.
- Suite del orquestador en `physics`: Godot 231/0, Python 63 OK. Sobre la fusión con `anim` en `main`: Godot 248/0, Python 63 OK.
