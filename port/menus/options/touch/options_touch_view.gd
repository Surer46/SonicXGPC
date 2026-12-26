class_name OptionsTouchView
extends Node2D
## Vista táctil de opciones (A217): pestañas en placas a la izquierda y las filas
## de la elegida en placas a la derecha, con arrastre e inercia si no caben.
##
## Solo dibujo y gestos, sin conocer las opciones: recibe filas ya calculadas y
## emite lo que el dedo pide. No cambia de escena, no suena, no guarda y no
## decide qué se enseña; sirve igual para OPTIONS y para la pausa.
##
## Fila: {id, label, type, ...}. Tipos:
## - "arrows": value (texto), widest (texto más largo posible).
## - "switch": value (bool).
## - "bar": value, min, max, step (int); live: avisa en cada paso del arrastre.
## - "button": sin más datos.
## - "cell": value (texto), icon (ruta o ""), capturing (bool).
## Con "sub": true la placa va sangrada (subopción).

signal tab_selected(index: int)
signal row_stepped(id: String, delta: int)
signal row_toggled(id: String)
## Barra soltada: el valor elegido con el dedo.
signal bar_committed(id: String, value: int)
## *_tapped avisa al tocar (para el sonido); *_activated, al acabar el parpadeo.
signal button_tapped(id: String)
signal button_activated(id: String)
signal back_tapped
signal back_requested
## Toque fuera de la celda mientras se espera un botón.
signal capture_dismissed
## El cursor del mando se movió entre filas o pestañas (para el sonido).
signal cursor_moved

const MARGIN := 4
const TAB_COUNT_MAX := 4
const TAB_W_WIDE := 124
## Con 88, CONTROLS centrado pisaba los cuadros del borde izquierdo de la placa.
const TAB_W_NARROW := 100
## Ancho de área segura desde el que las pestañas son anchas.
const WIDE_FROM := 420
const TAB_SHIFT := 8
const TAB_STEP := 45
const TAB_HEIGHT := 37
const TOP_GAP := 4
const COLUMN_GAP := 6
const ROW_HEIGHT := 34
const TALL_ROW_HEIGHT := 46
const ROW_GAP := 4
const ROW_TEXT_X := 16
## Margen izquierdo extra de las etiquetas de fila para no pegarse a los cuadros rojos.
const ROW_LABEL_X := ROW_TEXT_X + 4
const ROW_PAD_RIGHT := 12
const TALL_LABEL_Y := 5
## Centro de los controles de una fila alta, medido desde su borde de abajo.
const TALL_CONTROL_FROM_BOTTOM := 16
const ARROW_RADIUS := 12
const ARROW_VALUE_GAP := 4
const MIN_VALUE_W := 40
const BAR_VALUE_W := 24
const BAR_VALUE_GAP := 8
const BAR_HIT_PAD := 8
const LABEL_GAP := 8
const BACK_RADIUS := 19
const BACK_FROM_CORNER := 27
const BACK_GAP := 2

## El mando (A221) lo activa para enseñar el cursor; aquí no hay selección fija.
var show_cursor := false:
	set(value):
		if value != show_cursor:
			show_cursor = value
			_apply_layout()
var _cursor_row := 0
var _cursor_tabs := false
## Las mismas filas cambiaron de orden: el dedo aún no las ha visto.
var _reordered := false
var missing_assets: Array[String] = []

var _view := Vector2i.ZERO
var _safe := Rect2i()
var _header_bottom := 0

var _tab_labels: Array[String] = []
var _tab := 0
var _page := ""
var _rows: Array[Dictionary] = []
## Por fila: {id, type, plate, label, x, y, h, y también left, right, value, switch,
## bar, icon}.
var _items: Array[Dictionary] = []
var _tab_items: Array[Dictionary] = []

var _gesture := TouchGesture.new()
var _motion := ScrollMotion.new()
var _blink := TouchBlink.new()
var _content_h := -1.0
var _list_h := -1.0
var _list := Rect2i()
var _tab_w := TAB_W_WIDE
var _tab_h := TAB_HEIGHT

var _tabs_root: Node2D = null
var _clip: Control = null
var _rows_root: Node2D = null
var _back: TouchRoundButton = null

enum Press { NONE, BACK, TAB, ARROW, BAR, ROW, LIST }
var _press := Press.NONE
var _press_index := -1
var _press_delta := 0
var _press_pos := Vector2.ZERO
var _pressed_piece: TouchPiece = null
var _tap_blocked := false
var _scrolling := false
var _bar_dragging := false


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tabs_root = Node2D.new()
	_tabs_root.name = "Tabs"
	add_child(_tabs_root)
	_clip = Control.new()
	_clip.name = "ListViewport"
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents = true
	add_child(_clip)
	_rows_root = Node2D.new()
	_rows_root.name = "Rows"
	_clip.add_child(_rows_root)
	_back = TouchRoundButton.new()
	_back.name = "Back"
	_back.set_radius(BACK_RADIUS)
	_back.set_icon("volver")
	add_child(_back)

	_gesture.pressed.connect(_on_pressed)
	_gesture.tapped.connect(_on_tapped)
	_gesture.drag_started.connect(_on_drag_started)
	_gesture.dragged.connect(_on_dragged)
	_gesture.drag_ended.connect(_on_drag_ended)
	_gesture.cancelled.connect(_on_cancelled)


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
	if labels != _tab_labels:
		_tab_labels = labels.duplicate()
		_build_tabs()
		_apply_layout()
	if selected != _tab:
		_tab = selected
		_apply_layout()


## page distingue las listas: al cambiar, el desplazamiento vuelve arriba. Con
## las mismas filas solo se actualizan los valores (no corta gestos). Si las
## mismas filas cambian de orden, el siguiente toque no activa nada y un cursor
## que no se veía vuelve a la primera.
func set_rows(page: String, rows: Array[Dictionary]) -> void:
	var same := page == _page and rows.size() == _rows.size()
	for i in rows.size() if same else 0:
		if rows[i]["id"] != _rows[i]["id"] or rows[i]["type"] != _rows[i]["type"]:
			same = false
	var reordered := not same and page == _page and rows.size() == _rows.size() \
			and rows.all(func(r: Dictionary) -> bool: return row_ids().has(str(r["id"])))
	var kept := cursor_id() if page == _page else ""
	if reordered and not show_cursor:
		kept = ""
		_cursor_row = 0
	if reordered or page != _page:
		_reordered = reordered
	if page != _page:
		_page = page
		_motion = ScrollMotion.new()
		_content_h = -1.0
		_cursor_row = 0
	if not same:
		cancel_gesture()
	_rows = rows.duplicate(true)
	if not same:
		_build_rows()
		var found := row_ids().find(kept)
		_cursor_row = found if found >= 0 else clampi(_cursor_row, 0, maxi(_rows.size() - 1, 0))
	_apply_layout()


## Fila bajo el cursor del mando ("" si está en las pestañas o no hay filas).
func cursor_id() -> String:
	if _cursor_tabs or _cursor_row < 0 or _cursor_row >= _rows.size():
		return ""
	return str(_rows[_cursor_row]["id"])


func set_cursor(id: String) -> void:
	var index := row_ids().find(id)
	if index < 0:
		return
	_cursor_tabs = false
	_cursor_row = index
	_apply_layout()
	reveal_row(id)


## Mando (A221): mueve el cursor por lo que se ve y emite lo mismo que el dedo.
func handle_pad(event: InputEvent) -> bool:
	if _blink.is_running():
		return true
	if UiInput.is_back(event):
		back_tapped.emit()
		back_requested.emit()
		return true
	if UiInput.is_tab_prev(event) or UiInput.is_tab_next(event):
		_step_tab(-1 if UiInput.is_tab_prev(event) else 1)
		return true
	var vertical := -1 if UiInput.is_up(event) else (1 if UiInput.is_down(event) else 0)
	var horizontal := -1 if UiInput.is_left(event) else (1 if UiInput.is_right(event) else 0)
	var accept := UiInput.is_accept(event)
	if vertical == 0 and horizontal == 0 and not accept:
		return false
	if _rows.is_empty():
		_cursor_tabs = true
	if _cursor_tabs:
		if vertical != 0:
			_step_tab(vertical)
		elif (horizontal > 0 or accept) and not _rows.is_empty():
			_move_cursor(0, false)
		return true
	if vertical != 0:
		var next := _cursor_row + vertical
		_move_cursor(clampi(next, 0, _rows.size() - 1), next < 0 or next >= _rows.size())
	elif accept:
		_accept_row(_cursor_row)
	else:
		_side_row(_cursor_row, horizontal)
	return true


func _step_tab(delta: int) -> void:
	if not _tab_labels.is_empty():
		tab_selected.emit(posmod(_tab + delta, _tab_labels.size()))


func _move_cursor(index: int, to_tabs: bool) -> void:
	_cursor_tabs = to_tabs
	_cursor_row = index
	_apply_layout()
	if not to_tabs:
		reveal_row(cursor_id())
	cursor_moved.emit()


func _side_row(index: int, delta: int) -> void:
	var row := _rows[index]
	match str(row["type"]):
		"arrows":
			row_stepped.emit(str(row["id"]), delta)
		"bar":
			_commit_bar(index, clampi(
				int(row["value"]) + delta * int(row["step"]), int(row["min"]), int(row["max"])
			))
		_:
			if delta < 0:
				_move_cursor(index, true)


func _accept_row(index: int) -> void:
	var row := _rows[index]
	match str(row["type"]):
		"arrows":
			row_stepped.emit(str(row["id"]), 1)
		"switch":
			row_toggled.emit(str(row["id"]))
		"bar":
			var next := int(row["value"]) + int(row["step"])
			_commit_bar(index, int(row["min"]) if next > int(row["max"]) else next)
		_:
			_press_button(index)


func is_blinking() -> bool:
	return _blink.is_running()


func set_active(value: bool) -> void:
	if visible == value:
		return
	cancel_gesture()
	visible = value


## Cancela el gesto y el parpadeo en curso: la acción no ocurre.
func cancel_gesture() -> void:
	_gesture.cancel()
	_blink.cancel()


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if _blink.is_running():
		return true
	if _reordered and event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_reordered = false
		return true
	return _gesture.handle_event(event)


func advance(delta: float) -> void:
	_gesture.advance(delta)
	if _motion.advance(delta):
		_place_rows()
	_blink.advance(delta)


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE:
			cancel_gesture()


func row_ids() -> Array[String]:
	var out: Array[String] = []
	for row in _rows:
		out.append(str(row["id"]))
	return out


func scroll_position() -> float:
	return _motion.position()


func max_scroll() -> float:
	return _motion.max_scroll()


func list_rect() -> Rect2:
	return Rect2(_list)


## Zona de la derecha, para contenido que no son filas.
func panel_rect() -> Rect2i:
	return _list


func tab_plate(index: int) -> TouchPlate:
	return _tab_items[index]["plate"]


func row_plate(id: String) -> TouchPlate:
	return _item(id).get("plate")


func row_label(id: String) -> UiText:
	return _item(id).get("label")


func switch_of(id: String) -> TouchSwitch:
	return _item(id).get("switch")


func value_node(id: String) -> UiText:
	return _item(id).get("value")


func back_button() -> TouchRoundButton:
	return _back


## Zonas de toque en coordenadas de la vista (vacías si no se ven enteras).
func row_rect(id: String) -> Rect2:
	var item := _item(id)
	if item.is_empty():
		return Rect2()
	var plate: TouchPlate = item["plate"]
	return _inside_list(Rect2(_row_origin(item), plate.logical_rect().size))


func arrow_rect(id: String, delta: int) -> Rect2:
	var item := _item(id)
	if not item.has("left"):
		return Rect2()
	var arrow: TouchRoundButton = item["left" if delta < 0 else "right"]
	var rect := arrow.hit_rect()
	rect.position += _row_origin(item)
	return _inside_list(rect)


func bar_rect(id: String) -> Rect2:
	var item := _item(id)
	if not item.has("bar"):
		return Rect2()
	var bar: UiBar = item["bar"]
	var at := _row_origin(item) + bar.position
	return _inside_list(Rect2(
		at.x - BAR_HIT_PAD, at.y + UiStyle.BAR_HEIGHT / 2.0 - TouchPiece.MIN_HIT / 2.0,
		UiStyle.BAR_WIDTH + 2 * BAR_HIT_PAD, TouchPiece.MIN_HIT
	))


func tab_rect(index: int) -> Rect2:
	return tab_plate(index).hit_rect()


## Desplaza la lista lo justo para que la fila se vea entera (cursor del mando).
func reveal_row(id: String) -> void:
	var item := _item(id)
	if item.is_empty() or not _motion.can_scroll():
		return
	var target := clampf(
		float(item["y"]) + float(item["h"]) - _list.size.y, 0.0, _motion.max_scroll()
	)
	if _motion.position() > float(item["y"]):
		target = float(item["y"])
	elif _motion.position() >= target:
		return
	_motion.press()
	_motion.begin_drag()
	_motion.drag(_motion.position() - target)
	_motion.end_drag()
	_place_rows()


## Todo lo legible o tocable que se ve.
func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for i in _tab_items.size():
		out.append(tab_rect(i))
	for row in _rows:
		var rect := row_rect(str(row["id"]))
		if rect.has_area():
			out.append(rect)
	var back := _back.logical_rect()
	back.position += _back.position
	out.append(back)
	return out


func _item(id: String) -> Dictionary:
	for i in _rows.size():
		if str(_rows[i]["id"]) == id and i < _items.size():
			return _items[i]
	return {}


func _row_origin(item: Dictionary) -> Vector2:
	return Vector2(_list.position) + (item["plate"] as TouchPlate).position


func _inside_list(rect: Rect2) -> Rect2:
	return rect if Rect2(_list).encloses(rect) else Rect2()


func _build_tabs() -> void:
	for child in _tabs_root.get_children():
		_tabs_root.remove_child(child)
		child.free()
	_tab_items.clear()
	for i in _tab_labels.size():
		var plate := TouchPlate.new()
		plate.name = "Tab%d" % i
		_tabs_root.add_child(plate)
		var label := _text(plate, "Label", UiText.Align.CENTER)
		label.text = _tab_labels[i]
		_tab_items.append({"plate": plate, "label": label})


## Las filas que siguen conservan sus piezas: al aparecer o irse una subopción,
## los interruptores no saltan.
func _build_rows() -> void:
	var old := {}
	for item in _items:
		old[item["id"]] = item
	_items.clear()
	var kept := {}
	for row in _rows:
		var id := str(row["id"])
		if old.has(id) and old[id]["type"] == row["type"]:
			kept[id] = old[id]
			old.erase(id)
	for item: Dictionary in old.values():
		var gone: TouchPlate = item["plate"]
		_rows_root.remove_child(gone)
		gone.free()
	for row in _rows:
		if kept.has(str(row["id"])):
			_items.append(kept[str(row["id"])])
			continue
		var plate := TouchPlate.new()
		plate.name = "Row_%s" % str(row["id"])
		_rows_root.add_child(plate)
		var item := {
			"id": str(row["id"]), "type": row["type"], "plate": plate,
			"label": _text(plate, "Label", UiText.Align.LEFT), "x": 0, "y": 0, "h": 0,
		}
		match str(row["type"]):
			"arrows":
				item["left"] = _arrow(plate, "flecha_izquierda")
				item["right"] = _arrow(plate, "flecha_derecha")
				item["value"] = _text(plate, "Value", UiText.Align.CENTER)
			"switch":
				var toggle := TouchSwitch.new()
				toggle.set_on(bool(row["value"]), true)
				plate.add_child(toggle)
				item["switch"] = toggle
			"bar":
				var bar := UiBar.new()
				bar.selected = true
				plate.add_child(bar)
				item["bar"] = bar
				item["value"] = _text(plate, "Value", UiText.Align.RIGHT)
			"cell":
				item["value"] = _text(plate, "Value", UiText.Align.RIGHT)
				var icon := Sprite2D.new()
				icon.centered = false
				icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				plate.add_child(icon)
				item["icon"] = icon
		_items.append(item)


func _apply_layout() -> void:
	if _view == Vector2i.ZERO:
		return
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var top := maxi(_header_bottom + TOP_GAP, _safe.position.y + 2)
	var bottom := _safe.end.y - MARGIN
	_back.position = Vector2(_safe.end - Vector2i(BACK_FROM_CORNER, BACK_FROM_CORNER))

	_tab_w = TAB_W_WIDE if _safe.size.x >= WIDE_FROM else TAB_W_NARROW
	@warning_ignore("integer_division")
	var step := mini(TAB_STEP, (bottom - top) / TAB_COUNT_MAX)
	_tab_h = TouchAssets.nearest(
		mini(TAB_HEIGHT, step - 2), TouchAssets.sizes_of("placa_reflejo_", "")
	)
	for i in _tab_items.size():
		var plate: TouchPlate = _tab_items[i]["plate"]
		plate.set_size(_tab_w, _tab_h)
		var chosen := i == _tab
		plate.position = Vector2(_safe.position.x + MARGIN + (TAB_SHIFT if chosen else 0), top + i * step)
		plate.set_state(TouchPlate.State.SELECTED if chosen else TouchPlate.State.NORMAL)
		var label: UiText = _tab_items[i]["label"]
		label.selected = chosen
		@warning_ignore("integer_division")
		label.position = Vector2(_tab_w / 2, (_tab_h - text_h) / 2)

	var left := _safe.position.x + MARGIN + _tab_w + TAB_SHIFT + COLUMN_GAP
	@warning_ignore("integer_division")
	var width := ((_safe.end.x - COLUMN_GAP - left) / 4) * 4
	var list_bottom := int(_back.position.y) - BACK_RADIUS - BACK_GAP
	_list = Rect2i(left, top, width, list_bottom - top)
	_clip.position = Vector2(_list.position)
	_clip.size = Vector2(_list.size)

	var y := 0
	for i in _items.size():
		var indent := OptionRows.indent_of(_rows[i])
		_items[i]["x"] = indent
		var height := _place_controls(_rows[i], _items[i], width - indent)
		var chosen := show_cursor and not _cursor_tabs and i == _cursor_row
		var row_plate_node: TouchPlate = _items[i]["plate"]
		row_plate_node.set_state(TouchPlate.State.SELECTED if chosen else TouchPlate.State.NORMAL)
		(_items[i]["label"] as UiText).selected = chosen or _blink.lit_for(row_plate_node)
		_items[i]["y"] = y
		_items[i]["h"] = height
		y += height + ROW_GAP
	var content := float(maxi(y - ROW_GAP, 0))
	# configure() coloca la posición de golpe: solo si cambian las medidas.
	if content != _content_h or float(_list.size.y) != _list_h:
		_content_h = content
		_list_h = float(_list.size.y)
		# Alto variable: el contenido es un único elemento.
		_motion.configure(1, _content_h, _list_h)
	_place_rows()


## Coloca y rellena una fila; devuelve su alto (alta si no cabe en una línea).
func _place_controls(row: Dictionary, item: Dictionary, width: int) -> int:
	var type := str(row["type"])
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var label: UiText = item["label"]
	label.text = str(row["label"])

	var arrow_side := 2 * ARROW_RADIUS + 1
	var value_w := 0
	var control_w := 0
	match type:
		"arrows":
			value_w = maxi(MIN_VALUE_W, UiText.text_width(str(row.get("widest", row["value"]))))
			control_w = 2 * (arrow_side + ARROW_VALUE_GAP) + value_w
		"switch":
			control_w = int(TouchAssets.size("interruptor_apagado").x)
		"bar":
			control_w = UiStyle.BAR_WIDTH + BAR_VALUE_GAP + BAR_VALUE_W
		"cell":
			control_w = UiText.text_width(OptionRows.TEXT_PRESS_BUTTON)
	var tall := control_w > 0 and ROW_LABEL_X + UiText.text_width(label.text) + LABEL_GAP \
			+ control_w + ROW_PAD_RIGHT > width
	var height := TALL_ROW_HEIGHT if tall else ROW_HEIGHT
	(item["plate"] as TouchPlate).set_size(width, height)
	@warning_ignore("integer_division")
	var cy := height - TALL_CONTROL_FROM_BOTTOM if tall else height / 2
	@warning_ignore("integer_division")
	label.position = Vector2(ROW_LABEL_X, TALL_LABEL_Y if tall else (height - text_h) / 2)
	var right := width - ROW_PAD_RIGHT
	@warning_ignore("integer_division")
	var text_y := cy - text_h / 2

	match type:
		"arrows":
			var right_x := right - ARROW_RADIUS - 1
			var left_x := right_x - arrow_side - 2 * ARROW_VALUE_GAP - value_w
			(item["left"] as TouchRoundButton).position = Vector2(left_x, cy)
			(item["right"] as TouchRoundButton).position = Vector2(right_x, cy)
			var value: UiText = item["value"]
			value.text = str(row["value"])
			value.selected = true
			@warning_ignore("integer_division")
			value.position = Vector2((left_x + right_x) / 2, text_y)
		"switch":
			var toggle: TouchSwitch = item["switch"]
			toggle.position = Vector2(right - control_w, cy - TouchSwitch.KNOB_Y - 1)
			if toggle.is_on() != bool(row["value"]):
				toggle.set_on(bool(row["value"]))
		"bar":
			var bar: UiBar = item["bar"]
			@warning_ignore("integer_division")
			bar.position = Vector2(right - control_w, cy - UiStyle.BAR_HEIGHT / 2)
			var value: UiText = item["value"]
			value.position = Vector2(right, text_y)
			_show_bar(row, item, int(row["value"]))
		"cell":
			var value: UiText = item["value"]
			var icon: Sprite2D = item["icon"]
			var path := str(row.get("icon", ""))
			icon.texture = load(path) as Texture2D if path != "" else null
			value.text = "" if icon.texture != null else str(row["value"])
			value.selected = bool(row.get("capturing", false))
			value.position = Vector2(right, text_y)
			if icon.texture != null:
				@warning_ignore("integer_division")
				icon.position = Vector2(
					right - icon.texture.get_width(), cy - icon.texture.get_height() / 2
				)
	return height


func _show_bar(row: Dictionary, item: Dictionary, value: int) -> void:
	item["shown"] = value
	(item["bar"] as UiBar).value = UiBar.segments_for(value, int(row["min"]), int(row["max"]))
	(item["value"] as UiText).text = str(value)


func _bar_value_at(index: int, x: float) -> int:
	var row: Dictionary = _rows[index]
	var bar: UiBar = _items[index]["bar"]
	var origin := _row_origin(_items[index]).x + bar.position.x
	var ratio := clampf((x - origin) / float(UiStyle.BAR_WIDTH), 0.0, 1.0)
	var step := int(row["step"])
	var raw := int(row["min"]) + ratio * (int(row["max"]) - int(row["min"]))
	return clampi(roundi(raw / step) * step, int(row["min"]), int(row["max"]))


func _place_rows() -> void:
	for item in _items:
		(item["plate"] as TouchPlate).position = Vector2(
			item["x"], roundf(float(item["y"]) - _motion.position())
		)


## Qué hay bajo el dedo: [tipo, índice, sentido de la flecha, pieza que se hunde].
func _target_at(pos: Vector2) -> Array:
	if _back.hit_rect().has_point(pos):
		return [Press.BACK, -1, 0, _back]
	for i in _tab_items.size():
		if tab_rect(i).has_point(pos):
			return [Press.TAB, i, 0, tab_plate(i)]
	if not Rect2(_list).has_point(pos):
		return [Press.NONE, -1, 0, null]
	for i in _items.size():
		var id := str(_rows[i]["id"])
		var type := str(_rows[i]["type"])
		if type == "arrows":
			for delta: int in [-1, 1]:
				if arrow_rect(id, delta).has_point(pos):
					return [Press.ARROW, i, delta, _items[i]["left" if delta < 0 else "right"]]
		elif type == "bar":
			if bar_rect(id).has_point(pos):
				return [Press.BAR, i, 0, null]
		elif row_rect(id).has_point(pos):
			var piece: TouchPiece = _items[i]["switch"] if type == "switch" else _items[i]["plate"]
			return [Press.ROW, i, 0, piece]
	return [Press.LIST, -1, 0, null]


func _set_pressed_piece(piece: TouchPiece) -> void:
	if _pressed_piece != null and is_instance_valid(_pressed_piece):
		_pressed_piece.set_pressed(false)
	_pressed_piece = piece
	if _pressed_piece != null:
		_pressed_piece.set_pressed(true)


func _clear_press() -> void:
	_set_pressed_piece(null)
	_press = Press.NONE
	_press_index = -1


func _is_capturing() -> bool:
	return _rows.any(func(r: Dictionary) -> bool: return bool(r.get("capturing", false)))


func _on_pressed(pos: Vector2) -> void:
	_clear_press()
	_press_pos = pos
	var target := _target_at(pos)
	_press = target[0]
	_press_index = target[1]
	_press_delta = target[2]
	_tap_blocked = Rect2(_list).has_point(pos) and _motion.press()
	_set_pressed_piece(target[3])


func _on_tapped(pos: Vector2) -> void:
	var kind := _press
	var index := _press_index
	var delta := _press_delta
	_clear_press()
	if _tap_blocked:
		return
	if _is_capturing():
		if kind != Press.ROW or not bool(_rows[index].get("capturing", false)):
			capture_dismissed.emit()
		return
	match kind:
		Press.BACK:
			back_tapped.emit()
			_blink.start([_back], func() -> void: back_requested.emit())
		Press.TAB:
			tab_selected.emit(index)
		Press.ARROW:
			row_stepped.emit(str(_rows[index]["id"]), delta)
		Press.BAR:
			_commit_bar(index, _bar_value_at(index, pos.x))
		Press.ROW:
			if str(_rows[index]["type"]) == "switch":
				row_toggled.emit(str(_rows[index]["id"]))
				return
			_press_button(index)


func _press_button(index: int) -> void:
	var id := str(_rows[index]["id"])
	var label: UiText = _items[index]["label"]
	var plate: TouchPlate = _items[index]["plate"]
	button_tapped.emit(id)
	_blink.start(
		[plate],
		func() -> void: button_activated.emit(id),
		func() -> void:
			if is_instance_valid(label):
				label.selected = _blink.lit_for(plate) \
						or (show_cursor and not _blink.is_running() and cursor_id() == id)
	)


func _commit_bar(index: int, value: int) -> void:
	_show_bar(_rows[index], _items[index], value)
	if value != int(_rows[index]["value"]):
		bar_committed.emit(str(_rows[index]["id"]), value)


func _on_drag_started(pos: Vector2) -> void:
	var travel := pos - _press_pos
	_set_pressed_piece(null)
	if _press == Press.BAR and absf(travel.x) >= absf(travel.y) and not _is_capturing():
		_bar_dragging = true
		return
	var in_list := Rect2(_list).has_point(_press_pos)
	_press = Press.NONE
	if in_list:
		_scrolling = true
		_motion.begin_drag()


func _on_dragged(delta: Vector2) -> void:
	_press_pos += delta
	if _bar_dragging:
		var value := _bar_value_at(_press_index, _press_pos.x)
		if bool(_rows[_press_index].get("live", false)):
			_commit_bar(_press_index, value)
		else:
			_show_bar(_rows[_press_index], _items[_press_index], value)
	elif _scrolling:
		_motion.drag(delta.y)
		_place_rows()


func _on_drag_ended(velocity: Vector2) -> void:
	if _bar_dragging:
		_bar_dragging = false
		var index := _press_index
		_clear_press()
		_commit_bar(index, int(_items[index]["shown"]))
	elif _scrolling:
		_scrolling = false
		_motion.end_drag(velocity.y)


func _on_cancelled() -> void:
	if _bar_dragging:
		_bar_dragging = false
		_show_bar(_rows[_press_index], _items[_press_index], int(_rows[_press_index]["value"]))
	if _scrolling:
		_scrolling = false
		_motion.end_drag(0.0)
	_clear_press()


static func _arrow(parent: Node, icon: String) -> TouchRoundButton:
	var arrow := TouchRoundButton.new()
	arrow.set_radius(ARROW_RADIUS)
	arrow.set_icon(icon)
	parent.add_child(arrow)
	return arrow


static func _text(parent: Node, node_name: String, align: UiText.Align) -> UiText:
	var text := UiText.new()
	text.name = node_name
	text.align = align
	parent.add_child(text)
	return text
