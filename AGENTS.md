# Sonic XG+ Classic — Reglas para orquestador y ejecutores

Raíz del proyecto: `SXGPC/`. Nombre público: **Sonic XG+ Classic**.
Plan completo, fases y contexto: `docs/PLAN.md`. Léelo antes de planear cualquier tarea.

## Qué es este proyecto

Mejora y port del fangame **Sonic XG Classic: Community's Cut** (v1.2.0, modificación de Darlex sobre Sonic XG de Sir Euan y Joseph Waters / Nitemare). El original está hecho en **Clickteam Fusion 2.5** y las 13 zonas están completas.

Objetivos:
1. Físicas fieles a Sonic 2 / Sonic 3 (el original se siente "pesado").
2. Animaciones un poco más fluidas (cambio pequeño, no rediseño).
3. Port a **Godot 4** con versión Android pulida al nivel de los ports oficiales de Sonic en móvil.
4. Rellenar con tiles/sprites existentes las áreas que las nuevas físicas permitan alcanzar.
5. **No migrar los defectos del original:** los bugs de su código (eventos rotos, contenido muerto o inalcanzable, colisiones mal puestas, valores incoherentes entre actos) se corrigen en el port, no se copian.

Referencia de calidad: Sonic Triple Trouble 16-Bit (PC) y los ports móviles oficiales de Sonic 1/2 (Retro Engine).

## Distribución (no negociable)

- Proyecto **personal**. El código es público en GitHub (`Surer46/SonicXGPC`). Zuy puede anunciarlo y pedir opiniones donde quiera.
- **Demo (Zuy, 2026-12-24):** se permite publicar una demo compilada con Final Fall 1 y 2 y The Doomsday sin aviso formal previo a los autores. Es gratuita, lleva créditos y el aviso de que es un proyecto de fans no oficial, y se retira si un autor lo pide. Solo se sube cuando Zuy aprueba los archivos finales y el sitio; ningún agente la publica por su cuenta.
- Cualquier otra versión compilada, o una demo con más material, necesita otra decisión de Zuy.
- Siempre gratuito y sin lucro. No se publica en tiendas de apps.

## Roles

- **Orquestador (tú):** planea, divide tareas, asigna worktrees, audita, corre las pruebas y fusiona a `main`. No implementa features grandes por su cuenta.
- **Ejecutor A (Claude Sonnet 5.5, CLI `claude`):** motor de juego (`port/engine/`). Dueño único de `port/project.godot`.
- **Ejecutor B (Gemini 4 Neon Medium, CLI `agy`):** extracción, importadores, assets y pruebas (`decompiled/` durante la extracción, `port/assets/`, `port/levels/`, `tests/`). Sus bloques técnicos llevan prompts cerrados (pasos, rutas y criterios de aceptación medibles); si uno falla dos veces seguidas, el orquestador propone a Zuy pasarlo al Ejecutor A.
- **Reasignación vigente (Zuy, 2026-12-05):** por la cuota de Claude, el bloque A9 (badniks y Lamp Post) pasa al Ejecutor B, en el worktree `physics` y con permiso sobre `port/engine/` (no sobre `port/project.godot`). Si rinde, los bloques de objetos del motor siguen con él.
- Cada ejecutor trabaja en su propio `git worktree` y rama. Ningún ejecutor edita carpetas asignadas al otro sin que el orquestador lo reasigne.

## Reglas duras

1. `original/` es **solo lectura**. Nunca se modifica, mueve ni borra nada ahí.
2. `decompiled/` queda **solo lectura** una vez terminada la extracción.
3. `original/` y `decompiled/` no van en git. Assets pesados (sprites, tiles, audio) van con **Git LFS**.
4. `.godot/` siempre en `.gitignore`.
5. **Nada se fusiona a `main` si alguna prueba falla.** El orquestador corre la suite completa antes de cada merge.
6. Física **propia con sensores**, siguiendo la Sonic Physics Guide. **Prohibido** usar `CharacterBody2D` o la física integrada de Godot para el jugador.
6b. El terreno usa **tablas de altura, ancho y ángulo por tile** (ver `docs/PLAN.md`, sección 3.1), generadas desde las máscaras de píxeles de Fusion. Nada de polígonos genéricos para el terreno.
6c. El jugador es una **escena instanciable** (`.tscn`), sin singleton ni autoload: tiene que poder haber más de un jugador en el nivel a la vez.
6d. El jugador **no lee el teclado ni la pantalla táctil directamente**. Su entrada viene de una **fuente intercambiable** (jugador humano, IA o replay) que se le asigna al instanciarlo y se puede cambiar en tiempo de ejecución, sin tocar la física.
6e. La cámara sigue a un **`target` asignable** (cualquier nodo), no a "el jugador" fijo.
7. Todas las constantes de física viven en **un solo archivo** (`port/engine/physics_constants.gd`). Ningún valor numérico de física hardcodeado en otro lugar.
8. Física a **60 ticks fijos**, cálculos en subpíxeles (1/256 de píxel) para reproducir el redondeo original.
8b. **Godot 4.7.2 estable (edición estándar) es la versión fija del proyecto**, instalada en `C:\Godot\4.7.2` y fijada en winget (`winget pin`). Cambiar de versión es una decisión de Zuy (`docs/DECISIONES.md`) y solo se hace con la suite completa en verde antes y después del cambio, porque una versión nueva puede alterar el redondeo o el orden de procesos y romper los replays.
9. Las pruebas corren **headless** (`godot --headless`). No abrir ventanas durante corridas automáticas.
9b. **Comandos de los ejecutores:** ya arrancan dentro de su worktree. Nada de `cd … &&` ni `cd` encadenado: usa rutas relativas, `git -C <ruta>` o rutas absolutas; los comandos con `cd` encadenado se deniegan y gastan cuota. La suite se corre con `powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 > .scratch/suite.txt 2>&1`.
10. Los pasos que requieren GUI de Windows (editor de Fusion, descompiladores con interfaz) se hacen en **un solo worktree a la vez** y se documentan en `docs/`.
11. Si una tarea requiere decisión de diseño (ej. altura de salto final), se detiene y se deja registrada en `docs/DECISIONES.md` para Zuy.
11b. **Defectos del original:** la extracción (`tools/`, JSON en `port/assets/`) refleja el `.mfa` tal cual y marca el defecto en `notes` y en la entrega; la corrección se hace en el port. Cada defecto encontrado se anota en `docs/DECISIONES.md` con acto, evento u objeto y la corrección propuesta. Si la corrección es obvia (código muerto, objeto fuera del mapa, error claro), el orquestador la decide y la registra; si cambia cómo se juega o se ve, la decide Zuy.
12. **Explorar antes de crear.** Antes de crear un archivo, buscar si ya existe uno con el mismo propósito y extenderlo en lugar de duplicarlo. Cada entrega de un ejecutor incluye la lista de archivos **creados** y **modificados**; el orquestador revisa duplicados antes del merge.
13. **Este `AGENTS.md` es la única fuente de reglas.** `CLAUDE.md` solo lo importa. Prohibido crear `GEMINI.md` u otros archivos de instrucciones; cualquier cambio de reglas se hace aquí.

14. **Arquitectura limpia en el motor** (`port/engine/`). Cada archivo tiene una sola responsabilidad. Las dependencias van en un solo sentido: el dibujo (`render/`) lee la simulación y nunca la modifica; la simulación no conoce el dibujo, se comunica con señales. Lo que comparten varios módulos vive en su propio archivo, no dentro de uno de ellos. Los defectos se arreglan en su causa, no con parches por coordenada. Código muerto o duplicado se quita en el mismo cambio. Las mejoras de estructura van en tareas aparte, sin cambiar el comportamiento (mismos replays). La interfaz se divide en `classic/` (teclado y mando), `touch/` (móvil) y común; una vista nunca depende de la otra, y los controles táctiles de juego van aparte de los menús.

15. **Rendimiento** (Zuy, 2026-12-27). Todo problema de rendimiento se anota en `docs/RENDIMIENTO.md` con su medida y se corrige antes que el contenido nuevo: uno solo puede volver injugable un acto. Un objeto lejano o descargado no gasta dibujo ni cálculo. Antes de dar por terminada una zona se mide cada acto en la PC y en el teléfono.

16. **Cosmic Engine** (Zuy, 2026-12-30). Los cálculos de físicas pasan a C++ en `cosmic/`, sin cambiar ningún resultado. Reglas, herramientas y estado: `cosmic/README.md`, que se lee antes de tocar físicas. Si una tarea cambia un cálculo que ya está en C++, cambia los dos lados. El juego tiene que funcionar igual sin la librería.

## Cómo medir avance

Por **pruebas pasando**, no por número de commits. Cada fase en `docs/PLAN.md` tiene criterios de aceptación; una fase no se cierra hasta cumplirlos todos.

## Hardware de esta PC

Ryzen AI 7 350 (8n/16h), 16 GB RAM compartida con la Radeon 860M, pantalla táctil 1920x1200 a 60 Hz, escalado de Windows al 125%.
- La RAM es el recurso más justo: no dejar el editor de Godot ni Fusion abiertos durante corridas largas.
- Revisiones visuales de pixel-perfect: a 100% de escalado o con el proyecto ignorando el DPI de Windows.
- La pantalla táctil sirve para iterar los controles móviles antes de probar en teléfono.
