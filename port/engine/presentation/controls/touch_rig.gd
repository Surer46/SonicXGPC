class_name TouchRig
extends RefCounted
## Lo que comparten los controles táctiles del nivel y los de los menús: los
## ajustes, la palanca (nodos, perilla y sitio), el área y la copia en alta
## definición. Cada dueño pone sus botones y lee la entrada a su manera.

## Ajustes del dueño; null = los activos.
var settings: UserSettings = null
var root: Node2D = null
var stick_node: Node2D = null
var stick_knob: Sprite2D = null
var stick_arrows: Dictionary = {}
## "up_left"… -> Sprite2D; solo en los estilos con diagonal propia.
var stick_diagonals: Dictionary = {}
## "" / "up" / "up_left"… -> Texture2D; solo en estilos con compose_stick.
var _stick_composed: Dictionary = {}
## Estilo cuyas imágenes están puestas (TouchStyle).
var style := TouchStyle.DEFAULT
var stick_rect := Rect2i()
## Área segura para las posiciones de fábrica (A167).
var safe_rect := Rect2i()
## Pantalla completa en coordenadas de la vista (franjas incluidas) para limitar el ajuste.
var controls_rect := Rect2i()
var motion := StickMotion.new()
var hd_mirror: HdLayer.Mirror = null

var _missing: Array[String]
var _owner_name: String


## missing: la lista de imágenes que faltan del dueño; owner_name: para el error.
func _init(missing: Array[String], owner_name: String) -> void:
	_missing = missing
	_owner_name = owner_name


func current_settings() -> UserSettings:
	return settings if settings != null else UserSettings.active()


func is_directional() -> bool:
	return current_settings().touch_stick_mode == TouchLayout.StickMode.DIRECTIONAL


## Crea la raíz y la palanca bajo host.
func build(host: Node, root_name: String) -> void:
	root = Node2D.new()
	root.name = root_name
	host.add_child(root)

	stick_node = Node2D.new()
	stick_node.name = "Stick"
	root.add_child(stick_node)

	make_sprite("Base", null, stick_node)
	stick_knob = make_sprite("Knob", null, stick_node)

	# Flechas añadidas después de la perilla para quedar encima de todo.
	for dir_name in ["up", "down", "left", "right"]:
		var arrow := make_sprite("Arrow_%s" % dir_name, null, stick_node)
		arrow.visible = false
		stick_arrows[dir_name] = arrow
	apply_style()


func style_changed() -> bool:
	return TouchStyle.sanitize(current_settings().touch_style) != style


## Pone en la palanca las imágenes del estilo elegido.
func apply_style() -> void:
	style = TouchStyle.sanitize(current_settings().touch_style)
	_stick_composed.clear()
	if stick_node == null:
		return
	var base_tex := texture(TouchLayout.STICK_TEXTURES["base"])
	(stick_node.get_node("Base") as Sprite2D).texture = base_tex
	stick_knob.texture = texture(TouchLayout.STICK_TEXTURES["knob"])
	for dir_name: String in stick_arrows:
		(stick_arrows[dir_name] as Sprite2D).texture = texture(TouchLayout.STICK_TEXTURES[dir_name])
		(stick_arrows[dir_name] as Sprite2D).visible = false
	for sprite: Sprite2D in stick_diagonals.values():
		sprite.visible = false
	if bool(TouchStyle.data(style)["compose_stick"]):
		_compose_stick_textures(base_tex)
	if not bool(TouchStyle.data(style)["diagonals"]):
		return
	for vertical: String in ["up", "down"]:
		for horizontal: String in ["left", "right"]:
			var key := "%s_%s" % [vertical, horizontal]
			if not stick_diagonals.has(key):
				stick_diagonals[key] = make_sprite("Diagonal_" + key, null, stick_node)
				(stick_diagonals[key] as Sprite2D).visible = false
			(stick_diagonals[key] as Sprite2D).texture = load_texture(
					TouchStyle.diagonal_path(style, vertical, horizontal))


## Compone base + flechas en memoria una sola vez al aplicar el estilo (A511).
func _compose_stick_textures(base_tex: Texture2D) -> void:
	if base_tex == null:
		return
	_stick_composed[""] = base_tex
	var base_img := base_tex.get_image()
	if base_img == null:
		return
	base_img = base_img.duplicate()
	base_img.convert(Image.FORMAT_RGBA8)
	var arrow_imgs: Dictionary = {}
	for dir_name: String in ["up", "down", "left", "right"]:
		var arrow_tex := (stick_arrows[dir_name] as Sprite2D).texture
		if arrow_tex == null:
			continue
		var a_img := arrow_tex.get_image()
		if a_img == null:
			continue
		a_img = a_img.duplicate()
		a_img.convert(Image.FORMAT_RGBA8)
		arrow_imgs[dir_name] = a_img
		_stick_composed[dir_name] = _blend_on_base(base_img, [a_img])
	for vertical: String in ["up", "down"]:
		for horizontal: String in ["left", "right"]:
			if arrow_imgs.has(vertical) and arrow_imgs.has(horizontal):
				var key := "%s_%s" % [vertical, horizontal]
				_stick_composed[key] = _blend_on_base(
					base_img, [arrow_imgs[vertical], arrow_imgs[horizontal]]
				)
	if arrow_imgs.size() == 4:
		_stick_composed["all"] = _blend_on_base(
			base_img, [arrow_imgs["up"], arrow_imgs["down"], arrow_imgs["left"], arrow_imgs["right"]]
		)


static func _blend_on_base(base_img: Image, overlays: Array) -> ImageTexture:
	var out := base_img.duplicate()
	for overlay: Image in overlays:
		out.blend_rect(overlay, Rect2i(Vector2i.ZERO, overlay.get_size()), Vector2i.ZERO)
	return ImageTexture.create_from_image(out)


## Imagen del estilo actual para la de fábrica base_path.
func texture(base_path: String) -> Texture2D:
	return load_texture(TouchStyle.path(style, base_path))


## Enciende la palanca según las direcciones activas: en estilos con compose_stick
## cambia la textura de la base sin superponer piezas; si tiene diagonal propia,
## muestra esa pieza, y si no sus dos flechas.
func light_stick(active: Dictionary) -> void:
	var up := bool(active.get("up", false))
	var down := bool(active.get("down", false))
	var left := bool(active.get("left", false))
	var right := bool(active.get("right", false))
	if bool(TouchStyle.data(style)["compose_stick"]) and not _stick_composed.is_empty():
		for dir_name: String in stick_arrows:
			(stick_arrows[dir_name] as Sprite2D).visible = false
		for key: String in stick_diagonals:
			(stick_diagonals[key] as Sprite2D).visible = false
		var key := _composed_key(up, down, left, right)
		(stick_node.get_node("Base") as Sprite2D).texture = _stick_composed.get(key, _stick_composed[""])
		return
	var diagonal := ""
	if bool(TouchStyle.data(style)["diagonals"]) and up != down and left != right:
		diagonal = "%s_%s" % ["up" if up else "down", "left" if left else "right"]
	for dir_name: String in stick_arrows:
		(stick_arrows[dir_name] as Sprite2D).visible = diagonal == "" and bool(active.get(dir_name, false))
	for key: String in stick_diagonals:
		(stick_diagonals[key] as Sprite2D).visible = key == diagonal


static func _composed_key(up: bool, down: bool, left: bool, right: bool) -> String:
	if up and down and left and right:
		return "all"
	var vertical := "up" if up and not down else ("down" if down and not up else "")
	var horizontal := "left" if left and not right else ("right" if right and not left else "")
	if vertical != "" and horizontal != "":
		return "%s_%s" % [vertical, horizontal]
	if vertical != "":
		return vertical
	return horizontal


## Deshace build() y la copia en alta definición.
func clear(host: Node) -> void:
	if hd_mirror != null:
		hd_mirror.close()
		hd_mirror = null
	for child in host.get_children():
		host.remove_child(child)
		child.free()
	root = null
	stick_node = null
	stick_knob = null
	stick_arrows.clear()
	stick_diagonals.clear()
	_stick_composed.clear()


## covers: lo que se dibuja por encima de los controles.
func mirror(covers: Callable) -> void:
	hd_mirror = HdLayer.Mirror.new(root, _hd_piece, covers)


func _hd_piece(sprite: Sprite2D) -> Dictionary:
	return TouchStyle.hd_piece(style, sprite)


func release_mirror() -> void:
	if hd_mirror != null:
		hd_mirror.release()


## Devuelve true si el aviso obliga a soltarlo todo.
func handle_notification(what: int) -> bool:
	match what:
		Node.NOTIFICATION_PAUSED, Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			return true
		Object.NOTIFICATION_PREDELETE:
			release_mirror()
	return false


func apply_opacity() -> void:
	if root != null:
		var alpha := clampf(float(current_settings().touch_opacity) / 100.0, 0.0, 1.0)
		root.modulate = Color(1.0, 1.0, 1.0, alpha)


## El área segura o las franjas pueden cambiar sin que cambie la vista (giro, escalado).
func area_changed(view: Vector2i) -> bool:
	return ScreenMode.safe_rect(view) != safe_rect or ScreenMode.controls_rect(view) != controls_rect


func read_area(view: Vector2i) -> void:
	safe_rect = ScreenMode.safe_rect(view)
	controls_rect = ScreenMode.controls_rect(view)


func place_stick(rect: Rect2i, size_percent: int) -> void:
	stick_rect = rect
	if stick_node != null:
		var factor := TouchLayout.scale_factor(size_percent)
		stick_node.position = Vector2(rect.position)
		stick_node.scale = Vector2(factor, factor)


## Posición de un dedo respecto al centro de la palanca, en píxeles sin escalar.
func stick_delta(pos: Vector2, size_percent: int) -> Vector2:
	var center := Vector2(stick_rect.position) + Vector2(stick_rect.size) * 0.5
	return (pos - center) / maxf(TouchLayout.scale_factor(size_percent), 0.01)


## El destino vuelve al centro y la perilla lo alcanza según el modo
## (StickMotion). Con snap = true (ocultar, pausar, cambiar de escena) se centra
## al instante, sin animación pendiente (A194).
func release_stick(snap: bool) -> void:
	motion.release()
	if snap:
		motion.reset()


## Cambió la disposición o el modo: sin animación pendiente (A194, A223).
func relayout_stick() -> void:
	motion.relayout(is_directional())


func draw_knob() -> void:
	if stick_knob == null:
		return
	var rest := Vector2(TouchLayout.STICK_BASE_SIZE - TouchLayout.STICK_KNOB_SIZE) * 0.5
	var drawn := motion.drawn()
	stick_knob.position = Vector2(roundi(rest.x + drawn.x), roundi(rest.y + drawn.y))
	stick_knob.set_meta(HdLayer.EXACT_POSITION, rest + drawn)


func make_sprite(node_name: String, tex: Texture2D, parent: Node) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = tex
	parent.add_child(sprite)
	return sprite


func load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		_missing.append(path)
		push_error("%s: falta la imagen %s" % [_owner_name, path])
		return null
	return load(path) as Texture2D
