class_name ClassicConfirm
extends Node2D
## Ventana de pregunta de los menús clásicos, con dos respuestas (A112, A337).
##
## Solo dibujo: oscurece la vista y pinta el panel. Quien la usa lee el gesto
## (answer_at) y decide cuándo se ve.

const PANEL_W := 228
const PANEL_H := 76
const PANEL_DROP := 12
const BUTTON_W := 72
const BUTTON_H := 20
const BUTTON_GAP := 14
const BUTTON_FROM_BOTTOM := 10
const TITLE_Y := 11
const HINT_Y := 25
const CURSOR_GAP := 4.0
## Hueco del texto para la imagen de la esquina derecha, y dónde va esa imagen.
const IMAGE_ROOM := 24
const IMAGE_OFFSET := Vector2(-42, -60)

const COLOR_DIM := Color(0.02, 0.01, 0.04, 0.68)
const COLOR_BG := Color(0.08, 0.04, 0.06, 0.98)
const COLOR_OUTER_DANGER := Color(0.88, 0.18, 0.18, 1.0)
const COLOR_OUTER_CHOICE := Color(0.20, 0.60, 0.94, 1.0)
const COLOR_INNER := Color(0.98, 0.98, 0.98, 1.0)
const COLOR_BTN_IDLE_BG := Color(0.18, 0.09, 0.10, 1.0)
const COLOR_BTN_IDLE_BORDER := Color(0.55, 0.30, 0.30, 1.0)
const COLOR_BTN_SEL_BG := Color(0.22, 0.17, 0.03, 1.0)
const COLOR_BTN_SEL_BORDER := Color(0.97, 0.85, 0.0, 1.0)

var _view := Vector2.ZERO
var _panel := Rect2()
var _choice := 0
## Borrar algo: marco rojo e imagen.
var _danger := false
var _title: UiText = null
var _hint: UiText = null
var _image: Sprite2D = null
var _cursor: Sprite2D = null
var _answers: Array[UiText] = []
var _rects: Array[Rect2] = [Rect2(), Rect2()]


func _init() -> void:
	_title = _make_text("Title")
	_hint = _make_text("Hint")
	_image = _make_sprite("Image")
	_cursor = _make_sprite("Cursor")
	for i in 2:
		_answers.append(_make_text("Answer%d" % i))


## danger_image: la que sale en las preguntas de borrar.
func setup(cursor: Texture2D, danger_image: Texture2D = null) -> void:
	_cursor.texture = cursor
	_image.texture = danger_image


## choice: 0 = izquierda, 1 = derecha.
func apply(view: Vector2i, title: String, hint: String, answers: Array, choice: int, danger: bool) -> void:
	_view = Vector2(view)
	_choice = choice
	_danger = danger
	@warning_ignore("integer_division")
	var at := Vector2((view.x - PANEL_W) / 2, (view.y - PANEL_H) / 2 + PANEL_DROP)
	_panel = Rect2(at, Vector2(PANEL_W, PANEL_H))
	@warning_ignore("integer_division")
	var text_x := (PANEL_W - (IMAGE_ROOM if danger else 0)) / 2
	_title.text = title
	_title.position = at + Vector2(text_x, TITLE_Y)
	_hint.text = hint
	_hint.position = at + Vector2(text_x, HINT_Y)
	_image.visible = danger and _image.texture != null
	_image.position = at + Vector2(PANEL_W, 0) + IMAGE_OFFSET

	@warning_ignore("integer_division")
	var x := (PANEL_W - 2 * BUTTON_W - BUTTON_GAP) / 2
	@warning_ignore("integer_division")
	var text_y := (BUTTON_H - UiStyle.glyph_height() - 2 * UiStyle.TEXT_BOX_PAD) / 2
	for i in 2:
		_rects[i] = Rect2(at + Vector2(x + i * (BUTTON_W + BUTTON_GAP), PANEL_H - BUTTON_H - BUTTON_FROM_BOTTOM),
				Vector2(BUTTON_W, BUTTON_H))
		_answers[i].text = str(answers[i])
		_answers[i].selected = i == choice
		@warning_ignore("integer_division")
		_answers[i].position = _rects[i].position + Vector2(BUTTON_W / 2, text_y)
	_place_cursor()
	queue_redraw()


## 0 = izquierda, 1 = derecha, -1 = ninguna.
func answer_at(pos: Vector2) -> int:
	for i in 2:
		if _rects[i].has_point(pos):
			return i
	return -1


func answer_rect(index: int) -> Rect2:
	return _rects[index]


func panel_rect() -> Rect2:
	return _panel


func _place_cursor() -> void:
	if _cursor.texture == null:
		return
	var size := _cursor.texture.get_size()
	var rect := _rects[_choice]
	var text_w := UiText.text_width(_answers[_choice].text)
	_cursor.position = rect.position + Vector2(
			(BUTTON_W - text_w) * 0.5 - size.x - CURSOR_GAP, (BUTTON_H - size.y) * 0.5)


func _make_text(node_name: String) -> UiText:
	var text := UiText.new()
	text.name = node_name
	text.align = UiText.Align.CENTER
	add_child(text)
	return text


func _make_sprite(node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	return sprite


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, _view), COLOR_DIM, true)
	draw_rect(_panel, COLOR_BG, true)
	draw_outline(self, _panel, COLOR_OUTER_DANGER if _danger else COLOR_OUTER_CHOICE, 2.0)
	draw_outline(self, _panel.grow(-2.0), COLOR_INNER, 2.0)
	for i in 2:
		var focused := i == _choice
		draw_rect(_rects[i], COLOR_BTN_SEL_BG if focused else COLOR_BTN_IDLE_BG, true)
		draw_outline(self, _rects[i], COLOR_BTN_SEL_BORDER if focused else COLOR_BTN_IDLE_BORDER,
				1.5 if focused else 1.0)


static func draw_outline(canvas: CanvasItem, rect: Rect2, color: Color, thickness: float) -> void:
	var inner_h := maxf(rect.size.y - 2.0 * thickness, 0.0)
	var side_y := rect.position.y + thickness
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, thickness)), color, true)
	canvas.draw_rect(Rect2(rect.position.x, rect.end.y - thickness, rect.size.x, thickness), color, true)
	canvas.draw_rect(Rect2(rect.position.x, side_y, thickness, inner_h), color, true)
	canvas.draw_rect(Rect2(rect.end.x - thickness, side_y, thickness, inner_h), color, true)
