class_name AnimationPreloader
extends RefCounted
## Carga en un hilo las imágenes de las animaciones de un objeto mientras el
## principal lee otras cosas (A154).
##
## Uso: var job := AnimationPreloader.new(); job.start(handle); ... leer datos
## sin crear texturas ...; job.wait(); ... montar quien las usa. El objeto
## retiene las texturas hasta que se suelta.
##
## Un solo hilo y ninguna textura en el principal hasta wait(): el renderizador
## headless no admite crear varias a la vez. Es un Thread propio porque cargar
## desde WorkerThreadPool deja un objeto huérfano por recurso.

var _textures: Array[Resource] = []
var _thread: Thread = null


func start(handle: int) -> void:
	var paths := PackedStringArray()
	var anims: Variant = PlayerAnimationData._read_json(PlayerAnimationData.ANIMATIONS_PATH)
	var images_dir := PlayerAnimationData.MANIFEST_PATH.get_base_dir()
	var objects: Array = [] if anims == null else anims.get("objects", [])
	for obj: Dictionary in objects:
		if int(obj.get("object_handle", -1)) != handle:
			continue
		for a: Dictionary in obj.get("animations", []):
			for d: Dictionary in a.get("directions", []):
				for frame: Variant in d["frames"]:
					var path := images_dir.path_join("%d.png" % int(frame))
					if not ResourceLoader.has_cached(path):
						paths.append(path)
		break
	start_paths(paths)
	# PlayerAnimationData lo pedirá enseguida: se lee ya, solapado con el hilo.
	PlayerAnimationData._read_json(PlayerAnimationData.MANIFEST_PATH)


## A245: las mismas garantías para una lista de recursos cualquiera.
func start_paths(paths: PackedStringArray) -> void:
	if not paths.is_empty():
		_thread = Thread.new()
		_thread.start(_load.bind(paths))


## Lo cargado; solo después de wait().
func resources() -> Array[Resource]:
	return _textures.duplicate()


## true si wait() ya no bloquearía.
func is_ready() -> bool:
	return _thread == null or not _thread.is_alive()


func wait() -> void:
	if _thread == null:
		return
	_thread.wait_to_finish()
	_thread = null


func _load(paths: PackedStringArray) -> void:
	for path in paths:
		_textures.append(load(path))
