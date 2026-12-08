# Bloque A41 (reanudar): esquinas

- **Ejecutor:** DeepSeek 4.1 Flash por OpenCode (`--cli opencode`, esfuerzo `#max`)
- **Worktree:** `C:\ProyectosNE\SXGPC-wt\nivel`
- **Fecha:** 2026-12-08

Nota del orquestador: la primera corrida de A41 se cortó tras 222 acciones, por el límite de contexto, sin commits.
- Dejó la sonda (`.scratch/a41_sonda.gd`) y la lista de fallos (`.scratch/a41_fallos.txt`, 49 líneas).
- Dejó una corrección a medias sin commit en `player.gd` (`_lrb_angle_counts` en `_calc_room_in_front` y `_landing_angle` en `_land` y `_hit_ceiling_or_floor`) y en `physics_constants.gd`.

```text
Eres un ejecutor del proyecto Sonic XG+ Classic. Trabajas en el worktree C:\ProyectosNE\SXGPC-wt\nivel, rama nivel. No hagas merge, push ni cambies de rama. Sigues un bloque que otra corrida dejó a medias: lee C:\ProyectosNE\SXGPC\Prompts\prompts-2026-12-08-A41.md (el bloque completo) y AGENTS.md. Ahorra contexto: no releas player.gd entero; usa grep y lee solo las funciones que necesites.

REGLAS DE COMANDOS (cualquier otra orden se niega):
- Lee con tu herramienta de lectura, busca con grep o glob, y escribe con tus herramientas de escritura y edición.
- En la shell solo puedes usar, una orden por vez, sin ; ni && ni | ni variables:
  - git status, git diff, git log, git show, git add y git commit;
  - la suite: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1
  - Godot: C:/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe --headless --path port --script res://ruta.gd
- Todo guion de Godot que corras debe extender SceneTree y terminar con quit().
- Para ver el resultado de la suite, lee .scratch/suite.txt.
- Para revertir una mutación, deshaz el cambio con edición (no uses git checkout).

ESTADO QUE ENCUENTRAS
- git diff: corrección sin commit en port/engine/player/player.gd y port/engine/physics_constants.gd:
  - el sensor de empuje ignora celdas de pendiente (_lrb_angle_counts);
  - al aterrizar no se toma un ángulo de pared (_landing_angle).
- .scratch/a41_fallos.txt: fallos ANTES de la corrección (FRENADO en (15,108) y (511,118); DENTRO en (329,76) y (350,76); y más).
- La sonda: .scratch/a41_sonda.gd. Hay sondas de exploración en port/.scratch/; no las versiones.

QUÉ HACES
1. Lee git diff y .scratch/a41_fallos.txt. Corre la sonda con la corrección puesta y guarda la salida en .scratch/a41_fallos_despues.txt (si la sonda escribe siempre a a41_fallos.txt, copia antes la lista vieja a .scratch/a41_fallos_antes.txt con tu herramienta de escritura).
2. Si quedan fallos, termina la corrección (la causa, no casos por coordenada; constantes en physics_constants.gd). Si la corrección no tiene sentido según la Sonic Physics Guide, cámbiala y explica por qué.
3. Corre la suite. Si cambia algún hash de replay (test_replay_a2, test_a3_modos, test_a12_estados_anim, ff1-ejemplo.sxr), NO actualices el valor esperado: anota qué prueba y qué valor cambia, sigue y entrégalo así; el orquestador decide.
4. Prueba port/engine/tests/test_a41_esquinas.gd con casos reales de la lista (al menos un FRENADO, un DENTRO y el de la plataforma del video si la sonda lo encontró) y un caso de pared real que sí frena.
5. Mutación: quita la corrección, comprueba que test_a41_esquinas falla y restaura.
6. Commit: "A41: 2. Corrección de esquinas".
7. Escribe entregas/entrega-2026-12-08-A41.md (contenido de la sección AL TERMINAR del bloque completo) y haz el commit "A41: 3. Entrega".
```
