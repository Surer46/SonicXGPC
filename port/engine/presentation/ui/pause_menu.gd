class_name PauseMenu
extends CanvasLayer
## Menú de pausa del gameplay (A117), diseño en docs/eventos/menu-pausa.md.
##
## Solo interfaz: no conoce el nivel, la zona ni los menús. Quien lo monta
## congela la partida al recibir opened, la reanuda con resumed y atiende
## restart_requested, checkpoint_requested y exit_requested.
##
## El contenido de OPTIONS lo aporta options_factory: un Node2D con open(),
## box_size(), set_back_row(), set_box(), band_rect(), separator_y(),
## handle_input(), step(), is_modal(), text_rects() y las señales
## close_requested, layout_changed y modal_changed(bool).

signal opened
signal resumed
signal restart_requested
signal checkpoint_requested
signal exit_requested

## Estado de la fila CHECKPOINT.
enum Checkpoint { HIDDEN, LOCKED, READY }
## DONE: ya se pidió salir o reiniciar; no admite más entradas.
enum Screen { CLOSED, MAIN, OPTIONS, CONFIRM, DONE }

## Encima del HUD (10) y de los táctiles del nivel (15).
const PAUSE_LAYER := 25
const ACTION := &"pause"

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

const LABELS := {
	"continue": "CONTINUE",
	"options": "OPTIONS",
	"restart": "RESTART",
	"checkpoint": "CHECKPOINT",
	"exit": "EXIT",
}
const CONFIRM_TITLES := {"restart": "RESTART ACT", "exit": "EXIT LEVEL"}

## Imagen del rótulo PAUSED (la entrega quien monta el menú).
var title_texture_path := ""
## () -> bool: ¿se puede pausar ahora?
var can_open: Callable = Callable()
## () -> Checkpoint.
var checkpoint_state: Callable = Callable()
## () -> Node2D: contenido de OPTIONS.
var options_factory: Callable = Callable()
## () -> Rect2: botón de pausa dibujado en el HUD (vacío si no se ve).
var open_button_rect: Callable = Callable()

var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE

var _settings: UserSettings = null
var _mobile := false
var _screen: Screen = Screen.CLOSED
var _selected := "continue"
var _confirm_id := ""
var _confirm_yes := false
var _box := Rect2i()
var _drawn_state: Array = []

var _root: Node2D = null
var _canvas: _BoxCanvas = null
var _title: Sprite2D = null
var _cursor: Sprite2D = null
var _rows: Dictionary = {}
var _confirm_title: UiText = null
var _no: UiText = null
var _yes: UiText = null
var _hints: UiInputHints = null
var _touch: MenuTouchControls = null
var _panel: Node2D = null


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


func _init() -> void:
	name = "PauseMenu"
	layer = PAUSE_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(p_view: Vector2i, p_settings: UserSettings = null, p_mobile := false) -> void:
	view_size = p_view
	_settings = p_settings if p_settings != null else UserSettings.active()
	_mobile = p_mobile
	_build()
	visible = false
	_screen = Screen.CLOSED


func screen() -> Screen:
	return _screen


func is_open() -> bool:
	return _screen != Screen.CLOSED


func selected_id() -> String:
	return _selected


func confirm_is_yes() -> bool:
	return _confirm_yes


func box_rect() -> Rect2i:
	return _box


func options_panel() -> Node2D:
	return _panel


func touch_controls() -> MenuTouchControls:
	return _touch


func input_hints() -> UiInputHints:
	return _hints


## Filas del menú principal que se muestran, en orden.
func row_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in LABELS:
		if id != "checkpoint" or _checkpoint() != Checkpoint.HIDDEN:
			out.append(id)
	return out


func row_text(id: String) -> UiText:
	return _rows.get(id) as UiText


func row_hit_rect(id: String) -> Rect2:
	return _hit_rect(_rows.get(id) as UiText, true)


## Rectángulo tocable de NO o YES en la confirmación.
func answer_hit_rect(yes: bool) -> Rect2:
	return _hit_rect(_yes if yes else _no, false)


func open() -> bool:
	if _screen != Screen.CLOSED or _root == null:
		return false
	if can_open.is_valid() and not bool(can_open.call()):
		return false
	_screen = Screen.MAIN
	_selected = "continue"
	visible = true
	opened.emit()
	_relayout()
	return true


## Cierra el menú y reanuda.
func close() -> void:
	if _screen == Screen.CLOSED:
		return
	_drop_panel()
	_screen = Screen.CLOSED
	visible = false
	_touch.release_all()
	resumed.emit()


func _input(event: InputEvent) -> void:
	if handle_input(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _physics_process(_delta: float) -> void:
	step()


func step() -> void:
	if _screen == Screen.CLOSED or _screen == Screen.DONE:
		return
	_touch.step()
	if _panel != null:
		_panel.step()


func handle_input(event: InputEvent) -> bool:
	if _root == null or event == null:
		return false
	if _screen == Screen.CLOSED:
		return _handle_closed(event)
	# Teclas de función (F1 de depuración) siguen su camino.
	if event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		if code >= KEY_F1 and code <= KEY_F12:
			return false
	if _screen == Screen.DONE or UiInput.is_emulated_mouse(event):
		return true
	if _panel != null and _panel.is_modal():
		_panel.handle_input(event)
		return true

	var touch_was_visible := _touch.visible
	var hints_were_visible := _hints.visible
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	if touch_was_visible and _touch.handle_input(event):
		return true
	if hints_were_visible and _hints.handle_input(event):
		return true
	# Otro nodo puede haber visto antes la entrada: se compara con lo dibujado.
	if _input_state() != _drawn_state:
		_relayout()

	match _screen:
		Screen.OPTIONS:
			_panel.handle_input(event)
			_refresh()
		Screen.MAIN:
			_handle_main(event)
		Screen.CONFIRM:
			_handle_confirm(event)
	return true


func _handle_closed(event: InputEvent) -> bool:
	if event.is_action_pressed(ACTION, false):
		# Alt+Enter es del sistema, no de la pausa.
		if event is InputEventKey and (event as InputEventKey).alt_pressed:
			return false
		return open()
	var at: Variant = pointer_press(event)
	if at != null and open_button_rect.is_valid():
		var rect: Rect2 = open_button_rect.call()
		if rect.has_point(at):
			return open()
	return false


static func pointer_press(event: InputEvent) -> Variant:
	if UiInput.is_emulated_mouse(event):
		return null
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		return (event as InputEventScreenTouch).position
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			return mb.position
	return null


static func is_start(event: InputEvent) -> bool:
	if not (event is InputEventJoypadButton):
		return false
	var jb := event as InputEventJoypadButton
	return jb.pressed and jb.button_index == JOY_BUTTON_START


## Reparto compartido entre menús y pausa para no ocultar controles táctiles (A166).
## Devuelve Vector2i(left, right) restringido solo por los touch_rects que
## coinciden verticalmente con la banda [y_top, y_bottom).
static func touch_safe_x_for_band(
	y_top: float,
	y_bottom: float,
	base_left: int,
	base_right: int,
	touch_rects: Array[Rect2],
	view_width: int,
	pad: int = 2
) -> Vector2i:
	var left_m := base_left
	var right_x := base_right
	var half_x := float(view_width) * 0.5
	for r in touch_rects:
		if r.end.y <= y_top or r.position.y >= y_bottom:
			continue
		if r.get_center().x < half_x:
			left_m = maxi(left_m, int(ceilf(r.end.x)) + pad)
		else:
			right_x = mini(right_x, int(floorf(r.position.x)) - pad)
	return Vector2i(left_m, right_x)


## Y máxima libre por encima de todos los controles táctiles.
static func touch_safe_top(view_h: int, touch_rects: Array[Rect2], pad: int = 2) -> int:
	var top := view_h
	for r in touch_rects:
		top = mini(top, int(floorf(r.position.y)) - pad)
	return top


## Calcula la ventana de desplazamiento siguiendo la fila elegida.
## Devuelve Vector2i(scroll_offset, visible_count).
static func compute_scroll_window(count: int, selected: int, scroll: int, max_visible: int) -> Vector2i:
	if count <= 0:
		return Vector2i(0, 0)
	var vis := clampi(max_visible, 1, count)
	var max_scroll := maxi(0, count - vis)
	var next_scroll := clampi(scroll, 0, max_scroll)
	var sel := clampi(selected, 0, count - 1)
	if sel < next_scroll:
		next_scroll = sel
	elif sel >= next_scroll + vis:
		next_scroll = sel - vis + 1
	return Vector2i(clampi(next_scroll, 0, max_scroll), vis)


## Coloca un recuadro centrado si no pisa los controles táctiles; si los pisa,
## lo sube por encima de ellos y, si sigue sin caber entero, recorta su alto
## para que su contenido use desplazamiento sin ocultar los controles.
static func place_box_avoiding_touch(
	box_size: Vector2i,
	view_size_in: Vector2i,
	touch_rects: Array[Rect2],
	min_y: int,
	bottom_pad: int,
	title_pad: int = 0
) -> Rect2i:
	var max_y := maxi(view_size_in.y - box_size.y - bottom_pad, min_y)
	@warning_ignore("integer_division")
	var centered := Rect2i(
		Vector2i((view_size_in.x - box_size.x) / 2, clampi((view_size_in.y - box_size.y) / 2, min_y, max_y)),
		box_size
	)
	if touch_rects.is_empty():
		return centered
	var area := Rect2(centered).grow_individual(0.0, float(title_pad), 0.0, 0.0)
	var intersects := false
	for r in touch_rects:
		if r.intersects(area):
			intersects = true
			break
	if not intersects:
		return centered

	var safe_top := touch_safe_top(view_size_in.y, touch_rects, 0)
	var top_limit := min_y + title_pad
	var available_h := safe_top - top_limit
	if available_h <= 0:
		return centered
	var h := mini(box_size.y, available_h)
	var y := clampi(safe_top - h, top_limit, maxi(safe_top - h, top_limit))
	@warning_ignore("integer_division")
	var x := (view_size_in.x - box_size.x) / 2
	return Rect2i(Vector2i(x, y), Vector2i(box_size.x, h))


func _handle_main(event: InputEvent) -> void:
	var at: Variant = pointer_press(event)
	if at != null:
		for id in row_ids():
			if _is_enabled(id) and row_hit_rect(id).has_point(at):
				_selected = id
				_activate(id)
				return
		return
	if UiInput.is_back(event) or is_start(event):
		close()
	elif UiInput.is_up(event):
		_move(-1)
	elif UiInput.is_down(event):
		_move(1)
	elif UiInput.is_accept(event):
		_activate(_selected)


func _handle_confirm(event: InputEvent) -> void:
	var at: Variant = pointer_press(event)
	if at != null:
		for yes: bool in [false, true]:
			if answer_hit_rect(yes).has_point(at):
				_confirm_yes = yes
				_answer()
		return
	if UiInput.is_back(event) or is_start(event):
		_confirm_yes = false
		_answer()
	elif UiInput.is_left(event) or UiInput.is_right(event) \
			or UiInput.is_up(event) or UiInput.is_down(event):
		_confirm_yes = not _confirm_yes
		_refresh()
	elif UiInput.is_accept(event):
		_answer()


func _checkpoint() -> Checkpoint:
	if not checkpoint_state.is_valid():
		return Checkpoint.HIDDEN
	return int(checkpoint_state.call()) as Checkpoint


func _is_enabled(id: String) -> bool:
	return id != "checkpoint" or _checkpoint() == Checkpoint.READY


func _move(delta: int) -> void:
	var ids := row_ids().filter(_is_enabled)
	_selected = ids[posmod(ids.find(_selected) + delta, ids.size())]
	_refresh()


func _activate(id: String) -> void:
	match id:
		"continue":
			close()
		"options":
			_open_options()
		"restart", "exit":
			_confirm_id = id
			_confirm_yes = false
			_screen = Screen.CONFIRM
			_relayout()
		"checkpoint":
			checkpoint_requested.emit()
			close()


func _answer() -> void:
	if not _confirm_yes:
		_screen = Screen.MAIN
		_selected = _confirm_id
		_relayout()
		return
	_screen = Screen.DONE
	_touch.suppressed = true
	if _confirm_id == "restart":
		restart_requested.emit()
	else:
		exit_requested.emit()


func _open_options() -> void:
	if not options_factory.is_valid():
		return
	_panel = options_factory.call() as Node2D
	if _panel == null:
		return
	_root.add_child(_panel)
	_panel.close_requested.connect(_close_options)
	_panel.layout_changed.connect(_relayout)
	_panel.modal_changed.connect(_on_modal_changed)
	_screen = Screen.OPTIONS
	_panel.open(view_size, _settings, _mobile)
	_relayout()


func _close_options() -> void:
	_drop_panel()
	_screen = Screen.MAIN
	_selected = "options"
	_relayout()


## Se retira ya y se libera después: puede estar emitiendo la señal.
func _drop_panel() -> void:
	if _panel == null:
		return
	_root.remove_child(_panel)
	_panel.queue_free()
	_panel = null


func _on_modal_changed(modal: bool) -> void:
	_canvas.visible = not modal
	_title.visible = not modal
	if modal:
		_cursor.visible = false
		_hints.visible = false
		_touch.suppressed = true
	else:
		_relayout()


func _hints_wanted() -> bool:
	return not _mobile and not TouchAvailability.should_show_controls()


func _relayout() -> void:
	if _screen == Screen.CLOSED or _screen == Screen.DONE:
		return
	var want_touch := TouchAvailability.should_show_controls()
	var touch_rects: Array[Rect2] = []
	if want_touch:
		touch_rects = MenuTouchControls.compute_occupied_rects(view_size, _settings)
	if _screen == Screen.OPTIONS:
		# Con táctil visible no hay fila BACK; sin guía ni táctil sí hace falta.
		_panel.set_back_row(not want_touch and not _hints_wanted())
		_box = place_box_avoiding_touch(_panel.box_size(), view_size, touch_rects, BOX_MIN_Y, BOX_BOTTOM_PAD, 9)
		_panel.set_box(_box)
	else:
		var count := row_ids().size() if _screen == Screen.MAIN else 2
		_box = place_box_avoiding_touch(
			Vector2i(BOX_WIDTH, BOX_PAD_Y * 2 + count * ROW_STEP),
			view_size, touch_rects, BOX_MIN_Y, BOX_BOTTOM_PAD, 9
		)
	_touch.suppressed = not want_touch
	_touch.sync_visibility()
	_hints.visible = _hints_wanted()
	if _hints.visible:
		_hints.layout(view_size)
	_drawn_state = _input_state()
	_refresh()


## Lo que cambia la disposición según la última entrada.
func _input_state() -> Array:
	return [TouchAvailability.should_show_controls(), TouchAvailability.is_available(),
			UiInputHints.current_mode()]


func _refresh() -> void:
	if _screen == Screen.CLOSED or _screen == Screen.DONE:
		return
	@warning_ignore("integer_division")
	var cx := _box.position.x + _box.size.x / 2
	var y := _box.position.y + BOX_PAD_Y + 4
	var ids := row_ids()
	for id: String in LABELS:
		var t: UiText = _rows[id]
		t.visible = _screen == Screen.MAIN and ids.has(id)
		if not t.visible:
			continue
		t.disabled = not _is_enabled(id)
		t.selected = id == _selected
		t.position = Vector2(cx, y + ids.find(id) * ROW_STEP)

	var confirming := _screen == Screen.CONFIRM
	for t: UiText in [_confirm_title, _no, _yes]:
		t.visible = confirming
	if confirming:
		_confirm_title.text = str(CONFIRM_TITLES[_confirm_id])
		_confirm_title.position = Vector2(cx, y)
		_no.position = Vector2(cx - CONFIRM_SPREAD, y + ROW_STEP + 4)
		_yes.position = Vector2(cx + CONFIRM_SPREAD, y + ROW_STEP + 4)
		_no.selected = not _confirm_yes
		_yes.selected = _confirm_yes

	_title.position = Vector2(cx - _title_width() / 2.0, _box.position.y - 8).floor()

	_canvas.view = view_size
	_canvas.box = _box
	_canvas.separator = -1
	_canvas.band = Rect2()
	_cursor.visible = false
	if _screen == Screen.OPTIONS:
		_canvas.separator = _panel.separator_y()
		_canvas.band = _panel.band_rect()
	else:
		var sel: UiText = _rows[_selected] if _screen == Screen.MAIN else (_yes if _confirm_yes else _no)
		var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		if _screen == Screen.MAIN:
			_canvas.band = Rect2(_box.position.x + ROW_HIT_PAD_X, sel.position.y - ROW_HIT_PAD_Y,
					_box.size.x - ROW_HIT_PAD_X * 2, text_h + ROW_HIT_PAD_Y * 2)
		if _cursor.texture != null:
			_cursor.visible = true
			var size := _cursor.texture.get_size()
			_cursor.position = Vector2(sel.position.x + sel.align_offset_x() - size.x - CURSOR_GAP,
					sel.position.y + (text_h - size.y) / 2.0).floor()
	_canvas.queue_redraw()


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


func _build() -> void:
	if _root != null:
		return
	_root = Node2D.new()
	_root.name = "Root"
	add_child(_root)
	_canvas = _BoxCanvas.new()
	_canvas.name = "Box"
	_root.add_child(_canvas)
	_title = _sprite("Title", title_texture_path)
	_cursor = _sprite("Cursor", UiStyle.CURSOR_PATH)
	for id: String in LABELS:
		_rows[id] = _text("Row_%s" % id, str(LABELS[id]))
	_confirm_title = _text("ConfirmTitle", "")
	_no = _text("No", "NO")
	_yes = _text("Yes", "YES")
	_hints = UiInputHints.new()
	_hints.name = "InputHints"
	_root.add_child(_hints)
	_hints.action_event_fallback.connect(handle_input)
	_touch = MenuTouchControls.new()
	_touch.name = "MenuTouch"
	_root.add_child(_touch)
	_touch.setup(view_size, _settings)
	_touch.suppressed = true
	_touch.action_event_fallback.connect(handle_input)


func _sprite(node_name: String, path: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = node_name
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if path != "" and ResourceLoader.exists(path):
		s.texture = load(path) as Texture2D
	_root.add_child(s)
	return s


func _text(node_name: String, value: String) -> UiText:
	var t := UiText.new()
	t.name = node_name
	t.text = value
	t.align = UiText.Align.CENTER
	t.visible = false
	_root.add_child(t)
	return t
