extends RefCounted
## A187: fondo de SEGA sin tiras. En vistas más anchas que la imagen, un solo
## sprite de fondo estirado en horizontal desde su centro y con filtro lineal;
## en 320 y 427, el fondo de siempre.

const CLASSIC := Vector2i(320, 240)
const WIDE := Vector2i(427, 240)
const FILTER_DEFAULT := CanvasItem.TEXTURE_FILTER_PARENT_NODE
## Fondo, tres corredores y logotipo.
const CHILDREN := 5


static func _sega(view: Vector2i) -> IntroSega:
	var sega := IntroSega.new()
	sega.setup(view, false)
	return sega


static func _fondo_sprites(sega: IntroSega) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for node in sega.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if str(sprite.name).begins_with("Fondo"):
			out.append(sprite)
	return out


static func _fondo_rect(sega: IntroSega) -> Rect2:
	var bg := sega.background_sprite()
	if bg.texture == null:
		return Rect2()
	return Rect2(bg.position, bg.texture.get_size() * bg.scale)


## 320 y 427: misma imagen, tamaño, posición y filtro que antes de A187.
func test_320_y_427_sin_cambios() -> Variant:
	for caso: Array in [[CLASSIC, "fondo_sega_4x3.png"], [WIDE, "fondo_sega_16x9.png"]]:
		var view: Vector2i = caso[0]
		var sega := _sega(view)
		var bg := sega.background_sprite()
		var err := ""
		if sega.get_node_or_null("FondoIzq") != null or sega.get_node_or_null("FondoDer") != null:
			err = "%s: aparecen tiras" % str(view)
		if err == "" and _fondo_sprites(sega).size() != 1:
			err = "%s: %d sprites de fondo" % [str(view), _fondo_sprites(sega).size()]
		if err == "" and bg.position != Vector2.ZERO:
			err = "%s: fondo en %s" % [str(view), str(bg.position)]
		if err == "" and bg.scale != Vector2.ONE:
			err = "%s: escala %s" % [str(view), str(bg.scale)]
		if err == "" and bg.texture_filter != FILTER_DEFAULT:
			err = "%s: filtro %d" % [str(view), bg.texture_filter]
		if err == "" and (bg.texture == null or not bg.texture.resource_path.ends_with(caso[1])):
			err = "%s: imagen %s" % [str(view), str(bg.texture)]
		sega.free()
		if err != "":
			return err
	return true


## 520 y 576: un solo fondo que cubre la vista entera, centrado y con filtro lineal.
func test_vistas_anchas_un_solo_fondo() -> Variant:
	for width: int in [520, 576]:
		var view := Vector2i(width, 240)
		var sega := _sega(view)
		var bg := sega.background_sprite()
		var sprites := _fondo_sprites(sega)
		var rect := _fondo_rect(sega)
		var err := ""
		if sprites.size() != 1 or sprites[0] != bg:
			err = "%d: %d sprites de fondo" % [width, sprites.size()]
		if err == "" and not rect.encloses(Rect2(Vector2.ZERO, Vector2(view))):
			err = "%d: el fondo deja hueco: %s" % [width, str(rect)]
		if err == "" and (rect.get_center() - Vector2(view) / 2).length() > 0.5:
			err = "%d: fondo descentrado: %s" % [width, str(rect.get_center())]
		if err == "" and bg.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR:
			err = "%d: filtro %d, no lineal" % [width, bg.texture_filter]
		if err == "" and bg.scale.y != 1.0:
			err = "%d: se estira en vertical: %s" % [width, str(bg.scale)]
		sega.free()
		if err != "":
			return err
	return true


## Cambiar de vista no deja tiras ni nodos sobrantes, y volver a una estrecha
## recupera su escala y su filtro.
func test_cambio_de_vista_sin_sobrantes() -> Variant:
	var sega := _sega(Vector2i(520, 240))
	var err := ""
	for paso: Vector2i in [WIDE, Vector2i(576, 240), CLASSIC]:
		sega.setup(paso, false)
		if _fondo_sprites(sega).size() != 1:
			err = "%s: %d sprites de fondo" % [str(paso), _fondo_sprites(sega).size()]
		if err == "" and sega.get_child_count() != CHILDREN:
			err = "%s: %d hijos, esperado %d" % [str(paso), sega.get_child_count(), CHILDREN]
		if err != "":
			break
	var bg := sega.background_sprite()
	if err == "" and (bg.scale != Vector2.ONE or bg.texture_filter != FILTER_DEFAULT):
		err = "al volver a 320: escala %s, filtro %d" % [str(bg.scale), bg.texture_filter]
	sega.free()
	return true if err == "" else err
