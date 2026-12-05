# Sonic XG+ Classic — Plan del proyecto

Documento para `SXGPC/docs/PLAN.md`. Lo mantiene el orquestador.

---

## 1. Contexto

- **Juego base:** Sonic XG Classic: Community's Cut v1.2.0 (Game Jolt). Modificación de Darlex sobre Sonic XG (Sir Euan, Joseph Waters / Nitemare).
- **Motor original:** Clickteam Fusion 2.5 (por confirmar si es 2.5 o 2.5+; eso decide el descompilador).
- **Estado del contenido:** las 13 zonas están completas. No hay que diseñar niveles ni crear arte nuevo. Solo reutilizar sprites y tiles existentes para cerrar o completar áreas que las físicas nuevas vuelvan alcanzables.
- **Problema principal:** la jugabilidad se siente pesada; los personajes "pesan como un yunque".
- **Motor destino:** Godot 4 (código abierto, archivos de texto, headless, exportación a Android gratuita).

## 2. Estructura de carpetas

```
SXGPC/
├── AGENTS.md            # Reglas (fuente única, la carga Gemini)
├── CLAUDE.md            # Solo importa AGENTS.md (para Claude Code)
├── original/            # Juego tal cual se descargó. SOLO LECTURA. Fuera de git.
├── decompiled/          # Salida del descompilador (.mfa y assets). Fuera de git.
├── fusion_mod/          # Copia del .mfa para ajustar constantes en Fusion (camino A, opcional)
├── port/                # Proyecto Godot
│   ├── engine/          # Físicas, colisiones, cámara, jugador (Ejecutor A)
│   ├── levels/          # Zonas convertidas (Ejecutor B)
│   └── assets/          # Sprites, tiles, audio (Ejecutor B, Git LFS)
├── tests/
│   ├── replays/         # Secuencias de inputs grabadas
│   └── reference/       # Valores esperados
├── docs/                # PLAN.md, DECISIONES.md, ZONAS.md, inventarios
└── videos/              # Grabaciones antes/después
```

## 3. Constantes de referencia (Sonic 2 / Sonic 3)

Valores en píxeles por frame a 60 fps. Verificar cada uno contra la Sonic Physics Guide antes de cerrar la Fase 2.

| Constante | Valor |
|---|---|
| Aceleración en suelo | 0.046875 |
| Desaceleración (frenar) | 0.5 |
| Fricción | 0.046875 |
| Velocidad máxima (correr) | 6 |
| Aceleración en el aire | 0.09375 |
| Gravedad | 0.21875 |
| Fuerza de salto Sonic / Tails | 6.5 |
| Fuerza de salto Knuckles | 6 |
| Tope al soltar el salto | 4 |
| Factor de pendiente (caminando) | 0.125 |
| Factor de pendiente rodando cuesta arriba | 0.078125 |
| Factor de pendiente rodando cuesta abajo | 0.3125 |
| Fricción rodando | 0.0234375 |
| Desaceleración rodando | 0.125 |
| Velocidad vertical máxima | 16 |

**Bajo el agua (todos los actos con agua, valores de Sonic 2/3; decisión de Zuy en `docs/DECISIONES.md`):** aceleración 0.0234375, desaceleración 0.25, fricción 0.0234375, velocidad máxima 3, gravedad 0.0625, salto 3.5, tope al soltar el salto 2, entrada xsp/2 e ysp/4, salida ysp×2 con tope de -16. Implementado en el bloque A4.

**Resistencia del aire:** si `-4 < ysp < 0`, aplicar `xsp -= (xsp div 0.125) / 256`, donde `div` es **división entera truncada hacia cero** (no `floor`). Equivale a no aplicar resistencia cuando `|xsp| < 0.125`. Con aritmética de subpíxeles enteros (regla 8 de `AGENTS.md`) sale de forma natural; en punto flotante sin truncar se aplicaría una micro-fricción constante.

**Animaciones (fluidez):**
- Caminar: duración por frame = `floor(max(0, 8 - |gsp|))` frames.
- Correr: animación de carrera cuando `|gsp| >= 6`.
- Rodar: duración por frame = `floor(max(0, 4 - |gsp|))` frames.

> **Decisión pendiente para Zuy:** altura de salto final. 6.5 es el valor clásico, pero puede abrir más áreas no diseñadas. Se decide con el mapa de alcance (Fase 4).

## 3.1 Sistema de colisiones (decidido antes del día 1)

- **Método:** tablas de **altura** (y de ancho, para paredes) y **ángulo** por tile de 16x16, al estilo Mega Drive y la Sonic Physics Guide. Los sensores del jugador leen esas tablas.
- **No usar** polígonos genéricos de `TileMapLayer` ni raycasts sobre polígonos para el terreno: los loops y pendientes se traban.
- **Origen de los datos:** Fusion usa máscaras de colisión de píxeles. El importador del Ejecutor B convierte cada máscara de tile en su tabla de alturas, anchos y ángulo, y las guarda junto al tileset (ej. `port/assets/<zona>/collision.json` o recurso de Godot).
- **Normalización a 16x16:** en Fusion los backdrops de colisión pueden medir 32x32, 64x64, ser rampas completas en un solo objeto o estar en cualquier posición de píxel (no alineados a 16). El importador **no** corta pieza por pieza: primero rasteriza toda la colisión del acto en una imagen por capa (A/B), combinando piezas superpuestas, y **después** la divide en celdas de 16x16 alineadas a la cuadrícula. Cada celda recibe su tabla de altura, ancho y ángulo. El motor del Ejecutor A solo ve celdas uniformes de 16x16.
- **Celdas no representables:** si una celda tiene huecos internos o formas que una tabla de altura no describe (sólido que no parte de un borde), el importador no inventa valores: la marca en `docs/colision_revisar.md` con zona, acto y coordenadas.
- **Capas:** soportar al menos dos capas de colisión (A/B) para loops, con los objetos que cambian de capa.
- **Aceptación propia:** una prueba que recorra todos los tiles de Final Fall y compare la altura generada contra la máscara original píxel a píxel.

## 4. Fases y criterios de aceptación

### Fase 0 — Estructura
- Repo git inicializado en `SXGPC/` con `.gitignore` (`.godot/`, `original/`, `decompiled/`) y Git LFS para `port/assets/`.
- `AGENTS.md`, `CLAUDE.md`, `docs/PLAN.md`, `docs/DECISIONES.md` y `docs/ZONAS.md` creados.
- Juego copiado a `original/` y marcado como solo lectura.
- **Aceptación:** el repo clona limpio y los worktrees se crean sin errores.

### Fase 1 — Descompilación e inventario
- Identificar si el juego es Fusion 2.5 o 2.5+.
- Descompilar con **NebulaFD** (mantenido). Anaconda solo funciona con 2.5, no con 2.5+. CTFAK 2.0 está archivado; usarlo solo como respaldo.
- `docs/INVENTARIO.md`: versión de Fusion, extensiones usadas, frames/zonas, framerate del juego, y las constantes de física originales encontradas en los eventos.
- Extraer sprites, tiles, audio y layouts de las 13 zonas.
- **Aceptación:** inventario completo y assets de Final Fall Zone extraídos y verificados visualmente.
- **Riesgo:** si el descompilador falla o faltan extensiones, se detiene y se documenta. Requiere intervención manual en Windows.

### Fase 2 — Motor de físicas (Godot)
- Proyecto Godot con tick fijo a 60, cámara pixel-perfect, escalado entero.
- Física propia con sensores (suelo, paredes, techo), subpíxeles y constantes desde `physics_constants.gd`.
- Orden de implementación: suelo plano → pendientes → salto y aire → rodar → spindash → modos de 360° (pared/techo) y loops → agua.
- Runner de pruebas headless en `tests/`.
- **Aceptación:** en un nivel de prueba, las repeticiones de inputs reproducen velocidades y trayectorias esperadas frame a frame; loop completo superado a velocidad suficiente y caída correcta a velocidad insuficiente.

### Fase 3 — Zona piloto: Final Fall Zone
- Importador que convierta el layout extraído a escenas de Godot.
- Final Fall Acto 1 jugable de inicio a fin con el motor nuevo.
- Objetos básicos: anillos, resortes, monitores, enemigos de la zona, checkpoints.
- **Aceptación:** la zona se completa con una repetición automática y Zuy la aprueba al jugarla.

### Fase 3b — Modo Sonic & Tails
Va después de la Fase 3 y no renumera las demás. Diseño completo en `docs/DECISIONES.md` (propuesta 2). **No se empieza hasta que Zuy pase esa propuesta a "Decidida".**
- Tails como segunda instancia de la escena del jugador (reglas 6c–6e de `AGENTS.md`), con una fuente de entrada de IA estilo *Sonic 3*: lee de un búfer circular **los inputs y la posición de Sonic de 16 frames antes** (retraso fijo, constante en `physics_constants.gd`), como en *Sonic 3*: usa esos inputs y se dirige hacia esa posición. Vuelve a entrar con `RESPAWN_FLY` cuando se queda atrás.
- `duo_activo` se deriva de la zona y el acto actuales: activo en las zonas 1–12 y desactivado en Furious Finale. No depende de eventos ni de la transformación a Super Sonic.
- Estados de la IA: `CUTSCENE_LOCKED` y `DISABLED` (con `RESPAWN_FLY` bloqueado). La separación se dispara con el evento de fin de Sunken Star Acto 2; se implementa cuando esa zona se porte en la Fase 5, pero los estados y la prueba existen desde esta fase.
- `CARRY` solo con un segundo jugador controlando a Tails; nunca con la IA. Opcional en esta fase.
- **Aceptación:**
  - Final Fall Acto 1 se completa en modo dúo con una repetición automática, y la repetición es determinista (mismas posiciones de Sonic y Tails en cada corrida).
  - Prueba: en cada frame `t` (desde `t = 16`), lo que lee la IA de Tails del búfer coincide exactamente con lo que hizo Sonic en `t − 16`: **los inputs** y **la posición** (en subpíxeles). Se compara lo que la IA lee, no la posición final de Tails, que depende de su propia física.
  - Prueba: `duo_activo` da el valor correcto para cada zona y acto al empezar, morir, perder todas las vidas y cargar partida.
  - Prueba: activar la transformación a Super Sonic no cambia el estado de la IA de Tails.
  - Las campañas individuales de Sonic, Tails y Knuckles siguen igual que antes (sus pruebas pasan sin cambios).
  - Zuy aprueba el modo al jugarlo.

### Fase 4 — Mapa de alcance y relleno
- Calcular qué áreas de cada zona son alcanzables con las constantes nuevas y no lo eran antes.
- Corridas de exploración automáticas (salto máximo, spindash, rebotes) que registran cuándo el jugador sale del área diseñada o de los límites de cámara.
- Generar un mapa de calor por acto en `docs/alcance/`.
- Rellenar solo con tiles y sprites existentes de la misma zona.
- **Aceptación:** cero salidas del área diseñada en las corridas de exploración; Zuy aprueba cada relleno.

### Fase 5 — Resto de zonas
Orden sugerido (de menor a mayor riesgo):
1. Final Fall (piloto)
2. Peak Panic
3. Wood Works
4. Desert Dash
5. Palm Paradiso
6. Golden Gate
7. Chaos Central
8. Robotnik Resort (también "Robotic Resort")
9. Sunken Star
10. Cosmic Chasm (revisar posibles mecánicas de gravedad)
11. Cyber City (objetos complejos)
12. Hydro Haven (física bajo el agua)
13. Furious Finale

Las tres primeras forman la demo para videos.

### Fase 6 — Port móvil (Android)
Requisitos mínimos de calidad:
- Pantalla panorámica adaptable a cualquier relación de aspecto, respetando notch y zonas seguras.
- D-pad virtual con zona muerta, tamaño, posición y opacidad configurables; el dedo no se "pierde" al deslizar.
- Soporte de mando Bluetooth.
- 60 fps estables en teléfonos de gama media-baja.
- **Pantallas de 90/120/144 Hz:** la simulación siempre va a 60 ticks fijos. Para el dibujo, probar la interpolación de físicas 2D de Godot (4.3+) **junto con ajuste a píxel entero**; si causa temblor o parpadeo de píxeles, usar como respaldo el dibujo fijo a 60. La interpolación no afecta los replays porque solo cambia el render.
- Audio de baja latencia.
- Pausa y guardado automáticos al salir de la app o recibir una llamada.
- Vibración opcional y cargas rápidas.
- **Aceptación:** Zuy prueba en teléfono real las 3 zonas de la demo sin caídas de fps ni fallos de control.

## 5. Seguimiento de zonas (`docs/ZONAS.md`)

| # | Zona | Orden de trabajo | Extraída | Importada | Físicas OK | Alcance revisado | Relleno | PC OK | Móvil OK |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Final Fall | 1 | | | | | | | |
| 2 | Peak Panic | 2 | | | | | | | |
| 3 | Wood Works | 3 | | | | | | | |
| 4 | Desert Dash | 4 | | | | | | | |
| 5 | Palm Paradiso | 5 | | | | | | | |
| 6 | Cosmic Chasm | 10 | | | | | | | |
| 7 | Golden Gate | 6 | | | | | | | |
| 8 | Hydro Haven | 12 | | | | | | | |
| 9 | Cyber City | 11 | | | | | | | |
| 10 | Robotnik Resort | 8 | | | | | | | |
| 11 | Chaos Central | 7 | | | | | | | |
| 12 | Sunken Star | 9 | | | | | | | |
| 13 | Furious Finale | 13 | | | | | | | |

> **Dos órdenes, ambos intencionales.** `#` es el orden de las zonas en el juego. "Orden de trabajo" es la posición de la zona en la Fase 5 de `docs/PLAN.md`, que va de menor a mayor riesgo técnico. La tabla se mantiene en orden del juego; para saber qué zona sigue, ordenar por "Orden de trabajo".

## 6. Plan del día 1

Meta realista: cimientos listos y verificados, no algo jugable de XG.

| Worktree | Ejecutor | Tareas |
|---|---|---|
| `main` | Orquestador | Fase 0 completa, crear worktrees, asignar tareas |
| `extract` | B | Fase 1: identificar versión, descompilar, inventario, extraer Final Fall (incluidas las máscaras de colisión de los tiles). Luego el runner de pruebas headless |
| `physics` | A | Proyecto Godot base, `physics_constants.gd`, físicas en suelo plano, pendientes, salto y aire |

Si sobra tiempo: Ejecutor A empieza los sensores de 360°.

## 7. Riesgos conocidos

- **Descompilación:** si falla o faltan extensiones, la autonomía se corta y se necesita a Zuy en Windows.
- **Lectura de eventos de Fusion:** sacar las constantes originales puede requerir el editor gráfico.
- **Bucles de arreglo:** un ejecutor rompe y el otro parcha. Mitigación: regla 5 de `AGENTS.md`.
- **Conflictos en `project.godot` y `.tscn`:** mitigación con la propiedad de carpetas por ejecutor.
- **El "feel" no se automatiza:** las pruebas garantizan los números; la aprobación final de cada fase jugable es de Zuy.
