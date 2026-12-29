# Rendimiento — Medidas

## A508: Precarga de efectos detrás de la tarjeta de acto

Fecha: 2026-12-28. Entorno: PC (Windows, Godot 4.7.2 headless, resolución lógica 428x240, `--script`).

### Antes y después en Peak Panic

| Acto | Métrica | Antes | Después |
| --- | --- | ---: | ---: |
| Peak Panic Acto 1 | Tick más largo (primeros 300 ticks / 5 s) | 4.81 ms (tick 0) | 8.02 ms (tick 227) |
| Peak Panic Acto 1 | Primera explosión (`Effects_Explosion01`) | 157.72 ms | 1.78 ms |
| Peak Panic Acto 1 | Segunda explosión (`Effects_Explosion01`) | 1.27 ms | 1.11 ms |
| Peak Panic Acto 2 | Tick más largo (primeros 300 ticks / 5 s) | 35.05 ms (tick 245) | 13.96 ms (tick 245) |
| Peak Panic Acto 2 | Primera bomba de Metal Sonic (`_explode`) | 86.79 ms | 5.10 ms |
| Peak Panic Acto 2 | Segunda bomba de Metal Sonic (`_explode`) | 2.49 ms | 3.57 ms |

### Coste de la etapa de precarga (`EFFECTS_PRELOAD_BEGIN` / `EFFECTS_PRELOAD_STEP`)

Presupuesto: `ActLoader.STEP_BUDGET_USEC = 5000` (5 ms). Medición en frío (antes de que ningún efecto se haya disparado):

| Acto | `begin_preload()` | Pasos | Total | Paso más largo |
| --- | ---: | ---: | ---: | ---: |
| Peak Panic Acto 1 | 2.47 ms | 12 | 69.99 ms | 6.37 ms (paso 5) |
| Peak Panic Acto 2 | 2.63 ms | 20 | 112.10 ms | 6.96 ms (paso 8) |

Todos los pasos nuevos quedan por debajo del tope de 8 ms en PC.

### Qué se precarga

Solo lo que exista en el arte común (`PlayerAnimationData.ANIMATIONS_PATH`) o en la carpeta de arte de la zona del nivel:
- `LevelEffects.EVENT_EFFECTS` (explosiones, restos de cangrejo y trozos de hielo).
- Explosiones y sus restos (`424`, `922`, `1047`, `913`, `456`, `1069`).
- `PhysicsC.METAL_BLAST_HANDLE` (`1729`) y `PhysicsC.METAL_DEBRIS_HANDLE` (`1734`).
- `extra_handles()` declarados por jefes (si el método existe), objetos de zona (`ZoneObject`) y escenas de zona (`zone_scenes`).

La carga se reparte en dos fases: primero las texturas PNG individuales por cuadro y después `PlayerAnimationData.for_zone_object()`, sin nombrar ninguna zona en el motor.
