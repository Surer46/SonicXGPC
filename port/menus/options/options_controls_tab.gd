class_name OptionsControlsTab
extends Node2D
## Pestaña CONTROLS de la pantalla de opciones (A77 / A78).
##
## Gestiona la tabla de reasignación de teclado y mando (con iconos de
## port/assets/ui/tactil/mando/ según marca del mando), la captura de tecla o
## botón (con cancelación por Esc, timeout de 8 s o toque fuera de la celda) y
## el acceso condicional a TOUCH CONTROLS.

signal settings_changed
signal touch_controls_requested
signal back_requested

enum GamepadBrand { XBOX, PLAYSTATION, NINTENDO }

const MANDO_DIR := "res://assets/ui/tactil/mando/"
const CONTROLS_HEADER_Y := 32
const CONTROLS_START_Y := 48
const CONTROLS_STEP_Y := 21
const ICON_SIZE := 20
const RESET_BACK_GAP := 16
const TOUCH_RESET_GAP := 16
const CAPTURE_TIMEOUT_TICKS := 8 * 60
const TEXT_PRESS_KEY := "PRESS KEY"
const TEXT_PRESS_BUTTON := "PRESS BUTTON"
const COL_KEYBOARD := 0
const COL_GAMEPAD := 1

## Sobrescritura de nombre de mando para pruebas (String o null).
static var joy_name_override: Variant = null

var selected_row: int = 0
var selected_column: int = COL_KEYBOARD
var capturing: bool = false
var capture_ticks: int = 0

var _settings: UserSettings = null
var _rows: Array[Dictionary] = []
var _header_kb: UiText = null
var _header_gp: UiText = null
var _row_nodes: Array[Dictionary] = []
var _icon_cache: Dictionary = {}
var _last_brand: GamepadBrand = GamepadBrand.XBOX


static func detect_brand(joy_name: String = "") -> GamepadBrand:
	var name_str := joy_name
	if name_str == "":
		if typeof(joy_name_override) == TYPE_STRING:
			name_str = str(joy_name_override)
		else:
			var pads := Input.get_connected_joypads()
			if not pads.is_empty():
				name_str = Input.get_joy_name(pads[0])
	var lower := name_str.to_lower()
	for kw in ["nintendo", "switch", "joy-con", "joycon", "pro controller", "wii", "gamecube", "snes", "nes"]:
		if lower.contains(kw):
			return GamepadBrand.NINTENDO
	for kw in ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5", "sony", "sixaxis"]:
		if lower.contains(kw):
			return GamepadBrand.PLAYSTATION
	return GamepadBrand.XBOX


## Ruta del icono del botón según posición física y marca del mando.
## En Nintendo, A/B y X/Y están invertidos respecto a Xbox (posición física).
static func icon_path_for_button(button_index: int, brand: GamepadBrand) -> String:
	match button_index:
		JOY_BUTTON_DPAD_UP:
			return MANDO_DIR + "cruceta_arriba.png"
		JOY_BUTTON_DPAD_DOWN:
			return MANDO_DIR + "cruceta_abajo.png"
		JOY_BUTTON_DPAD_LEFT:
			return MANDO_DIR + "cruceta_izquierda.png"
		JOY_BUTTON_DPAD_RIGHT:
			return MANDO_DIR + "cruceta_derecha.png"
		JOY_BUTTON_A:
			match brand:
				GamepadBrand.PLAYSTATION: return MANDO_DIR + "ps_cruz.png"
				GamepadBrand.NINTENDO: return MANDO_DIR + "nintendo_b.png"
				_: return MANDO_DIR + "xbox_a.png"
		JOY_BUTTON_B:
			match brand:
				GamepadBrand.PLAYSTATION: return MANDO_DIR + "ps_circulo.png"
				GamepadBrand.NINTENDO: return MANDO_DIR + "nintendo_a.png"
				_: return MANDO_DIR + "xbox_b.png"
		JOY_BUTTON_X:
			match brand:
				GamepadBrand.PLAYSTATION: return MANDO_DIR + "ps_cuadrado.png"
				GamepadBrand.NINTENDO: return MANDO_DIR + "nintendo_y.png"
				_: return MANDO_DIR + "xbox_x.png"
		JOY_BUTTON_Y:
			match brand:
				GamepadBrand.PLAYSTATION: return MANDO_DIR + "ps_triangulo.png"
				GamepadBrand.NINTENDO: return MANDO_DIR + "nintendo_x.png"
				_: return MANDO_DIR + "xbox_y.png"
		_:
			return ""


static func build_row_definitions(include_touch: bool) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for slot_def in UserSettings.CONTROL_SLOTS:
		rows.append({
			"id": str(slot_def["id"]),
			"label": str(slot_def["label"]),
			"type": "bind",
		})
	if include_touch:
		rows.append({"id": "touch_controls", "label": "TOUCH CONTROLS", "type": "touch_controls"})
	rows.append({"id": "reset", "label": "RESET", "type": "reset"})
	rows.append({"id": "back", "label": "BACK", "type": "back"})
	return rows


func setup(p_settings: UserSettings, p_rows: Array[Dictionary]) -> void:
	_settings = p_settings
	_rows = p_rows.duplicate()
	_clear_nodes()
	_build_nodes()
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


func layout(margin: int, kb_x: int, gp_x: int, back_y: int) -> void:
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

	var has_touch := false
	for entry in _row_nodes:
		if str(entry["type"]) == "touch_controls":
			has_touch = true
			break

	var action_y := back_y - RESET_BACK_GAP
	var reset_x := kb_x
	if has_touch:
		reset_x = maxi(kb_x, margin + UiText.text_width("TOUCH CONTROLS") + TOUCH_RESET_GAP)

	var bind_idx := 0
	for entry in _row_nodes:
		var rtype := str(entry["type"])
		if rtype == "bind":
			var y := CONTROLS_START_Y + bind_idx * CONTROLS_STEP_Y
			(entry["label"] as UiText).position = Vector2(margin, y)
			(entry["kb"] as UiText).position = Vector2(kb_x, y)
			(entry["gp"] as UiText).position = Vector2(gp_x, y)
			(entry["gp_icon"] as Sprite2D).position = Vector2(icon_x, y + icon_dy)
			bind_idx += 1
		elif rtype == "touch_controls":
			(entry["action_text"] as UiText).position = Vector2(margin, action_y)
		elif rtype == "reset":
			(entry["action_text"] as UiText).position = Vector2(reset_x, action_y)
		else:
			(entry["action_text"] as UiText).position = Vector2(margin, back_y)


func refresh(focus_in_tabs: bool) -> void:
	_last_brand = detect_brand()
	for i in _row_nodes.size():
		var entry: Dictionary = _row_nodes[i]
		var is_sel := (not focus_in_tabs) and (i == selected_row)
		var rtype := str(entry["type"])
		if rtype == "bind":
			var slot_id := str(entry["id"])
			var lbl: UiText = entry["label"]
			var kb: UiText = entry["kb"]
			var gp: UiText = entry["gp"]
			var gp_icon: Sprite2D = entry["gp_icon"]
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
		else:
			(entry["action_text"] as UiText).selected = is_sel


func handle_horizontal() -> bool:
	if selected_row < 0 or selected_row >= _rows.size():
		return false
	if str(_rows[selected_row]["type"]) == "bind":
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
		"touch_controls":
			touch_controls_requested.emit()
			return true
		"reset":
			_settings.reset_controls()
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
		if not k.pressed or k.echo:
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
		for key in ["label", "kb", "gp", "action_text"]:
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
