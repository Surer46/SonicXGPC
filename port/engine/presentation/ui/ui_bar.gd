class_name UiBar
extends Node2D
## Barra de 16 segmentos de 7x10 px con borde oscuro de 1 px (A75).
##
## Solo dibujo: los segmentos llenos usan el degradado elegido o normal de
## UiStyle y los vacíos usan «vacio_barra». Valor de 0 a 16.

var value: int = 0:
	set(v):
		var clamped := clampi(v, 0, UiStyle.BAR_SEGMENTS)
		if value == clamped:
			return
		value = clamped
		_dirty = true
		queue_redraw()

var selected: bool = false:
	set(v):
		if selected == v:
			return
		selected = v
		_dirty = true
		queue_redraw()

var _dirty := true
var _image: Image = null
var _texture: ImageTexture = null


static func compose_image_for(bar_value: int, is_selected: bool) -> Image:
	if not UiStyle.ensure_loaded():
		return null

	var clamped := clampi(bar_value, 0, UiStyle.BAR_SEGMENTS)
	var seg_w := UiStyle.BAR_SEG_WIDTH
	var seg_h := UiStyle.BAR_SEG_HEIGHT
	var border := UiStyle.BAR_BORDER
	var inner_w := seg_w - 2 * border
	var inner_h := seg_h - 2 * border

	var img := Image.create(UiStyle.BAR_WIDTH, UiStyle.BAR_HEIGHT, false, Image.FORMAT_RGBA8)
	var border_color := UiStyle.color_fondo()
	var empty_color := UiStyle.color_vacio_barra()
	var gradient := UiStyle.gradient_selected() if is_selected else UiStyle.gradient_normal()
	var grad_len := gradient.size()

	for seg in UiStyle.BAR_SEGMENTS:
		var x0 := seg * seg_w
		img.fill_rect(Rect2i(x0, 0, seg_w, seg_h), border_color)
		if seg < clamped:
			for ry in inner_h:
				var grad_idx := int(ry * grad_len / inner_h)
				var row_color: Color = gradient[grad_idx]
				img.fill_rect(Rect2i(x0 + border, border + ry, inner_w, 1), row_color)
		else:
			img.fill_rect(Rect2i(x0 + border, border, inner_w, inner_h), empty_color)

	return img


func compose_image() -> Image:
	return compose_image_for(value, selected)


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
	draw_texture(_texture, Vector2.ZERO)
