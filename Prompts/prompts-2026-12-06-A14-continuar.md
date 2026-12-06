# Bloque A14: continuación tras corte de cuota

- **Ejecutor:** A (Claude Sonnet 5.5), misma conversación de A14 (`--conv`)
- **Worktree:** `C:\ProyectosNE\SXGPC-wt\anim`
- **Fecha:** 2026-12-06

```text
Se cortó tu turno de A14 por cuota. Sigue el mismo bloque A14 desde donde quedó: tienes sin commit cambios en port/engine/camera/pixel_camera.gd y port/engine/physics_constants.gd, y nuevos act_end.gd y test_a14_fin_de_acto.gd. Revísalos con git status y git diff, termina el punto en curso, corre la suite y haz su commit; luego sigue con los puntos pendientes y la entrega como dice el prompt original.

Regla nueva (AGENTS.md 9b): ya arrancas dentro del worktree. Nada de "cd … &&" ni cd encadenado: usa rutas relativas o git -C. Esos comandos se deniegan y gastan cuota. Ignora entregas/auditoria-A10.md, A12.md y A12b.md sin seguimiento: no son tuyos, no los añadas a tus commits.
```
