class_name OptionsEngineTab
extends Node2D
## Contenido de la pestaña ENGINE de OPTIONS (A195): crédito del port (A356),
## «MADE IN» y el logo de Godot.

const CREDIT := "PORT BY ZUY (HIVERGD)"
const LABEL := "MADE IN"
const LOGO_PATH := "res://assets/creditos/godot_logo.png"
## Separación entre el texto y el logo.
const LOGO_GAP := 8
## Separación entre el crédito y «MADE IN».
const CREDIT_GAP := 6

var missing_assets: Array[String] = []

var _credit: UiText = null
var _label: UiText = null
var _logo: Sprite2D = null


func setup() -> void:
	_credit = _add_text("Credit", CREDIT)
	_label = _add_text("MadeIn", LABEL)

	_logo = Sprite2D.new()
	_logo.name = "Logo"
	_logo.centered = false
	if ResourceLoader.exists(LOGO_PATH):
		_logo.texture = load(LOGO_PATH) as Texture2D
	if _logo.texture == null:
		missing_assets.append(LOGO_PATH)
	add_child(_logo)


func _add_text(node_name: String, text: String) -> UiText:
	var label := UiText.new()
	label.name = node_name
	label.text = text
	add_child(label)
	return label


## Centra el conjunto en horizontal entre left y view_width y en vertical entre
## top y bottom. Si no cabe, empieza en top para no pisar las pestañas.
@warning_ignore("integer_division")
func layout(view_width: int, top: int, bottom: int, left: int = 0) -> void:
	var credit_size := Vector2i(_text_size(CREDIT))
	var text_size := Vector2i(_text_size(LABEL))
	var logo_size := Vector2i(_logo.texture.get_size()) if _logo.texture != null else Vector2i.ZERO
	var height := credit_size.y + CREDIT_GAP + text_size.y + LOGO_GAP + logo_size.y
	var y := maxi(top, top + (bottom - top - height) / 2)
	_credit.position = Vector2((left + view_width - credit_size.x) / 2, y)
	y += credit_size.y + CREDIT_GAP
	_label.position = Vector2((left + view_width - text_size.x) / 2, y)
	_logo.position = Vector2((left + view_width - logo_size.x) / 2, y + text_size.y + LOGO_GAP)


static func _text_size(text: String) -> Vector2:
	return Vector2(UiText.text_width(text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)


func credit_rect() -> Rect2:
	return Rect2(_credit.position, _text_size(CREDIT))


func label_rect() -> Rect2:
	return Rect2(_label.position, _text_size(LABEL))


func logo_rect() -> Rect2:
	if _logo.texture == null:
		return Rect2()
	return Rect2(_logo.position, _logo.texture.get_size())


func visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = [credit_rect(), label_rect()]
	if _logo.texture != null:
		out.append(logo_rect())
	return out
