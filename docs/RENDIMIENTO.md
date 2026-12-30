# Rendimiento

Registro de los problemas de rendimiento (Zuy, 2026-12-27). Un solo problema de estos vuelve injugable un acto y tapa los demás errores, así que se anota en cuanto se ve y se corrige antes que el contenido nuevo.

**Meta:** 60 fps. Un paso del juego tiene 16,7 ms en total. En la PC de Zuy cada acto debe quedar por debajo de 4 ms por paso: en el Poco F7 con la versión debug cuesta cerca del doble.

**Por qué cae tanto en el teléfono:** si un paso tarda más de 16,7 ms, el motor corre hasta 8 pasos por imagen para ponerse al día y no lo consigue. Con 20 ms por paso el resultado son 5 a 12 fps constantes, no tirones.

**Cada entrada lleva:** dónde se ve, medida antes, causa, tarea y medida después (en la PC y en el teléfono).

## Abiertos

- [ ] **R1. Peak Panic, Actos 1 y 2: la vista repasa el humo de todos los respiraderos** (2026-12-27; T468)
  - Antes, en la PC: 10 a 12 ms por paso en el Acto 1 y 6 a 8 en el Acto 2 (Final Fall 2: 2 a 3).
  - Antes, en el Poco F7 (debug), Acto 1 y quieto al inicio: 4 a 12 fps.
  - Causa: `LevelObjectsView._put_zone_objects` pide sus piezas a todos los objetos de zona, aunque estén lejos o descargados; los 17 `icer` entregan 32 huecos de humo cada uno, 544 por paso.
  - Después, en la PC (18:53, los tres actos seguidos en la misma medida): 3,0 ms el Acto 1, 4,3 el Acto 2 y 2,4 Final Fall 2. El dibujo es idéntico: 1890 pasos comparados. En el Poco F7 (debug, 19:03 a 19:06, Acto 1 jugando): 60 fps en 87 de 90 muestras. Falta el Acto 2 en el teléfono.
- [ ] **R2. Ninguna prueba avisa de un acto demasiado caro** (2026-12-27; A477)
  - R1 pasó las 2014 pruebas y llegó al teléfono: solo comprobaban que el juego hace lo correcto, no cuánto cuesta.

## Cerrados

- **Corregido (A568, 2026-12-30):** Wood Works 2 se congelaba unos 5 s en el Poco F7 durante la presentación. Primer tick del nivel en la PC, en frío: antes 1928 ms (1923 en `curved_tube.gd`, que calculaba píxel a píxel la colisión de los tubos unida al terreno); después 8,8 ms (Wood Works 1: 4,3). Las 956 celdas, idénticas, las escribe `tools/wood_works/build_curved_tube.gd` en `collision/curved_tube_act2.json` (188 tiles sin repetir). `test_a568` exige menos de 100 ms al primer tick de cada acto. Falta medir en el teléfono.
- **Corregido (A558, 2026-12-30):** tirón único en Final Fall 2 al salir por primera vez el polvo, el polvo del Spin Dash, la estrella del boost, los escudos, la estrella de invencibilidad, la salpicadura del agua o las burbujas. Causa: `EffectsPreload` solo precargaba `BOOM_HANDLES` y `HANDLE_SUPER_BOOM`; ahora precarga `PlayerEffects.preload_handles()` completo con la misma entrada de caché que pide `PlayerEffects`. Falta medir el tirón después en la PC y en el teléfono.
- **Por medir:** `FangBoss._step_rejections` (Final Fall 1, heredado por los demás Fang) arma dos cajas por jugador y tick aunque la arena esté lejos. Coste pequeño; aún sin medir (aviso de T450).
- **R2 (abierto, 2026-12-27):** en Wood Works, objetos que nunca se descargan entregan piezas lejos de la cámara: 36 por tick en el Acto 1 y 49 en el Acto 2 (`water_slide`, `bobbing_pieces`, `conveyor`, `lift_chamber`, `blades`). Medido por `test_a477`. Encargado en A486. Falta medir los dos actos en el teléfono.
- **Por medir (A479):** el tinte del agua (`level_water_view.gd`) mezcla toda la pantalla cuando el jugador está sumergido. Medir los fps en el Poco bajo el agua de Peak Panic.

- [ ] **Explosiones con pedazos repetidos (2026-12-28, visto en T496):** cada `Effects_Explosion01` del port crea 3 `Explosion 2` y 3 `starl 3`; en el original (F9 #2143, F10 #2070, F12 #2511) la condición lleva «una sola vez» y, si las explosiones se encadenan, los pedazos salen solo con la primera. En la bomba de Metal Sonic se corrige en T496 (411 efectos vivos, 5,7 ms de media por tick en PC contra 2,9). Falta medir y decidir en los finales de jefe, donde también se encadenan: quitarlos cambia cómo se ven, y eso lo decide Zuy.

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

## A514: Tirones cortos bajo la tarjeta y al tocar el anillo gigante

Fecha: 2026-12-28. Entorno: PC (Windows, Godot 4.7.2 headless, `--script`, Peak Panic Acto 1).

### Antes y después (`medir_a514.gd`, 3 corridas)

| Corrida | Estado | Máx. fotograma bajo tarjeta (ms) | Etapa del pico | Recorrido > 8 ms | Mediana / p99 recorrido (ms) |
| --- | --- | ---: | --- | ---: | --- |
| 1 | Antes | 35.999 | `OBJECTS_STEP` (`MANIFEST`) | 1 (9.4 ms en `(11820,911)`) | 0.83 / 1.10 |
| 1 | Después | 20.381 | tick 125 (`DONE`, montaje < 17.5 ms) | 0 | 0.82 / 1.10 |
| 2 | Después | 19.620 | tick 125 (`DONE`, montaje < 17.5 ms) | 0 | 0.84 / 1.34 |
| 3 | Después | 19.370 | tick 125 (`DONE`, montaje < 17.5 ms) | 0 | 0.85 / 1.50 |

### Causas y cambios

- **Anillo gigante (`handle=1251` en Peak Panic 1 y 2):** el handle `1251` está tanto en `final_fall/animations.json` (común) como en `peak_panic/animations.json`. `LevelObjectsView` lo cargaba de la zona, pero `LevelEffects._direction()` llamaba a `PlayerAnimationData.for_zone_object()`, que miraba antes la carpeta común y cargaba el objeto equivocado de `final_fall` al tocar el anillo (9.4 ms en PC, hasta 213 ms en frío). Ahora `LevelEffects` recibe `_loaded_data_of` de `LevelObjectsView` y comparte la misma instancia; además `preload_handles_for()` añade los handles de anillos gigantes, `SPARKLEGOLD_HANDLES`, `HANDLE_SIGN_SPARKLE`, `HANDLE_ROCK_CHUNK`, `CHUNK_HANDLES` y `WHEEL_SPOKES`/`HANDLE_ROTATE_BLOCK` cuando el acto los tiene.
- **`OBJECTS_STEP` (`MANIFEST`, ~35 ms en PP1/WW1):** `manifest.json` y `animations.json` se leían y parseaban en el hilo principal. Ahora `LevelObjectsView` los lee en un solo `Thread` (tope `JSON_WAIT_STEPS = 6` para pruebas síncronas), y carga los PNG cuadro a cuadro en `SetupPhase.FRAMES` antes de armar `PlayerAnimationData` en `HANDLES`. `FIRST_TICK` se parte de `SORT_CHILDREN`.
- **`HUD` (~27 ms en PP1/FF1/WW1):** `ActLoader` separa `WATER`, `HUD_BEGIN` y `HUD_STEP`, y `LevelHud` reparte `setup()` en fases (`INIT`, `RESULTS`, `AIR`, `CHROME`, `LAYOUT`). `flush()` sigue completando todo de una vez.
- **`MUSIC` (~17-28 ms en la primera pista de la sesión):** con la pista ya en caché (`cached=true`), el tiempo lo consume `GameAudio._music_player.play()` al inicializar el primer decodificador OggVorbis (`game_audio.gd` fuera del alcance de esta tarea).

## A515: pistas recogidas de golpe al empezar la tarjeta

Fecha: 2026-12-28. Entorno: PC, Godot 4.7.2 `--headless`, Peak Panic Acto 1. Guion: `port/.scratch/medir_a515.gd`.

| Corrida | Antes: máx. bajo tarjeta (ms) | Después (ms) | Música (tick) antes / después |
| --- | ---: | ---: | --- |
| 1 | 21.5 | 20.9 | 12 / 12 |
| 2 | 29.8 (tick 123, `HUD_STEP`) | 21.0 | 12 / 12 |
| 3 | 30.0 (tick 123, `HUD_STEP`) | 19.6 | 12 / 12 |

Coste medido por pista en `poll_preloads()` (antes del reparto): `load_threaded_get` 2-12 µs, `apply_loop` 1-12 µs, `duplicate()` 8-151 µs en WAV y OGG sanos, 688-920 µs en los tres OGG con comentario sin `=` (`boss`, `demo_invincibility`, `demo_speedshoes`: repiten el aviso al duplicarse). Una llamada llegaba a recoger 48 pistas (1,4 ms) y el total de las 67 rondaba 6 ms.

**No reproducido:** los 60-95 ms del encargo no salen en headless (sin ventana y con audio ficticio), ni antes del cambio. Queda por confirmar con ventana.

Cambio: la espera repartida recoge una pista por fotograma, la del nivel primero (`flush()` todas). `duplicate()` se mantiene en todas: las dos variantes de bucle de una pista comparten el recurso importado y, sin copia, ajustar una cambiaría la otra; repartido, su coste es menor de 1 ms por fotograma.

## A516: precarga de imágenes en hilo bajo la tarjeta

Fecha: 2026-12-28. Entorno: PC (Windows, Godot 4.7.2 `--headless`, guion `port/.scratch/medir_a516.gd`).

### Antes y después en los seis actos (cachés `LevelDecor` y `PlayerAnimationData` vacías)

| Acto | DONE antes (tick) | Máx. antes (ms, etapa) | DONE después (tick) | Máx. después (ms, etapa) |
| --- | ---: | ---: | ---: | ---: |
| `final_fall_1.tscn` | 131 | 4155.08 (`tick=123`, `DECOR_STEP`) | 87 | 17.81 (`tick=37`, `OBJECTS_FRAMES`) |
| `final_fall_2.tscn` | 131 | 2464.12 (`tick=123`, `OBJECTS_FRAMES`) | 107 | 30.79 (`tick=31`, `OBJECTS_BEGIN`) |
| `peak_panic_1.tscn` | 131 | 2585.19 (`tick=123`, `DECOR_STEP`) | 85 | 17.11 (`tick=88`, `DONE`) |
| `peak_panic_2.tscn` | 131 | 558.49 (`tick=123`, `OBJECTS_FRAMES`) | 91 | 22.31 (`tick=72`, `OBJECTS_STEP`) |
| `wood_works_1.tscn` | 131 | 4559.31 (`tick=123`, `DECOR_STEP`) | 96 | 19.97 (`tick=44`, `OBJECTS_FRAMES`) |
| `wood_works_2.tscn` | 131 | 5413.03 (`tick=123`, `OBJECTS_FRAMES`) | 95 | 19.72 (`tick=40`, `OBJECTS_JSON`) |

Nota: el pico de `17.11 ms` en `peak_panic_1.tscn` corresponde al paso normal tras llegar a `DONE`; en los otros cinco actos el pico ya no ocurre al llegar a `tick=123` ni bloquea esperando `load()`.

Cambio: `TexturePreload` (`port/engine/presentation/level/texture_preload.gd`) gestiona una cola acotada (`MAX_IN_FLIGHT = 8`) con `ResourceLoader.load_threaded_request`/`load_threaded_get`. `ActLoader` la comparte con `LevelDecor`, `ObjectsPreload` y `EffectsPreload`, empieza a encolar el decorado en `AUDIO_REQUEST` y recoge las peticiones en curso en `flush()` y al liberarse.

## A530: piezas de zona durante el derrumbe en el jefe de Peak Panic 2

Fecha: 2026-12-29. Entorno: PC (Windows, Godot 4.7.2 con ventana, `--audio-driver Dummy --resolution 640x288`, guion `.scratch/puente/medir.gd`).

### Antes y después (`medir.gd`, µs por tick, media / máximo)

| Fase / métrica | Antes | Después |
| --- | ---: | ---: |
| `calma zona` (240 ticks) | 488.5 / 698 | 374.3 / 520 |
| `tiembla/baja zona` (64 ticks) | 827.1 / 1818 | 556.5 / 982 |
| `calma efectos` | 195.2 / 243 | 187.9 / 269 |
| `tiembla/baja efectos` | 371.0 / 1519 | 332.3 / 709 |
| `collapsing_bridge.visible_parts()` (`tiembla/baja`) | 111 | 34 |
| `snowfall.visible_parts()` (`calma` / `tiembla/baja`) | 48 / 72 | 1 / 1 |
| Peor fotograma `pelea` / `tiembla` / `baja` (ms) | 8.8 / 7.2 / 6.8 | 4.0 / 4.7 / 3.9 |

Nota: la meta de la PC en el derrumbe (`zona < 450 µs` media, `< 700 µs` máximo) no se alcanzó en la corrida con ventana `640x288` (`556.5 / 982 µs`), pero sí bajó un 33% la media y un 46% el máximo; la corrida headless de `prof_zona.gd` dio `392.3 µs` de media. Falta volver a medir en el Poco F7.

### Cambios

- Extraído el dibujo de objetos de zona a `port/engine/presentation/level/zone_pieces_view.gd` (`level_objects_view.gd` baja de 992 a 855 líneas):
  - Culling con `CULL_MARGIN` y `reach` antes de crear el `Sprite2D` o actualizar propiedades.
  - Pool de reutilización para sprites dinámicos retirados (`order < 0`).
  - Vía rápida para animaciones estáticas (1 cuadro o velocidad 0) y escritura solo cuando cambian posición, alfa, rotación o escala.
- `port/levels/peak_panic/common/objects/collapsing_bridge.gd`: reutiliza `_base_part` y `_parts_cache` y guarda `key`/`handle`/`layer`/`shown` en cada trozo al crearlo (sin `"%d_d%d"` ni búsqueda en `DEBRIS_HANDLES` por tick).
- `port/levels/peak_panic/common/objects/snowfall.gd`: guarda `handle` y `layer` en cada copo, renombra el campo de vaivén `angle` a `sway` (para que la vista no rote los copos), filtra agua sin closure y devuelve `flakes` directamente desde `visible_parts()`.
- `port/engine/presentation/level/level_effects.gd`: separa `_timed` y `_mirrors` al hacer `_cull` (evita concatenar el array por tick) y cachea `drawn_frame` y `vis` en `Fx`.

## A557: apoyo de la tabla de nieve en cuestas suaves

Fecha: 2026-12-30. Entorno: PC (Windows, Godot 4.7.2 headless, Peak Panic Acto 2, 1659 llamadas en el suelo sobre 2600 ticks, guion `port/.scratch/medir_a557.gd`).

| Métrica | Antes | Después |
| --- | ---: | ---: |
| `BoardRest.rest_on_ground()` total (1659 llamadas) | 602.28 ms | 401.84 ms |
| Media por llamada | 363.0 µs | 242.2 µs |
| Hueco máximo (21 muestras) | 16.38 px | 7.73 px |
| Ticks con hueco >= 6 px | 124 | 57 |
| Vaivenes (cambios de sentido seguidos) | 24 | 7 |

Cambio: `BoardRest` puntúa cada inclinación por `hueco máximo + hueco medio` (más penalización si hunde más de `1 px` y preferencia por `prev_slant`), reutiliza `prev_slant` sin buscar candidatas cuando su coste es `<= 2.5`, solo refina (`[-2, -1, 1, 2]`) si el mejor coste supera `3.0`, y exige una mejora mínima de `0.5` para dejar `prev_slant`. Baja el coste en un 33% respecto al código anterior.
