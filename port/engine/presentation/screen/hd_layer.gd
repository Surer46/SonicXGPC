class_name HdLayer
extends RefCounted
## Capa a la resolución real de la ventana (A209). El juego se dibuja a 240
## líneas y se amplía; esta capa es un viewport de RenderingServer del tamaño de
## la ventana que dibuja la imagen del juego en el mismo sitio que hoy (nearest)
## y, mientras existe, es lo único que se presenta en pantalla (A246). Encima, lo que le pidan en coordenadas lógicas de la vista, con filtro
## lineal y mipmaps.
##
## Es compartida: se crea con el primer acquire() y libera sus RID con el último
## release(). En headless no existe (salvo force_enabled, para las pruebas).
## Solo dibujo: no sabe qué se dibuja en ella.

## Meta de un Sprite2D: posición local con decimales que Mirror usa en lugar de
## la redondeada del nodo.
const EXACT_POSITION := &"hd_position"

## Crea la capa aunque no haya pantalla (pruebas).
static var force_enabled := false
static var _shared: HdLayer = null

var _users := 0
var _viewport := RID()
var _canvas := RID()
var _background := RID()
## Padre de todo lo que se dibuja en coordenadas lógicas.
var _content := RID()
## [ventana, vista, escala entera] ya aplicados.
var _applied: Array = []
var _rect := Rect2()
## ColorRect del árbol: candidatos a tapar lo que se dibuja aquí.
var _color_rects: Array[ColorRect] = []


static func available() -> bool:
	return force_enabled or DisplayServer.get_name() != "headless"


## La capa en uso, o null.
static func shared() -> HdLayer:
	return _shared


## Devuelve la capa compartida (null si no la hay en esta plataforma). Cada
## llamada con resultado pide su release().
static func acquire() -> HdLayer:
	if not available():
		return null
	if _shared == null:
		_shared = HdLayer.new()
		_shared._create()
	_shared._users += 1
	return _shared


func release() -> void:
	_users -= 1
	if _users > 0:
		return
	_destroy()
	if _shared == self:
		_shared = null


## Rectángulo de la ventana donde Godot pone la vista con aspecto KEEP, con
## escala entera o fraccionaria (misma cuenta que Window).
static func screen_rect(view: Vector2i, window: Vector2i, integer: bool) -> Rect2:
	if view.x <= 0 or view.y <= 0 or window.x <= 0 or window.y <= 0:
		return Rect2()
	var video := Vector2(window)
	var base := Vector2(view)
	var size := video
	if base.x / base.y < video.x / video.y:
		size.x = video.y * base.x / base.y
	else:
		size.y = video.x * base.y / base.x
	size = size.floor()
	if integer:
		size = base * maxf(minf(floorf(size.x / base.x), floorf(size.y / base.y)), 1.0)
	var margin := Vector2.ZERO
	if size.x < video.x:
		margin.x = roundf((video.x - size.x) / 2.0)
	if size.y < video.y:
		margin.y = roundf((video.y - size.y) / 2.0)
	return Rect2(margin, size)


## De coordenadas lógicas de la vista a píxeles de la ventana.
static func view_transform(view: Vector2i, rect: Rect2) -> Transform2D:
	if view.x <= 0 or view.y <= 0:
		return Transform2D.IDENTITY
	var scale := rect.size / Vector2(view)
	return Transform2D(Vector2(scale.x, 0.0), Vector2(0.0, scale.y), rect.position)


## Franjas de la ventana que quedan fuera de rect (como mucho cuatro).
static func margin_rects(window: Vector2i, rect: Rect2) -> Array[Rect2]:
	var full := Vector2(window)
	var out: Array[Rect2] = []
	for strip: Rect2 in [
		Rect2(0.0, 0.0, full.x, rect.position.y),
		Rect2(0.0, rect.end.y, full.x, full.y - rect.end.y),
		Rect2(0.0, rect.position.y, rect.position.x, rect.size.y),
		Rect2(rect.end.x, rect.position.y, full.x - rect.end.x, rect.size.y),
	]:
		if strip.size.x > 0.0 and strip.size.y > 0.0:
			out.append(strip)
	return out


## Rectángulo de la ventana que ocupa ahora la imagen del juego.
func window_rect() -> Rect2:
	return _rect


## Elemento de dibujo en coordenadas lógicas; order decide cuál queda encima.
func create_item(order: int, nearest := false) -> RID:
	var item := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, _content)
	RenderingServer.canvas_item_set_draw_index(item, order)
	RenderingServer.canvas_item_set_default_texture_filter(item,
			RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST if nearest
			else RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	return item


## Vuelve a pintar en item un trozo de la imagen del juego: lo que la propia
## imagen tiene ahí queda por encima de lo dibujado antes.
func add_game_rect(item: RID, rect: Rect2) -> void:
	var texture := _root().get_texture()
	var clipped := rect.intersection(Rect2(Vector2.ZERO, texture.get_size()))
	if clipped.has_area():
		RenderingServer.canvas_item_add_texture_rect_region(item, clipped, texture.get_rid(), clipped)


## Alfa acumulado de los ColorRect de pantalla completa que se dibujan por
## encima de node (fundidos).
func cover_alpha(node: CanvasItem) -> float:
	var clear := 1.0
	var view := Rect2(Vector2.ZERO, Vector2(_root().content_scale_size))
	var own_layer := layer_of(node)
	for i in range(_color_rects.size() - 1, -1, -1):
		if not is_instance_valid(_color_rects[i]):
			_color_rects.remove_at(i)
			continue
		var rect := _color_rects[i]
		if not is_shown(rect):
			continue
		var layer := layer_of(rect)
		if layer < own_layer:
			continue
		if layer == own_layer and not (rect.is_inside_tree() and node.is_inside_tree()
				and rect.is_greater_than(node)):
			continue
		if not (transform_of(rect) * Rect2(Vector2.ZERO, rect.size)).encloses(view):
			continue
		clear *= 1.0 - clampf(rect.color.a * rect.modulate.a * rect.self_modulate.a, 0.0, 1.0)
	return 1.0 - clear


## Capa de canvas en la que se dibuja node (0 sin CanvasLayer).
static func layer_of(node: Node) -> int:
	var at := node
	while at != null:
		if at is CanvasLayer:
			return (at as CanvasLayer).layer
		at = at.get_parent()
	return 0


## visible en el nodo y en todos sus padres (también sin árbol).
static func is_shown(node: Node) -> bool:
	var at := node
	while at != null and not at is Window:
		if at is CanvasItem and not (at as CanvasItem).visible:
			return false
		if at is CanvasLayer and not (at as CanvasLayer).visible:
			return false
		at = at.get_parent()
	return true


## Transformación de node en coordenadas de la vista, sin cámara (también sin
## árbol).
static func transform_of(node: Node) -> Transform2D:
	var out := Transform2D.IDENTITY
	var at := node
	while at != null:
		if at is Node2D:
			out = (at as Node2D).transform * out
		elif at is Control:
			out = Transform2D(0.0, (at as Control).position) * out
		elif at is CanvasLayer:
			return (at as CanvasLayer).transform * out
		at = at.get_parent()
	return out


## Aplica tamaño de ventana, vista y escalado si cambiaron (giro, pantalla
## completa, cambio de tamaño o de aspecto).
func refresh() -> void:
	var root := _root()
	# Cada cuadro: Window vuelve a enganchar la raíz al cambiar de tamaño.
	_present_root(root, false)
	var window := ScreenMode.window_size()
	var view := root.content_scale_size
	var integer := root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER
	var state: Array = [window, view, integer]
	if state == _applied or window.x <= 0 or window.y <= 0:
		return
	_applied = state
	_rect = screen_rect(view, window, integer)
	var rs := RenderingServer
	rs.viewport_set_size(_viewport, window.x, window.y)
	rs.canvas_item_clear(_background)
	# Solo las franjas negras: bajo la imagen del juego no se rellena dos veces.
	for margin in margin_rects(window, _rect):
		rs.canvas_item_add_rect(_background, margin, Color.BLACK)
	rs.canvas_item_add_texture_rect(_background, _rect, root.get_texture().get_rid())
	rs.canvas_item_set_transform(_content, view_transform(view, _rect))
	rs.viewport_attach_to_screen(_viewport, Rect2(Vector2.ZERO, Vector2(window)))


static func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## A246: mientras la capa existe solo ella se presenta en pantalla (la imagen
## del juego va dentro). Con dos viewports enganchados, el renderizador
## Compatibility intercambia búferes dos veces por cuadro: con vsync, 30 fps en
## una pantalla de 60 Hz. La raíz sigue dibujándose a su textura.
func _present_root(root: Window, on_screen: bool) -> void:
	var rs := RenderingServer
	var viewport := root.get_viewport_rid()
	if on_screen:
		rs.viewport_set_update_mode(viewport, RenderingServer.VIEWPORT_UPDATE_WHEN_VISIBLE)
		# Con la ventana de ahora: pudo cambiar después del último cuadro.
		rs.viewport_attach_to_screen(viewport, screen_rect(root.content_scale_size, ScreenMode.window_size(),
				root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER))
	else:
		rs.viewport_set_update_mode(viewport, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
		rs.viewport_attach_to_screen(viewport, Rect2(), DisplayServer.INVALID_WINDOW_ID)


func _create() -> void:
	var rs := RenderingServer
	_viewport = rs.viewport_create()
	rs.viewport_set_update_mode(_viewport, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	rs.viewport_set_clear_mode(_viewport, RenderingServer.VIEWPORT_CLEAR_ALWAYS)
	rs.viewport_set_active(_viewport, true)
	_canvas = rs.canvas_create()
	rs.viewport_attach_canvas(_viewport, _canvas)
	_background = rs.canvas_item_create()
	rs.canvas_item_set_parent(_background, _canvas)
	rs.canvas_item_set_default_texture_filter(_background, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	_content = rs.canvas_item_create()
	rs.canvas_item_set_parent(_content, _canvas)
	rs.canvas_item_set_draw_index(_content, 1)

	var tree := Engine.get_main_loop() as SceneTree
	for node in tree.root.find_children("*", "ColorRect", true, false):
		_color_rects.append(node as ColorRect)
	tree.node_added.connect(_on_node_added)
	tree.root.focus_entered.connect(_on_focus_entered)
	rs.frame_pre_draw.connect(refresh)
	refresh()


func _destroy() -> void:
	var rs := RenderingServer
	var tree := Engine.get_main_loop() as SceneTree
	tree.node_added.disconnect(_on_node_added)
	tree.root.focus_entered.disconnect(_on_focus_entered)
	rs.frame_pre_draw.disconnect(refresh)
	_present_root(tree.root, true)
	rs.viewport_set_active(_viewport, false)
	rs.viewport_attach_to_screen(_viewport, Rect2(), DisplayServer.INVALID_WINDOW_ID)
	for rid in [_content, _background, _canvas, _viewport]:
		rs.free_rid(rid)
	_content = RID()
	_background = RID()
	_canvas = RID()
	_viewport = RID()
	_applied = []
	_color_rects.clear()


func _on_node_added(node: Node) -> void:
	if node is ColorRect:
		_color_rects.append(node as ColorRect)


## Al volver de segundo plano se vuelve a enganchar a la pantalla.
func _on_focus_entered() -> void:
	_applied = []


## Copia en la capa, cuadro a cuadro, los Sprite2D de un nodo: los que tienen
## versión en alta definición dejan de dibujarse en la vista del juego y pasan a
## dibujarse aquí. Toma la capa solo mientras el nodo se ve.
class Mirror extends RefCounted:
	var _source: Node2D
	## func(sprite: Sprite2D) -> {texture: Texture2D, rect: Rect2} o {}.
	var _resolve: Callable
	## func() -> Array[Rect2]: zonas de la vista que van por encima.
	var _covers: Callable
	var _layer: HdLayer = null
	var _item := RID()
	var _cover_item := RID()
	## Lo dibujado en el último sync(), en orden: {sprite, texture, rect,
	## transform, alpha}; rect es local a transform, en coordenadas de la vista.
	var drawn: Array[Dictionary] = []
	## Veces que se han vuelto a enviar los comandos de dibujo (pruebas).
	var emissions := 0
	## Lo que tapa y el tamaño de la imagen del juego en el último envío.
	var _covered: Array = []

	func _init(p_source: Node2D, p_resolve: Callable, p_covers: Callable) -> void:
		_source = p_source
		_resolve = p_resolve
		_covers = p_covers
		RenderingServer.frame_pre_draw.connect(_on_frame)

	func active() -> bool:
		return _layer != null

	## Deja de copiar y devuelve los sprites a la vista del juego.
	func close() -> void:
		if RenderingServer.frame_pre_draw.is_connected(_on_frame):
			RenderingServer.frame_pre_draw.disconnect(_on_frame)
		release()

	func release() -> void:
		drawn.clear()
		_covered = []
		if _layer == null:
			return
		RenderingServer.free_rid(_item)
		RenderingServer.free_rid(_cover_item)
		_item = RID()
		_cover_item = RID()
		_layer.release()
		_layer = null
		if is_instance_valid(_source):
			for node in _source.find_children("*", "Sprite2D", true, false):
				_set_visibility_layer(node as Sprite2D, 1)

	func _on_frame() -> void:
		if is_instance_valid(_source) and _source.is_inside_tree():
			sync()
		else:
			release()

	func sync() -> void:
		if not is_instance_valid(_source) or not HdLayer.is_shown(_source):
			release()
			return
		if _layer == null:
			_layer = HdLayer.acquire()
			if _layer == null:
				return
			var order := HdLayer.layer_of(_source) * 2
			_item = _layer.create_item(order)
			_cover_item = _layer.create_item(order + 1, true)
		var alpha := _source.modulate.a * (1.0 - _layer.cover_alpha(_source))
		var next: Array[Dictionary] = []
		for node in _source.find_children("*", "Sprite2D", true, false):
			_collect_sprite(node as Sprite2D, alpha, next)
		# Copia: quien tapa puede devolver siempre la misma lista y cambiarla.
		var covers: Array[Rect2] = []
		covers.assign(_covers.call())
		var covered: Array = [covers, HdLayer._root().get_texture().get_size()]
		# Quieto: los comandos ya enviados siguen valiendo (A246).
		if next == drawn and covered == _covered:
			return
		drawn = next
		_covered = covered
		emissions += 1
		RenderingServer.canvas_item_clear(_item)
		RenderingServer.canvas_item_clear(_cover_item)
		for piece: Dictionary in drawn:
			RenderingServer.canvas_item_add_set_transform(_item, piece["transform"])
			RenderingServer.canvas_item_add_texture_rect(_item, piece["rect"],
					(piece["texture"] as Texture2D).get_rid(), false, piece["color"])
		for rect: Rect2 in covered[0]:
			_layer.add_game_rect(_cover_item, rect)

	static func _set_visibility_layer(sprite: Sprite2D, value: int) -> void:
		if sprite.visibility_layer != value:
			sprite.visibility_layer = value

	func _collect_sprite(sprite: Sprite2D, alpha: float, out: Array[Dictionary]) -> void:
		var piece: Dictionary = _resolve.call(sprite)
		if piece.is_empty():
			_set_visibility_layer(sprite, 1)
			return
		_set_visibility_layer(sprite, 0)
		if not HdLayer.is_shown(sprite):
			return
		var xf := HdLayer.transform_of(sprite)
		if sprite.has_meta(HdLayer.EXACT_POSITION):
			var local := sprite.transform
			local.origin = sprite.get_meta(HdLayer.EXACT_POSITION)
			xf = HdLayer.transform_of(sprite.get_parent()) * local
		var texture: Texture2D = piece["texture"]
		var rect: Rect2 = piece["rect"]
		var color := sprite.modulate * sprite.self_modulate
		color.a *= alpha
		out.append({"sprite": sprite, "texture": texture, "rect": rect, "transform": xf,
				"color": color, "alpha": color.a})
