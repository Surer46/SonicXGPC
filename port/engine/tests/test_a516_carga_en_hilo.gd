extends RefCounted
## A516: cola acotada de precarga de texturas en hilo (TexturePreload).
##
## Comprueba con una carga simulada (sin esperas reales ni límites en ms):
## - nunca hay más peticiones en curso que MAX_IN_FLIGHT;
## - todas las rutas se recogen al terminar;
## - finish() a medias deja todo cargado;
## - release() a medias no deja peticiones pendientes;
## - ninguna ruta se pide dos veces (incluso con duplicados o wait_for()).


class FakeLoader extends RefCounted:
	var delay_by_path := {}
	var default_delay := 2
	var missing := {}
	var in_flight := {}
	var max_in_flight := 0
	var request_counts := {}
	var get_counts := {}
	var texture := ImageTexture.new()

	func hooks() -> Dictionary:
		return {
			"request": Callable(self, "_request"),
			"status": Callable(self, "_status"),
			"get": Callable(self, "_fetch"),
			"exists": Callable(self, "_exists"),
		}

	func advance() -> void:
		for path: String in in_flight.keys():
			in_flight[path] = maxi(0, int(in_flight[path]) - 1)

	func duplicate_requests() -> Array[String]:
		var out: Array[String] = []
		for path: String in request_counts:
			if int(request_counts[path]) > 1:
				out.append(path)
		return out

	func _exists(path: String) -> bool:
		return not missing.has(path)

	func _request(path: String) -> int:
		request_counts[path] = int(request_counts.get(path, 0)) + 1
		in_flight[path] = int(delay_by_path.get(path, default_delay))
		if in_flight.size() > max_in_flight:
			max_in_flight = in_flight.size()
		return OK

	func _status(path: String) -> int:
		if not in_flight.has(path):
			return ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		return ResourceLoader.THREAD_LOAD_LOADED if int(in_flight[path]) <= 0 \
				else ResourceLoader.THREAD_LOAD_IN_PROGRESS

	func _fetch(path: String) -> Variant:
		get_counts[path] = int(get_counts.get(path, 0)) + 1
		in_flight.erase(path)
		return texture


func _make_paths(count: int) -> Array[String]:
	var out: Array[String] = []
	for i in count:
		out.append("res://fake/%d.png" % i)
	return out


func test_tope_y_recoge_todas_sin_duplicados() -> Variant:
	var fake := FakeLoader.new()
	var total := TexturePreload.MAX_IN_FLIGHT * 3 + 3
	var paths := _make_paths(total)
	var queue := TexturePreload.new(fake.hooks())
	# Añade duplicados para comprobar que nunca se piden dos veces.
	queue.enqueue(paths)
	queue.enqueue(paths.slice(0, 5))
	var steps := 0
	var done := false
	while not done and steps < 40:
		if fake.in_flight.size() > TexturePreload.MAX_IN_FLIGHT:
			return "en curso %d > tope %d" % [fake.in_flight.size(), TexturePreload.MAX_IN_FLIGHT]
		fake.advance()
		done = queue.poll()
		steps += 1
	if not done:
		return "no terminó en %d pasos (pendientes %d)" % [steps, queue.pending_count()]
	if fake.max_in_flight > TexturePreload.MAX_IN_FLIGHT:
		return "máximo en curso %d > tope %d" % [fake.max_in_flight, TexturePreload.MAX_IN_FLIGHT]
	if fake.max_in_flight != TexturePreload.MAX_IN_FLIGHT:
		return "máximo en curso %d (esp %d)" % [fake.max_in_flight, TexturePreload.MAX_IN_FLIGHT]
	if queue.loaded_count() != total:
		return "recogidas %d de %d" % [queue.loaded_count(), total]
	if not queue.all_done(paths):
		return "all_done() dio false tras completar"
	if not fake.in_flight.is_empty():
		return "quedaron %d peticiones sin recoger" % fake.in_flight.size()
	var dups := fake.duplicate_requests()
	if not dups.is_empty():
		return "rutas pedidas dos veces: %s" % str(dups)
	return true


func test_finish_a_medias_carga_todo() -> Variant:
	var fake := FakeLoader.new()
	fake.default_delay = 5
	var total := TexturePreload.MAX_IN_FLIGHT * 2 + 2
	var paths := _make_paths(total)
	var queue := TexturePreload.new(fake.hooks())
	queue.enqueue(paths)
	fake.advance()
	# Avanza a medias antes de llamar finish().
	if queue.poll():
		return "terminó antes de tiempo con lectura lenta"
	if queue.pending_count() == 0:
		return "no quedaron pendientes antes de finish()"
	queue.finish()
	if queue.pending_count() != 0:
		return "pending_count()=%d tras finish()" % queue.pending_count()
	if queue.loaded_count() != total:
		return "cargadas %d de %d tras finish()" % [queue.loaded_count(), total]
	if not fake.in_flight.is_empty():
		return "quedaron %d peticiones sin recoger tras finish()" % fake.in_flight.size()
	if fake.max_in_flight > TexturePreload.MAX_IN_FLIGHT:
		return "máximo en curso %d > tope %d" % [fake.max_in_flight, TexturePreload.MAX_IN_FLIGHT]
	var dups := fake.duplicate_requests()
	if not dups.is_empty():
		return "rutas pedidas dos veces en finish(): %s" % str(dups)
	return true


func test_wait_for_reutiliza_peticion_en_curso() -> Variant:
	var fake := FakeLoader.new()
	fake.default_delay = 10
	var paths := _make_paths(TexturePreload.MAX_IN_FLIGHT + 2)
	var queue := TexturePreload.new(fake.hooks())
	queue.enqueue(paths)
	# Una ruta en curso y otra aún en cola.
	var tex_in_flight := queue.wait_for(paths[0])
	var tex_queued := queue.wait_for(paths[paths.size() - 1])
	if tex_in_flight == null or tex_queued == null:
		return "wait_for() devolvió null"
	queue.finish()
	var dups := fake.duplicate_requests()
	if not dups.is_empty():
		return "wait_for() pidió rutas dos veces: %s" % str(dups)
	return true


func test_liberar_a_medias_no_deja_pendientes() -> Variant:
	var fake := FakeLoader.new()
	fake.default_delay = 10
	var paths := _make_paths(TexturePreload.MAX_IN_FLIGHT * 2 + 1)
	var queue := TexturePreload.new(fake.hooks())
	queue.enqueue(paths)
	if fake.in_flight.size() != TexturePreload.MAX_IN_FLIGHT:
		return "en curso %d (esp %d)" % [fake.in_flight.size(), TexturePreload.MAX_IN_FLIGHT]
	queue.release()
	if queue.pending_count() != 0:
		return "pending_count()=%d tras release()" % queue.pending_count()
	if not fake.in_flight.is_empty():
		return "quedaron %d peticiones en curso tras release()" % fake.in_flight.size()
	var dups := fake.duplicate_requests()
	if not dups.is_empty():
		return "release() pidió rutas dos veces: %s" % str(dups)
	return true


func test_ruta_faltante_no_se_pide() -> Variant:
	var fake := FakeLoader.new()
	var paths := _make_paths(3)
	fake.missing[paths[1]] = true
	var queue := TexturePreload.new(fake.hooks())
	queue.enqueue(paths)
	queue.finish()
	if fake.request_counts.has(paths[1]):
		return "se pidió una ruta que no existe"
	if not queue.is_failed(paths[1]):
		return "la ruta faltante no quedó marcada como fallida"
	if not queue.is_loaded(paths[0]) or not queue.is_loaded(paths[2]):
		return "no se cargaron las rutas válidas"
	return true
