extends Node2D
## Escena jugable de Final Fall acto 2 (A20), igual que la del acto 1.
##
## Instancia level.tscn (mapa de colisión, agua, objetos y cámara), un jugador
## con HumanInput en el inicio del acto, un LevelDecor con el decorado del
## layout y un LevelParallax con su fondo. El orden de dibujo lo dan los
## z_index (ver level_decor.gd y level_parallax.gd). La cámara es la del nivel:
## sigue al primer jugador. Si la escena se juega sola (el caso "first" de
## _ready) monta antes la tarjeta del acto (A70); mientras está, el nivel no
## avanza.
##
## No cambia la física: el dibujo no toca el nivel ni al jugador.

const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const DECOR_SCRIPT := preload("res://engine/presentation/level/level_decor.gd")
const PARALLAX_SCRIPT := preload("res://engine/presentation/level/level_parallax.gd")

const COLLISION := "res://assets/final_fall/collision/act2.json"
const WATER := "res://assets/water/water.json"
const FRAME := 10
const LAYOUT := "res://assets/final_fall/layout/act2.json"
## F10 #2284: el acto empieza con el jugador mirando a la izquierda
## ("player_start" de act2.json, "facing_left").
const START_FACING_LEFT := true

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
var _act_loader: FinalFallActLoader = null


func _ready() -> void:
	var first := level == null
	if not first:
		return
	# Al jugarse sola, monta simulación y tarjeta en el primer fotograma y
	# reparte el dibujo y el audio en fotogramas siguientes detrás del telón
	# opaco de ActCard (A137). Si alguien llamó setup() antes (pruebas,
	# replays), ya quedó armado de una vez.
	if not _setup_simulation(Vector2i.ZERO, true, null):
		return
	LevelSession.attach(self)
	if level != null and level.camera != null:
		ScreenMode.apply(get_window(), level.camera.screen_size())
		act_card = FinalFallActCard.start(self, level, 2)
		_act_loader = FinalFallActLoader.new()
		_act_loader.start(self, "final_fall_2", LAYOUT)
		if act_card != null:
			act_card.finished.connect(_on_act_card_finished)
		else:
			_act_loader.flush()


func _process(_delta: float) -> void:
	if _act_loader == null or _act_loader.is_done():
		return
	if act_card != null and is_instance_valid(act_card) and act_card.tick >= ActCard.DRIFT_END - 2:
		_act_loader.flush()
		return
	_act_loader.step()


func _on_act_card_finished() -> void:
	flush_staged_setup()
	if is_instance_valid(touch_controls):
		touch_controls.suppressed = false
	if is_instance_valid(hud):
		hud.sync_touch_layout()


func is_staged_setup_complete() -> bool:
	return _act_loader == null or _act_loader.is_done()


func step_staged_setup() -> bool:
	if _act_loader == null:
		return true
	return _act_loader.step()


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
		var loader := FinalFallActLoader.new()
		loader.start(self, "final_fall_2", LAYOUT)
		loader.flush()
	return player != null


func _setup_simulation(p_screen: Vector2i, p_decor: bool, p_input: InputSource) -> bool:
	if p_decor:
		decor = DECOR_SCRIPT.new()
		decor.name = "Decor"
		add_child(decor)
		parallax = PARALLAX_SCRIPT.new()
		parallax.name = "Parallax"
		add_child(parallax)
	level = LEVEL_SCENE.instantiate()
	level.name = "Level"
	level.zone = FinalFallRules.create(2)
	level.screen_size_override = p_screen if p_screen != Vector2i.ZERO \
			else ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
	add_child(level)
	if not level.load_level(COLLISION, WATER, FRAME, level.zone.start_position, LAYOUT):
		return false
	player = level.add_start_player(p_input if p_input != null else HumanInput.new())
	if player != null:
		player.facing_left = START_FACING_LEFT
	if p_decor and parallax != null:
		if not parallax.build(LAYOUT, FRAME):
			push_warning("final_fall_2: no se pudo construir el parallax (%s)" % LAYOUT)
		parallax.step(level)
	return player != null


func _after_level_tick() -> void:
	parallax.step(level)
	objects_view.tick()
	hud.tick()
