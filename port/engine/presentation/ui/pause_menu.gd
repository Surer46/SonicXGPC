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
## El panel de opciones cambió el tamaño de la vista (SCREEN SIZE).
signal view_changed(view: Vector2i)
## Lo que hizo la persona en la lista o en la confirmación (A213): quien monta
## el menú decide cómo suena. OPTIONS suena por su contenido.
signal cursor_cued
signal accept_cued
signal back_cued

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
## Orden de las placas en la vista táctil (maqueta de A211).
const TOUCH_ORDER: Array[String] = ["continue", "restart", "checkpoint", "options", "exit"]
const CONFIRM_TITLES := {"restart": "RESTART ACT", "exit": "EXIT LEVEL"}
const RESTART_HINT := "START THE ACT AGAIN"

## Imagen del rótulo PAUSED (la entrega quien monta el menú).
var title_texture_path := ""
## Nombre de la zona y del acto, y a dónde lleva EXIT (los entrega quien monta
## el menú; solo los enseña la vista táctil).
var zone_label := ""
var act_label := ""
var exit_hint := "LEAVE THE LEVEL"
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
## Área segura con la que está dispuesto el menú.
var _safe := Rect2i()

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
var _touch_view: PauseTouchView = null
## La vista táctil está haciendo la salida: la partida sigue congelada.
var _closing := false
## true solo mientras se abre: la vista táctil entra animada.
var _opening := false
var _quit_on_go_back := true
var _holds_go_back := false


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


func touch_view() -> PauseTouchView:
	return _touch_view


func is_closing() -> bool:
	return _closing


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
	if _touch_view.is_active():
		return _touch_view.plate_hit_rect(id)
	return _hit_rect(_rows.get(id) as UiText, true)


## Rectángulo tocable de NO o YES en la confirmación.
func answer_hit_rect(yes: bool) -> Rect2:
	if _touch_view.is_active():
		return _touch_view.answer_hit_rect(yes)
	return _hit_rect(_yes if yes else _no, false)


func open() -> bool:
	if _screen != Screen.CLOSED or _root == null:
		return false
	if can_open.is_valid() and not bool(can_open.call()):
		return false
	_screen = Screen.MAIN
	_selected = "continue"
	visible = true
	_hold_go_back()
	opened.emit()
	# La pantalla pudo cambiar desde que se montó el menú.
	var next := ScreenMode.follow_window(get_window() if is_inside_tree() else null, view_size)
	if next != Vector2i.ZERO:
		_set_view(next)
	_opening = true
	_relayout()
	_opening = false
	return true


## Cierra el menú y reanuda. Con la vista táctil, al acabar su animación.
func close() -> void:
	if _screen == Screen.CLOSED or _closing:
		return
	_closing = true
	if not _touch_view.play_close():
		_finish_close()


func _finish_close() -> void:
	if _screen == Screen.CLOSED:
		return
	_drop_panel()
	_screen = Screen.CLOSED
	_closing = false
	visible = false
	_touch.release_all()
	_touch_view.deactivate()
	_touch_view.forget_snapshot()
	_release_go_back()
	resumed.emit()


## Con la pausa abierta, «atrás» de Android no cierra la aplicación.
func _hold_go_back() -> void:
	if not is_inside_tree():
		return
	_quit_on_go_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	_holds_go_back = true


func _release_go_back() -> void:
	if _holds_go_back and is_inside_tree():
		get_tree().quit_on_go_back = _quit_on_go_back
	_holds_go_back = false


func _go_back() -> void:
	if _closing or _touch_view.is_blinking():
		return
	match _screen:
		Screen.MAIN:
			_cancel_pause()
		Screen.CONFIRM:
			_confirm_yes = false
			_answer()
		Screen.OPTIONS:
			if _panel.has_method("go_back"):
				_panel.go_back()
			else:
				var ev := InputEventKey.new()
				ev.physical_keycode = KEY_ESCAPE
				ev.keycode = KEY_ESCAPE
				ev.pressed = true
				_panel.handle_input(ev)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back()
		NOTIFICATION_EXIT_TREE:
			_release_go_back()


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
	var next := ScreenMode.follow_menu(get_window() if is_inside_tree() else null, view_size, _safe)
	if next != Vector2i.ZERO and not _closing and (_panel == null or not _panel.is_modal()):
		_set_view(next)
		_relayout()
	_touch.step()
	if _panel != null:
		_panel.step()
	# Un mando que se conecta o se quita cambia la vista sin ninguna entrada.
	if not _closing and (_panel == null or not _panel.is_modal()) \
			and _input_state() != _drawn_state:
		_relayout()


func handle_input(event: InputEvent) -> bool:
	# Los botones del aparato no se consumen: el volumen sigue funcionando.
	if _root == null or event == null or UiInput.is_system_button(event):
		return false
	if _screen == Screen.CLOSED:
		return _handle_closed(event)
	# Teclas de función (F1 de depuración) siguen su camino.
	if event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		if code >= KEY_F1 and code <= KEY_F12:
			return false
	if _closing:
		TouchAvailability.observe_input(event)
		return true
	if _screen == Screen.DONE or UiInput.is_emulated_mouse(event):
		return true
	if _panel != null and _panel.is_modal():
		_panel.handle_input(event)
		return true
	# En la vista táctil de OPTIONS, el botón que se asigna no cambia a la clásica.
	var real_touch := TouchAvailability.is_real_touch_event(event)
	if _panel != null and _panel.has_method("is_touch_view") and _panel.is_touch_view() \
			and _panel.has_method("is_capturing") and _panel.is_capturing() and not real_touch:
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
	var touch_was_drawn := not _drawn_state.is_empty() and bool(_drawn_state[0])
	# Otro nodo puede haber visto antes la entrada: se compara con lo dibujado.
	if _input_state() != _drawn_state:
		_relayout()
		# El primer toque solo cambia de vista.
		var now_touch: bool = _touch_view.is_active() \
				or (_panel != null and _panel.has_method("is_touch_view") and bool(_panel.call("is_touch_view")))
		if not touch_was_drawn and now_touch and real_touch:
			return true

	if _touch_view.is_active():
		if real_touch:
			_touch_view.handle_input(event)
			return true
		if event is InputEventMouse:
			return true
	# Mientras parpadea no entra nada; pasar a botones ya lo canceló arriba.
	if _touch_view.is_blinking():
		return true
	# Vista táctil con mando (A221): el cursor sigue las placas; atrás, Start y el
	# NO / YES, como en la clásica.
	if _touch_view.is_active() and TouchAvailability.is_touch_forced() \
			and not (UiInput.is_back(event) or is_start(event)) \
			and (_screen == Screen.MAIN or UiInput.is_accept(event)):
		_touch_view.handle_pad(event)
		return true

	match _screen:
		Screen.OPTIONS:
			if _panel.has_method("is_touch_view") and _panel.is_touch_view() and event is InputEventMouse:
				return true
			_panel.handle_input(event)
			if _panel != null and not (_panel.has_method("is_touch_view") and _panel.is_touch_view()):
				_refresh()
		Screen.MAIN:
			_handle_main(event)
		Screen.CONFIRM:
			_handle_confirm(event)
	return true


func _handle_closed(event: InputEvent) -> bool:
	# Antes de abrir: la vista depende de con qué se abre, y el evento que abre
	# se consume aquí.
	TouchAvailability.observe_input(event)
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
		_cancel_pause()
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
		cursor_cued.emit()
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
	# Con botones siempre se ve la vista clásica: se recorre en su orden.
	var ids := row_ids().filter(_is_enabled)
	_selected = ids[posmod(ids.find(_selected) + delta, ids.size())]
	cursor_cued.emit()
	_refresh()


## Salir de la pausa con «atrás» o Start.
func _cancel_pause() -> void:
	back_cued.emit()
	close()


## cue false: el aviso ya salió al tocar.
func _activate(id: String, cue := true) -> void:
	if cue:
		accept_cued.emit()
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
			# La imagen congelada ya no es la partida: se cierra sin animar.
			_finish_close()


func _on_touch_focused(id: String) -> void:
	_selected = id
	cursor_cued.emit()
	_refresh()


func _on_touch_option_tapped(id: String) -> void:
	if _screen == Screen.MAIN and not _closing and _is_enabled(id):
		accept_cued.emit()


func _on_touch_answer_tapped(yes: bool) -> void:
	if _screen != Screen.CONFIRM:
		return
	if yes:
		accept_cued.emit()
	else:
		back_cued.emit()


func _on_touch_option(id: String) -> void:
	if _screen != Screen.MAIN or _closing or not _is_enabled(id):
		return
	_selected = id
	_refresh()
	_activate(id, false)


func _on_touch_answer(yes: bool) -> void:
	if _screen != Screen.CONFIRM:
		return
	_confirm_yes = yes
	_answer(false)


func _answer(cue := true) -> void:
	if not _confirm_yes:
		if cue:
			back_cued.emit()
		_screen = Screen.MAIN
		_selected = _confirm_id
		_relayout()
		return
	if cue:
		accept_cued.emit()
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
	if _panel.has_signal("view_changed"):
		_panel.view_changed.connect(_on_panel_view_changed)
	_screen = Screen.OPTIONS
	_panel.open(view_size, _settings, _mobile)
	_relayout()


func _on_panel_view_changed(view: Vector2i) -> void:
	_set_view(view)
	_relayout()
	view_changed.emit(view)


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
	var panel_touch: bool = _panel != null and _panel.has_method("is_touch_view") and bool(_panel.call("is_touch_view"))
	_canvas.visible = not modal and not panel_touch
	_title.visible = not modal and not panel_touch
	if modal:
		_cursor.visible = false
		_hints.visible = false
		_touch.suppressed = true
	else:
		_relayout()


func _set_view(view: Vector2i) -> void:
	view_size = view
	_touch.view_size = view
	if _touch_view.is_active():
		_touch_view.set_layout(view)
	if _panel != null:
		_panel.set_view(view)


func _hints_wanted() -> bool:
	return not _mobile and not TouchAvailability.use_touch_view()


func _relayout() -> void:
	if _screen == Screen.CLOSED or _screen == Screen.DONE or _closing:
		return
	var options := _screen == Screen.OPTIONS
	var want_touch := TouchAvailability.use_touch_view()
	_safe = ScreenMode.safe_rect(view_size)
	if options and want_touch:
		_touch_view.deactivate()
		_canvas.visible = false
		_title.visible = false
		_cursor.visible = false
		for t: UiText in _rows.values() + [_confirm_title, _no, _yes]:
			t.visible = false
		_touch.suppressed = true
		_touch.sync_visibility()
		_hints.visible = false
		_panel.set_back_row(false)
		_panel.set_view(view_size)
		_drawn_state = _input_state()
		return
	var use_view := want_touch and not options
	_canvas.visible = not use_view
	_title.visible = not use_view
	if use_view:
		_touch.suppressed = true
		_hints.visible = false
		_drawn_state = _input_state()
		_touch_view.set_layout(view_size)
		_refresh()
		_touch_view.activate(_opening)
		return
	_touch_view.deactivate()
	var touch_rects: Array[Rect2] = []
	if _screen == Screen.OPTIONS:
		# Sin guía ni táctil hace falta la fila BACK.
		_panel.set_back_row(not _hints_wanted())
		_box = MenuTouchFit.place_box_avoiding_touch(_panel.box_size(), view_size, touch_rects, BOX_MIN_Y, BOX_BOTTOM_PAD, 9)
		_panel.set_box(_box)
	else:
		var count := row_ids().size() if _screen == Screen.MAIN else 2
		_box = MenuTouchFit.place_box_avoiding_touch(
			Vector2i(BOX_WIDTH, BOX_PAD_Y * 2 + count * ROW_STEP),
			view_size, touch_rects, BOX_MIN_Y, BOX_BOTTOM_PAD, 9
		)
	_touch.suppressed = true
	_touch.sync_visibility()
	_hints.visible = _hints_wanted()
	if _hints.visible:
		_hints.layout(view_size)
	_drawn_state = _input_state()
	_refresh()


## Lo que cambia la disposición según la última entrada.
func _input_state() -> Array:
	return [TouchAvailability.use_touch_view(), TouchAvailability.should_show_controls(),
			TouchAvailability.is_available(), UiInputHints.current_mode(),
			TouchAvailability.view_state()]


func _refresh() -> void:
	if _screen == Screen.CLOSED or _screen == Screen.DONE:
		return
	if _screen == Screen.OPTIONS and _panel != null \
			and _panel.has_method("is_touch_view") and _panel.is_touch_view():
		return
	if TouchAvailability.use_touch_view() and _screen != Screen.OPTIONS:
		_refresh_touch_view()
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


func _touch_rows() -> Array[String]:
	var shown := row_ids()
	return TOUCH_ORDER.filter(func(id: String) -> bool: return shown.has(id))


## La vista táctil dibuja el estado; las filas clásicas quedan ocultas.
func _refresh_touch_view() -> void:
	for t: UiText in _rows.values() + [_confirm_title, _no, _yes]:
		t.visible = false
	_cursor.visible = false
	var enabled := {}
	for id: String in LABELS:
		enabled[id] = _is_enabled(id)
		(_rows[id] as UiText).disabled = not enabled[id]
	var place: Array[String] = []
	for part: String in [zone_label, act_label]:
		if part != "":
			place.append(part)
	_touch_view.show_cursor = TouchAvailability.show_cursor()
	_touch_view.show_state(_touch_rows(), LABELS, enabled, _selected, place)
	if _screen == Screen.CONFIRM:
		_touch_view.show_confirm(str(CONFIRM_TITLES[_confirm_id]),
				RESTART_HINT if _confirm_id == "restart" else exit_hint, _confirm_yes)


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
	_touch_view = PauseTouchView.new()
	_touch_view.title_texture_path = title_texture_path
	_root.add_child(_touch_view)
	_touch_view.option_tapped.connect(_on_touch_option_tapped)
	_touch_view.answer_tapped.connect(_on_touch_answer_tapped)
	_touch_view.option_activated.connect(_on_touch_option)
	_touch_view.answer_activated.connect(_on_touch_answer)
	_touch_view.close_finished.connect(_finish_close)
	_touch_view.option_focused.connect(_on_touch_focused)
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
