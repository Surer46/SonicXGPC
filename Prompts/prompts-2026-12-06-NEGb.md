# Bloque NEGb: corregir Frog y Motobug según sus condiciones negadas

- **Ejecutor:** B (Gemini 4 Hydrogen High, `flujo.cmd ejecutor --cli gemini --model gemini-4-hydrogen-high`)
- **Worktree:** `C:\ProyectosNE\SXGPC-wt\nivel` (rama `nivel`, en cab791a o posterior)
- **Fecha:** 2026-12-06

Nota del orquestador: el bloque NEG (`entregas/cruce-negadas-2026-12-06.md`) encontró 6 errores, todos de A9. Frog leyó como positiva `!Mantis Badnik animation(5)` (#1625/#1626 en F9; #1540/#1541 en F10) y Motobug leyó como positiva `!HazardEnemy_Test 2 animation(1)` (#2174 en F9; #2101 en F10). Verifiqué los dos contra `docs/eventos/final-fall-a9.txt` y `negadas-f9-f10.txt`: son correctos. Las correcciones son obvias (regla 11b) y las decide el orquestador.

```text
Eres el Ejecutor B del proyecto Sonic XG+ Classic. Ya arrancas dentro del worktree C:\ProyectosNE\SXGPC-wt\nivel (rama nivel). Bloque NEGb: corregir Frog y Motobug, que A9 portó con condiciones negadas leídas como positivas. Lee AGENTS.md (en especial la regla 9b: nada de "cd … &&"; usa rutas relativas o git -C) y la sección "## Condiciones negadas mal leídas en A9–A16 (bloque NEG, 2026-12-06)" de docs/DECISIONES.md.

CONTEXTO
- Hasta 4ec06cb, tools/fusion/mfa_reader.py no imprimía el "!" de las condiciones negadas. Los volcados docs/eventos/final-fall-a9.txt muestran sin "!" condiciones que en el original son negadas. La lista real de negadas está en docs/eventos/negadas-f9-f10.txt. Usa siempre las dos fuentes juntas: el evento completo sale del volcado, y si su número aparece en negadas-f9-f10.txt, esa condición va negada.
- En Fusion, sobre un Active: code=-25 [n] es "flag n encendido" y code=-24 [n] es "flag n apagado"; code=-3 [animation(k)] es "la animación actual es k"; code=17 es la acción "cambiar animación".

LÍMITES (no negociables)
- Solo puedes tocar: port/engine/objects/frog.gd, port/engine/objects/motobug.gd, port/engine/tests/test_a9_badniks.gd, port/engine/physics_constants.gd (solo si necesitas una constante nueva, nunca cambiar una existente), docs/DECISIONES.md (solo marcar con texto, ver paso 4) y tu entrega entregas/entrega-2026-12-06-NEGb.md.
- No toques port/project.godot, tools/, docs/eventos/, ni otros objetos. No corras tools/fusion/mfa_reader.py por línea de comandos (está denegado).
- original/ y decompiled/ son de solo lectura. entregas/auditoria-*.md se leen, no se commitean. Nunca marques casillas "Zuy" ni "Orquestador".
- Ningún número de física hardcodeado fuera de physics_constants.gd (regla 7).

QUÉ HACER
1. Frog (F9 G182 #1625/#1626; F10 G177 #1540/#1541, mismo comportamiento):
   a) Lee en docs/eventos/final-fall-a9.txt los eventos #1624-#1659 y anota en la entrega qué eventos ponen animation(5) (acción code=17) y en qué estados del Frog está activa (reposo antes de saltar, salto, suelo, ataque).
   b) El original gira el Frog hacia el jugador (#1625: X > jugador -> mira a la izquierda; #1626: X < jugador -> mira a la derecha) cuando el flag 3 está apagado (no ataca) y la animación NO es 5. Corrige frog.gd para que el giro ocurra exactamente en esos estados, y no en los estados con animation(5). Si X == jugador, no gira. Usa el jugador más cercano (nearest_player), como ya hace el archivo.
   c) Actualiza el comentario de cabecera de frog.gd ("Durante el salto (anim 5) mira hacia el jugador…") para que diga lo que hace el original.
   d) La prueba test_frog_fidelidad_facing_y_lengua_al_morir (test_a9_badniks.gd, hacia la línea 726) fija hoy el comportamiento equivocado. Corrígela para que fije el del original y cita "#1625/#1626 negadas" en su comentario. Añade al menos un caso en cada estado relevante: uno donde gira y uno donde no gira (animación 5 o atacando).
2. Motobug (F9 G223 #2170-#2174; F10 G219 #2097-#2101, mismo comportamiento):
   a) #2174 exige !animation(1), o sea Motobug EN MOVIMIENTO (animation(1) = parado), con el jugador atacando (Z == 1) y R == 0: lo destruye, da 100 puntos y aplica G = Min(-5, -G).
   b) #2172 y #2173 exigen animation(1) (parado) y no están negadas: #2172 (Z == 1, L == 1) invierte B; #2173 (G >= 0) hace de bumper G = -4. Ninguno de los dos destruye al Motobug.
   c) Corrige Motobug.touch() en motobug.gd según a) y b). Invencible (#2171) lo sigue matando en cualquier estado. Revisa también #2170 (R = 1 al tocarlo en suelo sin atacar) para no romperlo.
   d) Corrige test_motobug_destruido_al_saltar y test_motobug_contacto_original (y cualquier otra prueba de test_a9_badniks.gd que fije que el Motobug parado muere al atacarlo, o que en movimiento no muere) para que fijen el comportamiento del original, citando "#2174 negada". Debe quedar cubierto: en movimiento + rodando cae -> muere con 100 y rebote; parado + rodando en suelo -> invierte xsp/gsp y NO muere; parado + cayendo sin rodar -> bumper; invencible -> muere.
3. Mutaciones: para cada corrección, revierte temporalmente la condición clave (p. ej. quita el "not" del estado) y comprueba que al menos una prueba falla; anota en la entrega qué cambiaste, qué prueba falló y que lo revertiste.
4. docs/DECISIONES.md: en la sección "## Condiciones negadas mal leídas en A9–A16 (bloque NEG, 2026-12-06)", añade al final de cada una de las 6 filas, en la columna "Defecto", el texto " Corregido en NEGb." No cambies las casillas.
5. Suite completa: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1. Debe terminar en RESULTADO: OK. Si algún hash de replay cambia, NO lo regeneres: detente, anótalo en la entrega como duda y explica qué replay y por qué.
6. Un solo commit con el mensaje "NEGb: Frog y Motobug con sus condiciones negadas (#1625/#1626, #2174)".

ENTREGA (entregas/entrega-2026-12-06-NEGb.md)
- Archivos creados y modificados (regla 12).
- Tabla de estados del Frog con su animación (paso 1a) y en cuáles gira.
- Qué cambió en Frog y en Motobug, con archivo:línea.
- Pruebas añadidas o corregidas, y las mutaciones del paso 3.
- Resultado de la suite (número de pruebas Godot y Python).
- Dudas, si las hay.
```
