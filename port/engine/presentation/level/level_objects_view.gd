class_name LevelObjectsView
extends LevelSpriteLayer
## Objetos del nivel dibujados con sus sprites originales (A21).
##
## SOLO DIBUJO: lee el estado de los objetos y del nivel y nunca escribe en
## ellos. Con o sin vista, la física, el orden de los ticks y los replays son
## idénticos. setup(level) arma los sprites; tick() se llama después de cada
## tick del nivel (level.ticked, como el parallax).
##
## Un Sprite2D por objeto (no un _draw por lotes): Godot solo vuelve a enviar
## lo que cambia, cada objeto lleva su propio z_index de capa y las pruebas
## pueden mirar cada sprite. Un _draw único tendría que redibujar todo cada vez
## que cambia un cuadro (los anillos cambian cada 7 ticks).
##
## A135: los objetos que no se mueven (anillos, resortes fijos, púas,
## monitores, postes, rocas, anillos gigantes e inertes) se indexan por tramos
## de X al montar la vista. Con culling activo, tick() consulta solo los tramos
## que cruzan la cámara más el margen, recuerda qué sprites estáticos estaban
## visibles para ocultarlos al salir y evita tocar propiedades de Sprite2D o
## recalcular direcciones cuando no cambian.
##
## Datos: animations.json y el manifiesto, con PlayerAnimationData (caché por
## object_handle, compartida). El object_handle y la capa de cada objeto salen
## del layout del nivel (level.layout_path), por id: los objetos del motor no
## necesitan guardarlos.
##
## Regla de visibilidad (docs/DECISIONES.md, A21). El layout y animations.json
## no traen la bandera "visible al inicio" del .mfa, así que sale del kind y de
## los eventos:
## - HIDDEN_KINDS no se dibujan nunca (disparadores, cambiadores de capa,
##   marcadores de inicio y agua); los anillos gigantes son kind "trigger" pero
##   se dibujan desde level.giant_rings.
## - De lo inerte (sin objeto en el motor) no se dibujan los enemigos y
##   peligros (jefes y cinemáticas sin portar), las plataformas que son
##   sensores (HIDDEN_BEHAVIORS). Lo que mueven los jefes y las escenas del acto
##   ya no está en lo inerte.
## - Nada que no esté active y loaded.
##
## Posición: (x, y) del layout es el hotspot (como los Active de
## level_decor.gd). Los objetos del motor guardan el centro de la imagen del
## layout (convención de ObjectLoader); aquí se deshace esa cuenta.
##
## Los valores de dibujo están aquí (no son física: no van en
## physics_constants.gd), como en player_animator.gd.

## Explosiones, puntos, destellos y restos (A28).
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
## Efectos del jugador: boost, polvo, escudos, invencibilidad (A36).
const PLAYER_EFFECTS := preload("res://engine/presentation/player/player_effects.gd")

## kind del layout que nunca se dibuja.
const HIDDEN_KINDS := ["trigger", "layer_switcher", "start_marker", "water"]
## kind de lo inerte que no se dibuja (jefes y cinemáticas sin portar).
const HIDDEN_INERT_KINDS := ["enemy", "hazard"]
## params.behavior de plataformas que en el original son sensores sin dibujo
## (imágenes de máscara lisa: 1702, 2371, 4434, 4432 y el rombo 1381, que F9
## #1909 / F10 #1824 hacen invisible).
const HIDDEN_BEHAVIORS := ["speed_ramp", "speed_ramp_long", "speed_ramp_mirror",
	"corkscrew_collision", "rotate_hang"]
## params.behavior de lo inerte que, con efectos, dibuja LevelEffects: el
## original tiene un solo 'Rotate Block', que #1910 (F10 #1825) lleva a las
## anclas, así que el del layout no se queda suelto.
const EFFECT_BEHAVIORS := ["rotate_block"]

## Culling: solo se muestran y actualizan los sprites cuyo hotspot está a menos
## de su alcance (lo más lejos del hotspot que llega alguna de sus imágenes)
## más CULL_MARGIN px de la vista. El alcance es por objeto porque hay imágenes
## muy altas (la barrera, 704 px).
const CULL_MARGIN := 32
## Ancho de cada tramo del índice espacial en X para objetos fijos (A135).
const BUCKET_SIZE := 256

## Lamp Post encendido: F9 #1928 / F10 #1843.
const ANIM_LAMP_LIT := 12
## Proyectiles de Spiker A y Spiker B: object_handle del .mfa.
const SPIKER_PROJECTILE_HANDLES := {
	"spikeleftfireA": 1503,
	"spikerightfireA": 1382,
	"spikerightfireB": 1430,
	"spikeleftfireB": 1435,
}
const HANDLE_SPIKER_B_SHOT_DEFAULT := 1501

## Objetos que crean los eventos (no están en el layout): object_handle.
## Destello del anillo: 'Active 24' (F9 #1058), animación 4.
const HANDLE_RING_SPARKLE := 306
const ANIM_RING_SPARKLE := 4
## 'Monitor_Broken' (F9 #1117-#1119).
const HANDLE_MONITOR_BROKEN := 406
## object_handle de la caja de cada contenido de monitor. La caja sigue al
## contenido real del Monitor (como feather tras MONITOR_CONTENT_FIXES), no al
## nombre ni a la imagen del layout.
const MONITOR_BOX_HANDLES := {
	"10rings": 412,
	"1up": 447,
	"invincibility": 430,
	"speed_sneakers": 436,
	"feather": 960,
	"shield": 425,
	"flame_shield": 393,
	"lightning_shield": 402,
	"aqua_shield": 415,
	"eggman": 431,
	"spring_red": 1078,
	"spring_yellow": 998,
	"super_form": 437,
}
## 'Object_MovingRing' (anillos perdidos).
const HANDLE_LOST_RING := 417

## Tipo de enlace precalculado para objetos del layout (A135).
enum ItemKind {
	RING,
	SIMPLE,
	SPRING,
	MONITOR,
	BADNIK,
	LAMP,
	BOSS_PLAT,
	GIANT_RING,
	INERT,
}


## Metadatos precalculados en setup() para un objeto del layout (A135).
class Item:
	extends RefCounted
	var kind := 0
	var entry: Entry = null
	var obj: LevelObject = null
	var key: Variant = null
	var layout_id := -1
	var base_handle := -1
	var layer := -1
	var base_z := 0
	var off_x := 0
	var off_y := 0
	var px := 0
	var py := 0
	var bucket_reach := 0
	var in_visible_list := false


## Estado de dibujo por ZoneObject (A475): evita pedir visible_parts() mientras
## está descargado y conserva sus sprites con orden de layout sin borrarlos.
class ZoneState:
	extends RefCounted
	var active := {}
	var scratch := {}
	var sleeping := false


## false = sin efectos (A28). Se lee en setup().
var effects_enabled := true
## Nodo de los efectos (null si no hay).
var effects: EFFECTS = null
## Nodo de los efectos del jugador (null si no hay).
var player_effects: PLAYER_EFFECTS = null

var _level: Level = null
## params.part / enemy_type / hazard_type -> ids del layout, en orden.
var _ids_by_part := {}
## clave del destello -> {x, y, layer} de los anillos recién recogidos.
var _sparkles := {}
## Contador para dar clave única a cada destello de anillo perdido.
var _sparkle_seq := 0
## id del layout de lo inerte -> si se dibuja (se decide una vez).
var _inert_ok := {}

## Objetos del layout indexados en setup() (A135).
var _static_items: Array[Item] = []
var _dynamic_items: Array[Item] = []
var _visible_static: Array[Item] = []
var _buckets: Array = []
var _bucket_min := 0
var _bucket_max := -1
## Tamaños de las listas de _level al enlazar (para detectar altas en pruebas).
var _bound_counts: PackedInt32Array = PackedInt32Array()
## instance_id de ZoneObject -> ZoneState (A475).
var _zone_states := {}
## Montaje repartido (A137/A514): JSON, datos de animación, enlace, primer
## tick y ordenamiento de hijos.
enum SetupPhase { IDLE, ANIMATIONS, MANIFEST, HANDLES, BIND, FIRST_TICK, SORT_CHILDREN }

## Piezas que solo dibuja el fin de acto, por su params.part.
## 'capsule_base' y 'capsule_button' no están: son máscaras de colisión (A202).
const ACT_END_PARTS := ["signpost", "capsule_animal", "capsule_door_left", "capsule_door_right"]

var _pending_handles: Array[int] = []
var _pending_handle_index := 0
var _setup_phase := SetupPhase.IDLE


## Arma los sprites del nivel cargado y deja la vista en su estado inicial.
## Devuelve false (con push_error) si el nivel no tiene un layout cargado.
func setup(level: Level) -> bool:
	if not begin_setup(level):
		return false
	finish_setup()
	return true


## Prepara los índices del layout y la lista de handles de animación a cargar,
## para poder repartir la carga inicial en varios fotogramas con step_setup()
## detrás de la tarjeta de acto (A137).
func begin_setup(level: Level) -> bool:
	clear()
	if level == null or not level.loaded or not level.has_layout:
		push_error("LevelObjectsView.setup: el nivel no está cargado con layout")
		return false
	var data: Variant = LevelDataCache.get_json(level.layout_path)
	_assets_dir = LevelDecor.images_source_of(level.layout_path)
	var manifest_path := ZoneRules.manifest_of(_assets_dir)
	var manifest: Variant = LevelDataCache.get_json(manifest_path)
	if typeof(data) != TYPE_DICTIONARY or typeof(manifest) != TYPE_DICTIONARY:
		push_error("LevelObjectsView.setup: no se pudo leer %s o %s" % [level.layout_path, manifest_path])
		return false
	_level = level
	if not level.lost_ring_collected.is_connected(_on_lost_ring_collected):
		level.lost_ring_collected.connect(_on_lost_ring_collected)
	_images = manifest["images"]
	for l: Dictionary in data.get("layers", []):
		var spec: Variant = LevelDecor.LAYER_SPEC.get(str(l.get("name", "")))
		if spec != null:
			_layer_z[int(l["index"])] = int(spec["z"])
	for e: Dictionary in data.get("objects", []):
		_layout[int(e["id"])] = e
		var params: Dictionary = e["params"]
		for k in ["part", "enemy_type", "hazard_type"]:
			if params.has(k):
				var part := str(params[k])
				if not _ids_by_part.has(part):
					_ids_by_part[part] = []
				_ids_by_part[part].append(int(e["id"]))
	_pending_handles = _collect_needed_handles()
	_pending_handle_index = 0
	_setup_phase = SetupPhase.ANIMATIONS
	return true


func _collect_needed_handles() -> Array[int]:
	var handles: Array[int] = []
	var seen := {}
	# Solo con monitores: una zona sin ellos no trae su imagen rota.
	if not _level.monitors.is_empty():
		handles.append(HANDLE_MONITOR_BROKEN)
		seen[HANDLE_MONITOR_BROKEN] = true
	var add_id := func(id: int) -> void:
		var le: Variant = _layout.get(id)
		if le == null:
			return
		var h := int(le["object_handle"])
		if not seen.has(h):
			seen[h] = true
			handles.append(h)
	for list in [_level.rings, _level.spikes, _level.knux_rocks, _level.spiked_rams,
			_level.platforms, _level.springs, _level.monitors, _level.badniks,
			_level.lamp_posts, _level.boss_platforms, _level.giant_rings]:
		for o: LevelObject in list:
			add_id.call(o.id)
	for m: Monitor in _level.monitors:
		var mle: Variant = _layout.get(m.id)
		if mle == null:
			continue
		var mh := _box_handle(m, mle as Dictionary)
		if mh >= 0 and not seen.has(mh):
			seen[mh] = true
			handles.append(mh)
	for e: Dictionary in _level.inert_objects:
		var id := int(e["id"])
		if _inert_visible(id):
			add_id.call(id)
	# Lo que pintará el primer tick aparte de los objetos del nivel.
	var parts: Array = []
	for boss: BossActor in _level.bosses:
		for id: int in boss.layout_ids():
			add_id.call(id)
		parts.append_array(boss.layout_parts())
	for o: ZoneObject in _level.zone_objects:
		for id: int in o.layout_ids():
			add_id.call(id)
		for h: int in o.extra_handles():
			if not seen.has(h):
				seen[h] = true
				handles.append(h)
	if _level.zone_scenes != null:
		for id: int in _level.zone_scenes.call("layout_ids"):
			add_id.call(id)
		for h: int in _level.zone_scenes.call("extra_handles"):
			if not seen.has(h):
				seen[h] = true
				handles.append(h)
	if _level.act_end != null:
		parts.append_array(ACT_END_PARTS)
	for part: String in parts:
		for id: int in _ids_by_part.get(part, []):
			add_id.call(id)
	return handles


## Avanza el montaje: un paso por JSON de animaciones, datos de animación hasta
## agotar budget_usec, enlace de objetos, primer tick() y ordenamiento.
## Devuelve true cuando el montaje quedó completo.
func step_setup(budget_usec: int = 4000) -> bool:
	match _setup_phase:
		SetupPhase.ANIMATIONS:
			# Una zona sin objetos dibujados no trae animaciones.
			if not _pending_handles.is_empty():
				PlayerAnimationData._read_json(_animations_path())
			_setup_phase = SetupPhase.MANIFEST
		SetupPhase.MANIFEST:
			if not _pending_handles.is_empty():
				PlayerAnimationData._read_json(ZoneRules.manifest_of(_assets_dir))
			_setup_phase = SetupPhase.HANDLES
		SetupPhase.HANDLES:
			var t0 := Time.get_ticks_usec()
			while _pending_handle_index < _pending_handles.size():
				_data_for(_pending_handles[_pending_handle_index])
				_pending_handle_index += 1
				if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
					return false
			_setup_phase = SetupPhase.BIND
		SetupPhase.BIND:
			_bind_setup()
			_setup_phase = SetupPhase.FIRST_TICK
		SetupPhase.FIRST_TICK:
			tick()
			_setup_phase = SetupPhase.SORT_CHILDREN
		SetupPhase.SORT_CHILDREN:
			_sort_children()
			_setup_phase = SetupPhase.IDLE
	return _setup_phase == SetupPhase.IDLE


## Termina el montaje pendiente de una vez.
func finish_setup() -> void:
	while not step_setup(0):
		pass


## Precarga de los efectos del acto ya preparada (A508); null si no hay nada.
func effects_preload() -> EffectsPreload:
	var preload_job := EffectsPreload.new()
	if effects != null and preload_job.begin(_level, _handle_of, _loaded_data_of):
		return preload_job
	return null


## Lo que leerá el montaje entre begin_setup() y el enlace (A514).
func preload_sources() -> Dictionary:
	return {"handles": _pending_handles.duplicate(), "animations": _animations_path(),
		"manifest": ZoneRules.manifest_of(_assets_dir), "images": _assets_dir.path_join("images")}


func _bind_setup() -> void:
	_pending_handles.clear()
	_pending_handle_index = 0
	if effects_enabled:
		effects = EFFECTS.new()
		effects.name = "Effects"
		add_child(effects)
		effects.setup(_level, _hotspot_of, _handle_of, texture_for_image, _loaded_data_of)
		player_effects = PLAYER_EFFECTS.new()
		player_effects.name = "PlayerEffects"
		add_child(player_effects)
		player_effects.setup(_level)
	_bind_level_objects()


## Devuelve datos de animación ya cargados por esta vista (para compartir caché
## con LevelEffects sin recargar ni confundir handles con la carpeta común).
func _loaded_data_of(handle: int) -> PlayerAnimationData:
	return _data.get(handle)


func clear() -> void:
	if _level != null and is_instance_valid(_level) \
			and _level.lost_ring_collected.is_connected(_on_lost_ring_collected):
		_level.lost_ring_collected.disconnect(_on_lost_ring_collected)
	# Los sprites metidos en el decorado no son hijos de la vista.
	for e: Entry in _entries.values():
		if is_instance_valid(e.sprite) and e.sprite.get_parent() != self:
			e.sprite.free()
	for c in get_children():
		remove_child(c)
		c.free()
	_entries.clear()
	_layout.clear()
	_layer_z.clear()
	_data.clear()
	_ids_by_part.clear()
	_sparkles.clear()
	_sparkle_seq = 0
	_inert_ok.clear()
	_reach.clear()
	_static_items.clear()
	_dynamic_items.clear()
	_visible_static.clear()
	_buckets.clear()
	_bucket_min = 0
	_bucket_max = -1
	_transient.clear()
	_zone_states.clear()
	_bound_counts = PackedInt32Array()
	_pending_handles.clear()
	_pending_handle_index = 0
	_setup_phase = SetupPhase.IDLE
	_level = null
	sprite_count = 0
	effects = null
	player_effects = null


## Un tick de dibujo: lee el nivel y actualiza los sprites.
func tick() -> void:
	if _level == null or not is_instance_valid(_level):
		return
	if _counts_changed():
		_bind_level_objects()
	_pass += 1
	var cam := _level.camera
	_near_rect = Rect2i(Vector2i(cam.cam_x, cam.view_y()), cam.screen_size()).grow(CULL_MARGIN)
	if culling:
		_tick_static_culled()
	else:
		_tick_static_all()
	_hide_unseen_static()
	for it: Item in _dynamic_items:
		_tick_dynamic_item(it)
	_put_zone_objects()
	_put_bosses()
	_put_zone_scenes()
	_put_act_end()
	for r: LostRing in _level.lost_rings:
		_put_centered(r.get_instance_id(), HANDLE_LOST_RING, r.x, r.y, r.active)
	# A171: anillo atraído por el escudo eléctrico, mismo dibujo que el perdido.
	for r: AttractedRing in _level.attracted_rings:
		_put_centered(r.get_instance_id(), HANDLE_LOST_RING, r.x, r.y, r.active)
	for p: BadnikProjectile in _level.projectiles:
		_put_centered(p.get_instance_id(), _projectile_handle(p), p.x, p.y, p.active)
	if not _sparkles.is_empty():
		_put_sparkles()
	if not _transient.is_empty():
		_drop_unseen()
	if effects != null:
		effects.tick(_near_rect, culling)
	if player_effects != null:
		player_effects.tick(_near_rect, culling)


## Sprite de la clave (para pruebas): instance_id del objeto, "inertN", ...
func sprite_of(key: Variant) -> Sprite2D:
	var e: Entry = _entries.get(key)
	return e.sprite if e != null else null


## Sprites que se están mostrando (tras el culling).
func visible_count() -> int:
	var n := 0
	for e: Entry in _entries.values():
		if e.sprite.visible:
			n += 1
	return n


func _counts_changed() -> bool:
	if _bound_counts.size() != 12:
		return true
	return _bound_counts[0] != _level.rings.size() \
		or _bound_counts[1] != _level.spikes.size() \
		or _bound_counts[2] != _level.spiked_rams.size() \
		or _bound_counts[3] != _level.knux_rocks.size() \
		or _bound_counts[4] != _level.platforms.size() \
		or _bound_counts[5] != _level.springs.size() \
		or _bound_counts[6] != _level.monitors.size() \
		or _bound_counts[7] != _level.badniks.size() \
		or _bound_counts[8] != _level.lamp_posts.size() \
		or _bound_counts[9] != _level.boss_platforms.size() \
		or _bound_counts[10] != _level.giant_rings.size() \
		or _bound_counts[11] != _level.inert_objects.size()


func _bind_level_objects() -> void:
	_static_items.clear()
	_dynamic_items.clear()
	_visible_static.clear()
	_buckets.clear()
	_bucket_min = 0
	_bucket_max = -1
	_bound_counts = PackedInt32Array([
		_level.rings.size(), _level.spikes.size(), _level.spiked_rams.size(),
		_level.knux_rocks.size(), _level.platforms.size(), _level.springs.size(),
		_level.monitors.size(), _level.badniks.size(), _level.lamp_posts.size(),
		_level.boss_platforms.size(), _level.giant_rings.size(),
		_level.inert_objects.size(),
	])
	var init_pass := _pass + 1
	if not _level.monitors.is_empty():
		_data_for(HANDLE_MONITOR_BROKEN)
	var broken_reach: int = _reach.get(HANDLE_MONITOR_BROKEN, 0)

	for r: Ring in _level.rings:
		_add_bound_object(r, ItemKind.RING, true, init_pass, 0)
	for o: LevelObject in _level.spikes:
		_add_bound_object(o, ItemKind.SIMPLE, true, init_pass, 0)
	for o: LevelObject in _level.knux_rocks:
		_add_bound_object(o, ItemKind.SIMPLE, true, init_pass, 0)
	for o: LevelObject in _level.spiked_rams:
		_add_bound_object(o, ItemKind.SIMPLE, false, init_pass, 0)
	for o: LevelObject in _level.platforms:
		_add_bound_object(o, ItemKind.SIMPLE, false, init_pass, 0)
	for s: Spring in _level.springs:
		var is_static := not (s is PushSpring)
		_add_bound_object(s, ItemKind.SPRING, is_static, init_pass, 0)
	for m: Monitor in _level.monitors:
		_add_bound_object(m, ItemKind.MONITOR, true, init_pass, broken_reach)
	for b: Badnik in _level.badniks:
		_add_bound_object(b, ItemKind.BADNIK, false, init_pass, 0)
	for lp: LampPost in _level.lamp_posts:
		_add_bound_object(lp, ItemKind.LAMP, true, init_pass, 0)
	for bp: LevelObject in _level.boss_platforms:
		_add_bound_object(bp, ItemKind.BOSS_PLAT, false, init_pass, 0)
	for gr: GiantRing in _level.giant_rings:
		_add_bound_hotspot(gr.get_instance_id(), gr.id, gr.x, gr.y, ItemKind.GIANT_RING, gr, init_pass)
	for e: Dictionary in _level.inert_objects:
		var id := int(e["id"])
		if not _inert_ok.has(id):
			_inert_ok[id] = _inert_visible(id)
		if _inert_ok[id]:
			_add_bound_hotspot("inert%d" % id, id, int(e["x"]), int(e["y"]), ItemKind.INERT, null, init_pass)

	_rebuild_buckets()


func _add_bound_object(o: LevelObject, kind: int, is_static: bool, init_pass: int, extra_reach: int) -> void:
	var le: Variant = _layout.get(o.id)
	if le == null:
		return
	var key := o.get_instance_id()
	var handle := _box_handle(o, le as Dictionary)
	var layer := int(le["layer"])
	var off := _center_offset(int(le["image"]))
	var base_z := _z_of(layer, handle,
			BEHIND_SCENERY_Z if o.id in _level.zone.behind_scenery else Z_FROM_LAYER)
	var e := _ensure_entry(key, o.id, handle, base_z, true)
	var px := o.x - off.x
	var py := o.y - off.y
	if is_static and e.anim == -1:
		var show := o.active and o.loaded
		e.shown = show and e.data != null
		if e.shown:
			e.anim = ANIM_BASE
			e.advanced_at = init_pass
	var it := Item.new()
	it.kind = kind
	it.entry = e
	it.obj = o
	it.key = key
	it.layout_id = o.id
	it.base_handle = handle
	it.layer = layer
	it.base_z = base_z
	it.off_x = off.x
	it.off_y = off.y
	it.px = px
	it.py = py
	it.bucket_reach = maxi(e.reach, extra_reach)
	if e.vis and is_static:
		it.in_visible_list = true
		_visible_static.append(it)
	if is_static:
		_static_items.append(it)
	else:
		_dynamic_items.append(it)


## object_handle de la caja de un objeto: el de su contenido real si es un
## monitor conocido; si no, el del layout.
func _box_handle(o: LevelObject, le: Dictionary) -> int:
	if o is Monitor and MONITOR_BOX_HANDLES.has((o as Monitor).content):
		return int(MONITOR_BOX_HANDLES[(o as Monitor).content])
	return int(le["object_handle"])


func _add_bound_hotspot(key: Variant, id: int, px: int, py: int, kind: int,
		obj: LevelObject, init_pass: int) -> void:
	var le: Variant = _layout.get(id)
	if le == null:
		return
	var handle := int(le["object_handle"])
	var layer := int(le["layer"])
	var base_z := _z_of(layer, handle, Z_FROM_LAYER)
	var e := _ensure_entry(key, id, handle, base_z, true)
	if e.anim == -1:
		var show := true if obj == null else obj.active
		e.shown = show and e.data != null
		if e.shown:
			e.anim = ANIM_BASE
			e.advanced_at = init_pass
	var it := Item.new()
	it.kind = kind
	it.entry = e
	it.obj = obj
	it.key = key
	it.layout_id = id
	it.base_handle = handle
	it.layer = layer
	it.base_z = base_z
	it.px = px
	it.py = py
	it.bucket_reach = e.reach
	if e.vis:
		it.in_visible_list = true
		_visible_static.append(it)
	_static_items.append(it)


func _rebuild_buckets() -> void:
	_buckets.clear()
	if _static_items.is_empty():
		_bucket_min = 0
		_bucket_max = -1
		return
	var bmin := 1 << 30
	var bmax := -(1 << 30)
	for it: Item in _static_items:
		var b0 := floori(float(it.px - it.bucket_reach) / float(BUCKET_SIZE))
		var b1 := floori(float(it.px + it.bucket_reach) / float(BUCKET_SIZE))
		if b0 < bmin:
			bmin = b0
		if b1 > bmax:
			bmax = b1
	_bucket_min = bmin
	_bucket_max = bmax
	var count := bmax - bmin + 1
	_buckets.resize(count)
	for i in count:
		_buckets[i] = []
	for it: Item in _static_items:
		var b0 := floori(float(it.px - it.bucket_reach) / float(BUCKET_SIZE)) - bmin
		var b1 := floori(float(it.px + it.bucket_reach) / float(BUCKET_SIZE)) - bmin
		for b in range(b0, b1 + 1):
			(_buckets[b] as Array).append(it)


func _tick_static_culled() -> void:
	if _buckets.is_empty():
		return
	var q0 := maxi(0, floori(float(_near_rect.position.x) / float(BUCKET_SIZE)) - _bucket_min)
	var q1 := mini(_buckets.size() - 1, floori(float(_near_rect.end.x - 1) / float(BUCKET_SIZE)) - _bucket_min)
	if q0 > q1:
		return
	for b in range(q0, q1 + 1):
		var bucket: Array = _buckets[b]
		for it: Item in bucket:
			if it.entry.seen == _pass:
				continue
			_tick_static_item(it)


func _tick_static_all() -> void:
	for it: Item in _static_items:
		_tick_static_item(it)


func _tick_static_item(it: Item) -> void:
	var e := it.entry
	e.seen = _pass
	var kind := it.kind
	var px := it.px
	var py := it.py
	var show := true
	var anim := ANIM_BASE
	var handle := it.base_handle

	if kind == ItemKind.INERT:
		if handle == HANDLE_ENDING_TAILS:
			anim = ENDING_COMPANION_ANIMS[clampi(_level.character_id, 0,
					ENDING_COMPANION_ANIMS.size() - 1)]
	elif kind == ItemKind.RING:
		var r := it.obj as Ring
		if not r.active and e.vis:
			_sparkles["spark%d" % r.get_instance_id()] = {"x": r.x, "y": r.y, "layer": it.layer}
		show = r.active and r.loaded
	elif kind == ItemKind.SIMPLE:
		var o := it.obj
		show = o.active and o.loaded
	elif kind == ItemKind.SPRING:
		var s := it.obj as Spring
		show = s.active and s.loaded
		if show:
			anim = LevelObjectLooks.spring_anim(s)
	elif kind == ItemKind.MONITOR:
		var m := it.obj as Monitor
		show = m.active and m.loaded
		if m.broken:
			handle = HANDLE_MONITOR_BROKEN
	elif kind == ItemKind.LAMP:
		var lp := it.obj as LampPost
		show = lp.active and lp.loaded
		if show and _is_lit(lp):
			anim = ANIM_LAMP_LIT
	elif kind == ItemKind.GIANT_RING:
		show = it.obj.active

	if handle != e.handle:
		_set_entry_handle(e, handle, _z_of(it.layer, handle, Z_FROM_LAYER))

	e.shown = show and e.data != null
	if not e.shown:
		if e.vis:
			e.sprite.visible = false
			e.vis = false
		e.anim = -1
		return

	if culling and not _near(px, py, e.reach):
		if e.vis:
			e.sprite.visible = false
			e.vis = false
		if anim != e.anim:
			_start(e, anim)
		return

	_show_entry(e, px, py, anim, DIR_RIGHT, it.base_z if handle == it.base_handle else _z_of(it.layer, handle, Z_FROM_LAYER))
	if not it.in_visible_list:
		it.in_visible_list = true
		_visible_static.append(it)


func _hide_unseen_static() -> void:
	var i := _visible_static.size() - 1
	while i >= 0:
		var it: Item = _visible_static[i]
		var e := it.entry
		if e.seen != _pass:
			if e.vis:
				e.sprite.visible = false
				e.vis = false
			it.in_visible_list = false
			_visible_static.remove_at(i)
		elif not e.vis:
			it.in_visible_list = false
			_visible_static.remove_at(i)
		i -= 1


func _tick_dynamic_item(it: Item) -> void:
	var e := it.entry
	e.seen = _pass
	var o := it.obj
	var kind := it.kind
	var show: bool
	if kind == ItemKind.BOSS_PLAT:
		show = _level.act_end != null and _level.act_end._boss_requested
	else:
		show = o.active and o.loaded

	if not show:
		if e.shown:
			e.shown = false
			e.anim = -1
			if e.vis:
				e.sprite.visible = false
				e.vis = false
		return

	var px := o.x - it.off_x
	var py := o.y - it.off_y
	var anim := ANIM_BASE
	var direction := DIR_RIGHT
	var z := it.base_z
	if kind == ItemKind.BADNIK:
		var b := o as Badnik
		anim = LevelObjectLooks.badnik_anim(b, e)
		direction = DIR_LEFT if b.facing_left else DIR_RIGHT
		var z_ov := LevelObjectLooks.badnik_z(b)
		if z_ov != Z_FROM_LAYER and it.base_handle != HANDLE_CORKSCREW_FRONT:
			z = z_ov
	elif kind == ItemKind.SPRING:
		anim = LevelObjectLooks.spring_anim(o as Spring)

	e.shown = e.data != null
	if not e.shown:
		if e.vis:
			e.sprite.visible = false
			e.vis = false
		e.anim = -1
		return

	if culling and not _near(px, py, e.reach):
		if e.vis:
			e.sprite.visible = false
			e.vis = false
		if z != e.z:
			e.z = z
			e.sprite.z_index = z
		if anim != e.anim:
			_start(e, anim)
		return

	_show_entry(e, px, py, anim, direction, z)


func _inert_visible(id: int) -> bool:
	var e: Variant = _layout.get(id)
	if e == null:
		return false
	var kind := str(e["kind"])
	if kind in HIDDEN_KINDS or kind in HIDDEN_INERT_KINDS:
		return false
	if not bool((e["params"] as Dictionary).get("visible_at_start", true)):
		return false
	var behavior := str((e["params"] as Dictionary).get("behavior", ""))
	if effects != null and behavior in EFFECT_BEHAVIORS:
		return false
	return not behavior in HIDDEN_BEHAVIORS


## Anillo perdido recogido: destello en su posición, en la capa de los anillos
## caídos (-1, la misma que usa _put_centered con HANDLE_LOST_RING). Un mismo
## tick puede traer varios: cada uno lleva su clave.
func _on_lost_ring_collected(px: int, py: int) -> void:
	if _level == null:
		return
	_sparkle_seq += 1
	_sparkles["lspark%d" % _sparkle_seq] = {"x": px, "y": py, "layer": -1}


## Destellos vivos: se borran el tick siguiente a terminar la animación.
func _put_sparkles() -> void:
	var done: Array = []
	for key: String in _sparkles:
		var old: Entry = _entries.get(key)
		if old != null and old.finished:
			done.append(key)
			continue
		var s: Dictionary = _sparkles[key]
		var e := _draw_entry(key, -1, HANDLE_RING_SPARKLE, s["layer"], s["x"], s["y"], true,
			ANIM_RING_SPARKLE, DIR_RIGHT)
		_center(e)
		# Fuera de la vista no avanzaría nunca hasta su fin: se descarta.
		if not e.vis:
			done.append(key)
	for key: String in done:
		_sparkles.erase(key)


## Encendido por cualquier jugador (en el original solo hay uno).
func _is_lit(lp: LampPost) -> bool:
	for p: Player in _level.players:
		if lp.is_lit(p):
			return true
	return false


## Jefes: las piezas que dan sus datos (BossActor.visible_parts), de atrás
## hacia delante.
func _put_bosses() -> void:
	for boss: BossActor in _level.bosses:
		for part: Dictionary in boss.visible_parts():
			_put_part(part, true)


## Objetos de la zona: solo se consultan mientras están cargados y cerca de la
## vista; al salir se ocultan sus piezas y se omiten hasta volver (A475, A486).
func _put_zone_objects() -> void:
	for o: ZoneObject in _level.zone_objects:
		var oid := o.get_instance_id()
		var st: ZoneState = _zone_states.get(oid)
		if not o.loaded or not o.near_view:
			if st != null and not st.sleeping:
				for k: Variant in st.active:
					_retire_zone_entry(k, st.active[k])
				st.active.clear()
				st.scratch.clear()
				st.sleeping = true
			continue
		if st == null:
			st = ZoneState.new()
			_zone_states[oid] = st
		st.sleeping = false
		var prev := st.active
		var curr := st.scratch
		curr.clear()
		st.active = curr
		st.scratch = prev
		for part: Dictionary in o.visible_parts():
			var drawn := _put_part(part, true, true)
			if drawn != null:
				curr[part["key"]] = drawn
		for k: Variant in prev:
			if not curr.has(k):
				_retire_zone_entry(k, prev[k])


func _retire_zone_entry(key: Variant, e: Entry) -> void:
	if e.order < 0:
		_free_entry(key, e)
	else:
		_hide_entry(e)


func _put_part(part: Dictionary, loaded: bool, persistent := false) -> Entry:
	var key: Variant = part["key"]
	if part.has("handle"):
		_draw_entry(key, -1, part["handle"], part["layer"], part["x"], part["y"],
			loaded and part.get("shown", true), part.get("anim", ANIM_BASE),
			part.get("direction", DIR_RIGHT), Z_FROM_LAYER, persistent)
	else:
		var ids: Array = [part["id"]] if part.has("id") else _ids_by_part.get(part["part"], [])
		for id: int in ids:
			_put_at_hotspot(key, id, part["x"], part["y"], loaded and part.get("shown", true),
				part.get("anim", ANIM_BASE), part.get("direction", DIR_RIGHT), persistent)
		if part.get("front", false):
			var fe: Entry = _entries.get(key)
			if fe != null:
				move_child(fe.sprite, -1)
	var drawn: Entry = _entries.get(key)
	if drawn == null:
		return null
	if part.has("behind_cover"):
		_tuck_behind_cover(drawn, int(_layout[part["id"]]["layer"]), part["behind_cover"])
	if part.has("alpha"):
		drawn.sprite.modulate.a = clampf(float(part["alpha"]), 0.0, 1.0)
	# Fusion gira al revés que Godot.
	if part.has("angle"):
		drawn.sprite.rotation = -deg_to_rad(part["angle"])
	if part.has("scale_y"):
		drawn.sprite.scale.y = float(part["scale_y"])
	return drawn


## Escenas de zona (A160): sus piezas, de atrás hacia delante.
func _put_zone_scenes() -> void:
	var scenes := _level.zone_scenes
	if scenes == null:
		return
	for part: Dictionary in scenes.call("visible_parts"):
		var key := "zscene_%s" % part["key"]
		var id: int = part["id"]
		if id >= 0:
			_put_at_hotspot(key, id, part["x"], part["y"], true, part["anim"], part["direction"])
		else:
			_draw_entry(key, -1, part["handle"], part["layer"], part["x"], part["y"], true,
				part["anim"], part["direction"])
		var e: Entry = _entries.get(key)
		if e != null:
			move_child(e.sprite, -1)


## Letrero (anim de Signpost, #2049-#2054) y cápsula (#2062, #2077-#2082).
func _put_act_end() -> void:
	var end := _level.act_end
	if end == null:
		return
	var s := end.signpost
	if s != null:
		for id: int in _ids_by_part.get("signpost", []):
			_put_at_hotspot(s.get_instance_id(), id, s.x, s.y, true, s.anim)
	var cap := end.capsule
	if cap == null:
		return
	_put_at_hotspot(cap.get_instance_id(), cap.id, cap.x, cap.y, true, cap.anim)
	var animal_ids: Array = _ids_by_part.get("capsule_animal", [])
	for i in mini(animal_ids.size(), cap.animals.size()):
		var an: Dictionary = cap.animals[i]
		_put_at_hotspot("animal%d" % i, animal_ids[i], int(an["x"]), int(an["y"]), an["alive"],
			int(an["anim"]), DIR_LEFT if int(an["dir"]) < 0 else DIR_RIGHT)
	# #2065: las puertas del layout no existen; las que caen las crea el botón.
	var door_parts := ["capsule_door_left", "capsule_door_right"]
	for i in mini(cap.doors.size(), door_parts.size()):
		var door: Dictionary = cap.doors[i]
		for id: int in _ids_by_part.get(door_parts[i], []):
			_put_at_hotspot("door%d" % i, id, int(door["x"]), int(door["y"]), true)


func _projectile_handle(p: BadnikProjectile) -> int:
	var h := LevelObjectLooks.projectile_handle(p)
	if h >= 0:
		return h
	if p.object_name == "spiker_b_projectile":
		var ids: Array = _ids_by_part.get("spiker_b_projectile", [])
		if not ids.is_empty():
			var le: Variant = _layout.get(int(ids[0]))
			if le is Dictionary:
				return int((le as Dictionary)["object_handle"])
		return HANDLE_SPIKER_B_SHOT_DEFAULT
	return int(SPIKER_PROJECTILE_HANDLES.get(p.object_name, -1))



