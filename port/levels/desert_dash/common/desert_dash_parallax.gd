extends RefCounted
## Fondo original de Desert Dash: perfil para LevelParallax. Las constantes D,
## E, F y G de cada pieza vienen en el layout (A1 #436, A2 #259).
##
## - Acto 1 (A1 #2555-#2558): exterior (0) muestra piezas 0-3, 15 y 16 y oculta
##   6-11; interior (1) invierte ese conjunto. Las piezas 4 y 5 permanecen
##   visibles en ambos estados.
## - Acto 2: ningún marcador `inside` ni `outside` está dentro del mapa
##   (docs/eventos/desert-dash.md, defecto 8), así que queda en exterior y las
##   piezas interiores `hp1.1`..`hp1.4` permanecen ocultas.

const BG := preload("res://levels/desert_dash/common/desert_dash_background.gd")

const OUTSIDE_PIECES_ACT_1: Array[String] = [
	"Level_Parallax_Piece0", "Level_Parallax_Piece 1", "Level_Parallax_Piece 2",
	"Level_Parallax_Piece 3", "Level_Parallax_Piece 15", "Level_Parallax_Piece 16",
]
const INSIDE_PIECES_ACT_1: Array[String] = [
	"Level_Parallax_Piece 6", "Level_Parallax_Piece 7", "Level_Parallax_Piece 8",
	"Level_Parallax_Piece 9", "Level_Parallax_Piece 10", "Level_Parallax_Piece 11",
]
const INSIDE_PIECES_ACT_2: Array[String] = ["hp1.1", "hp1.2", "hp1.3", "hp1.4"]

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


func y_sign() -> int:
	return 1


func step(px: LevelParallax, _level: Level, background: int, _aspect: ScreenMode.Aspect) -> void:
	if frame == BG.FRAME_ACT_1:
		var outside := background == BG.OUTSIDE
		_show(px, OUTSIDE_PIECES_ACT_1, outside)
		_show(px, INSIDE_PIECES_ACT_1, not outside)
	else:
		_show(px, INSIDE_PIECES_ACT_2, false)


func _show(px: LevelParallax, objects: Array[String], shown: bool) -> void:
	for object in objects:
		var p := px.piece(object)
		if p != null:
			p.sprite.visible = shown
