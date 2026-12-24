class_name LayoutEditorFrames
extends Node2D
## Marcos y tirador de LayoutEditor, y dónde van sus textos sin taparlos.

var rects: Array[Rect2i] = []
var selected_idx: int = 0
var color_normal: Color = Color.WHITE
var color_selected: Color = Color.YELLOW
var handle_rect: Rect2i = Rect2i()
var handle_border_color: Color = Color.BLACK


func _draw() -> void:
	for i in rects.size():
		var r := rects[i]
		if r.size.x <= 0 or r.size.y <= 0:
			continue
		var col := color_selected if i == selected_idx else color_normal
		draw_rect(Rect2(r), col, false, 1.0)
	if handle_rect.size.x > 0 and handle_rect.size.y > 0:
		draw_rect(Rect2(handle_rect), color_selected, true)
		draw_rect(Rect2(handle_rect), handle_border_color, false, 1.0)


## Franjas que ocupan los bordes de los marcos y el tirador.
func covered_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in rects:
		if r.size.x <= 0 or r.size.y <= 0:
			continue
		var outer := Rect2(r).grow(1.0)
		out.append(Rect2(outer.position, Vector2(outer.size.x, 2.0)))
		out.append(Rect2(outer.position.x, outer.end.y - 2.0, outer.size.x, 2.0))
		out.append(Rect2(outer.position, Vector2(2.0, outer.size.y)))
		out.append(Rect2(outer.end.x - 2.0, outer.position.y, 2.0, outer.size.y))
	if handle_rect.has_area():
		out.append(Rect2(handle_rect))
	return out


## Altura de un texto de `aw` x `ah` junto a la pieza: debajo si cabe y, si no,
## encima, sin pisar el número de tamaño (`size_r`) ni el tirador (`handle_r`).
static func label_y_beside(
	piece_r: Rect2i,
	left_x: int,
	aw: int,
	ah: int,
	size_r: Rect2,
	handle_r: Rect2,
	view_h: int,
	gap: int
) -> int:
	# Preferir debajo de la pieza.
	var below_y := piece_r.end.y + gap
	for _i in 3:
		var cand := Rect2(left_x, below_y, aw, ah)
		var next_y := below_y
		if size_r.size.x > 0.0 and cand.intersects(size_r):
			next_y = maxi(next_y, ceili(size_r.end.y) + gap)
		if handle_r.size.x > 0.0 and cand.intersects(handle_r):
			next_y = maxi(next_y, ceili(handle_r.end.y) + gap)
		if next_y == below_y:
			break
		below_y = next_y
	if below_y + ah <= view_h:
		return below_y

	# Si no cabe debajo, colocar encima.
	var above_y := piece_r.position.y - ah - gap
	for _i in 3:
		var cand := Rect2(left_x, above_y, aw, ah)
		var next_y := above_y
		if size_r.size.x > 0.0 and cand.intersects(size_r):
			next_y = mini(next_y, floori(size_r.position.y) - ah - gap)
		if handle_r.size.x > 0.0 and cand.intersects(handle_r):
			next_y = mini(next_y, floori(handle_r.position.y) - ah - gap)
		if next_y == above_y:
			break
		above_y = next_y
	if above_y >= 0:
		return above_y

	return clampi(above_y, 0, view_h - ah)
