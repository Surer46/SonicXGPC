# Auditoría A14b (orquestador, 2026-12-06)

Bloque: A14b. Ejecutor A (Claude `sonnet[1m]`), rama `anim`. Corrige los hallazgos de AUD-A14 y añade el frame 10.
Auditada por el orquestador: el código cambia unas 120 líneas en 6 archivos, sin física del jugador.

## Revisado

- **`act_end.gd`:**
  - `M` es el centro de la vista (#1771); `lock_x` resta media pantalla.
  - #1769 usa la división entera B / 2.
  - #1963/#1964 solo en el frame 9.
  - #1870 solo en el frame 10, con `J == 0`.
  - `next_frame` sale de `BONUS_NEXT_FRAME_BY_FRAME`: 9→6, 10→51.
- **Ciclo `RefCounted` eliminado.** El letrero y la cápsula emiten por `level.act_end.sound_requested`. Las conexiones que quedan solo están en las pruebas.
- **`boss_platform.gd`:** con #2218 negado, el flag queda apagado solo si alguien está encima y en el suelo. Coincide con #2218/#2219/#2220 en todos los casos.
- **`signpost.gd`:**
  - El golpe lee `xsp`.
  - #2048 se dispara una sola vez (`rest == N + 1`).
  - La tabla de animaciones pasa a `physics_constants.gd`.
- **`SIGNPOST_SPARKLE_LIFE = 20`:** 3 fotogramas a velocidad 15, según `animations.json`. Correcto.
- **Constantes y campos quitados:**
  - Ni `PLAYER_VICTORY_Y` ni `_animal_seeded` tienen usos.
  - La pose de victoria sigue funcionando por `Player.victory_pose`.
- **Fugas en salida:** 0, según la entrega.

## Fusión

- Conflicto en `player_animator.gd`: la pose de victoria de A14 contra la pared y el peel-out de A17b.
- **Resolución:** la victoria va primero. Solo aplica en el suelo y con el jugador detenido.
- **Suite tras la fusión:** 385 pruebas Godot con 0 fallos, y 64 de Python OK. Commit e3b895d.

## Pendientes

- **Zuy:**
  - Plataformas del jefe con varios jugadores.
  - Tamaño del sensor del botón de la cápsula (`CAPSULE_SENSOR_DEPTH = 4`, estimado).
- **Orquestador:** en la arena del Acto 2, `M` no baja si el jugador retrocede con la cámara bloqueada. Es un caso menor; se revisa junto con la cámara de A18.
- `boss_platforms` en `_respawn` no tiene prueba propia.

Veredicto: **aceptado**.
