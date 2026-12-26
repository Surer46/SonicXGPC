class_name TouchConfirm
extends Node2D
## Ventana de pregunta de los menús táctiles, con dos respuestas: NO / YES salvo
## que se pidan otras (A211, A214, A334).
##
## Solo dibujo: oscurece la vista, pinta el panel con título, pista y las dos
## placas. Quien la usa lee el gesto (answer_at) y decide cuándo se ve.

const PANEL_SIZE := Vector2(328, 124)
const PANEL_EDGE := 8
const PANEL_SKEW := 4.0
const ANSWER_SIZE := Vector2i(126, 38)
const ANSWER_GAP := 18
const PANEL_TITLE_Y := 16
const PANEL_HINT_Y := 46
const PANEL_ANSWERS_Y := 68
const DIM_COLOR := Color(0.0, 0.0, 8.0 / 255.0, 165.0 / 255.0)
const PANEL_FILL := Color("202038")
const PANEL_LINE := Color("606890")

var _view := Vector2.ZERO
var _panel := Rect2()
var _title: TouchTitle = null
var _hint: UiText = null
## [NO, YES]
var _answers: Array[TouchPlate] = []
var _answer_titles: Array[TouchTitle] = []
## La segunda respuesta borra algo: va en roja y la dorada en reposo es la otra.
var _danger := true


func _init() -> void:
	name = "Overlay"
	_title = TouchTitle.new()
	_title.set_align(UiText.Align.CENTER)
	add_child(_title)
	_hint = UiText.new()
	_hint.align = UiText.Align.CENTER
	add_child(_hint)
	for value: String in ["NO", "YES"]:
		var piece := TouchPlate.new()
		piece.name = value
		piece.set_size(ANSWER_SIZE.x, ANSWER_SIZE.y)
		add_child(piece)
		_answers.append(piece)
		var title := TouchTitle.new()
		title.set_align(UiText.Align.CENTER)
		title.set_text(value)
		add_child(title)
		_answer_titles.append(title)


func set_texts(title: String, hint: String, answers: Array = ["NO", "YES"], danger := true) -> void:
	_title.set_text(title)
	_hint.text = hint
	_danger = danger
	for i in 2:
		_answer_titles[i].set_text(str(answers[i]))


## Coloca la ventana y pinta las respuestas según el cursor y el parpadeo.
func apply(view: Vector2, safe: Rect2i, show_cursor: bool, yes_selected: bool,
		blink: TouchBlink) -> void:
	var size := Vector2(minf(PANEL_SIZE.x, safe.size.x - PANEL_EDGE * 2), PANEL_SIZE.y)
	_view = view
	_panel = Rect2((Vector2(safe.position) + (Vector2(safe.size) - size) / 2.0).floor(), size)
	queue_redraw()
	var cx := _panel.position.x + floorf(_panel.size.x / 2.0)
	_title.position = Vector2(cx, _panel.position.y + PANEL_TITLE_Y)
	_hint.position = Vector2(cx, _panel.position.y + PANEL_HINT_Y)
	for i in 2:
		var piece := _answers[i]
		var width := piece.logical_rect().size.x
		var x := cx - width - ANSWER_GAP / 2.0 if i == 0 else cx + ANSWER_GAP / 2.0
		piece.position = Vector2(floorf(x), _panel.position.y + PANEL_ANSWERS_Y)
		var title := _answer_titles[i]
		title.position = piece.position + Vector2(floorf(width / 2.0),
				floorf((piece.logical_rect().size.y - title.logical_rect().size.y) / 2.0))
	_answers[0].set_state(TouchPlate.State.SELECTED if show_cursor and not yes_selected
			else TouchPlate.State.NORMAL)
	_answers[1].set_state(TouchPlate.State.RED if _danger
			else (TouchPlate.State.SELECTED if show_cursor and yes_selected else TouchPlate.State.NORMAL))
	# Con cursor, NO lleva letras doradas y YES solo con el foco; sin él, ninguna.
	_answer_titles[0].set_silver(not ((show_cursor and (_danger or not yes_selected)) or blink.lit_for(_answers[0])))
	_answer_titles[1].set_silver(not ((show_cursor and yes_selected) or blink.lit_for(_answers[1])))


func plate(yes: bool) -> TouchPlate:
	return _answers[1 if yes else 0]


func answer_title(yes: bool) -> TouchTitle:
	return _answer_titles[1 if yes else 0]


func hit_rect(yes: bool) -> Rect2:
	return plate(yes).hit_rect()


## 0 = NO, 1 = YES, -1 = ninguna.
func answer_at(pos: Vector2) -> int:
	for i in 2:
		if _answers[i].hit_rect().has_point(pos):
			return i
	return -1


func panel_rect() -> Rect2:
	return _panel


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, _view), DIM_COLOR)
	var p := _panel
	var points := PackedVector2Array([
		p.position + Vector2(PANEL_SKEW, 0), Vector2(p.end.x, p.position.y),
		p.end - Vector2(PANEL_SKEW, 0), Vector2(p.position.x, p.end.y),
	])
	draw_colored_polygon(points, PANEL_FILL)
	points.append(points[0])
	draw_polyline(points, PANEL_LINE, 1.0)
