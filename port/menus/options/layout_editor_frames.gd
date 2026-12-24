class_name LayoutEditorFrames
extends Node2D
## Marcos y tirador de LayoutEditor, y dónde van sus textos sin taparlos.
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


## Altura de un texto de `aw` x `ah` junto a la pieza: debajo si cabe y, si no,
## encima, sin pisar el número de tamaño (`size_r`) ni el tirador (`handle_r`).
static func label_y_beside(
	piece_r: Rect2i,
	left_x: int,
	aw: int,
	ah: int,
	size_r: Rect2,
	handle_r: Rect2,
	max_y: int,
	gap: int,
	min_y: int = 0
) -> int:
	# Preferir debajo de la pieza.
	var below_y := piece_r.end.y + gap
	for _i in 3:
		var cand := Rect2(left_x, below_y, aw, ah)
		var next_y := below_y
		if size_r.size.x > 0.0 and cand.intersects(size_r):
			next_y = maxi(next_y, ceili(size_r.end.y) + gap)
		if handle_r.size.x > 0.0 and cand.intersects(handle_r):
			next_y = maxi(next_y, ceili(handle_r.end.y) + gap)
		if next_y == below_y:
			break
		below_y = next_y
	if below_y + ah <= max_y:
		return below_y

	# Si no cabe debajo, colocar encima.
	var above_y := piece_r.position.y - ah - gap
	for _i in 3:
		var cand := Rect2(left_x, above_y, aw, ah)
		var next_y := above_y
		if size_r.size.x > 0.0 and cand.intersects(size_r):
			next_y = mini(next_y, floori(size_r.position.y) - ah - gap)
		if handle_r.size.x > 0.0 and cand.intersects(handle_r):
			next_y = mini(next_y, floori(handle_r.position.y) - ah - gap)
		if next_y == above_y:
			break
		above_y = next_y
	if above_y >= min_y:
		return above_y

	return clampi(above_y, min_y, max_y - ah)
