class_name IntroCaption
extends Node2D
## Rótulo centrado de la introducción (A139): letra de la interfaz (UiStyle) en
## blanco contorneado. La fuente no trae & . ni las comillas: se dibujan aquí.

const FILL := Color(0xF8 / 255.0, 0xF8 / 255.0, 0xF8 / 255.0)
const OUTLINE := Color(0x48 / 255.0, 0x48 / 255.0, 0x90 / 255.0)
const LINE_PITCH := 14
const OUTLINE_PX := 1
const EXTRA_GLYPHS := {
	"&": [" ###   ", "##     ", " ###   ", "## ## #", "##  ## ", " ### ##"],
	".": ["  ", "  ", "  ", "  ", "##", "##"],
	"\"": ["## ##", "## ##", " #  #", "     ", "     ", "     "],
}

var lines: Array[String] = []

var _textures: Array[ImageTexture] = []
var _view := Vector2i.ZERO


static func has_glyph(ch: String) -> bool:
	return ch == " " or EXTRA_GLYPHS.has(ch) or UiStyle.has_glyph(ch)


static func compose_line(value: String) -> Image:
	var pixels: Array[Vector2i] = []
	var cursor := OUTLINE_PX
	for i in value.length():
		var ch := value.substr(i, 1)
		if ch == " ":
			cursor += UiStyle.space_width()
		elif EXTRA_GLYPHS.has(ch):
			var rows: Array = EXTRA_GLYPHS[ch]
			for y in rows.size():
				var row: String = rows[y]
				for x in row.length():
					if row[x] == "#":
						pixels.append(Vector2i(cursor + x, OUTLINE_PX + y))
			cursor += (rows[0] as String).length() + 1
		elif UiStyle.has_glyph(ch):
			var src := UiStyle.glyph_rect(ch)
			var atlas := UiStyle.atlas_image()
			for y in src.size.y:
				for x in src.size.x:
					if atlas.get_pixel(src.position.x + x, src.position.y + y).a > 0.5:
						pixels.append(Vector2i(cursor + x, OUTLINE_PX + y))
			cursor += UiStyle.glyph_advance()
		else:
			push_warning("IntroCaption: glifo inexistente '%s'" % ch)
	if pixels.is_empty():
		return null

	var width := 0
	for p in pixels:
		width = maxi(width, p.x + 1 + OUTLINE_PX)
	var img := Image.create(width, UiStyle.glyph_height() + 2 * OUTLINE_PX, false, Image.FORMAT_RGBA8)
	for p in pixels:
		img.fill_rect(Rect2i(p - Vector2i.ONE * OUTLINE_PX, Vector2i.ONE * (2 * OUTLINE_PX + 1)), OUTLINE)
	for p in pixels:
		img.set_pixelv(p, FILL)
	return img


func show_lines(value: Array, view: Vector2i) -> void:
	if value == lines and view == _view:
		return
	lines.assign(value)
	_view = view
	_textures.clear()
	for line in lines:
		var img := compose_line(line)
		_textures.append(ImageTexture.create_from_image(img) if img != null else null)
	queue_redraw()


## Rectángulos en pantalla de cada línea, centrados.
func line_rects() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if _textures.is_empty():
		return out
	var height := UiStyle.glyph_height() + 2 * OUTLINE_PX
	@warning_ignore("integer_division")
	var top := (_view.y - ((_textures.size() - 1) * LINE_PITCH + height)) / 2
	for i in _textures.size():
		var width := _textures[i].get_width() if _textures[i] != null else 0
		@warning_ignore("integer_division")
		out.append(Rect2i((_view.x - width) / 2, top + i * LINE_PITCH, width, height))
	return out


func _draw() -> void:
	var rects := line_rects()
	for i in rects.size():
		if _textures[i] != null:
			draw_texture(_textures[i], Vector2(rects[i].position))
