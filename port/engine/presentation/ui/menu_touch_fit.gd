class_name MenuTouchFit
extends RefCounted
## Reparto compartido entre menús y pausa para no ocultar controles táctiles (A166).


## Devuelve Vector2i(left, right) restringido solo por los touch_rects que
## coinciden verticalmente con la banda [y_top, y_bottom).
static func touch_safe_x_for_band(
	y_top: float,
	y_bottom: float,
	base_left: int,
	base_right: int,
	touch_rects: Array[Rect2],
	view_width: int,
	pad: int = 2
) -> Vector2i:
	var left_m := base_left
	var right_x := base_right
	var half_x := float(view_width) * 0.5
	for r in touch_rects:
		if r.end.y <= y_top or r.position.y >= y_bottom:
			continue
		if r.get_center().x < half_x:
			left_m = maxi(left_m, int(ceilf(r.end.x)) + pad)
		else:
			right_x = mini(right_x, int(floorf(r.position.x)) - pad)
	return Vector2i(left_m, right_x)


## Y máxima libre por encima de todos los controles táctiles.
static func touch_safe_top(view_h: int, touch_rects: Array[Rect2], pad: int = 2) -> int:
	var top := view_h
	for r in touch_rects:
		top = mini(top, int(floorf(r.position.y)) - pad)
	return top


## Calcula la ventana de desplazamiento siguiendo la fila elegida.
## Devuelve Vector2i(scroll_offset, visible_count).
static func compute_scroll_window(count: int, selected: int, scroll: int, max_visible: int) -> Vector2i:
	if count <= 0:
		return Vector2i(0, 0)
	var vis := clampi(max_visible, 1, count)
	var max_scroll := maxi(0, count - vis)
	var next_scroll := clampi(scroll, 0, max_scroll)
	var sel := clampi(selected, 0, count - 1)
	if sel < next_scroll:
		next_scroll = sel
	elif sel >= next_scroll + vis:
		next_scroll = sel - vis + 1
	return Vector2i(clampi(next_scroll, 0, max_scroll), vis)


## Coloca un recuadro centrado si no pisa los controles táctiles; si los pisa,
## lo sube por encima de ellos y, si sigue sin caber entero, recorta su alto
## para que su contenido use desplazamiento sin ocultar los controles.
static func place_box_avoiding_touch(
	box_size: Vector2i,
	view_size_in: Vector2i,
	touch_rects: Array[Rect2],
	min_y: int,
	bottom_pad: int,
	title_pad: int = 0
) -> Rect2i:
	var max_y := maxi(view_size_in.y - box_size.y - bottom_pad, min_y)
	@warning_ignore("integer_division")
	var centered := Rect2i(
		Vector2i((view_size_in.x - box_size.x) / 2, clampi((view_size_in.y - box_size.y) / 2, min_y, max_y)),
		box_size
	)
	if touch_rects.is_empty():
		return centered
	var area := Rect2(centered).grow_individual(0.0, float(title_pad), 0.0, 0.0)
	var intersects := false
	for r in touch_rects:
		if r.intersects(area):
			intersects = true
			break
	if not intersects:
		return centered

	var safe_top := touch_safe_top(view_size_in.y, touch_rects, 0)
	var top_limit := min_y + title_pad
	var available_h := safe_top - top_limit
	if available_h <= 0:
		return centered
	var h := mini(box_size.y, available_h)
	var y := clampi(safe_top - h, top_limit, maxi(safe_top - h, top_limit))
	@warning_ignore("integer_division")
	var x := (view_size_in.x - box_size.x) / 2
	return Rect2i(Vector2i(x, y), Vector2i(box_size.x, h))
