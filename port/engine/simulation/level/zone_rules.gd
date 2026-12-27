class_name ZoneRules
extends RefCounted
## Reglas y datos propios de una zona/acto para la simulación (A65).
##
## Valores neutros por defecto: sin asignar reglas de zona, el nivel carga en
## (0, 0), el acto es 1, los disparadores bg_* no cambian el fondo y el secreto
## no pide sonido. Cada zona entrega sus reglas desde port/levels/<zona>/.
## No conoce el dibujo.

## Carpeta de datos de la zona (A315). Dentro van collision_file, layout_file,
## images/ (con manifest.json) y, opcionales, animations.json y audio.json.
## "" = zona sin datos en disco (mapas armados a mano).
var assets_dir := ""
var layout_file := "layout.json"
var collision_file := "collision.json"
## Lo que la zona tiene (A315). Sin agua declarada, el nivel carga seco aunque
## water.json no traiga su frame.
var has_water := true
var has_hud := true
## Reloj del acto: sin él no avanza ni se muestra.
var has_time := true
var has_act_card := true
## El reloj mata al llegar a su tope.
var has_time_over := true
## Sala cerrada, sin salida de acto: nadie pasa de los bordes de la vista.
var confines_players := false
## La zona no trae perfil de fondo propio: sus piezas solo hacen parallax.
var plain_parallax := false
## Número de acto dentro de la zona (p. ej. 1 o 2; parte de la clave de anillos
## gigantes en SaveState).
var act := 1
## Punto de inicio del jugador en píxeles.
var start_position := Vector2i.ZERO
## Inicio propio de algún personaje (C.CHARACTER_* ->
## {position: Vector2i, facing_left: bool}); los demás usan start_position.
var character_starts := {}
## Orden de evaluación de los tipos de disparador bg_* dentro de cada tick.
var bg_order: Array[String] = []
## Estado de fondo asignado por cada tipo bg_* (trigger_type -> int).
var bg_states := {}
## Muestra de audio pedida al descubrir el secreto de zona por primera vez.
var secret_sound := ""
## Rueda de agarres: desde este estado de fondo el bloque central es el de
## interior; NO_INSIDE = sin interior, siempre el de exterior (A190).
const NO_INSIDE := -1
var wheel_block_inside_from := NO_INSIDE
## Música principal del acto (nombre de Fusion; "" = sin música) y volumen (0..100).
var music_track := ""
var music_volume := 100
## Música durante la escena inicial del acto (opcional; "" = empieza directo con music_track).
var intro_music_track := ""
var intro_music_volume := 100
## Pista breve de transición al terminar la escena inicial (1 vez; "" = pasa directo a music_track).
var intro_transition_track := ""
var intro_transition_volume := 100
## Disparadores del layout que solo evalúan los jefes o reglas del acto: el
## cargador los guarda además de LevelTriggers.SUPPORTED_TYPES.
var trigger_types: Array[String] = []
## Nombres de objeto del layout que se conservan aunque su punto esté fuera del
## mapa (por ejemplo, si su caja sobresale y entra en él).
var keep_outside_map: Array[String] = []
## Objetos del layout (id) que van detrás del decorado de su capa (A344).
var behind_scenery: Array[int] = []
## Objetos del layout mal puestos en el original: id -> Vector2i con el punto
## nuevo, o null para quitarlo. Quita postes (checkpoint) y mueve anillos
## gigantes y disparadores con hotspot (0, 0). Para mover uno que esté fuera del
## mapa, su nombre va además en keep_outside_map.
var layout_fixes := {}


## Aplica layout_fixes a lo que el cargador acaba de crear.
func apply_layout_fixes(res: ObjectLoader.Result) -> void:
	res.lamp_posts = res.lamp_posts.filter(func(lamp: LampPost) -> bool:
		return not (layout_fixes.has(lamp.id) and layout_fixes[lamp.id] == null))
	for ring: GiantRing in res.giant_rings:
		if layout_fixes.has(ring.id):
			var to: Vector2i = layout_fixes[ring.id]
			ring.rect.position += to - Vector2i(ring.x, ring.y)
			ring.x = to.x
			ring.y = to.y
			ring.spawn_x = to.x
			ring.spawn_y = to.y
	for trigger: LevelTriggers.Trigger in res.triggers:
		if layout_fixes.has(trigger.id):
			trigger.rect.position = layout_fixes[trigger.id]


func layout_path() -> String:
	return assets_dir.path_join(layout_file)


func collision_path() -> String:
	return assets_dir.path_join(collision_file)


## Carpeta de datos a la que pertenece un layout: la suya o, si va dentro de
## layout/, la de encima.
static func assets_dir_of(layout: String) -> String:
	var dir := layout.get_base_dir()
	return dir.get_base_dir() if dir.get_file() == "layout" else dir


static func images_dir_of(dir: String) -> String:
	return dir.path_join("images")


static func manifest_of(dir: String) -> String:
	return images_dir_of(dir).path_join("manifest.json")


## Punto de inicio (y de reaparición sin poste) del personaje.
func start_for(character: int) -> Vector2i:
	return (character_starts.get(character, {}) as Dictionary).get("position", start_position)


## Hacia dónde mira el personaje al empezar; fallback = lo que declara la escena.
func facing_left_for(character: int, fallback: bool) -> bool:
	return (character_starts.get(character, {}) as Dictionary).get("facing_left", fallback)


## Jefes propios del acto (BossActor), en el orden en que se avanzan y se
## dibujan; vacío si no tiene. `inert` es lo que el cargador no instanció
## ({id, object, kind, x, y}): las entradas que pasan a ser de un jefe se quitan
## de la lista. `params`: id -> params del layout de esas entradas. `character`:
## C.CHARACTER_* del nivel (hay jefes que no salen para todos).
func create_bosses(_inert: Array, _params: Dictionary,
		_character := PhysicsConstants.CHARACTER_SONIC) -> Array:
	return []


## Objetos propios de la zona (ZoneObject), en el orden en que se avanzan y se
## dibujan. Como create_bosses(), quita de `inert` las entradas que pasan a mover.
func create_objects(_inert: Array, _params: Dictionary) -> Array:
	return []


## Plataforma de la arena del jefe (platform boss_platform del layout) con su
## centro, o null si el acto no la implementa.
func create_arena_platform(_id: int, _object_name: String, _cx: int, _cy: int) -> LevelObject:
	return null


## Escenas propias del acto, o null. Como create_bosses(), quita de `inert` las
## entradas que pasan a mover. Es un RefCounted con:
##   step(level, players, view_rect), on_player_respawn(player, level),
##   on_player_removed(player) y reset();
##   señales sound_requested(sample), effect_requested(name, pos),
##   shake_requested(ticks) y background_requested(state);
##   layout_ids(), extra_handles() y visible_parts() ->
##   [{key, id, handle, layer, x, y, anim, direction}] de atrás hacia delante.
func create_scenes(_inert: Array) -> RefCounted:
	return null


## Estado de fondo que asigna un disparador bg_*, o -1 si el tipo no aplica.
func bg_state_for(trigger_type: String) -> int:
	return int(bg_states.get(trigger_type, -1))


## Estado de fondo inicial según el jugador al empezar el acto o reaparecer,
## o -1 si no hay regla especial.
func initial_bg_for(_p: Player) -> int:
	return -1


## Regla de fondo por tick según el jugador y los ticks transcurridos desde la
## carga o el último respawn (p. ej. checkpoint), o -1 si no aplica.
func checkpoint_bg_for(_p: Player, _elapsed_ticks: int) -> int:
	return -1


## true mientras la escena inicial de música del acto siga activa.
func is_intro_music_active(_level: Node) -> bool:
	return false


## true si la escena inicial se saltó (punto de control): sin pista de transición.
func skips_intro_transition(_level: Node) -> bool:
	return false
