class_name OptionsClassicView
extends Node2D
## Vista clásica de OPTIONS (A77): barra de pestañas, filas o tabla de CONTROLS y
## ayudas de teclas.
##
## Solo dibujo y lectura de teclado, mando y ratón. Recibe las pestañas, las filas
## y la selección ya calculadas y avisa con señales: no cambia valores, no suena y
## no decide qué filas salen.

## Cursor: dx y dy valen -1, 0 o 1.
signal cursor_requested(dx: int, dy: int)
signal accept_requested
signal back_requested
signal tab_stepped(delta: int)
signal tab_clicked(index: int)
signal row_clicked(row: int)
signal arrow_clicked(row: int, delta: int)
## Clic en la tabla de CONTROLS. activated: hay que actuar sobre la fila; si no,
## empezó una captura.
signal controls_clicked(activated: bool)
## Peticiones de la tabla de CONTROLS.
signal controls_settings_changed
signal move_hud_requested
signal controls_back_requested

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

var missing_assets: Array[String] = []
## Rectángulo del encabezado, para que las ayudas no lo pisen.
var header_rect := Rect2()
## false en móvil o con controles táctiles: no se enseñan las ayudas de teclas.
var show_hints := true

var _view := UiStyle.MENU_VIEW_WIDE
var _tab_bar: UiTabBar = null
var _content: Node2D = null
var _hints: UiInputHints = null
var _rows: Array[Dictionary] = []
var _option_rows: Array[UiOptionRow] = []
var _controls: OptionsControlsTab = null
var _list_scroll_active := false
var _visible_count := 0
var _values: Dictionary = {}
var _retired: Array[Node] = []
var _hold := UiHoldRepeat.new()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		flush_retired()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_hold.stop()


func build() -> void:
	_tab_bar = UiTabBar.new()
	_tab_bar.name = "TabBar"
	add_child(_tab_bar)
	_content = Node2D.new()
	_content.name = "Rows"
	add_child(_content)
	_hints = UiInputHints.new()
	_hints.name = "InputHints"
	add_child(_hints)


func set_tabs(labels: Array[String], selected: int) -> void:
	_tab_bar.set_tabs(labels)
	_tab_bar.selected_index = selected


## Libera las filas retiradas (no se hace al retirarlas: pueden estar avisando).
func flush_retired() -> void:
	var pending := _retired.duplicate()
	_retired.clear()
	for node in pending:
		if is_instance_valid(node):
			node.free()


func clear_rows() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		_retired.append(child)
	_rows.clear()
	_option_rows.clear()
	_controls = null


## Tabla de reasignación con las filas de la pestaña CONTROLS.
func set_controls(
	rows: Array[Dictionary], settings: UserSettings, capture: BindingCapture,
	show_keyboard: bool, selected_row: int, selected_column: int
) -> void:
	clear_rows()
	_controls = OptionsControlsTab.new()
	_controls.name = "ControlsTab"
	_controls.capture = capture
	_content.add_child(_controls)
	_controls.selected_row = selected_row
	_controls.selected_column = selected_column
	_controls.setup(settings, rows, show_keyboard)
	_controls.settings_changed.connect(func() -> void: controls_settings_changed.emit())
	_controls.move_hud_requested.connect(func() -> void: move_hud_requested.emit())
	_controls.back_requested.connect(func() -> void: controls_back_requested.emit())


## Filas {id, label, type}: "cycle" lleva valor y flechas.
func set_rows(rows: Array[Dictionary]) -> void:
	clear_rows()
	_rows.assign(rows)
	for row_def in _rows:
		var row_node := UiOptionRow.new()
		row_node.name = "Row_%s" % str(row_def["id"])
		row_node.label = str(row_def["label"])
		var is_cycle := str(row_def["type"]) == "cycle"
		row_node.has_value = is_cycle
		row_node.can_cycle = is_cycle
		var spec := OptionValues.bar_spec(str(row_def["id"]))
		if spec != Vector3i.ZERO:
			row_node.add_bar(spec.x, spec.y)
		_content.add_child(row_node)
		_option_rows.append(row_node)


func set_layout(view_size: Vector2i, _header_bottom: int = 0) -> void:
	_view = view_size


## Coloca pestañas y filas. touch_rects: controles en pantalla que no hay que
## pisar. values: id -> texto del valor de las filas "cycle". Devuelve la primera
## fila a la vista si la lista se desplaza.
func arrange(
	for_touch: bool, touch_rects: Array[Rect2], selected_row: int, scroll_offset: int,
	values: Dictionary
) -> int:
	_values = values
	_tab_bar.layout(_view.x, _margin_x(), TAB_Y)
	if _controls != null:
		_list_scroll_active = false
		_arrange_controls(for_touch, touch_rects)
		return scroll_offset
	return _arrange_rows(for_touch, touch_rects, selected_row, scroll_offset)


func tabs_bottom_y() -> int:
	return int(_tab_bar.tab_rect(0).end.y) + UiTabBar.UNDERLINE_GAP + UiTabBar.UNDERLINE_HEIGHT


## La fila elegida ha quedado fuera de la parte desplazada que se ve.
func needs_scroll_to(selected_row: int, scroll_offset: int) -> bool:
	if not _list_scroll_active or _option_rows.is_empty():
		return false
	var sel := clampi(selected_row, 0, _option_rows.size() - 1)
	return sel < scroll_offset or sel >= scroll_offset + _visible_count


## values: id -> texto del valor de las filas "cycle".
func show_selection(selected_tab: int, selected_row: int, focus_in_tabs: bool, values: Dictionary) -> void:
	_tab_bar.selected_index = selected_tab
	if _controls != null:
		_controls.selected_row = selected_row
		_controls.refresh(focus_in_tabs)
		return
	for i in _option_rows.size():
		var row_def: Dictionary = _rows[i]
		var row_node := _option_rows[i]
		if str(row_def["type"]) == "cycle":
			row_node.value_text = str(values[str(row_def["id"])])
		row_node.selected = (not focus_in_tabs) and (i == selected_row)


## La visibilidad de cada fila solo dice si cae en la parte de la lista que se ve
## (arrange); ocultar la vista entera basta con visible.
func set_active(value: bool) -> void:
	visible = value
	if not value:
		_hold.stop()
	_tab_bar.visible = value
	_hints.visible = value and show_hints
	if _hints.visible:
		_hints.layout(_view, header_rect)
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
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			return _click(mb.position, event)
		return false

	if UiInput.is_tab_prev(event):
		tab_stepped.emit(-1)
	elif UiInput.is_tab_next(event):
		tab_stepped.emit(1)
	elif UiInput.is_back(event):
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


func tab_bar() -> UiTabBar:
	return _tab_bar


func controls_tab() -> OptionsControlsTab:
	return _controls


func input_hints() -> UiInputHints:
	return _hints


func row_count() -> int:
	return _controls.row_count() if _controls != null else _rows.size()


func option_row(row_id: String) -> UiOptionRow:
	for i in _rows.size():
		if str(_rows[i]["id"]) == row_id:
			return _option_rows[i]
	return null


## Textos de las pestañas y de las filas.
func text_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in _tab_bar.text_rects():
		out.append(r)
	if _controls != null:
		out.append_array(_controls.visible_rects())
		return out
	for row in _option_rows:
		if row.visible:
			out.append_array(row.text_rects())
	return out


func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	out.append_array(text_rects())
	out.append_array(_hints.visible_rects())
	return out


func _click(pos: Vector2, event: InputEvent) -> bool:
	var hit_tab := _tab_bar.hit_test(pos)
	if hit_tab >= 0:
		tab_clicked.emit(hit_tab)
		return true

	if _controls != null:
		var res: Dictionary = _controls.handle_pointer(pos)
		if not bool(res["hit"]):
			return false
		controls_clicked.emit(bool(res["activated"]))
		return true

	for i in _option_rows.size():
		var row_node := _option_rows[i]
		if not row_node.visible:
			continue
		if row_node.left_arrow_hit_rect().has_point(pos):
			arrow_clicked.emit(i, -1)
			_hold.start(-1, event)
			return true
		if row_node.right_arrow_hit_rect().has_point(pos):
			arrow_clicked.emit(i, 1)
			_hold.start(1, event)
			return true
		if row_node.row_hit_rect().has_point(pos):
			row_clicked.emit(i)
			return true
	return false


func _width_factor() -> float:
	var classic := float(UiStyle.MENU_VIEW_CLASSIC.x)
	return clampf((float(_view.x) - classic) / (float(UiStyle.MENU_VIEW_WIDE.x) - classic), 0.0, 1.0)


func _margin_x() -> int:
	var margin := roundi(lerpf(float(MARGIN_CLASSIC), float(MARGIN_WIDE), _width_factor()))
	return maxi(margin, ScreenMode.side_inset(_view) + TOUCH_MARGIN_PAD)


func _keyboard_x() -> int:
	return roundi(lerpf(float(KEYBOARD_X_CLASSIC), float(KEYBOARD_X_WIDE), _width_factor()))


func _gamepad_x() -> int:
	var inset := roundi(lerpf(float(GAMEPAD_INSET_CLASSIC), float(GAMEPAD_INSET_WIDE), _width_factor()))
	return (_view.x - _margin_x()) - inset


func _text_h() -> int:
	return UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD


func _back_y() -> int:
	return mini(BACK_Y, ScreenMode.safe_rect(_view).end.y - _text_h() - BACK_BOTTOM_PAD)


func _arrange_controls(for_touch: bool, touch_rects: Array[Rect2]) -> void:
	var margin := _margin_x()
	var kb_x := _keyboard_x()
	var gp_x := _gamepad_x()
	if for_touch:
		var gp_w := UiText.text_width("GAMEPAD")
		gp_x = mini(gp_x, _view.x - margin - gp_w)
		var label_max := UiText.text_width("RIGHT")
		kb_x = clampi(kb_x, margin + label_max + 4, gp_x - UiText.text_width("KEYBOARD") - 4)
	_controls.layout(margin, kb_x, gp_x, _back_y(), touch_rects, _view.x, TOUCH_MARGIN_PAD)


func _arrange_rows(
	for_touch: bool, touch_rects: Array[Rect2], selected_row: int, scroll_offset: int
) -> int:
	var step_y := _list_step()
	var avoid: Array[Rect2] = []
	if for_touch:
		avoid = touch_rects
	_list_scroll_active = not avoid.is_empty() and _rows_collide(step_y, avoid)
	if _list_scroll_active:
		return _arrange_scrolled(avoid, selected_row, scroll_offset)

	_visible_count = _option_rows.size()
	var opt_idx := 0
	for i in _option_rows.size():
		_option_rows[i].visible = true
		var is_back := str(_rows[i]["type"]) == "back"
		var y := _back_y() if is_back else LIST_START_Y + opt_idx * step_y
		if not is_back:
			opt_idx += 1
		var band := Vector2i(_margin_x(), _view.x - _margin_x())
		if not avoid.is_empty():
			band = _band(y, avoid)
		_option_rows[i].layout(band.x + OptionRows.indent_of(_rows[i]), band.y, y)
	return 0


## Separación entre filas: se aprieta si no caben sobre BACK.
func _list_step() -> int:
	var count := 0
	for row_def in _rows:
		if str(row_def["type"]) != "back":
			count += 1
	if count > 1:
		var max_bottom := _back_y() - LIST_BACK_GAP
		if LIST_START_Y + (count - 1) * LIST_STEP_Y + _text_h() > max_bottom:
			@warning_ignore("integer_division")
			return maxi(_text_h() + 2, (max_bottom - _text_h() - LIST_START_Y) / (count - 1))
	return LIST_STEP_Y


## Franja horizontal libre de controles táctiles a la altura de una fila.
func _band(y: int, touch_rects: Array[Rect2]) -> Vector2i:
	var margin := _margin_x()
	return Vector2i(MenuTouchFit.touch_safe_x_for_band(
		float(y), float(y + _text_h()), margin, _view.x - margin, touch_rects, _view.x, TOUCH_MARGIN_PAD
	))


func _rows_collide(step_y: int, touch_rects: Array[Rect2]) -> bool:
	var check_idx := 0
	for i in _option_rows.size():
		var is_back := str(_rows[i]["type"]) == "back"
		var y := _back_y() if is_back else LIST_START_Y + check_idx * step_y
		if not is_back:
			check_idx += 1
		var band := _band(y, touch_rects)
		if _required_row_width(_rows[i]) > band.y - band.x:
			return true
	return false


func _arrange_scrolled(touch_rects: Array[Rect2], selected_row: int, scroll_offset: int) -> int:
	var safe_top := MenuTouchFit.touch_safe_top(_view.y, touch_rects, TOUCH_MARGIN_PAD)
	var scroll_step := LIST_STEP_Y
	var avail := safe_top - LIST_START_Y - _text_h()
	var min_step := _text_h() + 2
	var max_vis := 1
	if avail >= 0:
		@warning_ignore("integer_division")
		max_vis = 1 + avail / scroll_step
		if max_vis < 2 and avail >= min_step:
			scroll_step = min_step
			@warning_ignore("integer_division")
			max_vis = 1 + avail / scroll_step
	var win := MenuTouchFit.compute_scroll_window(_option_rows.size(), selected_row, scroll_offset, max_vis)
	_visible_count = win.y
	for i in _option_rows.size():
		var vis := i >= win.x and i < win.x + win.y
		_option_rows[i].visible = vis
		if not vis:
			continue
		var y := LIST_START_Y + (i - win.x) * scroll_step
		var band := _band(y, touch_rects)
		_option_rows[i].layout(band.x + OptionRows.indent_of(_rows[i]), band.y, y)
	return win.x


func _required_row_width(row_def: Dictionary) -> int:
	var lbl_w := OptionRows.indent_of(row_def) + UiText.text_width(str(row_def["label"]))
	if str(row_def["type"]) != "cycle":
		return lbl_w
	var arrow_w := UiText.text_width(">")
	var value := str(_values[str(row_def["id"])])
	var val_w := maxi(UiText.text_width("16:10"), UiText.text_width(value))
	if OptionValues.bar_spec(str(row_def["id"])) != Vector3i.ZERO:
		val_w += UiOptionRow.bar_extra_width()
	return lbl_w + 4 + (arrow_w + UiOptionRow.ARROW_GAP) * 2 + val_w
