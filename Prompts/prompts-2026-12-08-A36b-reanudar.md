# Bloque A36b (reanudar): cerrar las correcciones de efectos

- **Ejecutor:** Gemini 4 Neon Medium (`--cli gemini`)
- **Worktree:** `C:\ProyectosNE\SXGPC-wt\anim`
- **Fecha:** 2026-12-08

Nota del orquestador: DeepSeek hizo casi todo A36b, pero se cortó por el límite de uso gratuito sin hacer commits. Antes del corte la suite estaba en verde (619 pruebas). Dejó una mutación aplicada (la mezcla en `MIX`), que el orquestador ya devolvió a `ADD`.

```text
Eres un ejecutor del proyecto Sonic XG+ Classic. Trabajas en el worktree C:\ProyectosNE\SXGPC-wt\anim, rama anim. No hagas merge, push ni cambies de rama. Sigues un bloque que otro ejecutor dejó a medias: lee C:\ProyectosNE\SXGPC\Prompts\prompts-2026-12-08-A36b.md (el bloque completo, con su lista de correcciones y sus reglas de comandos) y AGENTS.md.

ESTADO QUE ENCUENTRAS
- git diff: cambios sin commit en port/engine/render/player_effects.gd, port/engine/tests/test_a36_efectos_sonic.gd y port/engine/render/demo_a36_efectos.gd. Son las correcciones 1 a 6 del bloque, hechas por el ejecutor anterior.
- Con esos cambios la suite dio 619 pruebas, 0 fallos.
- La mutación que el ejecutor dejó a medias ya está revertida (blend ADD puesto de nuevo).

QUÉ HACES
1. Revisa el diff contra la lista de correcciones 1 a 6 del bloque. Completa lo que falte, en especial:
   - #50 y #51 (F10 #52 y #53): el boom se corta y gira con el ángulo;
   - el pulso de frenado 16 * t;
   - la anotación en docs/DECISIONES.md (sección A36: #50 y #51 se portan; el ahogo queda como pregunta para Zuy).
   Zuy ya decidió que todo escudo se oculta con la invencibilidad.
2. Corre la suite (RESULTADO: OK; hashes de replay sin cambios).
3. Mutaciones a mano:
   - quita el blend ADD y comprueba que su prueba falla, luego restaura;
   - lo mismo con la ocultación por invencibilidad.
   Comprueba con git diff que quedaron restauradas.
4. Commits, separando por archivos lo mejor que puedas: "A36b: 1. Boom aditivo y escudos", "A36b: 2. Jugadores quitados y capturados", "A36b: 3. Pruebas por fases", "A36b: 4. Boom en pendientes y detalles". Si no se pueden separar limpiamente, un solo commit "A36b: 1-4. Correcciones de la auditoría".
5. Escribe entregas/entrega-2026-12-08-A36b.md (contenido de AL TERMINAR del bloque completo) y haz el commit "A36b: 5. Entrega".
```
