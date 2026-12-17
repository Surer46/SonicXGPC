class_name AudioCatalog
extends RefCounted
## Catálogo de audio del juego (A90).
##
## Lee res://assets/audio/audio.json y carga pistas de música y efectos por id,
## configurando el bucle al cargar según el formato (OGG, MP3 o WAV).

const AUDIO_DIR := "res://assets/audio/"
const CATALOG_JSON_PATH := AUDIO_DIR + "audio.json"
const CATEGORY_MUSIC := "musica"
const CATEGORY_EFFECTS := "efectos"

static var _loaded := false
static var _valid := false
static var _entries: Array[Dictionary] = []
static var _by_id: Dictionary = {}
static var _stream_cache: Dictionary = {}


static func ensure_loaded() -> bool:
	if _loaded:
		return _valid
	_loaded = true
	_valid = false
	_entries.clear()
	_by_id.clear()

	if not FileAccess.file_exists(CATALOG_JSON_PATH):
		push_error("AudioCatalog: falta %s" % CATALOG_JSON_PATH)
		return false

	var raw_text := FileAccess.get_file_as_string(CATALOG_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("AudioCatalog: JSON inválido en %s" % CATALOG_JSON_PATH)
		return false

	var data: Dictionary = parsed
	var raw_audios: Variant = data.get("audios", [])
	if typeof(raw_audios) != TYPE_ARRAY:
		push_error("AudioCatalog: falta la lista 'audios' en %s" % CATALOG_JSON_PATH)
		return false

	for item_var in (raw_audios as Array):
		if typeof(item_var) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_var
		var id := str(item.get("id", ""))
		var archivo := str(item.get("archivo", ""))
		if id == "" or archivo == "":
			continue
		var entry := item.duplicate(true)
		entry["path"] = AUDIO_DIR + archivo
		_entries.append(entry)
		_by_id[id] = entry

	_valid = not _entries.is_empty()
	return _valid


static func clear_cache() -> void:
	_stream_cache.clear()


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


static func get_entry(id: String) -> Dictionary:
	ensure_loaded()
	if not _by_id.has(id):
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


static func load_stream(id: String, loop: bool = false) -> AudioStream:
	var entry := get_entry(id)
	if entry.is_empty():
		push_error("AudioCatalog: id desconocido '%s'" % id)
		return null

	var cache_key := "%s|%d" % [id, 1 if loop else 0]
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key] as AudioStream

	var base_key := "%s|%d" % [id, 0 if loop else 1]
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
		var loaded := load(path) as AudioStream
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
				var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
				var channels := 2 if wav.stereo else 1
				@warning_ignore("integer_division")
				wav.loop_end = wav.data.size() / maxi(bytes_per_sample * channels, 1)
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
