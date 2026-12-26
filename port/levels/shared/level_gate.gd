class_name LevelGate
extends CanvasLayer
## Entrada a un nivel o cinemática sin congelar la pantalla (A244).
##
## La escena se pide en hilo a ScenePreloader y, si es un acto con terreno, sus
## datos e imágenes del jugador se leen también en hilo. Solo con todo listo se
## cambia de escena. Mientras falte algo, este nodo (hijo de root) funde la
## pantalla de blanco a negro. Si ya está todo listo no se monta nada y no se
## añade tiempo.
##
## A271: hacia un acto con tarjeta de presentación siempre se oscurece antes,
## del todo y aunque ya esté cargado: una capa negra cuyo alfa sube sobre lo que
## haya en pantalla, con la escena que se deja detenida y sin sonido.
## A352: go() acepta además darken_frames > 0 para aplicar ese mismo fundido a
## negro con la duración indicada en cualquier transición.
##
## Quien sabe antes adónde va (el fundido de un menú) llama a prepare().
## A245: prepare_ahead() lo hace mientras se juega el nivel anterior; una
## cinemática declara además sus imágenes y sonidos, y los recoge al entrar.

const LEVELS_DIR := "res://levels/"
const GATE_LAYER := 200
## Fotogramas del fundido de blanco a negro mientras se espera.
const DARKEN_FRAMES := 20
## Fotogramas del fundido a negro previo a la tarjeta de un acto (A271).
const CARD_FADE_FRAMES := 30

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
	## A245: imágenes (Callable que da las rutas) y sonidos propios de la escena.
	var _textures := Callable()
	var _audio: Array = []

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
				_start_assets()
				step = Step.IMAGES
			Step.IMAGES:
				if not _audio.is_empty():
					AudioCatalog.poll_preloads()
					if AudioCatalog.pending_preload_count() > 0:
						return
				if _images == null or _images.is_ready():
					if _images != null:
						_images.wait()
					step = Step.READY

	## Imágenes ya cargadas; vacío si aún no terminó.
	func resources() -> Array[Resource]:
		var none: Array[Resource] = []
		return _images.resources() if step == Step.READY and _images != null else none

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
		_with_player = str(paths["collision"]) != ""
		# Solo el terreno ocupa la caché de zona: preparar una cinemática
		# mientras se juega no puede soltar la del nivel en curso.
		if _with_player:
			LevelZoneCache.enter(LevelZoneCache.zone_of(probe))
		probe.free()
		_textures = paths.get("textures", Callable())
		_audio = paths.get("audio", [])
		_reads = LevelDataCache.begin_prewarm(str(paths["collision"]), paths["json"])
		for json: String in [PlayerAnimationData.ANIMATIONS_PATH, PlayerAnimationData.MANIFEST_PATH]:
			_tasks.append(WorkerThreadPool.add_task(
					func() -> void: PlayerAnimationData._read_json(json)))
		step = Step.DATA

	func _start_assets() -> void:
		if _with_player:
			_images = AnimationPreloader.new()
			_images.start(PlayerArt.handle_for(
					CharacterCatalog.code_of(MenuRoutes.selected_character())))
		elif _textures.is_valid():
			_images = AnimationPreloader.new()
			_images.start_paths(_textures.call())
		for id: String in _audio:
			AudioCatalog.preload_stream_async(id)

	func _finish_reads() -> void:
		for task in _tasks:
			WorkerThreadPool.wait_for_task_completion(task)
		_tasks.clear()
		LevelDataCache.finish_prewarm(_reads)
		_reads = []


static var _job: Job = null
## Color con que quedó la pantalla al cambiar de escena, si hubo fundido.
static var _shown: Variant = null
## Las pruebas lo activan para que prepare_ahead() actúe en headless.
static var ahead_in_headless := false

var _rect: ColorRect = null
var _waited: int = 0
var _target: Job = null
## Fotogramas del fundido a negro previo al cambio (0 = sin fundido forzado).
var _darken_frames: int = 0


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


## Como prepare(), para quien juega y aún no va a ninguna parte. En headless no
## hace nada, igual que ScenePreloader.
static func prepare_ahead(path: String) -> void:
	if DisplayServer.get_name() == "headless" and not ahead_in_headless:
		return
	prepare(path)


## Lo que se cargó para path: quien entra lo retiene mientras monta.
static func held_resources(path: String) -> Array[Resource]:
	var none: Array[Resource] = []
	return _job.resources() if _job != null and _job.path == path else none


## Color que la escena nueva encuentra en pantalla; fallback si no hubo fundido.
static func entry_color(fallback: Color) -> Color:
	return fallback if _shown == null else _shown


## La preparación en curso, o null.
static func job() -> Job:
	return _job


## Cambia a path. Si darken_frames > 0 (o el destino es un acto con tarjeta y
## darken_frames == 0), oscurece a negro sobre la escena detenida y callada; en
## caso contrario entra al instante si está lista o funde de blanco a negro
## mientras carga. Lo que no es un nivel (los menús) cambia como siempre.
static func go(tree: SceneTree, path: String, darken_frames: int = 0) -> void:
	if not path.begins_with(LEVELS_DIR):
		tree.change_scene_to_file(path)
		return
	prepare(path)
	_job.advance()
	var gate := LevelGate.new()
	gate._target = _job
	gate.layer = GATE_LAYER
	gate.process_mode = Node.PROCESS_MODE_ALWAYS
	var fade_frames: int = darken_frames
	if fade_frames <= 0 and not LevelSession.progress_for_scene(path).is_empty():
		fade_frames = CARD_FADE_FRAMES
	gate._darken_frames = fade_frames
	tree.root.add_child(gate)
	if gate._darken_frames > 0:
		gate._hush(tree.current_scene)
		gate._add_rect(Color(Color.BLACK, 0.0))
	elif _job.is_done():
		gate._enter()


## Vuelve al estado inicial (pruebas).
static func reset() -> void:
	if _job != null:
		_job.release()
	_job = null
	_shown = null
	ahead_in_headless = false
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.process_frame.is_connected(_pump):
		tree.process_frame.disconnect(_pump)


static func _pump() -> void:
	if _job != null:
		_job.advance()


func _physics_process(_delta: float) -> void:
	if _target != null and advance_fade():
		_enter()


## Un tick de espera; true cuando ya se puede cambiar de escena.
func advance_fade() -> bool:
	if _darken_frames > 0:
		if _waited >= _darken_frames:
			return _target.is_done()
		_waited += 1
		_rect.color.a = float(_waited) / float(_darken_frames)
		return false
	if _target.is_done():
		return true
	if _rect == null:
		_add_rect(Color.WHITE)
	_waited += 1
	_rect.color = Color.WHITE.lerp(Color.BLACK, minf(1.0, float(_waited) / DARKEN_FRAMES))
	return false


## Color actual de la capa; transparente si no se montó.
func veil_color() -> Color:
	return Color.TRANSPARENT if _rect == null else _rect.color


func _add_rect(color: Color) -> void:
	_rect = ColorRect.new()
	_rect.color = color
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


## A271: la escena que se deja no avanza, no atiende entradas y no suena
## mientras se oscurece.
func _hush(leaving: Node) -> void:
	if leaving != null:
		leaving.process_mode = Node.PROCESS_MODE_DISABLED
	GameAudio.shared().stop_music()
	GameAudio.shared().stop_effects()


func _enter() -> void:
	var entering := _target
	_target = null
	_shown = null if _rect == null else _rect.color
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
