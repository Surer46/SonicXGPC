# Cosmic Engine

Núcleo en C++ del motor de Sonic XG+ Classic. Godot 4.7.2 lo carga como GDExtension desde `port/cosmic/`. Traduce los cálculos de físicas del GDScript **sin cambiar ningún resultado**. Qué se traduce y en qué orden: [INVENTARIO.md](INVENTARIO.md).

## Carpetas

| Carpeta | Qué hay |
|---|---|
| `nucleo/` | Cálculo en C++. No incluye nada de Godot. |
| `godot/` | Capa delgada que ofrece el núcleo a GDScript (`CosmicTrig`, `CosmicTerrain`). Sin cálculo. |
| `pruebas/` | Programas de CTest: comparan el núcleo con lo que responde el juego. |
| `herramientas/` | Generan las constantes y las tablas, y vuelcan los datos del juego. |
| `construido/` | Lo que genera la compilación. Fuera de git. |

## Compilar y probar

La suite (`tests/correr_pruebas.ps1`) ya compila y prueba esto. Para correr solo esta parte:

```
powershell -NoProfile -ExecutionPolicy Bypass -File tests/correr_pruebas.ps1 -SoloCosmic
```

`cosmic/compilar.ps1 -Exportar` genera además la librería final de PC y las de Android de 64 y 32 bits. Hay que correrlo antes de exportar el juego.

Herramientas, fuera de git (`COSMIC_TERCEROS` cambia la carpeta de las dos primeras):

- llvm-mingw 20261215 (Clang 23.1.8) y godot-cpp `7d69bf214ce5f4bd2a75ce9047f606bdd536e679` (API 4.7), en `C:\ProyectosNE\CosmicEngine\terceros`.
- CMake, Ninja y CTest 3.22.1, y el NDK 28.2.13676358, del SDK de Android.

## Reglas

1. **El GDScript del juego es la referencia.** Se traduce, no se mejora. Un defecto se corrige primero en GDScript, con su prueba, y luego aquí.
2. **Sin tolerancia:** mismo resultado en enteros y en decimales.
3. **Los datos de prueba los vuelca el juego** en cada corrida; no se escriben a mano ni se guardan en git.
4. **Dos comprobaciones:** CTest para cada pieza y los replays del juego con la librería puesta. CTest en verde no basta.
5. **Constantes en un solo sitio:** `constantes.h` se genera al compilar desde `physics_constants.gd`.
6. **Dependencias en un sentido:** el terreno no conoce al jugador, y el jugador no conoce zonas ni objetos concretos.
7. **Todo módulo se puede apagar.** Sin la librería, el juego usa el GDScript y se comporta igual.

## Al cambiar algo que ya está en C++

Se cambian los dos lados en la misma tarea: el GDScript, el C++ y su volcado si hay casos nuevos. Si solo se cambia uno, CTest falla.

Se revisa a mano: división y resto de negativos (C++ y GDScript truncan igual con enteros, `posmod` no), desplazamientos con signo, ancho de los enteros y redondeo.

## Estado

| Pieza | C++ | Conectada al juego |
|---|---|---|
| Trigonometría (`md_trig.gd`) | Sí | No |
| Terreno (`TileCollision`, `LevelCollisionMap`, `TileSensor`) | Sí | Sí |
| Jugador sobre el terreno (`player/terrain/`, `PlayerGround.traction`) | Sí, menos `wall_sensor_rect`, `layer_switchers` y el equilibrio sobre un objeto | Sí (las 8 operaciones enteras: `angle_pos`, `check_walls_on_ground`, `can_stand`, `keep_center_out`, `runnable`, `curves_ahead`, `curves_to_floor`, `keep_on_track`) |
| Suelo, rodar, salto y aire (`player_ground.gd`, `player_roll.gd`, `player_air.gd`) | Sí | Sí: `ground_step`, `roll_step`, `air_step` y `do_level_collision` (`player/moves/cosmic_moves.gd`). Siguen en GDScript las habilidades de cada personaje y, sueltas, `jump`, `check_spindash` y `reset_on_floor`: cruzar cuesta más de lo que ahorran |

Los volcados apagan la librería (`CosmicLink.enabled = false`) y fallan si sigue encendida: si no, CTest compararía el C++ consigo mismo. `vuelca_jugador_terreno.gd` imprime cuántos casos toman cada resultado (se ve al correrlo suelto) y falla si una función tiene uno solo.

Medido el 2026-12-30 en depuración, llamando desde GDScript: `calc_angle` baja unas 8 veces en la PC y en el Poco F7; `find_floor`, 23 veces en la PC.

Medido el 2026-12-31 en la PC, depuración, 20 000 llamadas sobre 500 estados de Final Fall 1, en µs por llamada. «Antes» es el terreno nativo con el movimiento en GDScript:

| Llamada | Sin librería | Antes | Ahora |
|---|---|---|---|
| `ground_step` | 41,1 | 20,2 | 8,8 |
| `roll_step` | 38,7 | 18,5 | 8,3 |
| `air_step` | 22,6 | 13,5 | 8,8 |
| `do_level_collision` | 18,6 | 9,9 | 7,1 |

El cruce solo (empaquetar, ajustes y copiar la vuelta) cuesta 4,7 µs. Sin conectar, con el terreno nativo: `jump` 5,4, `check_spindash` 3,9, `reset_on_floor` 0,8.
