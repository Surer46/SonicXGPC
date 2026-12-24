extends Node2D
## Escena jugable de un acto con terreno: el montaje común a todas las zonas.
##
## Instancia level.tscn (mapa de colisión, agua, objetos y cámara), un jugador
## con HumanInput en el inicio del acto, un LevelDecor con el decorado del
## layout y un LevelParallax con su fondo. El orden de dibujo lo dan los
## z_index (ver level_decor.gd y level_parallax.gd). La cámara es la del nivel:
## sigue al primer jugador. Si la escena se juega sola (el caso "first" de
## _ready) monta antes la tarjeta del acto (A70); mientras está, el nivel no
## avanza.
##
## Cada acto solo declara sus datos: extiende este guion, llama a _declare() en
## _init() y sobrescribe _create_zone() y _start_act_card().
##
## No cambia la física: el dibujo no toca el nivel ni al jugador.

const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const DECOR_SCRIPT := preload("res://engine/presentation/level/level_decor.gd")
const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")

const WATER := "res://assets/water/water.json"

var level: Level = null
var decor: Node2D = null
var parallax: Node2D = null
## Sprites de los objetos (A21); solo con decorado.
var objects_view: LevelObjectsView = null
## HUD (A26); solo con decorado.
var hud: LevelHud = null
## Controles táctiles (A78); solo con decorado.
var touch_controls: TouchControls = null
var player: Player = null
## Tarjeta del acto (A70); null si la escena no se juega sola.
var act_card: ActCard = null
var _act_loader: ActLoader = null

var _act_name := ""
var _collision_path := ""
var _layout_path := ""
var _frame := 0
var _start_facing_left := false
## A167: solo la escena que se juega sola sigue a la ventana; una sesión o un
## replay conservan la pantalla con la que se armaron.
var _follows_window := false
## A174: la tarjeta del acto está en pantalla. La música del nivel suena y los
## efectos no; se lo dice ActLoader/LevelAudio, que no miran el árbol.
var _presentation := false


## Datos del acto. frame: frame de Fusion; facing_left: hacia dónde mira el
## jugador al empezar.
func _declare(act_name: String, collision: String, layout: String, frame: int,
		facing_left := false) -> void:
	_act_name = act_name
	_collision_path = collision
	_layout_path = layout
	_frame = frame
	_start_facing_left = facing_left


## Datos que LevelGate lee en hilo antes de entrar (A244).
func prewarm_paths() -> Dictionary:
	return {"collision": _collision_path,
			"json": [_layout_path, ObjectLoader.manifest_path_for(_layout_path), WATER]}


## Reglas de la zona para este acto.
func _create_zone() -> ZoneRules:
	return null


## Monta la tarjeta del acto y pausa el nivel; null si el acto no tiene.
func _start_act_card() -> ActCard:
	return null


func _ready() -> void:
	var first := level == null
	if not first:
		return
	# Al jugarse sola, monta simulación y tarjeta en el primer fotograma y
	# reparte el dibujo y el audio en fotogramas siguientes detrás del telón
	# opaco de ActCard (A137). Si alguien llamó setup() antes (pruebas,
	# replays), ya quedó armado de una vez.
	# Por el bucle principal: las pruebas llaman a _ready() fuera del árbol.
	LevelZoneCache.watch(Engine.get_main_loop() as SceneTree)
	if not _setup_simulation(Vector2i.ZERO, true, null):
		return
	LevelSession.attach(self)
	if level != null and level.camera != null:
		LevelPause.attach(self)
		ScreenMode.apply(get_window(), level.camera.screen_size())
		_follows_window = true
		act_card = _start_act_card()
		_presentation = act_card != null
		_act_loader = ActLoader.new()
		_act_loader.start(self, _act_name, _layout_path)
		if act_card != null:
			act_card.finished.connect(_on_act_card_finished)
		else:
			_act_loader.flush()
			_prepare_cutscene()


## A167: nueva vista a mitad de nivel. Entre ticks: se llama desde _process().
func resize_view(view: Vector2i) -> void:
	level.camera.resize(view)
	level.screen_size_override = view
	level._apply_all_bounds()
	if parallax != null:
		parallax.step(level)
	if is_instance_valid(touch_controls):
		touch_controls.view_size = view
	if is_instance_valid(hud):
		hud.sync_touch_layout()


func _process(_delta: float) -> void:
	if _follows_window:
		var view := ScreenMode.follow_window(get_window(), level.camera.screen_size())
		if view != Vector2i.ZERO:
			resize_view(view)
	if _act_loader == null or _act_loader.is_done():
		return
	if act_card != null and is_instance_valid(act_card) and act_card.tick >= ActCard.DRIFT_END - 2:
		_act_loader.flush()
		return
	_act_loader.step()


func _on_act_card_finished() -> void:
	_presentation = false
	if _act_loader != null:
		_act_loader.set_presentation(false)
	flush_staged_setup()
	if is_instance_valid(touch_controls):
		touch_controls.suppressed = false
	if is_instance_valid(hud):
		hud.sync_touch_layout()
	_prepare_cutscene()


## A245: si tras este acto va una cinemática, se carga mientras se juega.
func _prepare_cutscene() -> void:
	var next := ActCatalog.cutscene_after(scene_file_path)
	if next != "" and ActCatalog.scene_exists(next):
		LevelGate.prepare_ahead(next)


## A174: ¿está la tarjeta de presentación en pantalla? Lo consulta el montaje
## de audio; no se deduce de los nodos del árbol.
func is_presenting() -> bool:
	return _presentation


func is_staged_setup_complete() -> bool:
	return _act_loader == null or _act_loader.is_done()


func step_staged_setup() -> bool:
	if _act_loader == null:
		return true
	return _act_loader.step()


## Etapa pendiente del montaje repartido (medidas).
func staged_stage_name() -> String:
	return "DONE" if _act_loader == null else _act_loader.stage_name()


func flush_staged_setup() -> void:
	if _act_loader != null and not _act_loader.is_done():
		_act_loader.flush()


## Arma la escena de una vez. Idempotente: si ya está armada no hace nada y
## devuelve true. p_screen: tamaño de pantalla (replays y pruebas); ZERO = el
## del modo de pantalla (ScreenMode, con --aspect). p_decor = false omite el
## decorado, el parallax, los objetos y el HUD. p_input: fuente de entrada del
## jugador (null = HumanInput).
func setup(p_screen := Vector2i.ZERO, p_decor := true, p_input: InputSource = null) -> bool:
	if level != null:
		flush_staged_setup()
		return level.loaded
	if not _setup_simulation(p_screen, p_decor, p_input):
		return false
	if p_decor:
		var loader := ActLoader.new()
		loader.start(self, _act_name, _layout_path)
		loader.flush()
	return player != null


func _setup_simulation(p_screen: Vector2i, p_decor: bool, p_input: InputSource) -> bool:
	LevelZoneCache.enter(LevelZoneCache.zone_of(self))
	# El primer fotograma lee a la vez los datos del acto y las imágenes del
	# jugador.
	var reads := LevelDataCache.begin_prewarm(_collision_path,
			[_layout_path, ObjectLoader.manifest_path_for(_layout_path)])
	# Las retiene hasta que el jugador las tenga.
	var player_images := AnimationPreloader.new()
	player_images.start(PlayerAnimator.SONIC_OBJECT_HANDLE)
	LevelDataCache.finish_prewarm(reads)
	player_images.wait()
	return _build_level(p_screen, p_decor, p_input)


func _build_level(p_screen: Vector2i, p_decor: bool, p_input: InputSource) -> bool:
	if p_decor:
		decor = DECOR_SCRIPT.new()
		decor.name = "Decor"
		add_child(decor)
		parallax = PARALLAX_SCRIPT.new()
		parallax.name = "Parallax"
		add_child(parallax)
	level = LEVEL_SCENE.instantiate()
	level.name = "Level"
	level.zone = _create_zone()
	level.screen_size_override = p_screen if p_screen != Vector2i.ZERO \
			else ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	add_child(level)
	if not level.load_level(_collision_path, WATER, _frame, level.zone.start_position, _layout_path):
		return false
	player = level.add_start_player(p_input if p_input != null else HumanInput.new())
	if player != null and _start_facing_left:
		player.facing_left = true
	# El fondo lo arma ActLoader, como el resto del dibujo (A244).
	return player != null


func _after_level_tick() -> void:
	parallax.step(level)
	objects_view.tick()
	hud.tick()
