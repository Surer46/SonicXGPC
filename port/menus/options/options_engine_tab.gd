class_name OptionsEngineTab
extends Node2D
## Contenido de la pestaña ENGINE de OPTIONS (A195): «MADE IN» y el logo de Godot.

const LABEL := "MADE IN"
const LOGO_PATH := "res://assets/creditos/godot_logo.png"
## Separación entre el texto y el logo.
const LOGO_GAP := 8

var missing_assets: Array[String] = []

var _label: UiText = null
var _logo: Sprite2D = null


func setup() -> void:
	_label = UiText.new()
	_label.name = "MadeIn"
	_label.text = LABEL
	add_child(_label)

	_logo = Sprite2D.new()
	_logo.name = "Logo"
	_logo.centered = false
	if ResourceLoader.exists(LOGO_PATH):
		_logo.texture = load(LOGO_PATH) as Texture2D
	if _logo.texture == null:
		missing_assets.append(LOGO_PATH)
	add_child(_logo)


## Centra el conjunto en horizontal entre left y view_width y en vertical entre
## top y bottom. Si no cabe, empieza en top para no pisar las pestañas.
@warning_ignore("integer_division")
func layout(view_width: int, top: int, bottom: int, left: int = 0) -> void:
	var text_size := Vector2i(UiText.text_width(LABEL), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	var logo_size := Vector2i(_logo.texture.get_size()) if _logo.texture != null else Vector2i.ZERO
	var height := text_size.y + LOGO_GAP + logo_size.y
	var y := maxi(top, top + (bottom - top - height) / 2)
	_label.position = Vector2((left + view_width - text_size.x) / 2, y)
	_logo.position = Vector2((left + view_width - logo_size.x) / 2, y + text_size.y + LOGO_GAP)


func label_rect() -> Rect2:
	return Rect2(
		_label.position,
		Vector2(UiText.text_width(LABEL), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	)


func logo_rect() -> Rect2:
	if _logo.texture == null:
		return Rect2()
	return Rect2(_logo.position, _logo.texture.get_size())


func visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = [label_rect()]
	if _logo.texture != null:
		out.append(logo_rect())
	return out
