class_name SoundTestTouchView
extends Node2D
## Vista táctil de Sound Test (A216): dos pestañas en placas, lista en placas
## con arrastre e inercia, barra de posición y panel de reproducción.
##
## Solo dibujo y gestos. Recibe el estado ya calculado y avisa con señales: no
## cambia de escena, no suena, no guarda y no decide qué está bloqueado.

signal tab_selected(index: int)
signal row_activated(index: int)
signal playback_pressed
signal back_requested
## Primera fila visible de la lista, cuando el desplazamiento cambia.
signal scrolled(first_row: int)
## Avisa al tocar volver; back_requested llega al acabar el parpadeo.
signal back_tapped
## Cursor del mando (A221): fila arriba o abajo, o salto a pestañas y medallón.
signal row_moved(delta: int)
signal cursor_moved

## Dónde está el cursor del mando.
enum Focus { LIST, TABS, MEDAL }

const ZONE_DIR := "res://assets/ui/zonas/"
## El catálogo de audio no dice a qué zona pertenece cada pista: imagen fija.
const MEDAL_IMAGE := ZONE_DIR + "cyber_city.png"

const MARGIN := 4
const RIGHT_MARGIN := 4
const RIGHT_GAP := 6
const SCROLL_GAP := 3
const SCROLL_W := 7
const TAB_GAP := 4
const TAB_TOP_GAP := 6
const LIST_TOP_GAP := 6
const ROW_GAP := 2
const PANEL_GAP := 2
const BACK_RADIUS := 19
const BACK_FROM_CORNER := 27
const TAB_HEIGHT := 30
const ROW_HEIGHT := 28
## Deja libres los cuadros del borde izquierdo de la placa elegida.
const ROW_TEXT_PAD := 16
const ROW_TEXT_PAD_RIGHT := 4
const MIN_RIGHT_COL := 112
const MAX_RIGHT_COL := 160
const RIGHT_COL_RATIO := 0.4
const MAX_MEDAL_RADIUS := 48

var missing_assets: Array[String] = []
## true: enseña la fila del cursor del mando. Con el dedo solo se marca la pista
## que suena.
var show_cursor := false:
	set(value):
		if value != show_cursor:
			show_cursor = value
			_refresh_cursor()
var _focus := Focus.LIST
var _playing_id := ""
var _blink := TouchBlink.new()

var _view := Vector2i.ZERO
var _safe := Rect2i()
var _header_bottom := 0

var _items: Array[Dictionary] = []
var _selected := 0
var _tab := 0
var _tab_labels: Array[String] = ["MUSIC", "SOUNDS"]
var _now_name := ""
var _now_bar := 0
var _now_time_cur := "0:00"
var _now_time_tot := "0:00"
## Suena música (no un efecto) y no está en pausa: el medallón enseña pausa.
var _music_active := false
var _music_paused := false

var _gesture := TouchGesture.new()
var _motion := ScrollMotion.new()
var _configured_count := -1
var _configured_row_step := 0.0
var _configured_viewport := 0.0

var _left_x := 0
var _list_w := 0
var _row_w := 0
var _list_top := 0
var _list_h := 0
var _row_h := ROW_HEIGHT
var _row_step := ROW_HEIGHT + ROW_GAP
var _slots := 0
var _tab_y := 0
var _tab_h := TAB_HEIGHT
var _tab_w := 0
var _right_x := 0
var _right_w := MIN_RIGHT_COL
var _medal_cx := 0
var _medal_cy := 0
var _medal_r := 25
var _name_y := 0
var _bar_x := 0
var _bar_y := 0
var _times_y := 0
var _scroll_x := 0
var _scroll_h := 0

var _tabs_root: Node2D = null
var _tab_items: Array[Dictionary] = []
var _list_clip: Control = null
var _list_root: Node2D = null
var _row_items: Array[Dictionary] = []
var _row_indices: Array[int] = []
var _scroll_bar: ScrollIndicator = null
var _medal: TouchMedal = null
var _medal_icon: IconPiece = null
var _now_name_text: UiText = null
var _progress_bar: UiBar = null
var _time_cur_text: UiText = null
var _time_tot_text: UiText = null
var _back: TouchRoundButton = null

enum PressKind { NONE, BACK, MEDAL, TAB, ROW }
var _press_kind := PressKind.NONE
var _press_index := -1
var _pressed_piece: TouchPiece = null
var _tap_blocked := false
var _list_dragging := false
var _last_revealed := -1


## Indicador de posición de la lista: puntos del carril y del pulgar.
class ScrollIndicator extends TouchPiece:
	const DOT_STEP := 7
	const WIDTH := 7

	var _dots := 1
	var _thumb_start := 0
	var _thumb_len := 1

	func set_metrics(track_h: int, content: int, visible: int, position: float, max_position: float) -> void:
		@warning_ignore("integer_division")
		_dots = maxi(1, track_h / DOT_STEP)
		var ratio := clampf(float(visible) / float(maxi(content, 1)), 0.0, 1.0)
		_thumb_len = clampi(roundi(float(_dots) * ratio), 1, _dots)
		var frac := clampf(position / max_position, 0.0, 1.0) if max_position > 0.0 else 0.0
		_thumb_start = clampi(roundi(float(_dots - _thumb_len) * frac), 0, _dots - _thumb_len)
		queue_redraw()

	func logical_rect() -> Rect2:
		return Rect2(0, 0, WIDTH, float(_dots * DOT_STEP))

	func blits() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for i in _dots:
			var piece := "punto_activo" if i >= _thumb_start and i < _thumb_start + _thumb_len else "punto"
			add_piece(out, piece, Vector2(WIDTH * 0.5, float(i * DOT_STEP) + DOT_STEP * 0.5))
		return out


## Icono de una pieza sobre el medallón (reproducir o pausa).
class IconPiece extends TouchPiece:
	var _piece := ""

	func set_piece(value: String) -> void:
		if _piece == value:
			return
		_piece = value
		queue_redraw()

	func piece() -> String:
		return _piece

	func logical_rect() -> Rect2:
		if _piece == "":
			return Rect2()
		return Rect2(-TouchAssets.anchor(_piece), TouchAssets.size(_piece))

	func blits() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		if _piece != "":
			add_piece(out, _piece, Vector2.ZERO)
		return out


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_nodes()
	_gesture.pressed.connect(_on_pressed)
	_gesture.tapped.connect(_on_tapped)
	_gesture.drag_started.connect(_on_drag_started)
	_gesture.dragged.connect(_on_dragged)
	_gesture.drag_ended.connect(_on_drag_ended)
	_gesture.cancelled.connect(_on_cancelled)


## Lo mismo que SoundTestScreen.fit_text_width(): recorta al ancho disponible.
static func sanitize_name(raw: String) -> String:
	UiStyle.ensure_loaded()
	var upper := raw.to_upper()
	var out := ""
	for i in upper.length():
		var ch := upper.substr(i, 1)
		out += ch if (ch == " " or UiStyle.has_glyph(ch)) else " "
	return out.strip_edges()


static func format_time(seconds: float) -> String:
	var total := maxi(int(floorf(maxf(seconds, 0.0))), 0)
	@warning_ignore("integer_division")
	return "%d:%02d" % [total / 60, total % 60]


static func fit_text_width(text: String, max_width: int) -> String:
	if max_width <= 0 or text == "":
		return ""
	if UiText.text_width(text) <= max_width:
		return text
	var trimmed := text
	while trimmed.length() > 0 and UiText.text_width(trimmed) > max_width:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	return trimmed.strip_edges(false, true)


func set_layout(view_size: Vector2i, header_bottom: int) -> void:
	var safe := ScreenMode.safe_rect(view_size)
	if view_size == _view and safe == _safe and header_bottom == _header_bottom:
		return
	cancel_gesture()
	_view = view_size
	_safe = safe
	_header_bottom = header_bottom
	_apply_layout()


func set_tabs(labels: Array[String], selected: int) -> void:
	_tab_labels = labels
	_tab = clampi(selected, 0, maxi(_tab_labels.size() - 1, 0))
	_refresh_tabs()


func set_list(items: Array[Dictionary], selected: int, _first_row: int) -> void:
	_items = items
	_selected = clampi(selected, 0, maxi(_items.size() - 1, 0))
	if _view == Vector2i.ZERO:
		return
	var reconfigured := _sync_motion_config()
	if reconfigured or _selected != _last_revealed:
		_motion.reveal(_selected)
		_last_revealed = _selected
	_refresh_rows()
	_refresh_scroll_bar()


## Datos ya calculados por la pantalla: nombre, segmentos de la barra, tiempos y
## si lo que suena es música (y si está en pausa).
func set_playback(
	name: String, bar_value: int, time_cur: String, time_tot: String,
	music_active: bool, music_paused: bool
) -> void:
	_now_name = name
	_now_bar = bar_value
	_now_time_cur = time_cur
	_now_time_tot = time_tot
	_music_active = music_active
	_music_paused = music_paused
	_refresh_playback()


func set_active(value: bool) -> void:
	if visible == value:
		return
	cancel_gesture()
	visible = value
	if value:
		_motion.reveal(_selected)
		_refresh_all()


func set_playing(id: String) -> void:
	if id == _playing_id:
		return
	_playing_id = id
	_refresh_rows()


func focus() -> Focus:
	return _focus


func is_blinking() -> bool:
	return _blink.is_running()


## Mando (A221): la lista, encima las pestañas y a la derecha el medallón.
## Atrás lo resuelve la pantalla.
func handle_pad(event: InputEvent) -> bool:
	if _blink.is_running():
		return true
	if UiInput.is_tab_prev(event) or UiInput.is_tab_next(event):
		_step_tab(-1 if UiInput.is_tab_prev(event) else 1)
		return true
	var vertical := -1 if UiInput.is_up(event) else (1 if UiInput.is_down(event) else 0)
	var horizontal := -1 if UiInput.is_left(event) else (1 if UiInput.is_right(event) else 0)
	var accept := UiInput.is_accept(event)
	if vertical == 0 and horizontal == 0 and not accept:
		return false
	match _focus:
		Focus.LIST:
			if accept:
				row_activated.emit(_selected)
			elif horizontal > 0:
				_move_focus(Focus.MEDAL)
			elif vertical < 0 and _selected == 0:
				_move_focus(Focus.TABS)
			elif vertical != 0:
				row_moved.emit(vertical)
		Focus.TABS:
			if horizontal != 0:
				_step_tab(horizontal)
			elif vertical > 0 or accept:
				_move_focus(Focus.LIST)
		Focus.MEDAL:
			if accept:
				playback_pressed.emit()
			elif horizontal < 0:
				_move_focus(Focus.LIST)
	return true


func _step_tab(delta: int) -> void:
	tab_selected.emit(posmod(_tab + delta, _tab_labels.size()))


func _move_focus(value: Focus) -> void:
	_focus = value
	_refresh_cursor()
	cursor_moved.emit()


## El medallón bajo el cursor se ve como elegido.
func _refresh_cursor() -> void:
	_medal.set_selected(show_cursor and _focus == Focus.MEDAL)
	_refresh_rows()


func cancel_gesture() -> void:
	_blink.cancel()
	_gesture.cancel()
	_clear_press()
	if _list_dragging:
		_motion.end_drag(0.0)
		_list_dragging = false


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if _blink.is_running():
		return true
	return _gesture.handle_event(event)


func advance(delta: float) -> void:
	_gesture.advance(delta)
	_blink.advance(delta)
	if _motion.advance(delta):
		_refresh_rows()
		_refresh_scroll_bar()
		_emit_scroll()
	for item in _tab_items:
		(item["plate"] as TouchPlate).advance(delta)
	for item in _row_items:
		(item["plate"] as TouchPlate).advance(delta)


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE:
			cancel_gesture()


func scroll_position() -> float:
	return _motion.position()


func row_height() -> int:
	return _row_h


func row_step() -> int:
	return _row_step


func row_slots() -> int:
	return _row_items.size()


func row_plate(slot: int) -> TouchPlate:
	return _row_items[slot]["plate"] as TouchPlate


func row_label(slot: int) -> UiText:
	return _row_items[slot]["label"] as UiText


func row_item_index(slot: int) -> int:
	if slot < 0 or slot >= _row_indices.size():
		return -1
	return _row_indices[slot]


func row_global_rect(slot: int) -> Rect2:
	if slot < 0 or slot >= _row_items.size():
		return Rect2()
	var plate: TouchPlate = _row_items[slot]["plate"]
	if not plate.visible:
		return Rect2()
	return Rect2(Vector2(_list_clip.position) + plate.position, plate.logical_rect().size)


func tab_plate(index: int) -> TouchPlate:
	return _tab_items[index]["plate"] as TouchPlate


func tab_label(index: int) -> UiText:
	return _tab_items[index]["label"] as UiText


func tab_global_rect(index: int) -> Rect2:
	return _placed(tab_plate(index))


func medal() -> TouchMedal:
	return _medal


func medal_icon() -> IconPiece:
	return _medal_icon


func medal_global_rect() -> Rect2:
	return _placed(_medal)


func now_name_node() -> UiText:
	return _now_name_text


func progress_bar() -> UiBar:
	return _progress_bar


func time_cur_node() -> UiText:
	return _time_cur_text


func time_tot_node() -> UiText:
	return _time_tot_text


func back_button() -> TouchRoundButton:
	return _back


func scroll_indicator() -> ScrollIndicator:
	return _scroll_bar


func list_rect() -> Rect2:
	if _list_clip == null:
		return Rect2()
	return Rect2(_list_clip.position, _list_clip.size)


## Todo lo legible o tocable que se ve, en coordenadas de la vista.
func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for item in _tab_items:
		out.append(_placed(item["plate"] as TouchPlate))
	var clip := list_rect()
	for slot in _row_items.size():
		var plate: TouchPlate = _row_items[slot]["plate"]
		var r := row_global_rect(slot)
		if plate.visible and clip.encloses(r):
			out.append(r)
	out.append(_placed(_scroll_bar))
	out.append(_placed(_medal))
	var nr := _text_rect(_now_name_text)
	if nr.size != Vector2.ZERO:
		out.append(nr)
	if _progress_bar.visible:
		out.append(Rect2(_progress_bar.position, Vector2(UiStyle.BAR_WIDTH, UiStyle.BAR_HEIGHT)))
	var cr := _text_rect(_time_cur_text)
	if cr.size != Vector2.ZERO:
		out.append(cr)
	var tr := _text_rect(_time_tot_text)
	if tr.size != Vector2.ZERO:
		out.append(tr)
	out.append(_placed(_back))
	return out


func _build_nodes() -> void:
	_tabs_root = Node2D.new()
	_tabs_root.name = "Tabs"
	add_child(_tabs_root)
	for i in _tab_labels.size():
		var plate := TouchPlate.new()
		plate.name = "Tab%d" % i
		_tabs_root.add_child(plate)
		var label := UiText.new()
		label.name = "TabLabel%d" % i
		label.text = _tab_labels[i]
		label.align = UiText.Align.CENTER
		plate.add_child(label)
		_tab_items.append({"plate": plate, "label": label})

	_list_clip = Control.new()
	_list_clip.name = "ListViewport"
	_list_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_clip.clip_contents = true
	add_child(_list_clip)
	_list_root = Node2D.new()
	_list_root.name = "List"
	_list_clip.add_child(_list_root)

	_scroll_bar = ScrollIndicator.new()
	_scroll_bar.name = "ScrollBar"
	add_child(_scroll_bar)

	_medal = TouchMedal.new()
	_medal.name = "Medal"
	_medal.set_image(_load_texture(MEDAL_IMAGE))
	add_child(_medal)
	_medal_icon = IconPiece.new()
	_medal_icon.name = "PlayIcon"
	_medal.add_child(_medal_icon)

	_now_name_text = UiText.new()
	_now_name_text.name = "NowName"
	_now_name_text.align = UiText.Align.CENTER
	add_child(_now_name_text)

	_progress_bar = UiBar.new()
	_progress_bar.name = "Progress"
	_progress_bar.selected = true
	add_child(_progress_bar)

	_time_cur_text = UiText.new()
	_time_cur_text.name = "TimeCur"
	_time_cur_text.align = UiText.Align.LEFT
	_time_cur_text.text = "0:00"
	add_child(_time_cur_text)

	_time_tot_text = UiText.new()
	_time_tot_text.name = "TimeTot"
	_time_tot_text.align = UiText.Align.RIGHT
	_time_tot_text.text = "0:00"
	add_child(_time_tot_text)

	_back = TouchRoundButton.new()
	_back.name = "Back"
	_back.set_radius(BACK_RADIUS)
	_back.set_icon("volver")
	add_child(_back)


func _apply_layout() -> void:
	if _view == Vector2i.ZERO:
		return
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var left := _safe.position.x + MARGIN
	var right := _safe.end.x - RIGHT_MARGIN
	var top := maxi(_header_bottom + TAB_TOP_GAP, _safe.position.y + 2)
	var bottom := _safe.end.y - MARGIN

	_right_w = clampi(roundi(float(_safe.size.x) * RIGHT_COL_RATIO), MIN_RIGHT_COL, MAX_RIGHT_COL)
	_right_x = right - _right_w
	var left_w := maxi(_right_x - RIGHT_GAP - SCROLL_W - SCROLL_GAP - left, 32)
	_left_x = left
	_list_w = left_w
	@warning_ignore("integer_division")
	_row_w = maxi(TouchPlate.MIN_WIDTH, (left_w / 4) * 4)
	_scroll_x = left + left_w + SCROLL_GAP

	_tab_y = top
	_tab_h = _nearest_plate_height(TAB_HEIGHT)
	@warning_ignore("integer_division")
	_tab_w = maxi(TouchPlate.MIN_WIDTH, ((_list_w - TAB_GAP) / 2 / 4) * 4)
	var tabs_total := 2 * _tab_w + TAB_GAP
	@warning_ignore("integer_division")
	var tabs_x := _left_x + maxi(0, (_list_w - tabs_total) / 2)
	for i in _tab_items.size():
		var plate: TouchPlate = _tab_items[i]["plate"]
		plate.set_size(_tab_w, _tab_h)
		plate.position = Vector2(tabs_x + i * (_tab_w + TAB_GAP), _tab_y)
		var label: UiText = _tab_items[i]["label"]
		@warning_ignore("integer_division")
		label.position = Vector2(_tab_w / 2, (_tab_h - text_h) / 2)

	_list_top = _tab_y + _tab_h + LIST_TOP_GAP
	_list_h = maxi(bottom - _list_top, text_h)
	_list_clip.position = Vector2(_left_x, _list_top)
	_list_clip.size = Vector2(_list_w, _list_h)
	_scroll_h = _list_h

	_row_h = _nearest_plate_height(ROW_HEIGHT)
	if _row_h > _list_h:
		var plate_sizes := TouchAssets.sizes_of("placa_reflejo_", "")
		_row_h = plate_sizes[0] if not plate_sizes.is_empty() else maxi(int(_list_h), 2)
	_row_step = _row_h + ROW_GAP
	@warning_ignore("integer_division")
	var slots := _list_h / _row_step + 2
	if slots != _slots:
		_rebuild_slots(slots)
	for item in _row_items:
		var row_plate_node: TouchPlate = item["plate"]
		var row_label_node: UiText = item["label"]
		row_plate_node.set_size(_row_w, _row_h)
		@warning_ignore("integer_division")
		row_label_node.position = Vector2(
			ROW_TEXT_PAD, (_row_h - UiStyle.glyph_height() - 2 * UiStyle.TEXT_BOX_PAD) / 2
		)

	var back_center := Vector2(_safe.end) - Vector2(BACK_FROM_CORNER, BACK_FROM_CORNER)
	_back.position = back_center

	@warning_ignore("integer_division")
	var medal_room := mini(MAX_MEDAL_RADIUS, (_right_w - 2) / 2)
	var below := text_h + PANEL_GAP + UiStyle.BAR_HEIGHT + PANEL_GAP + text_h
	var limit_y := mini(_safe.end.y - MARGIN, int(back_center.y) - BACK_RADIUS - PANEL_GAP)
	var avail_h := limit_y - top
	@warning_ignore("integer_division")
	var by_height := (avail_h - below) / 2
	var want_r := mini(medal_room, by_height)
	_medal_r = 0
	for radius in TouchAssets.sizes_of("medallon_aro_", "_normal"):
		if radius <= want_r:
			_medal_r = maxi(_medal_r, radius)
	if _medal_r == 0:
		_medal_r = TouchAssets.nearest(maxi(want_r, 1), TouchAssets.sizes_of("medallon_aro_", "_normal"))
	_medal_r = maxi(_medal_r, 1)
	_medal.set_radius(_medal_r)
	_medal_r = _medal.radius()
	@warning_ignore("integer_division")
	_medal_cx = _right_x + _right_w / 2
	_medal_cy = top + _medal_r
	_medal.position = Vector2(_medal_cx, _medal_cy)

	_name_y = _medal_cy + _medal_r + PANEL_GAP
	@warning_ignore("integer_division")
	_bar_x = _medal_cx - UiStyle.BAR_WIDTH / 2
	_bar_y = _name_y + text_h + PANEL_GAP
	_times_y = _bar_y + UiStyle.BAR_HEIGHT + PANEL_GAP

	_now_name_text.position = Vector2(_medal_cx, _name_y)
	_progress_bar.position = Vector2(_bar_x, _bar_y)
	_time_cur_text.position = Vector2(_bar_x, _times_y)
	_time_tot_text.position = Vector2(_bar_x + UiStyle.BAR_WIDTH, _times_y)

	_sync_motion_config()
	_refresh_all()


func _nearest_plate_height(want: int) -> int:
	var sizes := TouchAssets.sizes_of("placa_reflejo_", "")
	if sizes.is_empty():
		return maxi(want, 2)
	return TouchAssets.nearest(want, sizes)


func _rebuild_slots(count: int) -> void:
	for item in _row_items:
		var plate: TouchPlate = item["plate"]
		_list_root.remove_child(plate)
		plate.free()
	_row_items.clear()
	_row_indices.clear()
	_slots = maxi(count, 0)
	for i in _slots:
		var plate := TouchPlate.new()
		plate.name = "Row%d" % i
		_list_root.add_child(plate)
		var label := UiText.new()
		label.name = "RowLabel%d" % i
		label.align = UiText.Align.LEFT
		plate.add_child(label)
		_row_items.append({"plate": plate, "label": label})
		_row_indices.append(-1)


## Solo reconfigura si cambió el número de filas, su separación o el alto
## visible: configure() coloca la posición de golpe y el movimiento saltaría.
func _sync_motion_config() -> bool:
	if _configured_count == _items.size() \
			and is_equal_approx(_configured_row_step, float(_row_step)) \
			and is_equal_approx(_configured_viewport, float(_list_h)):
		return false
	_motion.configure(_items.size(), float(_row_step), float(_list_h))
	_configured_count = _items.size()
	_configured_row_step = float(_row_step)
	_configured_viewport = float(_list_h)
	return true


func _refresh_all() -> void:
	_refresh_tabs()
	_refresh_rows()
	_refresh_scroll_bar()
	_refresh_playback()
	_refresh_medal_icon()


func _refresh_tabs() -> void:
	for i in _tab_items.size():
		var plate: TouchPlate = _tab_items[i]["plate"]
		var label: UiText = _tab_items[i]["label"]
		label.text = _tab_labels[i] if i < _tab_labels.size() else ""
		label.selected = i == _tab
		plate.set_state(TouchPlate.State.SELECTED if i == _tab else TouchPlate.State.NORMAL)


func _refresh_rows() -> void:
	var pos := _motion.position()
	@warning_ignore("integer_division")
	var first := int(floor(pos / float(_row_step)))
	var frac := pos - float(first * _row_step)
	var max_w := maxi(0, _row_w - ROW_TEXT_PAD - ROW_TEXT_PAD_RIGHT)
	for slot in _row_items.size():
		var plate: TouchPlate = _row_items[slot]["plate"]
		var label: UiText = _row_items[slot]["label"]
		var index := first + slot
		_row_indices[slot] = index if index >= 0 and index < _items.size() else -1
		plate.position = Vector2(0, float(slot * _row_step) - frac)
		plate.visible = index >= 0 and index < _items.size()
		var chosen := false
		if plate.visible:
			chosen = (_playing_id != "" and str(_items[index].get("id", "")) == _playing_id) \
					or (show_cursor and _focus == Focus.LIST and index == _selected)
		plate.set_state(TouchPlate.State.SELECTED if chosen else TouchPlate.State.NORMAL)
		if not plate.visible:
			label.text = ""
			continue
		label.text = fit_text_width(str(_items[index].get("display_name", "")), max_w)
		label.selected = chosen


func _refresh_scroll_bar() -> void:
	_scroll_bar.position = Vector2(_scroll_x, _list_top)
	_scroll_bar.set_metrics(
		_scroll_h,
		_items.size(),
		maxi(1, int(floor(float(_list_h) / float(_row_step)))),
		_motion.position(),
		_motion.max_scroll()
	)


func _refresh_playback() -> void:
	if _now_name_text == null:
		return
	var max_w := maxi(0, _right_w - 2)
	_now_name_text.text = fit_text_width(_now_name, max_w)
	_progress_bar.value = _now_bar
	_time_cur_text.text = _now_time_cur
	_time_tot_text.text = _now_time_tot
	_refresh_medal_icon()


func _refresh_medal_icon() -> void:
	if _medal_icon == null or _medal == null:
		return
	var show_pause := _music_active and not _music_paused
	_medal_icon.set_piece("icono_pausa" if show_pause else "icono_reproducir")
	var sink := TouchMedal.PRESS_SINK if _medal.is_pressed() else 0.0
	_medal_icon.position = Vector2(0, sink)


func _emit_scroll() -> void:
	@warning_ignore("integer_division")
	var first := int(floor(_motion.position() / float(_row_step)))
	scrolled.emit(first)


func _tab_at(pos: Vector2) -> int:
	for i in _tab_items.size():
		if tab_plate(i).hit_rect().has_point(pos):
			return i
	return -1


func _row_at(pos: Vector2) -> int:
	if not Rect2(_left_x, _list_top, _row_w, _list_h).has_point(pos):
		return -1
	var y := pos.y - _list_top + _motion.position()
	@warning_ignore("integer_division")
	var index := int(floor(y / float(_row_step)))
	if index < 0 or index >= _items.size():
		return -1
	return index


func _slot_for_index(index: int) -> int:
	@warning_ignore("integer_division")
	var first := int(floor(_motion.position() / float(_row_step)))
	var slot := index - first
	return slot if slot >= 0 and slot < _row_items.size() else -1


func _set_pressed_piece(piece: TouchPiece) -> void:
	if _pressed_piece != null and is_instance_valid(_pressed_piece):
		_pressed_piece.set_pressed(false)
	_pressed_piece = piece
	if _pressed_piece != null:
		_pressed_piece.set_pressed(true)


func _clear_press() -> void:
	_set_pressed_piece(null)
	_press_kind = PressKind.NONE
	_press_index = -1


func _on_pressed(pos: Vector2) -> void:
	_clear_press()
	_tap_blocked = false
	if _back.hit_rect().has_point(pos):
		_press_kind = PressKind.BACK
		_set_pressed_piece(_back)
	elif _medal.hit_rect().has_point(pos):
		_press_kind = PressKind.MEDAL
		_set_pressed_piece(_medal)
	else:
		var tab := _tab_at(pos)
		if tab >= 0:
			_press_kind = PressKind.TAB
			_press_index = tab
			_set_pressed_piece(tab_plate(tab))
		elif list_rect().has_point(pos):
			_press_kind = PressKind.ROW
			_press_index = _row_at(pos)
			_tap_blocked = _motion.press()
			if _press_index >= 0:
				var slot := _slot_for_index(_press_index)
				if slot >= 0:
					_set_pressed_piece(row_plate(slot))
	_refresh_rows()
	_refresh_medal_icon()


func _on_tapped(_pos: Vector2) -> void:
	var kind := _press_kind
	var index := _press_index
	_clear_press()
	if _tap_blocked:
		_tap_blocked = false
		_refresh_rows()
		_refresh_medal_icon()
		return
	match kind:
		PressKind.BACK:
			back_tapped.emit()
			_blink.start([_back], func() -> void: back_requested.emit())
		PressKind.MEDAL:
			playback_pressed.emit()
		PressKind.TAB:
			tab_selected.emit(index)
		PressKind.ROW:
			if index >= 0:
				row_activated.emit(index)
	_refresh_rows()
	_refresh_medal_icon()


func _on_drag_started(_pos: Vector2) -> void:
	var from_list := _press_kind == PressKind.ROW
	_clear_press()
	if from_list:
		_list_dragging = true
		_motion.begin_drag()
	_refresh_rows()
	_refresh_medal_icon()


func _on_dragged(delta: Vector2) -> void:
	if not _list_dragging:
		return
	_motion.drag(delta.y)
	_refresh_rows()
	_refresh_scroll_bar()
	_emit_scroll()


func _on_drag_ended(velocity: Vector2) -> void:
	if not _list_dragging:
		return
	_list_dragging = false
	_motion.end_drag(velocity.y)
	_refresh_scroll_bar()
	_emit_scroll()


func _on_cancelled() -> void:
	if _list_dragging:
		_list_dragging = false
		_motion.end_drag(0.0)
	_clear_press()
	_refresh_rows()
	_refresh_medal_icon()


func _load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("SoundTestTouchView: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


static func _placed(piece: TouchPiece) -> Rect2:
	if piece == null:
		return Rect2()
	var rect := piece.logical_rect()
	rect.position += piece.position
	return rect


static func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	return Rect2(
		t.position + Vector2(t.align_offset_x(), 0),
		Vector2(UiText.text_width(t.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	)
