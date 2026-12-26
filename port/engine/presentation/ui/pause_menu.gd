class_name PauseMenu
extends CanvasLayer
## Menú de pausa del gameplay (A117), diseño en docs/eventos/menu-pausa.md.
##
## Solo interfaz: no conoce el nivel, la zona ni los menús. Quien lo monta
## congela la partida al recibir opened, la reanuda con resumed y atiende
## restart_requested, checkpoint_requested y exit_requested.
##
## Estado y reglas: qué filas hay, cuál está elegida o bloqueada y qué se hace.
## Dibujan PauseClassicView o, con la pantalla táctil en uso, PauseTouchView.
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
## Eligió volver a la partida: sustituye a «aceptar» y a «atrás».
signal resume_cued

## Estado de la fila CHECKPOINT.
enum Checkpoint { HIDDEN, LOCKED, READY }
## DONE: ya se pidió salir o reiniciar; no admite más entradas.
enum Screen { CLOSED, MAIN, OPTIONS, CONFIRM, DONE }

## Encima del HUD (10) y de los táctiles del nivel (15).
const PAUSE_LAYER := 25
const ACTION := &"pause"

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
## false: RESTART se ve bloqueado (fases especiales).
var restart_enabled := true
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
var _drawn_state: Array = []
## Área segura con la que está dispuesto el menú.
var _safe := Rect2i()

var _root: Node2D = null
var _classic: PauseClassicView = null
var _touch: MenuTouchControls = null
var _panel: Node2D = null
var _touch_view: PauseTouchView = null
## La vista táctil está haciendo la salida: la partida sigue congelada.
var _closing := false
## true solo mientras se abre: la vista táctil entra animada.
var _opening := false


func _init() -> void:
	name = "PauseMenu"
	layer = PAUSE_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(p_view: Vector2i, p_settings: UserSettings = null, p_mobile := false) -> void:
	view_size = p_view
	_settings = p_settings if p_settings != null else UserSettings.active()
	_mobile = p_mobile
	_build()
	ScreenOccupancy.register(self)
	visible = false
	_screen = Screen.CLOSED


func screen_occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible or _screen == Screen.CLOSED or _screen == Screen.OPTIONS or _screen == Screen.DONE or _closing:
		return out
	if _touch_view != null and _touch_view.is_active():
		return _touch_view.occupied_rects()
	if _classic != null:
		return _classic.occupied_rects()
	return out


func screen() -> Screen:
	return _screen


func is_open() -> bool:
	return _screen != Screen.CLOSED


func selected_id() -> String:
	return _selected


func confirm_is_yes() -> bool:
	return _confirm_yes


func box_rect() -> Rect2i:
	return _classic.box_rect()


func options_panel() -> Node2D:
	return _panel


func touch_controls() -> MenuTouchControls:
	return _touch


func classic_view() -> PauseClassicView:
	return _classic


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


## Zona tocable de una fila en la vista que se ve.
func row_hit_rect(id: String) -> Rect2:
	if _touch_view.is_active():
		return _touch_view.plate_hit_rect(id)
	return _classic.row_hit_rect(id)


## Rectángulo tocable de NO o YES en la confirmación.
func answer_hit_rect(yes: bool) -> Rect2:
	if _touch_view.is_active():
		return _touch_view.answer_hit_rect(yes)
	return _classic.answer_hit_rect(yes)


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
	MenuGoBack.hold(self)


func _release_go_back() -> void:
	MenuGoBack.release(self)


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
	var hints := _classic.input_hints()
	var hints_were_visible := hints.visible
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	if touch_was_visible and _touch.handle_input(event):
		return true
	if hints_were_visible and hints.handle_input(event):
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
			and not (UiInput.is_back(event) or UiInput.is_start(event)) \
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
		Screen.MAIN, Screen.CONFIRM:
			_classic.handle_input(event)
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
	var at: Variant = UiInput.pointer_press(event)
	if at != null and open_button_rect.is_valid():
		var rect: Rect2 = open_button_rect.call()
		if rect.has_point(at):
			return open()
	return false


func _on_classic_row_clicked(id: String) -> void:
	_selected = id
	_activate(id)


func _on_classic_accept() -> void:
	if _screen == Screen.CONFIRM:
		_answer()
	else:
		_activate(_selected)


func _on_classic_back() -> void:
	if _screen == Screen.CONFIRM:
		_confirm_yes = false
		_answer()
	else:
		_cancel_pause()


func _toggle_answer() -> void:
	_confirm_yes = not _confirm_yes
	cursor_cued.emit()
	_refresh()


func _on_classic_answer(yes: bool) -> void:
	_confirm_yes = yes
	_answer()


func _checkpoint() -> Checkpoint:
	if not checkpoint_state.is_valid():
		return Checkpoint.HIDDEN
	return int(checkpoint_state.call()) as Checkpoint


func _is_enabled(id: String) -> bool:
	match id:
		"restart":
			return restart_enabled
		"checkpoint":
			return _checkpoint() == Checkpoint.READY
	return true


func _move(delta: int) -> void:
	# Con botones siempre se ve la vista clásica: se recorre en su orden.
	var ids := row_ids().filter(_is_enabled)
	_selected = ids[posmod(ids.find(_selected) + delta, ids.size())]
	cursor_cued.emit()
	_refresh()


## Salir de la pausa con «atrás» o Start.
func _cancel_pause() -> void:
	resume_cued.emit()
	close()


## Aviso de la fila elegida: siempre uno solo.
func _cue_row(id: String) -> void:
	if id == "continue":
		resume_cued.emit()
	else:
		accept_cued.emit()


## cue false: el aviso ya salió al tocar.
func _activate(id: String, cue := true) -> void:
	if cue:
		_cue_row(id)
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
		_cue_row(id)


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
	_classic.set_frame_visible(not modal and not panel_touch)
	if modal:
		_classic.hide_cursor_and_hints()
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
	_classic.set_layout(view_size)
	_classic.show_hints = _hints_wanted()
	if options and want_touch:
		_touch_view.deactivate()
		_classic.set_active(false)
		_touch.suppressed = true
		_touch.sync_visibility()
		_panel.set_back_row(false)
		_panel.set_view(view_size)
		_drawn_state = _input_state()
		return
	var use_view := want_touch and not options
	if use_view:
		_touch.suppressed = true
		_classic.set_active(false)
		_drawn_state = _input_state()
		_touch_view.set_layout(view_size)
		_refresh()
		_touch_view.activate(_opening)
		return
	_touch_view.deactivate()
	if _screen == Screen.OPTIONS:
		# Sin guía ni táctil hace falta la fila BACK.
		_panel.set_back_row(not _hints_wanted())
		_panel.set_box(_classic.place_box(_panel.box_size()))
	else:
		_classic.place_list_box(row_ids().size() if _screen == Screen.MAIN else 2)
	_touch.suppressed = true
	_touch.sync_visibility()
	_classic.set_active(true)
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
	var options := _screen == Screen.OPTIONS
	_classic.show_state({
		"rows": row_ids(),
		"enabled": _enabled_rows(),
		"selected": _selected,
		"main": _screen == Screen.MAIN,
		"confirm": _screen == Screen.CONFIRM,
		"confirm_title": str(CONFIRM_TITLES.get(_confirm_id, "")),
		"confirm_yes": _confirm_yes,
		"options": options,
		"separator": _panel.separator_y() if options else -1,
		"band": _panel.band_rect() if options else Rect2(),
	})


func _enabled_rows() -> Dictionary:
	var enabled := {}
	for id: String in LABELS:
		enabled[id] = _is_enabled(id)
	return enabled


func _touch_rows() -> Array[String]:
	var shown := row_ids()
	return TOUCH_ORDER.filter(func(id: String) -> bool: return shown.has(id))


## La vista táctil dibuja el estado; las filas clásicas quedan ocultas.
func _refresh_touch_view() -> void:
	var enabled := _enabled_rows()
	_classic.hide_rows(enabled)
	var place: Array[String] = []
	for part: String in [zone_label, act_label]:
		if part != "":
			place.append(part)
	_touch_view.show_cursor = TouchAvailability.show_cursor()
	_touch_view.show_state(_touch_rows(), LABELS, enabled, _selected, place)
	if _screen == Screen.CONFIRM:
		_touch_view.show_confirm(str(CONFIRM_TITLES[_confirm_id]),
				RESTART_HINT if _confirm_id == "restart" else exit_hint, _confirm_yes)


func _build() -> void:
	if _root != null:
		return
	_root = Node2D.new()
	_root.name = "Root"
	add_child(_root)
	_classic = PauseClassicView.new()
	_classic.name = "ClassicView"
	_root.add_child(_classic)
	_classic.build(LABELS, title_texture_path)
	_classic.row_clicked.connect(_on_classic_row_clicked)
	_classic.move_requested.connect(_move)
	_classic.accept_requested.connect(_on_classic_accept)
	_classic.back_requested.connect(_on_classic_back)
	_classic.answer_toggled.connect(_toggle_answer)
	_classic.answer_clicked.connect(_on_classic_answer)
	_classic.input_hints().action_event_fallback.connect(handle_input)
	_touch_view = PauseTouchView.new()
	_touch_view.title_texture_path = title_texture_path
	_root.add_child(_touch_view)
	_touch_view.option_tapped.connect(_on_touch_option_tapped)
	_touch_view.answer_tapped.connect(_on_touch_answer_tapped)
	_touch_view.option_activated.connect(_on_touch_option)
	_touch_view.answer_activated.connect(_on_touch_answer)
	_touch_view.close_finished.connect(_finish_close)
	_touch_view.option_focused.connect(_on_touch_focused)
	_touch =MenuTouchControls.new()
	_touch.name = "MenuTouch"
	_root.add_child(_touch)
	_touch.setup(view_size, _settings)
	_touch.suppressed = true
	_touch.action_event_fallback.connect(handle_input)
