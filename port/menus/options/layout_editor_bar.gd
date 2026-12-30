class_name LayoutEditorBar
extends Node2D
## Título y botones RESET, BACK y DONE de LayoutEditor (A343). Esta es la forma
## con letras de la interfaz clásica; la táctil la amplía con placas.

## El botón se acaba de pulsar (para el sonido).
signal chosen(id: String)
## Toca hacer lo del botón.
signal activated(id: String)

const TITLE_TEXT := "DRAG TO MOVE"
const IDS: Array[String] = ["reset", "cancel", "done"]
const LABELS: Array[String] = ["RESET", "BACK", "DONE"]
const HIT_PAD := 4
const TITLE_GAP := 8
const BUTTON_GAP := 24

var _title: UiText = null
var _texts: Array[UiText] = []


func _init() -> void:
	name = "Bar"
	_title = UiText.new()
	_title.name = "Title"
	_title.text = TITLE_TEXT
	_title.align = UiText.Align.CENTER
	add_child(_title)
	_build_buttons()
	for i in IDS.size():
		var text := UiText.new()
		text.name = "Btn_%s" % IDS[i]
		text.text = LABELS[i]
		add_child(text)
		_texts.append(text)


## Coloca el bloque centrado en ese punto de la vista.
func layout(center: Vector2i) -> void:
	@warning_ignore("integer_division")
	var top := center.y - height() / 2
	_title.position = Vector2(center.x, top)
	_layout_buttons(center.x, top + _title_height() + TITLE_GAP)


## Alto del bloque de título y botones.
func height() -> int:
	return _title_height() + TITLE_GAP + _buttons_height()


func title_node() -> UiText:
	return _title


func choose(id: String) -> void:
	chosen.emit(id)
	activated.emit(id)


## Botón bajo el cursor del teclado o del mando, o -1.
func show_focus(index: int) -> void:
	for i in _texts.size():
		_texts[i].selected = i == index


func hit_rect(id: String) -> Rect2:
	var index := IDS.find(id)
	return Rect2() if index < 0 else UiText.hit_rect(_texts[index], HIT_PAD)


## Mientras un botón parpadea no se atiende nada más.
func is_busy() -> bool:
	return false


## Lo que tapa ahora mismo; nada mientras está escondida.
func occupied_rects() -> Array[Rect2]:
	if not visible:
		return []
	var out: Array[Rect2] = [UiText.visible_rect(_title)]
	for text in _texts:
		out.append(UiText.visible_rect(text))
	return out


func _build_buttons() -> void:
	pass


func _title_height() -> int:
	return UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD


func _buttons_height() -> int:
	return _title_height()


func _layout_buttons(center_x: int, top: int) -> void:
	var total := BUTTON_GAP * (LABELS.size() - 1)
	for label in LABELS:
		total += UiText.text_width(label)
	@warning_ignore("integer_division")
	var x := center_x - total / 2
	for text in _texts:
		text.position = Vector2(x, top)
		x += UiText.text_width(text.text) + BUTTON_GAP
