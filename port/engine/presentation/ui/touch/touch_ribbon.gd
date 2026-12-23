class_name TouchRibbon
extends TouchPiece
## Cinta a cuadros entre puntos dados, que avanza despacio (A207).
##
## Se pinta por columnas de 1 px desplazadas en vertical (sin rotar), para que
## el dibujo siga siendo pixel-art. Los puntos van en coordenadas locales.

## Píxeles por segundo.
const SPEED := 8.0

var _points := PackedVector2Array()
var _scroll := 0.0


func set_points(value: PackedVector2Array) -> void:
	_points = value
	queue_redraw()


## Desplazamiento entero actual del dibujo, dentro de un periodo.
func offset() -> int:
	return int(_scroll)


func advance(delta: float) -> void:
	var before := offset()
	_scroll = fmod(_scroll + SPEED * delta, TouchAssets.size("cinta").x)
	if offset() != before:
		queue_redraw()


func logical_rect() -> Rect2:
	var columns := blits()
	if columns.is_empty():
		return Rect2()
	var out: Rect2 = columns[0]["rect"]
	for b in columns:
		out = out.merge(b["rect"])
	return out


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tex := TouchAssets.texture("cinta")
	var size := TouchAssets.size("cinta")
	var lift := TouchAssets.anchor("cinta").y
	for i in _points.size() - 1:
		var a := _points[i]
		var b := _points[i + 1]
		if b.x < a.x:
			var swap := a
			a = b
			b = swap
		for x in range(roundi(a.x), roundi(b.x)):
			var y := floorf(lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
			var src := Rect2(posmod(x - offset(), int(size.x)), 0, 1, size.y)
			add_blit(out, tex, Rect2(x, y - lift, 1, size.y), src)
	return out
