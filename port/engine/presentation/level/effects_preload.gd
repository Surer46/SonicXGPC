class_name EffectsPreload
extends RefCounted
## Precarga repartida de los efectos de un acto (A508) detrás de la tarjeta.
##
## SOLO DIBUJO: mira qué objetos tiene el nivel para saber qué efectos de
## LevelEffects puede pedir y deja sus animaciones en la caché de
## PlayerAnimationData. No conoce el nodo de efectos ni la vista: recibe de
## ella cómo saber el handle de un id y qué datos ya tiene cargados.

const PhysicsC = preload("res://engine/physics_constants.gd")
const EFFECTS := preload("res://engine/presentation/level/level_effects.gd")

## Presupuesto por paso en microsegundos.
const STEP_BUDGET_USEC := 4000

var _level: Level = null
var _handles: Array[int] = []
var _frame_paths: Array[String] = []
var _frame_index := 0
var _handle_index := 0
var _textures: Array[Texture2D] = []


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
	for h: int in candidates:
		if shared_index.has(h) or zone_index.has(h):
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


## Prepara la lista de texturas y handles a precargar. data_of:
## Callable(int handle) -> PlayerAnimationData ya cargado, o null.
## Devuelve false si no hay nada que precargar.
func begin(level: Level, handle_of := Callable(), data_of := Callable()) -> bool:
	_clear()
	if level == null or not is_instance_valid(level) or level.zone == null:
		return false
	_level = level
	var handles := handles_for(level, handle_of)
	if handles.is_empty():
		return false
	var zone_dir: String = level.zone.assets_dir
	var shared_index := shared_objects()
	var zone_index := zone_objects(zone_dir)
	var seen_paths := {}
	for h: int in handles:
		# Si la vista ya cargó el objeto, se reutiliza su caché sin duplicarlo.
		if data_of.is_valid() and data_of.call(h) != null:
			continue
		_handles.append(h)
		if shared_index.has(h):
			_add_frame_paths(shared_index[h], PlayerAnimationData.IMAGES_DIR, seen_paths)
		else:
			_add_frame_paths(zone_index.get(h, {}), zone_dir.path_join("images"), seen_paths)
	return not _handles.is_empty()


## Avanza la precarga hasta agotar budget_usec (0 = sin tope). Primero carga
## cada textura por separado (para que ningún paso cargue una animación entera
## de golpe) y después arma los PlayerAnimationData y los deja en caché.
## Devuelve true al terminar.
func step(budget_usec: int = STEP_BUDGET_USEC) -> bool:
	var t0 := Time.get_ticks_usec()
	while _frame_index < _frame_paths.size():
		var tex: Texture2D = load(_frame_paths[_frame_index])
		_frame_index += 1
		if tex != null:
			_textures.append(tex)
		if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
			return false
	while _handle_index < _handles.size():
		var h := _handles[_handle_index]
		_handle_index += 1
		if is_instance_valid(_level) and _level.zone != null:
			PlayerAnimationData.for_zone_object(h, _level.zone.assets_dir)
		if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
			return false
	_clear()
	return true


## Termina la precarga pendiente de una vez.
func finish() -> void:
	while not step(0):
		pass


func _clear() -> void:
	_level = null
	_handles.clear()
	_frame_paths.clear()
	_textures.clear()
	_frame_index = 0
	_handle_index = 0


func _add_frame_paths(object: Dictionary, images_dir: String, seen: Dictionary) -> void:
	for a: Dictionary in object.get("animations", []):
		for d: Dictionary in a.get("directions", []):
			for f in d.get("frames", []):
				var path := images_dir.path_join("%d.png" % int(f))
				if not seen.has(path):
					seen[path] = true
					_frame_paths.append(path)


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
	if not level.giant_rings.is_empty():
		add.call(int(EFFECTS.SPARKLEGOLD_HANDLES.get(level.frame_index, -1)))
		var by_id := {} if handle_of.is_valid() else _layout_handles(level)
		for r: GiantRing in level.giant_rings:
			add.call(int(handle_of.call(r.id)) if handle_of.is_valid() else int(by_id.get(r.id, -1)))
	if level.act_end != null:
		add.call(EFFECTS.HANDLE_SIGN_SPARKLE)
	if not level.knux_rocks.is_empty():
		add.call(EFFECTS.HANDLE_ROCK_CHUNK)
	if level.platforms.any(func(o: LevelObject) -> bool: return o is CrumblingBlock):
		for h: Variant in EFFECTS.CHUNK_HANDLES.get(level.frame_index, []):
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
