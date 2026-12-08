# Bloque A30 (reanudación)

Nota del orquestador: el bloque se cortó por falta de cuota sin ningún commit. En el árbol hay cambios sin commit: port/engine/objects/layer_switcher.gd, docs/DECISIONES.md (sección A30 a medio escribir) y la prueba port/engine/tests/test_a30_rotate_block.gd (sin seguimiento). Revísalos con git diff y git status, decide qué conservar, termina el punto en curso y haz commit de cada punto por separado. Sigue el resto del bloque desde ahí.

```text
REANUDACIÓN: el bloque se cortó por falta de cuota sin ningún commit. En el árbol hay cambios sin commit: port/engine/objects/layer_switcher.gd, docs/DECISIONES.md (sección A30 a medio escribir) y la prueba port/engine/tests/test_a30_rotate_block.gd (sin seguimiento). Revísalos con git diff y git status, decide qué conservar, termina el punto en curso y haz commit de cada punto por separado. Sigue el resto del bloque desde ahí.

Eres el Ejecutor A del proyecto Sonic XG+ Classic. Ya arrancas dentro del worktree C:\ProyectosNE\SXGPC-wt\physics (rama physics). Bloque A30: portar la mecánica de agarrarse al Rotate Block y girar con él, y que Sonic no se atasque en el medio loop que lleva a ella. Lee AGENTS.md (reglas 6 a 8, 9b y 11b). El prompt está también en Prompts/prompts-2026-12-07-A30.md del worktree. Este bloque toca la física del jugador: lo audita Gemini Neon High.

REFERENCIAS
- Eventos del Rotate Block y su ancla «Rotate Hang Position»: F9 #1907-#1910 y #2207-#2208, F10 #1822-#1825. Busca también, con grep -n en .scratch/ev9.txt y .scratch/ev10.txt, los eventos que agarran al jugador, lo hacen girar y lo sueltan: «Rotate Block», «Rotate Hang», los valores del jugador que cambian, el salto para soltarse y la velocidad de salida. Nunca leas esos archivos enteros.
- Lo que ya existe: port/engine/render/level_effects.gd (A28) dibuja la rueda en cada ancla, a 1°/tick, con brazos de radios 32, 48 y 62, activa con el jugador a menos de 240 px en X. Las anclas están en level.inert_objects.
- docs/DECISIONES.md, secciones A28 y A28b (rueda: una por ancla en el port).
- El atasco: .scratch/a30_video/*.png (cuadros de 1'47"90 a 1'50"15 del video de Zuy).
- Medios loops del Acto 1: x ≈ 3512, 5268 y 8998 (decorado Active 72/75 y Backdrop 28). Anclas de la rueda del Acto 1: (8222, 1311), (4420, 1726), (3504, 1817), (2153, 1829), entre otras.

LÍMITES (no negociables)
- Física propia (regla 6): nada de física de Godot. Las constantes van en physics_constants.gd, en una sección «Rotate Block (A30)», citando el evento.
- Los hashes de replay de test_replay_a2.gd, test_a3_modos.gd y test_a12_estados_anim.gd no cambian (esos recorridos no pasan por la rueda). tests/replays/ff1-ejemplo.sxr tampoco debe cambiar; si cambia, detente y explícalo.
- Puedes tocar:
  - port/engine/objects/ (un objeto nuevo para la rueda o el ancla);
  - port/engine/level/level.gd (crear y avanzar el objeto);
  - port/engine/player/player.gd (solo el estado «agarrado», como control_locked o las capturas de A19b, sin cambiar el resto de la física);
  - port/engine/physics_constants.gd;
  - port/engine/render/level_effects.gd (la rueda dibujada pasa a leer la posición y el ángulo del objeto físico, si hace falta);
  - una prueba nueva, port/engine/tests/test_a30_rotate_block.gd;
  - docs/DECISIONES.md y tu entrega.
- Varios jugadores (regla 6c): cada jugador se agarra a su propia rueda (o a la misma, si el original lo permite); nada de singletons.

QUÉ HACER (un commit por punto, con la suite completa en verde antes de cada uno; mensaje "A30: <n>. <resumen>")
1. Reproduce el atasco antes de tocar nada: una prueba con ReplayInput coloca a Sonic antes del medio loop de x ≈ 3512 (y antes de los otros dos) y lo hace correr hacia el loop. Mide cuántos ticks pasa en la pared sin progresar, con el modo, el ángulo y la capa de colisión de cada tick.
   Di si el atasco ocurre también sin la rueda (es decir, si es un fallo de física o de capa en la pared) o si solo existe porque falta la rueda que lo saca de ahí. Si es un fallo propio (sensores, modo de pared, cambio de capa), corrígelo aparte y explícalo.
2. Mecánica de la rueda según los eventos:
   - cuándo agarra al jugador (distancia o colisión con el brazo, estado del jugador);
   - cómo lo mueve (gira con la rueda, en qué radio y a qué velocidad);
   - cómo se suelta (salto, velocidad de salida en la tangente o la que digan los eventos);
   - qué hace la rueda sin jugador.
   Cita cada valor. Lo que el original resuelve con una sola rueda que salta de ancla en ancla (defecto del original, ver A28) se hace con una rueda por ancla.
3. El dibujo de la rueda (A28) y la física deben coincidir: el ángulo dibujado es el del objeto físico.
4. Pruebas (test_a30_rotate_block.gd), headless:
   a) desde el medio loop, Sonic llega a la rueda y se agarra sin atascarse;
   b) gira con la rueda;
   c) al saltar se suelta con la velocidad del evento;
   d) sin jugador la rueda gira sola;
   e) dos jugadores en dos ruedas, independientes;
   f) los hashes de replay anteriores no cambian.
   Mutación a mano: no agarrar al jugador y comprueba que falla a). Revierte (git diff vacío).
5. Revisión visual: si Godot con ventana te pide permiso, no lo fuerces. Deja un replay generado por prueba que pase por el medio loop y la rueda (.scratch/a30.sxr, pantalla 427 × 240) y el comando --write-movie.

ENTREGA
Escribe entregas/entrega-2026-12-07-A30.md con:
- commits;
- archivos creados y modificados (regla 12);
- el diagnóstico del atasco con datos;
- la tabla de la mecánica con sus eventos;
- lo marcado ESTIMADO;
- la mutación;
- el replay y el comando para la revisión visual;
- el resultado de la suite (cuántas pruebas Godot y cuántas Python).
No fusiones a main ni hagas push. Suite: powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1 y lee solo el final de .scratch/suite.txt.
```
