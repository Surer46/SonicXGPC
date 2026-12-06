# Bloque NEG: cruce de condiciones negadas con A9–A16

- **Ejecutor:** B (Gemini 4 Hydrogen High, `flujo.cmd ejecutor --cli gemini --model gemini-4-hydrogen-high`)
- **Worktree:** `C:\ProyectosNE\SXGPC-wt\nivel` (rama `nivel`, en 272a7b1)
- **Fecha:** 2026-12-06

Nota del orquestador: hasta 4ec06cb, `mfa_reader` no imprimía la negación de las condiciones (el bit `EVFLAG2_NOT` vive en `other_flags & 0x01`). Todos los volcados de `docs/eventos/` que usaron A9–A16 muestran como positivas condiciones que en el `.mfa` están negadas. Este bloque cruza las 152 negadas de F9/F10 (`docs/eventos/negadas-f9-f10.txt`) con lo portado y deja una prueba que fije la negación en `mfa_reader`. No corrige el motor: solo informa. Las correcciones irán en bloques aparte.

```text
Eres el Ejecutor B del proyecto Sonic XG+ Classic. Ya arrancas dentro del worktree C:\ProyectosNE\SXGPC-wt\nivel (rama nivel). Bloque NEG: cruzar las condiciones negadas de Final Fall con lo que portaron los bloques A9–A16 y fijar la negación con una prueba. Lee AGENTS.md (en especial la regla 9b: nada de "cd … &&"; usa rutas relativas o git -C).

CONTEXTO
- Hasta el commit 4ec06cb, tools/fusion/mfa_reader.py no imprimía el "!" de las condiciones negadas. Por eso los volcados docs/eventos/final-fall-*.txt (a9, a15, a16, fin-de-acto, lmnq, objetos) muestran como positivas condiciones que en el original son negadas ("no solapa", "no pulsa", etc.).
- docs/eventos/negadas-f9-f10.txt lista las 152 condiciones negadas reales: 72 de F9 (Final Fall Act 1) y 80 de F10 (Final Fall Act 2). Cada línea dice frame, número de evento, grupo y la condición con "!".

LÍMITES (no negociables)
- Solo puedes crear o tocar: entregas/cruce-negadas-2026-12-06.md (informe nuevo), tests/fusion/test_mfa_reader.py (solo añadir una clase o métodos de prueba nuevos al final), docs/DECISIONES.md (solo una sección nueva al final) y tu entrega entregas/entrega-2026-12-06-NEG.md.
- No modifiques nada en port/, tools/ ni docs/eventos/. No corras tools/fusion/mfa_reader.py por línea de comandos (está denegado); importarlo desde la prueba sí está permitido.
- original/ y decompiled/ son de solo lectura. entregas/auditoria-*.md se leen, no se commitean. Nunca marques casillas "Zuy" ni "Orquestador".

QUÉ HACER
1. Para cada una de las 152 líneas de docs/eventos/negadas-f9-f10.txt, busca si ese evento ("#NNN", mismo frame) se portó: busca el número en port/engine/ (comentarios "#NNN", "F9", "F10", "Acto 1", "Acto 2"), en docs/eventos/*.txt, en docs/DECISIONES.md y en entregas/entrega-*.md. Ojo: el mismo número puede existir en F9 y en F10 con significado distinto; distingue por frame.
2. Clasifica cada condición en una de estas cuatro:
   - NO PORTADO: el evento no aparece en el port.
   - OK: el port aplica la condición negada (p. ej. "si NO solapa", "si NO pulsa").
   - ERROR: el port la aplica como positiva, o el comportamiento portado contradice la negación. Cita archivo:línea y explica en una frase qué haría el original y qué hace el port.
   - DUDA: no puedes decidirlo leyendo el código; explica por qué.
3. Escribe entregas/cruce-negadas-2026-12-06.md con:
   a) un resumen con el recuento por clase y por frame;
   b) una tabla con todas las ERROR y DUDA: frame, evento, grupo, condición, archivo:línea del port, original frente a port, bloque que lo portó (A9…A16) y corrección propuesta en una línea;
   c) una tabla compacta con las OK (frame, evento, archivo:línea);
   d) la lista de las NO PORTADO agrupadas por grupo (G3, G29, …), solo con números de evento;
   e) la lista de los volcados de docs/eventos/ en que aparece cada evento con la condición negada mostrada como positiva (archivo y evento), para que el orquestador los regenere.
4. tests/fusion/test_mfa_reader.py: añade una prueba de integración (sigue el patrón de las existentes que leen el .mfa de decompiled/ y se saltan si no existe) que compruebe con MFAReader.read_frame_events:
   a) F9 (frame_index 9) tiene exactamente 72 condiciones con other_flags & 0x01 y F10 (frame_index 10) exactamente 80;
   b) F9 evento #595 tiene una condición sobre Player_SensorLeftBig negada y F9 evento #596 una sobre Player_SensorRightBig negada;
   c) al menos una condición conocida no negada sale con other_flags & 0x01 == 0 (elige una de docs/eventos/final-fall-a16.txt que no esté en la lista de negadas y di cuál en la entrega).
   Comprueba que la prueba falla si cambias temporalmente 0x01 por 0x02 en la prueba, revierte y anótalo en la entrega.
5. docs/DECISIONES.md: añade al final una sección "## Condiciones negadas mal leídas en A9–A16 (bloque NEG, 2026-12-06)" con una fila por cada ERROR (dónde, defecto, corrección propuesta, "- [ ] Orquestador"). Si no hay ERROR, una sola fila que lo diga.

AL TERMINAR
- Suite: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1. Debe decir RESULTADO: OK.
- Escribe entregas/entrega-2026-12-06-NEG.md: archivos creados y modificados, resultado de la suite (número de pruebas), la mutación del paso 4, recuento de clases y dudas.
- Un solo commit "NEG: cruce de condiciones negadas F9/F10 con A9–A16". No hagas merge ni push.
```
