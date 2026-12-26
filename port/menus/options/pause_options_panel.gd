class_name PauseOptionsPanel
extends Node2D
## OPTIONS dentro del menú de pausa (A117 / A218).
##
## Estado y reglas: página, fila elegida, valores, captura (BindingCapture),
## sonidos, guardado y qué vista se ve. Dibujan:
## - OptionsTouchView a pantalla completa sobre MenuBackground con las mismas
##   pestañas y filas de OptionsScreen (OptionRows), con la pantalla táctil en
##   uso.
## - PauseOptionsClassicView (teclado o mando): lista plana en el recuadro de
##   PauseMenu, subpágina CONTROLS (sin ajustes táctiles) y MOVE HUD.
##
## Los ajustes se guardan y aplican en vivo; SCREEN SIZE avisa por view_changed
## para recolocar el nivel, el HUD, los controles y el menú.

signal close_requested
signal layout_changed
signal modal_changed(modal: bool)
signal view_changed(view: Vector2i)

enum Page { GENERAL, CONTROLS }

var config_path := ""
## () -> LevelHud: HUD del nivel en pausa, para MOVE HUD.
var live_hud: Callable = Callable()

var page: Page = Page.GENERAL
var selected_row := 0
var scroll_offset := 0
var focus_in_tabs := false
var selected_tab := 0

var _view := UiStyle.MENU_VIEW_WIDE
var _settings: UserSettings = null
var _mobile := false
var _back_row := false
var _touch_mode := false
var _had_gamepad := false
var _tabs: Array[Dictionary] = []
var _rows: Array[Dictionary] = []
var _capture := BindingCapture.new()
var _classic: PauseOptionsClassicView = null
var _engine_tab: OptionsEngineTab = null
var _background: MenuBackground = null
var _header: MenuHeader = null
var _touch_view: OptionsTouchView = null
var _editor: LayoutEditor = null
var _covered_hud: LevelHud = null
var _retired: Array[Node] = []


func _init() -> void:
	_capture.rebound.connect(_on_settings_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_PREDELETE:
		_release_covered_hud()
	if what == NOTIFICATION_PREDELETE:
		_flush_retired()


func open(view: Vector2i, settings: UserSettings, mobile: bool) -> void:
	_view = view
	_settings = settings
	_mobile = mobile
	page = Page.GENERAL
	selected_row = 0
	scroll_offset = 0
	focus_in_tabs = false
	selected_tab = 0
	_touch_mode = TouchAvailability.use_touch_view()
	_ensure_nodes()
	ScreenOccupancy.register(self)
	_rebuild()


## La vista táctil llena la pantalla; el recuadro clásico también son textos.
func screen_occupied_rects() -> Array[Rect2]:
	var shown := is_visible_in_tree() if is_inside_tree() else visible
	var none: Array[Rect2] = []
	if not shown or _editor != null:
		return none
	return text_rects()


## La vista cambió con el panel abierto; el recuadro clásico llega por set_box().
func set_view(view: Vector2i) -> void:
	_view = view
	if _background != null:
		_background.view_size = view
	if _header != null:
		_header.layout(view)
	if _touch_mode:
		_push_touch()


func set_back_row(value: bool) -> void:
	# Una captura clásica en curso no se corta por un cambio de guías.
	var capturing := is_capturing()
	if value == _back_row and (capturing or _touch_mode == TouchAvailability.use_touch_view()):
		return
	_back_row = value
	_rebuild()


func is_touch_view() -> bool:
	return _touch_mode and _touch_view != null and _touch_view.visible


func is_capturing() -> bool:
	return _capture.capturing


func box_size() -> Vector2i:
	return _classic.box_size(page == Page.CONTROLS, _back_row)


func set_box(box: Rect2i) -> void:
	_classic.set_box(box, _back_row)
	if _touch_mode:
		_push_touch()
		return
	_classic.set_layout(_view)
	scroll_offset = _classic.arrange(selected_row, scroll_offset)
	_refresh()


func separator_y() -> int:
	return -1


## Banda de la fila elegida (solo en la lista GENERAL clásica).
func band_rect() -> Rect2:
	if _touch_mode or page != Page.GENERAL:
		return Rect2()
	return _classic.band_rect(selected_row)


func is_modal() -> bool:
	return _editor != null


func has_tabs() -> bool:
	return false


func visible_tab_ids() -> Array[String]:
	var ids: Array[String] = []
	for tab in _tabs:
		ids.append(str(tab["id"]))
	return ids


func row_ids() -> Array[String]:
	if is_touch_view():
		return _touch_view.row_ids()
	if controls_tab() != null:
		return controls_tab().row_ids()
	var out: Array[String] = []
	for row in _rows:
		out.append(str(row["id"]))
	return out


func option_row(id: String) -> UiOptionRow:
	return _classic.option_row(id) if _classic != null else null


func classic_view() -> PauseOptionsClassicView:
	return _classic


func controls_tab() -> OptionsControlsTab:
	return _classic.controls_tab() if _classic != null else null


func touch_view() -> OptionsTouchView:
	return _touch_view


func engine_tab() -> OptionsEngineTab:
	return _engine_tab


func background() -> MenuBackground:
	return _background


func header() -> MenuHeader:
	return _header


func layout_editor() -> LayoutEditor:
	return _editor


## Rectángulos de todo lo dibujado, en coordenadas de vista.
func text_rects() -> Array[Rect2]:
	if not is_touch_view():
		var none: Array[Rect2] = []
		return _classic.text_rects() if _classic != null else none
	var out: Array[Rect2] = []
	out.append_array(_touch_view.occupied_rects())
	if _engine_tab != null:
		out.append_array(_engine_tab.visible_rects())
	if _header != null and _header.rect().size != Vector2.ZERO:
		out.append(_header.rect())
	return out


func step() -> void:
	_flush_retired()
	if _editor != null:
		return
	if _background != null and _background.visible:
		_background.step()
	if not _touch_mode:
		_classic.step()
	if _capture.capturing:
		_capture.step()
		if not _capture.capturing:
			_refresh()
	if TouchAvailability.has_gamepad() != _had_gamepad:
		_on_gamepad_changed()


func _on_gamepad_changed() -> void:
	_had_gamepad = TouchAvailability.has_gamepad()
	if not _had_gamepad and _capture.capturing:
		if _touch_mode or controls_tab().selected_column == BindingCapture.COL_GAMEPAD:
			_capture.cancel()
	if _touch_mode:
		_tabs = OptionRows.build_tabs(_mobile, _has_touch(), false, _settings)
		_push_touch()
	else:
		# La fila INTERFACE entra o sale: la elegida sigue siendo la misma.
		var kept := ""
		if page == Page.GENERAL and selected_row < _rows.size():
			kept = str(_rows[selected_row]["id"])
		_rebuild()
		if page == Page.GENERAL:
			selected_row = _index_of(kept)
			_refresh()
		layout_changed.emit()


## «Atrás» de Android: no toca TouchAvailability, respeta la vista activa.
func go_back() -> void:
	_flush_retired()
	if _editor != null:
		_editor.cancel()
		return
	if is_capturing():
		_capture.cancel()
		MenuAudio.accept()
		_refresh()
		return
	MenuAudio.back()
	if _touch_mode:
		_on_touch_back()
	else:
		_back()


func handle_input(event: InputEvent) -> bool:
	_flush_retired()
	if _editor != null:
		return _editor.handle_input(event)
	if is_touch_view():
		return _handle_touch_view_input(event)
	if is_capturing():
		_handle_capture(event)
		return true
	if UiInput.pointer_press(event) != null:
		_classic.handle_input(event)
		return true
	_classic.handle_input(event)
	_refresh()
	return true


func _handle_touch_view_input(event: InputEvent) -> bool:
	var real_touch := TouchAvailability.is_real_touch_event(event)
	if is_capturing() and not real_touch:
		_handle_capture(event)
		return true
	if real_touch:
		return _touch_view.handle_input(event)
	if not TouchAvailability.is_touch_forced():
		return false
	if UiInput.is_start(event):
		go_back()
		return true
	return _touch_view.handle_pad(event)


## Start cancela; asignado o cancelado suena «aceptar», como en la pantalla de
## opciones.
func _handle_capture(event: InputEvent) -> void:
	if UiInput.is_start(event):
		_capture.cancel()
	else:
		_capture.handle_input(event, _settings, controls_tab().capturing_cell_rect())
	if not _capture.capturing:
		MenuAudio.accept()
	_refresh()


func _has_touch() -> bool:
	return _mobile or TouchAvailability.is_available()


func _row_count() -> int:
	return _classic.row_count()


func _current_tab_id() -> String:
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return ""
	return str(_tabs[selected_tab]["id"])


## Fondo, vista táctil, encabezado y vista clásica, una sola vez.
func _ensure_nodes() -> void:
	if _touch_view != null:
		return
	_background = MenuBackground.new()
	_background.name = "Background"
	_background.auto_step = false
	_background.visible = false
	add_child(_background)
	_background.setup(_view)

	_touch_view = OptionsTouchView.new()
	_touch_view.name = "TouchView"
	_touch_view.visible = false
	add_child(_touch_view)
	_touch_view.tab_selected.connect(_on_touch_tab)
	_touch_view.row_stepped.connect(_on_touch_stepped)
	_touch_view.row_toggled.connect(_on_touch_toggled)
	_touch_view.bar_committed.connect(_on_touch_bar)
	_touch_view.button_tapped.connect(func(_id: String) -> void: MenuAudio.accept())
	_touch_view.button_activated.connect(_on_touch_button)
	_touch_view.back_tapped.connect(func() -> void: MenuAudio.back())
	_touch_view.back_requested.connect(_on_touch_back)
	_touch_view.capture_dismissed.connect(_on_capture_dismissed)
	_touch_view.cursor_moved.connect(func() -> void: MenuAudio.cursor())

	_header = MenuHeader.new()
	_header.name = "Header"
	_header.visible = false
	add_child(_header)
	_header.setup(UiStyle.OPTIONS_HEADER_PATH, _view)

	_classic = PauseOptionsClassicView.new()
	_classic.name = "ClassicView"
	add_child(_classic)
	_classic.cursor_requested.connect(_on_classic_cursor)
	_classic.accept_requested.connect(_accept)
	_classic.back_requested.connect(_on_classic_back)
	_classic.row_clicked.connect(_on_classic_row_clicked)
	_classic.arrow_clicked.connect(_on_classic_arrow)
	_classic.controls_clicked.connect(_on_classic_controls_clicked)
	_classic.controls_settings_changed.connect(_on_settings_changed)
	_classic.move_hud_requested.connect(_open_editor.bind(LayoutEditor.Mode.HUD))
	_classic.controls_back_requested.connect(_back)


func _retire(node: Node) -> void:
	if node == null:
		return
	remove_child(node)
	_retired.append(node)


func _flush_retired() -> void:
	if _classic != null:
		_classic.flush_retired()
	for node in _retired:
		if is_instance_valid(node):
			node.free()
	_retired.clear()


func _rebuild() -> void:
	var want_touch := TouchAvailability.use_touch_view()
	if _touch_mode and not want_touch:
		page = Page.CONTROLS if _current_tab_id() == "controls" else Page.GENERAL
		selected_row = 0
	elif not _touch_mode and want_touch and page == Page.CONTROLS:
		selected_tab = 1

	_capture.cancel()
	_classic.clear_rows()
	_retire(_engine_tab)
	_engine_tab = null
	_touch_mode = want_touch
	_had_gamepad = TouchAvailability.has_gamepad()
	focus_in_tabs = false

	if _touch_mode:
		_build_touch()
		_sync_hud_covered()
		return

	_touch_view.set_active(false)
	_background.visible = false
	_header.visible = false

	_rows = OptionRows.build_pause_rows(_mobile, _back_row, _settings)
	if page == Page.CONTROLS:
		var rows := OptionRows.build_row_definitions(_has_touch(), _back_row)
		_classic.set_controls(rows, _settings, _capture, OptionRows.show_keyboard(_mobile))
		_classic.set_active(true)
	else:
		_classic.set_rows(_rows)
		_classic.set_active(true)
	selected_row = clampi(selected_row, 0, maxi(_row_count() - 1, 0))
	_sync_hud_covered()


## En la táctil la vista clásica queda oculta; su tabla de CONTROLS sigue dando
## las filas y la casilla que se asigna.
func _build_touch() -> void:
	_ensure_nodes()
	_tabs = OptionRows.build_tabs(_mobile, _has_touch(), false, _settings)
	selected_tab = clampi(selected_tab, 0, maxi(_tabs.size() - 1, 0))
	if _current_tab_id() == "controls":
		var ctrl_rows: Array[Dictionary] = []
		ctrl_rows.assign(_tabs[selected_tab]["rows"])
		_classic.set_controls(ctrl_rows, _settings, _capture, OptionRows.show_keyboard(_mobile))
	elif _current_tab_id() == "engine":
		_engine_tab = OptionsEngineTab.new()
		_engine_tab.name = "EngineTab"
		add_child(_engine_tab)
		_engine_tab.setup()
	_classic.set_active(false)
	var show_touch := _editor == null
	_background.visible = show_touch
	_header.visible = show_touch
	_touch_view.set_active(show_touch)
	if _engine_tab != null:
		_engine_tab.visible = show_touch
	_push_touch()


func _push_touch() -> void:
	if not is_touch_view():
		return
	_background.view_size = _view
	_header.layout(_view)
	_touch_view.set_layout(_view, _header.bottom_y())
	var labels: Array[String] = []
	for tab in _tabs:
		labels.append(str(tab["label"]))
	_touch_view.set_tabs(labels, selected_tab)
	var tab_rows: Array[Dictionary] = []
	if selected_tab >= 0 and selected_tab < _tabs.size():
		tab_rows.assign(_tabs[selected_tab]["rows"])
	var capturing_slot := ""
	if is_capturing():
		var ids := controls_tab().row_ids()
		var row := controls_tab().selected_row
		if row >= 0 and row < ids.size():
			capturing_slot = ids[row]
	var rows := OptionRows.build_touch_rows(
		_current_tab_id(), tab_rows, _settings, capturing_slot
	)
	_touch_view.show_cursor = TouchAvailability.show_cursor()
	_touch_view.set_rows(_current_tab_id(), rows)
	if _engine_tab != null:
		var zone := _touch_view.panel_rect()
		_engine_tab.layout(zone.end.x, zone.position.y, zone.end.y, zone.position.x)


func _refresh() -> void:
	if _touch_mode:
		_push_touch()
		return
	if controls_tab() == null and _classic.needs_scroll_to(selected_row, scroll_offset):
		scroll_offset = _classic.arrange(selected_row, scroll_offset)
	var values := {}
	if controls_tab() == null:
		for row_def in _rows:
			var id := str(row_def["id"])
			values[id] = OptionValues.label(_settings, id)
	_classic.show_selection(selected_row, values)


func show_page(next: Page, row := 0) -> void:
	page = next
	selected_row = row
	scroll_offset = 0
	focus_in_tabs = false
	_rebuild()
	layout_changed.emit()


func _on_touch_tab(index: int) -> void:
	if index == selected_tab:
		MenuAudio.cursor()
		return
	selected_tab = index
	_rebuild()
	MenuAudio.cursor()


func _on_touch_stepped(id: String, delta: int) -> void:
	_change(id, delta, false)


func _on_touch_toggled(id: String) -> void:
	_change(id, 1, false)


func _on_touch_bar(id: String, value: int) -> void:
	if not OptionValues.set_number(_settings, id, value):
		return
	_on_settings_changed()
	# Suena después de aplicar: el volumen nuevo ya cuenta.
	MenuAudio.value_changed(str(OptionValues.number(_settings, id)))


func _on_touch_button(id: String) -> void:
	match id:
		"move_controls":
			_open_editor(LayoutEditor.Mode.CONTROLS)
		"move_hud":
			_open_editor(LayoutEditor.Mode.HUD)
		"reset":
			_settings.reset_touch_and_hud()
			_on_settings_changed()
		"reset_pad":
			BindingCapture.reset_gamepad(_settings)
			_on_settings_changed()
		_:
			_start_touch_capture(id)


func _start_touch_capture(id: String) -> void:
	var controls := controls_tab()
	if controls == null:
		return
	var index := controls.row_ids().find(id)
	if index < 0:
		return
	controls.selected_row = index
	controls.selected_column = BindingCapture.COL_GAMEPAD
	controls.activate_selected()
	_push_touch()


func _on_capture_dismissed() -> void:
	if controls_tab() != null:
		_capture.cancel()
		_push_touch()


func _on_touch_back() -> void:
	close_requested.emit()


func _on_classic_back() -> void:
	MenuAudio.back()
	_back()


func _on_classic_cursor(dx: int, dy: int) -> void:
	if dy != 0:
		_move(dy)
	else:
		_horizontal(dx)


func _on_classic_row_clicked(row: int) -> void:
	selected_row = row
	_accept()
	_refresh()


func _on_classic_arrow(row: int, delta: int) -> void:
	var moved := row != selected_row
	selected_row = row
	if not _change(str(_rows[row]["id"]), delta, false) and moved:
		MenuAudio.cursor()
	_refresh()


func _on_classic_controls_clicked(activated: bool) -> void:
	selected_row = controls_tab().selected_row
	if activated:
		_accept()
	else:
		# Celda de asignación: empieza la captura.
		MenuAudio.accept()
	_refresh()


func _back() -> void:
	if page == Page.CONTROLS:
		show_page(Page.GENERAL, _index_of("controls"))
	else:
		close_requested.emit()


func _index_of(id: String) -> int:
	var rows := OptionRows.build_pause_rows(_mobile, _back_row, _settings)
	for i in rows.size():
		if str(rows[i]["id"]) == id:
			return i
	return 0


func _move(delta: int) -> void:
	MenuAudio.cursor()
	selected_row = posmod(selected_row + delta, _row_count())


func _horizontal(delta: int) -> void:
	if controls_tab() != null:
		controls_tab().selected_row = selected_row
		if controls_tab().handle_horizontal():
			MenuAudio.cursor()
	else:
		_change(str(_rows[selected_row]["id"]), delta, false)


func _accept() -> void:
	if controls_tab() != null:
		controls_tab().selected_row = selected_row
		if controls_tab().activate_selected():
			MenuAudio.accept()
	else:
		match str(_rows[selected_row]["id"]):
			"controls":
				MenuAudio.accept()
				show_page(Page.CONTROLS)
			"back":
				MenuAudio.back()
				_back()
			var id:
				_change(id, 1, true)


## false si el valor no cambió (tope del volumen): entonces no suena nada.
func _change(id: String, delta: int, confirm: bool) -> bool:
	var before := OptionValues.label(_settings, id)
	if not OptionValues.change(_settings, id, delta, confirm):
		return false
	if id == OptionRows.ROW_INTERFACE:
		# La fila está en VIDEO: ahí se queda la vista táctil.
		selected_tab = 0
	elif id == OptionRows.ROW_FPS_COUNTER:
		_rebuild_rows()
	_on_settings_changed()
	if id == "screen_size":
		var next_view := ScreenMode.size_of(_settings.aspect)
		set_view(next_view)
		view_changed.emit(next_view)
	elif id == OptionRows.ROW_INTERFACE:
		_follow_interface()
	var after := OptionValues.label(_settings, id)
	if after == before:
		return false
	# Suena después de aplicar: el volumen nuevo ya cuenta.
	MenuAudio.value_set(after, confirm)
	return true


## POSITION entra o sale: la fila elegida, encima de ella, y el desplazamiento
## no cambian.
func _rebuild_rows() -> void:
	if _touch_mode:
		_tabs = OptionRows.build_tabs(_mobile, _has_touch(), false, _settings)
		return
	_rows = OptionRows.build_pause_rows(_mobile, _back_row, _settings)
	_classic.set_rows(_rows)


## Cambia de vista al momento, en vídeo y con INTERFACE elegida.
func _follow_interface() -> void:
	if _touch_mode != TouchAvailability.use_touch_view():
		_rebuild()
		layout_changed.emit()
	if _touch_mode:
		_touch_view.set_cursor(OptionRows.ROW_INTERFACE)
		return
	selected_row = _index_of(OptionRows.ROW_INTERFACE)
	_refresh()


func _on_settings_changed() -> void:
	_settings.save_to(config_path if config_path != "" else ScreenMode.config_path)
	var win := get_window() if is_inside_tree() else null
	_settings.apply_all(win, OS.get_cmdline_user_args(), _mobile)
	_refresh()
	if not _touch_mode:
		layout_changed.emit()


func _open_editor(mode: LayoutEditor.Mode) -> void:
	if _editor != null:
		return
	var hud_layout := HudLayout.choose(
			OS.get_cmdline_user_args(), _mobile, TouchAvailability.should_show_controls())
	var hud: LevelHud = null
	if mode == LayoutEditor.Mode.HUD and live_hud.is_valid():
		hud = live_hud.call() as LevelHud
	_editor = LayoutEditor.new()
	_editor.name = "LayoutEditor"
	add_child(_editor)
	_editor.setup(mode, _view, _settings, hud_layout, null, hud)
	_editor.closed.connect(_on_editor_closed)
	_set_content_visible(false)
	modal_changed.emit(true)


func _on_editor_closed(saved: bool) -> void:
	_retire(_editor)
	_editor = null
	_set_content_visible(true)
	if saved:
		_on_settings_changed()
	modal_changed.emit(false)


func _set_content_visible(value: bool) -> void:
	if not _touch_mode:
		_classic.set_active(value)
		_sync_hud_covered()
		return
	if _background != null:
		_background.visible = value
	if _header != null:
		_header.visible = value
	if _touch_view != null:
		_touch_view.set_active(value)
	if _engine_tab != null:
		_engine_tab.visible = value
	_sync_hud_covered()


## Mientras la vista táctil tapa el nivel, el contador de FPS no esquiva el HUD.
func _sync_hud_covered() -> void:
	var shown := is_visible_in_tree() if is_inside_tree() else visible
	var cover := shown and is_touch_view() and _editor == null
	if cover and live_hud.is_valid():
		var hud := live_hud.call() as LevelHud
		if is_instance_valid(hud):
			if _covered_hud != hud:
				_release_covered_hud()
			_covered_hud = hud
			_covered_hud.covered_by_menu = true
			return
	_release_covered_hud()


func _release_covered_hud() -> void:
	if is_instance_valid(_covered_hud):
		_covered_hud.covered_by_menu = false
	_covered_hud = null
