class_name AudioCatalog
extends RefCounted
## Catálogo de audio del juego (A90).
##
## Lee res://assets/audio/audio.json y carga pistas de música y efectos por id,
## configurando el bucle al cargar según el formato (OGG, MP3 o WAV). La zona en
## la que se juega suma el audio.json de su carpeta con set_zone() (A315).

const AUDIO_DIR := "res://assets/audio/"
const CATALOG_JSON_PATH := AUDIO_DIR + "audio.json"
const DEMO_AUDIO_DIR := "res://assets/audio_demo/"
const DEMO_CATALOG_JSON_PATH := DEMO_AUDIO_DIR + "audio.json"
const CATEGORY_MUSIC := "musica"
const CATEGORY_EFFECTS := "efectos"

static var _loaded := false
static var _valid := false
static var _entries: Array[Dictionary] = []
static var _by_id: Dictionary = {}
## Nombre de la muestra en Fusion (campo "nombre") -> id.
static var _id_by_name: Dictionary = {}
## Carpeta de datos de la zona sumada ("" = ninguna) y los ids que aportó.
static var _zone_dir := ""
static var _zone_ids: Array[String] = []
## Nombres desconocidos ya avisados (un aviso por nombre).
static var _unknown_warned: Dictionary = {}
static var _stream_cache: Dictionary = {}
## Cargas en hilo pendientes: cache_key -> {id, path, loop}.
static var _pending_loads: Dictionary = {}


static func ensure_loaded() -> bool:
	if _loaded:
		return _valid
	_loaded = true
	_valid = false
	_entries.clear()
	_by_id.clear()
	_id_by_name.clear()

	var ok_original := _load_catalog(AUDIO_DIR)
	_load_catalog(DEMO_AUDIO_DIR)

	_valid = ok_original and not _entries.is_empty()
	return _valid


## Cambia el audio de zona: quita el de la anterior y suma el audio.json de
## assets_dir, si lo trae. Una entrada con un id que ya está en el catálogo es una
## referencia a ese audio y no se repite.
static func set_zone(assets_dir: String) -> void:
	if assets_dir == _zone_dir:
		return
	ensure_loaded()
	for id in _zone_ids:
		var entry: Dictionary = _by_id[id]
		_entries.erase(entry)
		_by_id.erase(id)
		_id_by_name.erase(str(entry.get("nombre", "")))
		for loop: bool in [false, true]:
			_stream_cache.erase(_cache_key(id, loop))
			_pending_loads.erase(_cache_key(id, loop))
	_zone_ids.clear()
	_zone_dir = assets_dir
	if assets_dir != "" and FileAccess.file_exists(assets_dir.path_join("audio.json")):
		var before := _entries.size()
		_load_catalog(assets_dir + "/", true)
		for i in range(before, _entries.size()):
			_zone_ids.append(str(_entries[i]["id"]))


static func _load_catalog(dir: String, skip_known := false) -> bool:
	var json_path := dir + "audio.json"
	if not FileAccess.file_exists(json_path):
		push_error("AudioCatalog: falta %s" % json_path)
		return false

	var raw_text := FileAccess.get_file_as_string(json_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("AudioCatalog: JSON inválido en %s" % json_path)
		return false

	var data: Dictionary = parsed
	var raw_audios: Variant = data.get("audios", [])
	if typeof(raw_audios) != TYPE_ARRAY:
		push_error("AudioCatalog: falta la lista 'audios' en %s" % json_path)
		return false

	var loaded_any := false
	for item_var in (raw_audios as Array):
		if typeof(item_var) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_var
		var id := str(item.get("id", ""))
		var archivo := str(item.get("archivo", ""))
		if id == "" or archivo == "":
			continue
		if _by_id.has(id):
			if skip_known:
				continue
			push_error("AudioCatalog: id repetido '%s' en %s" % [id, json_path])
			continue
		var entry := item.duplicate(true)
		entry["path"] = dir + archivo
		_entries.append(entry)
		_by_id[id] = entry
		var sample := str(item.get("nombre", ""))
		if sample != "":
			_id_by_name[sample] = id
		loaded_any = true

	return loaded_any


static func clear_cache() -> void:
	_stream_cache.clear()
	_pending_loads.clear()


static func all_entries() -> Array[Dictionary]:
	ensure_loaded()
	return _entries.duplicate()


static func entries_by_category(category: String) -> Array[Dictionary]:
	ensure_loaded()
	var out: Array[Dictionary] = []
	for entry in _entries:
		if str(entry.get("categoria", "")) == category:
			out.append(entry)
	return out


static func music_entries() -> Array[Dictionary]:
	return entries_by_category(CATEGORY_MUSIC)


static func effect_entries() -> Array[Dictionary]:
	return entries_by_category(CATEGORY_EFFECTS)


static func has_id(id: String) -> bool:
	ensure_loaded()
	return _by_id.has(id)


## Id de una muestra dada por id o por nombre de Fusion; "" si no existe.
static func find_id(key: String) -> String:
	ensure_loaded()
	if _by_id.has(key):
		return key
	return str(_id_by_name.get(key, ""))


## Como find_id(), avisando una sola vez de cada nombre desconocido.
static func resolve(key: String) -> String:
	var id := find_id(key)
	if id == "" and not _unknown_warned.has(key):
		_unknown_warned[key] = true
		push_warning("AudioCatalog: muestra desconocida '%s'" % key)
	return id


static func is_music(key: String) -> bool:
	return str(get_entry(key).get("categoria", "")) == CATEGORY_MUSIC


## Carga los efectos de una escena (frame de Fusion) antes de que suenen.
## Devuelve cuántos cargó. La música no entra.
static func preload_scene_effects(scene: int) -> int:
	var count := 0
	for entry in effect_entries():
		for s in entry.get("escenas", []):
			if int(s) != scene:
				continue
			var looped := SampleNames.LOOPED.has(str(entry.get("nombre", "")))
			if load_stream(str(entry["id"]), looped) != null:
				count += 1
			break
	return count


static func is_cached(key: String, loop: bool = false) -> bool:
	return _stream_cache.has(_cache_key(find_id(key), loop))


## Pide la carga en hilo de una muestra (id o nombre de Fusion) para evitar
## tirones al cambiar de música. poll_preloads() pasa las terminadas a caché.
static func preload_stream_async(key: String, loop: bool = false) -> bool:
	var id := resolve(key)
	if id == "":
		return false
	var cache_key := _cache_key(id, loop)
	if _stream_cache.has(cache_key) or _pending_loads.has(cache_key):
		return true
	var base_key := _cache_key(id, not loop)
	if _stream_cache.has(base_key):
		var other := _stream_cache[base_key] as AudioStream
		if other != null:
			var copy := other.duplicate() as AudioStream
			if copy != null:
				apply_loop(copy, loop)
				_stream_cache[cache_key] = copy
				return true
	var path := resource_path(id)
	if path == "" or not ResourceLoader.exists(path):
		return false
	var err := ResourceLoader.load_threaded_request(path, "AudioStream")
	if err != OK:
		return false
	_pending_loads[cache_key] = {"id": id, "path": path, "loop": loop}
	return true


## Recoge cargas en hilo ya terminadas y las deja en la caché con su bucle: como
## mucho limit por llamada (A515: repartidas entre fotogramas), o todas con 0.
## La pista first (id o nombre) se recoge antes que las demás.
static func poll_preloads(limit := 1, first := "") -> int:
	if _pending_loads.is_empty():
		return 0
	var keys := _pending_loads.keys()
	if first != "":
		var prefix := find_id(first) + "|"
		var others := keys.filter(func(k: String) -> bool: return not k.begins_with(prefix))
		keys = keys.filter(func(k: String) -> bool: return k.begins_with(prefix))
		keys.append_array(others)
	var completed := 0
	for cache_key: String in keys:
		if limit > 0 and completed >= limit:
			break
		var info: Dictionary = _pending_loads[cache_key]
		var path := str(info["path"])
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var loaded := ResourceLoader.load_threaded_get(path) as AudioStream
			if loaded != null:
				var stream := loaded.duplicate() as AudioStream
				if stream != null:
					apply_loop(stream, bool(info["loop"]))
					_stream_cache[cache_key] = stream
					completed += 1
		_pending_loads.erase(cache_key)
	return completed


static func pending_preload_count() -> int:
	return _pending_loads.size()


## Si la pista (id o nombre) todavía espera a que la recojan.
static func is_preload_pending(key: String) -> bool:
	var id := find_id(key)
	return _pending_loads.has(_cache_key(id, false)) or _pending_loads.has(_cache_key(id, true))


static func _cache_key(id: String, loop: bool) -> String:
	return "%s|%d" % [id, 1 if loop else 0]


static func get_entry(key: String) -> Dictionary:
	var id := find_id(key)
	if id == "":
		return {}
	return _by_id[id] as Dictionary


static func resource_path(id: String) -> String:
	var entry := get_entry(id)
	if entry.is_empty():
		return ""
	return str(entry.get("path", ""))


static func duration_seconds(id: String) -> float:
	var entry := get_entry(id)
	if entry.is_empty():
		return 0.0
	return float(entry.get("duracion_ms", 0)) / 1000.0


## key: id o nombre de Fusion.
static func load_stream(key: String, loop: bool = false) -> AudioStream:
	var id := resolve(key)
	if id == "":
		return null
	var entry := get_entry(id)

	var cache_key := _cache_key(id, loop)
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key] as AudioStream

	var base_key := _cache_key(id, not loop)
	var stream: AudioStream = null
	if _stream_cache.has(base_key):
		var other := _stream_cache[base_key] as AudioStream
		if other != null:
			stream = other.duplicate() as AudioStream
	else:
		var path := str(entry.get("path", ""))
		if path == "" or not ResourceLoader.exists(path):
			push_error("AudioCatalog: falta el recurso %s" % path)
			return null
		var loaded: AudioStream = null
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			loaded = ResourceLoader.load_threaded_get(path) as AudioStream
		else:
			loaded = load(path) as AudioStream
		_pending_loads.erase(cache_key)
		if loaded == null:
			push_error("AudioCatalog: no se pudo cargar %s" % path)
			return null
		stream = loaded.duplicate() as AudioStream

	if stream == null:
		return null
	apply_loop(stream, loop)
	_stream_cache[cache_key] = stream
	return stream


static func apply_loop(stream: AudioStream, loop: bool) -> void:
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if loop:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			if wav.loop_end <= 0:
				# Duración real del recurso: vale para 8/16 bits, IMA ADPCM y QOA,
				# mono o estéreo (los datos comprimidos no dan el total de muestras).
				wav.loop_end = roundi(wav.get_length() * float(wav.mix_rate))
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
