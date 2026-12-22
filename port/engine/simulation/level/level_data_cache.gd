class_name LevelDataCache
extends RefCounted
## Caché en memoria de los datos estáticos de nivel bajo res:// (A137).
##
## Evita leer y analizar varias veces los mismos JSON (layout, manifiesto) y
## reconstruir el mapa de colisión o descomprimir máscaras de rampas en
## reinicios y cambios de acto. Solo guarda rutas bajo "res://" (activos
## inmutables del juego); las rutas temporales de pruebas ("user://") se leen
## siempre de disco.

static var _json_cache: Dictionary = {}
static var _collision_cache: Dictionary = {}
static var _mask_cache: Dictionary = {}


static func is_cacheable(path: String) -> bool:
	return path.begins_with("res://")


static func has_json(path: String) -> bool:
	return _json_cache.has(path)


static func put_json(path: String, data: Variant) -> void:
	if is_cacheable(path) and data != null:
		_json_cache[path] = data


## Lee y analiza un JSON. Si la ruta es de res://, reutiliza el resultado ya
## analizado. Devuelve null si el archivo no existe o el JSON no es válido.
static func get_json(path: String) -> Variant:
	var cacheable := is_cacheable(path)
	if cacheable and _json_cache.has(path):
		return _json_cache[path]
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if data == null:
		return null
	if cacheable:
		_json_cache[path] = data
	return data


static func has_collision_map(path: String) -> bool:
	return _collision_cache.has(path)


## Carga el mapa de colisión de un acto. Si la ruta es de res://, devuelve la
## instancia inmutable ya construida.
static func get_collision_map(path: String) -> LevelCollisionMap:
	var cacheable := is_cacheable(path)
	if cacheable and _collision_cache.has(path):
		return _collision_cache[path]
	var m := LevelCollisionMap.load_json(path)
	if m != null and cacheable:
		_collision_cache[path] = m
	return m


## Empieza a leer en paralelo (WorkerThreadPool) lo que aún no está en caché: el
## mapa de colisión y los JSON de un acto. Los hilos solo escriben en su propio
## hueco; lo devuelto se entrega siempre a finish_prewarm().
static func begin_prewarm(collision_path: String, json_paths: Array) -> Array:
	var jobs: Array = []
	if is_cacheable(collision_path) and not _collision_cache.has(collision_path):
		jobs.append(_start_job(_collision_cache, collision_path,
				LevelCollisionMap.load_json.bind(collision_path)))
	for path: String in json_paths:
		if is_cacheable(path) and not _json_cache.has(path) and FileAccess.file_exists(path):
			jobs.append(_start_job(_json_cache, path, _parse_file.bind(path)))
	return jobs


## Espera a las lecturas de begin_prewarm() y llena la caché en el hilo que llama.
static func finish_prewarm(jobs: Array) -> void:
	for job: Dictionary in jobs:
		WorkerThreadPool.wait_for_task_completion(job["task"])
		var value: Variant = job["slot"][0]
		if value != null:
			job["cache"][job["path"]] = value


static func _start_job(cache: Dictionary, path: String, read: Callable) -> Dictionary:
	var slot: Array = [null]
	var task := WorkerThreadPool.add_task(func() -> void: slot[0] = read.call())
	return {"cache": cache, "path": path, "slot": slot, "task": task}


static func _parse_file(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Imagen descomprimida de una máscara de objeto (rampas). Si la ruta es de
## res://, reutiliza la imagen ya descomprimida.
static func get_mask_image(path: String) -> Image:
	var cacheable := is_cacheable(path)
	if cacheable and _mask_cache.has(path):
		return _mask_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var texture := load(path) as Texture2D
	if texture == null:
		return null
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	if cacheable:
		_mask_cache[path] = image
	return image


## Vacía la caché (para mediciones en frío y pruebas).
static func clear() -> void:
	_json_cache.clear()
	_collision_cache.clear()
	_mask_cache.clear()
