class_name LevelGate
extends CanvasLayer
## Entrada a un nivel o cinemática sin congelar la pantalla (A244).
##
## La escena se pide en hilo a ScenePreloader y, si es un acto con terreno, sus
## datos e imágenes del jugador se leen también en hilo. Solo con todo listo se
## cambia de escena. Mientras falte algo, este nodo (hijo de root) funde la
## pantalla de blanco a negro, el color con el que empieza la tarjeta del acto.
## Si ya está todo listo no se monta nada y no se añade tiempo.
##
## Quien sabe antes adónde va (el fundido de un menú) llama a prepare().

const LEVELS_DIR := "res://levels/"
const GATE_LAYER := 200
## Fotogramas del fundido de blanco a negro mientras se espera.
const DARKEN_FRAMES := 20

## Fases de la preparación.
enum Step { SCENE, DATA, IMAGES, READY, FAILED }


## Preparación de una escena. Avanza sin bloquear: advance() en cada fotograma.
class Job:
	extends RefCounted

	var path := ""
	var scene: PackedScene = null
	var step: int = Step.SCENE
	var _reads: Array = []
	var _tasks: Array[int] = []
	var _images: AnimationPreloader = null
	## Los actos con terreno traen además las imágenes del jugador.
	var _with_player := false

	func _init(p_path: String) -> void:
		path = p_path
		ScenePreloader.require(path)

	func is_done() -> bool:
		return step == Step.READY or step == Step.FAILED

	func advance() -> void:
		match step:
			Step.SCENE:
				_wait_scene()
			Step.DATA:
				for task in _tasks:
					if not WorkerThreadPool.is_task_completed(task):
						return
				for read: Dictionary in _reads:
					if not WorkerThreadPool.is_task_completed(read["task"]):
						return
				_finish_reads()
				if not _with_player:
					step = Step.READY
					return
				_images = AnimationPreloader.new()
				_images.start(PlayerAnimator.SONIC_OBJECT_HANDLE)
				step = Step.IMAGES
			Step.IMAGES:
				# AnimationPreloader solo ofrece wait(), que bloquea.
				var thread: Thread = _images._thread
				if thread == null or not thread.is_alive():
					_images.wait()
					step = Step.READY

	## Suelta lo que haya retenido; espera a los hilos que queden.
	func release() -> void:
		_finish_reads()
		if _images != null:
			_images.wait()
		_images = null
		scene = null

	func _wait_scene() -> void:
		ScenePreloader.advance()
		if ScenePreloader.failed_paths().has(path):
			step = Step.FAILED
			return
		scene = ScenePreloader.resource_for(path) as PackedScene
		if scene == null:
			return
		var probe := scene.instantiate()
		if not probe.has_method("prewarm_paths"):
			probe.free()
			step = Step.READY
			return
		var paths: Dictionary = probe.call("prewarm_paths")
		LevelZoneCache.enter(LevelZoneCache.zone_of(probe))
		probe.free()
		_with_player = str(paths["collision"]) != ""
		_reads = LevelDataCache.begin_prewarm(str(paths["collision"]), paths["json"])
		for json: String in [PlayerAnimationData.ANIMATIONS_PATH, PlayerAnimationData.MANIFEST_PATH]:
			_tasks.append(WorkerThreadPool.add_task(
					func() -> void: PlayerAnimationData._read_json(json)))
		step = Step.DATA

	func _finish_reads() -> void:
		for task in _tasks:
			WorkerThreadPool.wait_for_task_completion(task)
		_tasks.clear()
		LevelDataCache.finish_prewarm(_reads)
		_reads = []


static var _job: Job = null

var _rect: ColorRect = null
var _waited := 0
var _target: Job = null


## Empieza a preparar path (si es un nivel) sin cambiar de escena.
static func prepare(path: String) -> void:
	if not path.begins_with(LEVELS_DIR):
		return
	if _job != null and _job.path == path:
		return
	if _job != null:
		_job.release()
	_job = Job.new(path)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.process_frame.is_connected(_pump):
		tree.process_frame.connect(_pump)


## La preparación en curso, o null.
static func job() -> Job:
	return _job


## Cambia a path: al instante si está listo, y si no, tras el fundido de espera.
## Lo que no es un nivel (los menús) cambia como siempre.
static func go(tree: SceneTree, path: String) -> void:
	if not path.begins_with(LEVELS_DIR):
		tree.change_scene_to_file(path)
		return
	prepare(path)
	_job.advance()
	var gate := LevelGate.new()
	gate._target = _job
	gate.layer = GATE_LAYER
	gate.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(gate)
	if _job.is_done():
		gate._enter()


## Vuelve al estado inicial (pruebas).
static func reset() -> void:
	if _job != null:
		_job.release()
	_job = null
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.process_frame.is_connected(_pump):
		tree.process_frame.disconnect(_pump)


static func _pump() -> void:
	if _job != null:
		_job.advance()


func _process(_delta: float) -> void:
	if _target == null:
		return
	if _target.is_done():
		_enter()
		return
	if _rect == null:
		_rect = ColorRect.new()
		_rect.color = Color.WHITE
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_rect)
	_waited += 1
	_rect.color = Color.WHITE.lerp(Color.BLACK, minf(1.0, float(_waited) / DARKEN_FRAMES))


func _enter() -> void:
	var entering := _target
	_target = null
	var tree := get_tree()
	# Lo retenido se suelta cuando la escena nueva ya se armó con ello.
	tree.scene_changed.connect(_on_entered.bind(entering), CONNECT_ONE_SHOT)
	if entering.step == Step.READY:
		tree.change_scene_to_packed(entering.scene)
	else:
		tree.change_scene_to_file(entering.path)


func _on_entered(entered: Job) -> void:
	entered.release()
	if _job == entered:
		_job = null
		var tree := get_tree()
		if tree.process_frame.is_connected(_pump):
			tree.process_frame.disconnect(_pump)
	queue_free()
