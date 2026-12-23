class_name PauseOptionsPanel
extends Node2D
## OPTIONS dentro del menú de pausa (A117): pestañas GENERAL y TOUCH (lista
## plana con teclado o mando), subpágina CONTROLS y editores MOVE CONTROLS /
## MOVE HUD. Qué controles se enseñan lo decide OptionsControlsTab (A217).
##
## Reutiliza las piezas de la pantalla de opciones; los ajustes se guardan y se
## aplican en vivo. El recuadro lo dibuja PauseMenu (ver su contrato).

signal close_requested
signal layout_changed
signal modal_changed(modal: bool)

enum Page { GENERAL, TOUCH, CONTROLS }

const WIDTH_GENERAL := 216
const WIDTH_WIDE := 264
const SIDE_PAD := 12
const TOP_PAD := 12
const BOTTOM_PAD := 6
const TAB_HEIGHT := 20
const TAB_MARGIN := 30
const ROW_STEP := 15
const BACK_GAP := 4
## Alturas locales de OptionsTouchPage y OptionsControlsTab con sus filas a
## paso completo (sin comprimir).
const TOUCH_BACK_Y_PLAIN := 167
const TOUCH_BACK_Y_WITH_ROW := 186
const CONTROLS_ACTION_Y := 187
const CONTROLS_BACK_Y := 203

var config_path := ""
## () -> LevelHud: HUD del nivel en pausa, para MOVE HUD.
var live_hud: Callable = Callable()

var page: Page = Page.GENERAL
var selected_row := 0
var scroll_offset := 0
var focus_in_tabs := false

var _visible_count := 0
var _list_scroll_active := false

var _view := UiStyle.MENU_VIEW_WIDE
var _settings: UserSettings = null
var _mobile := false
var _back_row := false
## Con la pantalla táctil en uso: hay pestaña TOUCH.
var _touch_tabs := false
var _had_gamepad := false
var _box := Rect2i()
var _rows: Array[Dictionary] = []
var _option_rows: Array[UiOptionRow] = []
var _tab_bar: UiTabBar = null
var _touch_page: OptionsTouchPage = null
var _controls: OptionsControlsTab = null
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
	_rebuild()


## La vista cambió con el panel abierto; el recuadro llega luego por set_box().
func set_view(view: Vector2i) -> void:
	_view = view


func set_back_row(value: bool) -> void:
	# Una captura en curso no se corta porque cambie la vista.
	var capturing := _controls != null and _controls.capturing
	if value == _back_row and (capturing or _touch_tabs == TouchAvailability.use_touch_view()):
		return
	_back_row = value
	_rebuild()


func box_size() -> Vector2i:
	match page:
		Page.TOUCH:
			var back_y := TOUCH_BACK_Y_WITH_ROW if _back_row else TOUCH_BACK_Y_PLAIN
			var end_y := back_y + _text_h() if _back_row else back_y - 4
			return Vector2i(WIDTH_WIDE, _content_top() + end_y - OptionsTouchPage.START_Y + BOTTOM_PAD)
		Page.CONTROLS:
			var last_y := CONTROLS_BACK_Y if _back_row else CONTROLS_ACTION_Y
			return Vector2i(WIDTH_WIDE, TOP_PAD + last_y + _text_h() \
					- OptionsControlsTab.CONTROLS_HEADER_Y + BOTTOM_PAD)
	var h := _content_top() + _rows.size() * ROW_STEP + BOTTOM_PAD
	if _back_row:
		h += BACK_GAP
	return Vector2i(WIDTH_GENERAL, h)


func set_box(box: Rect2i) -> void:
	_box = box
	var left := box.position.x + SIDE_PAD
	var right := box.end.x - SIDE_PAD
	var max_bottom_y := box.end.y - BOTTOM_PAD
	if _tab_bar != null:
		_tab_bar.layout(_view.x, box.position.x + TAB_MARGIN, box.position.y + TOP_PAD)
	if _touch_page != null:
		_list_scroll_active = false
		_touch_page.position = Vector2(0, box.position.y + _content_top() - OptionsTouchPage.START_Y)
		_touch_page.layout(
			left, right, TOUCH_BACK_Y_WITH_ROW if _back_row else TOUCH_BACK_Y_PLAIN,
			[], _view.x, 2, max_bottom_y
		)
	elif _controls != null:
		_list_scroll_active = false
		_controls.position = Vector2(0, box.position.y + TOP_PAD - OptionsControlsTab.CONTROLS_HEADER_Y)
		var gp_x := right - UiText.text_width(OptionsControlsTab.TEXT_PRESS_BUTTON)
		var kb_x := left + UiText.text_width("JUMP 2") + 8
		_controls.layout(left, kb_x, gp_x, CONTROLS_BACK_Y, [], _view.x, 2, max_bottom_y)
	else:
		var top_y := box.position.y + _content_top()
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
					var x := box.position.x + (box.size.x - UiText.text_width("BACK")) / 2
					_option_rows[i].layout(x, right, y + BACK_GAP)
				else:
					_option_rows[i].layout(left, right, y)
	_refresh()


func separator_y() -> int:
	if _tab_bar == null:
		return -1
	return _box.position.y + _content_top() - 4


## Banda de la fila elegida (solo en la lista GENERAL).
func band_rect() -> Rect2:
	if page != Page.GENERAL or focus_in_tabs or selected_row >= _option_rows.size():
		return Rect2()
	if not _option_rows[selected_row].visible:
		return Rect2()
	var row := _option_rows[selected_row].row_hit_rect()
	return Rect2(_box.position.x + 6, row.position.y + UiOptionRow.HIT_PAD_Y - 1,
			_box.size.x - 12, _text_h() + 2)


func is_modal() -> bool:
	return _editor != null


func has_tabs() -> bool:
	return _tab_bar != null


func row_ids() -> Array[String]:
	if _touch_page != null:
		return _touch_page.row_ids()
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


func tab_bar() -> UiTabBar:
	return _tab_bar


func touch_page() -> OptionsTouchPage:
	return _touch_page


func controls_tab() -> OptionsControlsTab:
	return _controls


func layout_editor() -> LayoutEditor:
	return _editor


## Rectángulos de todo lo dibujado, en coordenadas de vista.
func text_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _tab_bar != null:
		out.append_array(_tab_bar.text_rects())
	var sub: Node2D = _touch_page if _touch_page != null else _controls
	if sub != null:
		for r: Rect2 in sub.visible_rects():
			out.append(Rect2(r.position + sub.position, r.size))
	for row in _option_rows:
		if row.visible:
			out.append_array(row.text_rects())
	return out


func step() -> void:
	_flush_retired()
	if _controls != null:
		_controls.step()
	if _editor == null and OptionsControlsTab.has_gamepad() != _had_gamepad:
		_on_gamepad_changed()


func _on_gamepad_changed() -> void:
	_had_gamepad = OptionsControlsTab.has_gamepad()
	if not _had_gamepad and _controls != null and _controls.capturing:
		_controls.cancel_capture()
	_rebuild()
	layout_changed.emit()


func handle_input(event: InputEvent) -> bool:
	_flush_retired()
	if _editor != null:
		return _editor.handle_input(event)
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
	if UiInput.is_back(event) or PauseMenu.is_start(event):
		MenuAudio.back()
		_back()
	elif page != Page.CONTROLS and (UiInput.is_tab_prev(event) or UiInput.is_tab_next(event)):
		_switch_tab()
	elif focus_in_tabs:
		if UiInput.is_left(event) or UiInput.is_right(event):
			_switch_tab()
			focus_in_tabs = true
		elif UiInput.is_down(event) or UiInput.is_accept(event):
			focus_in_tabs = false
			selected_row = 0
			MenuAudio.cursor()
		elif UiInput.is_up(event):
			focus_in_tabs = false
			selected_row = maxi(_row_count() - 1, 0)
			MenuAudio.cursor()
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


func _content_top() -> int:
	return TOP_PAD + (TAB_HEIGHT if _touch_tabs else 0)


func _row_count() -> int:
	if _touch_page != null:
		return _touch_page.row_count()
	if _controls != null:
		return _controls.row_count()
	return _rows.size()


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
	# En la vista táctil sin mando, CONTROLS no tendría nada propio.
	if OptionsControlsTab.show_gamepad_table(_touch_tabs):
		out.append({"id": "controls", "label": "CONTROLS"})
	if _back_row:
		out.append({"id": "back", "label": "BACK"})
	return out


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
	for node: Node in [_tab_bar, _touch_page, _controls]:
		_retire(node)
	for row in _option_rows:
		_retire(row)
	_tab_bar = null
	_touch_page = null
	_controls = null
	_option_rows.clear()
	_touch_tabs = TouchAvailability.use_touch_view()
	_had_gamepad = OptionsControlsTab.has_gamepad()
	if page == Page.TOUCH and not _touch_tabs:
		# La página táctil no existe en la clásica.
		page = Page.CONTROLS
		selected_row = 0
	_rows = _general_rows()

	if page != Page.CONTROLS and _touch_tabs:
		_tab_bar = UiTabBar.new()
		_tab_bar.name = "Tabs"
		add_child(_tab_bar)
		var labels: Array[String] = ["GENERAL", "TOUCH"]
		_tab_bar.set_tabs(labels)

	match page:
		Page.TOUCH:
			_touch_page = OptionsTouchPage.new()
			_touch_page.name = "TouchPage"
			add_child(_touch_page)
			_touch_page.setup(_settings, _back_row)
			_touch_page.move_controls_requested.connect(_open_editor.bind(LayoutEditor.Mode.CONTROLS))
			_touch_page.move_hud_requested.connect(_open_editor.bind(LayoutEditor.Mode.HUD))
			_touch_page.settings_changed.connect(_on_settings_changed)
			_touch_page.back_requested.connect(_back)
		Page.CONTROLS:
			_controls = OptionsControlsTab.new()
			_controls.name = "Controls"
			add_child(_controls)
			var rows := OptionsControlsTab.build_row_definitions(
				_has_touch(), _back_row, OptionsControlsTab.show_gamepad_table(_touch_tabs)
			)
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
	if _tab_bar == null:
		focus_in_tabs = false


func _refresh() -> void:
	if _tab_bar != null:
		_tab_bar.selected_index = 1 if page == Page.TOUCH else 0
	if _touch_page != null:
		_touch_page.selected_row = selected_row
		_touch_page.refresh(focus_in_tabs)
	elif _controls != null:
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
			row.selected = not focus_in_tabs and i == selected_row


func show_page(next: Page, row := 0) -> void:
	page = next
	selected_row = row
	scroll_offset = 0
	focus_in_tabs = false
	_rebuild()
	layout_changed.emit()


func _switch_tab() -> void:
	if _tab_bar != null:
		show_page(Page.GENERAL if page == Page.TOUCH else Page.TOUCH)
		MenuAudio.cursor()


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
	var next := selected_row + delta
	MenuAudio.cursor()
	if _tab_bar != null and (next < 0 or next >= _row_count()):
		focus_in_tabs = true
		return
	selected_row = posmod(next, _row_count())


func _horizontal(delta: int) -> void:
	if _touch_page != null:
		_touch_page.selected_row = selected_row
		_touch_page.horizontal_with_cue(delta)
	elif _controls != null:
		_controls.selected_row = selected_row
		if _controls.handle_horizontal():
			MenuAudio.cursor()
	else:
		_change(str(_rows[selected_row]["id"]), delta, false)


func _accept() -> void:
	if _touch_page != null:
		_touch_page.selected_row = selected_row
		_touch_page.activate_with_cue()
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
	var after := OptionValues.label(_settings, id)
	if after == before:
		return false
	# Suena después de aplicar: el volumen nuevo ya cuenta.
	MenuAudio.value_set(after, confirm)
	return true


func _handle_pointer(pos: Vector2) -> void:
	if _tab_bar != null:
		var tab := _tab_bar.hit_test(pos)
		if tab >= 0:
			if (tab == 1) != (page == Page.TOUCH):
				_switch_tab()
				_refresh()
			return
	var sub: Node2D = _touch_page if _touch_page != null else _controls
	if sub != null:
		var previous := selected_row
		var before: Array = _touch_page.values() if _touch_page != null else []
		var res: Dictionary = sub.handle_pointer(pos - sub.position)
		if bool(res["hit"]):
			focus_in_tabs = false
			selected_row = sub.selected_row
			if bool(res["activated"]):
				_accept()
			elif _controls != null:
				# Celda de asignación: empieza la captura.
				MenuAudio.accept()
			elif selected_row != previous or _touch_page.values() != before:
				MenuAudio.cursor()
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
		var moved := focus_in_tabs or i != selected_row
		focus_in_tabs = false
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
	for node: Node2D in [_tab_bar, _touch_page, _controls]:
		if node != null:
			node.visible = value
	for row in _option_rows:
		row.visible = value
