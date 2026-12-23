class_name UiOptionRow
extends Node2D
## Fila reutilizable de menú con etiqueta a la izquierda y valor opcional a la
## derecha con flechas < y > cuando está elegida (A77).

const ARROW_GAP := 4
const HIT_PAD_Y := 4
const ARROW_HIT_PAD := 4

var label: String = "":
	set(value):
		label = value
		if _label_node != null:
			_label_node.text = value

var value_text: String = "":
	set(value):
		value_text = value
		if _value_node != null:
			_value_node.text = value
			_update_positions()

var has_value: bool = false:
	set(value):
		has_value = value
		_update_visuals()

var can_cycle: bool = false:
	set(value):
		can_cycle = value
		_update_visuals()

var selected: bool = false:
	set(value):
		selected = value
		_update_visuals()

var _label_node: UiText = null
var _value_node: UiText = null
var _left_arrow: UiText = null
var _right_arrow: UiText = null

var _left_x: int = 56
var _right_x: int = 371
var _row_y: int = 50


func _init() -> void:
	_label_node = UiText.new()
	_label_node.name = "Label"
	_label_node.align = UiText.Align.LEFT
	add_child(_label_node)

	_value_node = UiText.new()
	_value_node.name = "Value"
	_value_node.align = UiText.Align.RIGHT
	add_child(_value_node)

	_left_arrow = UiText.new()
	_left_arrow.name = "LeftArrow"
	_left_arrow.text = "<"
	_left_arrow.align = UiText.Align.RIGHT
	add_child(_left_arrow)

	_right_arrow = UiText.new()
	_right_arrow.name = "RightArrow"
	_right_arrow.text = ">"
	_right_arrow.align = UiText.Align.RIGHT
	add_child(_right_arrow)

	_update_visuals()


func layout(left_x: int, right_x: int, y: int) -> void:
	_left_x = left_x
	_right_x = right_x
	_row_y = y
	_update_positions()


func _line_height() -> int:
	return UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD


func _update_visuals() -> void:
	if _label_node == null:
		return
	_label_node.text = label
	_label_node.selected = selected
	_value_node.text = value_text
	_value_node.visible = has_value and value_text != ""
	_value_node.selected = selected
	var show_arrows := has_value and can_cycle and selected and value_text != ""
	_left_arrow.visible = show_arrows
	_left_arrow.selected = selected
	_right_arrow.visible = show_arrows
	_right_arrow.selected = selected
	_update_positions()


func _update_positions() -> void:
	if _label_node == null:
		return
	_label_node.position = Vector2(_left_x, _row_y)
	var arrow_w := UiText.text_width(">")
	var val_right := _right_x - (arrow_w + ARROW_GAP) if can_cycle else _right_x
	_value_node.position = Vector2(val_right, _row_y)
	_right_arrow.position = Vector2(_right_x, _row_y)
	var val_w := UiText.text_width(value_text)
	_left_arrow.position = Vector2(val_right - val_w - ARROW_GAP, _row_y)


func _rect_of(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := _line_height()
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)


func row_hit_rect() -> Rect2:
	var h := _line_height()
	return Rect2(_left_x - 2, _row_y - HIT_PAD_Y, (_right_x - _left_x) + 4, h + HIT_PAD_Y * 2)


func left_arrow_hit_rect() -> Rect2:
	var r := _rect_of(_left_arrow)
	if r.size == Vector2.ZERO:
		return Rect2()
	return Rect2(
		r.position.x - ARROW_HIT_PAD,
		r.position.y - HIT_PAD_Y,
		r.size.x + ARROW_HIT_PAD * 2,
		r.size.y + HIT_PAD_Y * 2
	)


func right_arrow_hit_rect() -> Rect2:
	var r := _rect_of(_right_arrow)
	if r.size == Vector2.ZERO:
		return Rect2()
	return Rect2(
		r.position.x - ARROW_HIT_PAD,
		r.position.y - HIT_PAD_Y,
		r.size.x + ARROW_HIT_PAD * 2,
		r.size.y + HIT_PAD_Y * 2
	)


func text_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for t in [_label_node, _left_arrow, _value_node, _right_arrow]:
		var r := _rect_of(t)
		if r.size != Vector2.ZERO:
			out.append(r)
	return out
