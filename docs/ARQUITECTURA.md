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
├─ levels/                    una carpeta por zona, con todo lo que es solo de esa zona; en la raíz, lo común: la sesión (`LevelSession`) y el montaje de un acto con terreno (`act_scene.gd`, cada acto solo declara sus datos)
│  ├─ the_doomsday/           escena, tarjeta y datos del nivel de vuelo
│  └─ final_fall/             escenas de sus actos (sus datos), reglas y tarjeta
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
   │  ├─ level/               ciclo del nivel, reglas de zona (`ZoneRules`), disparadores, guardado, caché de datos estáticos (`LevelDataCache`) y fin de acto
   │  ├─ flight/              simulación de niveles de vuelo sin terreno (`FlightPlayer`, `FlightLevel`, `FlightHazards`, `FlightBoss`)
   │  ├─ water/
   │  └─ camera/              decide qué se ve y a qué objetos afecta
   ├─ presentation/           cómo se ve; lee la simulación, nunca la modifica
   │  ├─ player/              escena, animaciones y efectos del jugador
   │  ├─ level/               objetos, efectos, decorado, fondo, montaje repartido tras la tarjeta (`ActLoader`, también para el vuelo; a un nivel o cinemática se entra por `levels/shared/level_gate.gd`, que carga en hilo y nunca cambia de escena antes de tenerlo todo; con `prepare_ahead()` carga mientras se juega la cinemática que sigue, con las imágenes y sonidos que ella declara en `prewarm_paths()`), montaje repartido de las cinemáticas tras una cubierta lisa (`CutsceneMount`: el tick 0 espera a que esté todo y los sombreadores se dibujan antes) y liberación de la caché al cambiar de zona (`LevelZoneCache`; la zona es la carpeta de sus escenas)
   │  ├─ flight/              activos, fondo animado, paleta Hyper, vista de peligros/efectos, jefe y jugador en vuelo (`FlightSceneAssets`, `FlightBackdrop`, `HyperPalette`, `FlightHazardsView`, `FlightBossView`, `FlightPlayerView`)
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
- Cada zona tiene su carpeta en `levels/`: escenas, posiciones de inicio, tablas de fondo y reglas que solo valen ahí. El motor no nombra zonas: la zona le entrega sus datos. Un objeto o mecánica que usan varias zonas va en `engine/`.
- Archivos con responsabilidad propia dentro de esas carpetas:
  - `levels/final_fall/act_2/scenes/act2_scene_common.gd`: lo común de las escenas del Acto 2 (señales a la vista, escala entera, caja del jugador, freno y bloqueo de control).
  - `levels/final_fall/act_2/scenes/act2_scene_eggman.gd`: escena de la persecución de Eggman.
  - `levels/final_fall/act_2/scenes/act2_scene_fang.gd`: escena de Fang y la bomba.
  - `levels/final_fall/act_2/scenes/act2_scene_metal.gd`: escena de Metal Sonic y las esmeraldas.
  - `levels/the_doomsday/death_egg_fall/death_egg_fall_core.gd`: núcleo de la cinemática Death Egg Fall (constantes, estado de los actores, datos de `escena.json` y fábrica de actores).
  - `levels/the_doomsday/death_egg_fall/death_egg_actor.gd`: actor de la cinemática Death Egg Fall, con los campos comunes de cada actor.
  - `engine/simulation/objects/bosses/boss_actor.gd`: base común de los jefes (`BossActor`).
- Archivos de `engine/simulation/player/`. El estado es de `Player`; los demás módulos son funciones estáticas sobre un jugador:
  - `player.gd` (`Player`): estado, señales, posición, límites del nivel, orden del tick y API para objetos.
  - `player_ground.gd` (`PlayerGround`): andar, frenar, pendientes y avance en el suelo.
  - `player_air.gd` (`PlayerAir`): salto, aire, colisión en el aire y aterrizaje.
  - `player_speeds.gd` (`PlayerSpeeds`): velocidades del momento (normal, agua, zapatillas).
  - `player_substeps.gd` (`PlayerSubsteps`): reparto de un tick en subpasos.
  - `player_roll.gd` (`PlayerRoll`): rodar, spindash y túneles de rodar.
  - `player_abilities.gd` (`PlayerAbilities`): lo que solo hace Sonic (peel-out, salto de pared, agarre, chaos dash).
  - `player_terrain.gd` (`PlayerTerrain`): suelo, paredes y techo (AnglePos, CalcRoomInFront / OverHead), equilibrio y cambiadores de capa.
  - `player_surface.gd` (`PlayerSurface`): al aterrizar en ángulo de pared o techo, si la forma del terreno permite correr por él.
  - `player_sensors.gd` (`PlayerSensors`): lectura de celdas por pares y sueltas; la usa `PlayerTerrain`.
  - `player_water.gd` (`PlayerWater`): entrada y salida del agua, cuenta de aire y ahogo.
  - `player_look.gd` (`PlayerLook`): estado de cámara (registro de posiciones y bias de mirar arriba o abajo).
  - `player_ramps.gd` (`PlayerRamps`): sacacorchos y rampas.
  - `player_shield_moves.gd` (`PlayerShieldMoves`): habilidades de los escudos.
  - `player_health.gd` (`PlayerHealth`): daño, muerte, vidas y temporizadores de estado.

### Si quieres cambiar X, está en Y

Los números viven en `physics_constants.gd`; los módulos solo tienen las reglas.

| Quiero cambiar | Está en |
|---|---|
| Salto, control en el aire, aterrizaje | `PlayerAir` |
| Aceleración, frenado, fricción | `PlayerGround` (la regla) y `PlayerSpeeds` (qué valor toca) |
| Rodar, spindash, túneles | `PlayerRoll` |
| Pared (salto de pared), peel-out, chaos dash, agarre | `PlayerAbilities` |
| Choque con paredes en el suelo | `PlayerTerrain` |
| Agua y aire | `PlayerWater` |
| Sensores | `PlayerTerrain` y `PlayerSensors` |
| Cámara (mirar arriba o abajo, registro de posiciones) | `PlayerLook` |
| Sacacorchos y rampas | `PlayerRamps` |
| Habilidades de escudo | `PlayerShieldMoves` |
| Daño, muerte, vidas | `PlayerHealth` |

Dependencias (`A → B`: A llama a B). Todos leen y escriben el estado de `Player` y usan `physics_constants.gd`.

```
Player          → PlayerGround, PlayerAir, PlayerRoll, PlayerAbilities, PlayerRamps,
                  PlayerTerrain, PlayerWater, PlayerLook, PlayerShieldMoves, PlayerHealth
PlayerGround    → PlayerAir, PlayerRoll, PlayerAbilities, PlayerRamps, PlayerTerrain,
                  PlayerLook, PlayerSpeeds, PlayerSubsteps
PlayerAir       → PlayerAbilities, PlayerTerrain, PlayerLook, PlayerShieldMoves,
                  PlayerSpeeds, PlayerSubsteps
PlayerRoll      → PlayerGround, PlayerAir, PlayerRamps, PlayerAbilities, PlayerTerrain
PlayerRamps     → PlayerGround, PlayerAir, PlayerRoll, PlayerLook
PlayerAbilities → PlayerGround, PlayerAir, PlayerTerrain, PlayerLook, PlayerShieldMoves
PlayerHealth    → PlayerAir, PlayerLook
PlayerTerrain   → PlayerSensors
```

Ciclos que quedan (cada movimiento entra en otro y ese reutiliza el avance del primero): Ground ↔ Roll, Ground ↔ Ramps, Ground ↔ Abilities, Air ↔ Abilities y Roll ↔ Ramps.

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
