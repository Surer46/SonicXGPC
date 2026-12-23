class_name TouchDots
extends TouchPiece
## Puntos del carrusel (A207). position es el centro de la fila.

const SPACING := 12

var _count := 0
var _active := 0


func set_dots(count: int, active: int) -> void:
	_count = maxi(0, count)
	_active = active
	queue_redraw()


func _center_x(index: int) -> int:
	@warning_ignore("integer_division")
	return index * SPACING - (_count - 1) * SPACING / 2


func logical_rect() -> Rect2:
	if _count == 0:
		return Rect2()
	var size := TouchAssets.size("punto")
	var anchor := TouchAssets.anchor("punto")
	var left := _center_x(0) - anchor.x
	return Rect2(left, -anchor.y, _center_x(_count - 1) - anchor.x + size.x - left, size.y)


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _count:
		var piece := "punto_activo" if i == _active else "punto"
		add_piece(out, piece, Vector2(_center_x(i), 0))
	return out
