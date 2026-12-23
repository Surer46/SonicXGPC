class_name TouchTitle
extends TouchPiece
## Texto grande con el atlas dorado o plateado (A207).
##
## position es el punto de anclaje según align (como UiText) y el borde de arriba.

## Contorno y sombra que la celda del glifo tiene además de la letra.
const CELL_BORDER := 3
const PRESS_SINK := 1.0

var _text := ""
var _silver := false
var _align := UiText.Align.LEFT


func set_text(value: String) -> void:
	if _text == value:
		return
	_text = value
	var glyphs: Dictionary = TouchAssets.big_font().get("glifos", {})
	for ch in _text:
		if ch != " " and not glyphs.has(ch):
			push_warning("TouchTitle: glifo inexistente '%s'" % ch)
	queue_redraw()


func set_silver(value: bool) -> void:
	_silver = value
	queue_redraw()


func set_align(value: UiText.Align) -> void:
	_align = value
	queue_redraw()


static func text_width(value: String) -> int:
	var font := TouchAssets.big_font()
	var glyphs: Dictionary = font.get("glifos", {})
	var cursor := 0
	var width := 0
	for ch in value:
		if ch == " ":
			cursor += int(font["espacio"])
		elif glyphs.has(ch):
			width = cursor + int(glyphs[ch][2]) - CELL_BORDER
			cursor += int(font["avance"])
	return width


func logical_rect() -> Rect2:
	var font := TouchAssets.big_font()
	var width := text_width(_text)
	var height := 0
	if width > 0:
		height = int(font["glifos"]["A"][3]) - CELL_BORDER
	var x := 0
	if _align == UiText.Align.CENTER:
		@warning_ignore("integer_division")
		x = -(width / 2)
	elif _align == UiText.Align.RIGHT:
		x = -width
	return Rect2(x, 0, width, height)


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var font := TouchAssets.big_font()
	var glyphs: Dictionary = font.get("glifos", {})
	var atlas := TouchAssets.texture("letras_plata" if _silver else "letras_oro")
	var origin := Vector2(logical_rect().position.x, PRESS_SINK if _pressed else 0.0)
	var anchor := Vector2(float(font["ancla"][0]), float(font["ancla"][1]))
	var cursor := 0
	for ch in _text:
		if ch == " ":
			cursor += int(font["espacio"])
		elif glyphs.has(ch):
			var g: Array = glyphs[ch]
			var src := Rect2(float(g[0]), float(g[1]), float(g[2]), float(g[3]))
			var at := origin + Vector2(cursor, 0) - anchor
			add_blit(out, atlas, Rect2(at, src.size), src)
			cursor += int(font["avance"])
	return out
