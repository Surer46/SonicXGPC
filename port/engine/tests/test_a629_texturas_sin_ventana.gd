extends RefCounted
## A629: en modo headless, TexturePreload carga texturas en el hilo principal
## con ResourceLoader.load() sin usar hilos, conservando estados e interfaz.

const SAMPLE_IDS: Array[int] = [
	0, 1, 10, 1000, 10001, 10002, 10003, 10008,
	10009, 1001, 10010, 10011, 10013, 10014, 10015, 10016,
	10018, 1002,
]
const BASE_DIR := "res://assets/final_fall/images"


func _sample_paths(count: int = SAMPLE_IDS.size()) -> Array[String]:
	var out: Array[String] = []
	for i in mini(count, SAMPLE_IDS.size()):
		out.append(BASE_DIR.path_join("%d.png" % SAMPLE_IDS[i]))
	return out


func test_varias_texturas_llegan_validas() -> Variant:
	var paths := _sample_paths()
	var queue := TexturePreload.new()
	queue.enqueue(paths)
	var steps := 0
	var done := false
	while not done and steps < 20:
		done = queue.poll()
		steps += 1
	if not done:
		queue.release()
		return "no terminó en %d pasos (pendientes %d)" % [steps, queue.pending_count()]
	if queue.loaded_count() != paths.size():
		queue.release()
		return "cargadas %d de %d" % [queue.loaded_count(), paths.size()]
	for path: String in paths:
		var tex := queue.get_texture(path)
		if tex == null:
			queue.release()
			return "textura nula para %s" % path
		if tex.get_width() <= 0 or tex.get_height() <= 0:
			queue.release()
			return "tamaño vacío (%dx%d) para %s" % [tex.get_width(), tex.get_height(), path]
		if tex.get_image() == null:
			queue.release()
			return "get_image() nulo para %s" % path
	queue.release()
	return true


func test_orden_de_estados_y_presupuesto_por_paso() -> Variant:
	var paths := _sample_paths(TexturePreload.MAX_IN_FLIGHT * 2 + 2)
	var queue := TexturePreload.new()
	queue.enqueue(paths)
	if queue.in_flight_count() != TexturePreload.MAX_IN_FLIGHT:
		queue.release()
		return "tras enqueue: in_flight %d (esp %d)" % [queue.in_flight_count(), TexturePreload.MAX_IN_FLIGHT]
	if queue.queued_count() != paths.size() - TexturePreload.MAX_IN_FLIGHT:
		queue.release()
		return "tras enqueue: queued %d (esp %d)" % [queue.queued_count(), paths.size() - TexturePreload.MAX_IN_FLIGHT]
	if queue.loaded_count() != 0:
		queue.release()
		return "tras enqueue: loaded %d (esp 0)" % queue.loaded_count()
	if queue.is_done(paths[0]) or queue.is_loaded(paths[0]):
		queue.release()
		return "la primera ruta ya figuraba terminada antes de poll()"
	# Primer poll: recoge el primer lote (MAX_IN_FLIGHT) y mete el siguiente.
	if queue.poll():
		queue.release()
		return "el primer poll() marcó terminado con rutas en cola"
	if queue.loaded_count() != TexturePreload.MAX_IN_FLIGHT:
		queue.release()
		return "tras 1er poll: loaded %d (esp %d)" % [queue.loaded_count(), TexturePreload.MAX_IN_FLIGHT]
	if not queue.is_loaded(paths[0]) or queue.is_loaded(paths[paths.size() - 1]):
		queue.release()
		return "estado de rutas incorrecto tras 1er poll"
	# wait_for sobre una ruta aún en cola y finish_paths sobre el resto.
	var last_path := paths[paths.size() - 1]
	var tex := queue.wait_for(last_path)
	if tex == null or tex.get_image() == null or not queue.is_loaded(last_path):
		queue.release()
		return "wait_for() no cargó la ruta en cola"
	queue.finish_paths(paths)
	if not queue.all_done(paths) or queue.pending_count() != 0:
		queue.release()
		return "finish_paths() dejó %d pendientes" % queue.pending_count()
	queue.release()
	if queue.loaded_count() != 0 or queue.pending_count() != 0:
		return "release() dejó estado pendiente"
	return true


func test_duplicada_no_se_carga_dos_veces() -> Variant:
	var paths := _sample_paths(4)
	var queue := TexturePreload.new()
	queue.enqueue([paths[0], paths[0], paths[1]])
	queue.enqueue([paths[0]])
	if queue.pending_count() != 2 or queue.in_flight_count() != 2:
		queue.release()
		return "duplicada entró dos veces: pending=%d in_flight=%d" % [queue.pending_count(), queue.in_flight_count()]
	if not queue.poll():
		queue.release()
		return "no terminó tras poll() con 2 rutas"
	var first_tex := queue.get_texture(paths[0])
	# Pedir de nuevo una ruta ya cargada no la vuelve a encolar ni recargar.
	queue.enqueue([paths[0]])
	if queue.pending_count() != 0 or queue.in_flight_count() != 0:
		queue.release()
		return "ruta ya cargada volvió a encolarse: pending=%d" % queue.pending_count()
	var second_tex := queue.wait_for(paths[0])
	if second_tex == null or second_tex != first_tex:
		queue.release()
		return "wait_for() devolvió una textura distinta para la misma ruta"
	if queue.loaded_count() != 2:
		queue.release()
		return "loaded_count=%d (esp 2)" % queue.loaded_count()
	queue.release()
	return true
