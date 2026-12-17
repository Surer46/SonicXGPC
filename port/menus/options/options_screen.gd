class_name OptionsScreen
extends Node2D
## Pantalla de opciones con pestañas, controles reasignables y ajustes guardados (A77).
##
## Usa únicamente los componentes comunes de port/engine/presentation/ui
## (MenuBackground, UiTabBar, UiOptionRow, UiText, UiStyle, UiInput),
## ScreenMode, UserSettings y MenuRoutes. Las pestañas y filas se definen como
## datos y solo se dibujan las opciones que ya funcionan.

signal scene_requested(scene_path: String)

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

## Medidas de referencia en 427x240 y 320x224 (recalculadas desde view_size).
const MARGIN_WIDE := 56
const MARGIN_CLASSIC := 20
const TAB_Y := 16
const LIST_START_Y := 50
const LIST_STEP_Y := 20
const CONTROLS_HEADER_Y := 38
const CONTROLS_START_Y := 54
const CONTROLS_STEP_Y := 16
const KEYBOARD_X_WIDE := 188
const KEYBOARD_X_CLASSIC := 104
const GAMEPAD_INSET_WIDE := 66
const GAMEPAD_INSET_CLASSIC := 98
const BACK_Y_WIDE := 190
const HEADER_BOTTOM_PAD := 4
const BACK_HEADER_GAP := 12
const RESET_BACK_GAP := 22

const CAPTURE_TIMEOUT_TICKS := 8 * 60
const TEXT_PRESS_KEY := "PRESS KEY"
const TEXT_PRESS_BUTTON := "PRESS BUTTON"
const COL_KEYBOARD := 0
const COL_GAMEPAD := 1

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			if _background != null:
				_background.view_size = value
			_apply_layout()

var auto_step: bool = true
var auto_change_scene: bool = true
var config_path: String = ""
var missing_assets: Array[String] = []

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
var _header_sprite: Sprite2D = null

## Definición de pestañas y filas activas (solo datos).
var _tabs: Array[Dictionary] = []
var _current_rows: Array[Dictionary] = []

## Nodos visuales de la pestaña actual.
var _option_rows: Array[UiOptionRow] = []
var _controls_header_kb: UiText = null
var _controls_header_gp: UiText = null
var _control_row_nodes: Array[Dictionary] = []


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
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else MenuRoutes.is_mobile_platform()
	_settings = p_settings if p_settings != null else UserSettings.active()
	config_path = p_config_path
	missing_assets.clear()

	selected_tab = 0
	focus_in_tabs = false
	selected_row = 0
	selected_column = COL_KEYBOARD
	capturing = false
	capture_ticks = 0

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
	if not _setup_done:
		return
	if _background != null:
		_background.step()
	if capturing:
		capture_ticks += 1
		if capture_ticks >= CAPTURE_TIMEOUT_TICKS:
			_cancel_capture()


func rebuild_tabs() -> void:
	_tabs = _build_tab_definitions()
	var labels: Array[String] = []
	for tab in _tabs:
		labels.append(str(tab["label"]))
	_tab_bar.set_tabs(labels)
	selected_tab = clampi(selected_tab, 0, maxi(_tabs.size() - 1, 0))
	_tab_bar.selected_index = selected_tab
	_rebuild_current_tab_content()
	_apply_layout()
	_refresh_values_and_selection()


func settings() -> UserSettings:
	return _settings


func tab_bar() -> UiTabBar:
	return _tab_bar


func background() -> MenuBackground:
	return _background


func header_sprite() -> Sprite2D:
	return _header_sprite


func visible_tab_ids() -> Array[String]:
	var ids: Array[String] = []
	for tab in _tabs:
		ids.append(str(tab["id"]))
	return ids


func visible_row_ids() -> Array[String]:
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
	for entry in _control_row_nodes:
		if str(entry["id"]) == slot_id:
			var t: UiText = entry["kb"] if column == COL_KEYBOARD else entry["gp"]
			return _text_hit_rect(t)
	return Rect2()


func control_action_hit_rect(row_id: String) -> Rect2:
	for entry in _control_row_nodes:
		if str(entry["id"]) == row_id and entry.has("action_text"):
			return _text_hit_rect(entry["action_text"] as UiText)
	return Rect2()


## Rectángulos de todos los textos visibles y el encabezado (para pruebas de encimado y bordes).
func all_visible_text_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _tab_bar != null:
		for r in _tab_bar.text_rects():
			out.append(r)
	if _current_tab_id() == "controls":
		for hdr in [_controls_header_kb, _controls_header_gp]:
			var hr := _text_rect(hdr)
			if hr.size != Vector2.ZERO:
				out.append(hr)
		for entry in _control_row_nodes:
			for key in ["label", "kb", "gp", "action_text"]:
				if entry.has(key):
					var r := _text_rect(entry[key] as UiText)
					if r.size != Vector2.ZERO:
						out.append(r)
	else:
		for row in _option_rows:
			for r in row.text_rects():
				out.append(r)
	if _header_sprite != null and _header_sprite.texture != null:
		out.append(Rect2(_header_sprite.position, _header_sprite.texture.get_size()))
	return out


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	if UiInput.is_emulated_mouse(event):
		return false

	if capturing:
		return _handle_capture_input(event)

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			return _handle_pointer(touch.position)
		return false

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
		_go_back()
		return true

	if focus_in_tabs:
		if UiInput.is_left(event):
			_switch_tab(-1)
			return true
		if UiInput.is_right(event):
			_switch_tab(1)
			return true
		if UiInput.is_down(event) or UiInput.is_accept(event):
			focus_in_tabs = false
			selected_row = 0
			_refresh_values_and_selection()
			return true
		if UiInput.is_up(event):
			focus_in_tabs = false
			selected_row = maxi(_current_rows.size() - 1, 0)
			_refresh_values_and_selection()
			return true
		return false

	if UiInput.is_up(event):
		if selected_row <= 0:
			focus_in_tabs = true
		else:
			selected_row -= 1
		_refresh_values_and_selection()
		return true
	if UiInput.is_down(event):
		if selected_row >= _current_rows.size() - 1:
			focus_in_tabs = true
		else:
			selected_row += 1
		_refresh_values_and_selection()
		return true
	if UiInput.is_left(event):
		return _handle_horizontal(-1)
	if UiInput.is_right(event):
		return _handle_horizontal(1)
	if UiInput.is_accept(event):
		return _activate_selected()
	return false


func _build_tab_definitions() -> Array[Dictionary]:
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
	video_rows.append({"id": "back", "label": "BACK", "type": "back"})

	var control_rows: Array[Dictionary] = []
	for slot_def in UserSettings.CONTROL_SLOTS:
		control_rows.append({
			"id": str(slot_def["id"]),
			"label": str(slot_def["label"]),
			"type": "bind",
		})
	control_rows.append({"id": "reset", "label": "RESET", "type": "reset"})
	control_rows.append({"id": "back", "label": "BACK", "type": "back"})

	var game_rows: Array[Dictionary] = [
		{"id": "animation", "label": "ANIMATION", "type": "cycle"},
		{"id": "back", "label": "BACK", "type": "back"},
	]

	return [
		{"id": "video", "label": "VIDEO", "rows": video_rows},
		{"id": "controls", "label": "CONTROLS", "rows": control_rows},
		{"id": "game", "label": "GAME", "rows": game_rows},
	]


func _current_tab_id() -> String:
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return ""
	return str(_tabs[selected_tab]["id"])


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_background = null
	_tab_bar = null
	_content_root = null
	_header_sprite = null
	_option_rows.clear()
	_control_row_nodes.clear()
	_controls_header_kb = null
	_controls_header_gp = null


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

	_header_sprite = Sprite2D.new()
	_header_sprite.name = "Header"
	_header_sprite.centered = false
	_header_sprite.texture = _load_texture(UiStyle.OPTIONS_HEADER_PATH)
	add_child(_header_sprite)


func _clear_content_nodes() -> void:
	if _content_root != null:
		for child in _content_root.get_children():
			_content_root.remove_child(child)
			child.free()
	_option_rows.clear()
	_control_row_nodes.clear()
	_controls_header_kb = null
	_controls_header_gp = null


func _rebuild_current_tab_content() -> void:
	_clear_content_nodes()
	_current_rows.clear()
	if selected_tab < 0 or selected_tab >= _tabs.size():
		return
	var rows_raw: Array = _tabs[selected_tab]["rows"]
	for r in rows_raw:
		_current_rows.append(r)

	if _current_tab_id() == "controls":
		_controls_header_kb = _make_ui_text("HeaderKeyboard", "KEYBOARD", UiText.Align.LEFT)
		_controls_header_gp = _make_ui_text("HeaderGamepad", "GAMEPAD", UiText.Align.LEFT)
		for i in _current_rows.size():
			var row_def: Dictionary = _current_rows[i]
			var row_id := str(row_def["id"])
			var rtype := str(row_def["type"])
			if rtype == "bind":
				var lbl := _make_ui_text("BindLabel_%s" % row_id, str(row_def["label"]), UiText.Align.LEFT)
				var kb := _make_ui_text("BindKb_%s" % row_id, "", UiText.Align.LEFT)
				var gp := _make_ui_text("BindGp_%s" % row_id, "", UiText.Align.LEFT)
				_control_row_nodes.append({
					"id": row_id,
					"type": rtype,
					"label": lbl,
					"kb": kb,
					"gp": gp,
				})
			else:
				var act := _make_ui_text("CtrlAction_%s" % row_id, str(row_def["label"]), UiText.Align.LEFT)
				_control_row_nodes.append({
					"id": row_id,
					"type": rtype,
					"action_text": act,
				})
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


func _make_ui_text(node_name: String, value: String, align_mode: UiText.Align) -> UiText:
	var t := UiText.new()
	t.name = node_name
	t.text = value
	t.align = align_mode
	_content_root.add_child(t)
	return t


func _width_factor() -> float:
	return clampf(float(view_size.x - VIEW_CLASSIC.x) / float(VIEW_WIDE.x - VIEW_CLASSIC.x), 0.0, 1.0)


func _margin_x() -> int:
	return roundi(lerpf(float(MARGIN_CLASSIC), float(MARGIN_WIDE), _width_factor()))


func _keyboard_x() -> int:
	return roundi(lerpf(float(KEYBOARD_X_CLASSIC), float(KEYBOARD_X_WIDE), _width_factor()))


func _gamepad_x() -> int:
	var inset := roundi(lerpf(float(GAMEPAD_INSET_CLASSIC), float(GAMEPAD_INSET_WIDE), _width_factor()))
	return (view_size.x - _margin_x()) - inset


func _header_top_y() -> int:
	var h := int(_header_sprite.texture.get_height()) if _header_sprite != null and _header_sprite.texture != null else 16
	return view_size.y - h - HEADER_BOTTOM_PAD


func _back_y() -> int:
	return mini(BACK_Y_WIDE, _header_top_y() - BACK_HEADER_GAP)


func _apply_layout() -> void:
	if not _setup_done:
		return
	var margin := _margin_x()
	var right_x := view_size.x - margin
	var back_y := _back_y()

	if _header_sprite != null and _header_sprite.texture != null:
		var tex_size := _header_sprite.texture.get_size()
		@warning_ignore("integer_division")
		var hx := int((view_size.x - int(tex_size.x)) / 2)
		_header_sprite.position = Vector2(hx, _header_top_y())

	if _tab_bar != null:
		_tab_bar.layout(view_size.x, margin, TAB_Y)

	if _current_tab_id() == "controls":
		var kb_x := _keyboard_x()
		var gp_x := _gamepad_x()
		if _controls_header_kb != null:
			_controls_header_kb.position = Vector2(kb_x, CONTROLS_HEADER_Y)
		if _controls_header_gp != null:
			_controls_header_gp.position = Vector2(gp_x, CONTROLS_HEADER_Y)
		var bind_idx := 0
		for entry in _control_row_nodes:
			var rtype := str(entry["type"])
			if rtype == "bind":
				var y := CONTROLS_START_Y + bind_idx * CONTROLS_STEP_Y
				(entry["label"] as UiText).position = Vector2(margin, y)
				(entry["kb"] as UiText).position = Vector2(kb_x, y)
				(entry["gp"] as UiText).position = Vector2(gp_x, y)
				bind_idx += 1
			elif rtype == "reset":
				(entry["action_text"] as UiText).position = Vector2(kb_x, back_y - RESET_BACK_GAP)
			else:
				(entry["action_text"] as UiText).position = Vector2(margin, back_y)
	else:
		var opt_idx := 0
		for i in _option_rows.size():
			var row_def: Dictionary = _current_rows[i]
			var y := back_y if str(row_def["type"]) == "back" else LIST_START_Y + opt_idx * LIST_STEP_Y
			if str(row_def["type"]) != "back":
				opt_idx += 1
			_option_rows[i].layout(margin, right_x, y)


func _refresh_values_and_selection() -> void:
	if _tab_bar != null:
		_tab_bar.selected_index = selected_tab

	if _current_tab_id() == "controls":
		for i in _control_row_nodes.size():
			var entry: Dictionary = _control_row_nodes[i]
			var is_sel := (not focus_in_tabs) and (i == selected_row)
			var rtype := str(entry["type"])
			if rtype == "bind":
				var slot_id := str(entry["id"])
				var lbl: UiText = entry["label"]
				var kb: UiText = entry["kb"]
				var gp: UiText = entry["gp"]
				lbl.selected = is_sel
				var cap_kb := is_sel and capturing and selected_column == COL_KEYBOARD
				var cap_gp := is_sel and capturing and selected_column == COL_GAMEPAD
				kb.text = TEXT_PRESS_KEY if cap_kb else UserSettings.key_display_name(int(_settings.key_bindings.get(slot_id, KEY_NONE)))
				gp.text = TEXT_PRESS_BUTTON if cap_gp else UserSettings.joy_display_name(int(_settings.joy_bindings.get(slot_id, JOY_BUTTON_INVALID)))
				kb.selected = is_sel and selected_column == COL_KEYBOARD
				gp.selected = is_sel and selected_column == COL_GAMEPAD
			else:
				(entry["action_text"] as UiText).selected = is_sel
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
			return "4:3" if _settings.aspect == ScreenMode.Aspect.ASPECT_4_3 else "16:9"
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
		"animation":
			return "CLASSIC" if _settings.animation == UserSettings.AnimationStyle.CLASSIC else "SMOOTH"
		_:
			return ""


func _switch_tab(delta: int) -> void:
	if _tabs.size() <= 1:
		return
	capturing = false
	capture_ticks = 0
	selected_tab = posmod(selected_tab + delta, _tabs.size())
	selected_row = 0
	_rebuild_current_tab_content()
	_apply_layout()
	_refresh_values_and_selection()


func _handle_horizontal(delta: int) -> bool:
	if selected_row < 0 or selected_row >= _current_rows.size():
		return false
	var row_def: Dictionary = _current_rows[selected_row]
	var rtype := str(row_def["type"])
	if rtype == "cycle":
		_cycle_option(str(row_def["id"]), delta)
		return true
	if rtype == "bind":
		selected_column = COL_GAMEPAD if selected_column == COL_KEYBOARD else COL_KEYBOARD
		_refresh_values_and_selection()
		return true
	return false


func _activate_selected() -> bool:
	if selected_row < 0 or selected_row >= _current_rows.size():
		return false
	var row_def: Dictionary = _current_rows[selected_row]
	var rtype := str(row_def["type"])
	match rtype:
		"cycle":
			_cycle_option(str(row_def["id"]), 1)
			return true
		"bind":
			capturing = true
			capture_ticks = 0
			_refresh_values_and_selection()
			return true
		"reset":
			_settings.reset_controls()
			_save_and_apply()
			_refresh_values_and_selection()
			return true
		"back":
			_go_back()
			return true
	return false


func _cycle_option(row_id: String, _delta: int) -> void:
	match row_id:
		"screen_size":
			_settings.aspect = (
				ScreenMode.Aspect.ASPECT_4_3
				if _settings.aspect == ScreenMode.Aspect.ASPECT_16_9
				else ScreenMode.Aspect.ASPECT_16_9
			)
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
		"animation":
			_settings.animation = (
				UserSettings.AnimationStyle.CLASSIC
				if _settings.animation == UserSettings.AnimationStyle.SMOOTH
				else UserSettings.AnimationStyle.SMOOTH
			)
		_:
			return
	_save_and_apply()
	if row_id == "screen_size":
		view_size = ScreenMode.size_of(_settings.aspect)
	_refresh_values_and_selection()


func _save_and_apply() -> void:
	var path := config_path if config_path != "" else ScreenMode.config_path
	_settings.save_to(path)
	var win := get_window() if is_inside_tree() else null
	_settings.apply_all(win, PackedStringArray(), _is_mobile)


func _handle_capture_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return false
		var code := int(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
		if code == KEY_ESCAPE:
			_cancel_capture()
			return true
		if selected_column == COL_KEYBOARD and code > 0:
			var slot_id := str(_current_rows[selected_row]["id"])
			if _settings.rebind_key(slot_id, code):
				capturing = false
				capture_ticks = 0
				_save_and_apply()
				_refresh_values_and_selection()
				return true
		return true

	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return false
		if selected_column == COL_GAMEPAD:
			var slot_id := str(_current_rows[selected_row]["id"])
			if _settings.rebind_joy(slot_id, int(jb.button_index)):
				capturing = false
				capture_ticks = 0
				_save_and_apply()
				_refresh_values_and_selection()
				return true
		return true

	return false


func _cancel_capture() -> void:
	capturing = false
	capture_ticks = 0
	_refresh_values_and_selection()


func _handle_pointer(pos: Vector2) -> bool:
	var hit_tab := _tab_bar.hit_test(pos)
	if hit_tab >= 0:
		focus_in_tabs = true
		if hit_tab != selected_tab:
			selected_tab = hit_tab
			selected_row = 0
			_rebuild_current_tab_content()
			_apply_layout()
		_refresh_values_and_selection()
		return true

	if _current_tab_id() == "controls":
		for i in _control_row_nodes.size():
			var entry: Dictionary = _control_row_nodes[i]
			var rtype := str(entry["type"])
			if rtype == "bind":
				if _text_hit_rect(entry["kb"] as UiText).has_point(pos):
					focus_in_tabs = false
					selected_row = i
					selected_column = COL_KEYBOARD
					capturing = true
					capture_ticks = 0
					_refresh_values_and_selection()
					return true
				if _text_hit_rect(entry["gp"] as UiText).has_point(pos):
					focus_in_tabs = false
					selected_row = i
					selected_column = COL_GAMEPAD
					capturing = true
					capture_ticks = 0
					_refresh_values_and_selection()
					return true
			else:
				if _text_hit_rect(entry["action_text"] as UiText).has_point(pos):
					focus_in_tabs = false
					selected_row = i
					_refresh_values_and_selection()
					return _activate_selected()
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
	MenuRoutes.request_title_menu(TitleScreen.ROW_ID_OPTIONS)
	scene_requested.emit(MenuRoutes.TITLE_SCENE)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(MenuRoutes.TITLE_SCENE)


func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)


func _text_hit_rect(t: UiText) -> Rect2:
	var r := _text_rect(t)
	if r.size == Vector2.ZERO:
		return Rect2()
	return Rect2(r.position.x - 4, r.position.y - 4, r.size.x + 8, r.size.y + 8)


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("OptionsScreen: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
