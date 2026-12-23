class_name MainMenuClassicView
extends Node2D
## Vista clásica del menú principal (A85): filas como lista de datos centradas en
## vertical entre el título y las ayudas, cursor y ayudas de teclas.
##
## Solo dibujo y lectura de teclado, mando y ratón. Recibe las opciones visibles y
## la elegida, y avisa con señales: no cambia de escena, no suena y no decide qué
## está bloqueado.

signal row_stepped(delta: int)
signal row_clicked(index: int)
signal accept_requested
signal back_requested

const ROW_STEP_Y := 24
const MIN_ROW_STEP_Y := 14
const HEADER_GAP_Y := 8
const BOTTOM_GAP_Y := 4
const MENU_TEXT_X_WIDE := 163
const MENU_LINE_OFFSET := Vector2i(-4, 7)
const MENU_CURSOR_OFFSET := Vector2i(-22, 1)
const LOCKED_GAP := 8
const HIT_LEFT_PAD := 24
const HIT_RIGHT_PAD := 4
const HIT_TOP_PAD := 4
const HIT_HEIGHT := 16

const LABEL_LOCKED := "LOCKED"

var missing_assets: Array[String] = []
## Rectángulo del encabezado, para que las ayudas no lo pisen.
var header_rect := Rect2()
## false en móvil: no se enseñan las ayudas de teclas.
var show_hints := true

var _cursor_sprite: Sprite2D = null
var _input_hints: UiInputHints = null
var _line_tex: Texture2D = null
var _line_selected_tex: Texture2D = null
## Por id: {text, line, locked_text}.
var _row_nodes: Dictionary = {}
## Las opciones visibles, en orden: {id, locked, text, line, locked_text}.
var _visible_rows: Array[Dictionary] = []
var _selected := 0
var _row_step_y: int = ROW_STEP_Y
var _view := Vector2i.ZERO
var _header_bottom := 0


## rows: {id, label} de todas las filas posibles, en orden.
func build(rows: Array) -> void:
	_line_tex = _load_texture(UiStyle.LINE_PATH)
	_line_selected_tex = _load_texture(UiStyle.LINE_SELECTED_PATH)
	_cursor_sprite = MenuTextures.make_sprite(self, "Cursor", _load_texture(UiStyle.CURSOR_PATH))

	for def: Dictionary in rows:
		var id := str(def["id"])
		var line := MenuTextures.make_sprite(self, "Line_%s" % id, _line_tex)
		var label := UiText.new()
		label.name = "Row_%s" % id
		label.text = str(def["label"])
		label.align = UiText.Align.LEFT
		add_child(label)

		var locked_text := UiText.new()
		locked_text.name = "Locked_%s" % id
		locked_text.text = LABEL_LOCKED
		locked_text.disabled = true
		locked_text.align = UiText.Align.LEFT
		locked_text.visible = false
		add_child(locked_text)

		_row_nodes[id] = {"text": label, "line": line, "locked_text": locked_text}

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)


## options: {id, label, locked} de las opciones visibles, en orden.
func set_options(options: Array[Dictionary], selected: int) -> void:
	_visible_rows.clear()
	var shown := {}
	for option in options:
		var id := str(option["id"])
		var row: Dictionary = _row_nodes[id].duplicate()
		row["id"] = id
		row["locked"] = bool(option["locked"])
		_visible_rows.append(row)
		shown[id] = bool(option["locked"])
	for id: String in _row_nodes:
		var nodes: Dictionary = _row_nodes[id]
		(nodes["text"] as UiText).visible = shown.has(id)
		(nodes["line"] as Sprite2D).visible = shown.has(id)
		(nodes["locked_text"] as UiText).visible = bool(shown.get(id, false))
	_selected = selected
	if _view != Vector2i.ZERO:
		_apply_layout()


func set_selected(index: int) -> void:
	_selected = index
	_apply_selection_visuals()


func set_layout(view_size: Vector2i, header_bottom: int) -> void:
	_view = view_size
	_header_bottom = header_bottom
	_input_hints.layout(view_size, header_rect)
	_apply_layout()


func set_active(value: bool) -> void:
	visible = value
	_input_hints.visible = value and show_hints


func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and visible:
			return _click(mb.position)
		return false

	if UiInput.is_up(event):
		row_stepped.emit(-1)
		return true
	if UiInput.is_down(event):
		row_stepped.emit(1)
		return true
	if UiInput.is_back(event):
		back_requested.emit()
		return true
	if UiInput.is_accept(event):
		if _visible_rows.is_empty():
			return false
		accept_requested.emit()
		return true
	return false


func input_hints() -> UiInputHints:
	return _input_hints


func cursor_sprite() -> Sprite2D:
	return _cursor_sprite


func row_text_node(row_id: String) -> UiText:
	return _row_node(row_id, "text")


func row_locked_node(row_id: String) -> UiText:
	return _row_node(row_id, "locked_text")


func row_hit_rect(visible_index: int) -> Rect2:
	if visible_index < 0 or visible_index >= _visible_rows.size():
		return Rect2()
	var row: Dictionary = _visible_rows[visible_index]
	var text_node: UiText = row["text"]
	var line_sprite: Sprite2D = row["line"]
	var line_w := int(line_sprite.texture.get_width()) if line_sprite.texture != null else 126
	var left := line_sprite.position.x - HIT_LEFT_PAD
	var width := line_w + HIT_LEFT_PAD + HIT_RIGHT_PAD
	var hit_h := mini(HIT_HEIGHT, _row_step_y)
	var top := text_node.position.y - mini(HIT_TOP_PAD, maxi(0, hit_h - (UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)))
	return Rect2(left, top, width, hit_h)


func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for row in _visible_rows:
		var tr := UiText.visible_rect(row["text"] as UiText)
		var line_sp := row["line"] as Sprite2D
		var combined := tr
		if line_sp != null and line_sp.visible and line_sp.texture != null:
			var lr := Rect2(line_sp.position, line_sp.texture.get_size())
			combined = combined.merge(lr) if combined.size != Vector2.ZERO else lr
		if combined.size != Vector2.ZERO:
			out.append(combined)
		var lock_r := UiText.visible_rect(row["locked_text"] as UiText)
		if lock_r.size != Vector2.ZERO:
			out.append(lock_r)
	if _cursor_sprite != null and _cursor_sprite.visible and _cursor_sprite.texture != null:
		out.append(Rect2(_cursor_sprite.position, _cursor_sprite.texture.get_size()))
	out.append_array(_input_hints.visible_rects())
	return out


func _row_node(row_id: String, key: String) -> UiText:
	if not _row_nodes.has(row_id):
		return null
	return _row_nodes[row_id][key] as UiText


func _menu_text_x() -> int:
	@warning_ignore("integer_division")
	var center_dx := (_view.x - UiStyle.MENU_VIEW_WIDE.x) / 2
	return MENU_TEXT_X_WIDE + center_dx


func _bottom_bound_y(rows_left: float, rows_right: float) -> int:
	var bound := ScreenMode.safe_rect(_view).end.y
	if _input_hints.visible:
		for r in _input_hints.visible_rects():
			if r.end.x > rows_left and r.position.x < rows_right:
				bound = mini(bound, int(floorf(r.position.y)) - BOTTOM_GAP_Y)
	return bound


func _apply_layout() -> void:
	var count := _visible_rows.size()
	var menu_x := _menu_text_x()
	var line_w := int(_line_tex.get_width()) if _line_tex != null else 126
	var line_h := int(_line_tex.get_height()) if _line_tex != null else 3
	var locked_x := menu_x + MENU_LINE_OFFSET.x + line_w + LOCKED_GAP
	var rows_left := float(menu_x + MENU_CURSOR_OFFSET.x)
	var rows_right := float(menu_x + MENU_LINE_OFFSET.x + line_w)
	var locked_w := UiText.text_width(LABEL_LOCKED)
	for row in _visible_rows:
		if bool(row["locked"]):
			rows_right = maxf(rows_right, float(locked_x + locked_w))

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var row_h := maxi(text_h, MENU_LINE_OFFSET.y + line_h)
	var min_top_y := _header_bottom + HEADER_GAP_Y
	var bottom_y := _bottom_bound_y(rows_left, rows_right)
	var avail_h := bottom_y - min_top_y

	_row_step_y = ROW_STEP_Y
	if count > 1 and avail_h > row_h:
		@warning_ignore("integer_division")
		var max_step := (avail_h - row_h) / (count - 1)
		_row_step_y = clampi(mini(ROW_STEP_Y, max_step), MIN_ROW_STEP_Y, ROW_STEP_Y)

	var total_h := (count - 1) * _row_step_y + row_h if count > 0 else 0
	@warning_ignore("integer_division")
	var start_y := min_top_y + maxi(0, (avail_h - total_h) / 2)

	for i in count:
		var row: Dictionary = _visible_rows[i]
		var y := start_y + i * _row_step_y
		(row["text"] as UiText).position = Vector2(menu_x, y)
		(row["line"] as Sprite2D).position = Vector2(menu_x + MENU_LINE_OFFSET.x, y + MENU_LINE_OFFSET.y)
		(row["locked_text"] as UiText).position = Vector2(locked_x, y)

	_apply_selection_visuals()


func _apply_selection_visuals() -> void:
	if _visible_rows.is_empty():
		_cursor_sprite.visible = false
		return
	var index := clampi(_selected, 0, _visible_rows.size() - 1)
	for i in _visible_rows.size():
		var row: Dictionary = _visible_rows[i]
		var is_sel := i == index
		var locked := bool(row["locked"])
		var label: UiText = row["text"]
		label.disabled = locked
		label.selected = is_sel and not locked
		(row["line"] as Sprite2D).texture = _line_selected_tex if is_sel else _line_tex
		(row["locked_text"] as UiText).disabled = true
	var sel_text: UiText = _visible_rows[index]["text"]
	_cursor_sprite.visible = true
	_cursor_sprite.position = sel_text.position + Vector2(MENU_CURSOR_OFFSET)


func _click(pos: Vector2) -> bool:
	for i in _visible_rows.size():
		if row_hit_rect(i).has_point(pos):
			row_clicked.emit(i)
			return true
	return false


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("MainMenuClassicView: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
