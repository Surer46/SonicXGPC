# Consulta al planeador Gemini — 2026-12-06: cierre de la Fase 3 (Final Fall)

Pega todo lo que está entre las líneas `---` en la app de Gemini. Su respuesta se guarda en este mismo archivo, bajo "Respuesta".

---

Soy el orquestador de Sonic XG+ Classic (port a Godot 4.7.2 de Sonic XG Classic: Community's Cut). Tú diste las bases del proyecto; te pongo al día en corto y necesito un plan para cerrar la Fase 3.

ESTADO (2026-12-06)
- Hechos y fusionados en main (todo con pruebas headless en verde, 261 Godot + 63 Python):
  - Física propia con sensores y tablas de altura y ángulo por tile, con subpíxeles 1/256 a 60 ticks, y modos de suelo (A1-A5, A7, A8).
  - Importador de layouts de Final Fall Actos 1 y 2, con objetos desde JSON (A6).
  - Anillos, resortes, monitores, badniks, Lamp Post, reloj y Time Over (A9-A9h).
  - Agua y ahogo (A10).
  - Estados de animación: equilibrio, agacharse, mirar arriba, muerte (A12-A12c).
- Hechos pero aún sin fusionar:
  - Plataformas MovingBlock, PlatformFall y CrumblingBlock (A11-A11c), auditadas y pendientes de mi revisión final.
  - Escena principal jugable con HUD (A13), con la auditoría cortada.
- A medio hacer: fin de acto sin jefe (A14):
  - cámara de jefe, plataformas del jefe, letrero (Acto 1, H=1) y cápsula (Acto 2, H=2);
  - cuenta de bonos y pose de victoria.
- Falta para cerrar la Fase 3, que exige "Acto 1 completable con una repetición automática y aprobado por Zuy al jugarlo":
  - jefe G214 (el gancho para el bloque es boss_defeated() → I = 1);
  - Fang;
  - triggers (zonas de cámara y de evento);
  - hazards (pinchos y otros peligros de la zona);
  - parallax;
  - objetos de ruta (Knux Rocks sólidas para Sonic, #2160);
  - replay completo del Acto 1.
- Ejecutores:
  - A es Claude Sonnet, para el motor y la física del jugador.
  - B es Gemini Neon Medium, para objetos, assets y pruebas; los bloques de objetos del motor ya pasaron a él.
  - Cada bloque grande lo audita Gemini Neon High.
- Restricción nueva: la cuota de Claude es la más escasa. Hay que mandar a Claude solo lo que toque la física del jugador o sea muy delicado, y todo lo demás a Gemini.

LO QUE TE PIDO (respuesta en markdown, máximo unas 80 líneas)
1. Orden de los bloques que faltan para cerrar la Fase 3, de A15 en adelante, con dependencias entre ellos.
2. Para cada bloque:
   - ejecutor (A o B) y por qué;
   - archivos o carpetas que toca;
   - grupos o eventos de Fusion que cubre, si los conoces;
   - criterio de aceptación medible.
3. Qué bloques pueden ir en paralelo sin tocar los mismos archivos. Hay tres worktrees: physics, anim y nivel.
4. Riesgos que veas para el replay del Acto 1: determinismo, orden de procesos y aleatorios.
5. Preguntas de diseño que Zuy debería decidir antes de empezar alguno de estos bloques.

No escribas código ni prompts completos; solo el plan.

---

## Respuesta

### 1 y 2. Orden de bloques (A15–A20) y especificaciones

*Prerrequisito:* fusionar A11-A11c, cerrar auditoría/merge de A13 y completar A14 antes de abrir A16/A18.

* **A15 — Hazards y objetos de ruta (Pinchos, peligros de zona, Knux Rocks)**
* **Depende de:** A11-A11c (colisiones sólidas).
* **Ejecutor:** **B (Neon Medium)**. Son objetos de nivel que consumen `player_health` y colisión sólida sin tocar el núcleo de `player.gd`.
* **Archivos:** `port/engine/objects/` (`spikes.gd`, `knux_rock.gd`, hazards de zona), `object_loader.gd`, `tests/test_a15_hazards.gd`.
* **Fusion:** Grupo Hazards / Objetos de ruta (`#2160` Knux Rocks sólidas para Sonic).
* **Criterio:** Pinchos aplican daño/rebote respetando invulnerabilidad (y aplastamiento si aplica); Knux Rocks bloquean a Sonic como sólido; 100 % determinista en headless.


* **A16 — Triggers (zonas de cámara y eventos)**
* **Depende de:** A13 y A14 (escena jugable y cámara de jefe).
* **Ejecutor:** **B (Neon Medium)**. Lógica de AABB, límites de cámara y banderas de evento.
* **Archivos:** `port/engine/level/camera.gd`, `port/engine/objects/trigger_zone.gd`, `level.gd`, `tests/test_a16_triggers.gd`.
* **Fusion:** Grupos de Camera Limits / Event Triggers de Final Fall.
* **Criterio:** Activación exacta por AABB, límites de cámara sin saltos de 1 tick y disparo único/repetible según flag; validado por coordenadas de cámara en tests.


* **A17 — Parallax de Final Fall**
* **Depende de:** A13.
* **Ejecutor:** **B (Neon Medium)**. Puramente visual y de escena; cero impacto en física.
* **Archivos:** `port/scenes/final_fall_bg.tscn`, `port/engine/visual/parallax_controller.gd`, assets de fondo.
* **Fusion:** Capas de fondo / Parallax de Final Fall.
* **Criterio:** Scroll X/Y sincronizado al píxel entero con la cámara, sin lógica en `_process` que afecte simulación y 0 recursos sin liberar al cerrar Godot.


* **A18 — Jefe G214**
* **Depende de:** A14 (`boss_defeated() -> I = 1`, plataformas/cámara de jefe) y A16 (trigger de arena).
* **Ejecutor:** **B (Neon Medium)** + auditoría estricta de Neon High. Escalar a **A (Sonnet)** *solo* si el rebote sobre el jefe rompe estados de `player.gd`.
* **Archivos:** `port/engine/objects/boss_g214.gd`, proyectiles del jefe, `tests/test_a18_boss_g214.gd`.
* **Fusion:** Grupo Boss G214 (patrones, daño, explosiones, disparo de `I = 1`).
* **Criterio:** Ciclo completo reproducible con semilla fija: entrada, patrones, 8 golpes con invulnerabilidad, derrota y disparo de `boss_defeated()` → `I = 1`.


* **A19 — Fang**
* **Depende de:** A16 (triggers) y A14/A18 (secuencia de cierre o transición).
* **Ejecutor:** **B (Neon Medium)**. Entidad/secuencia scriptada de nivel.
* **Archivos:** `port/engine/objects/fang.gd`, `tests/test_a19_fang.gd`.
* **Fusion:** Grupo de evento/encuentro de Fang en Final Fall.
* **Criterio:** Secuencia completa (aparición, acción y salida) ejecutada en ticks fijos sin desincronizar cámara ni estado del jugador.


* **A20 — Replay completo del Acto 1 y cierre de Fase 3**
* **Depende de:** A15–A19 fusionados en `main`.
* **Ejecutor:** **B (Neon Medium)** para el harness de replay y verificación; **A (Sonnet)** *solo* si un desfase de física del jugador rompe la reproducción del input de Zuy.
* **Archivos:** `port/engine/replay/`, `tests/test_a20_act1_replay.gd`, archivo de inputs del Acto 1.
* **Criterio:** 2 corridas headless consecutivas con el input grabado de Zuy producen hash idéntico de `(pos, vel, rings, score, time, I=1)` llegando al letrero + aprobación manual de Zuy.



### 3. Paralelismo en los 3 worktrees (`physics`, `anim`, `nivel`)

* **Ola 1 (tras fusionar A11/A13/A14):**
* `physics`: **A15** (Hazards y Knux Rocks).
* `nivel`: **A16** (Triggers y cámara).
* `anim`: **A17** (Parallax — no toca nada de `objects/` ni `level/`).


* **Ola 2 (tras fusionar A15 y A16):**
* `physics`: **A18** (Jefe G214).
* `nivel`: **A19** (Fang, si no comparte archivo con `boss_g214.gd`).


* **Ola 3 (secuencial sobre `main` limpio):** **A20** (Replay Acto 1).

### 4. Riesgos para el replay del Acto 1

* **Orden de ejecución (`_physics_process`):** Si plataformas (A11), triggers (A16), jefe (A18) y jugador dependen del orden implícito del SceneTree en lugar de un tick centralizado en `level.gd`, un reordenamiento de nodos rompe el replay.
* **Floats y trigonometría:** Cualquier movimiento del jefe G214 o proyectiles con `sin/cos` en float (como pasó con Motobug) desincronizará PC vs. Android; usar tablas de enteros o subpíxeles `1/256`.
* **RNG compartido o sin reset:** Si G214, Fang o los badniks usan `randi()` global o no reinician su semilla al recargar en Lamp Post, el replay diverge tras morir.
* **Desacople visual/simulación:** Animaciones o temporizadores del jefe/letrero atados a `delta` o `AnimationPlayer` en modo idle en vez de contadores de ticks.

### 5. Decisiones pendientes para Zuy

1. **Pinchos con invulnerabilidad:** ¿Fidelidad a *Sonic 1* (dañan incluso parpadeando) o a *Sonic 2 / XG* (la invulnerabilidad protege de pinchos)?
2. **Fang en Acto 1:** ¿Su encuentro es obligatorio para cerrar el replay del Acto 1 o pertenece solo al Acto 2 / transición?
3. **Checkpoint en el jefe:** Si el jugador muere contra G214 tras activar el último Lamp Post, ¿el jefe se reinicia al 100 % de vida y el reloj vuelve al tiempo del poste (1P)?
4. **Criterio de aprobación del replay:** ¿El replay oficial de A20 se graba en 1 corrida limpia sin morir, o también exigimos un segundo replay corto validando muerte + respawn en Lamp Post?

## Revisión del orquestador (2026-12-06)

Aceptado el orden A15-A20 y las tres olas, con estas correcciones:
- A16: la cámara es `port/engine/camera/pixel_camera.gd`; no existe `level/camera.gd`.
- A17: no existe `port/scenes/`; la escena del fondo va junto a `port/engine/level/`. Se decide en el prompt.
- A20: ya existe `port/engine/input/replay_input.gd`; se extiende, no se crea `port/engine/replay/` (regla 12).
- Ola 1: A15 y A16 tocan los dos `level.gd` y `object_loader.gd`. Ganchos mínimos y fusión en orden: primero A15, luego A16 rebasado.
- A18: el número de golpes y los patrones salen de los eventos de G214, no de "8 golpes".
- Preguntas 1 y 2: las resuelven los eventos del `.mfa` (fidelidad al original; regla 11b solo si es un defecto). `fangstart` aparece en G189 (#1763, #1769).
- Preguntas 3 y 4: van a Zuy.
