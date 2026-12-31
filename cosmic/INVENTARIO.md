# Qué pasa a C++ y qué se queda

Sacado del código de `SXGPC`, versión `68103ece` (2026-12-30), sin pruebas ni depuración. Líneas sin comentarios. Las dependencias se hallaron por los nombres de clase: son una guía, no una prueba.

| Fase | Archivos | Líneas | Constantes que usa |
|---|---|---|---|
| 1. Terreno | 4 | 322 | 4 |
| 2. Jugador en el terreno | 4 | 608 | 51 |
| 3. Jugador completo | 29 | 2747 | 235 |
| 4. Agua, cámara y vuelo | 5 | 1020 | 81 |
| **Total** | 42 | 4697 | 354 distintas |

Cada fase se puede entregar sola: se compila, se compara y se mide antes de empezar la siguiente.

## Detalle

### 1. Terreno

- `collision/level_collision_map.gd` (189 líneas; lo usan 21 archivos de fuera)
- `collision/tile_collision.gd` (42 líneas; lo usan 4 archivos de fuera)
- `collision/tile_sensor.gd` (40 líneas; lo usan 16 archivos de fuera)
- `math/md_trig.gd` (51 líneas; lo usan 4 archivos de fuera)

### 2. Jugador en el terreno

- `player/terrain/player_sensors.gd` (61 líneas; lo usan 0 archivos de fuera)
- `player/terrain/player_surface.gd` (76 líneas; lo usan 0 archivos de fuera)
- `player/terrain/player_terrain.gd` (367 líneas; lo usan 2 archivos de fuera). Depende de: `simulation/objects/level_object.gd`
- `player/terrain/track_follow.gd` (104 líneas; lo usan 0 archivos de fuera)

### 3. Jugador completo

- `input/input_source.gd` (4 líneas; lo usan 13 archivos de fuera)
- `input/input_state.gd` (29 líneas; lo usan 7 archivos de fuera)
- `player/characters/character_factory.gd` (10 líneas; lo usan 1 archivos de fuera)
- `player/characters/character_moves.gd` (78 líneas; lo usan 6 archivos de fuera)
- `player/characters/knuckles_box.gd` (33 líneas; lo usan 0 archivos de fuera)
- `player/characters/knuckles_climb.gd` (244 líneas; lo usan 0 archivos de fuera)
- `player/characters/knuckles_glide.gd` (231 líneas; lo usan 0 archivos de fuera)
- `player/characters/knuckles_moves.gd` (51 líneas; lo usan 0 archivos de fuera)
- `player/characters/player_shield_moves.gd` (73 líneas; lo usan 2 archivos de fuera). Depende de: `audio/sample_names.gd`, `simulation/objects/gimmicks/knux_rock.gd`
- `player/characters/sonic_chaos_dash.gd` (38 líneas; lo usan 0 archivos de fuera)
- `player/characters/sonic_moves.gd` (79 líneas; lo usan 0 archivos de fuera)
- `player/characters/sonic_peelout.gd` (40 líneas; lo usan 0 archivos de fuera)
- `player/characters/sonic_wall_jump.gd` (80 líneas; lo usan 0 archivos de fuera)
- `player/characters/tails_flight.gd` (81 líneas; lo usan 0 archivos de fuera)
- `player/characters/tails_moves.gd` (47 líneas; lo usan 0 archivos de fuera)
- `player/moves/player_air.gd` (223 líneas; lo usan 0 archivos de fuera). Depende de: `audio/sample_names.gd`
- `player/moves/player_ground.gd` (203 líneas; lo usan 1 archivos de fuera). Depende de: `audio/sample_names.gd`
- `player/moves/player_hang.gd` (55 líneas; lo usan 1 archivos de fuera). Depende de: `audio/sample_names.gd`, `simulation/objects/gimmicks/hang_bar.gd`, `simulation/objects/gimmicks/rotate_wheel.gd`
- `player/moves/player_ramps.gd` (141 líneas; lo usan 0 archivos de fuera)
- `player/moves/player_roll.gd` (150 líneas; lo usan 1 archivos de fuera). Depende de: `audio/sample_names.gd`
- `player/moves/player_speeds.gd` (25 líneas; lo usan 0 archivos de fuera)
- `player/moves/player_substeps.gd` (10 líneas; lo usan 0 archivos de fuera)
- `player/player.gd` (314 líneas; lo usan 117 archivos de fuera). Depende de: `audio/sample_names.gd`, `simulation/objects/gimmicks/corkscrew_ramp.gd`, `simulation/objects/gimmicks/hang_bar.gd`, `simulation/objects/gimmicks/rotate_wheel.gd`
- `player/status/player_board.gd` (104 líneas; lo usan 5 archivos de fuera)
- `player/status/player_freeze.gd` (21 líneas; lo usan 1 archivos de fuera)
- `player/status/player_health.gd` (177 líneas; lo usan 43 archivos de fuera)
- `player/status/player_look.gd` (41 líneas; lo usan 0 archivos de fuera)
- `player/status/player_super.gd` (51 líneas; lo usan 0 archivos de fuera)
- `player/status/player_water.gd` (114 líneas; lo usan 1 archivos de fuera). Depende de: `audio/sample_names.gd`

### 4. Agua, cámara y vuelo

- `camera/pixel_camera.gd` (269 líneas; lo usan 5 archivos de fuera)
- `flight/flight_level.gd` (154 líneas; lo usan 9 archivos de fuera)
- `flight/flight_module.gd` (16 líneas; lo usan 2 archivos de fuera)
- `flight/flight_player.gd` (408 líneas; lo usan 9 archivos de fuera)
- `water/water_level.gd` (173 líneas; lo usan 3 archivos de fuera)

## Se queda en GDScript

- `level/` (1408 líneas): `level.gd` nombra unos 20 objetos. Pasarlo obligaría a pasar los objetos también.
- `human_input.gd`, `recording_input.gd` y `replay_input.gd`: leen teclado y archivos; no hay cálculo que ahorrar.
- Objetos, dibujo, sonido, zonas y menús.

## Nudos que hay que resolver antes de la fase 3

1. **`player.gd` lo usan más de 100 archivos** y hereda de `Node2D`. La clase de C++ debe tener los mismos nombres de propiedades, métodos y señales, o habría que tocar todas las zonas.
2. **El jugador conoce algunos objetos y los nombres de los sonidos** (ver «Depende de»). Hay que cortar esa relación en GDScript primero, con señales o una clase base.
3. **Cruzar entre los dos lenguajes cuesta.** Conviene que un tick entero del jugador ocurra dentro de C++, sin volver a GDScript por cada sensor. Por eso la fase 1 sola puede ahorrar poco: se mide para saberlo.
4. **Constantes:** deben seguir en un solo archivo (`physics_constants.gd`). La cabecera de C++ se genera desde ahí con un guion; no se copia a mano.

## Cómo se demuestra que nada cambia

1. **CTest:** Godot vuelca los resultados de hoy (cada sensor en cada celda de los mapas, tablas de seno, ángulos) a archivos de datos, y las pruebas de C++ deben dar lo mismo, sin tolerancia.
2. **Replays de `SXGPC`:** el juego completo con la librería debe dar las mismas posiciones, tick por tick.
3. **Poco F7:** medida antes y después, con la misma app de medida.

Cuidado con: división de enteros negativos, desplazamiento de bits con signo, `posmod`, enteros de 64 bits y redondeo de decimales.
