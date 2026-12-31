class_name EffectsPreload
extends RefCounted
## Precarga repartida de los efectos de un acto (A508) detrás de la tarjeta.
##
## SOLO DIBUJO: mira qué objetos tiene el nivel para saber qué efectos de
## LevelEffects puede pedir, pide sus imágenes en hilo con TexturePreload (A516)
## y deja sus animaciones en la caché de PlayerAnimationData. No conoce el nodo
## de efectos ni la vista: recibe de ella cómo saber el handle de un id y qué
## datos ya tiene cargados.

const PhysicsC = preload("res://engine/physics_constants.gd")
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")
const PLAYER_EFFECTS := preload("res://engine/presentation/player/player_effects.gd")

## Presupuesto por paso en microsegundos.
const STEP_BUDGET_USEC := 4000

var _level: Level = null
var _handles: Array[int] = []
var _player_handles := {}
## Los que dibuja LevelObjectsView: los pide con las rutas de su zona.
var _view_handles: Array[int] = []
var _view_dir := ""
var _view_index := 0
var _frame_paths: Array[String] = []
var _handle_index := 0
var _queue: TexturePreload = null
var _owns_queue := false


## Handles de efectos que el acto puede pedir (comunes o de su zona).
## handle_of: Callable(int id) -> object_handle; sin él se lee del layout.
static func handles_for(level: Level, handle_of := Callable()) -> Array[int]:
	var result: Array[int] = []
	if level == null or level.zone == null:
		return result
	var candidates := _candidates(level, handle_of)
	var zone_dir: String = level.zone.assets_dir
	var shared_index := shared_objects()
	var zone_index := zone_objects(zone_dir)
	var player_handles := _player_handle_set(level.frame_index)
	for h: int in candidates:
		# PlayerEffects siempre pide los suyos con for_object() (arte común).
		if player_handles.has(h):
			if shared_index.has(h):
				result.append(h)
		elif shared_index.has(h) or zone_index.has(h):
			result.append(h)
	return result


## object_handle -> ficha de animations.json de la carpeta común.
static func shared_objects() -> Dictionary:
	return _index_objects(PlayerAnimationData._read_json(PlayerAnimationData.ANIMATIONS_PATH))


## object_handle -> ficha de animations.json de la zona; vacío si es la común.
static func zone_objects(zone_dir: String) -> Dictionary:
	if zone_dir == PlayerAnimationData.SHARED_DIR:
		return {}
	return _index_objects(PlayerAnimationData._read_json(zone_dir.path_join("animations.json")))


## Handles de lo que LevelObjectsView crea en juego (destello del anillo,
## anillos sueltos y disparos) y que no está en el layout.
static func view_handles_for(level: Level) -> Array[int]:
	var result: Array[int] = []
	if level == null or level.zone == null:
		return result
	var candidates: Array[int] = []
	if not level.rings.is_empty() or not level.monitors.is_empty():
		candidates.append(LevelObjectsView.HANDLE_RING_SPARKLE)
		candidates.append(LevelObjectsView.HANDLE_LOST_RING)
	if not level.badniks.is_empty() or not level.bosses.is_empty():
		candidates.append_array(_projectile_handles(level))
	var index := zone_objects(_view_dir_of(level))
	if _view_dir_of(level) == PlayerAnimationData.SHARED_DIR:
		index = shared_objects()
	for h: int in candidates:
		if index.has(h) and not h in result:
			result.append(h)
	return result


## Prepara la lista de texturas y handles a precargar. data_of:
## Callable(int handle) -> PlayerAnimationData ya cargado, o null.
## Si se pasa preload_queue, las rutas se encolan de inmediato en esa cola.
## Devuelve false si no hay nada que precargar.
func begin(level: Level, handle_of := Callable(), data_of := Callable(), preload_queue: TexturePreload = null) -> bool:
	_clear()
	if level == null or not is_instance_valid(level) or level.zone == null:
		return false
	_level = level
	_queue = preload_queue
	_owns_queue = false
	var handles := handles_for(level, handle_of)
	var view_handles := view_handles_for(level)
	if handles.is_empty() and view_handles.is_empty():
		return false
	var zone_dir: String = level.zone.assets_dir
	var shared_index := shared_objects()
	var zone_index := zone_objects(zone_dir)
	_player_handles = _player_handle_set(level.frame_index)
	var seen_paths := {}
	for h: int in handles:
		# Si la vista ya cargó el objeto, se reutiliza su caché sin duplicarlo.
		# Los del jugador se cargan siempre con for_object() (arte común), aunque
		# la vista tenga otra entrada de zona para el mismo handle.
		if not _player_handles.has(h) and data_of.is_valid() and data_of.call(h) != null:
			continue
		_handles.append(h)
		if shared_index.has(h):
			TexturePreload.add_object_frame_paths(shared_index[h], PlayerAnimationData.IMAGES_DIR, _frame_paths, seen_paths)
		else:
			TexturePreload.add_object_frame_paths(zone_index.get(h, {}), zone_dir.path_join("images"), _frame_paths, seen_paths)
	_view_dir = _view_dir_of(level)
	var view_index := zone_objects(_view_dir)
	if _view_dir == PlayerAnimationData.SHARED_DIR:
		view_index = shared_index
	var view_images := ZoneRules.manifest_of(_view_dir).get_base_dir()
	for h: int in view_handles:
		if data_of.is_valid() and data_of.call(h) != null:
			continue
		_view_handles.append(h)
		TexturePreload.add_object_frame_paths(view_index[h], view_images, _frame_paths, seen_paths)
	if _queue != null and not _frame_paths.is_empty():
		_queue.enqueue(_frame_paths)
	return not _handles.is_empty() or not _view_handles.is_empty()


## Conecta una cola compartida de precarga y encola de inmediato las rutas
## pendientes de este acto.
func attach_queue(preload_queue: TexturePreload) -> void:
	if preload_queue == null:
		return
	if _owns_queue and _queue != null:
		_queue.release()
	_queue = preload_queue
	_owns_queue = false
	if not _frame_paths.is_empty():
		_queue.enqueue(_frame_paths)


## Avanza la precarga hasta agotar budget_usec (0 = sin tope). Primero recoge
## las texturas pedidas en hilo y después arma los PlayerAnimationData y los
## deja en caché. Devuelve true al terminar.
func step(budget_usec: int = STEP_BUDGET_USEC) -> bool:
	var t0 := Time.get_ticks_usec()
	if not _frame_paths.is_empty():
		_ensure_queue()
		if budget_usec <= 0:
			_queue.finish_paths(_frame_paths)
		else:
			_queue.poll()
			if not _queue.all_done(_frame_paths):
				return false
	while _handle_index < _handles.size():
		var h := _handles[_handle_index]
		_handle_index += 1
		if _player_handles.has(h):
			PlayerAnimationData.for_object(h)
		elif is_instance_valid(_level) and _level.zone != null:
			PlayerAnimationData.for_zone_object(h, _level.zone.assets_dir)
		if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
			return false
	while _view_index < _view_handles.size():
		PlayerAnimationData.for_object(_view_handles[_view_index],
				_view_dir.path_join("animations.json"), ZoneRules.manifest_of(_view_dir))
		_view_index += 1
		if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
			return false
	_clear()
	return true


## Termina la precarga pendiente de una vez.
func finish() -> void:
	while not step(0):
		pass


func _ensure_queue() -> void:
	if _queue == null:
		_queue = TexturePreload.new()
		_owns_queue = true
		_queue.enqueue(_frame_paths)


func _clear() -> void:
	_level = null
	_handles.clear()
	_player_handles.clear()
	_view_handles.clear()
	_view_index = 0
	_frame_paths.clear()
	_handle_index = 0
	if _owns_queue and _queue != null:
		_queue.release()
	_queue = null
	_owns_queue = false


## Todo lo que el acto puede pedir, exista o no en su carpeta.
static func _candidates(level: Level, handle_of: Callable) -> Array[int]:
	var seen := {}
	var add := func(h: int) -> void:
		if h >= 0:
			seen[h] = true
	for entry: Array in EFFECTS.EVENT_EFFECTS.values():
		add.call(int(entry[0]))
	for h: int in [EFFECTS.HANDLE_EXPLOSION, EFFECTS.HANDLE_DEBRIS, EFFECTS.HANDLE_DEBRIS_EMITTER,
			EFFECTS.HANDLE_TRAIL_EXPLOSION, EFFECTS.HANDLE_MONITOR_EXPLOSION, EFFECTS.HANDLE_POINTS,
			PhysicsC.METAL_BLAST_HANDLE, PhysicsC.METAL_DEBRIS_HANDLE]:
		add.call(h)
	for h: int in PLAYER_EFFECTS.preload_handles(level.frame_index):
		add.call(h)
	if not level.rings.is_empty() or not level.giant_rings.is_empty():
		# Los actos sin handle propio usan el del primero, como LevelEffects.
		add.call(int(EFFECTS.SPARKLEGOLD_HANDLES.get(level.frame_index, EFFECTS.SPARKLEGOLD_HANDLES[9])))
	for m: Monitor in level.monitors:
		add.call(int(EFFECTS.ICON_HANDLES.get(m.content, -1)))
	if not level.giant_rings.is_empty():
		var by_id := {} if handle_of.is_valid() else _layout_handles(level)
		for r: GiantRing in level.giant_rings:
			add.call(int(handle_of.call(r.id)) if handle_of.is_valid() else int(by_id.get(r.id, -1)))
	if level.act_end != null:
		add.call(EFFECTS.HANDLE_SIGN_SPARKLE)
	if not level.knux_rocks.is_empty():
		add.call(EFFECTS.HANDLE_ROCK_CHUNK)
	if level.platforms.any(func(o: LevelObject) -> bool: return o is CrumblingBlock):
		for h: Variant in EFFECTS.CHUNK_HANDLES.get(level.frame_index, EFFECTS.CHUNK_HANDLES[9]):
			add.call(int(h))
	if not level.wheels.is_empty():
		for spoke: Array in EFFECTS.WHEEL_SPOKES:
			add.call(int(spoke[0]))
		add.call(EFFECTS.HANDLE_ROTATE_BLOCK)
	for boss: BossActor in level.bosses:
		if boss.has_method("extra_handles"):
			for h: int in boss.call("extra_handles"):
				add.call(h)
	for o: ZoneObject in level.zone_objects:
		for h: int in o.extra_handles():
			add.call(h)
	if level.zone_scenes != null:
		for h: int in level.zone_scenes.call("extra_handles"):
			add.call(h)
	var result: Array[int] = []
	result.assign(seen.keys())
	return result


## Carpeta de arte con la que LevelObjectsView carga sus animaciones.
static func _view_dir_of(level: Level) -> String:
	return LevelDecor.images_source_of(level.layout_path) if level.has_layout else level.zone.assets_dir


## Disparos de badniks y jefes; los que la zona no trae se descartan después.
static func _projectile_handles(level: Level) -> Array[int]:
	var result: Array[int] = [LevelObjectLooks.HANDLE_TONGUE_LEFT, LevelObjectLooks.HANDLE_TONGUE_RIGHT,
			LevelObjectLooks.HANDLE_ARROW_UP, LevelObjectLooks.HANDLE_ARROW_LEFT,
			LevelObjectLooks.HANDLE_ARROW_RIGHT, LevelObjectLooks.HANDLE_ARROW_DOWN_LEFT,
			LevelObjectLooks.HANDLE_ARROW_DOWN_RIGHT, LevelObjectsView.HANDLE_SPIKER_B_SHOT_DEFAULT]
	result.append_array(LevelObjectLooks.PROJECTILE_HANDLES.values())
	result.append_array(LevelObjectsView.SPIKER_PROJECTILE_HANDLES.values())
	var layout: Variant = LevelDataCache.get_json(level.layout_path) if level.has_layout else null
	if typeof(layout) == TYPE_DICTIONARY:
		for e: Dictionary in (layout as Dictionary).get("objects", []):
			if str((e.get("params", {}) as Dictionary).get("part", "")) == "spiker_b_projectile":
				result.append(int(e["object_handle"]))
	return result


static func _player_handle_set(frame_index: int) -> Dictionary:
	var set := {}
	for h: int in PLAYER_EFFECTS.preload_handles(frame_index):
		set[h] = true
	return set


## id del layout -> object_handle.
static func _layout_handles(level: Level) -> Dictionary:
	var by_id := {}
	if not level.has_layout:
		return by_id
	var layout: Variant = LevelDataCache.get_json(level.layout_path)
	if typeof(layout) == TYPE_DICTIONARY:
		for e: Dictionary in (layout as Dictionary).get("objects", []):
			by_id[int(e["id"])] = int(e["object_handle"])
	return by_id


static func _index_objects(json: Variant) -> Dictionary:
	var index := {}
	if typeof(json) != TYPE_DICTIONARY:
		return index
	for o: Dictionary in (json as Dictionary).get("objects", []):
		index[int(o.get("object_handle", -1))] = o
	return index
