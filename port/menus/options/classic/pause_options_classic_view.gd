class_name PauseOptionsClassicView
extends Node2D
## Vista clásica de OPTIONS dentro de la pausa (A117): lista plana o tabla de
## CONTROLS dentro del recuadro de PauseMenu.
##
## Solo dibujo y lectura de teclado, mando y ratón. Recibe las filas, la
## selección y los valores ya calculados y avisa con señales: no cambia valores,
## no suena y no decide qué filas salen.

## Cursor: dx y dy valen -1, 0 o 1.
signal cursor_requested(dx: int, dy: int)
signal accept_requested
signal back_requested
signal row_clicked(row: int)
signal arrow_clicked(row: int, delta: int)
## Clic en la tabla de CONTROLS. activated: hay que actuar sobre la fila; si no,
## empezó una captura.
signal controls_clicked(activated: bool)
## Peticiones de la tabla de CONTROLS.
signal controls_settings_changed
signal move_hud_requested
signal controls_back_requested

const WIDTH_GENERAL := 232
const WIDTH_WIDE := 264
const SIDE_PAD := 12
const TOP_PAD := 12
const BOTTOM_PAD := 6
const ROW_STEP := 15
const BACK_GAP := 4
const CONTROLS_ACTION_Y := 187
const CONTROLS_BACK_Y := 203

var _view := UiStyle.MENU_VIEW_WIDE
var _box := Rect2i()
var _back_row := false
var _rows: Array[Dictionary] = []
var _option_rows: Array[UiOptionRow] = []
var _controls: OptionsControlsTab = null
var _list_scroll_active := false
var _visible_count := 0
var _retired: Array[Node] = []
var _hold := UiHoldRepeat.new()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		flush_retired()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_hold.stop()


## Libera las filas retiradas (no se hace al retirarlas: pueden estar avisando).
func flush_retired() -> void:
	for node in _retired:
		if is_instance_valid(node):
			node.free()
	_retired.clear()


func clear_rows() -> void:
	var nodes: Array[Node] = []
	if _controls != null:
		nodes.append(_controls)
	nodes.append_array(_option_rows)
	for node in nodes:
		remove_child(node)
		_retired.append(node)
	_controls = null
	_rows.clear()
	_option_rows.clear()


## Tabla de reasignación con las filas de CONTROLS.
func set_controls(
	rows: Array[Dictionary], settings: UserSettings, capture: BindingCapture, show_keyboard: bool
) -> void:
	clear_rows()
	_controls = OptionsControlsTab.new()
	_controls.name = "Controls"
	_controls.capture = capture
	add_child(_controls)
	_controls.setup(settings, rows, show_keyboard)
	_controls.settings_changed.connect(func() -> void: controls_settings_changed.emit())
	_controls.move_hud_requested.connect(func() -> void: move_hud_requested.emit())
	_controls.back_requested.connect(func() -> void: controls_back_requested.emit())


## Filas {id, label} de la lista plana; "controls" y "back" no llevan valor.
func set_rows(rows: Array[Dictionary]) -> void:
	clear_rows()
	_rows.assign(rows)
	for row_def in _rows:
		var row := UiOptionRow.new()
		row.name = "Row_%s" % str(row_def["id"])
		row.label = str(row_def["label"])
		var is_cycle := not ["controls", "back", OptionRows.ROW_MOVE_FPS].has(str(row_def["id"]))
		row.has_value = is_cycle
		row.can_cycle = is_cycle
		var spec := OptionValues.bar_spec(str(row_def["id"]))
		if spec != Vector3i.ZERO:
			row.add_bar(spec.x, spec.y)
		add_child(row)
		_option_rows.append(row)


## Tamaño del recuadro que pide el contenido.
func box_size(controls_page: bool, back_row: bool) -> Vector2i:
	if controls_page:
		var last_y := CONTROLS_BACK_Y if back_row else CONTROLS_ACTION_Y
		var binds := OptionRows.control_slots().size()
		if binds > OptionsControlsTab.BINDS_ABOVE_ACTIONS:
			last_y = maxi(CONTROLS_BACK_Y, OptionsControlsTab.shared_line_y(binds))
		return Vector2i(WIDTH_WIDE, TOP_PAD + last_y + _text_h() \
				- OptionsControlsTab.CONTROLS_HEADER_Y + BOTTOM_PAD)
	var h := TOP_PAD + _rows.size() * ROW_STEP + BOTTOM_PAD
	if back_row:
		h += BACK_GAP
	# Con una subopción, el recuadro se ensancha lo que ella se sangra.
	var sub := _rows.any(func(r: Dictionary) -> bool: return OptionRows.indent_of(r) > 0)
	return Vector2i(WIDTH_GENERAL + (OptionRows.SUB_INDENT if sub else 0), h)


func set_layout(view_size: Vector2i, _header_bottom: int = 0) -> void:
	_view = view_size


func set_box(box: Rect2i, back_row: bool) -> void:
	_box = box
	_back_row = back_row


## Coloca las filas en el recuadro. Devuelve la primera fila a la vista si la
## lista se desplaza.
func arrange(selected_row: int, scroll_offset: int) -> int:
	var left := _box.position.x + SIDE_PAD
	var right := _box.end.x - SIDE_PAD
	var max_bottom_y := _box.end.y - BOTTOM_PAD
	if _controls != null:
		_list_scroll_active = false
		_controls.position = Vector2(0, _box.position.y + TOP_PAD - OptionsControlsTab.CONTROLS_HEADER_Y)
		var gp_x := right - UiText.text_width(OptionRows.TEXT_PRESS_BUTTON)
		var kb_x := left + UiText.text_width("JUMP 2") + 8
		_controls.layout(left, kb_x, gp_x, CONTROLS_BACK_Y, [], _view.x, 2, max_bottom_y)
		return scroll_offset

	var top_y := _box.position.y + TOP_PAD
	var text_h := _text_h()
	var total_h := 0
	if _option_rows.size() > 0:
		total_h = (_option_rows.size() - 1) * ROW_STEP + text_h + (BACK_GAP if _back_row else 0)
	_list_scroll_active = _option_rows.size() > 0 and (top_y + total_h > max_bottom_y)
	if _list_scroll_active:
		var avail := max_bottom_y - top_y - text_h
		var max_vis := 1
		if avail >= 0:
			@warning_ignore("integer_division")
			max_vis = 1 + avail / ROW_STEP
		var win := MenuTouchFit.compute_scroll_window(_option_rows.size(), selected_row, scroll_offset, max_vis)
		_visible_count = win.y
		for i in _option_rows.size():
			var vis := i >= win.x and i < win.x + win.y
			_option_rows[i].visible = vis
			if vis:
				_place_row(i, left, right, top_y + (i - win.x) * ROW_STEP, 0)
		return win.x

	_visible_count = _option_rows.size()
	for i in _option_rows.size():
		_option_rows[i].visible = true
		_place_row(i, left, right, top_y + i * ROW_STEP, BACK_GAP)
	return 0


## La fila elegida ha quedado fuera de la parte desplazada que se ve.
func needs_scroll_to(selected_row: int, scroll_offset: int) -> bool:
	if not _list_scroll_active or _option_rows.is_empty():
		return false
	var sel := clampi(selected_row, 0, _option_rows.size() - 1)
	return sel < scroll_offset or sel >= scroll_offset + _visible_count


## values: id -> texto del valor de cada fila de la lista.
func show_selection(selected_row: int, values: Dictionary) -> void:
	if _controls != null:
		_controls.selected_row = selected_row
		_controls.refresh(false)
		return
	for i in _option_rows.size():
		var row := _option_rows[i]
		row.value_text = str(values[str(_rows[i]["id"])])
		row.selected = i == selected_row


## La visibilidad de cada fila solo la decide arrange(): al reactivar la vista no
## reaparecen las que quedan fuera de la lista desplazada.
func set_active(value: bool) -> void:
	visible = value
	if not value:
		_hold.stop()
	if _controls != null:
		_controls.visible = value


## Un tick: con una barra elegida, mantener pulsado sigue cambiándola.
func step() -> void:
	var delta := _hold.step()
	if delta != 0 and _option_rows.any(func(r: UiOptionRow) -> bool:
			return r.visible and r.selected and r.has_bar()):
		cursor_requested.emit(delta, 0)


func handle_input(event: InputEvent) -> bool:
	_hold.observe(event)
	var at: Variant = UiInput.pointer_press(event)
	if at != null:
		return _click(at, event)
	if UiInput.is_back(event) or UiInput.is_start(event):
		back_requested.emit()
	elif UiInput.is_up(event):
		cursor_requested.emit(0, -1)
	elif UiInput.is_down(event):
		cursor_requested.emit(0, 1)
	elif UiInput.is_left(event):
		cursor_requested.emit(-1, 0)
		_hold.start(-1, event)
	elif UiInput.is_right(event):
		cursor_requested.emit(1, 0)
		_hold.start(1, event)
	elif UiInput.is_accept(event):
		accept_requested.emit()
	else:
		return false
	return true


## Banda de la fila elegida (solo en la lista plana).
func band_rect(selected_row: int) -> Rect2:
	if selected_row >= _option_rows.size() or not _option_rows[selected_row].visible:
		return Rect2()
	var row := _option_rows[selected_row].row_hit_rect()
	return Rect2(_box.position.x + 6, row.position.y + UiOptionRow.HIT_PAD_Y - 1,
			_box.size.x - 12, _text_h() + 2)


func controls_tab() -> OptionsControlsTab:
	return _controls


func row_count() -> int:
	return _controls.row_count() if _controls != null else _rows.size()


func option_row(row_id: String) -> UiOptionRow:
	for i in _option_rows.size():
		if str(_rows[i]["id"]) == row_id:
			return _option_rows[i]
	return null


## Textos de la tabla o de las filas, en coordenadas de vista.
func text_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _controls != null:
		for r: Rect2 in _controls.visible_rects():
			out.append(Rect2(r.position + _controls.position, r.size))
	for row in _option_rows:
		if row.visible:
			out.append_array(row.text_rects())
	return out


func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if visible:
		out.append_array(text_rects())
	return out


func _click(pos: Vector2, event: InputEvent) -> bool:
	if _controls != null:
		var res: Dictionary = _controls.handle_pointer(pos - _controls.position)
		if not bool(res["hit"]):
			return false
		controls_clicked.emit(bool(res["activated"]))
		return true

	for i in _option_rows.size():
		var row := _option_rows[i]
		if not row.visible:
			continue
		if row.left_arrow_hit_rect().has_point(pos):
			arrow_clicked.emit(i, -1)
			_hold.start(-1, event)
			return true
		if row.right_arrow_hit_rect().has_point(pos):
			arrow_clicked.emit(i, 1)
			_hold.start(1, event)
			return true
		if row.row_hit_rect().has_point(pos):
			row_clicked.emit(i)
			return true
	return false


## BACK va centrada y, si la lista no se desplaza, separada de las demás.
func _place_row(i: int, left: int, right: int, y: int, back_gap: int) -> void:
	if str(_rows[i]["id"]) == "back":
		@warning_ignore("integer_division")
		var x := _box.position.x + (_box.size.x - UiText.text_width("BACK")) / 2
		_option_rows[i].layout(x, right, y + back_gap)
	else:
		_option_rows[i].layout(left + OptionRows.indent_of(_rows[i]), right, y)


func _text_h() -> int:
	return UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
