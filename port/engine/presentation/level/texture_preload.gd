class_name TexturePreload
extends RefCounted
## Cola acotada de precarga de texturas en hilo (A516).
##
## Pide hasta MAX_IN_FLIGHT rutas a la vez con ResourceLoader.load_threaded_request,
## recoge las terminadas sin esperar y nunca pide dos veces la misma ruta.
## Al llamar finish() o al liberarse, recoge las peticiones en curso para no
## dejar ninguna pendiente.

const MAX_IN_FLIGHT := 8

## Funciones de carga; se pueden sustituir en pruebas para simular lecturas lentas.
var _request_fn: Callable
var _status_fn: Callable
var _get_fn: Callable
var _discard_fn: Callable
var _exists_fn: Callable

var _queue: Array[String] = []
var _queued := {}
var _in_flight: Array[String] = []
var _in_flight_set := {}
var _loaded := {}
var _failed := {}
var _seen := {}


func _init(hooks: Dictionary = {}) -> void:
	var direct := hooks.is_empty() and DisplayServer.get_name() == "headless"
	var req: Callable = hooks.get("request", Callable())
	var st: Callable = hooks.get("status", Callable())
	var fetch: Callable = hooks.get("get", Callable())
	var exists: Callable = hooks.get("exists", Callable())
	_request_fn = req if req.is_valid() else (TexturePreload._direct_request if direct else TexturePreload._threaded_request)
	_status_fn = st if st.is_valid() else (TexturePreload._direct_status if direct else TexturePreload._threaded_status)
	_get_fn = fetch if fetch.is_valid() else (TexturePreload._direct_get if direct else TexturePreload._threaded_get)
	_discard_fn = fetch if fetch.is_valid() else (TexturePreload._direct_discard if direct else TexturePreload._threaded_get)
	_exists_fn = exists if exists.is_valid() else TexturePreload._default_exists


## Encola rutas de textura (ignora vacías, repetidas o ya pedidas) y arranca
## peticiones hasta el tope.
func enqueue(paths: Array[String]) -> void:
	for path: String in paths:
		enqueue_one(path)
	_fill()


func enqueue_one(path: String) -> void:
	if path.is_empty() or _seen.has(path):
		return
	_seen[path] = true
	if not _call_exists(path):
		_failed[path] = true
		return
	_queue.append(path)
	_queued[path] = true


## Peticiones actualmente en curso (sin recoger todavía).
func in_flight_count() -> int:
	return _in_flight.size()


## Rutas esperando turno en la cola.
func queued_count() -> int:
	return _queue.size()


## Rutas aún pendientes (en cola o en curso).
func pending_count() -> int:
	return _queue.size() + _in_flight.size()


## Texturas ya recogidas y retenidas en la cola.
func loaded_count() -> int:
	return _loaded.size()


func is_loaded(path: String) -> bool:
	return _loaded.has(path)


func is_failed(path: String) -> bool:
	return _failed.has(path)


func is_done(path: String) -> bool:
	return _loaded.has(path) or _failed.has(path)


## true si todas las rutas indicadas ya terminaron (cargadas o fallidas).
func all_done(paths: Array[String]) -> bool:
	for path: String in paths:
		if not is_done(path):
			return false
	return true


func get_texture(path: String) -> Texture2D:
	return _loaded.get(path) as Texture2D


## Recoge las peticiones terminadas sin esperar y lanza las siguientes hasta
## el tope. Devuelve true si no queda nada pendiente en toda la cola.
func poll() -> bool:
	var i := 0
	while i < _in_flight.size():
		var path := _in_flight[i]
		var st := _call_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			i += 1
			continue
		_remove_in_flight_at(i)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_store_resource(path, _call_get(path))
		else:
			_failed[path] = true
	_fill()
	return _queue.is_empty() and _in_flight.is_empty()


## Devuelve la textura de path esperando si está en curso (o lanzándola si aún
## no se pidió). Nunca pide dos veces la misma ruta.
func wait_for(path: String) -> Texture2D:
	if _loaded.has(path):
		return _loaded[path] as Texture2D
	if _failed.has(path):
		return null
	if not _seen.has(path):
		enqueue_one(path)
		if _failed.has(path):
			return null
	if _queued.has(path):
		_queue.erase(path)
		_queued.erase(path)
		if not _start_request(path):
			return null
	if _in_flight_set.has(path):
		_in_flight.erase(path)
		_in_flight_set.erase(path)
		var st := _call_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED:
			_store_resource(path, _call_get(path))
		else:
			_failed[path] = true
	_fill()
	return _loaded.get(path) as Texture2D


## Completa todas las rutas pendientes sin superar el tope de peticiones.
func finish() -> void:
	poll()
	while not _queue.is_empty() or not _in_flight.is_empty():
		_fill()
		if _in_flight.is_empty():
			continue
		var path := _in_flight[0]
		_remove_in_flight_at(0)
		var st := _call_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED:
			_store_resource(path, _call_get(path))
		else:
			_failed[path] = true


## Completa solo las rutas indicadas (si están en cola o en curso) sin tocar el
## resto más allá de lanzar las siguientes cuando se libere hueco.
func finish_paths(paths: Array[String]) -> void:
	poll()
	for path: String in paths:
		if not is_done(path):
			wait_for(path)


## Cancela la cola y recoge cualquier petición en curso para no dejar hilos ni
## referencias pendientes al liberar una escena a medias.
func release() -> void:
	_queue.clear()
	_queued.clear()
	while not _in_flight.is_empty():
		var path: String = _in_flight.pop_back()
		_in_flight_set.erase(path)
		var st := _call_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED:
			_discard_fn.call(path)
	_loaded.clear()
	_failed.clear()
	_seen.clear()


## Suelta las texturas ya recogidas sin tocar las peticiones pendientes.
func clear_loaded() -> void:
	_loaded.clear()
	_failed.clear()


func _fill() -> void:
	while _in_flight.size() < MAX_IN_FLIGHT and not _queue.is_empty():
		var path: String = _queue.pop_front()
		_queued.erase(path)
		_start_request(path)


func _start_request(path: String) -> bool:
	var err := _call_request(path)
	if err != OK:
		_failed[path] = true
		return false
	_in_flight.append(path)
	_in_flight_set[path] = true
	return true


func _remove_in_flight_at(index: int) -> void:
	var path := _in_flight[index]
	_in_flight.remove_at(index)
	_in_flight_set.erase(path)


func _store_resource(path: String, res: Variant) -> void:
	if res is Texture2D:
		_loaded[path] = res
	else:
		_failed[path] = true


func _call_request(path: String) -> int:
	return int(_request_fn.call(path))


func _call_status(path: String) -> int:
	return int(_status_fn.call(path))


func _call_get(path: String) -> Variant:
	return _get_fn.call(path)


func _call_exists(path: String) -> bool:
	return bool(_exists_fn.call(path))


static func _threaded_request(path: String) -> int:
	return ResourceLoader.load_threaded_request(path, "Texture2D")


static func _threaded_status(path: String) -> int:
	return ResourceLoader.load_threaded_get_status(path)


static func _threaded_get(path: String) -> Variant:
	return ResourceLoader.load_threaded_get(path)


static func _direct_request(_path: String) -> int:
	return OK


static func _direct_status(_path: String) -> int:
	return ResourceLoader.THREAD_LOAD_LOADED


static func _direct_get(path: String) -> Variant:
	return ResourceLoader.load(path, "Texture2D")


static func _direct_discard(_path: String) -> void:
	pass


static func _default_exists(path: String) -> bool:
	return ResourceLoader.exists(path)


## Añade sin repetir las rutas PNG de todos los cuadros de una ficha de
## animations.json.
static func add_object_frame_paths(object: Dictionary, images_dir: String, out: Array[String], seen: Dictionary) -> void:
	for a: Dictionary in object.get("animations", []):
		for d: Dictionary in a.get("directions", []):
			for f in d.get("frames", []):
				var path := images_dir.path_join("%d.png" % int(f))
				if not seen.has(path):
					seen[path] = true
					out.append(path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_queue.clear()
		_queued.clear()
		while not _in_flight.is_empty():
			var path: String = _in_flight.pop_back()
			_in_flight_set.erase(path)
			var st := int(_status_fn.call(path))
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED:
				_discard_fn.call(path)
		_loaded.clear()
		_failed.clear()
		_seen.clear()
