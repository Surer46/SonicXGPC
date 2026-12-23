class_name OptionsTouchController
extends RefCounted
## Parte táctil de OptionsScreen: monta OptionsTouchView, le pasa las filas,
## atiende lo que pide el dedo (o el mando sobre esa vista), lleva la subpágina
## TOUCH CONTROLS y resuelve los toques sobre las filas clásicas.
##
## Es una extensión de la pantalla: cambia su estado y usa sus funciones.

var view: OptionsTouchView = null
var in_page := false

var _screen: OptionsScreen = null


func _init(screen: OptionsScreen) -> void:
	_screen = screen


func build_view() -> OptionsTouchView:
	view = OptionsTouchView.new()
	view.name = "TouchView"
	view.visible = false
	view.tab_selected.connect(select_tab)
	view.row_stepped.connect(_on_stepped)
	view.row_toggled.connect(_on_toggled)
	view.bar_committed.connect(_on_bar)
	view.button_tapped.connect(func(_id: String) -> void: MenuAudio.accept())
	view.button_activated.connect(activate_button)
	view.back_tapped.connect(func() -> void: MenuAudio.back())
	view.back_requested.connect(go_back)
	view.capture_dismissed.connect(_on_capture_dismissed)
	view.cursor_moved.connect(func() -> void: MenuAudio.cursor())
	return view


func shown() -> bool:
	return view != null and view.visible


## Pasa a la vista táctil las pestañas y filas de la pestaña abierta.
func push() -> void:
	if not shown():
		return
	view.set_layout(_screen.view_size, _screen.header().bottom_y())
	var labels: Array[String] = []
	for tab in _screen._tabs:
		labels.append(str(tab["label"]))
	view.set_tabs(labels, _screen.selected_tab)
	view.set_rows(_page_id(), _rows())
	var engine := _screen.engine_tab()
	if engine != null:
		var zone := view.panel_rect()
		engine.layout(zone.end.x, zone.position.y, zone.end.y, zone.position.x)


func _page_id() -> String:
	return "touch" if in_page else _screen._current_tab_id()


## Filas de la vista táctil (formato en OptionsTouchView).
func _rows() -> Array[Dictionary]:
	var capturing_slot := ""
	var controls := _screen.controls_tab()
	if _screen.capturing and controls != null:
		var ids := controls.row_ids()
		if _screen.selected_row >= 0 and _screen.selected_row < ids.size():
			capturing_slot = ids[_screen.selected_row]
	return OptionsControlsTab.with_interface_row(OptionRows.build_touch_rows(
		_screen._current_tab_id(), _screen._current_rows, in_page, _screen.settings(), capturing_slot
	), _page_id(), _screen.settings())


## Toque real: a la vista táctil, o cambia a ella desde la clásica.
func handle_real_touch(event: InputEvent, view_was_touch: bool) -> bool:
	if view_was_touch:
		view.handle_input(event)
	elif _screen.capturing and _screen.controls_tab() != null:
		_screen.controls_tab().cancel_capture()
		_screen._sync_from_controls_tab()
		_screen.rebuild_tabs()
	# El toque que cambia de vista no activa nada.
	return shown()


func select_tab(index: int) -> void:
	_screen.focus_in_tabs = false
	if index == _screen.selected_tab and not in_page:
		MenuAudio.cursor()
		return
	in_page = false
	_screen.selected_tab = index
	_screen.selected_row = 0
	_screen.scroll_offset = 0
	_screen.rebuild_tabs()
	MenuAudio.cursor()


func open_page() -> void:
	_show_page(true)


func close_page() -> void:
	_show_page(false)


func _show_page(open: bool) -> void:
	in_page = open
	_screen.focus_in_tabs = false
	_screen.selected_row = 0
	_screen.scroll_offset = 0
	_screen.rebuild_tabs()


func go_back() -> void:
	if in_page:
		close_page()
	else:
		_screen._go_back()


func handle_go_back() -> void:
	if not _screen._setup_done:
		return
	if _screen._layout_editor != null:
		MenuAudio.back()
		_screen._layout_editor.cancel()
		return
	if view != null and view.is_blinking():
		return
	if _screen.capturing and _screen._controls_tab != null:
		_screen._controls_tab.cancel_capture()
		_screen._sync_from_controls_tab()
		MenuAudio.accept()
		_screen._refresh_values_and_selection()
		return
	MenuAudio.back()
	go_back()


func _on_stepped(id: String, delta: int) -> void:
	_screen._cycle_option(id, delta)


func _on_toggled(id: String) -> void:
	_screen._cycle_option(id, 1)


func _on_bar(id: String, value: int) -> void:
	var settings := _screen.settings()
	if not OptionValues.set_number(settings, id, value):
		return
	_screen._save_and_apply()
	_screen._refresh_values_and_selection()
	# Suena después de aplicar: el volumen nuevo ya cuenta.
	MenuAudio.value_changed(str(OptionValues.number(settings, id)))


func activate_button(id: String) -> void:
	match id:
		"touch_controls":
			open_page()
		"move_controls":
			_screen._open_editor(LayoutEditor.Mode.CONTROLS)
		"move_hud":
			_screen._open_editor(LayoutEditor.Mode.HUD)
		"reset":
			if OptionRows.shows_touch_settings(in_page):
				_screen.settings().reset_touch_and_hud()
			else:
				OptionsControlsTab.reset_gamepad(_screen.settings())
			_screen._on_subpage_settings_changed()
		_:
			_start_capture(id)


func _start_capture(id: String) -> void:
	var controls := _screen.controls_tab()
	if controls == null:
		return
	var index := controls.row_ids().find(id)
	if index < 0:
		return
	controls.selected_row = index
	controls.selected_column = OptionsScreen.COL_GAMEPAD
	_screen.selected_column = OptionsScreen.COL_GAMEPAD
	controls.activate_selected()
	_screen._sync_from_controls_tab()
	_screen._refresh_values_and_selection()


func _on_capture_dismissed() -> void:
	if _screen.controls_tab() != null:
		_screen.controls_tab().cancel_capture()
		_screen._sync_from_controls_tab()
		_screen._refresh_values_and_selection()


## Toque (o clic) sobre las pestañas y filas de la vista clásica.
func handle_classic_pointer(pos: Vector2) -> bool:
	var hit_tab := _screen.tab_bar().hit_test(pos)
	if hit_tab >= 0:
		_screen.focus_in_tabs = true
		if hit_tab != _screen.selected_tab:
			_screen.selected_tab = hit_tab
			_screen.selected_row = 0
			_screen.rebuild_tabs()
			MenuAudio.cursor()
		else:
			_screen._refresh_values_and_selection()
		return true

	if _screen.controls_tab() != null:
		return _handle_controls_pointer(pos)

	for i in _screen._option_rows.size():
		var row_node := _screen._option_rows[i]
		if not row_node.visible:
			continue
		if row_node.left_arrow_hit_rect().has_point(pos):
			_tap_arrow(i, -1)
			return true
		if row_node.right_arrow_hit_rect().has_point(pos):
			_tap_arrow(i, 1)
			return true
		if row_node.row_hit_rect().has_point(pos):
			_screen.focus_in_tabs = false
			_screen.selected_row = i
			_screen._refresh_values_and_selection()
			return _screen._activate_selected()
	return false


func _handle_controls_pointer(pos: Vector2) -> bool:
	var res: Dictionary = _screen.controls_tab().handle_pointer(pos)
	if not bool(res["hit"]):
		return false
	_screen.focus_in_tabs = false
	_screen._sync_from_controls_tab()
	_screen._refresh_values_and_selection()
	if bool(res["activated"]):
		return _screen._activate_controls_row()
	# Celda de asignación: empieza la captura.
	MenuAudio.accept()
	return true


## Flecha de una fila tocada: suena el cambio; si el valor no cambia, solo el
## movimiento del cursor.
func _tap_arrow(row: int, delta: int) -> void:
	var moved := _screen.focus_in_tabs or row != _screen.selected_row
	_screen.focus_in_tabs = false
	_screen.selected_row = row
	if not _screen._cycle_option(str(_screen._current_rows[row]["id"]), delta):
		_screen._refresh_values_and_selection()
		if moved:
			MenuAudio.cursor()
