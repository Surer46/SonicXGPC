extends RefCounted
## Fondo original de Peak Panic: perfil para LevelParallax. Es el fondo por
## defecto (decisión de Zuy); otro fondo es otro perfil registrado aquí.
##
## Las constantes D, E, F y G de cada pieza vienen en el layout (A1 #273, A2
## #441). "hp1.3" del Acto 2 no recibe ninguna: con D = E = 0, como en el
## original, se repite a lo ancho pero queda clavada arriba del mapa (y = -182),
## así que solo se ve con la cámara cerca del borde superior.
##
## - Visibilidad: A1 #2403/#2404, A2 #2572/#2573. Lo que un evento no nombra
##   conserva la suya (en el Acto 1, "Level_Parallax_Piece 4" se ve siempre).
## - Animación de "hp1.3" en el interior: A1 #2405/#2406, A2 #2574/#2575.

const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")

## Con background == 1, hp1.3 baja HP1_3_STEP px y suma 1 a su contador por
## tick; al pasar de HP1_3_Z_LIMIT, los dos vuelven a 0.
const HP1_3_STEP := 5.0
const HP1_3_Z_LIMIT := 47

## Piezas que los dos actos muestran fuera y ocultan dentro.
const OUTSIDE_PIECES: Array[String] = [
	"Level_Parallax_Piece0", "Level_Parallax_Piece 1", "Level_Parallax_Piece 2",
	"Level_Parallax_Piece 3", "Level_Parallax_Piece 15", "Level_Parallax_Piece 16",
]
## Las que además nombran los eventos del Acto 2.
const OUTSIDE_PIECES_ACT_2: Array[String] = [
	"Level_Parallax_Piece 4", "Level_Parallax_Piece 5", "Level_Parallax_Piece 6",
	"Level_Parallax_Piece 7", "Level_Parallax_Piece 8", "Level_Parallax_Piece 9",
	"Level_Parallax_Piece 10", "Level_Parallax_Piece 11",
]
const INSIDE_PIECES: Array[String] = ["hp1.1", "hp1.2", "hp1.3", "hp1.4"]

## Nivel del agua de la segunda mitad del Acto 2 (water.json: 5285 a partir de
## x = 14600). Se usa fijo en todo el acto para que la caverna no dé un salto
## respecto al valor 7000 que el original mantiene antes de x = 14600.
const ACT_2_WATER_Y := 5285

const REMAKE_DIR := "res://assets/peak_panic/parallax"
## Capas de los fondos remake, de atrás a delante:
## [nombre, archivo, y_en_240, avance_x, desplazamiento_inicial_x].
const ACT_1_REMAKE_LAYERS: Array[Array] = [
	["act1_sky", "act1_sky.png", 0, 0.01, 0.0],
	["act1_aurora", "act1_aurora.png", 0, 0.03, 0.0],
	["act1_mountains", "act1_mountains.png", 62, 0.06, 0.0],
	["act1_rocks_far", "act1_rocks_far.png", 124, 0.11, 0.0],
	["act1_rocks_mid", "act1_rocks_mid.png", 154, 0.17, 52.0],
	["act1_pines", "act1_pines.png", 164, 0.21, 0.0],
	["act1_rocks_near", "act1_rocks_near.png", 192, 0.28, 106.0],
]
const ACT_2_LAKE_LAYERS: Array[Array] = [
	["act1_sky", "act1_sky.png", 0, 0.01, 0.0],
	["act1_aurora", "act1_aurora.png", 0, 0.03, 0.0],
	["act1_mountains", "act1_mountains.png", 62, 0.06, 0.0],
	["act1_rocks_far", "act1_rocks_far.png", 124, 0.11, 0.0],
	["act2_lake_shore", "act2_lake_shore.png", 137, 0.13, 0.0],
	["act2_lake_far", "act2_lake_far.png", 149, 0.17, 37.0],
	["act2_lake_mid", "act2_lake_mid.png", 173, 0.23, 113.0],
	["act2_lake_near", "act2_lake_near.png", 209, 0.31, 211.0],
]
const ACT_2_CAVE_LAYERS: Array[Array] = [
	["act2_cave_back", "act2_cave_back.png", 0, 0.02, 0.0],
	["act2_cave_far", "act2_cave_far.png", 78, 0.05, 0.0],
	["act2_cave_rocks_far", "act2_cave_rocks_far.png", 116, 0.09, 0.0],
	["act2_cave_rocks_mid", "act2_cave_rocks_mid.png", 150, 0.14, 56.0],
	["act2_cave_ceiling_far", "act2_cave_ceiling_far.png", 0, 0.17, 0.0],
	["act2_cave_columns", "act2_cave_columns.png", 0, 0.2, 0.0],
	["act2_cave_ceiling", "act2_cave_ceiling.png", 0, 0.26, 0.0],
	["act2_cave_floor", "act2_cave_floor.png", 192, 0.3, 0.0],
]

var frame := 0


func _init(p_frame: int) -> void:
	frame = p_frame


## Registra los perfiles de los dos actos en LevelParallax. Lo llaman las reglas
## de la zona al cargarse.
static func register() -> bool:
	LevelParallax.register_profile(BG.FRAME_ACT_1, new(BG.FRAME_ACT_1))
	LevelParallax.register_profile(BG.FRAME_ACT_2, new(BG.FRAME_ACT_2))
	return true


func supports_frame(p_frame: int) -> bool:
	return p_frame == frame


func vertical_loop_period(_object_name: String) -> int:
	return 0


func horizontal_edge(_object_name: String) -> Dictionary:
	return {"mode": LevelParallax.HEdge.TILE}


## La Y animada se suma (Y = K + AltY), en los dos actos.
func y_sign() -> int:
	return 1


## Al montar un acto con REMAKE añade sus capas nuevas una sola vez: cambiar el
## ajuste después no altera el fondo del nivel ya montado.
func on_build(px: LevelParallax) -> void:
	if UserSettings.active().background_style != UserSettings.BackgroundStyle.REMAKE:
		return
	for layer in _remake_layers():
		var path := "%s/%s" % [REMAKE_DIR, str(layer[1])]
		px.add_layer(str(layer[0]), path, int(layer[2]), 1.0 - float(layer[3]), 1.0,
				-float(layer[4]))


func step(px: LevelParallax, level: Level, background: int, _aspect: ScreenMode.Aspect) -> void:
	var outside := background == BG.OUTSIDE
	var remake_layers := _remake_layers()
	var use_remake := not remake_layers.is_empty() \
			and px.piece(str(remake_layers[0][0])) != null
	if use_remake and frame == BG.FRAME_ACT_2:
		var all_orig := OUTSIDE_PIECES.duplicate()
		all_orig.append_array(OUTSIDE_PIECES_ACT_2)
		all_orig.append_array(INSIDE_PIECES)
		_show(px, all_orig, false)
		var view_h := level.camera.screen_size().y
		var cave_offset := clampi(ACT_2_WATER_Y - level.camera.view_y(), 0, view_h)
		_show_remake(px, ACT_2_LAKE_LAYERS, true)
		_show_remake(px, ACT_2_CAVE_LAYERS, cave_offset < view_h, cave_offset)
		return
	if use_remake:
		var original_outdoor := OUTSIDE_PIECES.duplicate()
		original_outdoor.append("Level_Parallax_Piece 4")
		_show(px, original_outdoor, false)
		_show_remake(px, ACT_1_REMAKE_LAYERS, outside)
	else:
		var outdoor := OUTSIDE_PIECES.duplicate()
		if frame == BG.FRAME_ACT_2:
			outdoor.append_array(OUTSIDE_PIECES_ACT_2)
		_show(px, outdoor, outside)
	_show(px, INSIDE_PIECES, not outside)
	_animate_hp1_3(px, background)


func _remake_layers() -> Array[Array]:
	if frame == BG.FRAME_ACT_1:
		return ACT_1_REMAKE_LAYERS
	if frame == BG.FRAME_ACT_2:
		var layers: Array[Array] = []
		layers.append_array(ACT_2_LAKE_LAYERS)
		layers.append_array(ACT_2_CAVE_LAYERS)
		return layers
	return []


func _show_remake(px: LevelParallax, layers: Array[Array], shown: bool,
		y_offset := 0) -> void:
	for layer in layers:
		var name_id := str(layer[0])
		var p := px.piece(name_id)
		if p != null:
			p.sprite.visible = shown
			px.set_layer_y_offset(name_id, y_offset)


func _show(px: LevelParallax, objects: Array[String], shown: bool) -> void:
	for object in objects:
		var p := px.piece(object)
		if p != null:
			p.sprite.visible = shown


func _animate_hp1_3(px: LevelParallax, background: int) -> void:
	var p := px.piece("hp1.3")
	if p == null:
		return
	if background == BG.INSIDE:
		p.alt_z += 1
		p.alt_y += HP1_3_STEP
	if p.alt_z > HP1_3_Z_LIMIT:
		p.alt_y = 0.0
		p.alt_z = 0
