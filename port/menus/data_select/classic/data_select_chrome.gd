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

const LABEL_DELETE_MODE := "DELETE MODE"

var _assets = null
var _view_size: Vector2i = UiStyle.MENU_VIEW_WIDE
var _card_center_y: int = 120
var _selected_col: int = 1
var _delete_mode: bool = false
var _confirm_open: bool = false
var _slot_states: Array[Dictionary] = [] # índice 0..7 -> {occupied, game_complete}

var _left_arrow: Sprite2D = null
var _right_arrow: Sprite2D = null
var _banner_text: UiText = null
var _confirm: ClassicConfirm = null

var _indicator_rects: Array[Rect2] = []
var _indicator_bar_rect: Rect2 = Rect2()
var _banner_rect: Rect2 = Rect2()


func setup(p_assets) -> void:
	_assets = p_assets
	_left_arrow = _make_sprite("NavArrowLeft", _assets.arrow_left)
	_right_arrow = _make_sprite("NavArrowRight", _assets.arrow_right)
	_banner_text = _make_text("DeleteBannerText", UiText.Align.CENTER, LABEL_DELETE_MODE)
	_banner_text.selected = false
	_banner_text.visible = false
	_confirm = ClassicConfirm.new()
	_confirm.name = "Confirm"
	_confirm.visible = false
	add_child(_confirm)
	_confirm.setup(_assets.cursor, _assets.robotnik_del)


func update_state(state: Dictionary) -> void:
	_view_size = state.get("view_size", UiStyle.MENU_VIEW_WIDE)
	_card_center_y = int(state.get("card_center_y", 120))
	_selected_col = int(state.get("selected_col", 1))
	_delete_mode = bool(state.get("delete_mode", false))
	_confirm_open = bool(state.get("confirm_open", false))
	var raw_slots: Variant = state.get("slots", [])
	_slot_states.clear()
	if typeof(raw_slots) == TYPE_ARRAY:
		for s in (raw_slots as Array):
			_slot_states.append(s as Dictionary if typeof(s) == TYPE_DICTIONARY else {})

	var safe: Rect2i = state.get("safe_rect", Rect2i(Vector2i.ZERO, _view_size))
	_layout_arrows(safe, int(state.get("min_col", 0)), int(state.get("max_col", 9)))
	_layout_banner()
	_layout_indicator(safe)
	_confirm.visible = _confirm_open
	if _confirm_open:
		_confirm.apply(_view_size, str(state["confirm_title"]), str(state["confirm_hint"]),
				state["confirm_answers"], int(state["confirm_choice"]), bool(state["confirm_danger"]))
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


func confirm_window() -> ClassicConfirm:
	return _confirm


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
		ClassicConfirm.draw_outline(self, _indicator_bar_rect, COLOR_BAR_BORDER, 1.0)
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
			ClassicConfirm.draw_outline(self, r, border, 1.0)

	# Banner superior DELETE MODE.
	if _delete_mode and _banner_rect.size != Vector2.ZERO:
		draw_rect(_banner_rect, COLOR_BANNER_BG, true)
		ClassicConfirm.draw_outline(self, _banner_rect, COLOR_BANNER_BORDER, 1.0)
