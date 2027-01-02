class_name Level
extends Node2D
## Escena de nivel (A5): mapa de colisión, agua, jugadores y cámara, avanzados
## en UN tick fijo por frame de física (regla 8).
##
## Orden del tick (s2.asm Level_MainLoop, L5120):
##   1. WaterLevel.update(players)   <- WaterEffects / DynamicWater (L5309)
##   2. step() de cada jugador, en el orden de players
##                                    <- RunObjects (Obj01_Control, L36291)
##      y, justo después de cada jugador (A6):
##      a. Ring.touch_rings(p, rings)  <- Touch_Rings (L32000), que S2 llama
##                                       desde Obj01_Control tras el modo
##      b. LayerSwitcher.apply_all(p)  <- eventos #514-#517 del original
##      a2. TouchResponse.run(p, ...)  <- resto de TouchResponse (A7):
##                                       monitores y anillos perdidos
##   3. step() de cada resorte, en orden de id (A6). Cada uno recorre a los
##      jugadores en el orden de players  <- RunObjects: los objetos del nivel
##                                       van después de los slots de jugador
##      Luego (A7) pinchos y monitores, en orden de id y cada uno con su
##      MarkObjGone (cámara del nivel, la del tick anterior), y los anillos
##      perdidos (Obj37) con ChangeRingFrame al final.
##      A11: tras los monitores, las plataformas (`platforms`, cada una con
##      MarkObjGone; el ciclo de MovingBlock corre siempre).
##      A9: tras las plataformas, los badniks (cada uno con MarkObjGone), sus
##      proyectiles, el reloj del acto (_step_act_times, G202 #1860; corre
##      también sin layout) y luego los Lamp Posts (G210 #1926/#1927);
##      TouchResponse (2a2) también recorre badniks y proyectiles.
##      A19b: tras los Lamp Posts, los anillos gigantes (G211).
##   4. sync_position() de cada jugador (los objetos pueden moverlo)
##   4b. (A7) reaparición de los jugadores con Obj01_Gone terminado
##   5. cámara                        <- DeformBgLayer (L15142: ScrollHoriz,
##                                       ScrollVerti)
## Los pasos 2a, 2a2, 2b, 3 y 4 solo cambian algo si el nivel tiene layout.
## MarkObjGone usa SIEMPRE la cámara del nivel, que sigue a un solo target
## (el primer jugador): con varios jugadores, un objeto lejos de la cámara
## se descarga aunque otro jugador esté al lado (como Tails en S2 1P).
## Los jugadores agregados con add_player() tienen driven_by_level = true:
## su _physics_process no hace nada y solo los avanza este tick (sin doble
## paso). Fuera de un nivel, el jugador se sigue avanzando solo.
##
## Sin autoload ni singleton (regla 6c): cada Level es una instancia y puede
## tener varios jugadores.
##
## Encima del mapa (y < 0) y fuera de él el mapa de colisión devuelve celda
## vacía (LevelCollisionMap.get_cell -> null): el jugador cae libre hasta
## entrar en el mapa. S2 (Find_Tile, L43434) envuelve la fila cada 2048 px;
## aquí no (ver entrega A5, sección 7).

## A18b: fin de cada tick(), con la cámara y tick_count ya avanzados (para lo
## que solo dibuja, como el parallax).
signal ticked
## A19b: un jugador entró en el anillo gigante del acto (1 o 2) con
## identificador ring_id (0 a 2). El jugador ya está capturado y SaveState tiene
## el anillo marcado y la vuelta. La transición (#1944-#1946) es de quien
## escuche.
signal special_stage_requested(act: int, ring_id: int)
## A271: p acaba de reaparecer (muerte o CHECKPOINT), ya recolocado. Se emite a
## mitad del tick o fuera de él.
signal player_respawned(p: Player)
## A57: un jugador recogió un anillo perdido en (x, y) (F9 #1063 deja el
## destello 'Active 24'). Los que caducan o caen fuera del mapa no lo emiten.
signal lost_ring_collected(x: int, y: int)
## Único camino del sonido (nombre de la muestra de Fusion): aquí acaban las
## señales de jugadores y objetos. Quien suena es la presentación (LevelAudio).
signal sound_requested(sample: String)
signal sound_stopped(sample: String)

const C = preload("res://engine/physics_constants.gd")
const PLAYER_SCENE := preload("res://engine/presentation/player/player.tscn")

var collision_map: LevelCollisionMap = null
## null = el acto no tiene agua.
var water_level: WaterLevel = null
var frame_index := -1
## true solo si load_level() terminó sin errores.
var loaded := false
var players: Array[Player] = []
var camera: PixelCamera = null
## Punto de inicio (parámetro del nivel; ver add_start_player()).
var start_position := Vector2i.ZERO
## C.CHARACTER_* con el que se juega el nivel: decide los objetos del layout y
## la ficha de add_player(). Se pone antes de load_level().
var character_id := C.CHARACTER_SONIC
## Objetos del layout (A6). Vacíos si no hay layout o si no cargó.
var rings: Array = []
var _ring_index := NearIndex.new()
var _gone_coarse := 0
var _gone_view_width := -1
var _gone_dirty := true
enum { GONE_SPIKES, GONE_SPIKED_RAMS, GONE_KNUX_ROCKS, GONE_MONITORS, GONE_PLATFORMS, GONE_ZONE, GONE_BADNIKS, GONE_LIST_COUNT }
var _gone_dyn: Array[PackedByteArray] = []
var switchers: Array = []
var springs: Array = []
## Pinchos (Spikes) y monitores (Monitor) del layout (A7).
var spikes: Array = []
var monitors: Array = []
## Arietes con pinchos (SpikedRam) y Knux Rocks (KnuxRock) del layout (A15).
var spiked_rams: Array = []
var knux_rocks: Array = []
## Anillos perdidos y atraídos (LevelRings, que guarda su estado y su paso).
var loose_rings := LevelRings.new()
var lost_rings: Array:
	get: return loose_rings.lost_rings
	set(value): loose_rings.lost_rings = value
var lost_ring_timer: int:
	get: return loose_rings.lost_ring_timer
	set(value): loose_rings.lost_ring_timer = value
var attracted_rings: Array:
	get: return loose_rings.attracted_rings
	set(value): loose_rings.attracted_rings = value
## Badniks (Badnik), sus proyectiles activos (BadnikProjectile) y Lamp Posts
## (LampPost) del layout (A9).
var badniks: Array = []
var projectiles: Array = []
var lamp_posts: Array = []
## A617: la estrella del bonus activa (solo una); null si no hay.
var bonus_star: BonusStar = null
## A14: fin de acto (cámara de jefe, letrero, cápsula, cuenta de bonos). null sin layout.
var act_end: ActEnd = null
## A14: plataformas de la arena del jefe (G226).
var boss_platforms: Array = []
## Jefes del acto (BossActor), en orden de tick y de dibujo. Los aportan las
## reglas de zona (ZoneRules.create_bosses).
var bosses: Array = []
## Objetos propios de la zona (ZoneObject). Los aportan sus reglas
## (ZoneRules.create_objects).
var zone_objects: Array = []
## A160: escenas que aportan las reglas de zona (ZoneRules.create_scenes; null si no hay).
var zone_scenes: RefCounted = null
## A19b: anillos gigantes del acto (GiantRing).
var giant_rings: Array = []
## A19b: estado de la partida (esmeraldas, anillos gigantes usados). Quien lleva
## la partida asigna el suyo antes del primer tick; si no, queda uno vacío.
var save_state: SaveState = SaveState.new()
## A19b: jugadores ocultos esperando la Special Stage (get_instance_id ->
## {player, control_locked, visible, invulnerable_time} de antes de entrar).
var _captured := {}
## Plataformas del layout (A11: PlatformFall, MovingBlock, CrumblingBlock).
var platforms: Array = []
## Ruedas de Rotate Block (RotateWheel, A30), una por 'Rotate Hang Position'.
## El ancla sigue además en inert_objects, como en el layout.
var wheels: Array = []
## Sacacorchos y rampas (CorkscrewRamp, A35). Los objetos siguen además en
## inert_objects, como en el layout.
var ramps: Array = []
## Túneles de rodar del acto (A191); null = no tiene.
var roll_tunnel: RollTunnel = null
## Reglas propias de la zona (A65). Quien monta el nivel asigna las de su zona
## antes de load_level(); sin asignar usa las neutras.
var zone: ZoneRules = ZoneRules.new():
	set(v):
		zone = v if v != null else ZoneRules.new()


## Animación del bloque central de la rueda de agarres: 1 (interior) desde el
## estado de fondo que declaren las reglas de la zona en
## `wheel_block_inside_from`; 0 (exterior) antes de él o sin regla (A190).
func wheel_block_anim() -> int:
	var inside_from := zone.wheel_block_inside_from
	if inside_from == ZoneRules.NO_INSIDE:
		return 0
	return 1 if triggers.background_state >= inside_from else 0


## Disparadores del layout (A16: LevelTriggers).
var triggers: LevelTriggers = LevelTriggers.new()
## Último Lamp Post de cada jugador (get_instance_id -> LampPost.Checkpoint):
## _respawn lo usa en lugar de start_position.
var checkpoints := {}
## Puntos pendientes de badniks (badnikkillpoints #2252-2263): se suman tras
## BADNIK_SCORE_DELAY ticks (32). Cada elemento: {player, points, ticks}.
var pending_scores: Array = []
## {id, object, kind, x, y} de lo que todavía no se instancia.
var inert_objects: Array = []
## kind -> objetos descartados por estar fuera del mapa.
var discarded_by_kind := {}
## true si se pidió un layout (aunque no haya cargado): los cambiadores de
## capa del mapa de colisión no se usan.
var has_layout := false
## Ruta del layout pedido ("" = sin layout).
var layout_path := ""
## Ticks avanzados. Las ruedas (A30) quedan en el ángulo del último tick hecho,
## también si el reloj se cambia a mano.
var _tick_count := 0
var tick_count: int:
	get:
		return _tick_count
	set(v):
		_tick_count = v
		for w: RotateWheel in wheels:
			w.step(maxi(v - 1, 0))
## Tarjeta de acto encima (A513): el nivel corre, pero nada hiere al jugador,
## no pierde aire y su reloj no avanza.
var presenting := false
## Semilla del generador pseudoaleatorio del nivel (determinista para replays).
var rng_seed := C.LEVEL_DEFAULT_RNG_SEED:
	set(v):
		rng_seed = v
		if _rng != null:
			_rng.seed = v
var _rng: RandomNumberGenerator = null
## Tamaño de pantalla forzado para la cámara (pruebas headless, donde el
## nivel puede no estar aún en el árbol). (0, 0) = tamaño del viewport.
var screen_size_override := Vector2i.ZERO:
	set(v):
		screen_size_override = v
		if camera != null:
			camera.screen_size_override = v
			_refresh_limits()


func _init() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = rng_seed
	triggers.sound_requested.connect(sound_requested.emit)


## Lleva a sound_requested el sonido de los objetos con señal propia. La cápsula
## y el cartel ya emiten por act_end.
func _wire_sound_sources() -> void:
	var sources: Array = [act_end, zone_scenes]
	sources.append_array(bosses)
	sources.append_array(knux_rocks)
	sources.append_array(giant_rings)
	for source: Object in sources:
		if source != null and not source.is_connected("sound_requested", sound_requested.emit):
			source.connect("sound_requested", sound_requested.emit)
		if source != null and source.has_signal("sound_stopped") \
				and not source.is_connected("sound_stopped", sound_stopped.emit):
			source.connect("sound_stopped", sound_stopped.emit)


func _ready() -> void:
	_ensure_camera()
	# Si se cargó antes de entrar al árbol, el tamaño de pantalla ya se puede
	# leer: rehacer límites de cámara y jugadores.
	_refresh_limits()


func _physics_process(_delta: float) -> void:
	if loaded:
		tick()


## Carga mapa y agua. Ante cualquier error: push_error, loaded = false, sin
## mapa ni agua (no se carga un nivel a medias). Devuelve loaded.
## p_layout_path (A6, opcional): layout de objetos. Si falla (archivo,
## schema_version, clave), push_error y el nivel queda cargado SIN objetos.
func load_level(collision_path: String, water_path: String, p_frame_index: int, start := Vector2i.ZERO, p_layout_path := "") -> bool:
	loaded = false
	collision_map = null
	water_level = null
	frame_index = p_frame_index
	start_position = start
	_clear_objects()
	layout_path = p_layout_path
	has_layout = p_layout_path != ""
	var m := LevelDataCache.get_collision_map(collision_path)
	if m == null:
		push_error("Level.load_level: no cargó el mapa %s" % collision_path)
		return false
	# A315: una zona que se declara sin agua ni la busca.
	var wr := WaterLevel.load_for_level(p_frame_index, water_path) if zone.has_water \
			else [true, null]
	if not wr[0]:
		push_error("Level.load_level: no cargó el agua del frame %d (%s)" % [p_frame_index, water_path])
		return false
	collision_map = m
	water_level = wr[1]
	if has_layout:
		_load_objects(p_layout_path)
	_ensure_camera()
	loaded = true
	_refresh_limits()
	queue_redraw()
	return true


## Carga un nivel desde un mapa ya construido en memoria (pruebas y niveles
## generados; sin archivos). water puede ser null. Sin objetos: se asignan con
## set_objects(). Devuelve loaded.
func load_map(map: LevelCollisionMap, water: WaterLevel = null, p_frame_index := -1, start := Vector2i.ZERO) -> bool:
	loaded = false
	_clear_objects()
	layout_path = ""
	has_layout = false
	if map == null:
		push_error("Level.load_map: mapa null")
		collision_map = null
		water_level = null
		return false
	collision_map = map
	water_level = water
	frame_index = p_frame_index
	start_position = start
	_ensure_camera()
	loaded = true
	_refresh_limits()
	queue_redraw()
	return true


## Asigna objetos a mano (como si vinieran de un layout). Activa el tick de
## objetos y apaga los cambiadores de capa del mapa en los jugadores.
func set_objects(p_rings: Array, p_switchers: Array, p_springs: Array, p_spikes: Array = [], p_monitors: Array = [],
		p_badniks: Array = [], p_lamp_posts: Array = [], p_platforms: Array = [],
		p_spiked_rams: Array = [], p_knux_rocks: Array = [], p_triggers: Array = [], p_giant_rings: Array = []) -> void:
	rings = p_rings
	_ring_index.build(rings)
	_gone_dirty = true
	_gone_dyn.clear()
	switchers = p_switchers
	springs = p_springs
	spikes = p_spikes
	monitors = p_monitors
	badniks = p_badniks
	lamp_posts = p_lamp_posts
	platforms = p_platforms
	spiked_rams = p_spiked_rams
	knux_rocks = p_knux_rocks
	triggers.setup(p_triggers, zone)
	release_captured_players()
	giant_rings = p_giant_rings
	_clear_wheels()
	_clear_ramps()
	_wire_sound_sources()
	projectiles = []
	loose_rings.clear_attracted()
	checkpoints = {}
	pending_scores = []
	if _rng != null:
		_rng.seed = rng_seed
	has_layout = true
	for p in players:
		p.use_map_switchers = false
		p.act_time = 0
		p.time_over = false


## Crea un jugador (player.tscn), le asigna mapa, agua, capa A y límites, y
## lo coloca en (x, y) píxeles. El primero pasa a ser el target de la cámara
## (que se coloca como LevelSizeLoad). Devuelve null si el nivel no cargó.
## who: C.CHARACTER_* de este jugador; -1 = el del nivel (character_id).
func add_player(input_source: InputSource, x: int, y: int, who := -1) -> Player:
	if not loaded:
		push_error("Level.add_player: el nivel no está cargado")
		return null
	var p: Player = PLAYER_SCENE.instantiate()
	p.character = CharacterFactory.create(character_id if who < 0 else who)
	p.input_source = input_source
	p.collision_map = collision_map
	p.water_level = water_level
	p.collision_layer_index = LevelCollisionMap.Layer.A
	p.driven_by_level = true
	p.wall_edge_query = touches_camera_edge
	p.ramp_query = find_ramp_entry
	p.use_map_switchers = not has_layout
	p.sound_requested.connect(sound_requested.emit)
	p.sound_stopped.connect(sound_stopped.emit)
	_apply_bounds(p)
	p.set_pixel_position(x, y)
	add_child(p)
	players.append(p)
	if camera.target == null or not is_instance_valid(camera.target):
		camera.set_target(p)
		camera.reset_to_target()
	_gone_dirty = true
	return p


## ¿El rectángulo (píxeles) toca el borde izquierdo o derecho de los límites de
## cámara? Allí no se permite pegarse a la pared (#595/#596, "Active 27"). Es la
## consulta que usa el jugador (Player.wall_edge_query).
func touches_camera_edge(rect: Rect2i) -> bool:
	if camera == null:
		return false
	var right_edge := camera.max_x + camera.screen_size().x
	return rect.position.x <= camera.min_x or rect.end.x >= right_edge


## Entrada a un sacacorchos o rampa (A35). Es la consulta que usa el jugador
## (Player.ramp_query).
func find_ramp_entry(p: Player) -> Array:
	return CorkscrewRamp.find_entry(p, ramps)


## Cambia el agua del nivel (null = sin agua) y la de todos sus jugadores.
func set_water(w: WaterLevel) -> void:
	water_level = w
	for p in players:
		p.water_level = w


## add_player() en el punto de inicio del nivel (start_position), medido para la
## altura de Sonic: los demás bajan lo que les falte para pisar el mismo suelo.
func add_start_player(input_source: InputSource) -> Player:
	var p := add_player(input_source, start_position.x, start_position.y)
	if p != null:
		var pos := _start_for(p)
		p.set_pixel_position(pos.x, pos.y)
		triggers.start_background(p)
		ZoneObject.announce_placed(zone_objects, self, p)
	return p


func _start_for(p: Player) -> Vector2i:
	return start_position + Vector2i(0, C.SONIC_HEIGHT_RADIUS - p.character.height_radius)


## Quita un jugador del nivel (vuelve a avanzarse solo si sigue en el árbol).
func remove_player(p: Player) -> void:
	release_captured_player(p)
	triggers.on_player_removed(p)
	if zone_scenes != null:
		zone_scenes.call("on_player_removed", p)
	for boss: BossActor in bosses:
		boss.on_player_removed(p)
	players.erase(p)
	p.release_hang()
	if p.sound_requested.is_connected(sound_requested.emit):
		p.sound_requested.disconnect(sound_requested.emit)
		p.sound_stopped.disconnect(sound_stopped.emit)
	p.driven_by_level = false
	p.death_view_bottom = -1
	p.wall_edge_query = Callable()
	p.ramp = null
	p.ramp_query = Callable()


## Un tick fijo del nivel (ver orden en la cabecera).
func tick() -> void:
	if water_level != null:
		water_level.update(players)
	# A30: las ruedas giran antes que los jugadores, haya o no alguno colgado.
	for w: RotateWheel in wheels:
		w.step(tick_count)
	_sync_boss_bounds()
	for p in players:
		if is_captured(p):
			# G99 #820 (M = 48): quieto; no se avanza ni toca objetos.
			_freeze(p)
			continue
		_step_player(p)
		if has_layout:
			RotateWheel.update_player(p, wheels)
			HangBar.update_player(p)
			if roll_tunnel != null:
				roll_tunnel.update_player(p)
			if _ring_index.size() != rings.size():
				_ring_index.build(rings)
			Ring.touch_rings_indexed(p, _ring_index)
			loose_rings.attract(self, p)
			TouchResponse.run(p, monitors, lost_rings, badniks, projectiles, self)
			LayerSwitcher.apply_all(p, switchers)
	if has_layout:
		var view_width := camera.screen_size().x
		# A30b: a quien cuelga, sólidos y resortes no le alteran el estado.
		var all_players := players
		var free_players := all_players
		for p: Player in all_players:
			if p.is_hanging():
				free_players = all_players.filter(func(pl: Player) -> bool: return not pl.is_hanging())
				break
		players = free_players
		var run_static := _compute_gone_needed(view_width)
		for s: Spring in springs:
			s.step(self)
		_step_gone_list(GONE_SPIKES, spikes, view_width, run_static)
		_step_gone_list(GONE_SPIKED_RAMS, spiked_rams, view_width, run_static)
		_step_gone_list(GONE_KNUX_ROCKS, knux_rocks, view_width, run_static)
		_step_gone_list(GONE_MONITORS, monitors, view_width, run_static)
		_step_gone_list(GONE_PLATFORMS, platforms, view_width, run_static)
		_step_gone_list(GONE_ZONE, zone_objects, view_width, run_static)
		players = all_players
		_step_gone_list(GONE_BADNIKS, badniks, view_width, run_static)
		_step_projectiles()
		players = free_players
		for bp: LevelObject in boss_platforms:
			bp.step(self)
		players = all_players
		_step_bosses(true)
	# G202 (#1860) corre antes que G210 (#1926/#1927, Lamp Post) para que
	# cp.time guarde el act_time ya incrementado de este mismo tick; también
	# corre cuando not has_layout.
	_step_act_times()
	if has_layout:
		for lp: LampPost in lamp_posts:
			lp.step(self)
		GiantRing.step_all(self, giant_rings)
		_step_bosses(false)
		if zone_scenes != null:
			zone_scenes.call("step", self, players,
				Rect2i(Vector2i(camera.cam_x, camera.view_y()), camera.screen_size()))
		if act_end != null:
			act_end.step(self)
		_step_pending_scores()
		loose_rings.step_attracted(self)
		loose_rings.step_lost(self)
		triggers.step(self)
		for p in players:
			p.sync_position()
	for p in players:
		if PlayerHealth.needs_respawn(p):
			_respawn(p)
	_sync_boss_bounds()
	camera.tick()
	_tick_count += 1
	ticked.emit()


## Avanza, en su orden, los jefes de esta fase del tick (BossActor.steps_early).
func _step_bosses(early: bool) -> void:
	for boss: BossActor in bosses:
		if boss.steps_early() == early:
			boss.step(self)


## A19b (#1943): oculta a p, le quita el control y deja de avanzarlo, sin
## destruirlo, y pide la Special Stage. Mientras está capturado es invulnerable
## y su reloj de acto no corre. Se deshace con release_captured_player(s),
## remove_player() o al cargar otro nivel.
func capture_for_special_stage(p: Player, act: int, ring_id: int) -> void:
	capture_player(p)
	special_stage_requested.emit(act, ring_id)


## La captura sin pedir Special Stage: la usa también la estrella del bonus.
func capture_player(p: Player) -> void:
	if not is_captured(p):
		_captured[p.get_instance_id()] = {"player": p, "control_locked": p.control_locked,
			"visible": p.visible, "invulnerable_time": p.invulnerable_time}
		p.control_locked = true
		p.visible = false
		p.invulnerable_time = C.GIANT_RING_CAPTURE_INVULNERABLE
		p.release_hang()
		p.ramp = null
		_freeze(p)


func is_captured(p: Player) -> bool:
	return _captured.has(p.get_instance_id())


## A274: true si alguien atiende special_stage_requested.
func special_stages_available() -> bool:
	return special_stage_requested.has_connections()


## true mientras haya una Special Stage pedida sin atender.
func has_captured_players() -> bool:
	return not _captured.is_empty()


## Devuelve al jugador como estaba antes de entrar en el anillo (quieto).
func release_captured_player(p: Player) -> void:
	if p == null or not is_captured(p):
		return
	var before: Dictionary = _captured[p.get_instance_id()]
	p.control_locked = before["control_locked"]
	p.visible = before["visible"]
	p.invulnerable_time = before["invulnerable_time"]
	_captured.erase(p.get_instance_id())


func release_captured_players() -> void:
	for entry: Dictionary in _captured.values():
		if is_instance_valid(entry["player"]):
			release_captured_player(entry["player"])
	_captured = {}


## A275: solo quien sigue la cámara muere al salir de la vista.
func _step_player(p: Player) -> void:
	p.death_view_bottom = camera.view_y() + camera.screen_size().y if camera.target == p else -1
	# Borde superior de la vista: techo del vuelo (también en arenas con la Y fija).
	p.camera_top = camera.min_y
	# A526: al parar el reloj o aterrizar el letrero se vuelve a la normalidad.
	var act_over := _act_clock_stopped()
	var super_ended := act_over or (act_end != null and act_end.signpost_landed())
	p.super_allowed = not super_ended and save_state.has_all_emeralds()
	if super_ended:
		p.super_form.revert()
	p.step()
	if presenting:
		p.air_left = C.AIR_START


## G202 #1860: el reloj del acto se detiene con D == 1 (fin de acto).
func _act_clock_stopped() -> bool:
	return act_end != null and act_end.finished == 1


func _freeze(p: Player) -> void:
	p.xsp = 0
	p.ysp = 0
	p.gsp = 0


## Anillos perdidos en (px, py) al recibir daño (LevelRings.spill).
func spill_rings(px: int, py: int, count: int) -> void:
	loose_rings.spill(self, px, py, count)


## Proyectil nuevo de un badnik (A9): se avanza desde este mismo tick.
func add_projectile(proj: BadnikProjectile) -> void:
	projectiles.append(proj)


## Avanza los proyectiles y borra los inactivos. Los que se crean durante el
## recorrido (ninguno hoy) esperan al tick siguiente.
func _step_projectiles() -> void:
	var current := projectiles.duplicate()
	for b: BadnikProjectile in current:
		b.step(self)
	projectiles = projectiles.filter(func(b: BadnikProjectile) -> bool: return b.active)


## Entero pseudoaleatorio en [0, limit - 1] (0 si limit <= 0), determinista
## según rng_seed (para replays). Equivalente a Random(limit) de Fusion.
func next_random(limit: int) -> int:
	if limit <= 0:
		return 0
	return int(_rng.randi() % limit)


## Encola puntos de un badnik destruido para sumarlos tras delay ticks (#2252).
func add_pending_score(p: Player, points: int, delay: int) -> void:
	pending_scores.append({"player": p, "points": points, "ticks": delay})


## Avanza los badnikkillpoints pendientes y suma al jugador al llegar a 0.
func _step_pending_scores() -> void:
	if pending_scores.is_empty():
		return
	var keep: Array = []
	for entry: Dictionary in pending_scores:
		entry["ticks"] -= 1
		if entry["ticks"] <= 0:
			# Sin variable tipada: asignarle un jugador ya liberado da error.
			if is_instance_valid(entry["player"]):
				(entry["player"] as Player).score += int(entry["points"])
		else:
			keep.append(entry)
	pending_scores = keep


## Avanza el reloj del acto de cada jugador vivo (1 tick a 60 Hz, A9e).
## Omite muertos, idos y ahogándose (en el original #1812 pone R = 2 y N = 1,
## #842 pone M = 9 y #1860 exige M != 9). Al llegar a TIME_OVER_TICKS (#1864)
## mata al jugador por la vía normal y marca time_over para que _respawn
## reinicie su reloj a 0.
func _step_act_times() -> void:
	if _act_clock_stopped() or presenting:
		return
	if not zone.has_time:
		return
	for p in players:
		if p.dead or p.gone or p.drowning or is_captured(p):
			continue
		p.act_time += 1
		if zone.has_time_over and p.act_time >= C.TIME_OVER_TICKS:
			p.time_over = true
			PlayerHealth.kill(p)


## ¿Ha tocado p algún Lamp Post en este acto?
func has_checkpoint(p: Player) -> bool:
	return checkpoints.has(p.get_instance_id())


## Menú de pausa: p reaparece en su último Lamp Post por el mismo camino que
## tras morir, sin perder vidas. false si no tiene ninguno.
func restart_from_checkpoint(p: Player) -> bool:
	if not has_checkpoint(p):
		return false
	release_captured_player(p)
	p.ramp = null
	lost_rings = []
	lost_ring_timer = 0
	projectiles = []
	_respawn(p)
	return true


## Vuelta de una Special Stage a un nivel recién cargado (#1947): p aparece en
## pos con su reloj de acto y el Lamp Post que ya había tocado.
func resume_player(p: Player, pos: Vector2i, time: int, checkpoint: LampPost.Checkpoint) -> void:
	_respawn_at(p, pos)
	p.act_time = time
	if checkpoint != null:
		checkpoints[p.get_instance_id()] = checkpoint


## Obj01_Gone terminó con vidas: el jugador reaparece en el inicio del nivel
## (S2 reinicia el nivel entero; ver PlayerHealth).
func _respawn(p: Player) -> void:
	var cp: LampPost.Checkpoint = checkpoints.get(p.get_instance_id())
	_respawn_at(p, _start_for(p) if cp == null else Vector2i(cp.x, cp.y))


func _respawn_at(p: Player, pos: Vector2i) -> void:
	var cp: LampPost.Checkpoint = checkpoints.get(p.get_instance_id())
	var was_time_over := p.time_over
	p.release_hang()
	_reset_rings()
	PlayerHealth.respawn(p, pos.x, pos.y)
	p.act_time = 0 if (was_time_over or cp == null) else cp.time
	p.time_over = false
	p.collision_layer_index = LevelCollisionMap.Layer.A
	triggers.on_player_respawn(p)
	for boss: BossActor in bosses:
		boss.on_player_respawn(p, self)
	if zone_scenes != null:
		zone_scenes.call("on_player_respawn", p, self)
	_apply_all_bounds()
	_boss_bounds_active = _boss_holds_bounds()
	if camera.target == p:
		camera.reset_to_target()
	for pf: LevelObject in platforms + zone_objects:
		for q in players:
			if pf.is_standing(q) and q.standing_on == pf:
				q.on_object = false
				q.standing_on = null
				q.grounded = false
			if pf.is_pushing(q):
				q.pushing = false
		pf.reset_spawn()
		pf.loaded = not LevelObject.out_of_range(pf.spawn_x, camera.cam_x, camera.screen_size().x)
	for hz: LevelObject in spiked_rams + knux_rocks:
		for q in players:
			if hz.is_standing(q) and q.standing_on == hz:
				q.on_object = false
				q.standing_on = null
				q.grounded = false
			if hz.is_pushing(q):
				q.pushing = false
		hz.reset_spawn()
		hz.loaded = not LevelObject.out_of_range(hz.spawn_x, camera.cam_x, camera.screen_size().x)
	for bp: LevelObject in boss_platforms:
		for q in players:
			if bp.is_standing(q) and q.standing_on == bp:
				q.on_object = false
				q.standing_on = null
				q.grounded = false
			if bp.is_pushing(q):
				q.pushing = false
		bp.reset_spawn()
	ZoneObject.announce_placed(zone_objects, self, p)
	_gone_dirty = true
	player_respawned.emit(p)


func _compute_gone_needed(view_width: int) -> bool:
	var coarse := (camera.cam_x - C.OBJ_GONE_CAMERA_OFFSET) & C.OBJ_GONE_MASK
	if _gone_dirty or coarse != _gone_coarse or view_width != _gone_view_width:
		_gone_coarse = coarse
		_gone_view_width = view_width
		_gone_dirty = false
		return true
	return false


func _step_gone_list(slot: int, list: Array, view_width: int, run_static: bool) -> void:
	var n := list.size()
	if _gone_dyn.size() != GONE_LIST_COUNT:
		_gone_dyn.resize(GONE_LIST_COUNT)
	var flags := _gone_dyn[slot]
	if flags.size() != n:
		flags.resize(n)
		for i in n:
			flags[i] = 0 if (list[i] as LevelObject).gone_is_static() else 1
		_gone_dyn[slot] = flags
	var cam_x := camera.cam_x
	if run_static:
		for o: LevelObject in list:
			o.step(self)
			o.mark_obj_gone(cam_x, view_width)
	else:
		for i in n:
			var o: LevelObject = list[i]
			o.step(self)
			if flags[i] != 0:
				o.mark_obj_gone(cam_x, view_width)


## Anillos activos (no recogidos).
func active_ring_count() -> int:
	var n := 0
	for r: Ring in rings:
		if r.active:
			n += 1
	return n


## A171: al reaparecer, los anillos del layout vuelven a estar activos en su
## sitio (nunca se movieron: x, y no cambian); los sueltos se limpian en
## LevelRings.reset_on_respawn().
func _reset_rings() -> void:
	for r: Ring in rings:
		r.active = true
	loose_rings.reset_on_respawn()


func _clear_objects() -> void:
	rings = []
	_ring_index.clear()
	_gone_dirty = true
	switchers = []
	springs = []
	spikes = []
	monitors = []
	spiked_rams = []
	knux_rocks = []
	badniks = []
	projectiles = []
	lamp_posts = []
	bonus_star = null
	act_end = null
	_boss_bounds_active = false
	boss_platforms = []
	for boss: BossActor in bosses:
		boss.release(camera)
	bosses = []
	if zone_scenes != null:
		zone_scenes.call("reset")
		zone_scenes = null
	platforms = []
	zone_objects = []
	_gone_dyn.clear()
	release_captured_players()
	giant_rings = []
	triggers.clear()
	_clear_wheels()
	_clear_ramps()
	roll_tunnel = null
	checkpoints = {}
	pending_scores = []
	tick_count = 0
	for p in players:
		p.act_time = 0
		p.time_over = false
		p.reset_abilities()
	if _rng != null:
		_rng.seed = rng_seed
	loose_rings.clear()
	inert_objects = []
	discarded_by_kind = {}


func _load_objects(path: String) -> void:
	var res := ObjectLoader.load_layout(path, character_id, zone.trigger_types, zone.keep_outside_map)
	if not res.ok:
		push_error("Level.load_level: el layout %s no cargó; el nivel queda sin objetos" % path)
		return
	if res.width_px != collision_map.width_px or res.height_px != collision_map.height_px:
		push_error("Level.load_level: el layout %s mide %dx%d y el mapa %dx%d; el nivel queda sin objetos" % [path, res.width_px, res.height_px, collision_map.width_px, collision_map.height_px])
		return
	zone.apply_layout_fixes(res)
	rings = res.rings
	_ring_index.build(rings)
	_gone_dirty = true
	switchers = res.switchers
	springs = res.springs
	spikes = res.spikes
	monitors = res.monitors
	spiked_rams = res.spiked_rams
	knux_rocks = res.knux_rocks
	badniks = res.badniks
	lamp_posts = res.lamp_posts
	boss_platforms = []
	for e: Dictionary in res.boss_platforms:
		var platform := zone.create_arena_platform(int(e["id"]), str(e["object"]), int(e["x"]), int(e["y"]))
		if platform != null:
			boss_platforms.append(platform)
	act_end = ActEnd.create(frame_index)
	# #2049-#2054 y #2091/#2092: letrero y cartel según el personaje del nivel.
	act_end.character = character_id
	act_end.set_boss_camera(res.boss_lock_x, res.boss_min_x)
	act_end.set_goal_parts(res.goal_parts)
	platforms = res.platforms
	ramps = res.ramps
	roll_tunnel = res.roll_tunnel
	giant_rings = res.giant_rings
	triggers.setup(res.triggers, zone)
	inert_objects = res.inert
	bosses = zone.create_bosses(inert_objects, res.inert_params, character_id)
	zone_objects = zone.create_objects(inert_objects, res.inert_params)
	_gone_dyn.clear()
	_gone_dirty = true
	act_end.boss_required = not bosses.is_empty()
	zone_scenes = zone.create_scenes(inert_objects)
	if zone_scenes != null:
		zone_scenes.connect("background_requested", triggers._set_background_state)
	discarded_by_kind = res.discarded_by_kind
	_wire_sound_sources()
	for e: Dictionary in inert_objects:
		if str(e["object"]) == C.ROTATE_ANCHOR_NAME:
			wheels.append(RotateWheel.create(int(e["id"]), Vector2i(int(e["x"]), int(e["y"]))))


## Quita las ruedas y suelta a quien colgara de ellas.
func _clear_wheels() -> void:
	wheels = []
	for p in players:
		p.release_hang()


## Quita las rampas y saca a quien estuviera en una.
func _clear_ramps() -> void:
	ramps = []
	for p in players:
		p.ramp = null


var _boss_bounds_active := false


## Límites del jugador como Sonic_LevelBound (s2.asm L37301):
## izquierda Camera_Min_X (+16 en el jugador), derecha
## Camera_Max_X + pantalla (el jugador suma 40 = -24 + $40), abajo
## Camera_Max_Y + pantalla. Con el mapa más grande que la pantalla da el
## tamaño del mapa. Mientras la cámara de jefe (ActEnd.boss_min_active) está
## bloqueada, se recorta el borde derecho para mantener al jugador dentro de la
## vista (margen simétrico de 16). Con la cámara fija de otro jefe
## (BossActor.confines_players) o en una sala cerrada (ZoneRules.confines_players)
## los bordes son los de la vista (A360, A403).
func _apply_bounds(p: Player) -> void:
	var s := camera.screen_size()
	if _view_confines_players():
		p.level_left = camera.cam_x
		p.level_right = camera.cam_x + s.x - C.LEVEL_BOUND_RIGHT_MARGIN - C.BOSS_ARENA_RIGHT_MARGIN
		p.level_bottom = camera.map_max_y() + s.y
		return
	p.level_left = camera.min_x
	if act_end != null and act_end.boss_min_active:
		p.level_right = camera.max_x + s.x - C.LEVEL_BOUND_RIGHT_MARGIN - C.BOSS_ARENA_RIGHT_MARGIN
	else:
		p.level_right = camera.max_x + s.x
	p.level_bottom = camera.max_y + s.y


func _apply_all_bounds() -> void:
	if camera == null:
		return
	for p in players:
		_apply_bounds(p)


func _view_confines_players() -> bool:
	return zone.confines_players or bosses.any(func(boss: BossActor) -> bool: return boss.confines_players())


func _boss_holds_bounds() -> bool:
	return (act_end != null and act_end.boss_min_active) or _view_confines_players()


func _sync_boss_bounds() -> void:
	var locked := _boss_holds_bounds()
	if locked or _boss_bounds_active:
		_apply_all_bounds()
		_boss_bounds_active = locked


## Límites de cámara desde el mapa y del jugador desde los de la cámara.
func _refresh_limits() -> void:
	if not loaded or camera == null:
		return
	camera.set_limits_from_map(collision_map.width_px, collision_map.height_px)
	for p in players:
		_apply_bounds(p)


func _ensure_camera() -> void:
	if camera != null:
		return
	camera = PixelCamera.new()
	camera.name = "Camera"
	camera.level_driven = true
	camera.screen_size_override = screen_size_override
	add_child(camera)
