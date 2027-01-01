# Cosmic Engine

Núcleo en C++ del motor de Sonic XG+ Classic. Godot 4.7.2 lo carga como GDExtension desde `port/cosmic/`. Traduce los cálculos de físicas del GDScript **sin cambiar ningún resultado**. Qué se traduce y en qué orden: [INVENTARIO.md](INVENTARIO.md).

## Carpetas

| Carpeta | Qué hay |
|---|---|
| `nucleo/` | Cálculo en C++. No incluye nada de Godot. |
| `nucleo/personajes/` | Habilidades de Sonic y Tails, el tick de cada modo (`tick.h`), el tick entero del jugador (`paso.h`, `paso.cpp`) y sus funciones sueltas (`orden.cpp`). |
| `nucleo/knuckles/` | Habilidades de Knuckles. |
| `nucleo/estado/` | Salud, Super, agua, hielo, patineta, rampas, barras, cambiadores de capa y cámara del jugador. |
| `godot/` | Capa delgada que ofrece el núcleo a GDScript. Sin cálculo. `registro.cpp` registra la trigonometría y el terreno (`CosmicTrig`, `CosmicTerrain`); `registro_jugador.h`, el jugador (`CosmicPlayer`). |
| `pruebas/` | Programas de CTest: comparan el núcleo con las referencias guardadas. |
| `referencias/` | Lo que respondió el GDScript, para CTest (Git LFS). |
| `herramientas/` | Generan las constantes y las tablas, vuelcan los datos del juego y graban las referencias. |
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

No hay lista de archivos que mantener (`CMakeLists.txt`): entra solo todo `.cpp` de `nucleo/` y sus subcarpetas, y cada `pruebas/prueba_<nombre>.cpp` es un programa con sus pruebas de CTest. Por defecto lee `<nombre>_<acto>.ref`, una prueba por acto. Una línea `// ctest-datos: <archivo>` en el `.cpp` cambia el nombre; sin `{acto}` es una sola prueba. Un módulo nuevo se añade además a `CUOTAS` (`graba_referencias.gd`) y a la lista de `.zip` de `compilar.ps1`.

## Referencias

Son lo que respondió el GDScript, congelado. La suite compara contra ellas sin volver a volcar, y corregir un nivel no las rompe porque llevan su propio mapa. Un clon nuevo necesita Git LFS (`git lfs pull`).

| Dónde | Qué guarda |
|---|---|
| `referencias/<módulo>.zip` | Los casos de CTest, un `.ref` por acto (enteros en zigzag y varint). `md_trig.zip` va en texto, entero. |
| `referencias/mapas.zip` | El mapa de cada acto con el que se grabaron, una sola vez para todos los módulos. `pruebas/referencia.h` rehace el volcado juntando los dos. |
| `referencias/casos.md` | Casos y resultados distintos de cada función, volcados y guardados. |
| `port/engine/tests/referencias/*.txt` | Trazas de las pruebas de Godot sobre mapas inventados: una línea por caso, una huella por tick. La prueba dice en qué caso y tick difiere. |

Para caber en 12 MB no se guardan todos los casos volcados: se quitan los repetidos y, de cada función, se guarda al menos uno de cada resultado distinguible y se reparte el resto de una cuota (`CUOTAS`). No se quitan funciones, ramas ni personajes.

Las pruebas de Godot que recorren actos reales (`test_a585` a `test_a602`) no guardan traza: un acto cambia al corregirlo y la traza fallaría sin que la física haya cambiado. Repetirlas sobre un mapa congelado no basta, porque también dependen de los objetos y la escena del acto. Siguen comparando con y sin librería mientras exista el GDScript. Al retirarlo se quedan como comprobación de que nada cae al GDScript y de que cada caso ocurre; los números los vigilan las referencias y los recorridos, los replays.

### Comprobar y grabar

```
powershell -NoProfile -ExecutionPolicy Bypass -File cosmic/compilar.ps1 -Comprobar
powershell -NoProfile -ExecutionPolicy Bypass -File cosmic/compilar.ps1 -Regrabar
```

`-Comprobar` vuelca el GDScript de nuevo y exige que salga exactamente lo guardado, sin escribir nada. No corre en la suite: solo los volcados tardan cerca de 90 s.

`-Regrabar` reescribe las referencias e imprime qué función cambió y cuántos casos. **Solo se permite si la tarea cambia la física a propósito** (o añade casos), y la entrega lista los casos que cambiaron. Nunca se graba para poner en verde una prueba que falla. La suite no graba nunca, y falla si falta una referencia.

## Reglas

1. **El GDScript del juego es la referencia.** Se traduce, no se mejora. Un defecto se corrige primero en GDScript, con su prueba, y luego aquí.
2. **Sin tolerancia:** mismo resultado en enteros y en decimales.
3. **Los datos de prueba los vuelca el juego**; no se escriben a mano. Se guardan congelados ([Referencias](#referencias)).
4. **Dos comprobaciones:** CTest para cada pieza y los replays del juego con la librería puesta. CTest en verde no basta.
5. **Constantes en un solo sitio:** `constantes.h` se genera al compilar desde `physics_constants.gd`.
6. **Dependencias en un sentido:** el terreno no conoce al jugador, y el jugador no conoce zonas ni objetos concretos.
7. **Todo módulo se puede apagar.** Sin la librería, el juego usa el GDScript y se comporta igual.

## Al cambiar algo que ya está en C++

Se cambian los dos lados en la misma tarea: el GDScript, el C++ y su volcado si hay casos nuevos; después se regraba. Si solo se cambia el C++, CTest falla. Si solo se cambia el GDScript, fallan las pruebas de Godot que comparan con y sin librería, y `-Comprobar`.

Se revisa a mano: división y resto de negativos (C++ y GDScript truncan igual con enteros, `posmod` no), desplazamientos con signo, ancho de los enteros y redondeo.

## Estado

| Pieza | C++ | Conectada al juego |
|---|---|---|
| Trigonometría (`md_trig.gd`) | Sí | No |
| Terreno (`TileCollision`, `LevelCollisionMap`, `TileSensor`) | Sí | Sí |
| Jugador sobre el terreno (`player/terrain/`, `PlayerGround.traction`) | Sí, menos `wall_sensor_rect`, `layer_switchers` y el equilibrio sobre un objeto | Sí (las 8 operaciones enteras: `angle_pos`, `check_walls_on_ground`, `can_stand`, `keep_center_out`, `runnable`, `curves_ahead`, `curves_to_floor`, `keep_on_track`) |
| Suelo, rodar, salto y aire (`player_ground.gd`, `player_roll.gd`, `player_air.gd`) | Sí | Sí: `ground_step`, `roll_step`, `air_step` y `do_level_collision` (`player/moves/cosmic_moves.gd`); `jump` y `reset_on_floor` sueltas, como órdenes |
| Tick entero del jugador (`personajes/paso.h`) | Sí | Sí, los tres personajes: un cruce por tick (`player/moves/cosmic_tick.gd`) |
| Habilidades de Sonic y escudos | Sí | Sí, dentro del tick |
| Habilidades de Tails y Knuckles | Sí | Sí, dentro del tick |
| Estado del jugador (`nucleo/estado/`) | Sí | Sí: salud, Super, agua, hielo, cámara, patineta, rampas, barras y cambiadores del mapa, dentro del tick |
| Funciones sueltas que llaman los objetos | Sí | Sí: un cruce por llamada (`player/moves/cosmic_orders.gd`) |

En el tick quedan en GDScript: leer y filtrar la entrada, las señales, los objetos del nivel y lo que es dibujo (la pose de la patineta, `PlayerBoard.choose_pose`). En los seis actos ningún tick sigue por el GDScript (`CosmicTick.script_ticks`, `test_a602`). Siguen por él las fichas que no son las tres, los jugadores sin mapa y una consulta de rampa que no sea `Level.find_ramp_entry` (con ella, el corte `RAMPA` sigue valiendo).

Las órdenes: `hurt`, `touch_chk_hurt`, `touch_chk_hurt2`, `kill`, `respawn`, `reset_abilities`, `freeze`, `breathe`, `grab_hang`, `grab_bar`, `board.mount`, `board.fall`, `board.start_trick`, `reset_on_floor`, `jump`, `land`, `start_rolling`, `start_rolling_on_surface`, `enter_roll_tunnel`, `exit_roll_tunnel`, `traction`, `wall_room` y `cancel_shield_move`. No cruzan las consultas (`can_be_hurt`, `can_breathe`, `hits_from_below`, `is_boosting`, `pose`, `solid_at`) ni las que solo asignan (`give_*`, `thaw`, `release_hang`, `stand_up`, los radios).

El cruce se reparte en `player/moves/`: `cosmic_tick.gd` (lo común), `cosmic_orders.gd`, `cosmic_sonic.gd`, `cosmic_tails.gd` y `cosmic_knuckles.gd` (el estado propio de cada uno), `cosmic_level_data.gd` (rampas y cambiadores, que el terreno recibe una vez) y `cosmic_events.gd` (sonidos, efectos y señales). El estado vive en `Player` y en la ficha del personaje: va y vuelve en cada cruce. `CosmicPlayer` solo guarda los pasos de la subida al borde (`CLIMB_LEDGE_STEPS`), que recibe una vez.

`player.step()` en la PC, depuración, 2026-12-31, mapa de prueba (suelo y pared), media en µs, solo los ticks en que ocurre lo que se mide:

| Caso | Sin librería | Con |
|---|---|---|
| Suelo, Sonic | 62,6 | 33,0 |
| Suelo, Tails | 61,5 | 30,5 |
| Suelo, Knuckles | 61,5 | 32,3 |
| Vuelo | 34,5 | 19,6 |
| Planeo | 43,3 | 17,1 |
| Trepar | 24,1 | 16,9 |
| Subir al borde | 14,0 | 17,5 |

El cruce tiene un coste fijo (empaquetar, ajustes y copiar la vuelta; el C++ son 1,1 µs), así que la subida al borde, que casi no calcula nada, sale 3,5 µs más cara. Sonic paga unos 2,5 µs más que Tails en el suelo por su estado propio, que es mayor.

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
