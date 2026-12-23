class_name PauseOptionsPanel
extends Node2D
## OPTIONS dentro del menú de pausa (A117 / A218):
## - Vista táctil: OptionsTouchView a pantalla completa sobre MenuBackground con
##   las mismas pestañas y filas de OptionsScreen (OptionRows).
## - Vista clásica (teclado o mando): lista plana en el recuadro de PauseMenu,
##   subpágina CONTROLS (sin ajustes táctiles) y MOVE HUD.
##
## Los ajustes se guardan y aplican en vivo; SCREEN SIZE avisa por view_changed
## para recolocar el nivel, el HUD, los controles y el menú.

signal close_requested
signal layout_changed
signal modal_changed(modal: bool)
signal view_changed(view: Vector2i)

enum Page { GENERAL, CONTROLS }

const WIDTH_GENERAL := 216
const WIDTH_WIDE := 264
const SIDE_PAD := 12
const TOP_PAD := 12
const BOTTOM_PAD := 6
const ROW_STEP := 15
const BACK_GAP := 4
const CONTROLS_ACTION_Y := 187
const CONTROLS_BACK_Y := 203

var config_path := ""
## () -> LevelHud: HUD del nivel en pausa, para MOVE HUD.
var live_hud: Callable = Callable()

var page: Page = Page.GENERAL
var selected_row := 0
var scroll_offset := 0
var focus_in_tabs := false
var selected_tab := 0

var _visible_count := 0
var _list_scroll_active := false

var _view := UiStyle.MENU_VIEW_WIDE
var _settings: UserSettings = null
var _mobile := false
var _back_row := false
var _touch_mode := false
var _in_touch_page := false
var _closed_touch_page_on_switch := false
var _had_gamepad := false
var _box := Rect2i()
var _tabs: Array[Dictionary] = []
var _rows: Array[Dictionary] = []
var _option_rows: Array[UiOptionRow] = []
var _controls: OptionsControlsTab = null
var _engine_tab: OptionsEngineTab = null
var _background: MenuBackground = null
var _header: MenuHeader = null
var _touch_view: OptionsTouchView = null
var _editor: LayoutEditor = null
var _retired: Array[Node] = []


func _notification(what: int) -> void:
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
	_in_touch_page = false
	_touch_mode = TouchAvailability.use_touch_view()
	_ensure_touch_nodes()
	_rebuild()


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
	return _controls != null and _controls.capturing


func in_touch_page() -> bool:
	return _in_touch_page


func box_size() -> Vector2i:
	if page == Page.CONTROLS:
		var last_y := CONTROLS_BACK_Y if _back_row else CONTROLS_ACTION_Y
		return Vector2i(WIDTH_WIDE, TOP_PAD + last_y + _text_h() \
				- OptionsControlsTab.CONTROLS_HEADER_Y + BOTTOM_PAD)
	var h := TOP_PAD + _rows.size() * ROW_STEP + BOTTOM_PAD
	if _back_row:
		h += BACK_GAP
	return Vector2i(WIDTH_GENERAL, h)


func set_box(box: Rect2i) -> void:
	_box = box
	if _touch_mode:
		_push_touch()
		return
	var left := box.position.x + SIDE_PAD
	var right := box.end.x - SIDE_PAD
	var max_bottom_y := box.end.y - BOTTOM_PAD
	if _controls != null:
		_list_scroll_active = false
		_controls.position = Vector2(0, box.position.y + TOP_PAD - OptionsControlsTab.CONTROLS_HEADER_Y)
		var gp_x := right - UiText.text_width(OptionsControlsTab.TEXT_PRESS_BUTTON)
		var kb_x := left + UiText.text_width("JUMP 2") + 8
		_controls.layout(left, kb_x, gp_x, CONTROLS_BACK_Y, [], _view.x, 2, max_bottom_y)
	else:
		var top_y := box.position.y + TOP_PAD
		var text_h := _text_h()
		var total_h := 0
		if _option_rows.size() > 0:
			total_h = (_option_rows.size() - 1) * ROW_STEP + text_h + (BACK_GAP if _back_row else 0)
		var needs_scroll := _option_rows.size() > 0 and (top_y + total_h > max_bottom_y)
		_list_scroll_active = needs_scroll
		if needs_scroll:
			var avail := max_bottom_y - top_y - text_h
			var max_vis := 1
			if avail >= 0:
				@warning_ignore("integer_division")
				max_vis = 1 + avail / ROW_STEP
			var win := MenuTouchFit.compute_scroll_window(_option_rows.size(), selected_row, scroll_offset, max_vis)
			scroll_offset = win.x
			_visible_count = win.y
			for i in _option_rows.size():
				var vis := i >= win.x and i < win.x + win.y
				_option_rows[i].visible = vis
				if not vis:
					continue
				var y := top_y + (i - win.x) * ROW_STEP
				if str(_rows[i]["id"]) == "back":
					@warning_ignore("integer_division")
					var x := box.position.x + (box.size.x - UiText.text_width("BACK")) / 2
					_option_rows[i].layout(x, right, y)
				else:
					_option_rows[i].layout(left, right, y)
		else:
			scroll_offset = 0
			_visible_count = _option_rows.size()
			for i in _option_rows.size():
				_option_rows[i].visible = true
				var y := top_y + i * ROW_STEP
				if str(_rows[i]["id"]) == "back":
					@warning_ignore("integer_division")
					var x := box.position.x + (box.size.x - UiText.text_width("BACK")) / 2
					_option_rows[i].layout(x, right, y + BACK_GAP)
				else:
					_option_rows[i].layout(left, right, y)
	_refresh()


func separator_y() -> int:
	return -1


## Banda de la fila elegida (solo en la lista GENERAL clásica).
func band_rect() -> Rect2:
	if _touch_mode or page != Page.GENERAL or selected_row >= _option_rows.size():
		return Rect2()
	if not _option_rows[selected_row].visible:
		return Rect2()
	var row := _option_rows[selected_row].row_hit_rect()
	return Rect2(_box.position.x + 6, row.position.y + UiOptionRow.HIT_PAD_Y - 1,
			_box.size.x - 12, _text_h() + 2)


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
	if _controls != null:
		return _controls.row_ids()
	var out: Array[String] = []
	for row in _rows:
		out.append(str(row["id"]))
	return out


func option_row(id: String) -> UiOptionRow:
	for i in _option_rows.size():
		if str(_rows[i]["id"]) == id:
			return _option_rows[i]
	return null


func controls_tab() -> OptionsControlsTab:
	return _controls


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
	var out: Array[Rect2] = []
	if is_touch_view():
		out.append_array(_touch_view.occupied_rects())
		if _engine_tab != null:
			out.append_array(_engine_tab.visible_rects())
		if _header != null and _header.rect().size != Vector2.ZERO:
			out.append(_header.rect())
		return out
	if _controls != null:
		for r: Rect2 in _controls.visible_rects():
			out.append(Rect2(r.position + _controls.position, r.size))
	for row in _option_rows:
		if row.visible:
			out.append_array(row.text_rects())
	return out


func step() -> void:
	_flush_retired()
	if _editor != null:
		return
	if _background != null and _background.visible:
		_background.step()
	if _controls != null:
		var was_capturing := _controls.capturing
		_controls.step()
		if was_capturing and not _controls.capturing:
			_refresh()
	if OptionsControlsTab.has_gamepad() != _had_gamepad:
		_on_gamepad_changed()


func _on_gamepad_changed() -> void:
	_had_gamepad = OptionsControlsTab.has_gamepad()
	if not _had_gamepad and _controls != null and _controls.capturing:
		if _touch_mode or _controls.selected_column == OptionsControlsTab.COL_GAMEPAD:
			_controls.cancel_capture()
	if not _had_gamepad:
		# Sin mando no hay subpágina: sus filas salen en CONTROLS.
		_in_touch_page = false
	if _touch_mode:
		_push_touch()
	else:
		_rebuild()
		layout_changed.emit()


## «Atrás» de Android: no toca TouchAvailability, respeta la vista activa.
func go_back() -> void:
	_flush_retired()
	if _editor != null:
		_editor.cancel()
		return
	if is_capturing():
		_controls.cancel_capture()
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
		var real_touch := TouchAvailability.is_real_touch_event(event)
		if is_capturing() and not real_touch:
			var capture := _controls
			if PauseMenu.is_start(event):
				capture.cancel_capture()
			else:
				capture.handle_capture_input(event)
			if not capture.capturing:
				MenuAudio.accept()
			_refresh()
			return true
		if real_touch:
			return _touch_view.handle_input(event)
		if not TouchAvailability.is_touch_forced():
			return false
		if PauseMenu.is_start(event):
			go_back()
			return true
		return _touch_view.handle_pad(event)
	var at: Variant = PauseMenu.pointer_press(event)
	if _controls != null and _controls.capturing:
		var capture := _controls
		if PauseMenu.is_start(event):
			capture.cancel_capture()
		else:
			capture.handle_capture_input(event)
		# Asignado o cancelado, como en la pantalla de opciones.
		if not capture.capturing:
			MenuAudio.accept()
		_refresh()
		return true
	if at != null:
		_handle_pointer(at)
		return true
	var closed_touch := _closed_touch_page_on_switch
	_closed_touch_page_on_switch = false
	if UiInput.is_back(event) or PauseMenu.is_start(event):
		MenuAudio.back()
		if not closed_touch:
			_back()
	elif UiInput.is_up(event):
		_move(-1)
	elif UiInput.is_down(event):
		_move(1)
	elif UiInput.is_left(event):
		_horizontal(-1)
	elif UiInput.is_right(event):
		_horizontal(1)
	elif UiInput.is_accept(event):
		_accept()
	_refresh()
	return true


func _has_touch() -> bool:
	return _mobile or TouchAvailability.is_available()


func _text_h() -> int:
	return UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD


func _row_count() -> int:
	if _controls != null:
		return _controls.row_count()
	return _rows.size()


func _current_tab_id() -> String:
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return ""
	return str(_tabs[selected_tab]["id"])


func _general_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _mobile:
		out.append({"id": "fullscreen", "label": "FULLSCREEN"})
	out.append({"id": "scaling", "label": "SCALING"})
	out.append({"id": "scanlines", "label": "SCANLINES"})
	out.append({"id": "fps_counter", "label": "FPS COUNTER"})
	if UserSettings.has_multiple_playable_characters():
		out.append({"id": "hud_style", "label": "HUD STYLE"})
	out.append({"id": "animation", "label": "ANIMATION"})
	out.append({"id": "music_volume", "label": "MUSIC"})
	out.append({"id": "sfx_volume", "label": "SFX"})
	out.append({"id": "controls", "label": "CONTROLS"})
	if _back_row:
		out.append({"id": "back", "label": "BACK"})
	return out


func _ensure_touch_nodes() -> void:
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


func _retire(node: Node) -> void:
	if node == null:
		return
	remove_child(node)
	_retired.append(node)


func _flush_retired() -> void:
	for node in _retired:
		if is_instance_valid(node):
			node.free()
	_retired.clear()


func _rebuild() -> void:
	var want_touch := TouchAvailability.use_touch_view()
	if _touch_mode and not want_touch:
		_closed_touch_page_on_switch = _in_touch_page
		if _in_touch_page or _current_tab_id() == "controls":
			page = Page.CONTROLS
		else:
			page = Page.GENERAL
		selected_row = 0
		_in_touch_page = false
	elif not _touch_mode and want_touch:
		_closed_touch_page_on_switch = false
		_in_touch_page = false
		if page == Page.CONTROLS:
			selected_tab = 1
	else:
		_closed_touch_page_on_switch = false

	for node: Node in [_controls, _engine_tab]:
		_retire(node)
	for row in _option_rows:
		_retire(row)
	_controls = null
	_engine_tab = null
	_option_rows.clear()
	_touch_mode = want_touch
	_had_gamepad = OptionsControlsTab.has_gamepad()
	focus_in_tabs = false

	if _touch_mode:
		_build_touch()
		return

	if _touch_view != null:
		_touch_view.set_active(false)
	if _background != null:
		_background.visible = false
	if _header != null:
		_header.visible = false

	_rows = _general_rows()
	match page:
		Page.CONTROLS:
			_controls = OptionsControlsTab.new()
			_controls.name = "Controls"
			add_child(_controls)
			var rows := OptionsControlsTab.build_row_definitions(_has_touch(), _back_row)
			_controls.setup(_settings, rows, OptionsControlsTab.show_keyboard(_mobile))
			_controls.move_hud_requested.connect(_open_editor.bind(LayoutEditor.Mode.HUD))
			_controls.settings_changed.connect(_on_settings_changed)
			_controls.back_requested.connect(_back)
		_:
			for row_def in _rows:
				var row := UiOptionRow.new()
				row.name = "Row_%s" % str(row_def["id"])
				row.label = str(row_def["label"])
				var is_cycle := str(row_def["id"]) != "controls" and str(row_def["id"]) != "back"
				row.has_value = is_cycle
				row.can_cycle = is_cycle
				add_child(row)
				_option_rows.append(row)
	selected_row = clampi(selected_row, 0, maxi(_row_count() - 1, 0))


func _build_touch() -> void:
	_ensure_touch_nodes()
	_tabs = OptionRows.build_tabs(_mobile, _has_touch(), false)
	selected_tab = clampi(selected_tab, 0, maxi(_tabs.size() - 1, 0))
	if _current_tab_id() != "controls":
		_in_touch_page = false
	if _current_tab_id() == "controls":
		_controls = OptionsControlsTab.new()
		_controls.name = "Controls"
		_controls.visible = false
		add_child(_controls)
		var ctrl_rows: Array[Dictionary] = []
		ctrl_rows.assign(_tabs[selected_tab]["rows"])
		_controls.setup(_settings, ctrl_rows, OptionsControlsTab.show_keyboard(_mobile))
		_controls.settings_changed.connect(_on_settings_changed)
	elif _current_tab_id() == "engine":
		_engine_tab = OptionsEngineTab.new()
		_engine_tab.name = "EngineTab"
		add_child(_engine_tab)
		_engine_tab.setup()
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
		var ids := _controls.row_ids()
		if _controls.selected_row >= 0 and _controls.selected_row < ids.size():
			capturing_slot = ids[_controls.selected_row]
	var page_id := "touch" if _in_touch_page else _current_tab_id()
	var rows := OptionsControlsTab.with_interface_row(OptionRows.build_touch_rows(
		_current_tab_id(), tab_rows, _in_touch_page, _settings, capturing_slot
	), page_id, _settings)
	_touch_view.show_cursor = TouchAvailability.show_cursor()
	_touch_view.set_rows(page_id, rows)
	if _engine_tab != null:
		var zone := _touch_view.panel_rect()
		_engine_tab.layout(zone.end.x, zone.position.y, zone.end.y, zone.position.x)


func _refresh() -> void:
	if _touch_mode:
		_push_touch()
		return
	if _controls != null:
		_controls.selected_row = selected_row
		_controls.refresh(false)
	else:
		if _list_scroll_active and _option_rows.size() > 0:
			var sel := clampi(selected_row, 0, _option_rows.size() - 1)
			if sel < scroll_offset or sel >= scroll_offset + _visible_count:
				set_box(_box)
				return
		for i in _option_rows.size():
			var row := _option_rows[i]
			row.value_text = OptionValues.label(_settings, str(_rows[i]["id"]))
			row.selected = i == selected_row


func show_page(next: Page, row := 0) -> void:
	page = next
	selected_row = row
	scroll_offset = 0
	focus_in_tabs = false
	_rebuild()
	layout_changed.emit()


func _on_touch_tab(index: int) -> void:
	if index == selected_tab and not _in_touch_page:
		MenuAudio.cursor()
		return
	_in_touch_page = false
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
		"touch_controls":
			_in_touch_page = true
			_push_touch()
		"move_controls":
			_open_editor(LayoutEditor.Mode.CONTROLS)
		"move_hud":
			_open_editor(LayoutEditor.Mode.HUD)
		"reset":
			if OptionRows.shows_touch_settings(_in_touch_page):
				_settings.reset_touch_and_hud()
			else:
				OptionsControlsTab.reset_gamepad(_settings)
			_on_settings_changed()
		_:
			_start_touch_capture(id)


func _start_touch_capture(id: String) -> void:
	if _controls == null:
		return
	var index := _controls.row_ids().find(id)
	if index < 0:
		return
	_controls.selected_row = index
	_controls.selected_column = OptionsControlsTab.COL_GAMEPAD
	_controls.activate_selected()
	_push_touch()


func _on_capture_dismissed() -> void:
	if _controls != null:
		_controls.cancel_capture()
		_push_touch()


func _on_touch_back() -> void:
	if _in_touch_page:
		_in_touch_page = false
		_push_touch()
	else:
		close_requested.emit()


func _back() -> void:
	if page == Page.CONTROLS:
		show_page(Page.GENERAL, _index_of("controls"))
	else:
		close_requested.emit()


func _index_of(id: String) -> int:
	var rows := _general_rows()
	for i in rows.size():
		if str(rows[i]["id"]) == id:
			return i
	return 0


func _move(delta: int) -> void:
	MenuAudio.cursor()
	selected_row = posmod(selected_row + delta, _row_count())


func _on_interface_row() -> bool:
	if _controls == null:
		return false
	var ids := _controls.row_ids()
	return selected_row < ids.size() and ids[selected_row] == OptionsControlsTab.ROW_INTERFACE


func _horizontal(delta: int) -> void:
	if _on_interface_row():
		_change(OptionsControlsTab.ROW_INTERFACE, delta, false)
	elif _controls != null:
		_controls.selected_row = selected_row
		if _controls.handle_horizontal():
			MenuAudio.cursor()
	else:
		_change(str(_rows[selected_row]["id"]), delta, false)


func _accept() -> void:
	if _on_interface_row():
		_change(OptionsControlsTab.ROW_INTERFACE, 1, true)
	elif _controls != null:
		_controls.selected_row = selected_row
		if _controls.activate_selected():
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
	_on_settings_changed()
	if id == "screen_size":
		var next_view := ScreenMode.size_of(_settings.aspect)
		set_view(next_view)
		view_changed.emit(next_view)
	elif id == OptionsControlsTab.ROW_INTERFACE:
		_follow_interface()
	var after := OptionValues.label(_settings, id)
	if after == before:
		return false
	# Suena después de aplicar: el volumen nuevo ya cuenta.
	MenuAudio.value_set(after, confirm)
	return true


## Cambia de vista al momento, en CONTROLS y con INTERFACE elegida.
func _follow_interface() -> void:
	if _touch_mode != TouchAvailability.use_touch_view():
		_rebuild()
		layout_changed.emit()
	if _touch_mode:
		_touch_view.set_cursor(OptionsControlsTab.ROW_INTERFACE)
		return
	selected_row = 0
	_refresh()


func _handle_pointer(pos: Vector2) -> void:
	if _controls != null:
		var res: Dictionary = _controls.handle_pointer(pos - _controls.position)
		if bool(res["hit"]):
			selected_row = _controls.selected_row
			if bool(res["activated"]):
				_accept()
			else:
				# Celda de asignación: empieza la captura.
				MenuAudio.accept()
			_refresh()
		return
	for i in _option_rows.size():
		var row := _option_rows[i]
		if not row.visible:
			continue
		var left := row.left_arrow_hit_rect().has_point(pos)
		var right := row.right_arrow_hit_rect().has_point(pos)
		if not (left or right or row.row_hit_rect().has_point(pos)):
			continue
		var moved := i != selected_row
		selected_row = i
		if left or right:
			if not _change(str(_rows[i]["id"]), -1 if left else 1, false) and moved:
				MenuAudio.cursor()
		else:
			_accept()
		_refresh()
		return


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
	if _touch_mode:
		if _background != null:
			_background.visible = value
		if _header != null:
			_header.visible = value
		if _touch_view != null:
			_touch_view.set_active(value)
		if _engine_tab != null:
			_engine_tab.visible = value
		return
	if _controls != null:
		_controls.visible = value
	for row in _option_rows:
		row.visible = value
