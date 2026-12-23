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
var scroll_offset: int = 0

var _settings: UserSettings = null
var _rows: Array[Dictionary] = []
var _row_nodes: Array[Dictionary] = []
var _left_x: int = 56
var _right_x: int = 371
var _has_layout := false
var _last_back_y: int = 206
var _last_touch_rects: Array[Rect2] = []
var _last_view_width: int = 0
var _last_pad: int = 2
var _last_max_bottom_y: int = -1
var _visible_count: int = 0
var _scroll_active := false


func setup(p_settings: UserSettings, p_include_back: bool = true) -> void:
	_settings = p_settings
	_rows.clear()
	for r in ROWS:
		if not p_include_back and str(r["type"]) == "back":
			continue
		_rows.append(r)
	selected_row = 0
	scroll_offset = 0
	_has_layout = false
	_scroll_active = false
	_clear_nodes()
	_build_nodes()


func row_count() -> int:
	return _rows.size()


func row_ids() -> Array[String]:
	var out: Array[String] = []
	for r in _rows:
		out.append(str(r["id"]))
	return out


func layout(
	margin: int,
	right_x: int,
	back_y: int,
	touch_rects: Array[Rect2] = [],
	view_width: int = 0,
	pad: int = 2,
	max_bottom_y: int = -1
) -> void:
	_left_x = margin
	_right_x = right_x
	_last_back_y = back_y
	_last_touch_rects = touch_rects
	_last_view_width = view_width
	_last_pad = pad
	_last_max_bottom_y = max_bottom_y
	_has_layout = true

	var value_reserve := UiText.text_width("150")
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	@warning_ignore("integer_division")
	var bar_dy := (text_h - UiStyle.BAR_HEIGHT) / 2
	var row_h := maxi(text_h, bar_dy + UiStyle.BAR_HEIGHT)
	var eff_view_w := view_width if view_width > 0 else right_x + margin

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
		if START_Y + (flow_count - 1) * step_y + row_h > max_bottom:
			@warning_ignore("integer_division")
			step_y = maxi(text_h + 2, (max_bottom - row_h - START_Y) / (flow_count - 1))

	var needs_scroll := false
	if not touch_rects.is_empty() or max_bottom_y >= 0:
		var check_idx := 0
		for entry in _row_nodes:
			var rtype := str(entry["type"])
			var y := START_Y + check_idx * step_y
			if has_back and rtype == "reset":
				y = back_y - RESET_BACK_GAP
			elif rtype == "back":
				y = back_y
			else:
				check_idx += 1
			var y_top := float(y + (mini(0, bar_dy) if rtype == "bar" else 0)) + position.y
			var y_bottom := float(y + (row_h if rtype == "bar" else text_h)) + position.y
			if max_bottom_y >= 0 and y_bottom > float(max_bottom_y):
				needs_scroll = true
				break
			if not touch_rects.is_empty():
				var band := MenuTouchFit.touch_safe_x_for_band(y_top, y_bottom, margin, right_x, touch_rects, eff_view_w, pad)
				if _required_row_width(entry, value_reserve) > band.y - band.x:
					needs_scroll = true
					break

	_scroll_active = needs_scroll
	if needs_scroll:
		var limit_y := max_bottom_y if max_bottom_y >= 0 else back_y + text_h
		if not touch_rects.is_empty():
			var safe_top := MenuTouchFit.touch_safe_top(limit_y + 1000, touch_rects, pad)
			limit_y = mini(limit_y, safe_top) if max_bottom_y >= 0 else safe_top
		var local_limit := limit_y - int(roundf(position.y))
		var scroll_step := STEP_Y
		var avail := local_limit - START_Y - row_h
		var min_step := row_h + 2
		var max_vis := 1
		if avail >= 0:
			@warning_ignore("integer_division")
			max_vis = 1 + avail / scroll_step
			if max_vis < 2 and avail >= min_step:
				scroll_step = min_step
				@warning_ignore("integer_division")
				max_vis = 1 + avail / scroll_step
		var win := MenuTouchFit.compute_scroll_window(_row_nodes.size(), selected_row, scroll_offset, max_vis)
		scroll_offset = win.x
		_visible_count = win.y
		for i in _row_nodes.size():
			var entry: Dictionary = _row_nodes[i]
			var vis := i >= win.x and i < win.x + win.y
			_set_entry_visible(entry, vis)
			if not vis:
				continue
			var y := START_Y + (i - win.x) * scroll_step
			_place_entry(entry, y, margin, right_x, value_reserve, bar_dy, text_h, row_h, touch_rects, eff_view_w, pad)
	else:
		scroll_offset = 0
		_visible_count = _row_nodes.size()
		var opt_idx := 0
		for entry in _row_nodes:
			_set_entry_visible(entry, true)
			var rtype := str(entry["type"])
			var y := START_Y + opt_idx * step_y
			if has_back and rtype == "reset":
				y = back_y - RESET_BACK_GAP
			elif rtype == "back":
				y = back_y
			else:
				opt_idx += 1
			_place_entry(entry, y, margin, right_x, value_reserve, bar_dy, text_h, row_h, touch_rects, eff_view_w, pad)


func _required_row_width(entry: Dictionary, value_reserve: int) -> int:
	var rtype := str(entry["type"])
	var lbl_w := UiText.text_width(str(entry["label_text"]))
	if rtype == "bar":
		return lbl_w + 4 + UiStyle.BAR_WIDTH + BAR_VALUE_GAP + value_reserve
	if rtype == "cycle":
		return lbl_w + 4 + UiText.text_width("DIRECTIONAL")
	return lbl_w


func _set_entry_visible(entry: Dictionary, vis: bool) -> void:
	entry["visible"] = vis
	(entry["label"] as UiText).visible = vis
	if entry.has("bar"):
		(entry["bar"] as UiBar).visible = vis
	if entry.has("value"):
		(entry["value"] as UiText).visible = vis


func _place_entry(
	entry: Dictionary,
	y: int,
	margin: int,
	right_x: int,
	value_reserve: int,
	bar_dy: int,
	text_h: int,
	row_h: int,
	touch_rects: Array[Rect2],
	view_width: int,
	pad: int
) -> void:
	var rtype := str(entry["type"])
	var left_x := margin
	var r_x := right_x
	if not touch_rects.is_empty():
		var y_top := float(y + (mini(0, bar_dy) if rtype == "bar" else 0)) + position.y
		var y_bottom := float(y + (row_h if rtype == "bar" else text_h)) + position.y
		var band := MenuTouchFit.touch_safe_x_for_band(y_top, y_bottom, margin, right_x, touch_rects, view_width, pad)
		left_x = band.x
		r_x = band.y
	entry["y"] = y
	entry["left_x"] = left_x
	entry["right_x"] = r_x
	(entry["label"] as UiText).position = Vector2(left_x, y)
	if rtype == "bar":
		var bar_x := r_x - value_reserve - BAR_VALUE_GAP - UiStyle.BAR_WIDTH
		(entry["bar"] as UiBar).position = Vector2(bar_x, y + bar_dy)
		(entry["value"] as UiText).position = Vector2(r_x, y)
	elif rtype == "cycle":
		(entry["value"] as UiText).position = Vector2(r_x, y)


func refresh(focus_in_tabs: bool) -> void:
	if _has_layout and _scroll_active:
		var sel := clampi(selected_row, 0, maxi(_row_nodes.size() - 1, 0))
		if sel < scroll_offset or sel >= scroll_offset + _visible_count:
			layout(_left_x, _right_x, _last_back_y, _last_touch_rects, _last_view_width, _last_pad, _last_max_bottom_y)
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


## Ajustes que cambia la subpágina desde sus filas y barras.
func values() -> Array:
	return [_settings.touch_button_size, _settings.touch_opacity, _settings.touch_stick_mode]


## activate_selected() con su sonido (el mismo en OPTIONS y en la pausa).
func activate_with_cue() -> bool:
	if selected_row < 0 or selected_row >= _rows.size():
		return false
	var row_id := str(_rows[selected_row]["id"])
	var before := values()
	if not activate_selected():
		return false
	if row_id != "stick_mode":
		MenuAudio.accept()
	elif values() != before:
		MenuAudio.cursor()
	return true


## handle_horizontal() con su sonido: solo si algo cambió.
func horizontal_with_cue(delta: int) -> bool:
	var before := values()
	var ok := handle_horizontal(delta)
	if values() != before:
		MenuAudio.cursor()
	return ok


func handle_pointer(pos: Vector2) -> Dictionary:
	for i in _row_nodes.size():
		var entry: Dictionary = _row_nodes[i]
		if not bool(entry.get("visible", true)):
			continue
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
		if not bool(entry.get("visible", true)):
			continue
		var lr := _text_rect(entry["label"] as UiText)
		if lr.size != Vector2.ZERO:
			out.append(lr)
		if entry.has("bar"):
			var bar: UiBar = entry["bar"]
			if bar.visible:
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
		var entry := {
			"id": id,
			"type": rtype,
			"label_text": str(row_def["label"]),
			"label": lbl,
			"y": START_Y,
			"visible": true,
			"left_x": _left_x,
			"right_x": _right_x,
		}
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
	if not bool(entry.get("visible", true)):
		return Rect2()
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var y := int(entry["y"])
	var lx := int(entry.get("left_x", _left_x))
	var rx := int(entry.get("right_x", _right_x))
	return Rect2(lx - 2, y - ROW_HIT_PAD_Y, (rx - lx) + 4, h + ROW_HIT_PAD_Y * 2)


func _bar_hit_rect(entry: Dictionary) -> Rect2:
	var bar: UiBar = entry["bar"]
	return Rect2(bar.position.x - 4, bar.position.y - 4, UiStyle.BAR_WIDTH + 8, UiStyle.BAR_HEIGHT + 8)


static func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)
