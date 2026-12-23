class_name OptionsControlsTab
extends Node2D
## Pestaña CONTROLS clásica (A77 / A78) y reglas de qué controles se enseñan,
## comunes a OPTIONS (clásica y táctil) y a las opciones de la pausa (A217).
##
## Gestiona la tabla de reasignación de teclado y mando (con iconos de
## port/assets/ui/tactil/mando/ según marca del mando), la captura de tecla o
## botón (con cancelación por Esc, timeout de 8 s o toque fuera de la celda) y
## el acceso condicional a MOVE HUD. En móvil no hay columna de teclado.

signal settings_changed
signal move_hud_requested
signal back_requested

enum GamepadBrand { XBOX, PLAYSTATION, NINTENDO }

const MANDO_DIR := "res://assets/ui/tactil/mando/"
const CONTROLS_HEADER_Y := 48
const CONTROLS_START_Y := 64
const CONTROLS_STEP_Y := 21
const ICON_SIZE := 20
const RESET_BACK_GAP := 16
const HUD_RESET_GAP := 16
const LABEL_MOVE_HUD := "MOVE HUD"
const CAPTURE_TIMEOUT_TICKS := 8 * 60
const TEXT_PRESS_KEY := "PRESS KEY"
const TEXT_PRESS_BUTTON := "PRESS BUTTON"
const COL_KEYBOARD := 0
const COL_GAMEPAD := 1

## Sobrescritura de nombre de mando para pruebas (String o null).
static var joy_name_override: Variant = null
## Fila INTERFACE (A221): solo en móvil con mando, la primera de la pestaña.
const ROW_INTERFACE := "interface"
const LABEL_INTERFACE := "INTERFACE"
const WIDEST_INTERFACE := "CLASSIC"
const VALUE_GAP := 8

var _keyboard := true
var selected_row: int = 0
var selected_column: int = COL_KEYBOARD
var capturing: bool = false
var capture_ticks: int = 0
var scroll_offset: int = 0

var _settings: UserSettings = null
var _rows: Array[Dictionary] = []
var _header_kb: UiText = null
var _header_gp: UiText = null
var _row_nodes: Array[Dictionary] = []
var _icon_cache: Dictionary = {}
var _last_brand: GamepadBrand = GamepadBrand.XBOX
var _has_layout := false
var _scroll_active := false
var _visible_count: int = 0
var _last_margin: int = 0
var _last_kb_x: int = 0
var _last_gp_x: int = 0
var _last_back_y: int = 0
var _last_touch_rects: Array[Rect2] = []
var _last_view_width: int = 0
var _last_pad: int = 2
var _last_max_bottom_y: int = -1


static func detect_brand(joy_name: String = "") -> GamepadBrand:
	var name_str := joy_name
	if name_str == "" and typeof(joy_name_override) == TYPE_STRING:
		name_str = str(joy_name_override)
	return int(GamepadIcons.detect_brand(name_str)) as GamepadBrand


## Ruta del icono del botón según posición física y marca del mando.
## En Nintendo, A/B y X/Y están invertidos respecto a Xbox (posición física).
static func icon_path_for_button(button_index: int, brand: GamepadBrand) -> String:
	return GamepadIcons.icon_path_for_button(button_index, int(brand) as GamepadIcons.Brand)


static func has_gamepad() -> bool:
	return TouchAvailability.has_gamepad()


## Antepone la fila INTERFACE a las filas táctiles de la pestaña CONTROLS.
static func with_interface_row(
	rows: Array[Dictionary], page: String, settings: UserSettings
) -> Array[Dictionary]:
	if page == "controls" and TouchAvailability.has_interface_option():
		rows.push_front({
			"id": ROW_INTERFACE, "label": LABEL_INTERFACE, "type": "arrows",
			"value": OptionValues.label(settings, ROW_INTERFACE), "widest": WIDEST_INTERFACE,
		})
	return rows


## En móvil el teclado no se configura.
static func show_keyboard(mobile: bool) -> bool:
	return not mobile


## La vista táctil solo enseña la tabla del mando si hay uno conectado; la
## clásica la enseña siempre.
static func show_gamepad_table(touch_view: bool) -> bool:
	return has_gamepad() if touch_view else true


## RESET de la tabla del mando: las teclas guardadas no cambian.
static func reset_gamepad(settings: UserSettings) -> void:
	var keys := settings.key_bindings.duplicate()
	settings.reset_controls()
	settings.key_bindings = keys


static func build_row_definitions(
	include_move_hud: bool, include_back: bool = true, include_table: bool = true
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if TouchAvailability.has_interface_option():
		rows.append({"id": ROW_INTERFACE, "label": LABEL_INTERFACE, "type": "value"})
	if include_table:
		for slot_def in UserSettings.CONTROL_SLOTS:
			rows.append({
				"id": str(slot_def["id"]),
				"label": str(slot_def["label"]),
				"type": "bind",
			})
	if include_move_hud:
		rows.append({"id": "move_hud", "label": LABEL_MOVE_HUD, "type": "move_hud"})
	if include_table:
		rows.append({"id": "reset", "label": "RESET", "type": "reset"})
	if include_back:
		rows.append({"id": "back", "label": "BACK", "type": "back"})
	return rows


func setup(p_settings: UserSettings, p_rows: Array[Dictionary], keyboard := true) -> void:
	_settings = p_settings
	_keyboard = keyboard
	if not _keyboard:
		selected_column = COL_GAMEPAD
	_rows = p_rows.duplicate()
	_clear_nodes()
	_build_nodes()
	scroll_offset = 0
	_has_layout = false
	_scroll_active = false
	selected_row = clampi(selected_row, 0, maxi(_rows.size() - 1, 0))


func row_count() -> int:
	return _rows.size()


func row_ids() -> Array[String]:
	var out: Array[String] = []
	for r in _rows:
		out.append(str(r["id"]))
	return out


func step() -> void:
	if capturing:
		capture_ticks += 1
		if capture_ticks >= CAPTURE_TIMEOUT_TICKS:
			cancel_capture()


func layout(
	margin: int,
	kb_x: int,
	gp_x: int,
	back_y: int,
	touch_rects: Array[Rect2] = [],
	view_width: int = 0,
	pad: int = 2,
	max_bottom_y: int = -1
) -> void:
	_has_layout = true
	_last_margin = margin
	_last_kb_x = kb_x
	_last_gp_x = gp_x
	_last_back_y = back_y
	_last_touch_rects = touch_rects
	_last_view_width = view_width
	_last_pad = pad
	_last_max_bottom_y = max_bottom_y

	if _header_kb != null:
		_header_kb.position = Vector2(kb_x, CONTROLS_HEADER_Y)
	if _header_gp != null:
		_header_gp.position = Vector2(gp_x, CONTROLS_HEADER_Y)

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	@warning_ignore("integer_division")
	var icon_dy := (text_h - ICON_SIZE) / 2
	var gp_header_w := UiText.text_width("GAMEPAD")
	@warning_ignore("integer_division")
	var icon_x := gp_x + (gp_header_w - ICON_SIZE) / 2
	var eff_view_w := view_width if view_width > 0 else gp_x + gp_header_w + margin

	var has_hud := false
	var bind_count := 0
	for entry in _row_nodes:
		var rtype := str(entry["type"])
		if rtype == "move_hud":
			has_hud = true
		elif rtype == "bind":
			bind_count += 1
	var head := _layout_head(margin, kb_x, touch_rects, eff_view_w, pad)

	var action_y := back_y - RESET_BACK_GAP
	var reset_x := kb_x
	if has_hud:
		reset_x = maxi(kb_x, margin + UiText.text_width(LABEL_MOVE_HUD) + HUD_RESET_GAP)

	var bottom_pad := maxi(text_h, icon_dy + ICON_SIZE)
	var step_y := CONTROLS_STEP_Y
	if bind_count > 1:
		var max_bottom := action_y - 2
		if CONTROLS_START_Y + (bind_count - 1) * step_y + bottom_pad > max_bottom:
			@warning_ignore("integer_division")
			step_y = maxi(text_h + 2, (max_bottom - bottom_pad - CONTROLS_START_Y) / (bind_count - 1))

	var needs_scroll := false
	if not touch_rects.is_empty() or max_bottom_y >= 0:
		if bind_count > 1 and step_y < ICON_SIZE:
			needs_scroll = true
		var check_bind_idx := 0
		if not needs_scroll:
			for entry in _row_nodes:
				var rtype := str(entry["type"])
				var y := CONTROLS_START_Y + check_bind_idx * step_y
				var y_top := float(y) + position.y
				var y_bottom := float(y + text_h) + position.y
				var row_left := margin
				var row_right := gp_x + gp_header_w
				if not touch_rects.is_empty():
					var band := MenuTouchFit.touch_safe_x_for_band(y_top, y_bottom, margin, eff_view_w - margin, touch_rects, eff_view_w, pad)
					row_left = band.x
					row_right = band.y
				var x_left := row_left
				var x_right := gp_x + gp_header_w
				if rtype == "bind":
					y_top = float(y + mini(0, icon_dy)) + position.y
					y_bottom = float(y + bottom_pad) + position.y
					var slot_id := str(entry["id"])
					var joy_btn := int(_settings.joy_bindings.get(slot_id, JOY_BUTTON_INVALID)) if _settings != null else JOY_BUTTON_INVALID
					var has_icon := icon_path_for_button(joy_btn, _last_brand) != ""
					var bind_right := icon_x + ICON_SIZE if has_icon else gp_x + UiText.text_width(UserSettings.joy_display_name(joy_btn))
					if not touch_rects.is_empty():
						var b_band := MenuTouchFit.touch_safe_x_for_band(y_top, y_bottom, margin, eff_view_w - margin, touch_rects, eff_view_w, pad)
						x_left = b_band.x
						if bind_right > b_band.y or x_left + UiText.text_width(str(entry["id"])) + 4 > kb_x:
							needs_scroll = true
							break
					check_bind_idx += 1
				elif rtype == "value":
					continue
				elif rtype == "move_hud":
					y = action_y
					y_top = float(y) + position.y
					y_bottom = float(y + text_h) + position.y
					if not touch_rects.is_empty():
						var t_band := MenuTouchFit.touch_safe_x_for_band(y_top, y_bottom, margin, eff_view_w - margin, touch_rects, eff_view_w, pad)
						x_left = t_band.x
						row_right = t_band.y
					var r_x := maxi(kb_x, x_left + UiText.text_width(LABEL_MOVE_HUD) + HUD_RESET_GAP)
					x_right = r_x + UiText.text_width("RESET")
					if x_right > row_right:
						needs_scroll = true
						break
				elif rtype == "reset":
					y = action_y
					y_top = float(y) + position.y
					y_bottom = float(y + text_h) + position.y
					var rs_left := margin
					if not touch_rects.is_empty():
						var rs_band := MenuTouchFit.touch_safe_x_for_band(y_top, y_bottom, margin, eff_view_w - margin, touch_rects, eff_view_w, pad)
						rs_left = rs_band.x
						row_right = rs_band.y
					var base_x := maxi(kb_x, rs_left + UiText.text_width(LABEL_MOVE_HUD) + HUD_RESET_GAP) if has_hud else kb_x
					x_left = base_x
					x_right = base_x + UiText.text_width("RESET")
					if x_right > row_right:
						needs_scroll = true
						break
				else:
					y = back_y
					y_top = float(y) + position.y
					y_bottom = float(y + text_h) + position.y
					if not touch_rects.is_empty():
						var bk_band := MenuTouchFit.touch_safe_x_for_band(y_top, y_bottom, margin, eff_view_w - margin, touch_rects, eff_view_w, pad)
						x_left = bk_band.x
						row_right = bk_band.y
					x_right = x_left + UiText.text_width("BACK")
					if x_right > row_right:
						needs_scroll = true
						break
				if max_bottom_y >= 0 and y_bottom > float(max_bottom_y):
					needs_scroll = true
					break

	_scroll_active = needs_scroll
	if needs_scroll:
		var limit_y := max_bottom_y if max_bottom_y >= 0 else back_y + text_h
		if not touch_rects.is_empty():
			var safe_top := MenuTouchFit.touch_safe_top(limit_y + 1000, touch_rects, pad)
			limit_y = mini(limit_y, safe_top) if max_bottom_y >= 0 else safe_top
		var local_limit := limit_y - int(roundf(position.y))
		var scroll_step := CONTROLS_STEP_Y
		var avail := local_limit - CONTROLS_START_Y - bottom_pad
		var max_vis := 1
		if avail >= 0:
			@warning_ignore("integer_division")
			max_vis = 1 + avail / scroll_step
		var win := MenuTouchFit.compute_scroll_window(
			_row_nodes.size() - head, maxi(selected_row - head, 0), maxi(scroll_offset - head, 0), max_vis
		)
		scroll_offset = win.x + head
		_visible_count = win.y
		for i in range(head, _row_nodes.size()):
			var entry: Dictionary = _row_nodes[i]
			var vis := i >= scroll_offset and i < scroll_offset + win.y
			_set_entry_visible(entry, vis)
			if not vis:
				continue
			var y := CONTROLS_START_Y + (i - scroll_offset) * scroll_step
			var rtype := str(entry["type"])
			var y0 := y + (mini(0, icon_dy) if rtype == "bind" else 0)
			var y1 := y + (bottom_pad if rtype == "bind" else text_h)
			var lx := _left_x(y0, y1, margin, touch_rects, eff_view_w, pad)
			if rtype == "bind":
				(entry["label"] as UiText).position = Vector2(lx, y)
				(entry["kb"] as UiText).position = Vector2(kb_x, y)
				(entry["gp"] as UiText).position = Vector2(gp_x, y)
				(entry["gp_icon"] as Sprite2D).position = Vector2(icon_x, y + icon_dy)
			else:
				(entry["action_text"] as UiText).position = Vector2(lx, y)
	else:
		scroll_offset = 0
		_visible_count = _row_nodes.size()
		var bind_idx := 0
		for entry in _row_nodes:
			_set_entry_visible(entry, true)
			var rtype := str(entry["type"])
			if rtype == "bind":
				var y := CONTROLS_START_Y + bind_idx * step_y
				var lx := _left_x(y + mini(0, icon_dy), y + bottom_pad, margin, touch_rects, eff_view_w, pad)
				(entry["label"] as UiText).position = Vector2(lx, y)
				(entry["kb"] as UiText).position = Vector2(kb_x, y)
				(entry["gp"] as UiText).position = Vector2(gp_x, y)
				(entry["gp_icon"] as Sprite2D).position = Vector2(icon_x, y + icon_dy)
				bind_idx += 1
			elif rtype == "value":
				continue
			elif rtype == "move_hud":
				var lx := _left_x(action_y, action_y + text_h, margin, touch_rects, eff_view_w, pad)
				(entry["action_text"] as UiText).position = Vector2(lx, action_y)
			elif rtype == "reset":
				var lx := _left_x(action_y, action_y + text_h, margin, touch_rects, eff_view_w, pad)
				var rx := maxi(kb_x, lx + UiText.text_width(LABEL_MOVE_HUD) + HUD_RESET_GAP) if has_hud else reset_x
				(entry["action_text"] as UiText).position = Vector2(rx, action_y)
			else:
				var lx := _left_x(back_y, back_y + text_h, margin, touch_rects, eff_view_w, pad)
				(entry["action_text"] as UiText).position = Vector2(lx, back_y)


## Las filas de valor (INTERFACE, solo en móvil) van primero, en la línea de la
## cabecera, que a la izquierda está libre: no quitan sitio a la tabla. Devuelve
## cuántas son.
func _layout_head(
	margin: int, value_x: int, touch_rects: Array[Rect2], view_w: int, pad: int
) -> int:
	var head := 0
	while head < _row_nodes.size() and str(_row_nodes[head]["type"]) == "value":
		_set_entry_visible(_row_nodes[head], true)
		var bottom := CONTROLS_HEADER_Y + UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		var label_x := _left_x(CONTROLS_HEADER_Y, bottom, margin, touch_rects, view_w, pad)
		_place_value(_row_nodes[head], label_x, value_x, CONTROLS_HEADER_Y)
		head += 1
	return head


## Margen izquierdo de la franja local [y0, y1] que dejan libre los táctiles.
func _left_x(
	y0: int, y1: int, margin: int, touch_rects: Array[Rect2], view_w: int, pad: int
) -> int:
	if touch_rects.is_empty():
		return margin
	return int(MenuTouchFit.touch_safe_x_for_band(
		float(y0) + position.y, float(y1) + position.y,
		margin, view_w - margin, touch_rects, view_w, pad
	).x)


func _place_value(entry: Dictionary, lx: int, min_value_x: int, y: int) -> void:
	var label: UiText = entry["label"]
	label.position = Vector2(lx, y)
	var value_x := maxi(min_value_x, lx + UiText.text_width(label.text) + VALUE_GAP)
	(entry["value"] as UiText).position = Vector2(value_x, y)


func _set_entry_visible(entry: Dictionary, vis: bool) -> void:
	entry["visible"] = vis
	var rtype := str(entry["type"])
	if rtype == "value":
		(entry["label"] as UiText).visible = vis
		(entry["value"] as UiText).visible = vis
	elif rtype == "bind":
		(entry["label"] as UiText).visible = vis
		(entry["kb"] as UiText).visible = vis and _keyboard
		if not vis:
			(entry["gp"] as UiText).visible = false
			(entry["gp_icon"] as Sprite2D).visible = false
	else:
		(entry["action_text"] as UiText).visible = vis


func refresh(focus_in_tabs: bool) -> void:
	if _has_layout and _scroll_active:
		var sel := clampi(selected_row, 0, maxi(_row_nodes.size() - 1, 0))
		if sel < scroll_offset or sel >= scroll_offset + _visible_count:
			layout(
				_last_margin,
				_last_kb_x,
				_last_gp_x,
				_last_back_y,
				_last_touch_rects,
				_last_view_width,
				_last_pad,
				_last_max_bottom_y
			)
	_last_brand = detect_brand()
	for i in _row_nodes.size():
		var entry: Dictionary = _row_nodes[i]
		var entry_vis := bool(entry.get("visible", true))
		var is_sel := (not focus_in_tabs) and (i == selected_row)
		var rtype := str(entry["type"])
		if rtype == "bind":
			var slot_id := str(entry["id"])
			var lbl: UiText = entry["label"]
			var kb: UiText = entry["kb"]
			var gp: UiText = entry["gp"]
			var gp_icon: Sprite2D = entry["gp_icon"]
			lbl.visible = entry_vis
			kb.visible = entry_vis and _keyboard
			if not entry_vis:
				gp.visible = false
				gp_icon.visible = false
				continue
			lbl.selected = is_sel
			var cap_kb := is_sel and capturing and selected_column == COL_KEYBOARD
			var cap_gp := is_sel and capturing and selected_column == COL_GAMEPAD
			kb.text = TEXT_PRESS_KEY if cap_kb else UserSettings.key_display_name(int(_settings.key_bindings.get(slot_id, KEY_NONE)))
			kb.selected = is_sel and selected_column == COL_KEYBOARD

			var joy_btn := int(_settings.joy_bindings.get(slot_id, JOY_BUTTON_INVALID))
			var icon_path := "" if cap_gp else icon_path_for_button(joy_btn, _last_brand)
			var icon_tex := _load_icon(icon_path) if icon_path != "" else null
			if icon_tex != null:
				gp_icon.texture = icon_tex
				gp_icon.visible = true
				gp_icon.modulate = Color.WHITE if (is_sel and selected_column == COL_GAMEPAD) else Color(0.85, 0.85, 0.9, 1.0)
				gp.text = ""
				gp.visible = false
			else:
				gp_icon.texture = null
				gp_icon.visible = false
				gp.visible = true
				gp.text = TEXT_PRESS_BUTTON if cap_gp else UserSettings.joy_display_name(joy_btn)
				gp.selected = is_sel and selected_column == COL_GAMEPAD
		elif rtype == "value":
			var name_text: UiText = entry["label"]
			var value_text: UiText = entry["value"]
			name_text.visible = entry_vis
			value_text.visible = entry_vis
			value_text.text = OptionValues.label(_settings, str(entry["id"]))
			name_text.selected = is_sel
			value_text.selected = is_sel
		else:
			var act: UiText = entry["action_text"]
			act.visible = entry_vis
			act.selected = is_sel


func handle_horizontal() -> bool:
	if selected_row < 0 or selected_row >= _rows.size():
		return false
	if str(_rows[selected_row]["type"]) == "bind" and _keyboard:
		selected_column = COL_GAMEPAD if selected_column == COL_KEYBOARD else COL_KEYBOARD
		return true
	return false


func activate_selected() -> bool:
	if selected_row < 0 or selected_row >= _rows.size():
		return false
	var rtype := str(_rows[selected_row]["type"])
	match rtype:
		"bind":
			capturing = true
			capture_ticks = 0
			return true
		"move_hud":
			move_hud_requested.emit()
			return true
		"reset":
			if _keyboard:
				_settings.reset_controls()
			else:
				reset_gamepad(_settings)
			settings_changed.emit()
			return true
		"back":
			back_requested.emit()
			return true
	return false


func cancel_capture() -> void:
	capturing = false
	capture_ticks = 0


func handle_capture_input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch.device != InputEvent.DEVICE_ID_EMULATION:
			if not _is_point_in_capturing_cell(touch.position):
				cancel_capture()
			return true
		return false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not UiInput.is_emulated_mouse(event):
			if not _is_point_in_capturing_cell(mb.position):
				cancel_capture()
			return true
		return false

	if event is InputEventKey:
		var k := event as InputEventKey
		# Un botón del aparato no se asigna: la captura sigue esperando.
		if not k.pressed or k.echo or UiInput.is_system_button(k):
			return false
		var code := int(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
		if code == KEY_ESCAPE:
			cancel_capture()
			return true
		if selected_column == COL_KEYBOARD and code > 0:
			var slot_id := str(_rows[selected_row]["id"])
			if _settings.rebind_key(slot_id, code):
				capturing = false
				capture_ticks = 0
				settings_changed.emit()
				return true
		return true

	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return false
		if selected_column == COL_GAMEPAD:
			var slot_id := str(_rows[selected_row]["id"])
			if _settings.rebind_joy(slot_id, int(jb.button_index)):
				capturing = false
				capture_ticks = 0
				settings_changed.emit()
				return true
		return true

	return false


## Devuelve {"hit": bool, "activated": bool} para que OptionsScreen refresque foco.
func handle_pointer(pos: Vector2) -> Dictionary:
	for i in _row_nodes.size():
		var entry: Dictionary = _row_nodes[i]
		if not bool(entry.get("visible", true)):
			continue
		var rtype := str(entry["type"])
		if rtype == "bind":
			if _text_hit_rect(entry["kb"] as UiText).has_point(pos):
				selected_row = i
				selected_column = COL_KEYBOARD
				capturing = true
				capture_ticks = 0
				return {"hit": true, "activated": false}
			if _gamepad_cell_hit_rect(entry).has_point(pos):
				selected_row = i
				selected_column = COL_GAMEPAD
				capturing = true
				capture_ticks = 0
				return {"hit": true, "activated": false}
		elif rtype == "value":
			if _text_hit_rect(entry["label"] as UiText).has_point(pos) \
					or _text_hit_rect(entry["value"] as UiText).has_point(pos):
				selected_row = i
				return {"hit": true, "activated": true}
		else:
			if _text_hit_rect(entry["action_text"] as UiText).has_point(pos):
				selected_row = i
				return {"hit": true, "activated": true}
	return {"hit": false, "activated": false}


func cell_hit_rect(slot_id: String, column: int) -> Rect2:
	for entry in _row_nodes:
		if str(entry["id"]) == slot_id and str(entry["type"]) == "bind":
			if column == COL_KEYBOARD:
				return _text_hit_rect(entry["kb"] as UiText)
			return _gamepad_cell_hit_rect(entry)
	return Rect2()


func action_hit_rect(row_id: String) -> Rect2:
	for entry in _row_nodes:
		if str(entry["id"]) == row_id and entry.has("action_text"):
			return _text_hit_rect(entry["action_text"] as UiText)
	return Rect2()


func gamepad_icon_sprite(slot_id: String) -> Sprite2D:
	for entry in _row_nodes:
		if str(entry["id"]) == slot_id and entry.has("gp_icon"):
			return entry["gp_icon"] as Sprite2D
	return null


func gamepad_text_node(slot_id: String) -> UiText:
	for entry in _row_nodes:
		if str(entry["id"]) == slot_id and entry.has("gp"):
			return entry["gp"] as UiText
	return null


func visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for hdr in [_header_kb, _header_gp]:
		var hr := _text_rect(hdr)
		if hr.size != Vector2.ZERO:
			out.append(hr)
	for entry in _row_nodes:
		if not bool(entry.get("visible", true)):
			continue
		for key in ["label", "kb", "gp", "value", "action_text"]:
			if entry.has(key):
				var r := _text_rect(entry[key] as UiText)
				if r.size != Vector2.ZERO:
					out.append(r)
		if entry.has("gp_icon"):
			var sp := entry["gp_icon"] as Sprite2D
			if sp != null and sp.visible and sp.texture != null:
				out.append(Rect2(sp.position, sp.texture.get_size()))
	return out


func _is_point_in_capturing_cell(pos: Vector2) -> bool:
	if selected_row < 0 or selected_row >= _row_nodes.size():
		return false
	var entry: Dictionary = _row_nodes[selected_row]
	if str(entry["type"]) != "bind":
		return false
	if selected_column == COL_KEYBOARD:
		return _text_hit_rect(entry["kb"] as UiText).has_point(pos)
	return _gamepad_cell_hit_rect(entry).has_point(pos)


func _clear_nodes() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_header_kb = null
	_header_gp = null
	_row_nodes.clear()


func _build_nodes() -> void:
	_header_kb = _make_ui_text("HeaderKeyboard", "KEYBOARD", UiText.Align.LEFT)
	_header_gp = _make_ui_text("HeaderGamepad", "GAMEPAD", UiText.Align.LEFT)
	var has_table := _rows.any(func(r: Dictionary) -> bool: return str(r["type"]) == "bind")
	_header_kb.visible = has_table and _keyboard
	_header_gp.visible = has_table
	for i in _rows.size():
		var row_def: Dictionary = _rows[i]
		var row_id := str(row_def["id"])
		var rtype := str(row_def["type"])
		if rtype == "bind":
			var lbl := _make_ui_text("BindLabel_%s" % row_id, str(row_def["label"]), UiText.Align.LEFT)
			var kb := _make_ui_text("BindKb_%s" % row_id, "", UiText.Align.LEFT)
			var gp := _make_ui_text("BindGp_%s" % row_id, "", UiText.Align.LEFT)
			var gp_icon := Sprite2D.new()
			gp_icon.name = "BindGpIcon_%s" % row_id
			gp_icon.centered = false
			gp_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			gp_icon.visible = false
			add_child(gp_icon)
			_row_nodes.append({
				"id": row_id,
				"type": rtype,
				"label": lbl,
				"kb": kb,
				"gp": gp,
				"gp_icon": gp_icon,
			})
		elif rtype == "value":
			_row_nodes.append({
				"id": row_id,
				"type": rtype,
				"label": _make_ui_text("ValueLabel_%s" % row_id, str(row_def["label"]), UiText.Align.LEFT),
				"value": _make_ui_text("Value_%s" % row_id, "", UiText.Align.LEFT),
			})
		else:
			var act := _make_ui_text("CtrlAction_%s" % row_id, str(row_def["label"]), UiText.Align.LEFT)
			_row_nodes.append({
				"id": row_id,
				"type": rtype,
				"action_text": act,
			})


func _make_ui_text(node_name: String, value: String, align_mode: UiText.Align) -> UiText:
	var t := UiText.new()
	t.name = node_name
	t.text = value
	t.align = align_mode
	add_child(t)
	return t


func _load_icon(path: String) -> Texture2D:
	if path == "":
		return null
	if _icon_cache.has(path):
		return _icon_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	_icon_cache[path] = tex
	return tex


func _gamepad_cell_hit_rect(entry: Dictionary) -> Rect2:
	var sp := entry["gp_icon"] as Sprite2D
	if sp != null and sp.visible and sp.texture != null:
		var r := Rect2(sp.position, sp.texture.get_size())
		return Rect2(r.position.x - 4, r.position.y - 2, r.size.x + 8, r.size.y + 4)
	return _text_hit_rect(entry["gp"] as UiText)


static func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)


static func _text_hit_rect(t: UiText) -> Rect2:
	var r := _text_rect(t)
	if r.size == Vector2.ZERO:
		return Rect2()
	return Rect2(r.position.x - 4, r.position.y - 4, r.size.x + 8, r.size.y + 8)
