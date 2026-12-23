class_name TouchRoundButton
extends TouchPiece
## Botón abombado con su icono (A207). position es el centro.

## Lo que baja el icono al pulsar: lo mismo que la pieza «pulsado».
const PRESS_SINK := 2.0

var _radius := 12
var _icon := ""


func set_radius(requested: int) -> void:
	_radius = TouchAssets.nearest(requested, TouchAssets.sizes_of("boton_", "_normal"))
	queue_redraw()


func radius() -> int:
	return _radius


## Nombre del icono sin «icono_»: volver, flecha_izquierda, pausa… o «».
func set_icon(value: String) -> void:
	_icon = value
	queue_redraw()


func logical_rect() -> Rect2:
	return Rect2(-_radius, -_radius, 2 * _radius + 1, 2 * _radius + 1)


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var down := shows_chosen(_pressed)
	var suffix := "pulsado" if down else "normal"
	add_piece(out, "boton_%d_%s" % [_radius, suffix], Vector2.ZERO)
	if _icon != "":
		add_piece(out, "icono_" + _icon, Vector2(0, PRESS_SINK if down else 0.0))
	return out
