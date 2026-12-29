extends RefCounted
## A515: con varias pistas cargadas en hilo, una llamada repartida recoge una
## sola (la del nivel primero) y flush (límite 0) las recoge todas.

const TRACKS := 4
const WAIT_MSEC := 10000


## Pistas de música del catálogo. La del nivel es la última que se pide: el
## orden de petición no puede salvarla.
func _names() -> Array[String]:
	var names: Array[String] = []
	for entry: Dictionary in AudioCatalog.music_entries().slice(0, TRACKS):
		names.append(str(entry["id"]))
	return names


## Pide las pistas y espera a que sus hilos terminen. "" si quedó listo.
func _request_and_wait() -> String:
	AudioCatalog.clear_cache()
	var names := _names()
	if names.size() != TRACKS:
		return "el catálogo no tiene %d pistas" % TRACKS
	for name: String in names:
		if not AudioCatalog.preload_stream_async(name, true):
			return "no se pudo pedir %s" % name
	var deadline := Time.get_ticks_msec() + WAIT_MSEC
	for name: String in names:
		var path := AudioCatalog.resource_path(AudioCatalog.find_id(name))
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if Time.get_ticks_msec() > deadline:
				return "el hilo de %s no terminó" % name
			OS.delay_msec(1)
	if AudioCatalog.pending_preload_count() != names.size():
		return "pendientes %d (esp %d)" % [AudioCatalog.pending_preload_count(), names.size()]
	return ""


func test_una_por_llamada_y_la_del_nivel_primero() -> Variant:
	var err := _request_and_wait()
	if err == "":
		var level_track: String = _names()[TRACKS - 1]
		var got := AudioCatalog.poll_preloads(1, level_track)
		if got != 1:
			err = "una llamada repartida recogió %d pistas" % got
		elif not AudioCatalog.is_cached(level_track, true):
			err = "la primera recogida no fue la del nivel"
		elif AudioCatalog.is_preload_pending(level_track):
			err = "la pista del nivel sigue pendiente"
		elif AudioCatalog.pending_preload_count() != TRACKS - 1:
			err = "quedan %d pendientes (esp %d)" % [AudioCatalog.pending_preload_count(), TRACKS - 1]
		elif AudioCatalog.poll_preloads() != 1:
			err = "sin argumentos (LevelMusic cada fotograma) no recogió una sola"
	AudioCatalog.clear_cache()
	return true if err == "" else err


func test_flush_recoge_todas() -> Variant:
	var err := _request_and_wait()
	if err == "":
		var got := AudioCatalog.poll_preloads(0)
		if got != TRACKS:
			err = "recogió %d de %d" % [got, TRACKS]
		elif AudioCatalog.pending_preload_count() != 0:
			err = "quedaron pendientes %d" % AudioCatalog.pending_preload_count()
	AudioCatalog.clear_cache()
	return true if err == "" else err
