# Cosmic Engine

Núcleo en C++ del motor de Sonic XG+ Classic. Godot 4.7.2 lo carga como GDExtension desde `port/cosmic/`. Traduce los cálculos de físicas del GDScript **sin cambiar ningún resultado**. Qué se traduce y en qué orden: [INVENTARIO.md](INVENTARIO.md).

## Carpetas

| Carpeta | Qué hay |
|---|---|
| `nucleo/` | Cálculo en C++. No incluye nada de Godot. |
| `nucleo/personajes/` | Habilidades de Sonic y Tails, el tick de cada modo (`tick.h`) y el tick entero del jugador (`paso.h`). |
| `nucleo/knuckles/` | Habilidades de Knuckles. |
| `nucleo/estado/` | Salud, Super, agua, hielo, patineta, rampas, barras y cámara del jugador. |
| `godot/` | Capa delgada que ofrece el núcleo a GDScript. Sin cálculo. `registro.cpp` registra la trigonometría y el terreno (`CosmicTrig`, `CosmicTerrain`); `registro_jugador.h`, el jugador (`CosmicPlayer`). |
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

No hay lista de archivos que mantener (`CMakeLists.txt`): entra solo todo `.cpp` de `nucleo/` y sus subcarpetas, y cada `pruebas/prueba_<nombre>.cpp` es un programa con sus pruebas de CTest. Por defecto lee `<nombre>_<acto>.bin`, una prueba por acto. Una línea `// ctest-datos: <archivo>` en el `.cpp` cambia el nombre; sin `{acto}` es una sola prueba.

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
| Tick entero del jugador (`personajes/paso.h`) | Sí | Solo Sonic: un cruce por tick (`player/moves/cosmic_sonic.gd`) |
| Habilidades de Sonic y escudos | Sí | Sí, dentro del tick de Sonic |
| Habilidades de Tails y Knuckles | Sí | No |
| Estado del jugador (`nucleo/estado/`) | Sí | Salud, Super, agua, hielo, cámara y patineta, dentro del tick de Sonic. Rampas y barras, no |

En el tick de Sonic quedan en GDScript: leer y filtrar la entrada, las señales, los objetos del nivel, `try_ramp` (el corte `RAMPA`) y la pose de la patineta (`PlayerBoard.update_pose`, solo dibujo). Los ticks colgado o en una rampa, y los mapas con cambiadores de capa propios, siguen enteros por el GDScript. El estado vive en `Player` y en `SonicMoves`: va y vuelve en cada tick, y `CosmicPlayer` no guarda nada.

`player.step()` en la PC, depuración, 2026-12-31, Final Fall 1, 4 000 ticks por caso, media / p99 en µs. «Sin» es sin librería. Tails y Knuckles solo usan las piezas nativas sueltas:

| Personaje | | Suelo | Rodar | Aire | Habilidad | Pared |
|---|---|---|---|---|---|---|
| Sonic | Sin | 55 / 71 | 61 / 94 | 52 / 165 | 39 / 59 | 35 / 51 |
| | Con | 35 / 42 | 34 / 37 | 29 / 37 | 24 / 39 | 23 / 28 |
| Tails | Sin | 52 / 68 | 53 / 64 | 49 / 159 | 38 / 64 | 33 / 43 |
| | Con | 27 / 34 | 28 / 42 | 25 / 30 | 23 / 33 | 21 / 26 |
| Knuckles | Sin | 52 / 60 | 60 / 93 | 50 / 161 | 39 / 60 (planeo) | 53 / 230 (trepar) |
| | Con | 28 / 31 | 27 / 32 | 26 / 32 | 25 / 38 | 25 / 49 |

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
