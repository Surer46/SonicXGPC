extends Node2D
## Escena jugable de Final Fall acto 2 (A20), igual que la del acto 1.
##
## Instancia level.tscn (mapa de colisión, agua, objetos y cámara), un jugador
## con HumanInput en el inicio del acto, un LevelDecor con el decorado del
## layout y un LevelParallax con su fondo. El orden de dibujo lo dan los
## z_index (ver level_decor.gd y level_parallax.gd). La cámara es la del nivel:
## sigue al primer jugador.
##
## No cambia la física: el dibujo no toca el nivel ni al jugador.

const LEVEL_SCENE := preload("res://engine/level/level.tscn")
const DECOR_SCRIPT := preload("res://engine/render/level_decor.gd")
const PARALLAX_SCRIPT := preload("res://engine/render/level_parallax.gd")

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
var player: Player = null


func _ready() -> void:
	setup()


## Arma la escena. Idempotente: si ya está armada no hace nada y devuelve true.
## p_screen: tamaño de pantalla fijo (pruebas fuera del árbol); ZERO = el del
## viewport. p_decor = false omite el decorado y el parallax. p_input: fuente de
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
	level.screen_size_override = p_screen
	add_child(level)
	if not level.load_level(COLLISION, WATER, FRAME, Level.FINAL_FALL_2_START, LAYOUT):
		return false
	player = level.add_start_player(p_input if p_input != null else HumanInput.new())
	if player != null:
		player.facing_left = START_FACING_LEFT
	if parallax != null:
		level.ticked.connect(parallax.step.bind(level))
		# Primer paso con la cámara ya colocada sobre el jugador.
		parallax.step(level)
	return player != null
