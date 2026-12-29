class_name ObjectsPreload
extends RefCounted
## Precarga de la vista de objetos detrás de la tarjeta de acto (A514): los
## JSON de animaciones y manifiesto se leen en un hilo y las imágenes de los
## objetos se cargan repartidas, antes de que la vista arme sus datos.
##
## Uso: begin(); poll_json() mientras is_reading_json(); step_frames() hasta que
## devuelva true; release() cuando la vista ya tenga sus texturas.

## Pasos máximos esperando al hilo de JSON.
const JSON_WAIT_STEPS := 6

## LevelObjectsView.preload_sources().
var _sources := {}
var _thread: Thread = null
var _wait := 0
var _paths: Array[String] = []
var _index := 0
var _textures: Array[Texture2D] = []


## budget_usec 0 = sin hilo: todo se lee aquí mismo.
func begin(sources: Dictionary, budget_usec: int) -> void:
	release()
	_sources = sources
	var missing: Array[String] = []
	for path: String in [sources["animations"], sources["manifest"]]:
		if not PlayerAnimationData._json_cache.has(path):
			missing.append(path)
	if not missing.is_empty() and budget_usec > 0:
		_thread = Thread.new()
		if _thread.start(_read_jsons_worker.bind(missing)) == OK:
			_wait = 0
			return
		_thread = null
	for path: String in missing:
		PlayerAnimationData._read_json(path)
	_collect_frame_paths()


func is_reading_json() -> bool:
	return _thread != null


## Recoge el hilo si ya terminó (o si budget_usec es 0 o se agotó la espera).
## Devuelve true cuando los JSON están en caché.
func poll_json(budget_usec: int) -> bool:
	if _thread == null:
		return true
	if _thread.is_alive() and budget_usec > 0 and _wait < JSON_WAIT_STEPS:
		_wait += 1
		return false
	var loaded: Variant = _thread.wait_to_finish()
	_thread = null
	if typeof(loaded) == TYPE_DICTIONARY:
		for path: String in (loaded as Dictionary):
			PlayerAnimationData._json_cache[path] = (loaded as Dictionary)[path]
	_collect_frame_paths()
	return true


## Carga imágenes hasta agotar budget_usec (0 = sin tope). true al terminar.
func step_frames(budget_usec: int) -> bool:
	var t0 := Time.get_ticks_usec()
	while _index < _paths.size():
		var tex: Texture2D = load(_paths[_index])
		_index += 1
		if tex != null:
			_textures.append(tex)
		if budget_usec > 0 and (Time.get_ticks_usec() - t0) >= budget_usec:
			return false
	return true


## Suelta las rutas pendientes y las texturas retenidas.
func release() -> void:
	_paths.clear()
	_textures.clear()
	_index = 0


func _collect_frame_paths() -> void:
	release()
	var json: Variant = PlayerAnimationData._read_json(_sources["animations"])
	if typeof(json) != TYPE_DICTIONARY:
		return
	var wanted := {}
	for h: int in _sources["handles"]:
		wanted[h] = true
	var images_dir: String = _sources["images"]
	var seen := {}
	for o: Dictionary in (json as Dictionary).get("objects", []):
		if not wanted.has(int(o.get("object_handle", -1))):
			continue
		for a: Dictionary in o.get("animations", []):
			for d: Dictionary in a.get("directions", []):
				for f in d.get("frames", []):
					var path := images_dir.path_join("%d.png" % int(f))
					if not seen.has(path):
						seen[path] = true
						_paths.append(path)


static func _read_jsons_worker(paths: Array[String]) -> Dictionary:
	var out := {}
	for path: String in paths:
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) == TYPE_DICTIONARY:
			out[path] = parsed
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _thread != null:
		if _thread.is_started():
			_thread.wait_to_finish()
		_thread = null
