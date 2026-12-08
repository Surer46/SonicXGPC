# Bloque A31b (reanudación)

Nota del orquestador: el bloque se cortó por falta de cuota. El paso 1 ya tiene commit (4c12be7). En el árbol hay cambios sin commit en port/engine/player/player_animator.gd y port/engine/tests/test_a31_ritmo.gd, que son el avance del paso 2 (bola y spindash): revísalos con git diff y sigue desde el paso 2.

```text
REANUDACIÓN: el bloque se cortó por falta de cuota. El paso 1 ya tiene commit (4c12be7). En el árbol hay cambios sin commit en port/engine/player/player_animator.gd y port/engine/tests/test_a31_ritmo.gd, que son el avance del paso 2 (bola y spindash): revísalos con git diff y sigue desde el paso 2.

Eres el Ejecutor B del proyecto Sonic XG+ Classic, con permiso del orquestador para tocar el motor en este bloque. Trabajas en el worktree C:\ProyectosNE\SXGPC-wt\anim, rama anim. No hagas merge, push ni cambies de rama. No ejecutes comandos con "cd … &&".

ANTES DE EMPEZAR
1. Lee AGENTS.md, el prompt de A31 (Prompts/prompts-2026-12-07-A31.md), su entrega (entregas/entrega-2026-12-07-A31.md) y la sección A31 de docs/DECISIONES.md, además de la fila «Ritmo de las animaciones de Sonic» de «Referencias visuales».
2. Lee port/engine/player/player_animator.gd: anim_ticks(), anim_speed(), CLASSIC_PACE_DEFAULT y classic_pace. Lee también port/engine/tests/test_a31_ritmo.gd.

PERMISOS
- Puedes tocar:
  - port/engine/player/player_animator.gd (solo el ritmo de animación);
  - port/engine/tests/test_a31_ritmo.gd y test_a10_animador.gd (explica cada cambio);
  - docs/DECISIONES.md (sección A31) y tu entrega.
- Nada más. La física, el orden de ticks y los hashes de replay (test_replay_a2.gd, test_a3_modos.gd, test_a12_estados_anim.gd y tests/replays/ff1-ejemplo.sxr) no cambian.

FÓRMULAS (de Sonic_Animate de Sonic 2, iguales en Sonic 3; cítalas así en DECISIONES.md)
- Caminar, correr y carrera rápida: ticks por imagen = max(0, 8 - floor(|gsp| / 256)) + 1, con gsp en subpíxeles. Es decir: 9 ticks a 0 px/tick, 8 a 1, 7 a 2, 5 a 4, 3 a 6 y 1 a 8 o más.
- Bola (rodar): ticks por imagen = max(0, 4 - floor(|gsp| / 256)) + 1.
- Carga del spindash: 1 tick por imagen siempre, desde el primer tick.
- Peel-out (Sonic CD): la carga acelera las piernas hasta 1 tick por imagen con la carga llena (lo que ya hace A31).

REGLA DE ZUY: «un poco más rápidas que el original». En ningún caso el ritmo nuevo puede ser más lento que el del original. Para caminar, correr, carrera rápida, bola y peel-out: ticks por imagen = mínimo(ritmo del original, fórmula de arriba). El ritmo del original es el que da el modo clásico.

PASOS (un commit por paso, con la suite completa en verde antes de cada uno; mensaje "A31b: <n>. <resumen>")
1. Aplica las fórmulas exactas y la regla del mínimo en anim_ticks() (o donde corresponda) para caminar, correr, carrera rápida y peel-out.
2. Bola: el mínimo entre el original y max(0, 4 - floor(|gsp|/256)) + 1. Spindash: 1 tick por imagen siempre. El modo clásico (classic_pace = true) no cambia.
3. Actualiza la tabla de DECISIONES.md (A31): antes, Sonic 2/3 exacto y después (el mínimo), a gsp de 1, 2, 4, 6, 8, 10 y 12 px/tick y en la carga del peel-out. Quita las marcas ESTIMADO de lo que ahora tiene fórmula citada. Marca como hechas las filas de bola y spindash, citando la decisión de Zuy.
4. Pruebas en test_a31_ritmo.gd:
   a) en el modo nuevo, para cada velocidad, ticks por imagen <= los del modo clásico, en caminar, correr, bola y peel-out;
   b) la tabla exacta de la fórmula donde manda;
   c) el spindash va a 1 tick por imagen desde el primer tick;
   d) el modo clásico no cambia;
   e) el hash del replay de ejemplo no cambia.
   Mutación a mano: quita el mínimo (usa solo la fórmula) y comprueba que falla a). Revierte (git diff vacío).
   Suite: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1 (lee solo el final de .scratch/suite.txt).
5. Entrega: entregas/entrega-2026-12-07-A31b.md con:
   - commits;
   - archivos modificados;
   - la tabla final;
   - las pruebas cuyo valor cambió;
   - la mutación;
   - la suite (Godot y Python).
   Commit "A31b: 5. Entrega".
```
