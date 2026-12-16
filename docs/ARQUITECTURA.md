# Arquitectura del motor

Cómo se organiza `port/engine/` (regla 14 de `AGENTS.md`). Si un archivo nuevo no encaja en ninguna carpeta, se decide aquí antes de crearlo.

## Capas

```
port/
├─ levels/                    una carpeta por zona, con todo lo que es solo de esa zona
│  └─ final_fall/             escenas de sus actos: montan la simulación y el dibujo
└─ engine/
   ├─ physics_constants.gd    todas las constantes de física (regla 7)
   ├─ simulation/             qué pasa en el juego; funciona sin dibujar nada
   │  ├─ math/                trigonometría de Mega Drive
   │  ├─ collision/           mapa de alturas y sensores de terreno
   │  ├─ input/               fuentes de entrada intercambiables (regla 6d)
   │  ├─ player/              física y salud del jugador
   │  ├─ objects/             base común, sólidos, contacto y cargador
   │  │  ├─ badniks/
   │  │  ├─ bosses/
   │  │  ├─ items/            anillos, monitores, postes, letrero, cápsula
   │  │  └─ gimmicks/         resortes, púas, bloques, rampas, ruedas
   │  ├─ level/               ciclo del nivel, disparadores, guardado y fin de acto
   │  ├─ water/
   │  └─ camera/              decide qué se ve y a qué objetos afecta
   ├─ presentation/           cómo se ve; lee la simulación, nunca la modifica
   │  ├─ player/              escena, animaciones y efectos del jugador
   │  ├─ level/               objetos, efectos, decorado y fondo
   │  ├─ hud/
   │  └─ screen/              resolución y formato de pantalla
   ├─ replay/                 grabar y reproducir partidas
   ├─ debug/                  vistas de depuración y demostraciones
   └─ tests/
```

## Quién puede depender de quién

| Capa | Puede usar |
|---|---|
| `physics_constants.gd` | nada |
| `simulation/` | `physics_constants.gd` y `simulation/` |
| `presentation/` | lo anterior y `presentation/` |
| `replay/`, `debug/` | todo, también `levels/` |
| `levels/` | todo, menos `replay/` y `debug/` |
| `tests/` | todo |

- La simulación avisa con señales; no llama al dibujo ni sabe que existe.
- El dibujo no escribe en la simulación ni usa su generador de azar.
- Lo que usan varios módulos va en su propio archivo.
- Cada zona tiene su carpeta en `levels/`: escenas, posiciones de inicio, tablas de fondo y reglas que solo valen ahí. El motor no nombra zonas: la zona le entrega sus datos. Un objeto o mecánica que usan varias zonas va en `engine/`.

## Excepciones por corregir

| Dónde | Qué pasa | Arreglo previsto |
|---|---|---|
| `simulation/level/level.gd`, `PLAYER_SCENE` | La simulación carga la escena del jugador, que trae el animador | Que quien monta el nivel le entregue la escena |
| `simulation/player/player.gd` | Casi 2000 líneas con varias responsabilidades | Sacar sensores, rampas y movimientos especiales |
| `level.gd`, `level_triggers.gd`, `giant_ring.gd`, `level_parallax.gd` | Llevan reglas y tablas propias de Final Fall (`FRAME_FINAL_FALL_*`, `FF1_*`, `FF2_*`) | Pasarlas a `levels/final_fall/` y que la zona las entregue |
| `simulation/level/` y `simulation/objects/` | Se conocen entre sí | Aceptado por ahora: los objetos necesitan el nivel para actuar |
