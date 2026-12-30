class_name LayoutEditorFrames
extends Node2D
## Marcos y tirador de LayoutEditor, y dónde va el tirador.
## Cuando HdLayer está disponible (y se pide en sync_hd), dibuja los marcos, el
## tirador y los textos auxiliares en la capa de ventana para que también se
## vean sobre las franjas negras.

var rects: Array[Rect2i] = []
var selected_idx: int = 0
var color_normal: Color = Color.WHITE
var color_selected: Color = Color.YELLOW
var handle_rect: Rect2i = Rect2i()
var handle_border_color: Color = Color.BLACK
## Rectángulos enviados a HdLayer en el último sync_hd() (pruebas).
var hd_drawn_rects: Array[Rect2] = []

var _layer: HdLayer = null
var _item := RID()
var _hd_texts: Array[UiText] = []
## "texto|selected|disabled" -> ImageTexture
var _text_textures: Dictionary = {}


func _draw() -> void:
	for i in rects.size():
		var r := rects[i]
		if r.size.x <= 0 or r.size.y <= 0:
			continue
		var col := color_selected if i == selected_idx else color_normal
		draw_rect(Rect2(r), col, false, 1.0)
	if handle_rect.size.x > 0 and handle_rect.size.y > 0:
		draw_rect(Rect2(handle_rect), color_selected, true)
		draw_rect(Rect2(handle_rect), handle_border_color, false, 1.0)


func hd_active() -> bool:
	return _layer != null


func sync_hd(order: int, texts: Array[UiText], enabled: bool) -> void:
	if not enabled or not HdLayer.available() or not HdLayer.is_shown(self):
		release_hd()
		return
	if _layer == null:
		_layer = HdLayer.acquire()
		if _layer == null:
			return
		_item = _layer.create_item(order, true)

	_restore_text_layers()
	_hd_texts.clear()
	visibility_layer = 0
	hd_drawn_rects.clear()

	RenderingServer.canvas_item_clear(_item)
	for i in rects.size():
		var r := rects[i]
		if r.size.x <= 0 or r.size.y <= 0:
			continue
		var col := color_selected if i == selected_idx else color_normal
		_add_border(Rect2(r), col)
		hd_drawn_rects.append(Rect2(r))
	if handle_rect.size.x > 0 and handle_rect.size.y > 0:
		var hr := Rect2(handle_rect)
		RenderingServer.canvas_item_add_rect(_item, hr, color_selected)
		_add_border(hr, handle_border_color)
		hd_drawn_rects.append(hr)

	for t in texts:
		if not is_instance_valid(t) or not t.visible or t.text == "":
			continue
		t.visibility_layer = 0
		_hd_texts.append(t)
		var tex := _texture_for_text(t)
		if tex == null:
			continue
		var draw_rect := Rect2(t.position + Vector2(t.align_offset_x(), 0), tex.get_size())
		RenderingServer.canvas_item_add_texture_rect(_item, draw_rect, tex.get_rid())
		hd_drawn_rects.append(draw_rect)


func release_hd() -> void:
	hd_drawn_rects.clear()
	_restore_text_layers()
	_hd_texts.clear()
	visibility_layer = 1
	if _layer == null:
		return
	RenderingServer.free_rid(_item)
	_item = RID()
	_layer.release()
	_layer = null


func _restore_text_layers() -> void:
	for t in _hd_texts:
		if is_instance_valid(t):
			t.visibility_layer = 1


func _add_border(r: Rect2, color: Color) -> void:
	var rs := RenderingServer
	rs.canvas_item_add_rect(_item, Rect2(r.position.x, r.position.y, r.size.x, 1.0), color)
	rs.canvas_item_add_rect(_item, Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), color)
	rs.canvas_item_add_rect(_item, Rect2(r.position.x, r.position.y, 1.0, r.size.y), color)
	rs.canvas_item_add_rect(_item, Rect2(r.end.x - 1.0, r.position.y, 1.0, r.size.y), color)


func _texture_for_text(t: UiText) -> ImageTexture:
	var key := "%s|%d|%d" % [t.text, 1 if t.selected else 0, 1 if t.disabled else 0]
	if _text_textures.has(key):
		return _text_textures[key] as ImageTexture
	var img := UiText.compose_image_for(t.text, t.selected, t.disabled)
	if img == null:
		return null
	var tex := ImageTexture.create_from_image(img)
	_text_textures[key] = tex
	return tex


func _exit_tree() -> void:
	release_hd()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		release_hd()


## Franjas que ocupan los bordes de los marcos y el tirador.
func covered_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in rects:
		if r.size.x <= 0 or r.size.y <= 0:
			continue
		var outer := Rect2(r).grow(1.0)
		out.append(Rect2(outer.position, Vector2(outer.size.x, 2.0)))
		out.append(Rect2(outer.position.x, outer.end.y - 2.0, outer.size.x, 2.0))
		out.append(Rect2(outer.position, Vector2(2.0, outer.size.y)))
		out.append(Rect2(outer.end.x - 2.0, outer.position.y, 2.0, outer.size.y))
	if handle_rect.has_area():
		out.append(Rect2(handle_rect))
	return out


## Zona de toque de `side` px del tirador: crece alejándose de la pieza. En un
## borde se corre hacia dentro de bounds solo si así no pisa la pieza.
static func handle_hit_area(handle: Rect2i, piece: Rect2i, bounds: Rect2i, side: int) -> Rect2:
	var handle_f := Rect2(handle)
	var piece_f := Rect2(piece)
	var area := Rect2(handle_f.position, Vector2(side, side))
	for axis in 2:
		if handle_f.get_center()[axis] < piece_f.get_center()[axis]:
			area.position[axis] = handle_f.end[axis] - side
	for axis in 2:
		var moved := area
		moved.position[axis] = clampf(area.position[axis], bounds.position[axis], bounds.end[axis] - side)
		if not moved.intersects(piece_f):
			area = moved
	return area


## Tirador de `side` px junto a la primera esquina de la pieza que cabe en
## bounds (abajo a la derecha primero); si no cabe en ninguna, arrimado dentro.
static func handle_beside(r: Rect2i, bounds: Rect2i, side: int) -> Rect2i:
	var size := Vector2i(side, side)
	for corner: Vector2i in [
		r.end,
		Vector2i(r.end.x, r.position.y - side),
		Vector2i(r.position.x - side, r.end.y),
		r.position - size,
	]:
		if bounds.encloses(Rect2i(corner, size)):
			return Rect2i(corner, size)
	return Rect2i(r.end.clamp(bounds.position, bounds.position.max(bounds.end - size)), size)
