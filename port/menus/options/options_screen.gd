class_name OptionsScreen
extends Node2D
## Pantalla de opciones con pestañas, controles reasignables, controles táctiles
## y ajustes guardados (A77 / A78).
##
## Usa únicamente los componentes comunes de port/engine/presentation/ui
## (MenuBackground, UiTabBar, UiOptionRow, UiText, UiBar, UiStyle, UiInput),
## ScreenMode, UserSettings, TouchAvailability y MenuRoutes. Delega la pestaña
## CONTROLS a OptionsControlsTab y el editor MOVE CONTROLS / MOVE HUD a
## LayoutEditor. Con la pantalla táctil en uso se ve OptionsTouchView (A217) en
## lugar de las filas; la subpágina TOUCH CONTROLS solo existe en esa vista.

signal scene_requested(scene_path: String)

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const MARGIN_WIDE := 56
const MARGIN_CLASSIC := 20
const TAB_Y := 32
const LIST_START_Y := 66
const LIST_STEP_Y := 20
const KEYBOARD_X_WIDE := 188
const KEYBOARD_X_CLASSIC := 104
const GAMEPAD_INSET_WIDE := 66
const GAMEPAD_INSET_CLASSIC := 98
const BACK_Y := 206
const BACK_BOTTOM_PAD := 10
const LIST_BACK_GAP := 8
const TOUCH_MARGIN_PAD := 2

const CAPTURE_TIMEOUT_TICKS := OptionsControlsTab.CAPTURE_TIMEOUT_TICKS
const COL_KEYBOARD := OptionsControlsTab.COL_KEYBOARD
const COL_GAMEPAD := OptionsControlsTab.COL_GAMEPAD
const ASPECT_CYCLE := [
	ScreenMode.Aspect.ASPECT_AUTO,
	ScreenMode.Aspect.ASPECT_16_9,
	ScreenMode.Aspect.ASPECT_16_10,
	ScreenMode.Aspect.ASPECT_4_3,
]

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			if _background != null:
				_background.view_size = value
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
var capturing: bool = false
var capture_ticks: int = 0

var _visible_row_count: int = 0
var _list_scroll_active := false

var _setup_done := false
var _is_mobile := false
var _settings: UserSettings = null

var _background: MenuBackground = null
var _tab_bar: UiTabBar = null
var _content_root: Node2D = null
var _header: MenuHeader = null
var _input_hints: UiInputHints = null
var _touch_controls: MenuTouchControls = null
var _touch_controls_active := false
var _has_back_row := true
## Área segura con la que está dispuesta la pantalla.
var _safe := Rect2i()

var _tabs: Array[Dictionary] = []
var _current_rows: Array[Dictionary] = []
var _option_rows: Array[UiOptionRow] = []
var _controls_tab: OptionsControlsTab = null
var _engine_tab: OptionsEngineTab = null
var _layout_editor: LayoutEditor = null
var _touch_view: OptionsTouchView = null
var _had_gamepad := false
var _in_touch_page := false
var _retired_nodes: Array[Node] = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_flush_retired()


func _retire_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var p := node.get_parent()
	if p != null:
		p.remove_child(node)
	_retired_nodes.append(node)


func _flush_retired() -> void:
	if _retired_nodes.is_empty():
		return
	var pending := _retired_nodes.duplicate()
	_retired_nodes.clear()
	for node in pending:
		if is_instance_valid(node):
			node.free()


func _ready() -> void:
	if not _setup_done:
		var s := UserSettings.active()
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size, null, s)
		ScreenMode.apply_display(get_window(), size, s.fullscreen, s.scaling, _is_mobile)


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
	capturing = false
	capture_ticks = 0
	_in_touch_page = false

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
	var next := ScreenMode.follow_menu(get_window() if is_inside_tree() else null, view_size, _safe)
	if next != Vector2i.ZERO:
		view_size = next
	if _background != null:
		_background.step()
	if _touch_controls != null:
		_touch_controls.step()
	if _controls_tab != null:
		var was_capturing := capturing
		_controls_tab.step()
		_sync_from_controls_tab()
		if was_capturing and not capturing:
			_refresh_values_and_selection()
	if OptionsControlsTab.has_gamepad() != _had_gamepad:
		_on_gamepad_changed()


## Conectar o quitar un mando cambia la tabla de la vista táctil al momento.
func _on_gamepad_changed() -> void:
	_had_gamepad = OptionsControlsTab.has_gamepad()
	if not _had_gamepad and capturing and _controls_tab != null:
		if selected_column == COL_GAMEPAD:
			_controls_tab.cancel_capture()
			_sync_from_controls_tab()
	_refresh_values_and_selection()


func rebuild_tabs() -> void:
	if _in_touch_page and not TouchAvailability.use_touch_view():
		# La subpágina táctil no existe en la clásica: queda en CONTROLS.
		_in_touch_page = false
		selected_row = 0
		focus_in_tabs = false
	var want_touch := _want_touch_controls()
	_touch_controls_active = want_touch
	_build_tabs_and_content(_should_include_back_row(want_touch))
	var touch_rects: Array[Rect2] = []
	if want_touch:
		touch_rects = MenuTouchControls.compute_occupied_rects(view_size, _settings)
	_apply_layout_for_margins(_margin_x(), view_size.x - _margin_x(), want_touch, touch_rects)
	_refresh_values_and_selection()
	_sync_controls_and_hints()


func settings() -> UserSettings:
	return _settings


func tab_bar() -> UiTabBar:
	return _tab_bar


func background() -> MenuBackground:
	return _background


func header() -> MenuHeader:
	return _header


func header_sprite() -> Sprite2D:
	return _header


func input_hints() -> UiInputHints:
	return _input_hints


func touch_controls() -> MenuTouchControls:
	return _touch_controls


func are_touch_controls_visible() -> bool:
	return _touch_controls != null and _touch_controls.visible


func controls_tab() -> OptionsControlsTab:
	return _controls_tab


func touch_view() -> OptionsTouchView:
	return _touch_view


func engine_tab() -> OptionsEngineTab:
	return _engine_tab


func layout_editor() -> LayoutEditor:
	return _layout_editor


func in_touch_page() -> bool:
	return _in_touch_page


func in_layout_editor() -> bool:
	return _layout_editor != null


func visible_tab_ids() -> Array[String]:
	var ids: Array[String] = []
	for tab in _tabs:
		ids.append(str(tab["id"]))
	return ids


func visible_row_ids() -> Array[String]:
	if _touch_shown():
		return _touch_view.row_ids()
	if _controls_tab != null:
		return _controls_tab.row_ids()
	var ids: Array[String] = []
	for row in _current_rows:
		ids.append(str(row["id"]))
	return ids


func option_row(row_id: String) -> UiOptionRow:
	for i in _current_rows.size():
		if str(_current_rows[i]["id"]) == row_id and i < _option_rows.size():
			return _option_rows[i]
	return null


func control_cell_hit_rect(slot_id: String, column: int) -> Rect2:
	if _controls_tab != null:
		return _controls_tab.cell_hit_rect(slot_id, column)
	return Rect2()


func control_action_hit_rect(row_id: String) -> Rect2:
	if _controls_tab != null:
		return _controls_tab.action_hit_rect(row_id)
	return Rect2()


func all_visible_text_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _touch_shown():
		out.append_array(_touch_view.occupied_rects())
		if _engine_tab != null:
			out.append_array(_engine_tab.visible_rects())
		if _header != null and _header.rect().size != Vector2.ZERO:
			out.append(_header.rect())
		return out
	if _tab_bar != null:
		for r in _tab_bar.text_rects():
			out.append(r)
	if _controls_tab != null:
		for r in _controls_tab.visible_rects():
			out.append(r)
	else:
		for row in _option_rows:
			if not row.visible:
				continue
			for r in row.text_rects():
				out.append(r)
	if _engine_tab != null:
		out.append_array(_engine_tab.visible_rects())
	if _header != null:
		var hr := _header.rect()
		if hr.size != Vector2.ZERO:
			out.append(hr)
	if _input_hints != null and _input_hints.visible:
		for r in _input_hints.visible_rects():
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

	var view_was_touch := _touch_shown()
	var real_touch := TouchAvailability.is_real_touch_event(event)
	# En la vista táctil, el botón que se asigna no cambia a la clásica.
	if capturing and view_was_touch and not real_touch:
		return _handle_capture(event)

	var was_in_touch_page := _in_touch_page
	var controls_was_visible := _touch_controls != null and _touch_controls.visible
	var hints_was_visible := _input_hints != null and _input_hints.visible
	var touch_changed := TouchAvailability.observe_input(event)
	var hints_changed := UiInputHints.observe_input(event)
	if touch_changed:
		if capturing:
			_sync_controls_and_hints()
		else:
			rebuild_tabs()

	if real_touch:
		if view_was_touch:
			_touch_view.handle_input(event)
		elif capturing and _controls_tab != null:
			_controls_tab.cancel_capture()
			_sync_from_controls_tab()
			rebuild_tabs()
		# El toque que cambia de vista no activa nada.
		return _touch_shown()

	if capturing and _controls_tab != null:
		if hints_changed:
			_sync_controls_and_hints()
		return _handle_capture(event)

	if controls_was_visible and _touch_controls != null and _touch_controls.handle_input(event):
		return true

	if hints_was_visible and _input_hints != null and _input_hints.handle_input(event):
		return true

	if not touch_changed and hints_changed:
		if _has_back_row != _should_include_back_row(_touch_controls_active):
			rebuild_tabs()
		else:
			_sync_controls_and_hints()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _touch_shown():
			return _handle_pointer(mb.position)
		return false

	if UiInput.is_tab_prev(event):
		_switch_tab(-1)
		return true
	if UiInput.is_tab_next(event):
		_switch_tab(1)
		return true
	if UiInput.is_back(event):
		MenuAudio.back()
		if _in_touch_page:
			_close_touch_page()
		elif not was_in_touch_page:
			# Si el cambio de vista ya cerró la subpágina táctil, queda en CONTROLS.
			_go_back()
		return true

	var count := _active_row_count()
	if focus_in_tabs:
		if UiInput.is_left(event):
			_switch_tab(-1)
			return true
		if UiInput.is_right(event):
			_switch_tab(1)
			return true
		# Sin filas (ENGINE) el cursor no sale de las pestañas.
		if count == 0:
			return false
		if UiInput.is_down(event) or UiInput.is_accept(event):
			focus_in_tabs = false
			_set_active_row(0)
			_refresh_values_and_selection()
			MenuAudio.cursor()
			return true
		if UiInput.is_up(event):
			focus_in_tabs = false
			_set_active_row(maxi(count - 1, 0))
			_refresh_values_and_selection()
			MenuAudio.cursor()
			return true
		return false

	if UiInput.is_up(event):
		if selected_row <= 0:
			focus_in_tabs = true
		else:
			_set_active_row(selected_row - 1)
		_refresh_values_and_selection()
		MenuAudio.cursor()
		return true
	if UiInput.is_down(event):
		if selected_row >= count - 1:
			focus_in_tabs = true
		else:
			_set_active_row(selected_row + 1)
		_refresh_values_and_selection()
		MenuAudio.cursor()
		return true
	if UiInput.is_left(event):
		return _handle_horizontal(-1)
	if UiInput.is_right(event):
		return _handle_horizontal(1)
	if UiInput.is_accept(event):
		return _activate_selected()
	return false


## Asignado o cancelado con un botón o una tecla: suena «aceptar».
func _handle_capture(event: InputEvent) -> bool:
	var handled := _controls_tab.handle_capture_input(event)
	_sync_from_controls_tab()
	_refresh_values_and_selection()
	if not capturing:
		MenuAudio.accept()
	return handled


func _touch_shown() -> bool:
	return _touch_view != null and _touch_view.visible


func _has_touch() -> bool:
	return _is_mobile or TouchAvailability.is_available()


func _build_tab_definitions(include_back: bool = true) -> Array[Dictionary]:
	var video_rows: Array[Dictionary] = [
		{"id": "screen_size", "label": "SCREEN SIZE", "type": "cycle"},
	]
	if not _is_mobile:
		video_rows.append({"id": "fullscreen", "label": "FULLSCREEN", "type": "cycle"})
	video_rows.append({"id": "scaling", "label": "SCALING", "type": "cycle"})
	video_rows.append({"id": "scanlines", "label": "SCANLINES", "type": "cycle"})
	video_rows.append({"id": "fps_counter", "label": "FPS COUNTER", "type": "cycle"})
	if UserSettings.has_multiple_playable_characters():
		video_rows.append({"id": "hud_style", "label": "HUD STYLE", "type": "cycle"})
	if include_back:
		video_rows.append({"id": "back", "label": "BACK", "type": "back"})

	# MOVE HUD: el único ajuste de la subpágina táctil que también está aquí.
	var control_rows := OptionsControlsTab.build_row_definitions(_has_touch(), include_back)

	var game_rows: Array[Dictionary] = [
		{"id": "doomsday_form", "label": "DOOMSDAY FORM", "type": "cycle"},
		{"id": "super_stars", "label": "SUPER STARS", "type": "cycle"},
		{"id": "animation", "label": "ANIMATION", "type": "cycle"},
		{"id": "music_volume", "label": "MUSIC", "type": "cycle"},
		{"id": "sfx_volume", "label": "SFX", "type": "cycle"},
	]
	if include_back:
		game_rows.append({"id": "back", "label": "BACK", "type": "back"})

	var engine_rows: Array[Dictionary] = []
	if include_back:
		engine_rows.append({"id": "back", "label": "BACK", "type": "back"})

	return [
		{"id": "video", "label": "VIDEO", "rows": video_rows},
		{"id": "controls", "label": "CONTROLS", "rows": control_rows},
		{"id": "game", "label": "GAME", "rows": game_rows},
		{"id": "engine", "label": "ENGINE", "rows": engine_rows},
	]


func _current_tab_id() -> String:
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return ""
	return str(_tabs[selected_tab]["id"])


func _active_row_count() -> int:
	if _controls_tab != null:
		return _controls_tab.row_count()
	return _current_rows.size()


func _set_active_row(idx: int) -> void:
	selected_row = idx
	if _controls_tab != null:
		_controls_tab.selected_row = idx


func _sync_from_controls_tab() -> void:
	if _controls_tab == null:
		capturing = false
		capture_ticks = 0
		return
	selected_row = _controls_tab.selected_row
	selected_column = _controls_tab.selected_column
	capturing = _controls_tab.capturing
	capture_ticks = _controls_tab.capture_ticks


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_background = null
	_tab_bar = null
	_content_root = null
	_header = null
	_input_hints = null
	_touch_controls = null
	_touch_controls_active = false
	_option_rows.clear()
	_controls_tab = null
	_engine_tab = null
	_layout_editor = null
	_touch_view = null


func _build_base_nodes() -> void:
	_background = MenuBackground.new()
	_background.name = "Background"
	_background.auto_step = false
	add_child(_background)
	_background.setup(view_size)
	for path in _background.missing_assets:
		missing_assets.append(path)

	_tab_bar = UiTabBar.new()
	_tab_bar.name = "TabBar"
	add_child(_tab_bar)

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
	_had_gamepad = OptionsControlsTab.has_gamepad()

	_content_root = Node2D.new()
	_content_root.name = "Content"
	add_child(_content_root)

	_header = MenuHeader.new()
	_header.name = "Header"
	add_child(_header)
	_header.setup(UiStyle.OPTIONS_HEADER_PATH, view_size)
	for path in _header.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)
	_input_hints.action_event_fallback.connect(_on_touch_fallback_event)

	_touch_controls = MenuTouchControls.new()
	_touch_controls.name = "MenuTouchControls"
	add_child(_touch_controls)
	_touch_controls.setup(view_size, _settings)
	_touch_controls.action_event_fallback.connect(_on_touch_fallback_event)
	for path in _touch_controls.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)


func _on_touch_fallback_event(ev: InputEventAction) -> void:
	handle_input(ev)


func _clear_content_nodes() -> void:
	if _content_root != null:
		for child in _content_root.get_children():
			_retire_node(child)
	_option_rows.clear()
	_controls_tab = null
	_engine_tab = null


func _build_tabs_and_content(include_back: bool) -> void:
	_has_back_row = include_back
	_tabs = _build_tab_definitions(include_back)
	var labels: Array[String] = []
	for tab in _tabs:
		labels.append(str(tab["label"]))
	_tab_bar.set_tabs(labels)
	selected_tab = clampi(selected_tab, 0, maxi(_tabs.size() - 1, 0))
	_tab_bar.selected_index = selected_tab
	_rebuild_current_tab_content(include_back)


func _rebuild_current_tab_content(include_back: bool = true) -> void:
	_clear_content_nodes()
	_current_rows.clear()
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return
	var rows_raw: Array = _tabs[selected_tab]["rows"]
	for r in rows_raw:
		_current_rows.append(r)

	if _current_tab_id() != "controls":
		_in_touch_page = false
	if _current_tab_id() == "controls":
		_controls_tab = OptionsControlsTab.new()
		_controls_tab.name = "ControlsTab"
		_content_root.add_child(_controls_tab)
		_controls_tab.selected_row = selected_row
		_controls_tab.selected_column = selected_column
		_controls_tab.setup(_settings, _current_rows, OptionsControlsTab.show_keyboard(_is_mobile))
		_controls_tab.settings_changed.connect(_on_subpage_settings_changed)
		_controls_tab.move_hud_requested.connect(func() -> void: _open_editor(LayoutEditor.Mode.HUD))
		_controls_tab.back_requested.connect(_go_back)
		_sync_from_controls_tab()
	else:
		if _current_tab_id() == "engine":
			_engine_tab = OptionsEngineTab.new()
			_engine_tab.name = "EngineTab"
			_content_root.add_child(_engine_tab)
			_engine_tab.setup()
			for path in _engine_tab.missing_assets:
				if not missing_assets.has(path):
					missing_assets.append(path)
			if _current_rows.is_empty():
				focus_in_tabs = true
		for i in _current_rows.size():
			var row_def: Dictionary = _current_rows[i]
			var row_node := UiOptionRow.new()
			row_node.name = "Row_%s" % str(row_def["id"])
			row_node.label = str(row_def["label"])
			var is_cycle := str(row_def["type"]) == "cycle"
			row_node.has_value = is_cycle
			row_node.can_cycle = is_cycle
			_content_root.add_child(row_node)
			_option_rows.append(row_node)
		selected_row = clampi(selected_row, 0, maxi(_current_rows.size() - 1, 0))
		capturing = false
		capture_ticks = 0


func _on_subpage_settings_changed() -> void:
	_save_and_apply()
	if _want_touch_controls():
		rebuild_tabs()
	else:
		_refresh_values_and_selection()


func _open_touch_page() -> void:
	_in_touch_page = true
	focus_in_tabs = false
	selected_row = 0
	scroll_offset = 0
	rebuild_tabs()


func _close_touch_page() -> void:
	_in_touch_page = false
	focus_in_tabs = false
	selected_row = 0
	scroll_offset = 0
	rebuild_tabs()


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
		_retire_node(ed)
	_set_menu_visible(true)
	if saved:
		_save_and_apply()
	rebuild_tabs()


func _set_menu_visible(show_menu: bool) -> void:
	if _background != null:
		_background.visible = show_menu
	if _tab_bar != null:
		_tab_bar.visible = show_menu
	if _content_root != null:
		_content_root.visible = show_menu
	if _header != null:
		_header.visible = show_menu
	if not show_menu:
		_touch_view.set_active(false)
		if _input_hints != null:
			_input_hints.visible = false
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


func _width_factor() -> float:
	return clampf(float(view_size.x - VIEW_CLASSIC.x) / float(VIEW_WIDE.x - VIEW_CLASSIC.x), 0.0, 1.0)


func _margin_x() -> int:
	var margin := roundi(lerpf(float(MARGIN_CLASSIC), float(MARGIN_WIDE), _width_factor()))
	return maxi(margin, ScreenMode.side_inset(view_size) + TOUCH_MARGIN_PAD)


func _keyboard_x() -> int:
	return roundi(lerpf(float(KEYBOARD_X_CLASSIC), float(KEYBOARD_X_WIDE), _width_factor()))


func _gamepad_x() -> int:
	var inset := roundi(lerpf(float(GAMEPAD_INSET_CLASSIC), float(GAMEPAD_INSET_WIDE), _width_factor()))
	return (view_size.x - _margin_x()) - inset


func _back_y() -> int:
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return mini(BACK_Y, ScreenMode.safe_rect(view_size).end.y - text_h - BACK_BOTTOM_PAD)


func _want_touch_controls() -> bool:
	return TouchAvailability.should_show_controls() and _layout_editor == null


func _hints_will_be_visible() -> bool:
	return (_layout_editor == null) and (not _is_mobile) and (not TouchAvailability.should_show_controls())


func _should_include_back_row(touch_visible: bool) -> bool:
	return (not _hints_will_be_visible()) and (not touch_visible)


func _sync_controls_and_hints() -> void:
	var shown := TouchAvailability.use_touch_view() and _layout_editor == null
	if _touch_controls != null:
		_touch_controls.suppressed = shown or (not _touch_controls_active) or _layout_editor != null
		_touch_controls.sync_visibility()
	if _input_hints != null:
		_input_hints.visible = _hints_will_be_visible() and not shown
		if _input_hints.visible:
			_input_hints.layout(view_size, _header.rect() if _header != null else Rect2())
	_touch_view.set_active(shown)
	_tab_bar.visible = not shown and _layout_editor == null
	_content_root.visible = _layout_editor == null
	if _controls_tab != null:
		_controls_tab.visible = not shown
	if shown:
		for row in _option_rows:
			row.visible = false
	_push_touch()


## Pasa a la vista táctil las pestañas y filas de la pestaña abierta.
func _push_touch() -> void:
	if not _touch_shown():
		return
	_touch_view.set_layout(view_size, _header.bottom_y())
	var labels: Array[String] = []
	for tab in _tabs:
		labels.append(str(tab["label"]))
	_touch_view.set_tabs(labels, selected_tab)
	var page := "touch" if _in_touch_page else _current_tab_id()
	_touch_view.set_rows(page, _touch_rows())
	if _engine_tab != null:
		var zone := _touch_view.panel_rect()
		_engine_tab.layout(zone.end.x, zone.position.y, zone.end.y, zone.position.x)


## Filas de la vista táctil (formato en OptionsTouchView).
func _touch_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if _in_touch_page:
		rows.append(_button_row("move_controls", "MOVE CONTROLS"))
		rows.append(_button_row("move_hud", OptionsControlsTab.LABEL_MOVE_HUD))
		rows.append(_bar_row("button_size", "BUTTON SIZE"))
		rows.append(_bar_row("opacity", "OPACITY"))
		rows.append(_value_row("stick_mode", "STICK"))
		rows.append(_button_row("reset", "RESET"))
		return rows
	if _current_tab_id() == "controls":
		rows.append(_button_row("touch_controls", "TOUCH CONTROLS"))
		if OptionsControlsTab.show_gamepad_table(true):
			var brand := OptionsControlsTab.detect_brand()
			for slot_def in UserSettings.CONTROL_SLOTS:
				rows.append(_cell_row(str(slot_def["id"]), str(slot_def["label"]), brand))
			rows.append(_button_row("reset", "RESET"))
		return rows
	for row_def in _current_rows:
		var id := str(row_def["id"])
		if str(row_def["type"]) != "cycle":
			continue
		if OptionValues.bar_spec(id) != Vector3i.ZERO:
			rows.append(_bar_row(id, str(row_def["label"])))
		else:
			rows.append(_value_row(id, str(row_def["label"])))
	return rows


static func _button_row(id: String, label: String) -> Dictionary:
	return {"id": id, "label": label, "type": "button"}


## Interruptor si el ajuste es ON / OFF; si no, valor con flechas.
func _value_row(id: String, label: String) -> Dictionary:
	var value := _value_label_for(id)
	if MenuAudio.TOGGLE_LABELS.has(value):
		return {"id": id, "label": label, "type": "switch", "value": value == "ON"}
	var widest := "DIRECTIONAL" if id == "stick_mode" else "CLASSIC"
	return {"id": id, "label": label, "type": "arrows", "value": value, "widest": widest}


func _bar_row(id: String, label: String) -> Dictionary:
	var spec := OptionValues.bar_spec(id)
	return {
		"id": id, "label": label, "type": "bar", "value": OptionValues.number(_settings, id),
		"min": spec.x, "max": spec.y, "step": spec.z,
	}


func _cell_row(id: String, label: String, brand: OptionsControlsTab.GamepadBrand) -> Dictionary:
	var button := int(_settings.joy_bindings.get(id, JOY_BUTTON_INVALID))
	var waiting := capturing and _controls_tab != null \
			and _controls_tab.row_ids().find(id) == selected_row
	var icon := "" if waiting else OptionsControlsTab.icon_path_for_button(button, brand)
	return {
		"id": id, "label": label, "type": "cell", "icon": icon, "capturing": waiting,
		"value": OptionsControlsTab.TEXT_PRESS_BUTTON if waiting else UserSettings.joy_display_name(button),
	}


func _on_touch_tab(index: int) -> void:
	focus_in_tabs = false
	if index == selected_tab and not _in_touch_page:
		MenuAudio.cursor()
		return
	_in_touch_page = false
	selected_tab = index
	selected_row = 0
	scroll_offset = 0
	rebuild_tabs()
	MenuAudio.cursor()


func _on_touch_stepped(id: String, delta: int) -> void:
	_cycle_option(id, delta)


func _on_touch_toggled(id: String) -> void:
	_cycle_option(id, 1)


func _on_touch_bar(id: String, value: int) -> void:
	if not OptionValues.set_number(_settings, id, value):
		return
	_save_and_apply()
	_refresh_values_and_selection()
	# Suena después de aplicar: el volumen nuevo ya cuenta.
	MenuAudio.value_changed(str(OptionValues.number(_settings, id)))


func _on_touch_button(id: String) -> void:
	match id:
		"touch_controls":
			_open_touch_page()
		"move_controls":
			_open_editor(LayoutEditor.Mode.CONTROLS)
		"move_hud":
			_open_editor(LayoutEditor.Mode.HUD)
		"reset":
			if _in_touch_page:
				_settings.reset_touch_and_hud()
			else:
				OptionsControlsTab.reset_gamepad(_settings)
			_on_subpage_settings_changed()
		_:
			_start_touch_capture(id)


func _start_touch_capture(id: String) -> void:
	if _controls_tab == null:
		return
	var index := _controls_tab.row_ids().find(id)
	if index < 0:
		return
	_controls_tab.selected_row = index
	_controls_tab.selected_column = COL_GAMEPAD
	selected_column = COL_GAMEPAD
	_controls_tab.activate_selected()
	_sync_from_controls_tab()
	_refresh_values_and_selection()


func _on_capture_dismissed() -> void:
	if _controls_tab != null:
		_controls_tab.cancel_capture()
		_sync_from_controls_tab()
		_refresh_values_and_selection()


func _on_touch_back() -> void:
	if _in_touch_page:
		_close_touch_page()
	else:
		_go_back()


func _relayout_for_current_view() -> void:
	var want_touch := _want_touch_controls()
	if _has_back_row != _should_include_back_row(want_touch):
		rebuild_tabs()
		return
	_touch_controls_active = want_touch
	var touch_rects: Array[Rect2] = []
	if want_touch:
		touch_rects = MenuTouchControls.compute_occupied_rects(view_size, _settings)
	_apply_layout_for_margins(_margin_x(), view_size.x - _margin_x(), want_touch, touch_rects)
	_refresh_values_and_selection()
	_sync_controls_and_hints()


func _apply_layout() -> void:
	if not _setup_done:
		return
	var margin := _margin_x()
	var right_x := view_size.x - margin
	var touch_rects: Array[Rect2] = []
	if _touch_controls_active:
		touch_rects = MenuTouchControls.compute_occupied_rects(view_size, _settings)
	_apply_layout_for_margins(margin, right_x, _touch_controls_active, touch_rects)


func _apply_layout_for_margins(
	margin: int,
	right_x: int,
	for_touch: bool,
	touch_rects: Array[Rect2] = []
) -> void:
	if not _setup_done:
		return
	_safe = ScreenMode.safe_rect(view_size)
	var back_y := _back_y()

	if _header != null:
		_header.layout(view_size)

	if _tab_bar != null:
		_tab_bar.layout(view_size.x, _margin_x(), TAB_Y)

	if _controls_tab != null:
		_list_scroll_active = false
		var kb_x := _keyboard_x()
		var gp_x := _gamepad_x()
		if for_touch:
			var gp_w := UiText.text_width("GAMEPAD")
			gp_x = mini(gp_x, right_x - gp_w)
			var label_max := UiText.text_width("RIGHT")
			kb_x = clampi(kb_x, margin + label_max + 4, gp_x - UiText.text_width("KEYBOARD") - 4)
		_controls_tab.layout(margin, kb_x, gp_x, back_y, touch_rects, view_size.x, TOUCH_MARGIN_PAD)
	else:
		if _engine_tab != null:
			var tabs_bottom := int(_tab_bar.tab_rect(0).end.y) + UiTabBar.UNDERLINE_GAP + UiTabBar.UNDERLINE_HEIGHT
			var bottom := _safe.end.y
			if for_touch:
				bottom = mini(bottom, MenuTouchFit.touch_safe_top(view_size.y, touch_rects, TOUCH_MARGIN_PAD))
			_engine_tab.layout(view_size.x, tabs_bottom, bottom)
		var opt_count := 0
		for row_def in _current_rows:
			if str(row_def["type"]) != "back":
				opt_count += 1
		var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		var step_y := LIST_STEP_Y
		if opt_count > 1:
			var max_bottom := back_y - LIST_BACK_GAP
			if LIST_START_Y + (opt_count - 1) * step_y + text_h > max_bottom:
				@warning_ignore("integer_division")
				step_y = maxi(text_h + 2, (max_bottom - text_h - LIST_START_Y) / (opt_count - 1))

		var needs_scroll := false
		if for_touch and not touch_rects.is_empty():
			var check_idx := 0
			for i in _option_rows.size():
				var row_def: Dictionary = _current_rows[i]
				var y := back_y if str(row_def["type"]) == "back" else LIST_START_Y + check_idx * step_y
				if str(row_def["type"]) != "back":
					check_idx += 1
				var band := MenuTouchFit.touch_safe_x_for_band(
					float(y), float(y + text_h), margin, right_x, touch_rects, view_size.x, TOUCH_MARGIN_PAD
				)
				if _required_option_row_width(row_def) > band.y - band.x:
					needs_scroll = true
					break

		_list_scroll_active = needs_scroll
		if needs_scroll:
			var safe_top := MenuTouchFit.touch_safe_top(view_size.y, touch_rects, TOUCH_MARGIN_PAD)
			var scroll_step := LIST_STEP_Y
			var avail := safe_top - LIST_START_Y - text_h
			var min_step := text_h + 2
			var max_vis := 1
			if avail >= 0:
				@warning_ignore("integer_division")
				max_vis = 1 + avail / scroll_step
				if max_vis < 2 and avail >= min_step:
					scroll_step = min_step
					@warning_ignore("integer_division")
					max_vis = 1 + avail / scroll_step
			var win := MenuTouchFit.compute_scroll_window(_option_rows.size(), selected_row, scroll_offset, max_vis)
			scroll_offset = win.x
			_visible_row_count = win.y
			for i in _option_rows.size():
				var vis := i >= win.x and i < win.x + win.y
				_option_rows[i].visible = vis
				if not vis:
					continue
				var y := LIST_START_Y + (i - win.x) * scroll_step
				var band := MenuTouchFit.touch_safe_x_for_band(
					float(y), float(y + text_h), margin, right_x, touch_rects, view_size.x, TOUCH_MARGIN_PAD
				)
				_option_rows[i].layout(band.x, band.y, y)
		else:
			scroll_offset = 0
			_visible_row_count = _option_rows.size()
			var opt_idx := 0
			for i in _option_rows.size():
				_option_rows[i].visible = true
				var row_def: Dictionary = _current_rows[i]
				var y := back_y if str(row_def["type"]) == "back" else LIST_START_Y + opt_idx * step_y
				if str(row_def["type"]) != "back":
					opt_idx += 1
				var lx := margin
				var rx := right_x
				if for_touch and not touch_rects.is_empty():
					var band := MenuTouchFit.touch_safe_x_for_band(
						float(y), float(y + text_h), margin, right_x, touch_rects, view_size.x, TOUCH_MARGIN_PAD
					)
					lx = band.x
					rx = band.y
				_option_rows[i].layout(lx, rx, y)


func _required_option_row_width(row_def: Dictionary) -> int:
	var lbl_w := UiText.text_width(str(row_def["label"]))
	if str(row_def["type"]) != "cycle":
		return lbl_w
	var arrow_w := UiText.text_width(">")
	var val_w := maxi(UiText.text_width("16:10"), UiText.text_width(_value_label_for(str(row_def["id"]))))
	return lbl_w + 4 + (arrow_w + UiOptionRow.ARROW_GAP) * 2 + val_w


func _refresh_values_and_selection() -> void:
	if _tab_bar != null:
		_tab_bar.selected_index = selected_tab

	if _controls_tab != null:
		_controls_tab.selected_row = selected_row
		_controls_tab.refresh(focus_in_tabs)
		_sync_from_controls_tab()
	else:
		if _list_scroll_active and _option_rows.size() > 0:
			var sel := clampi(selected_row, 0, _option_rows.size() - 1)
			if sel < scroll_offset or sel >= scroll_offset + _visible_row_count:
				_apply_layout()
		for i in _option_rows.size():
			var row_def: Dictionary = _current_rows[i]
			var row_node := _option_rows[i]
			var is_sel := (not focus_in_tabs) and (i == selected_row)
			if str(row_def["type"]) == "cycle":
				row_node.value_text = _value_label_for(str(row_def["id"]))
			row_node.selected = is_sel
			if _touch_shown():
				row_node.visible = false
	_push_touch()


func _value_label_for(row_id: String) -> String:
	if row_id == "screen_size":
		var label: Variant = ScreenMode.NAMES.find_key(_settings.aspect)
		return str(label).to_upper() if label != null else "16:9"
	return OptionValues.label(_settings, row_id)


func _switch_tab(delta: int) -> void:
	if _tabs.size() <= 1:
		return
	_in_touch_page = false
	capturing = false
	capture_ticks = 0
	selected_tab = posmod(selected_tab + delta, _tabs.size())
	selected_row = 0
	scroll_offset = 0
	rebuild_tabs()
	MenuAudio.cursor()


func _handle_horizontal(delta: int) -> bool:
	if _controls_tab != null:
		var ok := _controls_tab.handle_horizontal()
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


func _activate_controls_row() -> bool:
	var ok := _controls_tab.activate_selected()
	if ok:
		MenuAudio.accept()
	return ok


func _activate_selected() -> bool:
	if _controls_tab != null:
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
	if row_id == "screen_size":
		var step := -1 if delta < 0 else 1
		var idx := ASPECT_CYCLE.find(_settings.aspect)
		if idx < 0:
			idx = 0
		_settings.aspect = ASPECT_CYCLE[posmod(idx + step, ASPECT_CYCLE.size())]
	elif not OptionValues.change(_settings, row_id, delta, confirm):
		return false
	_save_and_apply()
	if row_id == "screen_size":
		view_size = ScreenMode.size_of(_settings.aspect)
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


func _handle_pointer(pos: Vector2) -> bool:
	var hit_tab := _tab_bar.hit_test(pos)
	if hit_tab >= 0:
		focus_in_tabs = true
		if hit_tab != selected_tab:
			selected_tab = hit_tab
			selected_row = 0
			rebuild_tabs()
			MenuAudio.cursor()
		else:
			_refresh_values_and_selection()
		return true

	if _controls_tab != null:
		var res := _controls_tab.handle_pointer(pos)
		if bool(res["hit"]):
			focus_in_tabs = false
			_sync_from_controls_tab()
			_refresh_values_and_selection()
			if bool(res["activated"]):
				return _activate_controls_row()
			# Celda de asignación: empieza la captura.
			MenuAudio.accept()
			return true
		return false

	for i in _option_rows.size():
		var row_node := _option_rows[i]
		if not row_node.visible:
			continue
		if row_node.left_arrow_hit_rect().has_point(pos):
			_tap_arrow(i, -1)
			return true
		if row_node.right_arrow_hit_rect().has_point(pos):
			_tap_arrow(i, 1)
			return true
		if row_node.row_hit_rect().has_point(pos):
			focus_in_tabs = false
			selected_row = i
			_refresh_values_and_selection()
			return _activate_selected()
	return false


## Flecha de una fila tocada: suena el cambio; si el valor no cambia, solo el
## movimiento del cursor.
func _tap_arrow(row: int, delta: int) -> void:
	var moved := focus_in_tabs or row != selected_row
	focus_in_tabs = false
	selected_row = row
	if not _cycle_option(str(_current_rows[row]["id"]), delta):
		_refresh_values_and_selection()
		if moved:
			MenuAudio.cursor()


func _go_back() -> void:
	MenuRoutes.request_main_menu_row(MainMenuScreen.ROW_ID_OPTIONS)
	scene_requested.emit(MenuRoutes.MAIN_MENU_SCENE)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(MenuRoutes.MAIN_MENU_SCENE)
