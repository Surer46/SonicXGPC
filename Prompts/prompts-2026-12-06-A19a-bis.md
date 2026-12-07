# Bloque A19a-bis: hallazgos de AUD-A19a y decisiones de Zuy sobre Fang

- **Ejecutor:** A (Claude Sonnet 5.5, `flujo.cmd ejecutor --cli claude`), conversación nueva
- **Worktree:** `C:\ProyectosNE\SXGPC-wt\anim` (rama `anim`, A19a en d33b817)
- **Fecha:** 2026-12-06

Nota del orquestador: AUD-A19a encontró 4 hallazgos, ninguno bloqueante. Su informe está en `entregas/auditoria-A19a.md`, sin seguimiento.
Zuy respondió las preguntas de A19a el 2026-12-06:
1. Reaparición como propuso el ejecutor: sí.
2. Paredes en la arena: no.
3. Saltar por encima de `fangstart` sin pelea: no, hay que corregirlo.
4. Una sola bala a velocidad estimada: se deja; la velocidad se ajusta en video y más adelante se leerá del `.mfa`.
5. Solo el jugador que toca `fangstart` pierde el control: sí.
6. Rodando, daño y golpe a la vez: sí.

```text
Eres el Ejecutor A del proyecto Sonic XG+ Classic. Ya arrancas dentro del worktree C:\ProyectosNE\SXGPC-wt\anim (rama anim). Bloque A19a-bis: corregir los 4 hallazgos de la auditoría AUD-A19a y aplicar las decisiones de Zuy sobre Fang. Lee AGENTS.md antes de empezar (en especial la regla 9b: nada de "cd … &&" ni cd encadenado; usa rutas relativas o git -C, o se deniega y gasta cuota).

LÍMITES (no negociables)
- Solo puedes tocar: port/engine/objects/fang_boss.gd, port/engine/physics_constants.gd (sección "Fang (A19a)"), port/engine/level/level_triggers.gd (solo si el punto 5 lo exige), port/engine/tests/test_a19a_fang.gd, docs/DECISIONES.md (sección A19a) y tu entrega.
- Nada más del motor, ni port/engine/player/, project.godot, port/levels/, port/assets/ o tools/. Todas las demás pruebas siguen pasando sin cambiar sus valores esperados; los hashes de replay no cambian.
- original/ y decompiled/ son solo lectura. Eventos del frame 9 en .scratch/ev9.txt (grep -n "^Event #<n> "). No ejecutes tools/fusion/mfa_reader.py por línea de comandos.
- entregas/auditoria-A19a.md puedes leerlo, no lo commitees. Ignora los demás entregas/auditoria-*.md sin seguimiento.

QUÉ HACER (un commit por punto, suite completa en verde antes de cada uno; mensaje "A19a-bis: <n>. <resumen>")
1. Hallazgo 1: añade [77, -11, 23] al final de FANG_DEBRIS (#167 crea 6 restos) y la prueba espera 6. Comprueba que el resto añadido sigue la misma lógica que los otros 77.
2. Hallazgo 2: constantes FANG_TRIGGER_LIMIT_LEFT, FANG_TRIGGER_LIMIT_RIGHT y FANG_DEBRIS_BIG_OBJECT (76) en physics_constants.gd, usadas en fang_boss.gd en lugar de los literales.
3. Hallazgo 3: prueba de #131 con un jugador invencible que NO ataca: golpea a Fang, rebota con -0x600 y no recibe daño. Haz la mutación que describe la auditoría (mover "if p.invincible" detrás de "if not is_attacking(p)"), comprueba que la prueba nueva falla y revierte.
4. Hallazgo 4: respeta el orden del original: #92 (con fangstart B == 0 apaga la bandera 3 y devuelve el control) se evalúa antes que #93 (B -= 1). Prueba que fije el tick exacto en que se devuelve el control cuando camera_rise pasa de 1 a 0 con la cámara ya en rango (falla con el orden viejo).
5. Decisión 3 de Zuy: pasar por encima de fangstart saltando también empieza la pelea. Regla: la entrada (#75) se dispara cuando un jugador vivo cruza la franja horizontal de fangstart a cualquier altura por encima del borde inferior de su caja (o solapándola, como ahora); por debajo de ese borde, no. Usa la caja que ya da level_triggers (rect_of). Prueba: un salto que pasa por encima sin tocar la caja arranca la pelea; un jugador que pasa por debajo del borde inferior no. Anótalo como corrección del port en DECISIONES.md (regla 11b), citando #75.
6. DECISIONES.md, sección A19a: marca como decididas por Zuy (- [x] Zuy, 2026-12-06) las filas de reaparición (sí, como se propuso), salir de la arena (sin paredes), una sola bala (se deja), velocidad de la bala (estimada; se ajusta en video y se leerá del .mfa en un bloque futuro de herramientas), entrada con varios jugadores (sí) y #130 con #134 (sí). Añade la fila del punto 5. No cambies el resto.

ENTREGA
Escribe entregas/entrega-2026-12-06-A19a-bis.md con: commits, archivos modificados (regla 12), cómo resolviste cada punto, la mutación del punto 3 con la prueba que falló, y el resultado de la suite (cuántas Godot y Python). No fusiones a main ni hagas push. Corre la suite con: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1 y lee solo el final de .scratch/suite.txt.
```
