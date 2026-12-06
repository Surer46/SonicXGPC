# Bloque A14b (continuar): fusión en curso de main en anim

- **Ejecutor:** A (Claude Sonnet 5.5, `flujo.cmd ejecutor --cli claude`), conversación nueva
- **Worktree:** `C:\ProyectosNE\SXGPC-wt\anim` (rama `anim`, A14 en 90c70c0; fusión de main bc3267b ya empezada)
- **Fecha:** 2026-12-06

Nota del orquestador: la primera corrida de A14b se detuvo porque `git merge main` pedía aprobación. El orquestador ya lanzó la fusión con el main actual: trae A11 (plataformas), A13 (escena), A15 (arietes y Knux Rocks) y A16 (disparadores de Final Fall). Quedan 5 archivos en conflicto. El prompt original (`Prompts/prompts-2026-12-06-A14b.md`) sigue valiendo para los hallazgos 1–12; este solo cambia el paso 1.

```text
Eres el Ejecutor A del proyecto Sonic XG+ Classic. Ya arrancas dentro del worktree C:\ProyectosNE\SXGPC-wt\anim (rama anim). Bloque A14b: terminar la fusión de main en anim y corregir los 12 hallazgos de la auditoría AUD-A14. Lee AGENTS.md antes de empezar (en especial la regla 9b: nada de "cd … &&" ni cd encadenado; usa rutas relativas o git -C).

ESTADO AL ARRANCAR
- Hay una fusión en curso (git status: "You have unmerged paths"). NO hagas git merge --abort ni otro git merge: resuelve los conflictos y haz git commit. Los 5 archivos en conflicto: docs/DECISIONES.md, port/engine/level/level.gd, port/engine/objects/object_loader.gd, port/engine/physics_constants.gd, port/engine/tests/test_a6_nivel.gd.

PASO 1 (sustituye al paso 1 de Prompts/prompts-2026-12-06-A14b.md)
- DECISIONES.md y physics_constants.gd: conserva las secciones de los dos lados, una tras otra; ninguna constante duplicada (comprueba con grep que cada "const NOMBRE" aparece una sola vez).
- level.gd: conviven platforms (A11), spiked_rams y knux_rocks (A15), triggers / LevelTriggers (A16) y act_end, goal_parts, boss_platforms, boss_lock_x, boss_min_x (A14), en campos, tick(), _clear_objects(), _load_objects(), _respawn() y set_objects (usa la firma de main y añade lo de A14). Respeta el orden de tick() de main y coloca lo de A14 donde lo tenía A14. En Level._respawn() limpia boss_platforms igual que se limpian platforms.
- object_loader.gd: IMPLEMENTED_BADNIKS con el espacio de main ("IMPLEMENTED_BADNIKS := ["), IMPLEMENTED_PLATFORMS y END_GOAL_PARTS juntos; los campos de los dos lados.
- test_a6_nivel.gd: los conteos se recalculan sumando las dos reducciones (A11, A15 y A16 de main más las de A14: goal, cámara de jefe y plataformas del jefe). Verifica cada número contra port/levels/ (el JSON del acto) con un script en .scratch/ y deja el comentario con la cuenta paso a paso. No copies números de este prompt.
- Suite en verde y commit de la fusión ("Merge main en anim (A11, A13, A15, A16)").

DESPUÉS
- Sigue con los hallazgos 1–12 y la entrega tal como dice Prompts/prompts-2026-12-06-A14b.md (léelo completo), con dos cambios: no corras tools/fusion/mfa_reader.py (los eventos se leen con grep en docs/eventos/ y .scratch/ev9.txt / ev10.txt si existen) y, para las condiciones negadas, consulta docs/eventos/negadas-f9-f10.txt (los volcados antiguos no muestran el "!").
- Suite: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1; lee solo el final. No fusiones a main ni hagas push.
```
