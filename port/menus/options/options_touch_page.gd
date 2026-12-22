class_name OptionsTouchPage
extends Node2D
## Subpágina TOUCH CONTROLS dentro de la pestaña CONTROLS (A78).
##
## Filas: MOVE CONTROLS, MOVE HUD, BUTTON SIZE (50..150 %), OPACITY (0..100 %),
## STICK (FREE / DIRECTIONAL), RESET y BACK. Usa únicamente componentes de
## port/engine/presentation/ui (UiText, UiBar, UiStyle).

signal move_controls_requested
signal move_hud_requested
signal settings_changed
signal back_requested

const START_Y := 66
const STEP_Y := 20
const RESET_BACK_GAP := 36
const BAR_VALUE_GAP := 8
const ROW_HIT_PAD_Y := 4

const ROWS := [
	{"id": "move_controls", "label": "MOVE CONTROLS", "type": "move_controls"},
	{"id": "move_hud", "label": "MOVE HUD", "type": "move_hud"},
	{"id": "button_size", "label": "BUTTON SIZE", "type": "bar"},
	{"id": "opacity", "label": "OPACITY", "type": "bar"},
	{"id": "stick_mode", "label": "STICK", "type": "cycle"},
	{"id": "reset", "label": "RESET", "type": "reset"},
	{"id": "back", "label": "BACK", "type": "back"},
]

var selected_row: int = 0

var _settings: UserSettings = null
var _rows: Array[Dictionary] = []
var _row_nodes: Array[Dictionary] = []
var _left_x: int = 56
var _right_x: int = 371


func setup(p_settings: UserSettings, p_include_back: bool = true) -> void:
	_settings = p_settings
	_rows.clear()
	for r in ROWS:
		if not p_include_back and str(r["type"]) == "back":
			continue
		_rows.append(r)
	selected_row = 0
	_clear_nodes()
	_build_nodes()


func row_count() -> int:
	return _rows.size()


func row_ids() -> Array[String]:
	var out: Array[String] = []
	for r in _rows:
		out.append(str(r["id"]))
	return out


func layout(margin: int, right_x: int, back_y: int) -> void:
	_left_x = margin
	_right_x = right_x
	var value_reserve := UiText.text_width("150")
	var bar_x := right_x - value_reserve - BAR_VALUE_GAP - UiStyle.BAR_WIDTH
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	@warning_ignore("integer_division")
	var bar_dy := (text_h - UiStyle.BAR_HEIGHT) / 2

	var has_back := false
	var opt_count := 0
	for entry in _row_nodes:
		var rtype := str(entry["type"])
		if rtype == "back":
			has_back = true
		elif rtype != "reset":
			opt_count += 1
	var flow_count := opt_count if has_back else _row_nodes.size()
	var step_y := STEP_Y
	if flow_count > 1:
		var max_bottom := (back_y - RESET_BACK_GAP) - 4 if has_back else back_y - 4
		var row_h := maxi(text_h, bar_dy + UiStyle.BAR_HEIGHT)
		if START_Y + (flow_count - 1) * step_y + row_h > max_bottom:
			@warning_ignore("integer_division")
			step_y = maxi(text_h + 2, (max_bottom - row_h - START_Y) / (flow_count - 1))

	var opt_idx := 0
	for entry in _row_nodes:
		var rtype := str(entry["type"])
		var y := START_Y + opt_idx * step_y
		if has_back and rtype == "reset":
			y = back_y - RESET_BACK_GAP
		elif rtype == "back":
			y = back_y
		else:
			opt_idx += 1
		entry["y"] = y
		(entry["label"] as UiText).position = Vector2(margin, y)
		if rtype == "bar":
			(entry["bar"] as UiBar).position = Vector2(bar_x, y + bar_dy)
			(entry["value"] as UiText).position = Vector2(right_x, y)
		elif rtype == "cycle":
			(entry["value"] as UiText).position = Vector2(right_x, y)


func refresh(focus_in_tabs: bool) -> void:
	for i in _row_nodes.size():
		var entry: Dictionary = _row_nodes[i]
		var is_sel := (not focus_in_tabs) and (i == selected_row)
		var lbl: UiText = entry["label"]
		lbl.selected = is_sel
		if str(entry["type"]) == "bar":
			var id := str(entry["id"])
			var bar: UiBar = entry["bar"]
			var val: UiText = entry["value"]
			bar.selected = is_sel
			val.selected = is_sel
			if id == "button_size":
				var pct := _settings.touch_button_size
				bar.value = _size_to_segments(pct)
				val.text = str(pct)
			elif id == "opacity":
				var op := _settings.touch_opacity
				bar.value = _opacity_to_segments(op)
				val.text = str(op)
		elif str(entry["type"]) == "cycle":
			var val: UiText = entry["value"]
			val.selected = is_sel
			if str(entry["id"]) == "stick_mode":
				val.text = "DIRECTIONAL" if _settings.touch_stick_mode == TouchLayout.StickMode.DIRECTIONAL else "FREE"


func handle_horizontal(delta: int) -> bool:
	if selected_row < 0 or selected_row >= _rows.size():
		return false
	var row_def: Dictionary = _rows[selected_row]
	var rtype := str(row_def["type"])
	var id := str(row_def["id"])
	if rtype == "cycle" and id == "stick_mode":
		if delta != 0:
			_toggle_stick_mode()
		return true
	if rtype != "bar":
		return false
	if id == "button_size":
		var next := clampi(
			_settings.touch_button_size + delta * TouchLayout.BUTTON_SIZE_STEP,
			TouchLayout.MIN_BUTTON_SIZE,
			TouchLayout.MAX_BUTTON_SIZE
		)
		if next != _settings.touch_button_size:
			_settings.touch_button_size = next
			settings_changed.emit()
		return true
	if id == "opacity":
		var next := clampi(
			_settings.touch_opacity + delta * TouchLayout.OPACITY_STEP,
			TouchLayout.MIN_OPACITY,
			TouchLayout.MAX_OPACITY
		)
		if next != _settings.touch_opacity:
			_settings.touch_opacity = next
			settings_changed.emit()
		return true
	return false


func activate_selected() -> bool:
	if selected_row < 0 or selected_row >= _rows.size():
		return false
	match str(_rows[selected_row]["type"]):
		"move_controls":
			move_controls_requested.emit()
			return true
		"move_hud":
			move_hud_requested.emit()
			return true
		"cycle":
			if str(_rows[selected_row]["id"]) == "stick_mode":
				_toggle_stick_mode()
				return true
			return false
		"reset":
			_settings.reset_touch_and_hud()
			settings_changed.emit()
			return true
		"back":
			back_requested.emit()
			return true
	return false


func handle_pointer(pos: Vector2) -> Dictionary:
	for i in _row_nodes.size():
		var entry: Dictionary = _row_nodes[i]
		var rtype := str(entry["type"])
		if rtype == "bar":
			var bar_r := _bar_hit_rect(entry)
			if bar_r.has_point(pos):
				selected_row = i
				var bar: UiBar = entry["bar"]
				var ratio := clampf((pos.x - bar.position.x) / float(UiStyle.BAR_WIDTH), 0.0, 1.0)
				_set_bar_ratio(str(entry["id"]), ratio)
				return {"hit": true, "activated": false}
		if _row_hit_rect(entry).has_point(pos):
			selected_row = i
			return {"hit": true, "activated": rtype != "bar"}
	return {"hit": false, "activated": false}


func row_hit_rect(row_id: String) -> Rect2:
	for entry in _row_nodes:
		if str(entry["id"]) == row_id:
			return _row_hit_rect(entry)
	return Rect2()


func bar_node(row_id: String) -> UiBar:
	for entry in _row_nodes:
		if str(entry["id"]) == row_id and entry.has("bar"):
			return entry["bar"] as UiBar
	return null


func value_text(row_id: String) -> String:
	for entry in _row_nodes:
		if str(entry["id"]) == row_id and entry.has("value"):
			return (entry["value"] as UiText).text
	return ""


func _toggle_stick_mode() -> void:
	if _settings.touch_stick_mode == TouchLayout.StickMode.FREE:
		_settings.touch_stick_mode = TouchLayout.StickMode.DIRECTIONAL
	else:
		_settings.touch_stick_mode = TouchLayout.StickMode.FREE
	settings_changed.emit()


func visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for entry in _row_nodes:
		var lr := _text_rect(entry["label"] as UiText)
		if lr.size != Vector2.ZERO:
			out.append(lr)
		if entry.has("bar"):
			var bar: UiBar = entry["bar"]
			out.append(Rect2(bar.position, Vector2(UiStyle.BAR_WIDTH, UiStyle.BAR_HEIGHT)))
		if entry.has("value"):
			var vr := _text_rect(entry["value"] as UiText)
			if vr.size != Vector2.ZERO:
				out.append(vr)
	return out


func _set_bar_ratio(id: String, ratio: float) -> void:
	if id == "button_size":
		var raw := TouchLayout.MIN_BUTTON_SIZE + roundi(ratio * float(TouchLayout.MAX_BUTTON_SIZE - TouchLayout.MIN_BUTTON_SIZE))
		var snapped := clampi(
			roundi(float(raw) / float(TouchLayout.BUTTON_SIZE_STEP)) * TouchLayout.BUTTON_SIZE_STEP,
			TouchLayout.MIN_BUTTON_SIZE,
			TouchLayout.MAX_BUTTON_SIZE
		)
		if snapped != _settings.touch_button_size:
			_settings.touch_button_size = snapped
			settings_changed.emit()
	elif id == "opacity":
		var raw := roundi(ratio * float(TouchLayout.MAX_OPACITY))
		var snapped := clampi(
			roundi(float(raw) / float(TouchLayout.OPACITY_STEP)) * TouchLayout.OPACITY_STEP,
			TouchLayout.MIN_OPACITY,
			TouchLayout.MAX_OPACITY
		)
		if snapped != _settings.touch_opacity:
			_settings.touch_opacity = snapped
			settings_changed.emit()


static func _size_to_segments(pct: int) -> int:
	var span := float(TouchLayout.MAX_BUTTON_SIZE - TouchLayout.MIN_BUTTON_SIZE)
	return clampi(roundi(float(pct - TouchLayout.MIN_BUTTON_SIZE) / span * float(UiStyle.BAR_SEGMENTS)), 0, UiStyle.BAR_SEGMENTS)


static func _opacity_to_segments(op: int) -> int:
	return clampi(roundi(float(op) / float(TouchLayout.MAX_OPACITY) * float(UiStyle.BAR_SEGMENTS)), 0, UiStyle.BAR_SEGMENTS)


func _clear_nodes() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_row_nodes.clear()


func _build_nodes() -> void:
	for row_def in _rows:
		var id := str(row_def["id"])
		var rtype := str(row_def["type"])
		var lbl := UiText.new()
		lbl.name = "TouchLabel_%s" % id
		lbl.text = str(row_def["label"])
		lbl.align = UiText.Align.LEFT
		add_child(lbl)
		var entry := {"id": id, "type": rtype, "label": lbl, "y": START_Y}
		if rtype == "bar":
			var bar := UiBar.new()
			bar.name = "TouchBar_%s" % id
			add_child(bar)
			var val := UiText.new()
			val.name = "TouchVal_%s" % id
			val.align = UiText.Align.RIGHT
			add_child(val)
			entry["bar"] = bar
			entry["value"] = val
		elif rtype == "cycle":
			var val := UiText.new()
			val.name = "TouchVal_%s" % id
			val.align = UiText.Align.RIGHT
			add_child(val)
			entry["value"] = val
		_row_nodes.append(entry)


func _row_hit_rect(entry: Dictionary) -> Rect2:
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var y := int(entry["y"])
	return Rect2(_left_x - 2, y - ROW_HIT_PAD_Y, (_right_x - _left_x) + 4, h + ROW_HIT_PAD_Y * 2)


func _bar_hit_rect(entry: Dictionary) -> Rect2:
	var bar: UiBar = entry["bar"]
	return Rect2(bar.position.x - 4, bar.position.y - 4, UiStyle.BAR_WIDTH + 8, UiStyle.BAR_HEIGHT + 8)


static func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)
