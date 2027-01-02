extends Node2D
## Escena jugable de un acto con terreno: el montaje común a todas las zonas.
##
## Instancia level.tscn (mapa de colisión, agua, objetos y cámara), un jugador
## con HumanInput en el inicio del acto, un LevelDecor con el decorado del
## layout y un LevelParallax con su fondo. El orden de dibujo lo dan los
## z_index (ver level_decor.gd y level_parallax.gd). La cámara es la del nivel:
## sigue al primer jugador. Si la escena se juega sola (el caso "first" de
## _ready) monta antes la tarjeta del acto (A70); el nivel echa a andar por
## debajo de ella (A513) y el jugador toma el control cuando termina. A271: esa escena vuelve a presentarse cuando su jugador reaparece:
## al morir la oscurece un telón propio que llega a negro cuando acaba la espera.
##
## Cada acto solo declara sus datos: extiende este guion, llama a _declare() en
## _init() y sobrescribe _create_zone() (de ahí salen las rutas de sus datos y lo
## que el acto tiene) y _start_act_card().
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
## Tinte y superficie del agua (A479); null en un acto sin agua.
var water_view: LevelWaterView = null
## HUD (A26); solo con decorado.
var hud: LevelHud = null
## Controles táctiles (A78); solo con decorado.
var touch_controls: TouchControls = null
var player: Player = null
## Tarjeta del acto (A70); null si la escena no se juega sola.
var act_card: ActCard = null
## A359: false en la vista previa del editor de posiciones: el nivel no monta su
## audio y la música del menú sigue. Se fija antes de setup().
var with_audio := true
var _act_loader: ActLoader = null

var _act_name := ""
var _rules: ZoneRules = null
var _collision_path := ""
var _layout_path := ""
var _frame := 0
var _start_facing_left := false
## A167: solo la escena que se juega sola sigue a la ventana; una sesión o un
## replay conservan la pantalla con la que se armaron.
var _follows_window := false
## Entrada de quien juega; null en replays y pruebas, que traen la suya.
var _human_input: HumanInput = null
## A174: la tarjeta del acto está en pantalla. La música del nivel suena y los
## efectos no; se lo dice ActLoader/LevelAudio, que no miran el árbol.
var _presentation := false
## A271: telón negro bajo la tarjeta; null si la escena no se juega sola.
var _curtain: ColorRect = null
var _curtain_frame := 0
## Lo que se hace cuando el telón termina de cerrarse.
var _after_curtain := Callable()


## Datos del acto. frame: frame de Fusion; facing_left: hacia dónde mira el
## jugador al empezar.
func _declare(act_name: String, frame: int, facing_left := false) -> void:
	_act_name = act_name
	_frame = frame
	_start_facing_left = facing_left


## Toma de las reglas las rutas de los datos del acto.
func _read_rules() -> void:
	if _rules != null:
		return
	_rules = _create_zone()
	_collision_path = _rules.collision_path()
	_layout_path = _rules.layout_path()


## Datos que LevelGate lee en hilo antes de entrar (A244).
func prewarm_paths() -> Dictionary:
	_read_rules()
	return {"collision": _collision_path,
			"json": [_layout_path, ObjectLoader.manifest_path_for(_layout_path), WATER]}


## Reglas de la zona para este acto.
func _create_zone() -> ZoneRules:
	return null


## Monta la tarjeta del acto (ver act_card_start.gd); null si el acto no tiene.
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
	# A311, A617: de vuelta de una fase, junto al anillo o al Lamp Post. Va
	# después de la sesión, que pone las vidas y puntos de la partida.
	if EmeraldTrip.arrive(self, level, player) or BonusTrip.arrive(self, level, player):
		_refresh_player_drawing()
	EmeraldDeparture.attach(self)
	BonusDeparture.watch(self)
	if level != null and level.camera != null:
		LevelPause.attach(self)
		ScreenMode.apply(get_window(), level.camera.screen_size())
		_follows_window = true
		_add_curtain()
		level.player_respawned.connect(_on_player_respawned)
		present_act()
		_act_loader = ActLoader.new()
		_act_loader.start(self, _act_name, _layout_path)
		if act_card == null:
			_act_loader.flush()
			_prepare_cutscene()


## Monta la tarjeta del acto: al entrar, en cada reaparición (A271) y al volver
## de una fase especial.
func present_act() -> void:
	_set_curtain(0.0)
	act_card = _start_act_card() if level.zone.has_act_card else null
	_presentation = act_card != null
	if act_card == null:
		return
	# Ningún tick del nivel con el dibujo a medias, aunque _process vaya tarde.
	act_card.level_started.connect(flush_staged_setup)
	act_card.exit_started.connect(_on_act_card_exit_started)
	act_card.finished.connect(_on_act_card_finished)
	_set_control(false)
	if _act_loader != null:
		_act_loader.set_presentation(true)
	if is_instance_valid(touch_controls):
		touch_controls.suppressed = true


## A271: cierra el telón y llama a action ya en negro. false si la escena no se
## presenta (no se juega sola): quien llama actúa al momento.
func darken_then(action: Callable) -> bool:
	if _curtain == null:
		return false
	_curtain_frame = 0
	_after_curtain = action
	return true


func _on_player_respawned(p: Player) -> void:
	if p != player:
		return
	flush_staged_setup()
	# La música vuelve a empezar con la tarjeta, como al entrar.
	GameAudio.shared().stop_music()
	# El dibujo se pone al día ya: el nivel espera a level_started.
	_refresh_player_drawing()
	if objects_view != null:
		_after_level_tick()
	present_act()


## Pone al jugador dibujado donde acaba de colocarse, sin avanzar el nivel.
func _refresh_player_drawing() -> void:
	var animator := player.get_node_or_null("Animator") as PlayerAnimator
	if animator != null:
		animator.tick()


func _add_curtain() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Curtain"
	layer.layer = ActCard.CARD_LAYER - 1
	add_child(layer)
	_curtain = ColorRect.new()
	_curtain.color = Color(Color.BLACK, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_curtain)


func curtain_alpha() -> float:
	return 0.0 if _curtain == null else _curtain.color.a


func _set_curtain(alpha: float) -> void:
	if _curtain != null:
		_curtain.color.a = alpha


func _step_curtain() -> void:
	if _curtain_frame < LevelGate.CARD_FADE_FRAMES:
		_curtain_frame += 1
		_set_curtain(float(_curtain_frame) / LevelGate.CARD_FADE_FRAMES)
		return
	var action := _after_curtain
	_after_curtain = Callable()
	action.call()


## A271: oscurece durante la espera tras morir; negro total en el último tick
## antes de reaparecer.
func _darken_death() -> void:
	if _curtain == null or _after_curtain.is_valid():
		return
	var alpha := 0.0
	if player.gone and not player.game_over:
		alpha = clampf(float(PhysicsConstants.RESTART_COUNTDOWN - player.restart_countdown)
				/ (PhysicsConstants.RESTART_COUNTDOWN - 1), 0.0, 1.0)
	_set_curtain(alpha)


## A167: nueva vista a mitad de nivel. Entre ticks: se llama desde _process().
func resize_view(view: Vector2i) -> void:
	level.camera.resize(view)
	level.screen_size_override = view
	level._apply_all_bounds()
	if parallax != null:
		parallax.step(level)
	if water_view != null:
		water_view.refresh()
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
	if act_card != null and is_instance_valid(act_card) and act_card.tick >= ActCard.LEVEL_START_TICK - 2:
		_act_loader.flush()
		return
	_act_loader.step()


## El telón va con los ticks: dura lo mismo en una pantalla de 60 o de 120 Hz.
func _physics_process(_delta: float) -> void:
	if _after_curtain.is_valid():
		_step_curtain()
	# Con el nivel aún parado ya se mueven el fondo (A335) y el jugador (A339);
	# desde LEVEL_START_TICK los mueve el nivel.
	if _presentation and act_card.tick < ActCard.LEVEL_START_TICK:
		if parallax != null:
			parallax.step(level)
		var animator := player.get_node_or_null("Animator") as PlayerAnimator
		if animator != null:
			animator.wait_tick()


func _on_act_card_exit_started() -> void:
	var audio := get_node_or_null("LevelAudio") as LevelAudio
	if audio != null:
		audio.open_effects()


func _set_control(enabled: bool) -> void:
	if _human_input != null:
		_human_input.control_enabled = enabled


func _on_act_card_finished() -> void:
	_presentation = false
	_set_control(true)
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
	# El que entregó el menú; sin menú, Sonic.
	var character := CharacterCatalog.code_of(MenuRoutes.launched_character_id)
	PlayerArt.use([character])
	LevelZoneCache.enter(LevelZoneCache.zone_of(self))
	_read_rules()
	AudioCatalog.set_zone(_rules.assets_dir)
	# El primer fotograma lee a la vez los datos del acto y las imágenes del
	# jugador.
	var reads := LevelDataCache.begin_prewarm(_collision_path,
			[_layout_path, ObjectLoader.manifest_path_for(_layout_path)])
	# Las retiene hasta que el jugador las tenga.
	var player_images := AnimationPreloader.new()
	player_images.start(PlayerArt.handle_for(character))
	LevelDataCache.finish_prewarm(reads)
	player_images.wait()
	return _build_level(p_screen, p_decor, p_input, character)


func _build_level(p_screen: Vector2i, p_decor: bool, p_input: InputSource,
		character: int) -> bool:
	if p_decor:
		decor = DECOR_SCRIPT.new()
		decor.name = "Decor"
		add_child(decor)
		parallax = PARALLAX_SCRIPT.new()
		parallax.name = "Parallax"
		add_child(parallax)
	level = LEVEL_SCENE.instantiate()
	level.name = "Level"
	level.zone = _rules
	level.character_id = character
	level.screen_size_override = p_screen if p_screen != Vector2i.ZERO \
			else ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	add_child(level)
	if not level.load_level(_collision_path, WATER, _frame, level.zone.start_for(character),
			_layout_path):
		return false
	if p_input == null:
		_human_input = HumanInput.new()
	player = level.add_start_player(p_input if p_input != null else _human_input)
	if player != null and level.zone.facing_left_for(character, _start_facing_left):
		player.facing_left = true
	# El fondo lo arma ActLoader, como el resto del dibujo (A244).
	return player != null


func _after_level_tick() -> void:
	parallax.step(level)
	objects_view.tick()
	# Después de los objetos: sus efectos mueven la sacudida de la cámara.
	if water_view != null:
		water_view.tick()
	if hud != null:
		hud.tick()
	_sync_swap_use()
	_sync_super_use()
	_sync_camera_style()
	_darken_death()


## Solo con jugador humano: un replay se grabó con la cámara estática, y la
## cámara decide qué objetos están activos.
func _sync_camera_style() -> void:
	if _human_input != null:
		level.camera.speed_lead = not UserSettings.is_static_camera()


## A341: con TAILS FLIGHT CANCEL apagado, volando, el botón de cambio no se enseña
## ni llega al jugador. La simulación no conoce la opción: un replay guarda lo
## que de verdad le llegó.
func _sync_swap_use() -> void:
	var use := player.character.swap_use()
	var blocked := (use == CharacterMoves.SwapUse.FLIGHT_CANCEL
			and not UserSettings.active().tails_flight_cancel)
	touch_controls.set_swap_use(CharacterMoves.SwapUse.NONE if blocked else use)
	if _human_input != null:
		_human_input.swap_enabled = not blocked


## A520: con SUPER CANCEL apagado, en forma Super el botón Super no llega al
## jugador. El táctil lo esconde TouchControls.
func _sync_super_use() -> void:
	if _human_input != null:
		_human_input.super_enabled = (not player.super_form.active
				or UserSettings.active().super_cancel)
