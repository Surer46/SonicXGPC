# Bloque A22b (reanudación)

Nota del orquestador: A22b se cortó tras el punto 2 al cerrarse la pestaña de la terminal. Sigue desde el punto 3.

```text
REANUDACIÓN: este bloque se cortó al cerrarse la terminal. Los puntos 1 y 2 ya tienen commit (git log --oneline main..anim). La mutación del punto 2 (quitar "if _first_bad_tick < 0:") quedó aplicada al cortarse; el orquestador ya la revirtió (git diff vacío). Antes de seguir, confirma en la entrega que hiciste fallar la prueba con ella; si no consta, repítela y revierte. Sigue desde el punto 3.

Eres el Ejecutor A del proyecto Sonic XG+ Classic. Ya arrancas dentro del worktree C:\ProyectosNE\SXGPC-wt\anim (rama anim). Bloque A22b: corregir los hallazgos de la auditoría de A22. Lee AGENTS.md (regla 9b: nada de "cd … &&" ni cd encadenado; usa rutas relativas o git -C). El informe está en entregas/auditoria-A22.md (sin seguimiento, no lo añadas a commits). El script de comprobación del auditor está en .scratch/aud_a22_check.gd. El prompt de A22 está en Prompts/prompts-2026-12-07-A22.md; sus LÍMITES siguen vigentes.

QUÉ HACER (un commit por punto, con la suite completa en verde antes de cada uno; mensaje "A22b: <n>. <resumen>")
1. Hallazgo 1. ReplayFile.from_text rechaza con error claro:
   - frame <= 0;
   - hash final fuera de [0, HASH_MODULUS);
   - checks con tick <= 0, tick > ticks, ticks no estrictamente crecientes o hash fuera de rango;
   - números negativos en ticks, máscara, repeticiones y screen.
   Añade todos esos casos a test_d_archivos_malos. Comprueba con .scratch/aud_a22_check.gd que ya no cargan.
2. Hallazgo 2:
   - En el caso at_check de test_divergencia_y_version_distinta, corrompe también checks posteriores y final_hash. Comprueba que sigue informando el primer tick que diverge. Mutación a mano: quita "if _first_bad_tick < 0:" en replay_session.gd y comprueba que la prueba falla. Revierte (git diff vacío).
   - Añade una prueba de sesión que reproduzca un archivo corto del Acto 2 (frame 10) pasando --acto 1 --replay: gana el frame del archivo y llega a REPLAY OK.
   - Añade otra con frame 99: error claro y sin reproducir.
3. Hallazgo 4: un replay de 0 ticks compara final_hash y final_pos con lo que escribe save_recording() en 0 ticks, y diverge si no coinciden. Añade la prueba.
4. Hallazgo 5: saca la generación del ejemplo de las funciones test_*. Debe seguir invocable con --generar-replay-ejemplo, con el mismo comando de la entrega de A22 o uno nuevo documentado. Que la suite no cuente una prueba vacía.
5. Entrega: entregas/entrega-2026-12-07-A22b.md con:
   - commits;
   - archivos creados y modificados;
   - la mutación;
   - la suite (Godot y Python).
   Commit "A22b: 5. Entrega".
No fusiones a main ni hagas push. Suite: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1 y lee solo el final de .scratch/suite.txt.
```
