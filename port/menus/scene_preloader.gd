class_name ScenePreloader
extends RefCounted
## Precarga en segundo plano de las pantallas de menú y los niveles (A136, A244).
##
## Sin autoload: el estado es estático. Una vez arrancada avanza sola en cada
## fotograma (process_frame), sea cual sea la pantalla. Pide una escena cada
## vez, primero los menús y luego los niveles jugables en orden de juego, y
## conserva cada recurso cargado para que no se libere ni se vuelva a compilar.
## prioritize() adelanta la escena que el jugador tiene delante.
##
## En headless no arranca sola: las pruebas solo la lanzan con allow_headless.
## Una escena que falla se anota y se sigue con la siguiente.

static var _paths: Array[String] = []
static var _next := 0
static var _started := false
static var _finished := false
static var _resources: Array[Resource] = []
static var _loaded: Array[String] = []
static var _failed: Array[String] = []
## true si la cola la abrió require() y aún falta la ruta normal de start().
static var _only_required := false


## Orden de precarga, con las rutas de MenuRoutes y del catálogo (sin
## duplicarlas).
static func default_paths() -> Array[String]:
	var out: Array[String] = [
		MenuRoutes.MAIN_MENU_SCENE,
		MenuRoutes.OPTIONS_SCENE,
		MenuRoutes.ACT_SELECT_SCENE,
		MenuRoutes.DATA_SELECT_SCENE,
		MenuRoutes.SOUND_TEST_SCENE,
	]
	for path in MenuRoutes.level_scenes():
		if not out.has(path):
			out.append(path)
	return out


## Arranca la precarga. La segunda llamada no repite trabajo: devuelve false.
## paths vacío usa default_paths(). En headless solo arranca si se pide.
static func start(paths: Array = [], allow_headless := false) -> bool:
	if _started and not _only_required:
		return false
	if not allow_headless and DisplayServer.get_name() == "headless":
		return false
	var wanted: Array[String] = []
	if paths.is_empty():
		wanted = default_paths()
	else:
		wanted.assign(paths)
	if _only_required:
		_only_required = false
		for path in wanted:
			_enqueue(path)
		return true
	_begin(wanted)
	return true


## Pide path con la máxima prioridad, arrancando la cola si hace falta. La usa
## quien va a entrar ya en esa escena.
static func require(path: String) -> void:
	if not _started:
		_begin([path] as Array[String])
		_only_required = true
		return
	prioritize(path)


## Adelanta path al primer puesto de lo que queda (detrás de la que está en
## curso). Sin precarga arrancada no hace nada.
static func prioritize(path: String) -> void:
	if not _started or path == "" or _loaded.has(path) or _failed.has(path):
		return
	var at := _paths.find(path, _next)
	if at == _next:
		return
	if at < 0:
		_enqueue(path)
		at = _paths.find(path, _next)
		if at == _next:
			return
	_paths.remove_at(at)
	_paths.insert(_next + 1, path)


static func _begin(paths: Array[String]) -> void:
	_started = true
	_finished = false
	_only_required = false
	_paths = paths.duplicate()
	_next = 0
	_resources.clear()
	_loaded.clear()
	_failed.clear()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.process_frame.is_connected(_on_frame):
		tree.process_frame.connect(_on_frame)
	_request_current()


static func _enqueue(path: String) -> void:
	if _paths.has(path):
		return
	_paths.append(path)
	if _finished:
		_finished = false
		_next = _paths.size() - 1
		_request_current()


static func _on_frame() -> void:
	advance()


## Un avance: pide la siguiente en cuanto la anterior termina.
static func advance() -> void:
	if not _started or _finished:
		return
	var path := _paths[_next]
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var resource := ResourceLoader.load_threaded_get(path)
		if resource != null:
			_resources.append(resource)
			_loaded.append(path)
		else:
			_register_failure(path, "recurso vacío")
	else:
		_register_failure(path, "estado %d" % status)
	_next += 1
	if _next >= _paths.size():
		_finished = true
	else:
		_request_current()


static func _request_current() -> void:
	while _next < _paths.size():
		var path := _paths[_next]
		var err := ResourceLoader.load_threaded_request(path)
		if err == OK:
			return
		_register_failure(path, "error %d al pedir" % err)
		_next += 1
	_finished = true


static func _register_failure(path: String, why: String) -> void:
	_failed.append(path)
	push_warning("ScenePreloader: no se pudo precargar %s (%s)" % [path, why])


static func is_started() -> bool:
	return _started


static func is_finished() -> bool:
	return _finished


## Rutas pedidas, en orden.
static func requested_paths() -> Array[String]:
	return _paths.duplicate()


## Rutas que quedan por cargar (incluye la que está en curso).
static func pending_paths() -> Array[String]:
	var out: Array[String] = []
	for i in range(_next, _paths.size()):
		out.append(_paths[i])
	return out


static func loaded_paths() -> Array[String]:
	return _loaded.duplicate()


static func failed_paths() -> Array[String]:
	return _failed.duplicate()


## Recurso conservado para path, o null.
static func resource_for(path: String) -> Resource:
	var i := _loaded.find(path)
	if i < 0 or i >= _resources.size():
		return null
	return _resources[i]


## Vuelve al estado inicial. Solo para pruebas, con la precarga terminada.
static func reset() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.process_frame.is_connected(_on_frame):
		tree.process_frame.disconnect(_on_frame)
	_paths.clear()
	_next = 0
	_started = false
	_finished = false
	_only_required = false
	_resources.clear()
	_loaded.clear()
	_failed.clear()
