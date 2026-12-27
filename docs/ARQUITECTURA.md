# Arquitectura del motor

Cómo se organiza `port/engine/` (regla 14 de `AGENTS.md`). Si un archivo nuevo no encaja en ninguna carpeta, se decide aquí antes de crearlo.

## Capas

```
port/
├─ menus/                     pantallas de menú, catálogos de actos y personajes (`ActCatalog`, `CharacterCatalog`), progreso, retorno debug (F1), rutas de transición (conoce menús y niveles), precarga en segundo plano de las pantallas y los niveles (`ScenePreloader`; avanza sola en cada fotograma y adelanta lo que el jugador tiene delante) e imágenes comunes de las vistas (`MenuTextures`, `menu_textures.gd`)
│  ├─ intro/                  presentación al abrir el juego: secuencia (`IntroScreen`), pantalla SEGA, rótulos y movimiento del emblema; aloja la pantalla de título
│  ├─ title/                  pantalla de título limpia
│  ├─ main_menu/              pantalla de menú principal
│  │  ├─ classic/             vista de teclado y mando del menú principal
│  │  └─ touch/               vista táctil del menú principal
│  ├─ data_select/            pantalla Data Select y sus columnas, comunes a las dos vistas (`DataSelectColumns`)
│  │  ├─ classic/             vista de teclado y mando: fila de tarjetas, adornos y marco de selección
│  │  └─ touch/               vista táctil de Data Select
│  ├─ act_select/             pantalla Act Select (catálogo de zonas y actos)
│  │  ├─ classic/             vista de teclado y mando y borde de casilla
│  │  └─ touch/               vista táctil de Act Select
│  ├─ sound_test/             pantalla Sound Test (solo en debug) y sus textos comunes
│  │  ├─ classic/             vista de teclado y mando de Sound Test
│  │  └─ touch/               vista táctil de Sound Test
│  └─ options/                pantalla de opciones y opciones de la pausa (`PauseOptionsPanel`), pestañas y filas comunes (`OptionRows`), valores (`OptionValues`), reasignación (`BindingCapture`) y editor de posiciones
│     ├─ classic/             vistas de teclado y mando de opciones y de las opciones de la pausa, y tabla de controles
│     └─ touch/               vista táctil de opciones
├─ levels/                    una carpeta por zona, con todo lo que es solo de esa zona; el motor no nombra zonas y recibe sus datos mediante `ZoneRules`
│  ├─ shared/                 común a todos los niveles y cinemáticas: montaje de un acto con terreno (`act_scene.gd`), sesión (`LevelSession`), pausa (`level_pause.gd`) y puerta de carga en hilo (`level_gate.gd`, con `prepare_ahead()` y `prewarm_paths()`)
│  ├─ final_fall/             zona con actos de terreno
│  │  ├─ common/              reglas (`FinalFallRules`), tarjeta, fondo y paralaje comunes de la zona
│  │  ├─ act_1/               escena y datos del acto 1; `boss/` con `boss_platform.gd`, `eggman_boss.gd`, `fang_boss.gd`
│  │  └─ act_2/               escena y datos del acto 2; `boss/` (`act2_boss.gd`) y `scenes/` (`act2_scenes.gd`, `act2_scene_common.gd`, `act2_scene_eggman.gd`, `act2_scene_fang.gd`, `act2_scene_metal.gd`)
│  ├─ the_doomsday/           zona de vuelo y cinemática de transición
│  │  ├─ flight/              escena, datos, tarjeta y fondo del nivel de vuelo
│  │  ├─ boss/                jefe y su vista (`flight_boss.gd`, `flight_boss_view.gd`)
│  │  ├─ hazards/             peligros y su vista (`flight_hazards.gd`, `flight_hazards_view.gd`)
│  │  └─ death_egg_fall/      cinemática Death Egg Fall (`death_egg_fall_core.gd`, `death_egg_actor.gd`, `death_egg_fall_sim.gd`, `death_egg_fall_view.gd`)
│  └─ angel_island_destruction/ cinemática independiente (escena, actores, datos, simulación, vista y shader)
└─ engine/
   ├─ physics_constants.gd    todas las constantes de física (regla 7)
   ├─ simulation/             qué pasa en el juego; funciona sin dibujar nada
   │  ├─ math/                trigonometría de Mega Drive
   │  ├─ collision/           mapa de alturas y sensores de terreno
   │  ├─ input/               fuentes de entrada intercambiables (regla 6d)
   │  ├─ player/              física y salud del jugador (`player.gd`, `moves/`, `terrain/`, `status/`, `characters/`)
   │  ├─ objects/             base común, sólidos, contacto y cargador
   │  │  ├─ badniks/
   │  │  ├─ bosses/           base y combate común de jefes (`boss_actor.gd`, `boss_combat.gd`)
   │  │  ├─ items/            anillos, monitores, postes, letrero, cápsula
   │  │  └─ gimmicks/         resortes, púas, bloques, rampas, ruedas
   │  ├─ level/               ciclo del nivel, reglas de zona (`ZoneRules`), disparadores, guardado, caché de datos estáticos (`LevelDataCache`) y fin de acto
   │  ├─ flight/              simulación común de niveles de vuelo sin terreno (`FlightPlayer`, `FlightLevel`, `FlightModule`)
   │  ├─ water/
   │  └─ camera/              decide qué se ve y a qué objetos afecta
   ├─ presentation/           cómo se ve; lee la simulación, nunca la modifica
   │  ├─ player/              escena, animaciones y efectos del jugador
   │  ├─ level/               objetos, efectos, decorado, fondo, montaje repartido tras la tarjeta (`ActLoader`, también para el vuelo; a un nivel o cinemática se entra por `levels/shared/level_gate.gd`, que carga en hilo y nunca cambia de escena antes de tenerlo todo; con `prepare_ahead()` carga mientras se juega la cinemática que sigue, con las imágenes y sonidos que ella declara en `prewarm_paths()`), montaje repartido de las cinemáticas tras una cubierta lisa (`CutsceneMount`: el tick 0 espera a que esté todo y los sombreadores se dibujan antes) y liberación de la caché al cambiar de zona (`LevelZoneCache`; la zona es la carpeta de sus escenas)
   │  ├─ flight/              activos, paleta Hyper, jugador, estelas y chispas de vuelo (`FlightSceneAssets`, `HyperPalette`, `FlightPlayerView`, `FlightSprites`, `FlightSparklesView`, `HyperStars`, `HyperTrail`, `SparkleTextures`, `SuperStars`)
   │  ├─ hud/
   │  ├─ ui/                  piezas comunes de interfaz (fuente, texto, barra, fondo y encabezado de menú, menú de pausa, iconos de mando), montaje y cambio de vista de las pantallas (`MenuViews`, `menu_views.gd`)
   │  │  ├─ classic/             piezas solo de teclado y mando: filas, pestañas, ayudas de teclas y vista de pausa
   │  │  └─ touch/               piezas táctiles de menú, parpadeo, confirmación, gestos, movimientos de carrusel y lista, y vista táctil de pausa
   │  ├─ input/               qué vista toca, si hay mando y lectura de la entrada de la interfaz (`TouchAvailability`, `UiInput`)
   │  ├─ controls/            controles táctiles de juego: palanca, botones, su disposición y movimiento (`TouchControls`, `TouchLayout`, `StickMotion`)
   │  └─ screen/              resolución, formato de pantalla, punto común de zonas ocupadas (`ScreenOccupancy`), capa de scanlines/FPS y tarjeta de acto
   ├─ settings/               ajustes del usuario, controles reasignables y arranque global (`UserSettings`, `SettingsRuntime`)
   ├─ audio/                  catálogo y reproducción de música y efectos (`AudioCatalog`, `GameAudio`); la simulación no lo conoce
   ├─ replay/                 grabar y reproducir partidas
   ├─ debug/                  vistas de depuración, mediciones de rendimiento (`medir_rendimiento.gd`) y demostraciones
   └─ tests/
```

## Quién puede depender de quién

| Capa | Puede usar |
|---|---|
| `physics_constants.gd` | nada |
| `simulation/` | `physics_constants.gd` y `simulation/` |
| `presentation/` | lo anterior, `settings/` y `presentation/` |
| `settings/` | `presentation/screen/`, `presentation/input/`, `presentation/controls/`, `presentation/hud/` (sin tocar `simulation/`) |
| `audio/` | `audio/` (sin tocar `simulation/`) |
| `replay/`, `debug/` | todo, también `levels/` |
| `levels/` | todo, menos `replay/` y `debug/` |
| `menus/` | `engine/presentation/`, `engine/settings/`, `engine/audio/`, `menus/` y `levels/` (rutas de transición) |
| `tests/` | todo |

- La simulación avisa con señales; no llama al dibujo ni sabe que existe.
- El dibujo no escribe en la simulación ni usa su generador de azar.
- Lo que usan varios módulos va en su propio archivo.
- Cada zona tiene su carpeta en `port/levels/`: escenas, posiciones de inicio, tablas de fondo, jefes, escenas cinemáticas y reglas que solo valen ahí. El motor no nombra zonas: la zona le entrega sus datos y fábricas mediante `ZoneRules` (`create_bosses()`, `create_arena_platform()`, `create_scenes()`, `trigger_types`, música y reglas de fondo). Un objeto o mecánica que usan varias zonas va en `engine/`.
- Archivos con responsabilidad propia dentro de `port/levels/`:
  - `shared/`: `act_scene.gd`, `level_gate.gd`, `level_pause.gd`, `level_session.gd`.
  - `final_fall/common/`: `final_fall_rules.gd`, `final_fall_act_card.gd`, `final_fall_background.gd`, `final_fall_parallax.gd`.
  - `final_fall/act_1/boss/`: `boss_platform.gd`, `eggman_boss.gd`, `fang_boss.gd`.
  - `final_fall/act_2/boss/`: `act2_boss.gd`.
  - `final_fall/act_2/scenes/`: `act2_scenes.gd`, `act2_scene_common.gd` (lo común: señales a la vista, escala entera, caja del jugador, freno y bloqueo de control), `act2_scene_eggman.gd` (persecución de Eggman), `act2_scene_fang.gd` (Fang y la bomba) y `act2_scene_metal.gd` (Metal Sonic y las esmeraldas).
  - `the_doomsday/flight/`: `the_doomsday.gd`/`.tscn`, `the_doomsday_act_card.gd`, `flight_backdrop.gd`.
  - `the_doomsday/boss/`: `flight_boss.gd`, `flight_boss_view.gd`.
  - `the_doomsday/hazards/`: `flight_hazards.gd`, `flight_hazards_view.gd`.
  - `the_doomsday/death_egg_fall/`: `death_egg_fall_core.gd` (constantes, estado, datos de `escena.json` y fábrica de actores), `death_egg_actor.gd` (campos comunes de actor), `death_egg_fall_sim.gd`, `death_egg_fall_view.gd`.
  - `angel_island_destruction/`: escena, actores, datos, simulación, vista y shader de la cinemática.
  - `engine/simulation/objects/bosses/boss_actor.gd` (`BossActor`) y `boss_combat.gd`: base y combate común de los jefes.

### Añadir una zona

Peak Panic muestra el patrón bajo `port/levels/<zona>/`: `common/` lleva reglas y contenido compartido; `act_1/` y `act_2/` llevan contenido de cada acto, con `objects/` y `boss/` propios. Cada objeto o jefe tiene su archivo. El motor no nombra zonas: recibe reglas y fábricas por `ZoneRules`.

```
port/levels/<zona>/
├─ common/        reglas (ZoneRules), tarjeta de acto, fondo y paralaje comunes
│  └─ objects/    objetos comunes, un archivo por objeto
├─ act_1/
│  ├─ <zona>_1.gd / <zona>_1.tscn   escena y datos del acto 1
│  ├─ objects/    objetos del acto 1, un archivo por objeto
│  ├─ boss/       jefes del acto 1, un archivo por jefe; heredan de BossActor
│  ├─ scenes/     escenas propias del acto, si tiene
│  └─ <cinematica>/ transición opcional de la zona
└─ act_2/
   ├─ <zona>_2.gd / <zona>_2.tscn   escena y datos del acto 2
   ├─ objects/    objetos del acto 2, un archivo por objeto
   ├─ boss/       jefes del acto 2, un archivo por jefe; heredan de BossActor
   ├─ scenes/     escenas propias del acto, si tiene
   └─ <cinematica>/ transición opcional de la zona
```

En `peak_panic_rules.gd`, `COMMON_OBJECTS`, `ACT_OBJECTS` y `BOSSES` registran scripts. Cada script declara `TRIGGER_TYPES`; las reglas los reúnen para que el cargador conserve esos disparadores. `create_objects()` y `create_bosses()` llaman `claim(inert, params[, character])`: cada clase reclama del layout sus entradas; lo que ninguna reclama permanece inerte.

Las clases de objeto heredan `ZoneObject`. Redefinen `layout_ids()`, `extra_handles()` y `visible_parts()` para declarar qué cargar y dibujar; el dibujo lee esa interfaz. Los jefes heredan `BossActor`: redefinen `layout_ids()`, `layout_parts()` y `visible_parts()` para dibujo, y emiten `sound_requested` o `sound_stopped` para audio. También pueden redefinir `preload_track()` para precargar su música.

- Archivos de `engine/simulation/player/`. El estado común es de `Player` (`player.gd`); el estado propio de cada personaje vive en su instancia de `CharacterMoves` (`characters/`); los demás módulos son funciones estáticas sobre un `Player`:
  - `player.gd` (`Player`): estado común, señales, posición, límites del nivel, orden del tick (`step()`) y API para objetos.
  - `moves/` (movimientos comunes a todos los personajes):
    - `player_ground.gd` (`PlayerGround`): andar, frenar, pendientes y avance en el suelo.
    - `player_air.gd` (`PlayerAir`): salto, aire, colisión en el aire y aterrizaje.
    - `player_roll.gd` (`PlayerRoll`): rodar, spindash y túneles de rodar.
    - `player_ramps.gd` (`PlayerRamps`): sacacorchos y rampas.
    - `player_speeds.gd` (`PlayerSpeeds`): velocidades del momento (normal, agua, zapatillas).
    - `player_substeps.gd` (`PlayerSubsteps`): reparto de un tick en subpasos.
    - `player_hang.gd` (`PlayerHang`): colgado de un Rotate Block (común a todos los personajes).
  - `terrain/`:
    - `player_terrain.gd` (`PlayerTerrain`): suelo, paredes y techo (AnglePos, CalcRoomInFront / OverHead), equilibrio y cambiadores de capa.
    - `player_surface.gd` (`PlayerSurface`): al aterrizar en ángulo de pared o techo, si la forma del terreno permite correr por él.
    - `player_sensors.gd` (`PlayerSensors`): lectura de celdas por pares y sueltas; la usa `PlayerTerrain`.
  - `status/`:
    - `player_health.gd` (`PlayerHealth`): daño, muerte, vidas y temporizadores de estado.
    - `player_water.gd` (`PlayerWater`): entrada y salida del agua, cuenta de aire y ahogo.
    - `player_look.gd` (`PlayerLook`): estado de cámara (registro de posiciones y bias de mirar arriba o abajo).
  - `characters/` (ficha y habilidades propias por personaje, una instancia por jugador):
    - `character_moves.gd` (`CharacterMoves`): base con identidad (`id`), medidas de colisión, fuerza de salto, `enum AirStep`, `enum Pose` y los ganchos del tick que la base deja vacíos.
    - `player_shield_moves.gd` (`PlayerShieldMoves`): estado y lógica de habilidades de los escudos de fuego, rayo y burbuja.
    - `sonic_moves.gd` (`SonicMoves`): ficha de Sonic; une `PlayerShieldMoves`, `SonicPeelout`, `SonicChaosDash` y `SonicWallJump`.
    - `sonic_peelout.gd` (`SonicPeelout`): carga y lanzamiento del peel-out de Sonic.
    - `sonic_chaos_dash.gd` (`SonicChaosDash`): impulso chaos dash de Sonic.
    - `sonic_wall_jump.gd` (`SonicWallJump`): agarre y salto de pared de Sonic.

### Si quieres cambiar X, está en Y

Los números viven en `physics_constants.gd`; los módulos solo tienen las reglas.

| Quiero cambiar | Está en |
|---|---|
| Salto, control en el aire, aterrizaje | `PlayerAir` |
| Aceleración, frenado, fricción | `PlayerGround` (la regla) y `PlayerSpeeds` (qué valor toca) |
| Rodar, spindash, túneles | `PlayerRoll` |
| Agarre de Rotate Block | `PlayerHang` |
| Peel-out, chaos dash, salto de pared (Sonic) | `SonicMoves` (`SonicPeelout`, `SonicChaosDash`, `SonicWallJump`) |
| Habilidades de escudo | `PlayerShieldMoves` (instanciado desde `SonicMoves`) |
| Choque con paredes en el suelo | `PlayerTerrain` |
| Agua y aire | `PlayerWater` |
| Sensores | `PlayerTerrain` y `PlayerSensors` |
| Cámara (mirar arriba o abajo, registro de posiciones) | `PlayerLook` |
| Sacacorchos y rampas | `PlayerRamps` |
| Daño, muerte, vidas | `PlayerHealth` |

Dependencias (`A → B`: A llama a B). Todos leen y escriben el estado de `Player` y usan `physics_constants.gd`.

```
Player            → PlayerGround, PlayerAir, PlayerRoll, PlayerRamps, PlayerHang,
                    PlayerTerrain, PlayerWater, PlayerLook, PlayerHealth,
                    PlayerSensors, CharacterMoves (SonicMoves por defecto)
PlayerGround      → PlayerAir, PlayerRoll, PlayerRamps, PlayerTerrain, PlayerLook,
                    PlayerSpeeds, PlayerSubsteps, PlayerSensors, CharacterMoves
PlayerAir         → PlayerTerrain, PlayerSurface, PlayerLook, PlayerSpeeds,
                    PlayerSubsteps, CharacterMoves
PlayerRoll        → PlayerGround, PlayerAir, PlayerRamps, PlayerTerrain, PlayerLook,
                    CharacterMoves
PlayerRamps       → PlayerGround, PlayerAir, PlayerRoll, PlayerLook
PlayerTerrain     → PlayerSensors, CharacterMoves
PlayerSurface     → PlayerTerrain
PlayerHealth      → PlayerAir, PlayerLook
PlayerWater       → PlayerHealth
PlayerShieldMoves → PlayerHealth, PlayerWater
SonicMoves        → CharacterMoves (hereda), PlayerShieldMoves, SonicPeelout,
                    SonicChaosDash, SonicWallJump
SonicPeelout      → PlayerLook, PlayerTerrain
SonicChaosDash    → PlayerGround
SonicWallJump     → PlayerTerrain, PlayerAir, PlayerLook
```

Ciclos que quedan (cada movimiento entra en otro y ese reutiliza el avance del primero): `Ground ↔ Roll`, `Ground ↔ Ramps` y `Roll ↔ Ramps`.

### Añadir un personaje

- Crea una ficha en `port/engine/simulation/player/characters/` que herede de `CharacterMoves` (una instancia por jugador; nunca estado estático).
- Usa los puntos de `CharacterMoves` sin meter lógica propia de un personaje en `Player` ni en `moves/`: `ground_action()`, `air_begin()`, `air_action()`, `land()`, `rebound_before_move()`, `rebound_after_move()`, `speed_after_move()`, `cancel_lost_states()`, `cancel_charge()`, `cancel()`, `reset()`, `shield_move()`, `is_boosting()`, `pose()`, `pose_ticks()`, `wall_side()` y `wall_gap()`.
- Fija en `_init()` los datos que salen de `physics_constants.gd`: `id` (`C.CHARACTER_*`), radios de colisión (`width_radius`, `height_radius`, `roll_width_radius`, `roll_height_radius`) y fuerzas de salto (`jump_force`, `uw_jump_force`).
- Pide su animación al dibujo exponiendo `pose()` (valores de `CharacterMoves.Pose`) y `pose_ticks()`, que lee `presentation/player/player_animator.gd` (y `player_effects.gd`). Si hace falta una pose nueva, se añade al `enum Pose` de `CharacterMoves`.
- Fichas de referencia con medidas y habilidades verificadas: [Knuckles](personajes/knuckles.md) y [Tails](personajes/tails.md).

## Gasto por cuadro

- El dibujo está limitado a 60 (`application/run/max_fps`): la simulación va a 60 ticks sin interpolación y dibujar más repite la imagen.
- Con la capa HD (`presentation/screen/hd_layer.gd`) activa, **solo ella se presenta en pantalla**: la raíz sigue dibujando a su textura, que la capa copia. Con dos viewports enganchados, Compatibility intercambia búferes dos veces por cuadro (30 fps con vsync a 60 Hz y un cuadro sin controles). No enganchar otro viewport a la pantalla.
- Lo quieto no se reenvía: `HdLayer.Mirror` solo rehace sus comandos cuando cambia lo que se ve, y los menús y el HUD solo redibujan al cambiar algo (salvo sus animaciones: cinta y brillo táctiles).
- Medir: `engine/debug/medir_rendimiento.gd -- <1|2|3> [--cuadros]`. En el teléfono: activar el contador de FPS (debe marcar 60 en cada acto, con los controles a la vista) y comparar el consumo y la temperatura en el perfilador de Android, sin grabar la pantalla.

## La suite de pruebas

`tests/correr_pruebas.ps1` reparte la suite en trabajos que corren a la vez:

- Godot en cuatro partes fijas (`port/tests/reparto.gd`), cada una con su `user://`. Una prueba no puede depender de lo que dejó otro archivo.
- Python, un proceso por archivo `test_*.py`. Las pruebas que generan lo mismo dos veces lanzan cada generación en su proceso (`tests/procesos.py`).
- Un trabajo arranca cuando queda memoria para él, así que con otras suites en marcha tarda más, pero corre lo mismo.

Si un archivo de prueba de Godot pasa a ser lento, se anota su peso en `reparto.gd`; solo afecta al tiempo.

## Excepciones por corregir

Las medidas y la lista completa de excepciones están en `port/engine/tests/test_arquitectura.gd`, que solo permite que encojan.

| Dónde | Qué pasa | Arreglo previsto |
|---|---|---|
| `simulation/level/level.gd`, `PLAYER_SCENE` | La simulación carga la escena del jugador, que trae el animador | Que quien monta el nivel le entregue la escena |
| `presentation/level/level_parallax.gd` | Queda el estado `ff2_group_209_active`, con nombre de Final Fall | Que la zona lo entregue, como el resto de su perfil |
| `simulation/level/` y `simulation/objects/` | Se conocen entre sí | Aceptado por ahora: los objetos necesitan el nivel para actuar |
