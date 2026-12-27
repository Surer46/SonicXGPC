extends RefCounted
## Fondo original de Wood Works: perfil para LevelParallax. Las constantes D, E,
## F y G de cada pieza vienen en el layout (A1 #228, A2 #402/#403).
##
## Solo se ve el exterior (ver wood_works_rules.gd): las piezas "hp1.*" del
## interior quedan ocultas.
## En el Acto 2 el original muestra "Piece0" en 4:3 y "Piece 6" en 16:9
## (A2 #2626/#2627); la otra se oculta.

## Frames del .mfa de cada acto.
const FRAME_ACT_1 := 13
const FRAME_ACT_2 := 14

const INSIDE_PIECES: Array[String] = ["hp1.1", "hp1.2", "hp1.3", "hp1.4"]
const NARROW_PIECE := "Level_Parallax_Piece0"
const WIDE_PIECE := "Level_Parallax_Piece 6"

var frame := 0


func _init(p_frame: int) -> void:
	frame = p_frame


## Registra los perfiles de los dos actos en LevelParallax. Lo llaman las reglas
## de la zona al cargarse.
static func register() -> bool:
	LevelParallax.register_profile(FRAME_ACT_1, new(FRAME_ACT_1))
	LevelParallax.register_profile(FRAME_ACT_2, new(FRAME_ACT_2))
	return true


func supports_frame(p_frame: int) -> bool:
	return p_frame == frame


func vertical_loop_period(_object_name: String) -> int:
	return 0


func horizontal_edge(_object_name: String) -> Dictionary:
	return {"mode": LevelParallax.HEdge.TILE}


func y_sign() -> int:
	return 1


func step(px: LevelParallax, _level: Level, _background: int, aspect: ScreenMode.Aspect) -> void:
	for object in INSIDE_PIECES:
		_show(px, object, false)
	if frame == FRAME_ACT_2:
		var narrow := aspect == ScreenMode.Aspect.ASPECT_4_3
		_show(px, NARROW_PIECE, narrow)
		_show(px, WIDE_PIECE, not narrow)


func _show(px: LevelParallax, object: String, shown: bool) -> void:
	var p := px.piece(object)
	if p != null:
		p.sprite.visible = shown
