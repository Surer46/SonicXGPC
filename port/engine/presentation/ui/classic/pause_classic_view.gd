class_name PauseClassicView
extends Node2D
## Vista clásica del menú de pausa (A117): velo, recuadro, rótulo PAUSED, cursor,
## filas, confirmación NO/YES y ayudas de teclas.
##
## Solo dibujo y lectura de teclado, mando y ratón. Recibe el estado ya calculado
## (show_state) y avisa con señales: no congela, no suena y no decide qué fila
## está bloqueada.

signal row_clicked(id: String)
signal move_requested(delta: int)
signal accept_requested
signal back_requested
## Cambiar entre NO y YES, y responder con un clic.
signal answer_toggled
signal answer_clicked(yes: bool)

const BOX_WIDTH := 152
const BOX_PAD_Y := 14
const ROW_STEP := 18
const ROW_HIT_PAD_X := 6
const ROW_HIT_PAD_Y := 3
const CONFIRM_SPREAD := 30
const CURSOR_GAP := 6
const BOX_MIN_Y := 10
const BOX_BOTTOM_PAD := 16

const DIM_COLOR := Color(0.0, 0.0, 8.0 / 255.0, 148.0 / 255.0)
const BOX_FILL := Color(0.0, 0.0, 8.0 / 255.0, 232.0 / 255.0)
const BOX_OUTLINE := Color(0.0, 0.0, 0.0, 1.0)
const BOX_GOLD := Color("f8d800")
const BOX_CORNER := Color("f8f8f8")
const BOX_BEVEL := Color("383860")
const BOX_SHADOW := Color(0.0, 0.0, 0.0, 0.5)
const BAND_FILL := Color("282858")
const BAND_LINE := Color(0.973, 0.847, 0.0, 0.45)

## false en móvil o con la vista táctil: no se enseñan las ayudas de teclas.
var show_hints := true

var _view := UiStyle.MENU_VIEW_WIDE
var _box := Rect2i()
var _row_ids: Array[String] = []
var _main := false

var _canvas: _BoxCanvas = null
var _title: Sprite2D = null
var _cursor: Sprite2D = null
var _rows: Dictionary = {}
var _confirm_title: UiText = null
var _no: UiText = null
var _yes: UiText = null
var _hints: UiInputHints = null


class _BoxCanvas extends Node2D:
	var view := Vector2i.ZERO
	var box := Rect2i()
	var band := Rect2()
	var separator := -1

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(view)), DIM_COLOR)
		var r := Rect2(box)
		draw_rect(Rect2(r.position + Vector2(2, 2), r.size), BOX_SHADOW)
		draw_rect(r, BOX_FILL)
		draw_rect(r.grow(0.5), BOX_OUTLINE, false, 1.0)
		draw_rect(r.grow(-0.5), BOX_GOLD, false, 1.0)
		draw_rect(r.grow(-1.5), BOX_BEVEL, false, 1.0)
		for corner: Vector2 in [r.position, Vector2(r.end.x - 1, r.position.y),
				Vector2(r.position.x, r.end.y - 1), r.end - Vector2.ONE]:
			draw_rect(Rect2(corner, Vector2.ONE), BOX_CORNER)
		if separator >= 0:
			draw_rect(Rect2(r.position.x + 10, separator, r.size.x - 20, 1), BOX_BEVEL)
		if band.size != Vector2.ZERO:
			draw_rect(band, BAND_FILL)
			draw_rect(Rect2(band.position, Vector2(band.size.x, 1)), BAND_LINE)
			draw_rect(Rect2(band.position.x, band.end.y - 1, band.size.x, 1), BAND_LINE)


## labels: id -> texto de todas las filas posibles.
func build(labels: Dictionary, title_texture_path: String) -> void:
	_canvas = _BoxCanvas.new()
	_canvas.name = "Box"
	add_child(_canvas)
	_title = _sprite("Title", title_texture_path)
	_cursor = _sprite("Cursor", UiStyle.CURSOR_PATH)
	for id: String in labels:
		_rows[id] = _text("Row_%s" % id, str(labels[id]))
	_confirm_title = _text("ConfirmTitle", "")
	_no = _text("No", "NO")
	_yes = _text("Yes", "YES")
	_hints = UiInputHints.new()
	_hints.name = "InputHints"
	add_child(_hints)


func set_layout(view_size: Vector2i, _header_bottom: int = 0) -> void:
	_view = view_size


## Recoloca el recuadro de una lista de count filas (o de la confirmación).
func place_list_box(count: int) -> Rect2i:
	return place_box(Vector2i(BOX_WIDTH, BOX_PAD_Y * 2 + count * ROW_STEP))


## Recoloca el recuadro con un tamaño pedido (contenido de OPTIONS).
func place_box(size: Vector2i) -> Rect2i:
	var no_touch: Array[Rect2] = []
	_box = MenuTouchFit.place_box_avoiding_touch(size, _view, no_touch, BOX_MIN_Y, BOX_BOTTOM_PAD, 9)
	return _box


func set_active(value: bool) -> void:
	visible = value
	set_frame_visible(value)
	_hints.visible = value and show_hints
	if _hints.visible:
		_hints.layout(_view)
	if not value:
		_cursor.visible = false
		for t: UiText in _texts():
			t.visible = false


## Velo, recuadro y rótulo.
func set_frame_visible(value: bool) -> void:
	_canvas.visible = value
	_title.visible = value


## Un editor a pantalla completa tapa el menú.
func hide_cursor_and_hints() -> void:
	_cursor.visible = false
	_hints.visible = false


## La vista táctil dibuja el estado: las filas quedan ocultas, pero al día.
func hide_rows(enabled: Dictionary) -> void:
	for t: UiText in _texts():
		t.visible = false
	_cursor.visible = false
	for id: String in _rows:
		(_rows[id] as UiText).disabled = not enabled[id]


## state: {rows: ids visibles en orden, enabled: {id: bool}, selected, main,
## confirm, confirm_title, confirm_yes, options, separator, band}. main: lista
## principal; options: el recuadro lo ocupa el contenido de OPTIONS, que da
## separator y band.
func show_state(state: Dictionary) -> void:
	_row_ids.assign(state["rows"])
	_main = bool(state["main"])
	var selected := str(state["selected"])
	var enabled: Dictionary = state["enabled"]
	@warning_ignore("integer_division")
	var cx := _box.position.x + _box.size.x / 2
	var y := _box.position.y + BOX_PAD_Y + 4
	for id: String in _rows:
		var t: UiText = _rows[id]
		t.visible = _main and _row_ids.has(id)
		if not t.visible:
			continue
		t.disabled = not enabled[id]
		t.selected = id == selected
		t.position = Vector2(cx, y + _row_ids.find(id) * ROW_STEP)

	var confirming := bool(state["confirm"])
	var confirm_yes := bool(state["confirm_yes"])
	for t: UiText in [_confirm_title, _no, _yes]:
		t.visible = confirming
	if confirming:
		_confirm_title.text = str(state["confirm_title"])
		_confirm_title.position = Vector2(cx, y)
		_no.position = Vector2(cx - CONFIRM_SPREAD, y + ROW_STEP + 4)
		_yes.position = Vector2(cx + CONFIRM_SPREAD, y + ROW_STEP + 4)
		_no.selected = not confirm_yes
		_yes.selected = confirm_yes

	_title.position = Vector2(cx - _title_width() / 2.0, _box.position.y - 8).floor()

	_canvas.view = _view
	_canvas.box = _box
	_canvas.separator = -1
	_canvas.band = Rect2()
	_cursor.visible = false
	if bool(state["options"]):
		_canvas.separator = int(state["separator"])
		_canvas.band = state["band"]
	else:
		_place_selection(selected, confirm_yes)
	_canvas.queue_redraw()


func handle_input(event: InputEvent) -> bool:
	var at: Variant = UiInput.pointer_press(event)
	if at != null:
		return _click(at)
	if UiInput.is_back(event) or UiInput.is_start(event):
		back_requested.emit()
	elif _main and UiInput.is_up(event):
		move_requested.emit(-1)
	elif _main and UiInput.is_down(event):
		move_requested.emit(1)
	elif not _main and (UiInput.is_left(event) or UiInput.is_right(event)
			or UiInput.is_up(event) or UiInput.is_down(event)):
		answer_toggled.emit()
	elif UiInput.is_accept(event):
		accept_requested.emit()
	else:
		return false
	return true


func box_rect() -> Rect2i:
	return _box


func row_text(id: String) -> UiText:
	return _rows.get(id) as UiText


func row_hit_rect(id: String) -> Rect2:
	return _hit_rect(_rows.get(id) as UiText, true)


## Rectángulo tocable de NO o YES en la confirmación.
func answer_hit_rect(yes: bool) -> Rect2:
	return _hit_rect(_yes if yes else _no, false)


func input_hints() -> UiInputHints:
	return _hints


func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	out.append(Rect2(_box))
	out.append_array(_hints.visible_rects())
	return out


func _click(pos: Vector2) -> bool:
	if _main:
		for id in _row_ids:
			var t: UiText = _rows[id]
			if not t.disabled and row_hit_rect(id).has_point(pos):
				row_clicked.emit(id)
				return true
	else:
		for yes: bool in [false, true]:
			if answer_hit_rect(yes).has_point(pos):
				answer_clicked.emit(yes)
				return true
	return false


## Banda de la fila elegida y cursor junto a ella (o junto a NO / YES).
func _place_selection(selected: String, confirm_yes: bool) -> void:
	var sel: UiText = _rows[selected] if _main else (_yes if confirm_yes else _no)
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	if _main:
		_canvas.band = Rect2(_box.position.x + ROW_HIT_PAD_X, sel.position.y - ROW_HIT_PAD_Y,
				_box.size.x - ROW_HIT_PAD_X * 2, text_h + ROW_HIT_PAD_Y * 2)
	if _cursor.texture != null:
		_cursor.visible = true
		var size := _cursor.texture.get_size()
		_cursor.position = Vector2(sel.position.x + sel.align_offset_x() - size.x - CURSOR_GAP,
				sel.position.y + (text_h - size.y) / 2.0).floor()


func _texts() -> Array:
	return _rows.values() + [_confirm_title, _no, _yes]


func _title_width() -> float:
	return _title.texture.get_width() if _title.texture != null else 0.0


func _hit_rect(t: UiText, full_row: bool) -> Rect2:
	if t == null or not t.visible:
		return Rect2()
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var x := t.position.x + t.align_offset_x() - ROW_HIT_PAD_X
	var w := float(UiText.text_width(t.text) + ROW_HIT_PAD_X * 2)
	if full_row:
		x = _box.position.x + ROW_HIT_PAD_X
		w = _box.size.x - ROW_HIT_PAD_X * 2
	return Rect2(x, t.position.y - ROW_HIT_PAD_Y * 2, w, h + ROW_HIT_PAD_Y * 4)


func _sprite(node_name: String, path: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = node_name
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if path != "" and ResourceLoader.exists(path):
		s.texture = load(path) as Texture2D
	add_child(s)
	return s


func _text(node_name: String, value: String) -> UiText:
	var t := UiText.new()
	t.name = node_name
	t.text = value
	t.align = UiText.Align.CENTER
	t.visible = false
	add_child(t)
	return t
