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
var _figure: Texture2D = null
## Esquina superior izquierda de la figura respecto al centro del medallón.
var _figure_pos := Vector2.ZERO
var _figure_scale := 1.0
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


## Figura opcional entre la imagen y el aro, recortada al hueco. pos es la
## esquina superior izquierda respecto al centro del medallón.
func set_figure(texture: Texture2D, pos: Vector2, scale_value: float) -> void:
	_figure = texture
	_figure_pos = pos
	_figure_scale = scale_value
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
	if _figure != null:
		var figure_hole := hole_radius()
		var figure_side := 2 * figure_hole + 1
		var figure := TouchAssets.derived(
			["figura", _figure, figure_hole, _figure_pos, _figure_scale],
			_cut_figure.bind(_figure, figure_hole, _figure_pos, _figure_scale)
		)
		add_blit(out, figure, Rect2(
			at - Vector2(figure_hole, figure_hole), Vector2(figure_side, figure_side)
		), Rect2(), image_mod)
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
	return _mask_circle(out, hole)


## Figura escalada sin suavizado y recortada al círculo del hueco.
static func _cut_figure(source: Texture2D, hole: int, pos: Vector2, scale_value: float) -> Texture2D:
	var side := 2 * hole + 1
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var img := source.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if scale_value != 1.0:
		img.resize(
			maxi(1, roundi(img.get_width() * scale_value)),
			maxi(1, roundi(img.get_height() * scale_value)),
			Image.INTERPOLATE_NEAREST
		)
	var at := Vector2i(roundi(pos.x) + hole, roundi(pos.y) + hole)
	var dst := Rect2i(at, img.get_size())
	var clip := dst.intersection(Rect2i(0, 0, side, side))
	if clip.has_area():
		var src := clip
		src.position = clip.position - at
		out.blend_rect(img, src, clip.position)
	return _mask_circle(out, hole)


## Deja transparente todo lo que quede fuera del círculo del hueco.
static func _mask_circle(img: Image, hole: int) -> Texture2D:
	var side := 2 * hole + 1
	for y in side:
		for x in side:
			if Vector2(x - hole, y - hole).length() > hole:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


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
