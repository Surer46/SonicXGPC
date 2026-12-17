class_name UiTabBar
extends Node2D
## Barra de pestañas horizontal reutilizable para menús (A77).
##
## Dibuja las etiquetas con UiText distribuidas dentro del ancho útil, marca la
## pestaña activa en amarillo y la subraya. Permite selección por índice y
## hit-testing para toques y clics.

const UNDERLINE_GAP := 2
const UNDERLINE_HEIGHT := 2
const HIT_PAD_X := 6
const HIT_PAD_Y := 4

var selected_index: int = 0:
	set(value):
		if _labels.is_empty():
			selected_index = 0
		else:
			selected_index = clampi(value, 0, _labels.size() - 1)
		_refresh_visuals()

var _labels: Array[String] = []
var _nodes: Array[UiText] = []
var _view_width: int = UiStyle.MENU_VIEW_WIDE.x
var _margin_x: int = 56
var _bar_y: int = 16


func set_tabs(labels: Array[String]) -> void:
	_labels = labels.duplicate()
	for node in _nodes:
		if is_instance_valid(node):
			remove_child(node)
			node.free()
	_nodes.clear()
	for i in _labels.size():
		var t := UiText.new()
		t.name = "Tab%d" % i
		t.text = _labels[i]
		t.align = UiText.Align.CENTER
		add_child(t)
		_nodes.append(t)
	selected_index = clampi(selected_index, 0, maxi(_labels.size() - 1, 0))
	layout(_view_width, _margin_x, _bar_y)


func tab_count() -> int:
	return _labels.size()


func layout(view_width: int, margin_x: int, y: int) -> void:
	_view_width = view_width
	_margin_x = margin_x
	_bar_y = y
	var count := _nodes.size()
	if count == 0:
		queue_redraw()
		return
	var left_edge := margin_x
	var right_edge := view_width - margin_x
	if count == 1:
		@warning_ignore("integer_division")
		_nodes[0].position = Vector2((left_edge + right_edge) / 2, y)
	else:
		var total_text_w := 0
		var widths: Array[int] = []
		for lbl in _labels:
			var w := UiText.text_width(lbl)
			widths.append(w)
			total_text_w += w
		var available := maxi(right_edge - left_edge, total_text_w)
		var gap := float(available - total_text_w) / float(count - 1)
		var cursor := float(left_edge)
		for i in count:
			var center_x := roundi(cursor + float(widths[i]) * 0.5)
			_nodes[i].position = Vector2(center_x, y)
			cursor += float(widths[i]) + gap
	_refresh_visuals()


func tab_rect(index: int) -> Rect2:
	if index < 0 or index >= _nodes.size():
		return Rect2()
	var t := _nodes[index]
	var w := UiText.text_width(t.text)
	var h := _line_height()
	var left := t.position.x + t.align_offset_x()
	return Rect2(left, t.position.y, w, h)


func tab_hit_rect(index: int) -> Rect2:
	var r := tab_rect(index)
	if r.size == Vector2.ZERO:
		return Rect2()
	return Rect2(
		r.position.x - HIT_PAD_X,
		r.position.y - HIT_PAD_Y,
		r.size.x + HIT_PAD_X * 2,
		r.size.y + HIT_PAD_Y * 2 + UNDERLINE_GAP + UNDERLINE_HEIGHT
	)


func hit_test(pos: Vector2) -> int:
	for i in _nodes.size():
		if tab_hit_rect(i).has_point(pos):
			return i
	return -1


func text_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i in _nodes.size():
		out.append(tab_rect(i))
	return out


func _line_height() -> int:
	return UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD


func _refresh_visuals() -> void:
	for i in _nodes.size():
		_nodes[i].selected = (i == selected_index)
	queue_redraw()


func _draw() -> void:
	if selected_index < 0 or selected_index >= _nodes.size():
		return
	var r := tab_rect(selected_index)
	if r.size.x <= 0:
		return
	var grad := UiStyle.gradient_selected()
	var line_color: Color = grad[2] if grad.size() > 2 else Color(0.97, 0.85, 0.0, 1.0)
	draw_rect(
		Rect2(r.position.x, r.position.y + r.size.y + UNDERLINE_GAP, r.size.x, UNDERLINE_HEIGHT),
		line_color
	)
