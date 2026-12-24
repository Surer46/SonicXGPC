class_name UiInputHints
extends Node2D
## Ayudas de entrada en PC abajo a la derecha (A85).
##
## Muestra SELECT y BACK con los iconos del mando conectado (misma elección por
## marca que CONTROLS) o, sin mando o al usar teclado, ENTER y ESC como texto.
## Cambia según la última entrada y nunca toca el encabezado en ninguna vista.

signal action_event_fallback(event: InputEventAction)

enum Mode { KEYBOARD, GAMEPAD }

const RIGHT_MARGIN := 4
const BOTTOM_MARGIN := 4
const ICON_TEXT_GAP := 2
const KEY_LABEL_GAP := 4
const PAIR_GAP := 6
const ROW_GAP := 2
const HEADER_GAP := 4
const JOY_AXIS_THRESHOLD := 0.5

const LABEL_SELECT := "SELECT"
const LABEL_BACK := "BACK"
const KEY_SELECT := "ENTER"
const KEY_BACK := "ESC"
const KEY_TOUCH := "TOUCH"

## Última entrada vista en PC (null = automático según mando conectado).
static var _last_mode: Variant = null
## El último uso fue un toque real en pantalla (ayuda táctil en móvil).
static var _last_touch: bool = false

var _select_icon: Sprite2D = null
var _select_key: UiText = null
var _select_label: UiText = null
var _back_icon: Sprite2D = null
var _back_key: UiText = null
var _back_label: UiText = null

var _view_size: Vector2i = UiStyle.MENU_VIEW_WIDE
var _header_rect: Rect2 = Rect2()
var _showing_gamepad: bool = false
var _single_row: bool = true
var _select_label_text: String = LABEL_SELECT
var _show_back: bool = true
var _select_icon_path: String = ""
var _back_icon_path: String = ""


static func reset_runtime_state() -> void:
	_last_mode = null
	_last_touch = false


static func current_mode() -> Mode:
	if typeof(_last_mode) == TYPE_INT:
		if int(_last_mode) == Mode.GAMEPAD and not TouchAvailability.has_gamepad():
			return Mode.KEYBOARD
		return int(_last_mode) as Mode
	return Mode.GAMEPAD if TouchAvailability.has_gamepad() else Mode.KEYBOARD


static func observe_input(event: InputEvent) -> bool:
	if event == null or UiInput.is_system_button(event):
		return false
	var prev := current_mode()
	var prev_touch_key := _touch_key_active()
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			_last_mode = Mode.KEYBOARD
			_last_touch = false
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and not UiInput.is_emulated_mouse(event):
			_last_mode = Mode.KEYBOARD
			_last_touch = false
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			_last_mode = Mode.GAMEPAD
			_last_touch = false
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) >= JOY_AXIS_THRESHOLD:
			_last_mode = Mode.GAMEPAD
			_last_touch = false
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and TouchAvailability.is_real_touch_event(event):
			_last_touch = true
	return prev != current_mode() or prev_touch_key != _touch_key_active()


## Móvil sin mando: siempre táctil. Con mando: manda el último uso real.
static func _touch_key_active() -> bool:
	if not TouchAvailability.is_mobile():
		return false
	if not TouchAvailability.has_gamepad():
		return true
	return _last_touch


func _uses_touch_key() -> bool:
	return not _show_back and _touch_key_active()


func _init() -> void:
	_select_icon = _make_sprite("SelectIcon")
	_select_key = _make_text("SelectKey", KEY_SELECT, true)
	_select_label = _make_text("SelectLabel", LABEL_SELECT, false)
	_back_icon = _make_sprite("BackIcon")
	_back_key = _make_text("BackKey", KEY_BACK, true)
	_back_label = _make_text("BackLabel", LABEL_BACK, false)


func layout(view_size: Vector2i, header_rect: Rect2 = Rect2()) -> void:
	_view_size = view_size
	_header_rect = header_rect
	refresh()


## Configura la ayuda para mostrar solo la acción de confirmar con un texto
## propio (p. ej. "SKIP"), ocultando la ayuda de volver.
func set_accept_only(label_text: String) -> void:
	_select_label_text = label_text if label_text != "" else LABEL_SELECT
	_show_back = false
	_select_label.text = _select_label_text
	refresh()


func refresh() -> void:
	var mode := current_mode()
	var touch_key := _uses_touch_key()
	_showing_gamepad = (mode == Mode.GAMEPAD) and not touch_key

	if _showing_gamepad:
		var brand := GamepadIcons.detect_brand()
		_select_icon_path = GamepadIcons.icon_path_for_button(JOY_BUTTON_A, brand)
		_back_icon_path = GamepadIcons.icon_path_for_button(JOY_BUTTON_B, brand) if _show_back else ""
		_select_icon.texture = GamepadIcons.load_icon(_select_icon_path)
		_back_icon.texture = GamepadIcons.load_icon(_back_icon_path) if _show_back else null
		_select_icon.visible = _select_icon.texture != null
		_back_icon.visible = _show_back and _back_icon.texture != null
		_select_key.visible = false
		_back_key.visible = false
	else:
		_select_icon_path = ""
		_back_icon_path = ""
		_select_icon.visible = false
		_back_icon.visible = false
		_select_key.text = KEY_TOUCH if touch_key else KEY_SELECT
		_select_key.visible = true
		_back_key.visible = _show_back

	_select_label.text = _select_label_text
	_select_label.visible = true
	_back_label.visible = _show_back
	_position_items()


func is_showing_gamepad() -> bool:
	return _showing_gamepad


func is_single_row() -> bool:
	return _single_row


func top_y() -> int:
	var rects := visible_rects()
	if rects.is_empty():
		return _view_size.y
	var min_y := rects[0].position.y
	for i in range(1, rects.size()):
		min_y = minf(min_y, rects[i].position.y)
	return int(floorf(min_y))


func select_icon_path() -> String:
	return _select_icon_path


func back_icon_path() -> String:
	return _back_icon_path


func visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for sp in [_select_icon, _back_icon]:
		if sp != null and sp.visible and sp.texture != null:
			out.append(Rect2(sp.position, sp.texture.get_size()))
	for t in [_select_key, _select_label, _back_key, _back_label]:
		var r := UiText.visible_rect(t)
		if r.size != Vector2.ZERO:
			out.append(r)
	return out


func back_hit_rect() -> Rect2:
	if not visible or not _show_back:
		return Rect2()
	var rect := Rect2()
	if _back_icon != null and _back_icon.visible and _back_icon.texture != null:
		rect = Rect2(_back_icon.position, _back_icon.texture.get_size())
	for t in [_back_key, _back_label]:
		var r := UiText.visible_rect(t)
		if r.size != Vector2.ZERO:
			rect = r if rect.size == Vector2.ZERO else rect.merge(r)
	return rect


func handle_input(event: InputEvent) -> bool:
	if not visible or not _show_back or event == null:
		return false
	if UiInput.is_emulated_mouse(event):
		return false
	var hit_rect := back_hit_rect()
	if hit_rect.size == Vector2.ZERO:
		return false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and hit_rect.has_point(mb.position):
			_dispatch_back_action()
			return true
		return false
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch.device != InputEvent.DEVICE_ID_EMULATION and hit_rect.has_point(touch.position):
			_dispatch_back_action()
			return true
		return false
	return false


func _dispatch_back_action() -> void:
	var action := &"menu_back"
	if not InputMap.has_action(action):
		return
	var ev_press := InputEventAction.new()
	ev_press.action = action
	ev_press.pressed = true
	var ev_release := InputEventAction.new()
	ev_release.action = action
	ev_release.pressed = false
	var live_tree := is_inside_tree() and get_tree() != null and get_tree().root != null and get_tree().root.is_inside_tree()
	Input.parse_input_event(ev_press)
	Input.parse_input_event(ev_release)
	if not live_tree:
		action_event_fallback.emit(ev_press)


func _position_items() -> void:
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var sel_lbl_w := UiText.text_width(_select_label_text)
	var back_lbl_w := UiText.text_width(LABEL_BACK)

	var h1: int
	var h2: int
	var w1: int
	var w2: int
	if _showing_gamepad:
		h1 = GamepadIcons.ICON_SIZE
		h2 = GamepadIcons.ICON_SIZE
		w1 = GamepadIcons.ICON_SIZE + ICON_TEXT_GAP + sel_lbl_w
		w2 = GamepadIcons.ICON_SIZE + ICON_TEXT_GAP + back_lbl_w
	else:
		h1 = text_h
		h2 = text_h
		w1 = UiText.text_width(_select_key.text) + KEY_LABEL_GAP + sel_lbl_w
		w2 = UiText.text_width(KEY_BACK) + KEY_LABEL_GAP + back_lbl_w

	var safe := ScreenMode.safe_rect(_view_size)
	var right_x := safe.end.x - RIGHT_MARGIN
	var bottom_y := safe.end.y - BOTTOM_MARGIN
	if not _show_back:
		_single_row = true
		var only_x := right_x - w1
		var only_y := bottom_y - h1
		var only_overlaps := (
			_header_rect.size != Vector2.ZERO
			and float(only_y) < _header_rect.end.y + HEADER_GAP
			and float(only_y + h1) > _header_rect.position.y - HEADER_GAP
		)
		if only_overlaps and _header_rect.size.y > 0 and float(only_x) < _header_rect.end.x + HEADER_GAP:
			only_y = mini(only_y, int(_header_rect.position.y) - HEADER_GAP - h1)
		_place_pair(_select_icon, _select_key, _select_label, only_x, only_y, h1, text_h)
		return
	var single_w := w1 + PAIR_GAP + w2
	var single_left := right_x - single_w
	var row_h := maxi(h1, h2)
	var base_y := bottom_y - row_h
	var header_overlaps_bottom := (
		_header_rect.size != Vector2.ZERO
		and float(base_y) < _header_rect.end.y + HEADER_GAP
		and float(base_y + row_h) > _header_rect.position.y - HEADER_GAP
	)
	var fits_single := (not header_overlaps_bottom) or float(single_left) >= _header_rect.end.x + HEADER_GAP
	_single_row = fits_single

	if fits_single:
		if header_overlaps_bottom and _header_rect.size.y > 0:
			var centered_y := roundi(_header_rect.position.y + (_header_rect.size.y - float(row_h)) * 0.5)
			base_y = clampi(centered_y, 0, bottom_y - row_h)
		_place_pair(_select_icon, _select_key, _select_label, single_left, base_y, row_h, text_h)
		_place_pair(_back_icon, _back_key, _back_label, single_left + w1 + PAIR_GAP, base_y, row_h, text_h)
	else:
		var row2_x := right_x - w2
		var row2_y := bottom_y - h2
		var row1_x := right_x - w1
		var row1_y := row2_y - ROW_GAP - h1
		if _header_rect.size != Vector2.ZERO:
			if float(row2_x) < _header_rect.end.x + HEADER_GAP:
				row2_y = mini(row2_y, int(_header_rect.position.y) - HEADER_GAP - h2)
				row1_y = row2_y - ROW_GAP - h1
			elif float(row1_x) < _header_rect.end.x + HEADER_GAP:
				row1_y = mini(row1_y, int(_header_rect.position.y) - HEADER_GAP - h1)
		_place_pair(_select_icon, _select_key, _select_label, row1_x, row1_y, h1, text_h)
		_place_pair(_back_icon, _back_key, _back_label, row2_x, row2_y, h2, text_h)


func _place_pair(
	icon: Sprite2D,
	key_node: UiText,
	label_node: UiText,
	x: int,
	y: int,
	pair_h: int,
	text_h: int
) -> void:
	@warning_ignore("integer_division")
	var text_y := y + (pair_h - text_h) / 2
	if _showing_gamepad:
		icon.position = Vector2(x, y)
		label_node.position = Vector2(x + GamepadIcons.ICON_SIZE + ICON_TEXT_GAP, text_y)
	else:
		key_node.position = Vector2(x, text_y)
		var kw := UiText.text_width(key_node.text)
		label_node.position = Vector2(x + kw + KEY_LABEL_GAP, text_y)


func _make_sprite(node_name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sp)
	return sp


func _make_text(node_name: String, value: String, is_selected: bool) -> UiText:
	var t := UiText.new()
	t.name = node_name
	t.text = value
	t.selected = is_selected
	t.align = UiText.Align.LEFT
	add_child(t)
	return t


