class_name SoundTestClassicView
extends Node2D
## Vista clásica de Sound Test (A90): dos pestañas, lista de filas con arrastre y
## rueda, panel de lo que suena y ayudas de teclas.
##
## Solo dibujo y lectura de teclado, mando y ratón. Recibe el estado ya calculado
## y avisa con señales: no cambia de escena, no suena, no guarda y no decide qué
## está bloqueado.

## Clic en una pestaña y paso a la anterior o la siguiente.
signal tab_selected(index: int)
signal tab_stepped(delta: int)
signal row_moved(delta: int)
signal row_activated(index: int)
## Primera fila que se quiere ver (rueda o arrastre).
signal scrolled(first_row: int)
signal accept_requested
signal back_requested

const MAX_VISIBLE_ROWS := 8
const ROW_STEP_Y := 16
const TAB_Y := 26
const LIST_TOP_Y := 44
const MARGIN_WIDE := 36
const MARGIN_CLASSIC := 16
const TAB_MARGIN_WIDE := 64
const TAB_MARGIN_CLASSIC := 36
const ARROW_TEXT := ">"
const ARROW_GAP := 4
const PANEL_NAME_BAR_GAP := 4
const BAR_TIME_GAP := 6
const PANEL_BOTTOM_PAD := 4
const LIST_PANEL_GAP := 6
const TOUCH_MARGIN_PAD := 4
const MIN_PANEL_WIDTH := 208
const DRAG_THRESHOLD_PX := 6.0

var missing_assets: Array[String] = []
## Rectángulo del encabezado, para que las ayudas no lo pisen.
var header_rect := Rect2()
## false en móvil: no se enseñan las ayudas de teclas.
var show_hints := true
## Lo que ocupan los botones táctiles de menú, si se ven: la vista los rodea.
var avoid_rects: Array[Rect2] = []

var _view := Vector2i.ZERO
var _items: Array[Dictionary] = []
var _selected := 0
var _first_row := 0
var _playing_id := ""

var _visible_row_count: int = MAX_VISIBLE_ROWS
var _content_left: int = MARGIN_WIDE
var _content_right: int = UiStyle.MENU_VIEW_WIDE.x - MARGIN_WIDE
var _text_left: int = MARGIN_WIDE
var _list_area_rect: Rect2 = Rect2()

var _drag_active := false
var _drag_start_y := 0.0
var _drag_start_scroll := 0
var _drag_moved := false

var _tab_labels: Array[String] = []
var _tab_bar: UiTabBar = null
var _list_root: Node2D = null
var _row_labels: Array[UiText] = []
var _playing_arrow: UiText = null
var _panel_root: Node2D = null
var _now_name_text: UiText = null
var _progress_bar: UiBar = null
var _time_cur_text: UiText = null
var _time_tot_text: UiText = null
var _input_hints: UiInputHints = null


func _init() -> void:
	_tab_bar = UiTabBar.new()
	_tab_bar.name = "TabBar"
	add_child(_tab_bar)
	_build_list()
	_build_panel()
	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)


func set_tabs(labels: Array[String], selected: int) -> void:
	if labels != _tab_labels:
		_tab_labels = labels.duplicate()
		_tab_bar.set_tabs(labels)
	_tab_bar.selected_index = selected


func set_list(items: Array[Dictionary], selected: int, first_row: int) -> void:
	_items = items
	_selected = selected
	_first_row = first_row
	_refresh_rows()


func set_playing(id: String) -> void:
	_playing_id = id
	_refresh_playing_arrow()


func set_playback(
	name: String, bar_value: int, time_cur: String, time_tot: String,
	_music_active: bool, _music_paused: bool
) -> void:
	_now_name_text.text = SoundTestText.fit_text_width(name, _max_text_width())
	set_progress(bar_value, time_cur, time_tot)


func set_progress(bar_value: int, time_cur: String, time_tot: String) -> void:
	_progress_bar.value = bar_value
	_time_cur_text.text = time_cur
	_time_tot_text.text = time_tot


func set_layout(view_size: Vector2i, _header_bottom: int) -> void:
	_view = view_size
	if _input_hints.visible:
		_input_hints.layout(view_size, header_rect)
	var bottom_limit := _layout_columns()
	_layout_list_and_panel(bottom_limit)
	_now_name_text.text = SoundTestText.fit_text_width(_now_name_text.text, _max_text_width())


func set_active(value: bool) -> void:
	visible = value
	_input_hints.visible = value and show_hints


func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return visible and _handle_button(event as InputEventMouseButton)
	if event is InputEventMouseMotion:
		if visible and _drag_active:
			_drag((event as InputEventMouseMotion).position)
			return true
		return false

	if UiInput.is_tab_prev(event):
		tab_stepped.emit(-1)
		return true
	if UiInput.is_tab_next(event):
		tab_stepped.emit(1)
		return true
	if UiInput.is_up(event):
		row_moved.emit(-1)
		return true
	if UiInput.is_down(event):
		row_moved.emit(1)
		return true
	if UiInput.is_left(event):
		row_moved.emit(-_visible_row_count)
		return true
	if UiInput.is_right(event):
		row_moved.emit(_visible_row_count)
		return true
	if UiInput.is_back(event):
		back_requested.emit()
		return true
	if UiInput.is_accept(event):
		accept_requested.emit()
		return true
	return false


func visible_row_count() -> int:
	return _visible_row_count


func tab_bar() -> UiTabBar:
	return _tab_bar


func progress_bar() -> UiBar:
	return _progress_bar


func now_name_node() -> UiText:
	return _now_name_text


func time_cur_node() -> UiText:
	return _time_cur_text


func time_tot_node() -> UiText:
	return _time_tot_text


func playing_arrow_node() -> UiText:
	return _playing_arrow


func input_hints() -> UiInputHints:
	return _input_hints


func row_hit_rect(slot_index: int) -> Rect2:
	if slot_index < 0 or slot_index >= _visible_row_count or slot_index >= _row_labels.size():
		return Rect2()
	var y := LIST_TOP_Y + slot_index * ROW_STEP_Y
	return Rect2(_content_left, y - 3, _content_right - _content_left, ROW_STEP_Y)


func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in _tab_bar.text_rects():
		if r.size != Vector2.ZERO:
			out.append(r)
	var texts: Array[UiText] = []
	texts.assign(_row_labels.slice(0, _visible_row_count))
	texts.append_array([_playing_arrow, _now_name_text])
	for text_node in texts:
		var tr := UiText.visible_rect(text_node)
		if tr.size != Vector2.ZERO:
			out.append(tr)
	if _progress_bar.visible:
		out.append(Rect2(_progress_bar.position, Vector2(UiStyle.BAR_WIDTH, UiStyle.BAR_HEIGHT)))
	for text_node: UiText in [_time_cur_text, _time_tot_text]:
		var time_r := UiText.visible_rect(text_node)
		if time_r.size != Vector2.ZERO:
			out.append(time_r)
	out.append_array(_input_hints.visible_rects())
	return out


func _build_list() -> void:
	_list_root = Node2D.new()
	_list_root.name = "List"
	add_child(_list_root)

	_playing_arrow = UiText.new()
	_playing_arrow.name = "PlayingArrow"
	_playing_arrow.text = ARROW_TEXT
	_playing_arrow.selected = true
	_playing_arrow.align = UiText.Align.LEFT
	_playing_arrow.visible = false
	_list_root.add_child(_playing_arrow)

	for i in MAX_VISIBLE_ROWS:
		var lbl := UiText.new()
		lbl.name = "Row%d" % i
		lbl.align = UiText.Align.LEFT
		_list_root.add_child(lbl)
		_row_labels.append(lbl)


func _build_panel() -> void:
	_panel_root = Node2D.new()
	_panel_root.name = "NowPlaying"
	add_child(_panel_root)

	_now_name_text = UiText.new()
	_now_name_text.name = "NowName"
	_now_name_text.align = UiText.Align.LEFT
	_panel_root.add_child(_now_name_text)

	_progress_bar = UiBar.new()
	_progress_bar.name = "ProgressBar"
	_progress_bar.selected = true
	_progress_bar.value = 0
	_panel_root.add_child(_progress_bar)

	_time_cur_text = UiText.new()
	_time_cur_text.name = "TimeCur"
	_time_cur_text.selected = true
	_time_cur_text.align = UiText.Align.LEFT
	_time_cur_text.text = "0:00"
	_panel_root.add_child(_time_cur_text)

	_time_tot_text = UiText.new()
	_time_tot_text.name = "TimeTot"
	_time_tot_text.selected = false
	_time_tot_text.align = UiText.Align.RIGHT
	_time_tot_text.text = "0:00"
	_panel_root.add_child(_time_tot_text)


func _width_factor() -> float:
	var wide := UiStyle.MENU_VIEW_WIDE.x
	var classic := UiStyle.MENU_VIEW_CLASSIC.x
	return clampf(float(_view.x - classic) / float(wide - classic), 0.0, 1.0)


## Coloca las pestañas y los márgenes laterales; devuelve el límite inferior.
func _layout_columns() -> int:
	var min_margin := ScreenMode.side_inset(_view) + PANEL_BOTTOM_PAD
	var wf := _width_factor()
	var base_margin := maxi(roundi(lerpf(float(MARGIN_CLASSIC), float(MARGIN_WIDE), wf)), min_margin)
	var tab_margin := maxi(roundi(lerpf(float(TAB_MARGIN_CLASSIC), float(TAB_MARGIN_WIDE), wf)), min_margin)
	_tab_bar.layout(_view.x, tab_margin, TAB_Y)

	var arrow_w := UiText.text_width(ARROW_TEXT)
	var left_edge := base_margin
	var right_edge := _view.x - base_margin
	var bottom_limit := ScreenMode.safe_rect(_view).end.y - PANEL_BOTTOM_PAD

	if _input_hints.visible:
		bottom_limit = mini(bottom_limit, _input_hints.top_y() - PANEL_BOTTOM_PAD)

	if not avoid_rects.is_empty():
		var half_x := float(_view.x) * 0.5
		var safe_left := left_edge
		var safe_right := right_edge
		var touch_top := _view.y
		for r in avoid_rects:
			touch_top = mini(touch_top, int(floorf(r.position.y)))
			if r.get_center().x < half_x:
				safe_left = maxi(safe_left, int(ceilf(r.end.x)) + TOUCH_MARGIN_PAD)
			else:
				safe_right = mini(safe_right, int(floorf(r.position.x)) - TOUCH_MARGIN_PAD)
		if safe_right - (safe_left + arrow_w + ARROW_GAP) >= MIN_PANEL_WIDTH:
			left_edge = safe_left
			right_edge = safe_right
		else:
			bottom_limit = mini(bottom_limit, touch_top - PANEL_BOTTOM_PAD)

	_content_left = left_edge
	_content_right = right_edge
	_text_left = _content_left + arrow_w + ARROW_GAP
	return bottom_limit


func _layout_list_and_panel(bottom_limit: int) -> void:
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var panel_h := text_h + PANEL_NAME_BAR_GAP + UiStyle.BAR_HEIGHT
	var panel_top := bottom_limit - panel_h
	var avail_list_h := panel_top - LIST_TOP_Y - LIST_PANEL_GAP
	if avail_list_h >= text_h:
		@warning_ignore("integer_division")
		_visible_row_count = clampi((avail_list_h - text_h) / ROW_STEP_Y + 1, 1, MAX_VISIBLE_ROWS)
	else:
		_visible_row_count = 1

	var list_h := (_visible_row_count - 1) * ROW_STEP_Y + text_h
	_list_area_rect = Rect2(_content_left, LIST_TOP_Y - 3, _content_right - _content_left, list_h + 6)

	for i in _row_labels.size():
		_row_labels[i].position = Vector2(_text_left, LIST_TOP_Y + i * ROW_STEP_Y)

	var bar_y := panel_top + text_h + PANEL_NAME_BAR_GAP
	@warning_ignore("integer_division")
	var time_y := bar_y + (UiStyle.BAR_HEIGHT - text_h) / 2
	_now_name_text.position = Vector2(_text_left, panel_top)
	_progress_bar.position = Vector2(_text_left, bar_y)
	_time_cur_text.position = Vector2(_text_left + UiStyle.BAR_WIDTH + BAR_TIME_GAP, time_y)
	_time_tot_text.position = Vector2(_content_right, time_y)


func _max_text_width() -> int:
	return maxi(0, _content_right - _text_left)


func _refresh_rows() -> void:
	var max_text_w := _max_text_width()
	for i in _row_labels.size():
		var lbl := _row_labels[i]
		var item_idx := _first_row + i
		if i >= _visible_row_count or item_idx < 0 or item_idx >= _items.size():
			lbl.visible = false
			continue
		lbl.visible = true
		lbl.text = SoundTestText.fit_text_width(str(_items[item_idx]["display_name"]), max_text_w)
		lbl.selected = (item_idx == _selected)
	_refresh_playing_arrow()


func _refresh_playing_arrow() -> void:
	_playing_arrow.visible = false
	if _playing_id == "":
		return
	for i in mini(_visible_row_count, _row_labels.size()):
		var item_idx := _first_row + i
		if item_idx >= 0 and item_idx < _items.size() and str(_items[item_idx]["id"]) == _playing_id:
			_playing_arrow.visible = true
			_playing_arrow.position = Vector2(_content_left, _row_labels[i].position.y)
			return


func _handle_button(mb: InputEventMouseButton) -> bool:
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
		scrolled.emit(_first_row - 1)
		return true
	if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
		scrolled.emit(_first_row + 1)
		return true
	if mb.button_index == MOUSE_BUTTON_LEFT:
		return _press(mb.position) if mb.pressed else _release(mb.position)
	return false


func _press(pos: Vector2) -> bool:
	var hit_tab := _tab_bar.hit_test(pos)
	if hit_tab >= 0:
		tab_selected.emit(hit_tab)
		return true
	if not _list_area_rect.has_point(pos):
		return false
	_drag_active = true
	_drag_start_y = pos.y
	_drag_start_scroll = _first_row
	_drag_moved = false
	return true


func _drag(pos: Vector2) -> void:
	var dy := pos.y - _drag_start_y
	if not _drag_moved and absf(dy) >= DRAG_THRESHOLD_PX:
		_drag_moved = true
	if not _drag_moved:
		return
	var delta_rows := int(roundf(-dy / float(ROW_STEP_Y)))
	var max_scroll := maxi(0, _items.size() - _visible_row_count)
	var next_scroll := clampi(_drag_start_scroll + delta_rows, 0, max_scroll)
	if next_scroll != _first_row:
		scrolled.emit(next_scroll)


## Soltar sin haber arrastrado activa la fila.
func _release(pos: Vector2) -> bool:
	if not _drag_active:
		return false
	_drag_active = false
	if _drag_moved:
		return true
	for i in _visible_row_count:
		if row_hit_rect(i).has_point(pos):
			var item_idx := _first_row + i
			if item_idx >= 0 and item_idx < _items.size():
				row_activated.emit(item_idx)
			return true
	return true
