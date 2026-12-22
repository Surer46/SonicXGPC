class_name OptionsScreen
extends Node2D
## Pantalla de opciones con pestañas, controles reasignables, controles táctiles
## y ajustes guardados (A77 / A78).
##
## Usa únicamente los componentes comunes de port/engine/presentation/ui
## (MenuBackground, UiTabBar, UiOptionRow, UiText, UiBar, UiStyle, UiInput),
## ScreenMode, UserSettings, TouchAvailability y MenuRoutes. Delega la pestaña
## CONTROLS a OptionsControlsTab, la subpágina TOUCH CONTROLS a OptionsTouchPage
## y el editor MOVE CONTROLS / MOVE HUD a LayoutEditor.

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
var selected_column: int = COL_KEYBOARD
var capturing: bool = false
var capture_ticks: int = 0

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

var _tabs: Array[Dictionary] = []
var _current_rows: Array[Dictionary] = []
var _option_rows: Array[UiOptionRow] = []
var _controls_tab: OptionsControlsTab = null
var _touch_page: OptionsTouchPage = null
var _layout_editor: LayoutEditor = null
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
	if _background != null:
		_background.step()
	if _touch_controls != null:
		_touch_controls.step()
	if _controls_tab != null:
		_controls_tab.step()
		_sync_from_controls_tab()


func rebuild_tabs() -> void:
	var want_touch := _want_touch_controls()
	_build_tabs_and_content(_should_include_back_row(want_touch))
	_apply_layout_for_margins(_margin_x(), view_size.x - _margin_x(), false)
	_refresh_values_and_selection()

	if want_touch:
		var touch_rects := MenuTouchControls.compute_occupied_rects(view_size, _settings)
		var margins := _touch_safe_margins(touch_rects)
		_apply_layout_for_margins(int(margins["left"]), int(margins["right"]), true)
		_refresh_values_and_selection()
		if _content_fits_with_touch(touch_rects):
			_touch_controls_active = true
		else:
			_touch_controls_active = false
			_build_tabs_and_content(_should_include_back_row(false))
			_apply_layout_for_margins(_margin_x(), view_size.x - _margin_x(), false)
			_refresh_values_and_selection()
	else:
		_touch_controls_active = false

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


func touch_page() -> OptionsTouchPage:
	return _touch_page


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
	if _in_touch_page and _touch_page != null:
		return _touch_page.row_ids()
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
	if _tab_bar != null:
		for r in _tab_bar.text_rects():
			out.append(r)
	if _in_touch_page and _touch_page != null:
		for r in _touch_page.visible_rects():
			out.append(r)
	elif _controls_tab != null:
		for r in _controls_tab.visible_rects():
			out.append(r)
	else:
		for row in _option_rows:
			for r in row.text_rects():
				out.append(r)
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

	var touch_was_visible := _touch_controls != null and _touch_controls.visible
	var hints_was_visible := _input_hints != null and _input_hints.visible
	var touch_changed := TouchAvailability.observe_input(event)
	var hints_changed := UiInputHints.observe_input(event)

	if capturing and _controls_tab != null:
		if touch_changed:
			rebuild_tabs()
		elif hints_changed:
			_sync_controls_and_hints()
		var handled := _controls_tab.handle_capture_input(event)
		_sync_from_controls_tab()
		_refresh_values_and_selection()
		return handled

	if touch_was_visible and _touch_controls != null and _touch_controls.handle_input(event):
		return true

	if hints_was_visible and _input_hints != null and _input_hints.handle_input(event):
		return true

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch.device != InputEvent.DEVICE_ID_EMULATION:
			var ptr_handled := _handle_pointer(touch.position)
			if touch_changed and _layout_editor == null:
				rebuild_tabs()
			return ptr_handled
		return false

	if touch_changed:
		rebuild_tabs()
	elif hints_changed:
		if _has_back_row != _should_include_back_row(_touch_controls_active):
			rebuild_tabs()
		else:
			_sync_controls_and_hints()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			return _handle_pointer(mb.position)
		return false

	if UiInput.is_tab_prev(event):
		_switch_tab(-1)
		return true
	if UiInput.is_tab_next(event):
		_switch_tab(1)
		return true
	if UiInput.is_back(event):
		if _in_touch_page:
			_close_touch_page()
		else:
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
		if UiInput.is_down(event) or UiInput.is_accept(event):
			focus_in_tabs = false
			_set_active_row(0)
			_refresh_values_and_selection()
			return true
		if UiInput.is_up(event):
			focus_in_tabs = false
			_set_active_row(maxi(count - 1, 0))
			_refresh_values_and_selection()
			return true
		return false

	if UiInput.is_up(event):
		if selected_row <= 0:
			focus_in_tabs = true
		else:
			_set_active_row(selected_row - 1)
		_refresh_values_and_selection()
		return true
	if UiInput.is_down(event):
		if selected_row >= count - 1:
			focus_in_tabs = true
		else:
			_set_active_row(selected_row + 1)
		_refresh_values_and_selection()
		return true
	if UiInput.is_left(event):
		return _handle_horizontal(-1)
	if UiInput.is_right(event):
		return _handle_horizontal(1)
	if UiInput.is_accept(event):
		return _activate_selected()
	return false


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

	return [
		{"id": "video", "label": "VIDEO", "rows": video_rows},
		{"id": "controls", "label": "CONTROLS", "rows": control_rows},
		{"id": "game", "label": "GAME", "rows": game_rows},
	]


func _current_tab_id() -> String:
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return ""
	return str(_tabs[selected_tab]["id"])


func _active_row_count() -> int:
	if _in_touch_page and _touch_page != null:
		return _touch_page.row_count()
	if _controls_tab != null:
		return _controls_tab.row_count()
	return _current_rows.size()


func _set_active_row(idx: int) -> void:
	selected_row = idx
	if _in_touch_page and _touch_page != null:
		_touch_page.selected_row = idx
	elif _controls_tab != null:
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
	_touch_page = null
	_layout_editor = null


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
	_touch_page = null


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

	if _in_touch_page and _current_tab_id() == "controls":
		_touch_page = OptionsTouchPage.new()
		_touch_page.name = "TouchPage"
		_content_root.add_child(_touch_page)
		_touch_page.setup(_settings, include_back)
		_touch_page.move_controls_requested.connect(func() -> void: _open_editor(LayoutEditor.Mode.CONTROLS))
		_touch_page.move_hud_requested.connect(func() -> void: _open_editor(LayoutEditor.Mode.HUD))
		_touch_page.settings_changed.connect(_on_subpage_settings_changed)
		_touch_page.back_requested.connect(_close_touch_page)
		selected_row = clampi(selected_row, 0, maxi(_touch_page.row_count() - 1, 0))
		_touch_page.selected_row = selected_row
		capturing = false
		capture_ticks = 0
		return

	_in_touch_page = false
	if _current_tab_id() == "controls":
		_controls_tab = OptionsControlsTab.new()
		_controls_tab.name = "ControlsTab"
		_content_root.add_child(_controls_tab)
		_controls_tab.selected_row = selected_row
		_controls_tab.selected_column = selected_column
		_controls_tab.setup(_settings, _current_rows)
		_controls_tab.settings_changed.connect(_on_subpage_settings_changed)
		_controls_tab.touch_controls_requested.connect(_open_touch_page)
		_controls_tab.back_requested.connect(_go_back)
		_sync_from_controls_tab()
	else:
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
	rebuild_tabs()


func _close_touch_page() -> void:
	_in_touch_page = false
	focus_in_tabs = false
	selected_row = 0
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
	if _input_hints != null:
		_input_hints.visible = show_menu and _hints_will_be_visible()
	if _touch_controls != null:
		_touch_controls.suppressed = (not show_menu) or (not _touch_controls_active)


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
	return roundi(lerpf(float(MARGIN_CLASSIC), float(MARGIN_WIDE), _width_factor()))


func _keyboard_x() -> int:
	return roundi(lerpf(float(KEYBOARD_X_CLASSIC), float(KEYBOARD_X_WIDE), _width_factor()))


func _gamepad_x() -> int:
	var inset := roundi(lerpf(float(GAMEPAD_INSET_CLASSIC), float(GAMEPAD_INSET_WIDE), _width_factor()))
	return (view_size.x - _margin_x()) - inset


func _back_y() -> int:
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return mini(BACK_Y, view_size.y - text_h - BACK_BOTTOM_PAD)


func _want_touch_controls() -> bool:
	return TouchAvailability.should_show_controls() and _layout_editor == null


func _hints_will_be_visible() -> bool:
	return (_layout_editor == null) and (not _is_mobile) and (not TouchAvailability.should_show_controls())


func _should_include_back_row(touch_visible: bool) -> bool:
	return (not _hints_will_be_visible()) and (not touch_visible)


func _touch_safe_margins(touch_rects: Array[Rect2]) -> Dictionary:
	var left_m := _margin_x()
	var right_x := view_size.x - left_m
	var half_x := float(view_size.x) * 0.5
	for r in touch_rects:
		if r.get_center().x < half_x:
			left_m = maxi(left_m, int(ceilf(r.end.x)) + TOUCH_MARGIN_PAD)
		else:
			right_x = mini(right_x, int(floorf(r.position.x)) - TOUCH_MARGIN_PAD)
	return {"left": left_m, "right": right_x}


func _content_only_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _tab_bar != null:
		for r in _tab_bar.text_rects():
			out.append(r)
	if _in_touch_page and _touch_page != null:
		for r in _touch_page.visible_rects():
			out.append(r)
	elif _controls_tab != null:
		for r in _controls_tab.visible_rects():
			out.append(r)
	else:
		for row in _option_rows:
			for r in row.text_rects():
				out.append(r)
	var hr := _header.rect() if _header != null else Rect2()
	if hr.size != Vector2.ZERO:
		out.append(hr)
	return out


func _content_fits_with_touch(touch_rects: Array[Rect2]) -> bool:
	var bounds := Rect2(Vector2.ZERO, Vector2(view_size))
	var content := _content_only_rects()
	for i in content.size():
		var r := content[i]
		if not bounds.encloses(r):
			return false
		for j in range(i + 1, content.size()):
			if r.intersects(content[j]):
				return false
		for tr in touch_rects:
			if r.intersects(tr):
				return false
	return true


func _sync_controls_and_hints() -> void:
	if _touch_controls != null:
		_touch_controls.suppressed = (not _touch_controls_active) or _layout_editor != null
		_touch_controls.sync_visibility()
	if _input_hints != null:
		_input_hints.visible = _hints_will_be_visible()
		if _input_hints.visible:
			_input_hints.layout(view_size, _header.rect() if _header != null else Rect2())


func _relayout_for_current_view() -> void:
	var want_touch := _want_touch_controls()
	if want_touch:
		if _has_back_row != _should_include_back_row(true):
			rebuild_tabs()
			return
		var touch_rects := MenuTouchControls.compute_occupied_rects(view_size, _settings)
		var margins := _touch_safe_margins(touch_rects)
		_apply_layout_for_margins(int(margins["left"]), int(margins["right"]), true)
		_refresh_values_and_selection()
		if _content_fits_with_touch(touch_rects):
			_touch_controls_active = true
			_sync_controls_and_hints()
		else:
			rebuild_tabs()
	else:
		if _has_back_row != _should_include_back_row(false):
			rebuild_tabs()
			return
		_touch_controls_active = false
		_apply_layout_for_margins(_margin_x(), view_size.x - _margin_x(), false)
		_sync_controls_and_hints()


func _apply_layout() -> void:
	if not _setup_done:
		return
	var margin := _margin_x()
	var right_x := view_size.x - margin
	if _touch_controls_active:
		var margins := _touch_safe_margins(MenuTouchControls.compute_occupied_rects(view_size, _settings))
		margin = int(margins["left"])
		right_x = int(margins["right"])
	_apply_layout_for_margins(margin, right_x, _touch_controls_active)


func _apply_layout_for_margins(margin: int, right_x: int, for_touch: bool) -> void:
	if not _setup_done:
		return
	var back_y := _back_y()

	if _header != null:
		_header.layout(view_size)

	if _tab_bar != null:
		_tab_bar.layout(view_size.x, _margin_x(), TAB_Y)

	if _in_touch_page and _touch_page != null:
		_touch_page.layout(margin, right_x, back_y)
	elif _controls_tab != null:
		var kb_x := _keyboard_x()
		var gp_x := _gamepad_x()
		if for_touch:
			var gp_w := UiText.text_width("GAMEPAD")
			gp_x = mini(gp_x, right_x - gp_w)
			var label_max := UiText.text_width("RIGHT")
			kb_x = clampi(kb_x, margin + label_max + 4, gp_x - UiText.text_width("KEYBOARD") - 4)
		_controls_tab.layout(margin, kb_x, gp_x, back_y)
	else:
		var opt_count := 0
		for row_def in _current_rows:
			if str(row_def["type"]) != "back":
				opt_count += 1
		var step_y := LIST_STEP_Y
		if opt_count > 1:
			var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
			var max_bottom := back_y - LIST_BACK_GAP
			if LIST_START_Y + (opt_count - 1) * step_y + text_h > max_bottom:
				@warning_ignore("integer_division")
				step_y = maxi(text_h + 2, (max_bottom - text_h - LIST_START_Y) / (opt_count - 1))
		var opt_idx := 0
		for i in _option_rows.size():
			var row_def: Dictionary = _current_rows[i]
			var y := back_y if str(row_def["type"]) == "back" else LIST_START_Y + opt_idx * step_y
			if str(row_def["type"]) != "back":
				opt_idx += 1
			_option_rows[i].layout(margin, right_x, y)


func _refresh_values_and_selection() -> void:
	if _tab_bar != null:
		_tab_bar.selected_index = selected_tab

	if _in_touch_page and _touch_page != null:
		_touch_page.selected_row = selected_row
		_touch_page.refresh(focus_in_tabs)
	elif _controls_tab != null:
		_controls_tab.selected_row = selected_row
		_controls_tab.refresh(focus_in_tabs)
		_sync_from_controls_tab()
	else:
		for i in _option_rows.size():
			var row_def: Dictionary = _current_rows[i]
			var row_node := _option_rows[i]
			var is_sel := (not focus_in_tabs) and (i == selected_row)
			if str(row_def["type"]) == "cycle":
				row_node.value_text = _value_label_for(str(row_def["id"]))
			row_node.selected = is_sel


func _value_label_for(row_id: String) -> String:
	match row_id:
		"screen_size":
			var label: Variant = ScreenMode.NAMES.find_key(_settings.aspect)
			return str(label) if label != null else "16:9"
		"fullscreen":
			return "ON" if _settings.fullscreen else "OFF"
		"scaling":
			return "FILL" if _settings.scaling == ScreenMode.Scaling.FILL else "SHARP"
		"scanlines":
			return "ON" if _settings.scanlines else "OFF"
		"fps_counter":
			return "ON" if _settings.fps_counter else "OFF"
		"hud_style":
			return "CLASSIC" if _settings.hud_style == UserSettings.HudStyle.CLASSIC else "PLUS"
		"doomsday_form":
			return "SUPER" if _settings.doomsday_form == UserSettings.DoomsdayForm.SUPER else "HYPER"
		"super_stars":
			return "ON" if _settings.super_stars else "OFF"
		"animation":
			return "CLASSIC" if _settings.animation == UserSettings.AnimationStyle.CLASSIC else "SMOOTH"
		"music_volume":
			return str(UserSettings.sanitize_volume(_settings.music_volume))
		"sfx_volume":
			return str(UserSettings.sanitize_volume(_settings.sfx_volume))
		_:
			return ""


func _switch_tab(delta: int) -> void:
	if _tabs.size() <= 1:
		return
	_in_touch_page = false
	capturing = false
	capture_ticks = 0
	selected_tab = posmod(selected_tab + delta, _tabs.size())
	selected_row = 0
	rebuild_tabs()


func _handle_horizontal(delta: int) -> bool:
	if _in_touch_page and _touch_page != null:
		var ok := _touch_page.handle_horizontal(delta)
		if ok:
			_refresh_values_and_selection()
		return ok
	if _controls_tab != null:
		var ok := _controls_tab.handle_horizontal()
		_sync_from_controls_tab()
		if ok:
			_refresh_values_and_selection()
		return ok
	if selected_row < 0 or selected_row >= _current_rows.size():
		return false
	var row_def: Dictionary = _current_rows[selected_row]
	if str(row_def["type"]) == "cycle":
		_cycle_option(str(row_def["id"]), delta)
		return true
	return false


func _activate_selected() -> bool:
	if _in_touch_page and _touch_page != null:
		return _touch_page.activate_selected()
	if _controls_tab != null:
		var ok := _controls_tab.activate_selected()
		_sync_from_controls_tab()
		_refresh_values_and_selection()
		return ok
	if selected_row < 0 or selected_row >= _current_rows.size():
		return false
	var row_def: Dictionary = _current_rows[selected_row]
	match str(row_def["type"]):
		"cycle":
			_cycle_option(str(row_def["id"]), 1)
			return true
		"back":
			_go_back()
			return true
	return false


func _cycle_option(row_id: String, delta: int) -> void:
	match row_id:
		"screen_size":
			var step := -1 if delta < 0 else 1
			var idx := ASPECT_CYCLE.find(_settings.aspect)
			if idx < 0:
				idx = 0
			_settings.aspect = ASPECT_CYCLE[posmod(idx + step, ASPECT_CYCLE.size())]
		"fullscreen":
			_settings.fullscreen = not _settings.fullscreen
		"scaling":
			_settings.scaling = (
				ScreenMode.Scaling.FILL
				if _settings.scaling == ScreenMode.Scaling.SHARP
				else ScreenMode.Scaling.SHARP
			)
		"scanlines":
			_settings.scanlines = not _settings.scanlines
		"fps_counter":
			_settings.fps_counter = not _settings.fps_counter
		"hud_style":
			_settings.hud_style = (
				UserSettings.HudStyle.CLASSIC
				if _settings.hud_style == UserSettings.HudStyle.PLUS
				else UserSettings.HudStyle.PLUS
			)
		"doomsday_form":
			_settings.doomsday_form = (
				UserSettings.DoomsdayForm.SUPER
				if _settings.doomsday_form == UserSettings.DoomsdayForm.HYPER
				else UserSettings.DoomsdayForm.HYPER
			)
		"super_stars":
			_settings.super_stars = not _settings.super_stars
		"animation":
			_settings.animation = (
				UserSettings.AnimationStyle.CLASSIC
				if _settings.animation == UserSettings.AnimationStyle.SMOOTH
				else UserSettings.AnimationStyle.SMOOTH
			)
		"music_volume":
			_settings.music_volume = _cycle_volume(_settings.music_volume, delta)
		"sfx_volume":
			_settings.sfx_volume = _cycle_volume(_settings.sfx_volume, delta)
		_:
			return
	_save_and_apply()
	if row_id == "screen_size":
		view_size = ScreenMode.size_of(_settings.aspect)
	_refresh_values_and_selection()


static func _cycle_volume(current: int, delta: int) -> int:
	var step := -1 if delta < 0 else 1
	var span := UserSettings.MAX_VOLUME - UserSettings.MIN_VOLUME + 1
	return posmod(
		UserSettings.sanitize_volume(current) - UserSettings.MIN_VOLUME + step,
		span
	) + UserSettings.MIN_VOLUME


func _save_and_apply() -> void:
	var path := config_path if config_path != "" else ScreenMode.config_path
	_settings.save_to(path)
	var win := get_window() if is_inside_tree() else null
	_settings.apply_all(win, PackedStringArray(), _is_mobile)


func _handle_pointer(pos: Vector2) -> bool:
	var hit_tab := _tab_bar.hit_test(pos)
	if hit_tab >= 0:
		focus_in_tabs = true
		if hit_tab != selected_tab or _in_touch_page:
			_in_touch_page = false
			selected_tab = hit_tab
			selected_row = 0
			rebuild_tabs()
		else:
			_refresh_values_and_selection()
		return true

	if _in_touch_page and _touch_page != null:
		var res := _touch_page.handle_pointer(pos)
		if bool(res["hit"]):
			focus_in_tabs = false
			selected_row = _touch_page.selected_row
			_refresh_values_and_selection()
			if bool(res["activated"]):
				return _touch_page.activate_selected()
			return true
		return false

	if _controls_tab != null:
		var res := _controls_tab.handle_pointer(pos)
		if bool(res["hit"]):
			focus_in_tabs = false
			_sync_from_controls_tab()
			_refresh_values_and_selection()
			if bool(res["activated"]):
				return _controls_tab.activate_selected()
			return true
		return false

	for i in _option_rows.size():
		var row_node := _option_rows[i]
		if row_node.left_arrow_hit_rect().has_point(pos):
			focus_in_tabs = false
			selected_row = i
			_cycle_option(str(_current_rows[i]["id"]), -1)
			return true
		if row_node.right_arrow_hit_rect().has_point(pos):
			focus_in_tabs = false
			selected_row = i
			_cycle_option(str(_current_rows[i]["id"]), 1)
			return true
		if row_node.row_hit_rect().has_point(pos):
			focus_in_tabs = false
			selected_row = i
			_refresh_values_and_selection()
			return _activate_selected()
	return false


func _go_back() -> void:
	MenuRoutes.request_main_menu_row(MainMenuScreen.ROW_ID_OPTIONS)
	scene_requested.emit(MenuRoutes.MAIN_MENU_SCENE)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(MenuRoutes.MAIN_MENU_SCENE)
