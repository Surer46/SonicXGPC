extends Node2D
## Primera escena jugable (A13): Final Fall acto 1 con su decorado.
##
## Instancia level.tscn (mapa de colisión, agua, objetos y cámara), un jugador
## con HumanInput en el inicio del acto y un LevelDecor con el decorado del
## layout. El orden de dibujo lo dan los z_index de las capas del decorado
## (Low/Middle/MiddleFront por debajo del jugador, High por encima); ver
## level_decor.gd. La cámara es la del nivel: sigue al primer jugador en
## píxeles enteros y la vista se mueve con ella.
##
## No cambia la física: el dibujo no toca el nivel ni al jugador.

const LEVEL_SCENE := preload("res://engine/level/level.tscn")
const DECOR_SCRIPT := preload("res://engine/render/level_decor.gd")

const COLLISION := "res://assets/final_fall/collision/act1.json"
const WATER := "res://assets/water/water.json"
const FRAME := 9
const LAYOUT := "res://assets/final_fall/layout/act1.json"

var level: Level = null
var decor: Node2D = null
var player: Player = null


func _ready() -> void:
	setup()


## Arma la escena. Idempotente: si ya está armada no hace nada y devuelve true.
## p_screen: tamaño de pantalla fijo (pruebas fuera del árbol); ZERO = el del
## viewport. p_decor = false omite el decorado. p_input: fuente de entrada del
## jugador (null = HumanInput).
func setup(p_screen := Vector2i.ZERO, p_decor := true, p_input: InputSource = null) -> bool:
	if level != null:
		return level.loaded
	if p_decor:
		decor = DECOR_SCRIPT.new()
		decor.name = "Decor"
		add_child(decor)
		if not decor.build(LAYOUT):
			push_warning("final_fall_1: no se pudo construir el decorado (%s)" % LAYOUT)
	level = LEVEL_SCENE.instantiate()
	level.name = "Level"
	level.screen_size_override = p_screen
	add_child(level)
	if not level.load_level(COLLISION, WATER, FRAME, Level.FINAL_FALL_1_START, LAYOUT):
		return false
	player = level.add_start_player(p_input if p_input != null else HumanInput.new())
	return player != null
