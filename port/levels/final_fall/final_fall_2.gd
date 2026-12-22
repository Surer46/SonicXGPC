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
const OBJECTS_SCRIPT := preload("res://engine/presentation/level/level_objects_view.gd")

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


func _ready() -> void:
	var first := level == null
	setup()
	# Solo la escena que se juega sola toca la ventana; si otro la armó antes
	# (replay_session, pruebas), él decide la pantalla.
	if first and level != null and level.camera != null:
		ScreenMode.apply(get_window(), level.camera.screen_size())
		act_card = FinalFallActCard.start(self, level, 2)
		if act_card != null and touch_controls != null:
			touch_controls.suppressed = true
			act_card.finished.connect(func() -> void:
				if is_instance_valid(touch_controls):
					touch_controls.suppressed = false
				if is_instance_valid(hud):
					hud.sync_touch_layout())


## Arma la escena. Idempotente: si ya está armada no hace nada y devuelve true.
## p_screen: tamaño de pantalla (replays y pruebas); ZERO = el del modo de
## pantalla (ScreenMode, con --aspect). p_decor = false omite el decorado, el parallax, los objetos y el HUD. p_input: fuente de
## entrada del jugador (null = HumanInput).
func setup(p_screen := Vector2i.ZERO, p_decor := true, p_input: InputSource = null) -> bool:
	if level != null:
		return level.loaded
	if p_decor:
		decor = DECOR_SCRIPT.new()
		decor.name = "Decor"
		add_child(decor)
		if not decor.build(LAYOUT):
			push_warning("final_fall_2: no se pudo construir el decorado (%s)" % LAYOUT)
		parallax = PARALLAX_SCRIPT.new()
		parallax.name = "Parallax"
		add_child(parallax)
		if not parallax.build(LAYOUT, FRAME):
			push_warning("final_fall_2: no se pudo construir el parallax (%s)" % LAYOUT)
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
	if p_decor:
		objects_view = OBJECTS_SCRIPT.new()
		objects_view.name = "Objects"
		add_child(objects_view)
		if not objects_view.setup(level):
			push_warning("final_fall_2: no se pudo construir la vista de objetos")
		hud = LevelHud.new()
		hud.name = "Hud"
		add_child(hud)
		if not hud.setup(level, player):
			push_warning("final_fall_2: no se pudo construir el HUD")
		touch_controls = TouchControls.new()
		touch_controls.name = "TouchControls"
		add_child(touch_controls)
		touch_controls.setup(level.camera.screen_size())
		touch_controls.visibility_changed.connect(hud.sync_touch_layout)
		var level_audio := LevelAudio.new()
		add_child(level_audio)
		level_audio.attach(level)
		# Una sola conexión: parallax, objetos y HUD, tras cada tick del nivel.
		level.ticked.connect(_after_level_tick)
		# Primer paso con la cámara ya colocada sobre el jugador.
		parallax.step(level)
	return player != null


func _after_level_tick() -> void:
	parallax.step(level)
	objects_view.tick()
	hud.tick()
