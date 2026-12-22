class_name ScenePreloader
extends RefCounted
## Precarga en segundo plano de las pantallas de menú (A136).
##
## Sin autoload: el estado es estático y la pantalla activa llama a advance()
## una vez por fotograma. Pide una escena cada vez, en el orden de la ruta del
## jugador (menú principal, Opciones, Act Select, Data Select, Sound Test y el
## primer nivel), y conserva cada recurso cargado para que no se libere ni se
## vuelva a compilar.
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


## Orden de precarga, con las rutas de MenuRoutes (sin duplicarlas).
static func default_paths() -> Array[String]:
	var out: Array[String] = [
		MenuRoutes.MAIN_MENU_SCENE,
		MenuRoutes.OPTIONS_SCENE,
		MenuRoutes.ACT_SELECT_SCENE,
		MenuRoutes.DATA_SELECT_SCENE,
		MenuRoutes.SOUND_TEST_SCENE,
	]
	var first_level := MenuRoutes.first_level_scene()
	if first_level != "":
		out.append(first_level)
	return out


## Arranca la precarga. La segunda llamada no repite trabajo: devuelve false.
## paths vacío usa default_paths(). En headless solo arranca si se pide.
static func start(paths: Array = [], allow_headless := false) -> bool:
	if _started:
		return false
	if not allow_headless and DisplayServer.get_name() == "headless":
		return false
	_started = true
	_finished = false
	if paths.is_empty():
		_paths = default_paths()
	else:
		_paths.clear()
		_paths.assign(paths)
	_next = 0
	_resources.clear()
	_loaded.clear()
	_failed.clear()
	_request_current()
	return true


## Un avance por fotograma: pide la siguiente en cuanto la anterior termina.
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
	_paths.clear()
	_next = 0
	_started = false
	_finished = false
	_resources.clear()
	_loaded.clear()
	_failed.clear()
