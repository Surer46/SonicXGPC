class_name TouchMedal
extends TouchPiece
## Medallón con una imagen recortada en círculo (A207). position es el centro.
##
## No escala los aros: usa el radio disponible más cercano al pedido. La imagen
## se recorta por el centro (o se amplía sin suavizado si es menor que el hueco).

## Grosor del aro, igual que el generador de piezas: max(4, radio / 8).
const RIM_MIN := 4
const RIM_DIVISOR := 8
const LOCKED_IMAGE := Color(0.5, 0.5, 0.5)
const LOCKED_RIM := Color(0.75, 0.75, 0.75)
const PRESS_SINK := 1.0
## Fondo del hueco en los radios sin pieza «medallon_fondo».
const HOLE_COLOR := Color(16 / 255.0, 16 / 255.0, 32 / 255.0)

var _radius := 34
var _image: Texture2D = null
var _selected := false
var _locked := false


func set_radius(requested: int) -> void:
	_radius = TouchAssets.nearest(
		requested, TouchAssets.sizes_of("medallon_aro_", "_normal")
	)
	queue_redraw()


func radius() -> int:
	return _radius


func set_image(value: Texture2D) -> void:
	_image = value
	queue_redraw()


func set_selected(value: bool) -> void:
	_selected = value
	queue_redraw()


func set_locked(value: bool) -> void:
	_locked = value
	queue_redraw()


## Radio del hueco donde se ve la imagen.
func hole_radius() -> int:
	@warning_ignore("integer_division")
	return _radius - maxi(RIM_MIN, _radius / RIM_DIVISOR)


func logical_rect() -> Rect2:
	return Rect2(-_radius, -_radius, 2 * _radius + 1, 2 * _radius + 1)


func blits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := Vector2(0, PRESS_SINK if _pressed else 0.0)
	var image_mod := LOCKED_IMAGE if _locked else Color.WHITE
	var rim_mod := LOCKED_RIM if _locked else Color.WHITE
	var chosen := shows_chosen(_selected)
	if chosen:
		add_piece(out, "medallon_halo_%d" % _radius, at)
	var fill := "medallon_fondo_%d" % _radius
	var has_fill := TouchAssets.has_piece(fill)
	if has_fill:
		add_piece(out, fill, at, image_mod)
	# Sin fondo dibujado, el hueco tiene que tapar lo que pase por detrás.
	if _image != null or not has_fill:
		var hole := hole_radius()
		var side := 2 * hole + 1
		var back := Color.TRANSPARENT if has_fill else HOLE_COLOR
		var circle := TouchAssets.derived(
			["circulo", _image, hole], _cut_circle.bind(_image, hole, back)
		)
		add_blit(out, circle, Rect2(at - Vector2(hole, hole), Vector2(side, side)), Rect2(), image_mod)
	add_piece(out, "medallon_sombra_%d" % _radius, at, rim_mod)
	var ring := "elegido" if chosen else "normal"
	add_piece(out, "medallon_aro_%d_%s" % [_radius, ring], at, rim_mod)
	return out


## Disco del hueco: la imagen (o nada) sobre el color back.
static func _cut_circle(source: Texture2D, hole: int, back: Color) -> Texture2D:
	var side := 2 * hole + 1
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	out.fill(back)
	if source != null:
		var fitted := _fit_square(source, side)
		out.blend_rect(fitted, Rect2i(0, 0, side, side), Vector2i.ZERO)
	for y in side:
		for x in side:
			if Vector2(x - hole, y - hole).length() > hole:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(out)


## Cuadrado central de la imagen con el lado pedido, sin suavizado.
static func _fit_square(source: Texture2D, side: int) -> Image:
	var img := source.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var crop := mini(img.get_width(), img.get_height())
	@warning_ignore("integer_division")
	img = img.get_region(Rect2i(
		(img.get_width() - crop) / 2, (img.get_height() - crop) / 2, crop, crop
	))
	if crop < side:
		img.resize(side, side, Image.INTERPOLATE_NEAREST)
	elif crop > side:
		@warning_ignore("integer_division")
		img = img.get_region(Rect2i((crop - side) / 2, (crop - side) / 2, side, side))
	return img
