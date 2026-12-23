class_name UiText
extends Node2D
## Texto de interfaz con fuente pixel-art compartida (A75).
##
## Solo dibujo: pinta cada palabra con su caja del color de fondo (1 px alrededor
## de las letras, sin caja en los espacios) y colorea los glifos fila a fila con
## el degradado elegido o normal de UiStyle.

enum Align {
	LEFT,
	CENTER,
	RIGHT,
}

var text: String = "":
	set(value):
		if text == value:
			return
		text = value
		_dirty = true
		queue_redraw()

var selected: bool = false:
	set(value):
		if selected == value:
			return
		selected = value
		_dirty = true
		queue_redraw()

var disabled: bool = false:
	set(value):
		if disabled == value:
			return
		disabled = value
		_dirty = true
		queue_redraw()

var align: Align = Align.LEFT:
	set(value):
		if align == value:
			return
		align = value
		queue_redraw()

var _dirty := true
var _image: Image = null
var _texture: ImageTexture = null


static func _layout(value: String, warn_missing: bool) -> Dictionary:
	if not UiStyle.ensure_loaded() or value.is_empty():
		return {"width": 0, "height": 0, "boxes": [], "glyphs": []}

	var pad := UiStyle.TEXT_BOX_PAD
	var gw := UiStyle.glyph_width()
	var gh := UiStyle.glyph_height()
	var adv := UiStyle.glyph_advance()
	var sp := UiStyle.space_width()
	var box_h := gh + 2 * pad

	var boxes: Array[Rect2i] = []
	var glyphs: Array[Dictionary] = []
	var cursor := pad
	var word_start := -1
	var word_end := -1
	var max_x := 0

	for i in value.length():
		var ch := value.substr(i, 1)
		if ch == " ":
			if word_start >= 0:
				boxes.append(Rect2i(word_start - pad, 0, (word_end - word_start) + 2 * pad, box_h))
				max_x = maxi(max_x, word_end + pad)
				word_start = -1
			cursor += sp
		elif UiStyle.has_glyph(ch):
			if word_start < 0:
				word_start = cursor
			glyphs.append({"ch": ch, "x": cursor, "y": pad})
			word_end = cursor + gw
			cursor += adv
		else:
			if warn_missing:
				push_warning("UiText: glifo inexistente '%s'" % ch)

	if word_start >= 0:
		boxes.append(Rect2i(word_start - pad, 0, (word_end - word_start) + 2 * pad, box_h))
		max_x = maxi(max_x, word_end + pad)

	return {
		"width": max_x,
		"height": box_h if max_x > 0 else 0,
		"boxes": boxes,
		"glyphs": glyphs,
	}


static func text_width(value: String) -> int:
	var info := _layout(value, false)
	return int(info["width"])


static func compose_image_for(value: String, is_selected: bool, is_disabled: bool = false) -> Image:
	var info := _layout(value, true)
	var width := int(info["width"])
	var height := int(info["height"])
	if width <= 0 or height <= 0:
		return null

	var atlas := UiStyle.atlas_image()
	if atlas == null:
		return null

	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var bg := UiStyle.color_fondo()
	var boxes: Array = info["boxes"]
	for box_var in boxes:
		var box: Rect2i = box_var
		img.fill_rect(box, bg)

	var gradient := UiStyle.gradient_selected() if is_selected else UiStyle.gradient_normal()
	var glyphs: Array = info["glyphs"]
	for g_var in glyphs:
		var g: Dictionary = g_var
		var ch: String = g["ch"]
		var dst_x := int(g["x"])
		var dst_y := int(g["y"])
		var src := UiStyle.glyph_rect(ch)
		for row in src.size.y:
			var row_color: Color = UiStyle.COLOR_LOCKED if is_disabled else gradient[row]
			for col in src.size.x:
				if atlas.get_pixel(src.position.x + col, src.position.y + row).a > 0.5:
					img.set_pixel(dst_x + col, dst_y + row, row_color)

	return img


func compose_image() -> Image:
	return compose_image_for(text, selected, disabled)


## Rectángulo que ocupa un texto a la vista; vacío si no pinta nada.
static func visible_rect(node: UiText) -> Rect2:
	if node == null or not node.visible or node.text == "":
		return Rect2()
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(node.position.x + node.align_offset_x(), node.position.y, text_width(node.text), h)


func align_offset_x() -> int:
	var w := text_width(text)
	match align:
		Align.CENTER:
			return -int(w / 2)
		Align.RIGHT:
			return -w
		_:
			return 0


func _rebuild() -> void:
	_dirty = false
	_image = compose_image()
	if _image == null:
		_texture = null
	else:
		_texture = ImageTexture.create_from_image(_image)


func _draw() -> void:
	if _dirty:
		_rebuild()
	if _texture == null:
		return
	draw_texture(_texture, Vector2(align_offset_x(), 0))
