class_name DataSelectClassicView
extends Node2D
## Vista clásica de Data Select (A112): fila horizontal desplazable de columnas,
## rectángulo de selección, flechas, indicador, confirmación de borrado y ayudas
## de teclas.
##
## Solo dibujo y lectura de teclado, mando y ratón (con el desplazamiento suave de
## la fila y su arrastre). Recibe el estado ya calculado (show_state) y avisa con
## señales: no cambia de escena, no suena, no guarda y no decide qué se puede.

## Ir a una columna (puede ser la ya elegida: la fila vuelve a encajar).
signal column_requested(column: int)
signal column_stepped(delta: int)
signal vertical_stepped(delta: int)
signal character_stepped(delta: int)
signal accept_requested
signal back_requested
## Cambiar entre NO y YES, y responder con un clic.
signal answer_toggled
signal answer_clicked(choice: int)

const DataSelectAssets := preload("res://menus/data_select/data_select_assets.gd")
const DataSelectCard := preload("res://menus/data_select/classic/data_select_card.gd")
const DataSelectChrome := preload("res://menus/data_select/classic/data_select_chrome.gd")
const SelectionFrame := preload("res://menus/data_select/classic/data_select_selection_frame.gd")

const COLUMN_PITCH := 124
const SUBPIXEL_SCALE := 256
const SCROLL_MAX_SPEED_SUB := 12 * SUBPIXEL_SCALE
const SCROLL_MIN_STEP_SUB := 2 * SUBPIXEL_SCALE
const SCROLL_DIVISOR := 4
const DRAG_THRESHOLD_PX := 8.0

const CARD_Y_WIDE := 36
const CARD_Y_CLASSIC := 34

## Rectángulo único de selección, dibujado por encima de la fila (A126).
const SELECTION_OFFSET := Vector2(4, -3)
const SELECTION_SIZE := Vector2(104, 177)
const SELECTION_OUTER_PX := 1
const SELECTION_MAIN_PX := 3
const SELECTION_INNER_PX := 1
const COLOR_SELECTION_GOLD := Color(0.97, 0.85, 0.0, 1.0)
const COLOR_SELECTION_DELETE := Color(0.88, 0.19, 0.19, 1.0)
const COLOR_SELECTION_DARK := Color(0.03, 0.03, 0.05, 1.0)

const MOUSE_POINTER_ID := -100

var missing_assets: Array[String] = []
## Rectángulo del encabezado, para que las ayudas no lo pisen.
var header_rect := Rect2()
## false en móvil: no se enseñan las ayudas de teclas.
var show_hints := true

var _assets: DataSelectAssets = null
var _state: Dictionary = {}
var _view := Vector2i.ZERO

## Posición de cámara en subpíxeles (0 = columna 0 centrada).
var _camera_x_sub: int = 0

## Estado de arrastre horizontal.
var _dragging := false
var _drag_moved := false
var _drag_pointer_id := 0
var _drag_start_x := 0.0
var _drag_start_cam_sub := 0

var _row_root: Node2D = null
var _cards: Array = []
var _selection_frame: SelectionFrame = null
var _chrome: DataSelectChrome = null
var _input_hints: UiInputHints = null


func build(assets: DataSelectAssets) -> void:
	_assets = assets
	_row_root = Node2D.new()
	_row_root.name = "CarouselRow"
	add_child(_row_root)

	for col in DataSelectColumns.COLUMN_COUNT:
		var card := DataSelectCard.new()
		card.name = "Column_%d" % col
		_row_root.add_child(card)
		card.setup(col, _assets)
		_cards.append(card)

	_selection_frame = SelectionFrame.new()
	_selection_frame.name = "SelectionFrame"
	_selection_frame.frame_size = SELECTION_SIZE
	_selection_frame.frame_color = COLOR_SELECTION_GOLD
	add_child(_selection_frame)

	_chrome = DataSelectChrome.new()
	_chrome.name = "Chrome"
	add_child(_chrome)
	_chrome.setup(_assets)

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)


## state: {cards: estados de columna en orden, selected, min_col, max_col,
## delete_mode, confirm_open, confirm_choice, confirm_title, confirm_hint,
## confirm_answers, confirm_danger}.
func show_state(state: Dictionary) -> void:
	_state = state
	var delete_mode := bool(state["delete_mode"])
	_selection_frame.frame_color = COLOR_SELECTION_DELETE if delete_mode else COLOR_SELECTION_GOLD
	var cards: Array = state["cards"]
	for col in _cards.size():
		_cards[col].configure(cards[col])
	_update_chrome()
	_position_row()


func set_layout(view_size: Vector2i, _header_bottom: int) -> void:
	_view = view_size
	_input_hints.layout(view_size, header_rect)
	var card_y := _card_top_y()
	for col in _cards.size():
		_cards[col].position = Vector2(col * COLUMN_PITCH, card_y)
	_selection_frame.position = Vector2(_center_offset_x(), card_y) + SELECTION_OFFSET
	_position_row()


func set_active(value: bool) -> void:
	_input_hints.visible = value and show_hints
	# Las ayudas cambian con el aparato en uso: se recolocan al sincronizar.
	if _input_hints.visible and _view != Vector2i.ZERO:
		_input_hints.layout(_view, header_rect)
	if value == visible:
		return
	visible = value
	_dragging = false


## Un paso del desplazamiento suave de la fila.
func step() -> void:
	if not _dragging:
		_step_camera_scroll()
	_position_row()


func snap_camera() -> void:
	_camera_x_sub = _target_camera_x_sub()
	_position_row()


func camera_x_px() -> float:
	return float(_camera_x_sub) / float(SUBPIXEL_SCALE)


func target_camera_x_px() -> float:
	return float(_target_camera_x_sub()) / float(SUBPIXEL_SCALE)


func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				return _on_pointer_down(mb.position, MOUSE_POINTER_ID)
			if _on_pointer_up(mb.position, MOUSE_POINTER_ID):
				return true
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging and _drag_pointer_id == MOUSE_POINTER_ID:
			if _on_pointer_move(mm.position, MOUSE_POINTER_ID):
				return true

	if bool(_state["confirm_open"]):
		return _handle_confirm_input(event)

	if UiInput.is_left(event):
		column_stepped.emit(-1)
		return true
	if UiInput.is_right(event):
		column_stepped.emit(1)
		return true
	if not bool(_state["delete_mode"]):
		if UiInput.is_up(event):
			vertical_stepped.emit(-1)
			return true
		if UiInput.is_down(event):
			vertical_stepped.emit(1)
			return true
		if UiInput.is_char_prev(event):
			character_stepped.emit(-1)
			return true
		if UiInput.is_char_next(event):
			character_stepped.emit(1)
			return true
	if UiInput.is_back(event):
		back_requested.emit()
		return true
	if UiInput.is_accept(event):
		accept_requested.emit()
		return true
	return false


func card_node(col: int) -> DataSelectCard:
	if col < 0 or col >= _cards.size():
		return null
	return _cards[col]


func card_screen_rect(col: int) -> Rect2:
	var card := card_node(col)
	if card == null:
		return Rect2()
	var r: Rect2 = card.card_rect_in_parent()
	return Rect2(_row_root.position + r.position, r.size)


func zone_arrow_up_screen_rect(col: int) -> Rect2:
	var card := card_node(col)
	return _in_row(card.zone_arrow_up_rect_in_parent()) if card != null else Rect2()


func zone_arrow_down_screen_rect(col: int) -> Rect2:
	var card := card_node(col)
	return _in_row(card.zone_arrow_down_rect_in_parent()) if card != null else Rect2()


func char_arrow_left_screen_rect(col: int) -> Rect2:
	var card := card_node(col)
	return _in_row(card.char_arrow_left_rect_in_parent()) if card != null else Rect2()


func char_arrow_right_screen_rect(col: int) -> Rect2:
	var card := card_node(col)
	return _in_row(card.char_arrow_right_rect_in_parent()) if card != null else Rect2()


func selection_frame_node() -> Node2D:
	return _selection_frame


func selection_frame_rect() -> Rect2:
	return Rect2(_selection_frame.position, _selection_frame.frame_size)


func selection_frame_local_rect() -> Rect2:
	return Rect2(SELECTION_OFFSET, SELECTION_SIZE)


func selection_frame_color() -> Color:
	return _selection_frame.frame_color


func chrome_node() -> DataSelectChrome:
	return _chrome


func input_hints() -> UiInputHints:
	return _input_hints


## Columnas, indicador y ayudas a la vista.
func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for col in _cards.size():
		out.append(card_screen_rect(col))
	out.append(_chrome.indicator_bar_rect())
	out.append_array(_input_hints.visible_rects())
	return out


func _in_row(r: Rect2) -> Rect2:
	return Rect2(_row_root.position + r.position, r.size) if r.size != Vector2.ZERO else Rect2()


func _card_top_y() -> int:
	return CARD_Y_CLASSIC if _view.y <= 224 else CARD_Y_WIDE


@warning_ignore("integer_division")
func _center_offset_x() -> int:
	return int((_view.x - DataSelectCard.CARD_W) / 2)


func _position_row() -> void:
	var cam_px := roundi(float(_camera_x_sub) / float(SUBPIXEL_SCALE))
	_row_root.position = Vector2(_center_offset_x() - cam_px, 0)


func _target_camera_x_sub() -> int:
	return int(_state.get("selected", 0)) * COLUMN_PITCH * SUBPIXEL_SCALE


func _step_camera_scroll() -> void:
	var target := _target_camera_x_sub()
	var diff := target - _camera_x_sub
	if diff == 0:
		return
	if absi(diff) <= SCROLL_MIN_STEP_SUB:
		_camera_x_sub = target
		return
	@warning_ignore("integer_division")
	var delta := diff / SCROLL_DIVISOR
	if delta > 0:
		delta = clampi(delta, SCROLL_MIN_STEP_SUB, SCROLL_MAX_SPEED_SUB)
	else:
		delta = clampi(delta, -SCROLL_MAX_SPEED_SUB, -SCROLL_MIN_STEP_SUB)
	if absi(delta) >= absi(diff):
		_camera_x_sub = target
	else:
		_camera_x_sub += delta


@warning_ignore("integer_division")
func _update_chrome() -> void:
	var slot_summary: Array[Dictionary] = []
	var cards: Array = _state["cards"]
	for col in range(DataSelectColumns.COL_FIRST_SLOT, DataSelectColumns.COL_LAST_SLOT + 1):
		slot_summary.append({
			"occupied": bool(cards[col].get("occupied", false)),
			"game_complete": bool(cards[col].get("game_complete", false)),
		})
	_chrome.update_state({
		"view_size": _view,
		"safe_rect": ScreenMode.safe_rect(_view),
		"card_center_y": _card_top_y() + int(DataSelectCard.CARD_H / 2),
		"selected_col": _state["selected"],
		"min_col": _state["min_col"],
		"max_col": _state["max_col"],
		"delete_mode": _state["delete_mode"],
		"confirm_open": _state["confirm_open"],
		"confirm_choice": _state["confirm_choice"],
		"confirm_title": _state["confirm_title"],
		"confirm_hint": _state["confirm_hint"],
		"confirm_answers": _state["confirm_answers"],
		"confirm_danger": _state["confirm_danger"],
		"slots": slot_summary,
	})


func _handle_confirm_input(event: InputEvent) -> bool:
	if UiInput.is_left(event) or UiInput.is_right(event) or UiInput.is_up(event) or UiInput.is_down(event):
		answer_toggled.emit()
		return true
	if UiInput.is_back(event):
		back_requested.emit()
		return true
	if UiInput.is_accept(event):
		accept_requested.emit()
		return true
	return false


func _on_pointer_down(pos: Vector2, pointer_id: int) -> bool:
	if bool(_state["confirm_open"]):
		if _chrome.button_no_rect().has_point(pos):
			answer_clicked.emit(0)
			return true
		if _chrome.button_yes_rect().has_point(pos):
			answer_clicked.emit(1)
			return true
		return false

	var ind_col: int = _chrome.indicator_hit_column(pos)
	if ind_col >= 0:
		if ind_col >= int(_state["min_col"]) and ind_col <= int(_state["max_col"]):
			column_requested.emit(ind_col)
		return true

	if _chrome.left_arrow_hit_rect().has_point(pos):
		column_stepped.emit(-1)
		return true
	if _chrome.right_arrow_hit_rect().has_point(pos):
		column_stepped.emit(1)
		return true

	if not _dragging:
		_dragging = true
		_drag_moved = false
		_drag_pointer_id = pointer_id
		_drag_start_x = pos.x
		_drag_start_cam_sub = _camera_x_sub
		return true
	return false


func _on_pointer_move(pos: Vector2, pointer_id: int) -> bool:
	if not _dragging or pointer_id != _drag_pointer_id:
		return false
	var dx := pos.x - _drag_start_x
	if absf(dx) >= DRAG_THRESHOLD_PX:
		_drag_moved = true
	if _drag_moved:
		var min_sub := int(_state["min_col"]) * COLUMN_PITCH * SUBPIXEL_SCALE
		var max_sub := int(_state["max_col"]) * COLUMN_PITCH * SUBPIXEL_SCALE
		var raw_sub := _drag_start_cam_sub - roundi(dx * float(SUBPIXEL_SCALE))
		_camera_x_sub = clampi(raw_sub, min_sub, max_sub)
		_position_row()
	return true


func _on_pointer_up(pos: Vector2, pointer_id: int) -> bool:
	if not _dragging or pointer_id != _drag_pointer_id:
		return false
	var was_drag := _drag_moved
	_dragging = false
	_drag_moved = false

	if was_drag:
		var raw_col := roundi((float(_camera_x_sub) / float(SUBPIXEL_SCALE)) / float(COLUMN_PITCH))
		column_requested.emit(clampi(raw_col, int(_state["min_col"]), int(_state["max_col"])))
		return true

	return _handle_tap(pos)


func _handle_tap(pos: Vector2) -> bool:
	var selected := int(_state["selected"])
	if not bool(_state["delete_mode"]):
		if zone_arrow_up_screen_rect(selected).has_point(pos):
			vertical_stepped.emit(-1)
			return true
		if zone_arrow_down_screen_rect(selected).has_point(pos):
			vertical_stepped.emit(1)
			return true
		if char_arrow_left_screen_rect(selected).has_point(pos):
			character_stepped.emit(-1)
			return true
		if char_arrow_right_screen_rect(selected).has_point(pos):
			character_stepped.emit(1)
			return true

	for col in DataSelectColumns.COLUMN_COUNT:
		if card_screen_rect(col).has_point(pos):
			if col < int(_state["min_col"]) or col > int(_state["max_col"]):
				return true
			if col == selected:
				accept_requested.emit()
			else:
				column_requested.emit(col)
			return true
	return false
