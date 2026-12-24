class_name OptionsScreen
extends Node2D
## Pantalla de opciones con pestañas, controles reasignables, controles táctiles
## y ajustes guardados (A77 / A78).
##
## Estado y reglas: pestaña, fila y columna elegidas, valores, captura
## (BindingCapture), sonidos, guardado, rutas y qué vista se ve. Dibujan
## OptionsClassicView o, con la pantalla táctil en uso, OptionsTouchView (A217),
## a la que atiende OptionsTouchController, incluida la subpágina TOUCH CONTROLS,
## que solo existe en esa vista y con un mando conectado. El fondo, el
## encabezado, la pestaña ENGINE y el editor MOVE CONTROLS / MOVE HUD
## (LayoutEditor) son comunes.

signal scene_requested(scene_path: String)

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const CAPTURE_TIMEOUT_TICKS := BindingCapture.TIMEOUT_TICKS
const COL_KEYBOARD := BindingCapture.COL_KEYBOARD
const COL_GAMEPAD := BindingCapture.COL_GAMEPAD
const ASPECT_CYCLE := OptionValues.ASPECT_CYCLE

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			_views.resize(value)
			if _touch_controls != null:
				_touch_controls.release_all()
				_touch_controls.view_size = value
			_relayout_for_current_view()

var auto_step: bool = true
var auto_change_scene: bool = true
var config_path: String = ""
var missing_assets: Array[String] = []
## Proveedor opcional de la vista previa quieta de nivel para LayoutEditor.
var preview_provider: Callable = Callable()

var selected_tab: int = 0
var focus_in_tabs: bool = false
var selected_row: int = 0
var scroll_offset: int = 0
var selected_column: int = COL_KEYBOARD
var capturing: bool:
	get:
		return _capture.capturing
var capture_ticks: int:
	get:
		return _capture.ticks

var _setup_done := false
var _is_mobile := false
var _settings: UserSettings = null

var _views := MenuViews.new()
var _content_root: Node2D = null
var _touch_controls: MenuTouchControls = null
var _touch_controls_active := false
var _has_back_row := true

var _tabs: Array[Dictionary] = []
var _current_rows: Array[Dictionary] = []
var _capture := BindingCapture.new()
var _engine_tab: OptionsEngineTab = null
var _layout_editor: LayoutEditor = null
var _touch := OptionsTouchController.new(self)
var _had_gamepad := false
## TouchAvailability.view_state() con el que está montada la pantalla.
var _view_state: Array = []
var _retired_nodes: Array[Node] = []


func _init() -> void:
	_capture.rebound.connect(_on_subpage_settings_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_flush_retired()
	MenuGoBack.handle_notification(self, what, _touch.handle_go_back)


func _flush_retired() -> void:
	if classic_view() != null:
		classic_view().flush_retired()
	if _retired_nodes.is_empty():
		return
	var pending := _retired_nodes.duplicate()
	_retired_nodes.clear()
	for node in pending:
		if is_instance_valid(node):
			node.free()


func _ready() -> void:
	if not _setup_done:
		MenuViews.boot(self)


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	p_settings: UserSettings = null,
	p_config_path: String = ""
) -> void:
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	_settings = p_settings if p_settings != null else UserSettings.active()
	config_path = p_config_path
	missing_assets.clear()

	selected_tab = 0
	focus_in_tabs = false
	selected_row = 0
	selected_column = COL_KEYBOARD
	_capture.cancel()
	_touch.in_page = false

	_clear_children()
	_build_base_nodes()
	_setup_done = true
	rebuild_tabs()
	MenuAudio.enter()


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	if handle_input(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func step() -> void:
	_flush_retired()
	if not _setup_done:
		return
	if _layout_editor != null:
		return
	_views.step(self)
	if _touch_controls != null:
		_touch_controls.step()
	if _capture.capturing:
		_capture.step()
		if not _capture.capturing:
			_refresh_values_and_selection()
	if TouchAvailability.has_gamepad() != _had_gamepad \
			or TouchAvailability.view_state() != _view_state:
		_on_gamepad_changed()


## Conectar o quitar un mando cambia la vista, la tabla y la fila INTERFACE al
## momento.
func _on_gamepad_changed() -> void:
	_had_gamepad = TouchAvailability.has_gamepad()
	if not _had_gamepad and capturing and selected_column == COL_GAMEPAD:
		_capture.cancel()
	if not _had_gamepad and _touch.in_page:
		# Sin mando no hay subpágina: sus filas salen en CONTROLS.
		_touch.in_page = false
		selected_row = 0
	if capturing:
		_sync_controls_and_hints()
		_refresh_values_and_selection()
	else:
		rebuild_tabs()


func rebuild_tabs() -> void:
	if _touch.in_page and not TouchAvailability.use_touch_view():
		# La subpágina táctil no existe en la clásica: queda en CONTROLS.
		_touch.in_page = false
		selected_row = 0
		focus_in_tabs = false
	var want_touch := _want_touch_controls()
	_touch_controls_active = want_touch
	_build_tabs_and_content(_should_include_back_row(want_touch))
	_arrange(want_touch)
	_refresh_values_and_selection()
	_sync_controls_and_hints()


func settings() -> UserSettings:
	return _settings


func classic_view() -> OptionsClassicView:
	return _views.classic as OptionsClassicView


func tab_bar() -> UiTabBar:
	return classic_view().tab_bar() if classic_view() != null else null


func background() -> MenuBackground:
	return _views.background


func header() -> MenuHeader:
	return _views.header


func header_sprite() -> Sprite2D:
	return _views.header


func input_hints() -> UiInputHints:
	return classic_view().input_hints() if classic_view() != null else null


func touch_controls() -> MenuTouchControls:
	return _touch_controls


func are_touch_controls_visible() -> bool:
	return _touch_controls != null and _touch_controls.visible


func controls_tab() -> OptionsControlsTab:
	return classic_view().controls_tab() if classic_view() != null else null


func touch_view() -> OptionsTouchView:
	return _touch.view


func engine_tab() -> OptionsEngineTab:
	return _engine_tab


func layout_editor() -> LayoutEditor:
	return _layout_editor


func in_touch_page() -> bool:
	return _touch.in_page


func in_layout_editor() -> bool:
	return _layout_editor != null


func visible_tab_ids() -> Array[String]:
	var ids: Array[String] = []
	for tab in _tabs:
		ids.append(str(tab["id"]))
	return ids


func visible_row_ids() -> Array[String]:
	if _touch.shown():
		return _touch.view.row_ids()
	if controls_tab() != null:
		return controls_tab().row_ids()
	var ids: Array[String] = []
	for row in _current_rows:
		ids.append(str(row["id"]))
	return ids


func option_row(row_id: String) -> UiOptionRow:
	return classic_view().option_row(row_id) if classic_view() != null else null


func control_cell_hit_rect(slot_id: String, column: int) -> Rect2:
	if controls_tab() != null:
		return controls_tab().cell_hit_rect(slot_id, column)
	return Rect2()


func control_action_hit_rect(row_id: String) -> Rect2:
	if controls_tab() != null:
		return controls_tab().action_hit_rect(row_id)
	return Rect2()


func all_visible_text_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var header_rect := header().rect() if header() != null else Rect2()
	if _touch.shown():
		out.append_array(_touch.view.occupied_rects())
		if _engine_tab != null:
			out.append_array(_engine_tab.visible_rects())
		if header_rect.size != Vector2.ZERO:
			out.append(header_rect)
		return out
	if classic_view() != null:
		out.append_array(classic_view().text_rects())
	if _engine_tab != null:
		out.append_array(_engine_tab.visible_rects())
	if header_rect.size != Vector2.ZERO:
		out.append(header_rect)
	if input_hints() != null and input_hints().visible:
		for r in input_hints().visible_rects():
			out.append(r)
	if _touch_controls != null and _touch_controls.visible:
		for r in _touch_controls.occupied_rects():
			out.append(r)
	return out


func handle_input(event: InputEvent) -> bool:
	_flush_retired()
	if not _setup_done or event == null:
		return false

	if _layout_editor != null:
		return _layout_editor.handle_input(event)

	if UiInput.is_emulated_mouse(event):
		return false

	var view_was_touch := _touch.shown()
	var real_touch := TouchAvailability.is_real_touch_event(event)
	# En la vista táctil, el botón que se asigna no cambia a la clásica.
	if capturing and view_was_touch and not real_touch:
		return _handle_capture(event)

	var was_in_touch_page := _touch.in_page
	var controls_was_visible := _touch_controls != null and _touch_controls.visible
	var hints := input_hints()
	var hints_was_visible := hints.visible
	var touch_changed := TouchAvailability.observe_input(event)
	var hints_changed := UiInputHints.observe_input(event)
	if touch_changed:
		if capturing:
			_sync_controls_and_hints()
		else:
			rebuild_tabs()

	event = TouchAvailability.as_pointer(event)
	if TouchAvailability.is_real_touch_event(event):
		return _touch.handle_real_touch(event, view_was_touch)

	if capturing and controls_tab() != null:
		if hints_changed:
			_sync_controls_and_hints()
		return _handle_capture(event)

	if controls_was_visible and _touch_controls != null and _touch_controls.handle_input(event):
		return true

	if hints_was_visible and hints.handle_input(event):
		return true

	if not touch_changed and hints_changed:
		if _has_back_row != _should_include_back_row(_touch_controls_active):
			rebuild_tabs()
		else:
			_sync_controls_and_hints()

	return _handle_command(event, was_in_touch_page)


## Clic, teclas y mando, ya descartado lo que consumen captura y widgets.
func _handle_command(event: InputEvent, was_in_touch_page: bool) -> bool:
	if event is InputEventMouseButton:
		return not _touch.shown() and _views.classic_input(event)

	if TouchAvailability.is_touch_forced():
		return _touch.view.handle_pad(event)

	# Si el cambio de vista ya cerró la subpágina táctil, «atrás» queda en CONTROLS.
	if was_in_touch_page and not _touch.in_page and UiInput.is_back(event) \
			and not UiInput.is_tab_prev(event) and not UiInput.is_tab_next(event):
		MenuAudio.back()
		return true

	return _views.classic_input(event)


func _on_classic_back() -> void:
	MenuAudio.back()
	if _touch.in_page:
		_touch.close_page()
	else:
		_go_back()


## Cursor clásico: en las pestañas o en las filas.
func _on_classic_cursor(dx: int, dy: int) -> void:
	var count := _active_row_count()
	if focus_in_tabs:
		if dx != 0:
			_switch_tab(dx)
		# Sin filas (ENGINE) el cursor no sale de las pestañas.
		elif count == 0:
			_views.refuse()
		else:
			_enter_rows(maxi(count - 1, 0) if dy < 0 else 0)
		return
	if dx != 0:
		if not _handle_horizontal(dx):
			_views.refuse()
		return
	if (dy < 0 and selected_row <= 0) or (dy > 0 and selected_row >= count - 1):
		focus_in_tabs = true
	else:
		_set_active_row(selected_row + dy)
	_refresh_values_and_selection()
	MenuAudio.cursor()


func _on_classic_accept() -> void:
	if focus_in_tabs:
		var count := _active_row_count()
		if count == 0:
			_views.refuse()
		else:
			_enter_rows(0)
	elif not _activate_selected():
		_views.refuse()


## Del foco en las pestañas a una fila.
func _enter_rows(row: int) -> void:
	focus_in_tabs = false
	_set_active_row(row)
	_refresh_values_and_selection()
	MenuAudio.cursor()


func _on_classic_tab_clicked(index: int) -> void:
	focus_in_tabs = true
	if index != selected_tab:
		selected_tab = index
		selected_row = 0
		rebuild_tabs()
		MenuAudio.cursor()
	else:
		_refresh_values_and_selection()


func _on_classic_row_clicked(row: int) -> void:
	focus_in_tabs = false
	selected_row = row
	_refresh_values_and_selection()
	if not _activate_selected():
		_views.refuse()


## Flecha de una fila tocada: suena el cambio; si el valor no cambia, solo el
## movimiento del cursor.
func _on_classic_arrow(row: int, delta: int) -> void:
	var moved := focus_in_tabs or row != selected_row
	focus_in_tabs = false
	selected_row = row
	if not _cycle_option(str(_current_rows[row]["id"]), delta):
		_refresh_values_and_selection()
		if moved:
			MenuAudio.cursor()


func _on_classic_controls_clicked(activated: bool) -> void:
	focus_in_tabs = false
	_sync_from_controls_tab()
	_refresh_values_and_selection()
	if not activated:
		# Celda de asignación: empieza la captura.
		MenuAudio.accept()
	elif not _activate_controls_row():
		_views.refuse()


## Asignado o cancelado con un botón o una tecla: suena «aceptar».
func _handle_capture(event: InputEvent) -> bool:
	var handled := _capture.handle_input(event, _settings, controls_tab().capturing_cell_rect())
	_sync_from_controls_tab()
	_refresh_values_and_selection()
	if not capturing:
		MenuAudio.accept()
	return handled


func _has_touch() -> bool:
	return _is_mobile or TouchAvailability.is_available()


func _build_tab_definitions(include_back: bool = true) -> Array[Dictionary]:
	return OptionRows.build_tabs(_is_mobile, _has_touch(), include_back)


func _current_tab_id() -> String:
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return ""
	return str(_tabs[selected_tab]["id"])


func _active_row_count() -> int:
	if controls_tab() != null:
		return controls_tab().row_count()
	return _current_rows.size()


func _set_active_row(idx: int) -> void:
	selected_row = idx
	if controls_tab() != null:
		controls_tab().selected_row = idx


func _sync_from_controls_tab() -> void:
	var tab := controls_tab()
	if tab == null:
		return
	selected_row = tab.selected_row
	selected_column = tab.selected_column


func _clear_children() -> void:
	MenuViews.clear(self)
	_views = MenuViews.new(missing_assets)
	_content_root = null
	_touch_controls = null
	_touch_controls_active = false
	_engine_tab = null
	_layout_editor = null
	_touch.view = null


func _build_base_nodes() -> void:
	_views.add_background(self, view_size)

	var classic := OptionsClassicView.new()
	classic.build()
	_views.add_classic(self, classic)
	classic.cursor_requested.connect(_on_classic_cursor)
	classic.accept_requested.connect(_on_classic_accept)
	classic.back_requested.connect(_on_classic_back)
	classic.tab_stepped.connect(_switch_tab)
	classic.tab_clicked.connect(_on_classic_tab_clicked)
	classic.row_clicked.connect(_on_classic_row_clicked)
	classic.arrow_clicked.connect(_on_classic_arrow)
	classic.controls_clicked.connect(_on_classic_controls_clicked)
	classic.controls_settings_changed.connect(_on_subpage_settings_changed)
	classic.move_hud_requested.connect(func() -> void: _open_editor(LayoutEditor.Mode.HUD))
	classic.controls_back_requested.connect(_go_back)
	classic.input_hints().action_event_fallback.connect(_on_touch_fallback_event)

	_views.add_touch(self, _touch.build_view())
	_had_gamepad = TouchAvailability.has_gamepad()

	_content_root = Node2D.new()
	_content_root.name = "Content"
	add_child(_content_root)

	_views.add_header(self, UiStyle.OPTIONS_HEADER_PATH, view_size)

	_touch_controls = MenuTouchControls.new()
	_touch_controls.name = "MenuTouchControls"
	add_child(_touch_controls)
	_touch_controls.setup(view_size, _settings)
	_touch_controls.action_event_fallback.connect(_on_touch_fallback_event)
	_views.collect_missing(_touch_controls.missing_assets)


func _on_touch_fallback_event(ev: InputEventAction) -> void:
	handle_input(ev)


func _clear_content_nodes() -> void:
	_capture.cancel()
	classic_view().clear_rows()
	if _content_root != null:
		for child in _content_root.get_children():
			_content_root.remove_child(child)
			_retired_nodes.append(child)
	_engine_tab = null


func _build_tabs_and_content(include_back: bool) -> void:
	_has_back_row = include_back
	_tabs = _build_tab_definitions(include_back)
	var labels: Array[String] = []
	for tab in _tabs:
		labels.append(str(tab["label"]))
	selected_tab = clampi(selected_tab, 0, maxi(_tabs.size() - 1, 0))
	classic_view().set_tabs(labels, selected_tab)
	_rebuild_current_tab_content()


func _rebuild_current_tab_content() -> void:
	_clear_content_nodes()
	_current_rows.clear()
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return
	var rows_raw: Array = _tabs[selected_tab]["rows"]
	for r in rows_raw:
		_current_rows.append(r)

	if _current_tab_id() == "controls":
		classic_view().set_controls(
			_current_rows, _settings, _capture, OptionRows.show_keyboard(_is_mobile),
			selected_row, selected_column
		)
		_sync_from_controls_tab()
		return

	_touch.in_page = false
	if _current_tab_id() == "engine":
		_engine_tab = OptionsEngineTab.new()
		_engine_tab.name = "EngineTab"
		_content_root.add_child(_engine_tab)
		_engine_tab.setup()
		_views.collect_missing(_engine_tab.missing_assets)
		if _current_rows.is_empty():
			focus_in_tabs = true
	classic_view().set_rows(_current_rows)
	selected_row = clampi(selected_row, 0, maxi(_current_rows.size() - 1, 0))


func _on_subpage_settings_changed() -> void:
	_save_and_apply()
	if _want_touch_controls():
		rebuild_tabs()
	else:
		_refresh_values_and_selection()


## Atajos a OptionsTouchController para las pruebas.
func _open_touch_page() -> void:
	_touch.open_page()


func _close_touch_page() -> void:
	_touch.close_page()


func _on_touch_tab(index: int) -> void:
	_touch.select_tab(index)


func _on_touch_button(id: String) -> void:
	_touch.activate_button(id)


func _on_touch_back() -> void:
	_touch.go_back()


func _open_editor(editor_mode: LayoutEditor.Mode) -> void:
	if _layout_editor != null:
		return
	var preview_level := _create_preview_level()
	var hud_layout := HudLayout.choose(
		OS.get_cmdline_user_args(), _is_mobile, TouchAvailability.should_show_controls()
	)
	_layout_editor = LayoutEditor.new()
	_layout_editor.name = "LayoutEditor"
	add_child(_layout_editor)
	_layout_editor.setup(editor_mode, view_size, _settings, hud_layout, preview_level)
	_layout_editor.closed.connect(_on_editor_closed)
	_set_menu_visible(false)


func _on_editor_closed(saved: bool) -> void:
	if _layout_editor != null:
		var ed := _layout_editor
		_layout_editor = null
		remove_child(ed)
		_retired_nodes.append(ed)
	_set_menu_visible(true)
	if saved:
		_save_and_apply()
	rebuild_tabs()


func _set_menu_visible(show_menu: bool) -> void:
	if background() != null:
		background().visible = show_menu
	if _content_root != null:
		_content_root.visible = show_menu
	if header() != null:
		header().visible = show_menu
	if not show_menu:
		_touch.view.set_active(false)
		classic_view().set_active(false)
		if _touch_controls != null:
			_touch_controls.suppressed = true
	else:
		_sync_controls_and_hints()


func _create_preview_level() -> Node2D:
	if preview_provider.is_valid():
		var custom: Variant = preview_provider.call(view_size)
		if custom is Node2D:
			return custom as Node2D
	var first_level := MenuRoutes.first_level_scene()
	if not ResourceLoader.exists(first_level):
		return null
	var packed := load(first_level) as PackedScene
	if packed == null:
		return null
	var sc := packed.instantiate() as Node2D
	if sc != null and sc.has_method("setup"):
		sc.call("setup", view_size, true, ReplayInput.new())
	return sc


func _want_touch_controls() -> bool:
	return TouchAvailability.should_show_controls() and _layout_editor == null \
			and not TouchAvailability.is_classic_forced()


func _hints_will_be_visible() -> bool:
	return (_layout_editor == null) and (not _is_mobile) and (not TouchAvailability.should_show_controls())


func _should_include_back_row(touch_visible: bool) -> bool:
	return (not _hints_will_be_visible()) and (not touch_visible)


func _sync_controls_and_hints() -> void:
	var shown := TouchAvailability.use_touch_view() and _layout_editor == null
	_view_state = TouchAvailability.view_state()
	_touch.view.show_cursor = TouchAvailability.show_cursor()
	if _touch_controls != null:
		_touch_controls.suppressed = shown or (not _touch_controls_active) or _layout_editor != null
		_touch_controls.sync_visibility()
	_touch.view.set_active(shown)
	var classic := classic_view()
	classic.set_layout(view_size)
	classic.show_hints = _hints_will_be_visible()
	classic.header_rect = header().rect() if header() != null else Rect2()
	classic.set_active(not shown and _layout_editor == null)
	_content_root.visible = _layout_editor == null
	_touch.push()


func _relayout_for_current_view() -> void:
	var want_touch := _want_touch_controls()
	if _has_back_row != _should_include_back_row(want_touch):
		rebuild_tabs()
		return
	_touch_controls_active = want_touch
	_arrange(want_touch)
	_refresh_values_and_selection()
	_sync_controls_and_hints()


## Coloca el encabezado, la vista clásica y la pestaña ENGINE.
func _arrange(for_touch: bool) -> void:
	if not _setup_done:
		return
	_views.safe = ScreenMode.safe_rect(view_size)
	var touch_rects: Array[Rect2] = []
	if for_touch:
		touch_rects = MenuTouchControls.compute_occupied_rects(view_size, _settings)
	if header() != null:
		header().layout(view_size)
	classic_view().set_layout(view_size)
	scroll_offset = classic_view().arrange(
		for_touch, touch_rects, selected_row, scroll_offset, _row_values()
	)
	if _engine_tab != null:
		var bottom := _views.safe.end.y
		if for_touch:
			bottom = mini(bottom, MenuTouchFit.touch_safe_top(
				view_size.y, touch_rects, OptionsClassicView.TOUCH_MARGIN_PAD
			))
		_engine_tab.layout(view_size.x, classic_view().tabs_bottom_y(), bottom)


## Texto del valor de cada fila "cycle" de la pestaña abierta.
func _row_values() -> Dictionary:
	var values := {}
	for row_def in _current_rows:
		if str(row_def["type"]) == "cycle":
			values[str(row_def["id"])] = _value_label_for(str(row_def["id"]))
	return values


func _refresh_values_and_selection() -> void:
	var classic := classic_view()
	if controls_tab() == null and classic.needs_scroll_to(selected_row, scroll_offset):
		_arrange(_touch_controls_active)
	classic.show_selection(selected_tab, selected_row, focus_in_tabs, _row_values())
	_sync_from_controls_tab()
	_touch.push()


func _value_label_for(row_id: String) -> String:
	return OptionValues.label(_settings, row_id)


func _switch_tab(delta: int) -> void:
	if _tabs.size() <= 1:
		return
	_touch.in_page = false
	_capture.cancel()
	selected_tab = posmod(selected_tab + delta, _tabs.size())
	selected_row = 0
	scroll_offset = 0
	rebuild_tabs()
	MenuAudio.cursor()


func _handle_horizontal(delta: int) -> bool:
	if _on_interface_row():
		_cycle_option(OptionRows.ROW_INTERFACE, delta)
		return true
	if controls_tab() != null:
		var ok := controls_tab().handle_horizontal()
		_sync_from_controls_tab()
		if ok:
			_refresh_values_and_selection()
			MenuAudio.cursor()
		return ok
	if selected_row < 0 or selected_row >= _current_rows.size():
		return false
	var row_def: Dictionary = _current_rows[selected_row]
	if str(row_def["type"]) == "cycle":
		_cycle_option(str(row_def["id"]), delta)
		return true
	return false


func _on_interface_row() -> bool:
	if controls_tab() == null:
		return false
	var ids := controls_tab().row_ids()
	return selected_row >= 0 and selected_row < ids.size() \
			and ids[selected_row] == OptionRows.ROW_INTERFACE


## La vista acaba de cambiar por INTERFACE: se queda en esa fila.
func _select_interface_row() -> void:
	focus_in_tabs = false
	if controls_tab() != null:
		_set_active_row(maxi(controls_tab().row_ids().find(OptionRows.ROW_INTERFACE), 0))
	_refresh_values_and_selection()
	if _touch.shown():
		_touch.view.set_cursor(OptionRows.ROW_INTERFACE)


func _activate_controls_row() -> bool:
	if _on_interface_row():
		_cycle_option(OptionRows.ROW_INTERFACE, 1, true)
		return true
	var ok := controls_tab().activate_selected()
	if ok:
		MenuAudio.accept()
	return ok


func _activate_selected() -> bool:
	if controls_tab() != null:
		var ok := _activate_controls_row()
		_sync_from_controls_tab()
		_refresh_values_and_selection()
		return ok
	if selected_row < 0 or selected_row >= _current_rows.size():
		return false
	var row_def: Dictionary = _current_rows[selected_row]
	match str(row_def["type"]):
		"cycle":
			_cycle_option(str(row_def["id"]), 1, true)
			return true
		"back":
			MenuAudio.back()
			_go_back()
			return true
	return false


## false si el valor no cambió (tope del volumen): entonces no suena nada.
func _cycle_option(row_id: String, delta: int, confirm := false) -> bool:
	var before := _value_label_for(row_id)
	if not OptionValues.change(_settings, row_id, delta, confirm):
		return false
	_save_and_apply()
	if row_id == "screen_size":
		view_size = ScreenMode.size_of(_settings.aspect)
	if row_id == OptionRows.ROW_INTERFACE:
		rebuild_tabs()
		_select_interface_row()
	else:
		_refresh_values_and_selection()
	var after := _value_label_for(row_id)
	if after == before:
		return false
	# Suena después de aplicar: el volumen nuevo ya cuenta.
	MenuAudio.value_set(after, confirm)
	return true


func _save_and_apply() -> void:
	var path := config_path if config_path != "" else ScreenMode.config_path
	_settings.save_to(path)
	var win := get_window() if is_inside_tree() else null
	_settings.apply_all(win, PackedStringArray(), _is_mobile)


func _go_back() -> void:
	MenuRoutes.request_main_menu_row(MainMenuScreen.ROW_ID_OPTIONS)
	scene_requested.emit(MenuRoutes.MAIN_MENU_SCENE)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(MenuRoutes.MAIN_MENU_SCENE)
