class_name DataSelectTouchView
extends Node2D
## Vista táctil de Data Select (A214): lista de partidas a la izquierda y, a la
## derecha, medallón, PLAY y DELETE.
##
## Solo dibujo y gestos. Recibe el estado ya calculado (show_state) y avisa con
## señales: no cambia de escena, no suena, no guarda y no decide qué está
## bloqueado.

## *_tapped avisa al tocar (para el sonido); *_activated, al acabar el parpadeo.
## Elegir fila y las flechas actúan al momento.
signal row_tapped(column: int)
signal arrow_tapped(delta: int)
signal play_tapped
signal play_activated
signal delete_tapped
signal delete_activated
signal back_tapped
signal back_activated
signal answer_tapped(yes: bool)
signal answer_activated(yes: bool)
## El cursor del mando se movió (A221).
signal cursor_moved

## Dónde está el cursor del mando: la lista o la columna de la derecha.
enum Focus { LIST, MEDAL, PLAY, DELETE }

const DataSelectAssets := preload("res://menus/data_select/data_select_assets.gd")

const ROW_HEIGHT := 31
const CHOSEN_HEIGHT := 46
const ROW_GAP := 6
const ROW_PITCH := ROW_HEIGHT + ROW_GAP
const CHOSEN_EXTRA := CHOSEN_HEIGHT - ROW_HEIGHT

const LIST_TOP := 32
const LIST_BOTTOM_GAP := 4
const LIST_MAX_WIDTH := 296
const LIST_MIN_WIDTH := 184
## Margen izquierdo en vistas anchas y estrechas.
const MARGIN_WIDE := 16
const MARGIN_NARROW := 6
const WIDE_FROM := 400
const COLUMN_GAP := 4
## El recorte de la lista deja pasar el resplandor a los lados.
const CLIP_BLEED := 8

const MEDAL_RADII: Array[int] = [54, 48, 38, 34]
const MEDAL_CENTER_Y := 84
const ARROW_RADIUS := 12
const ARROW_GAP := 3
## Alturas medidas desde el borde de abajo del área segura.
const PLAY_FROM_BOTTOM := 92
const DELETE_FROM_BOTTOM := 48
const PLAY_SIZE := Vector2i(132, 34)
const DELETE_SIZE := Vector2i(104, 26)
const BACK_RADIUS := 19
const BACK_FROM_CORNER := 27

## Dentro de una placa: lista ancha / estrecha.
const PLATE_WIDE_FROM := 240
const NAME_X := Vector2i(22, 12)
const VALUE_RIGHT := Vector2i(16, 10)
const PORTRAIT_X := Vector2i(26, 8)
const TEXT_X := Vector2i(64, 44)
const LINE_Y: Array[int] = [6, 17]
const BOTTOM_LINE_Y := 29
const EMERALD_STEP_MAX := 21
const EMERALD_RIGHT := 16
const EMERALD_COUNT := 7
const PORTRAIT_BIG_RADIUS := 54
const LOCKED_TINT := Color(0.3, 0.3, 0.35)
const DIM_ARROW := Color(0.5, 0.5, 0.5)

const LABEL_FREE := "FREE PLAY"
const LABEL_NEW := "NEW GAME"
const LABEL_CLEAR := "CLEAR"
const LABEL_LOCKED := "LOCKED"
const LABEL_DEV := "DEV"
const LABEL_PLAY := "PLAY"
const LABEL_DELETE := "DELETE"
## Separación entre zona y acto en la placa elegida.
const PLACE_SPACE := "  "

## Igual que en las demás vistas táctiles (mando).
var show_cursor := false:
	set(value):
		if value != show_cursor:
			show_cursor = value
			_apply()
var _focus := Focus.LIST

var _assets: DataSelectAssets = null
var _state: Dictionary = {}
var _view := Vector2i.ZERO
var _safe := Rect2i()
var _header_bottom := 0
var _list := Rect2()

var _blink := TouchBlink.new()
var _blink_target: TouchPiece = null
var _gesture := TouchGesture.new()
var _motion := ScrollMotion.new()
var _press_pos := Vector2.ZERO
## El toque que detiene la lista en marcha no elige nada.
var _stopping_touch := false
var _scrolling := false
var _pressed_pieces: Array[TouchPiece] = []

var _clip: Control = null
var _rows_root: Node2D = null
## Por columna: {root, plate, name, value, portrait, lines, emeralds}.
var _rows: Array[Dictionary] = []
var _medal: TouchMedal = null
var _medal_portrait: Sprite2D = null
var _medal_locked: UiText = null
var _prev: TouchRoundButton = null
var _next: TouchRoundButton = null
var _play: TouchPlate = null
var _play_title: TouchTitle = null
var _delete: TouchPlate = null
var _delete_text: UiText = null
var _back: TouchRoundButton = null
var _confirm: TouchConfirm = null


func _init() -> void:
	_clip = Control.new()
	_clip.name = "List"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_rows_root = Node2D.new()
	_rows_root.name = "Rows"
	_clip.add_child(_rows_root)

	_medal = TouchMedal.new()
	_medal.name = "Medal"
	_medal.set_selected(true)
	add_child(_medal)
	_medal_portrait = _make_sprite(_medal, "Portrait")
	_medal_locked = _make_text(_medal, UiText.Align.CENTER)
	_medal_locked.text = LABEL_LOCKED
	_medal_locked.position = Vector2(0, -UiStyle.glyph_height())

	_prev = _make_round("Prev", ARROW_RADIUS, "flecha_izquierda")
	_next = _make_round("Next", ARROW_RADIUS, "flecha_derecha")

	_play = TouchPlate.new()
	_play.name = "Play"
	add_child(_play)
	_play_title = TouchTitle.new()
	_play_title.set_align(UiText.Align.CENTER)
	_play_title.set_text(LABEL_PLAY)
	add_child(_play_title)
	_delete = TouchPlate.new()
	_delete.name = "Delete"
	add_child(_delete)
	_delete_text = _make_text(self, UiText.Align.CENTER)
	_delete_text.text = LABEL_DELETE

	_confirm = TouchConfirm.new()
	_confirm.visible = false
	add_child(_confirm)
	# Por delante de la pregunta: también la cierra (A336).
	_back = _make_round("Back", BACK_RADIUS, "volver")

	_gesture.pressed.connect(_on_pressed)
	_gesture.tapped.connect(_on_tapped)
	_gesture.drag_started.connect(_on_drag_started)
	_gesture.dragged.connect(_on_dragged)
	_gesture.drag_ended.connect(_on_drag_ended)
	_gesture.cancelled.connect(_on_cancelled)


func setup(assets: DataSelectAssets) -> void:
	_assets = assets


func set_layout(view_size: Vector2i, header_bottom: int) -> void:
	var safe := ScreenMode.safe_rect(view_size)
	if view_size == _view and safe == _safe and header_bottom == _header_bottom:
		return
	cancel_gesture()
	_view = view_size
	_safe = safe
	_header_bottom = header_bottom
	_measure()
	_motion.configure(_rows.size(), ROW_PITCH, _list.size.y - CHOSEN_EXTRA)
	_apply()
	snap_to_selection()


## Parte del estado de show_state() que sale de las filas: qué puede hacer la
## elegida. several: hay más de un personaje.
static func state_for(rows: Array[Dictionary], column: int, several: bool) -> Dictionary:
	var data := rows[column]
	var occupied := bool(data.get("occupied", false))
	var can_prev := several
	var can_next := several
	if occupied:
		can_prev = bool(data["can_zone_up"])
		can_next = bool(data["can_zone_down"])
	return {
		"rows": rows,
		"selected": column,
		"can_play": occupied or bool(data.get("char_ready", false)),
		"can_delete": occupied,
		"arrows": can_prev or can_next,
		"can_prev": can_prev,
		"can_next": can_next,
	}


## state: {rows: estados de columna (NO SAVE y ranuras), selected, can_play,
## can_delete, arrows, can_prev, can_next, confirm, confirm_yes, confirm_title,
## confirm_hint, confirm_answers, confirm_danger}. La lista solo se mueve si cambia la elegida.
func show_state(state: Dictionary) -> void:
	var before := selected_column()
	var was_confirm := bool(_state.get("confirm", false))
	_state = state
	if was_confirm != bool(state.get("confirm", false)):
		_gesture.cancel()
	var count: int = (state["rows"] as Array).size()
	if _rows.size() != count:
		_build_rows(count)
		_motion.configure(count, ROW_PITCH, _list.size.y - CHOSEN_EXTRA)
		before = -1
	if before < 0:
		snap_to_selection()
		return
	if before != selected_column():
		_motion.reveal(selected_column())
	_apply()


## Coloca la lista de golpe con la elegida a la vista.
func snap_to_selection() -> void:
	if selected_column() >= 0:
		_motion.reveal(selected_column())
		_motion.advance(10.0)
	_apply()


func is_blinking() -> bool:
	return _blink.is_running()


## Muestra u oculta la vista; al cambiar, el gesto en curso se cancela.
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
	return _gesture.handle_event(event)


func focus() -> Focus:
	return _focus


## Mando (A221): arriba y abajo recorren las partidas; a la derecha están las
## flechas (sobre el medallón), PLAY y DELETE. Aceptar hace lo mismo que tocar.
func handle_pad(event: InputEvent) -> bool:
	if _blink.is_running() or _state.is_empty():
		return true
	var vertical := -1 if UiInput.is_up(event) else (1 if UiInput.is_down(event) else 0)
	var horizontal := -1 if UiInput.is_left(event) else (1 if UiInput.is_right(event) else 0)
	var accept := UiInput.is_accept(event)
	if _confirm.visible:
		if accept:
			_tap_answer(bool(_state["confirm_yes"]))
		return true
	var arrows := bool(_state["arrows"])
	if UiInput.is_char_prev(event) or UiInput.is_char_next(event):
		_pad_arrow(-1 if UiInput.is_char_prev(event) else 1)
		return true
	if accept:
		if _focus == Focus.DELETE:
			if bool(_state["can_delete"]):
				_tap_delete()
		elif bool(_state["can_play"]):
			_tap_play(_medal if _focus == Focus.MEDAL else _play)
		return true
	if vertical == 0 and horizontal == 0:
		return false
	match _focus:
		Focus.LIST:
			if vertical != 0:
				var column := clampi(selected_column() + vertical, 0, _rows.size() - 1)
				if column != selected_column():
					row_tapped.emit(column)
			elif horizontal > 0:
				_move_focus(Focus.PLAY)
		Focus.MEDAL:
			if horizontal != 0:
				_pad_arrow(horizontal)
			elif vertical > 0:
				_move_focus(Focus.PLAY)
		Focus.PLAY:
			if horizontal < 0:
				_move_focus(Focus.LIST)
			elif vertical < 0 and arrows:
				_move_focus(Focus.MEDAL)
			elif vertical > 0 and bool(_state["can_delete"]):
				_move_focus(Focus.DELETE)
		Focus.DELETE:
			if horizontal < 0:
				_move_focus(Focus.LIST)
			elif vertical < 0:
				_move_focus(Focus.PLAY)
	return true


func _move_focus(value: Focus) -> void:
	_focus = value
	_apply()
	cursor_moved.emit()


func _pad_arrow(delta: int) -> void:
	if bool(_state["arrows"]) and bool(_state["can_prev" if delta < 0 else "can_next"]):
		arrow_tapped.emit(delta)


func _tap_play(piece: TouchPiece) -> void:
	play_tapped.emit()
	_start_blink(piece, func() -> void: play_activated.emit())


func _tap_delete() -> void:
	delete_tapped.emit()
	_start_blink(_delete, func() -> void: delete_activated.emit())


func _tap_answer(yes: bool) -> void:
	answer_tapped.emit(yes)
	_start_blink(_confirm.plate(yes), func() -> void: answer_activated.emit(yes))


func advance(delta: float) -> void:
	_gesture.advance(delta)
	if _motion.advance(delta):
		_apply()
	_blink.advance(delta)


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_EXIT_TREE:
			cancel_gesture()


func selected_column() -> int:
	return int(_state.get("selected", -1))


func scroll_position() -> float:
	return _motion.position()


func list_rect() -> Rect2:
	return _list


## Zona de toque de una fila; vacía si asoma menos de lo que se puede tocar.
func row_hit_rect(column: int) -> Rect2:
	if column < 0 or column >= _rows.size():
		return Rect2()
	var rect := _row_rect(column).intersection(_list)
	return rect if rect.size.y >= TouchPiece.MIN_HIT else Rect2()


func row_plate(column: int) -> TouchPlate:
	return _rows[column]["plate"]


## Textos visibles de una fila, en orden.
func row_texts(column: int) -> Array[String]:
	var out: Array[String] = []
	var row: Dictionary = _rows[column]
	for text: UiText in [row["name"], row["value"]] + (row["lines"] as Array):
		if text.visible:
			out.append(text.text)
	return out


func row_emeralds(column: int) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for sprite: Sprite2D in _rows[column]["emeralds"]:
		if sprite.visible:
			out.append(sprite.texture)
	return out


func row_portrait(column: int) -> Sprite2D:
	return _rows[column]["portrait"]


func medal() -> TouchMedal:
	return _medal


func medal_portrait() -> Sprite2D:
	return _medal_portrait


func medal_locked() -> UiText:
	return _medal_locked


func arrow(delta: int) -> TouchRoundButton:
	return _prev if delta < 0 else _next


func play_plate() -> TouchPlate:
	return _play


func delete_plate() -> TouchPlate:
	return _delete


func back_button() -> TouchRoundButton:
	return _back


func confirm_window() -> TouchConfirm:
	return _confirm


## Todo lo tocable que se ve.
func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for column in _rows.size():
		var rect := row_hit_rect(column)
		if rect.has_area():
			out.append(rect)
	out.append(_medal.hit_rect())
	for piece: TouchPiece in [_prev, _next]:
		if piece.visible:
			out.append(piece.hit_rect())
	out.append(_play.hit_rect())
	out.append(_delete.hit_rect())
	out.append(_back.hit_rect())
	return out


func _measure() -> void:
	var top := maxi(_safe.position.y + LIST_TOP, _header_bottom + LIST_BOTTOM_GAP)
	var margin := MARGIN_WIDE if _safe.size.x >= WIDE_FROM else MARGIN_NARROW
	var play_top := _safe.end.y - PLAY_FROM_BOTTOM
	var radius := MEDAL_RADII[MEDAL_RADII.size() - 1]
	var width := 0
	for candidate in MEDAL_RADII:
		var column := 2 * candidate + 1 + 2 * (2 * ARROW_RADIUS + 1 + ARROW_GAP)
		width = mini(LIST_MAX_WIDTH, _safe.size.x - margin - COLUMN_GAP - column)
		radius = candidate
		var fits := play_top - LIST_BOTTOM_GAP - candidate >= _header_bottom + candidate
		if width >= LIST_MIN_WIDTH and fits:
			break
	@warning_ignore("integer_division")
	width = width / 4 * 4
	_list = Rect2(_safe.position.x + margin, top, width, _safe.end.y - LIST_BOTTOM_GAP - top)
	_clip.position = _list.position - Vector2(CLIP_BLEED, 0)
	_clip.size = _list.size + Vector2(2 * CLIP_BLEED, 0)

	var cx := roundi((_list.end.x + _safe.end.x) / 2.0)
	var cy := maxi(_safe.position.y + MEDAL_CENTER_Y, _header_bottom + LIST_BOTTOM_GAP + radius)
	cy = mini(cy, play_top - LIST_BOTTOM_GAP - radius)
	_medal.set_radius(radius)
	_medal.position = Vector2(cx, cy)
	var reach := radius + ARROW_RADIUS + ARROW_GAP
	_prev.position = Vector2(cx - reach, cy)
	_next.position = Vector2(cx + reach, cy)

	_back.position = Vector2(_safe.end - Vector2i(BACK_FROM_CORNER, BACK_FROM_CORNER))
	@warning_ignore("integer_division")
	var play_width := mini(PLAY_SIZE.x, (_safe.end.x - int(_list.end.x) - COLUMN_GAP) / 4 * 4)
	_play.set_size(play_width, PLAY_SIZE.y)
	_play.position = Vector2(cx - floorf(_play.logical_rect().size.x / 2.0), play_top)
	_play_title.position = _play.position + Vector2(
			floorf(_play.logical_rect().size.x / 2.0),
			floorf((PLAY_SIZE.y - _play_title.logical_rect().size.y) / 2.0))
	# DELETE se estrecha y se corre para no pisar el botón de volver.
	var limit := int(_back.hit_rect().position.x) - ARROW_GAP
	@warning_ignore("integer_division")
	var delete_width := mini(DELETE_SIZE.x, (limit - int(_list.end.x) - ARROW_GAP) / 4 * 4)
	_delete.set_size(delete_width, DELETE_SIZE.y)
	var half := floorf(_delete.logical_rect().size.x / 2.0)
	var delete_cx := minf(cx, limit - half)
	_delete.position = Vector2(delete_cx - half, _safe.end.y - DELETE_FROM_BOTTOM)
	_delete_text.position = Vector2(delete_cx, _delete.position.y
			+ floorf((DELETE_SIZE.y - UiStyle.glyph_height() - 2 * UiStyle.TEXT_BOX_PAD) / 2.0))


func _build_rows(count: int) -> void:
	for child in _rows_root.get_children():
		_rows_root.remove_child(child)
		child.free()
	_rows.clear()
	for column in count:
		var root := Node2D.new()
		root.name = "Row_%d" % column
		_rows_root.add_child(root)
		var piece := TouchPlate.new()
		root.add_child(piece)
		var portrait := _make_sprite(root, "Portrait")
		var emeralds: Array[Sprite2D] = []
		for i in EMERALD_COUNT:
			emeralds.append(_make_sprite(root, "Emerald_%d" % i))
		_rows.append({
			"root": root, "plate": piece, "portrait": portrait, "emeralds": emeralds,
			"name": _make_text(root, UiText.Align.LEFT),
			"value": _make_text(root, UiText.Align.RIGHT),
			"lines": [_make_text(root, UiText.Align.LEFT), _make_text(root, UiText.Align.LEFT)],
		})


## Rectángulo de la fila en la vista. La elegida no sale nunca de la lista.
func _row_rect(column: int) -> Rect2:
	var chosen := selected_column()
	var y := column * ROW_PITCH - roundf(_motion.position())
	if chosen >= 0 and column > chosen:
		y += CHOSEN_EXTRA
	var height := ROW_HEIGHT
	if column == chosen:
		height = CHOSEN_HEIGHT
		y = clampf(y, 0.0, maxf(0.0, _list.size.y - height))
	return Rect2(_list.position.x, _list.position.y + y, _list.size.x, height)


func _apply() -> void:
	if _view == Vector2i.ZERO or _state.is_empty() or _assets == null:
		return
	var states: Array = _state["rows"]
	for column in _rows.size():
		_apply_row(column, states[column])
	var chosen := selected_column()
	if chosen >= 0:
		# Encima de las demás: si queda pegada a un borde, pasan por detrás.
		_rows_root.move_child(_rows[chosen]["root"], -1)
		_apply_side(states[chosen])
	_confirm.visible = bool(_state.get("confirm", false))
	if _confirm.visible:
		_confirm.set_texts(str(_state["confirm_title"]), str(_state["confirm_hint"]),
				_state["confirm_answers"], bool(_state["confirm_danger"]))
		_confirm.apply(Vector2(_view), _safe, show_cursor, bool(_state["confirm_yes"]), _blink)


func _apply_row(column: int, data: Dictionary) -> void:
	var row: Dictionary = _rows[column]
	var chosen := column == selected_column()
	var rect := _row_rect(column)
	var root: Node2D = row["root"]
	root.position = rect.position - _clip.position
	var piece: TouchPlate = row["plate"]
	piece.set_size(int(rect.size.x), int(rect.size.y))
	piece.set_state(TouchPlate.State.SELECTED if chosen else TouchPlate.State.NORMAL)

	var narrow := 0 if rect.size.x >= PLATE_WIDE_FROM else 1
	var occupied := bool(data.get("occupied", false))
	var no_save := column == 0
	var name_text: UiText = row["name"]
	var value_text: UiText = row["value"]
	var lines: Array = row["lines"]
	var portrait: Sprite2D = row["portrait"]
	var text_height := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD

	name_text.text = str(data["column_label"])
	name_text.selected = chosen
	var value := LABEL_FREE if no_save else LABEL_NEW
	if occupied:
		value = str(data["zone_name"])
	name_text.visible = true
	value_text.visible = not chosen
	value_text.text = value
	for line: UiText in lines:
		line.visible = chosen
	portrait.visible = false
	for sprite: Sprite2D in row["emeralds"]:
		sprite.visible = false

	if not chosen:
		var y := floorf((rect.size.y - text_height) / 2.0)
		name_text.position = Vector2(NAME_X[narrow], y)
		value_text.position = Vector2(rect.size.x - VALUE_RIGHT[narrow], y)
		return

	var x := TEXT_X[narrow]
	name_text.position = Vector2(x, LINE_Y[0])
	if occupied:
		name_text.text += PLACE_SPACE + str(data["form_name"])
	var place: UiText = lines[0]
	place.position = Vector2(x, LINE_Y[1])
	place.text = value
	if occupied:
		var act := LABEL_CLEAR if bool(data["game_complete"]) else str(data["act_badge"])
		place.text = value + PLACE_SPACE + act
	var character: UiText = lines[1]
	character.visible = not occupied
	character.position = Vector2(x, BOTTOM_LINE_Y)

	var tex := _assets.load_portrait(str(data.get("portrait_path", "")))
	var ready := occupied or bool(data.get("char_ready", true))
	if tex != null:
		portrait.visible = true
		portrait.texture = tex
		portrait.modulate = Color.WHITE if ready else LOCKED_TINT
		portrait.position = Vector2(PORTRAIT_X[narrow], floorf((rect.size.y - tex.get_height()) / 2.0))
	if not occupied:
		character.text = str(data.get("character_name", ""))
		character.disabled = not ready
		return
	var held: Array = data.get("emeralds", [])
	@warning_ignore("integer_division")
	var step := mini(EMERALD_STEP_MAX, (int(rect.size.x) - x - EMERALD_RIGHT) / EMERALD_COUNT)
	for i in EMERALD_COUNT:
		var sprite: Sprite2D = row["emeralds"][i]
		sprite.texture = _assets.emerald_texture(i, i < held.size() and bool(held[i]))
		sprite.position = Vector2(x + i * step, BOTTOM_LINE_Y + 2)
		sprite.visible = sprite.texture != null


## Medallón, flechas, PLAY y DELETE de la partida elegida.
func _apply_side(data: Dictionary) -> void:
	var occupied := bool(data.get("occupied", false))
	var locked := not bool(_state["can_play"])
	_medal.set_image(
			_assets.load_thumbnail(str(data.get("zone_thumb_path", ""))) if occupied else null)
	_medal.set_locked(locked)
	var dev := not occupied and bool(data.get("char_dev", false))
	_medal_locked.visible = locked or dev
	_medal_locked.text = LABEL_DEV if dev else LABEL_LOCKED
	_medal_locked.position = Vector2(0, _medal.radius() - UiStyle.glyph_height() if dev
			else -UiStyle.glyph_height())
	var tex: Texture2D = null
	if not occupied:
		tex = _assets.load_portrait(str(data.get("portrait_path", "")))
	_medal_portrait.visible = tex != null
	if tex != null:
		var k := 2 if _medal.radius() >= PORTRAIT_BIG_RADIUS else 1
		_medal_portrait.texture = tex
		_medal_portrait.scale = Vector2(k, k)
		var sink := Vector2(0, TouchMedal.PRESS_SINK if _medal.is_pressed() else 0.0)
		_medal_portrait.position = sink - (tex.get_size() * k / 2.0).floor()
		_medal_portrait.modulate = LOCKED_TINT if locked else Color.WHITE

	for delta: int in [-1, 1]:
		var button := arrow(delta)
		button.visible = bool(_state["arrows"])
		var usable := bool(_state["can_prev" if delta < 0 else "can_next"])
		button.modulate = Color.WHITE if usable else DIM_ARROW

	# En reposo PLAY va plateada; dorada con el cursor encima o al parpadear.
	var cursor := show_cursor and _focus == Focus.PLAY
	var lit := cursor
	if _blink.is_running() and _blink_target == _play:
		lit = _blink.lit_for(_play)
	_play.set_state(TouchPlate.State.LOCKED if locked
			else (TouchPlate.State.SELECTED if cursor else TouchPlate.State.NORMAL))
	_play_title.set_silver(locked or not lit)
	var can_delete := bool(_state["can_delete"])
	_delete.set_state(TouchPlate.State.RED if can_delete else TouchPlate.State.LOCKED)
	_delete_text.disabled = not can_delete
	_delete_text.selected = _blink.lit_for(_delete) or (show_cursor and _focus == Focus.DELETE)
	if not _blink.is_running():
		for button: TouchRoundButton in [_prev, _next]:
			if show_cursor and _focus == Focus.MEDAL:
				button.set_blink(true)
			else:
				button.clear_blink()


func _start_blink(piece: TouchPiece, done: Callable) -> void:
	_blink_target = piece
	_blink.start([piece], done, _apply)


## {piece, kind[, value]}; vacío si ahí no hay nada que se pueda tocar.
func _target_at(pos: Vector2) -> Dictionary:
	if _state.is_empty():
		return {}
	if _back.hit_rect().has_point(pos):
		return {"piece": _back, "kind": "back"}
	if _confirm.visible:
		var answer := _confirm.answer_at(pos)
		if answer < 0:
			return {}
		return {"piece": _confirm.plate(answer == 1), "kind": "answer", "value": answer == 1}
	if bool(_state["arrows"]):
		for delta: int in [-1, 1]:
			if arrow(delta).hit_rect().has_point(pos):
				if not bool(_state["can_prev" if delta < 0 else "can_next"]):
					return {}
				return {"piece": arrow(delta), "kind": "arrow", "value": delta}
	if bool(_state["can_play"]):
		if _play.hit_rect().has_point(pos):
			return {"piece": _play, "kind": "play"}
		if _medal.hit_rect().has_point(pos):
			return {"piece": _medal, "kind": "play"}
	if bool(_state["can_delete"]) and _delete.hit_rect().has_point(pos):
		return {"piece": _delete, "kind": "delete"}
	# La elegida va delante de las demás.
	var chosen := selected_column()
	if row_hit_rect(chosen).has_point(pos):
		return {"piece": row_plate(chosen), "kind": "row", "value": chosen}
	for column in _rows.size():
		if row_hit_rect(column).has_point(pos):
			return {"piece": row_plate(column), "kind": "row", "value": column}
	return {}


func _release_pressed() -> void:
	for piece in _pressed_pieces:
		if is_instance_valid(piece):
			piece.set_pressed(false)
	_pressed_pieces.clear()
	_apply()


func _on_pressed(pos: Vector2) -> void:
	_release_pressed()
	_press_pos = pos
	_stopping_touch = _list.has_point(pos) and not _confirm.visible and _motion.press()
	if _stopping_touch:
		return
	var target := _target_at(pos)
	if not target.is_empty():
		var piece: TouchPiece = target["piece"]
		piece.set_pressed(true)
		_pressed_pieces.append(piece)
		_apply()


func _on_tapped(pos: Vector2) -> void:
	var target := _target_at(pos)
	_release_pressed()
	if _stopping_touch or target.is_empty():
		return
	var piece: TouchPiece = target["piece"]
	match str(target["kind"]):
		"row":
			row_tapped.emit(int(target["value"]))
		"arrow":
			arrow_tapped.emit(int(target["value"]))
		"play":
			_tap_play(piece)
		"delete":
			_tap_delete()
		"back":
			back_tapped.emit()
			_start_blink(piece, func() -> void: back_activated.emit())
		"answer":
			_tap_answer(bool(target["value"]))


func _on_drag_started(_pos: Vector2) -> void:
	_release_pressed()
	_scrolling = not _confirm.visible and _list.has_point(_press_pos)
	if _scrolling:
		_motion.begin_drag()


func _on_dragged(delta: Vector2) -> void:
	if _scrolling:
		_motion.drag(delta.y)
		_apply()


func _on_drag_ended(velocity: Vector2) -> void:
	if _scrolling:
		_scrolling = false
		_motion.end_drag(velocity.y)


func _on_cancelled() -> void:
	_on_drag_ended(Vector2.ZERO)
	_release_pressed()


func _make_round(node_name: String, radius: int, icon: String) -> TouchRoundButton:
	var button := TouchRoundButton.new()
	button.name = node_name
	button.set_radius(radius)
	button.set_icon(icon)
	add_child(button)
	return button


static func _make_sprite(parent: Node, node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)
	return sprite


static func _make_text(parent: Node, align: UiText.Align) -> UiText:
	var text := UiText.new()
	text.align = align
	parent.add_child(text)
	return text
