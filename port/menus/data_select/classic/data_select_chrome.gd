extends Node2D
## Elementos de apoyo de Data Select (A112).
##
## Dibuja: banner superior DELETE MODE, flechas laterales, indicador inferior
## de 10 casillas y diálogo de pregunta (borrar, con Robotnik DEL, o elegir forma).

const INDICATOR_COUNT := 10
const INDICATOR_BOX_SIZE := 8
const INDICATOR_BOX_GAP := 3
const INDICATOR_PAD_X := 3
const INDICATOR_PAD_Y := 2
const INDICATOR_LEFT_MARGIN := 6
const INDICATOR_BOTTOM_MARGIN := 4

const BANNER_W := 116
const BANNER_H := 13
const BANNER_Y_WIDE := 22
const BANNER_Y_CLASSIC := 21

const DIALOG_W := 228
const DIALOG_H := 76
const BUTTON_W := 72
const BUTTON_H := 20
const BUTTON_GAP := 14
const ARROW_EDGE_MARGIN := 2
const ARROW_HIT_PAD := 8

const COLOR_BAR_BG := Color(0.08, 0.08, 0.14, 0.90)
const COLOR_BAR_BORDER := Color(0.36, 0.36, 0.48, 1.0)
const COLOR_IND_NO_SAVE := Color(0.42, 0.43, 0.50, 1.0)
const COLOR_IND_EMPTY := Color(0.09, 0.09, 0.15, 1.0)
const COLOR_IND_EMPTY_BORDER := Color(0.32, 0.32, 0.42, 1.0)
const COLOR_IND_OCCUPIED := Color(0.20, 0.60, 0.94, 1.0)
const COLOR_IND_CLEAR := Color(0.95, 0.72, 0.10, 1.0)
const COLOR_IND_DELETE := Color(0.58, 0.16, 0.18, 1.0)
const COLOR_IND_ACTIVE := Color(0.97, 0.85, 0.0, 1.0)
const COLOR_IND_ACTIVE_DELETE := Color(0.90, 0.22, 0.22, 1.0)
const COLOR_IND_ACTIVE_BORDER := Color(1.0, 1.0, 1.0, 1.0)

const COLOR_BANNER_BG := Color(0.48, 0.09, 0.10, 0.96)
const COLOR_BANNER_BORDER := Color(0.92, 0.24, 0.24, 1.0)

const COLOR_DIM := Color(0.02, 0.01, 0.04, 0.68)
const COLOR_DIALOG_BG := Color(0.08, 0.04, 0.06, 0.98)
const COLOR_DIALOG_OUTER := Color(0.88, 0.18, 0.18, 1.0)
const COLOR_DIALOG_OUTER_CHOICE := COLOR_IND_OCCUPIED
const COLOR_DIALOG_INNER := Color(0.98, 0.98, 0.98, 1.0)
const COLOR_BTN_IDLE_BG := Color(0.18, 0.09, 0.10, 1.0)
const COLOR_BTN_IDLE_BORDER := Color(0.55, 0.30, 0.30, 1.0)
const COLOR_BTN_SEL_BG := Color(0.22, 0.17, 0.03, 1.0)
const COLOR_BTN_SEL_BORDER := Color(0.97, 0.85, 0.0, 1.0)

const LABEL_DELETE_MODE := "DELETE MODE"

var _assets = null
var _view_size: Vector2i = UiStyle.MENU_VIEW_WIDE
var _card_center_y: int = 120
var _selected_col: int = 1
var _delete_mode: bool = false
var _confirm_open: bool = false
var _confirm_choice: int = 0 # 0 = izquierda (NO), 1 = derecha (YES)
## Borrar: marco rojo y Robotnik.
var _confirm_danger: bool = true
var _slot_states: Array[Dictionary] = [] # índice 0..7 -> {occupied, game_complete}

var _left_arrow: Sprite2D = null
var _right_arrow: Sprite2D = null
var _banner_text: UiText = null
var _dialog_title: UiText = null
var _dialog_zone: UiText = null
var _dialog_robotnik: Sprite2D = null
var _dialog_cursor: Sprite2D = null
var _btn_no_text: UiText = null
var _btn_yes_text: UiText = null

var _indicator_rects: Array[Rect2] = []
var _indicator_bar_rect: Rect2 = Rect2()
var _banner_rect: Rect2 = Rect2()
var _dialog_rect: Rect2 = Rect2()
var _btn_no_rect: Rect2 = Rect2()
var _btn_yes_rect: Rect2 = Rect2()


func setup(p_assets) -> void:
	_assets = p_assets
	_left_arrow = _make_sprite("NavArrowLeft", _assets.arrow_left)
	_right_arrow = _make_sprite("NavArrowRight", _assets.arrow_right)
	_banner_text = _make_text("DeleteBannerText", UiText.Align.CENTER, LABEL_DELETE_MODE)
	_banner_text.selected = false
	_dialog_title = _make_text("DialogTitle", UiText.Align.CENTER, "")
	_dialog_zone = _make_text("DialogZone", UiText.Align.CENTER, "")
	_dialog_robotnik = _make_sprite("DialogRobotnik", _assets.robotnik_del)
	_dialog_cursor = _make_sprite("DialogCursor", _assets.cursor)
	_btn_no_text = _make_text("ButtonNo", UiText.Align.CENTER, "")
	_btn_yes_text = _make_text("ButtonYes", UiText.Align.CENTER, "")
	_set_dialog_visible(false)
	_banner_text.visible = false


func update_state(state: Dictionary) -> void:
	_view_size = state.get("view_size", UiStyle.MENU_VIEW_WIDE)
	_card_center_y = int(state.get("card_center_y", 120))
	_selected_col = int(state.get("selected_col", 1))
	_delete_mode = bool(state.get("delete_mode", false))
	_confirm_open = bool(state.get("confirm_open", false))
	_confirm_choice = int(state.get("confirm_choice", 0))
	var raw_slots: Variant = state.get("slots", [])
	_slot_states.clear()
	if typeof(raw_slots) == TYPE_ARRAY:
		for s in (raw_slots as Array):
			_slot_states.append(s as Dictionary if typeof(s) == TYPE_DICTIONARY else {})

	var safe: Rect2i = state.get("safe_rect", Rect2i(Vector2i.ZERO, _view_size))
	_layout_arrows(safe, int(state.get("min_col", 0)), int(state.get("max_col", 9)))
	_layout_banner()
	_layout_indicator(safe)
	_confirm_danger = bool(state.get("confirm_danger", true))
	_set_dialog_visible(_confirm_open)
	if _confirm_open:
		_layout_dialog(str(state["confirm_title"]), str(state["confirm_hint"]), state["confirm_answers"])
	queue_redraw()


func _text_line_height() -> int:
	return UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD


## Flechas laterales.
func _layout_arrows(safe: Rect2i, min_col: int, max_col: int) -> void:
	if _left_arrow != null and _left_arrow.texture != null:
		_left_arrow.visible = (not _confirm_open) and (_selected_col > min_col)
		var lh := int(_left_arrow.texture.get_height())
		_left_arrow.position = Vector2(safe.position.x + ARROW_EDGE_MARGIN, _card_center_y - int(lh / 2))
	if _right_arrow != null and _right_arrow.texture != null:
		_right_arrow.visible = (not _confirm_open) and (_selected_col < max_col)
		var rw := int(_right_arrow.texture.get_width())
		var rh := int(_right_arrow.texture.get_height())
		_right_arrow.position = Vector2(safe.end.x - ARROW_EDGE_MARGIN - rw, _card_center_y - int(rh / 2))


## Banner DELETE MODE.
func _layout_banner() -> void:
	var banner_y := BANNER_Y_CLASSIC if _view_size.y <= 224 else BANNER_Y_WIDE
	var banner_x := int((_view_size.x - BANNER_W) / 2)
	_banner_rect = Rect2(banner_x, banner_y, BANNER_W, BANNER_H)
	_banner_text.visible = _delete_mode
	_banner_text.position = Vector2(int(_view_size.x / 2), banner_y + int((BANNER_H - _text_line_height()) / 2))


## Indicador de 10 casillas abajo a la izquierda.
func _layout_indicator(safe: Rect2i) -> void:
	var bar_w := INDICATOR_COUNT * INDICATOR_BOX_SIZE + (INDICATOR_COUNT - 1) * INDICATOR_BOX_GAP + 2 * INDICATOR_PAD_X
	var bar_h := INDICATOR_BOX_SIZE + 2 * INDICATOR_PAD_Y
	var bar_x := safe.position.x + INDICATOR_LEFT_MARGIN
	var bar_y := safe.end.y - INDICATOR_BOTTOM_MARGIN - bar_h
	_indicator_bar_rect = Rect2(bar_x, bar_y, bar_w, bar_h)
	_indicator_rects.clear()
	for i in INDICATOR_COUNT:
		var bx := bar_x + INDICATOR_PAD_X + i * (INDICATOR_BOX_SIZE + INDICATOR_BOX_GAP)
		_indicator_rects.append(Rect2(bx, bar_y + INDICATOR_PAD_Y, INDICATOR_BOX_SIZE, INDICATOR_BOX_SIZE))


func _layout_dialog(title: String, hint: String, answers: Array) -> void:
	var dx := int((_view_size.x - DIALOG_W) / 2)
	var dy := int((_view_size.y - DIALOG_H) / 2) + 12
	_dialog_rect = Rect2(dx, dy, DIALOG_W, DIALOG_H)
	_dialog_title.text = title
	_btn_no_text.text = str(answers[0])
	_btn_yes_text.text = str(answers[1])
	# Robotnik ocupa la esquina derecha.
	var text_x := dx + int((DIALOG_W - (24 if _confirm_danger else 0)) / 2)
	_dialog_title.selected = false
	_dialog_title.position = Vector2(text_x, dy + 11)
	_dialog_zone.text = hint
	_dialog_zone.selected = false
	_dialog_zone.position = Vector2(text_x, dy + 25)

	if _dialog_robotnik != null and _dialog_robotnik.texture != null:
		_dialog_robotnik.position = Vector2(dx + DIALOG_W - 42, dy - 60)

	var total_bw := 2 * BUTTON_W + BUTTON_GAP
	var btn_x := dx + int((DIALOG_W - total_bw) / 2)
	var btn_y := dy + DIALOG_H - BUTTON_H - 10
	_btn_no_rect = Rect2(btn_x, btn_y, BUTTON_W, BUTTON_H)
	_btn_yes_rect = Rect2(btn_x + BUTTON_W + BUTTON_GAP, btn_y, BUTTON_W, BUTTON_H)

	var text_y := btn_y + int((BUTTON_H - _text_line_height()) / 2)
	_btn_no_text.selected = (_confirm_choice == 0)
	_btn_yes_text.selected = (_confirm_choice == 1)
	_btn_no_text.position = Vector2(btn_x + int(BUTTON_W / 2), text_y)
	_btn_yes_text.position = Vector2(btn_x + BUTTON_W + BUTTON_GAP + int(BUTTON_W / 2), text_y)
	_place_dialog_cursor()


func _place_dialog_cursor() -> void:
	if _dialog_cursor == null or _dialog_cursor.texture == null:
		return
	var cur_w := int(_dialog_cursor.texture.get_width())
	var cur_h := int(_dialog_cursor.texture.get_height())
	var target_rect := _btn_no_rect if _confirm_choice == 0 else _btn_yes_rect
	var tw := UiText.text_width((_btn_no_text if _confirm_choice == 0 else _btn_yes_text).text)
	_dialog_cursor.visible = true
	_dialog_cursor.position = Vector2(
		target_rect.position.x + (BUTTON_W - tw) * 0.5 - cur_w - 4.0,
		target_rect.position.y + (BUTTON_H - cur_h) * 0.5
	)


func left_arrow_hit_rect() -> Rect2:
	if _left_arrow == null or not _left_arrow.visible or _left_arrow.texture == null:
		return Rect2()
	return Rect2(_left_arrow.position, _left_arrow.texture.get_size()).grow(ARROW_HIT_PAD)


func right_arrow_hit_rect() -> Rect2:
	if _right_arrow == null or not _right_arrow.visible or _right_arrow.texture == null:
		return Rect2()
	return Rect2(_right_arrow.position, _right_arrow.texture.get_size()).grow(ARROW_HIT_PAD)


func indicator_hit_column(pos: Vector2) -> int:
	if _confirm_open:
		return -1
	for i in _indicator_rects.size():
		if _indicator_rects[i].grow(2.0).has_point(pos):
			return i
	return -1


func indicator_bar_rect() -> Rect2:
	return _indicator_bar_rect


func button_no_rect() -> Rect2:
	return _btn_no_rect if _confirm_open else Rect2()


func button_yes_rect() -> Rect2:
	return _btn_yes_rect if _confirm_open else Rect2()


func _set_dialog_visible(show: bool) -> void:
	_dialog_title.visible = show
	_dialog_zone.visible = show
	_dialog_robotnik.visible = show and _confirm_danger and _dialog_robotnik.texture != null
	_dialog_cursor.visible = show and _dialog_cursor.texture != null
	_btn_no_text.visible = show
	_btn_yes_text.visible = show


func _make_sprite(node_name: String, tex: Texture2D) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = tex
	add_child(sp)
	return sp


func _make_text(node_name: String, alignment: UiText.Align, value: String) -> UiText:
	var t := UiText.new()
	t.name = node_name
	t.align = alignment
	t.text = value
	add_child(t)
	return t


func _draw() -> void:
	# Barra e indicador de 10 casillas.
	if _indicator_bar_rect.size != Vector2.ZERO:
		draw_rect(_indicator_bar_rect, COLOR_BAR_BG, true)
		_draw_outline(_indicator_bar_rect, COLOR_BAR_BORDER, 1.0)
		for i in _indicator_rects.size():
			var r := _indicator_rects[i]
			var active := (i == _selected_col)
			var fill := COLOR_IND_EMPTY
			var border := COLOR_IND_EMPTY_BORDER
			if active:
				fill = COLOR_IND_ACTIVE_DELETE if _delete_mode else COLOR_IND_ACTIVE
				border = COLOR_IND_ACTIVE_BORDER
			elif i == 0:
				fill = COLOR_IND_NO_SAVE
				border = COLOR_IND_NO_SAVE
			elif i == 9:
				fill = COLOR_IND_DELETE
				border = COLOR_IND_DELETE
			else:
				var si := i - 1
				if si >= 0 and si < _slot_states.size():
					var sd := _slot_states[si]
					if bool(sd.get("occupied", false)):
						fill = COLOR_IND_CLEAR if bool(sd.get("game_complete", false)) else COLOR_IND_OCCUPIED
						border = fill
			draw_rect(r, fill, true)
			_draw_outline(r, border, 1.0)

	# Banner superior DELETE MODE.
	if _delete_mode and _banner_rect.size != Vector2.ZERO:
		draw_rect(_banner_rect, COLOR_BANNER_BG, true)
		_draw_outline(_banner_rect, COLOR_BANNER_BORDER, 1.0)

	# Diálogo modal de confirmación.
	if _confirm_open and _dialog_rect.size != Vector2.ZERO:
		draw_rect(Rect2(Vector2.ZERO, Vector2(_view_size)), COLOR_DIM, true)
		draw_rect(_dialog_rect, COLOR_DIALOG_BG, true)
		_draw_outline(_dialog_rect, COLOR_DIALOG_OUTER if _confirm_danger else COLOR_DIALOG_OUTER_CHOICE, 2.0)
		_draw_outline(_dialog_rect.grow(-2.0), COLOR_DIALOG_INNER, 2.0)

		_draw_button(_btn_no_rect, _confirm_choice == 0)
		_draw_button(_btn_yes_rect, _confirm_choice == 1)


func _draw_button(rect: Rect2, focused: bool) -> void:
	draw_rect(rect, COLOR_BTN_SEL_BG if focused else COLOR_BTN_IDLE_BG, true)
	_draw_outline(rect, COLOR_BTN_SEL_BORDER if focused else COLOR_BTN_IDLE_BORDER, 1.5 if focused else 1.0)


func _draw_outline(rect: Rect2, color: Color, thickness: float) -> void:
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, thickness), color, true)
	draw_rect(Rect2(rect.position.x, rect.end.y - thickness, rect.size.x, thickness), color, true)
	draw_rect(Rect2(rect.position.x, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)
	draw_rect(Rect2(rect.end.x - thickness, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)
