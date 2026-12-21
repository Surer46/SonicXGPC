extends Node2D
## Tarjeta individual de una columna de Data Select (A112).
##
## Dibuja NO SAVE, ranuras SLOT 1..8 (en progreso, CLEAR o NEW) o DELETE con
## un único rectángulo exterior que encierra toda la tarjeta (ventana superior
## y recuadro inferior juntos), siguiendo la decisión de Zuy (S3K).

enum Kind {
	NO_SAVE,
	SLOT_EMPTY,
	SLOT_OCCUPIED,
	DELETE,
}

const CARD_W := 112
const CARD_H := 170
const TOP_H := 82
const BORDER_W := 2
const INNER_LINE := 1
const CONTENT_X := BORDER_W + INNER_LINE
const CONTENT_W := CARD_W - 2 * CONTENT_X # 106
const THUMB_RECT := Rect2i(3, 3, 106, 76)
const THUMB_CROP := Rect2(3.0, 18.0, 106.0, 76.0)
const DIVIDER_Y := TOP_H - 1
const DIVIDER_H := 2
const LOWER_Y := DIVIDER_Y + DIVIDER_H
const LOWER_H := CARD_H - LOWER_Y - CONTENT_X

const COLOR_BORDER_IDLE := Color(0.55, 0.56, 0.64, 1.0)
const COLOR_BORDER_SELECTED := Color(0.97, 0.85, 0.0, 1.0)
const COLOR_BORDER_DELETE := Color(0.88, 0.19, 0.19, 1.0)
const COLOR_BORDER_DELETE_IDLE := Color(0.62, 0.22, 0.24, 1.0)
const COLOR_INNER_DARK := Color(0.03, 0.03, 0.05, 1.0)
const COLOR_DIVIDER := Color(0.18, 0.18, 0.27, 1.0)
const COLOR_PANEL_SLOT := Color(0.06, 0.06, 0.12, 1.0)
const COLOR_PANEL_NO_SAVE := Color(0.07, 0.07, 0.11, 1.0)
const COLOR_PANEL_DELETE := Color(0.13, 0.05, 0.06, 1.0)
const COLOR_BADGE_BG := Color(0.05, 0.06, 0.12, 0.82)
const COLOR_BADGE_CLEAR_BG := Color(0.18, 0.11, 0.02, 0.88)
const COLOR_ZONE_BAR_BG := Color(0.04, 0.04, 0.09, 0.86)
const COLOR_IDLE_MODULATE := Color(0.62, 0.62, 0.68, 1.0)
const COLOR_SELECTED_MODULATE := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_SILHOUETTE := Color(0.08, 0.08, 0.12, 1.0)
const COLOR_BADGE_CLEAR_BORDER := Color(0.97, 0.80, 0.08, 1.0)
const COLOR_BADGE_ACT_BORDER := Color(0.55, 0.62, 0.78, 0.85)
const COLOR_LABEL_BAR_BG := Color(0.04, 0.04, 0.08, 0.90)

const ZONE_BAR_H := 13
const BADGE_PAD_X := 2
const BADGE_PAD_Y := 1
const BADGE_POS := Vector2i(CONTENT_X + 2, CONTENT_X + 2)
const ARROW_HIT_PAD := 6
const CURSOR_GAP := 4
const LABEL_OFFSET_Y := -12
const SPECIAL_PORTRAIT_Y := 52
const SLOT_PORTRAIT_Y := 96
const LIVES_Y := 152
const CHAR_ROW_Y := 150
const NO_SAVE_CHAR_ROW_Y := 148
const SPECIAL_FRAME_POS := Vector2i(10, 42)
const SPECIAL_LABEL_Y := 18
const DELETE_LABEL_Y := 138
const DELETE_ROBOTNIK_Y := 54

## Posiciones locales (relativas a la esquina superior izquierda de la tarjeta)
## para las 7 esmeraldas de 12x8 alrededor del retrato del personaje.
## Índice = fase especial (0=verde, 1=roja, 2=azul, 3=azul_claro, 4=morada,
## 5=dorada, 6=naranja).
const EMERALD_RING_POS: Array[Vector2] = [
	Vector2(50, 86),  # 0 verde (arriba centro)
	Vector2(20, 96),  # 1 roja (arriba izquierda)
	Vector2(34, 136), # 2 azul (abajo izquierda)
	Vector2(80, 96),  # 3 azul claro (arriba derecha)
	Vector2(84, 118), # 4 morada (media derecha)
	Vector2(16, 118), # 5 dorada (media izquierda)
	Vector2(66, 136), # 6 naranja (abajo derecha)
]

const LABEL_EMPTY := "EMPTY"
const LABEL_CLEAR := "CLEAR"
const LABEL_LOCKED := "LOCKED"
const LABEL_NO_SAVE := "NO SAVE"
const LABEL_DELETE := "DELETE"

var column_index: int = 0
var kind: Kind = Kind.SLOT_EMPTY
var is_selected: bool = false
var is_delete_mode: bool = false
var is_clear: bool = false
var can_zone_up: bool = false
var can_zone_down: bool = false
var char_ready: bool = true

var _assets = null
var _border_color: Color = COLOR_BORDER_IDLE
var _outer_label: UiText = null
var _cursor_sprite: Sprite2D = null
var _thumb_sprite: Sprite2D = null
var _zone_bar_text: UiText = null
var _badge_text: UiText = null
var _badge_bg_rect: Rect2 = Rect2()
var _badge_border_color: Color = COLOR_BADGE_ACT_BORDER
var _show_badge: bool = false
var _show_zone_bar: bool = false
var _zone_arrow_up: Sprite2D = null
var _zone_arrow_down: Sprite2D = null
var _frame_sprite: Sprite2D = null
var _special_label_sprite: Sprite2D = null
var _robotnik_sprite: Sprite2D = null
var _portrait_sprite: Sprite2D = null
var _locked_label: UiText = null
var _emerald_sprites: Array[Sprite2D] = []
var _lives_text: UiText = null
var _char_name_text: UiText = null
var _char_arrow_left: Sprite2D = null
var _char_arrow_right: Sprite2D = null


func setup(p_column_index: int, p_assets) -> void:
	column_index = p_column_index
	_assets = p_assets
	_build_nodes()


func configure(state: Dictionary) -> void:
	kind = int(state.get("kind", Kind.SLOT_EMPTY)) as Kind
	is_selected = bool(state.get("selected", false))
	is_delete_mode = bool(state.get("delete_mode", false))
	is_clear = bool(state.get("game_complete", false))
	can_zone_up = bool(state.get("can_zone_up", false))
	can_zone_down = bool(state.get("can_zone_down", false))
	char_ready = bool(state.get("char_ready", true))
	var hide_label := bool(state.get("hide_label", false))

	modulate = COLOR_SELECTED_MODULATE if is_selected else COLOR_IDLE_MODULATE

	_border_color = _resolve_border_color()

	var label_str := str(state.get("column_label", ""))
	_outer_label.text = label_str
	_outer_label.selected = is_selected and not (is_delete_mode and kind == Kind.SLOT_OCCUPIED)
	_outer_label.disabled = is_delete_mode and kind != Kind.SLOT_OCCUPIED
	_outer_label.visible = (not hide_label) and label_str != ""
	_outer_label.position = Vector2(int(CARD_W / 2), LABEL_OFFSET_Y)

	var show_cursor := is_selected and _outer_label.visible and _assets != null and _assets.cursor != null
	_cursor_sprite.visible = show_cursor
	if show_cursor:
		var lbl_w := UiText.text_width(label_str)
		var cur_w := int(_assets.cursor.get_width())
		var cur_h := int(_assets.cursor.get_height())
		var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		_cursor_sprite.position = Vector2(
			int(CARD_W / 2) - int(lbl_w / 2) - CURSOR_GAP - cur_w,
			LABEL_OFFSET_Y + int((text_h - cur_h) / 2)
		)

	_hide_dynamic_parts()

	match kind:
		Kind.NO_SAVE:
			_apply_no_save(state)
		Kind.SLOT_EMPTY:
			_apply_empty_slot(state)
		Kind.SLOT_OCCUPIED:
			_apply_occupied_slot(state)
		Kind.DELETE:
			_apply_delete()

	queue_redraw()


func card_rect_in_parent() -> Rect2:
	return Rect2(position, Vector2(CARD_W, CARD_H))


func zone_arrow_up_rect_in_parent() -> Rect2:
	if _zone_arrow_up == null or not _zone_arrow_up.visible or _zone_arrow_up.texture == null:
		return Rect2()
	var r := Rect2(position + _zone_arrow_up.position, _zone_arrow_up.texture.get_size())
	return r.grow(ARROW_HIT_PAD)


func zone_arrow_down_rect_in_parent() -> Rect2:
	if _zone_arrow_down == null or not _zone_arrow_down.visible or _zone_arrow_down.texture == null:
		return Rect2()
	var r := Rect2(position + _zone_arrow_down.position, _zone_arrow_down.texture.get_size())
	return r.grow(ARROW_HIT_PAD)


func char_arrow_left_rect_in_parent() -> Rect2:
	if _char_arrow_left == null or not _char_arrow_left.visible or _char_arrow_left.texture == null:
		return Rect2()
	var r := Rect2(position + _char_arrow_left.position, _char_arrow_left.texture.get_size())
	return r.grow(ARROW_HIT_PAD)


func char_arrow_right_rect_in_parent() -> Rect2:
	if _char_arrow_right == null or not _char_arrow_right.visible or _char_arrow_right.texture == null:
		return Rect2()
	var r := Rect2(position + _char_arrow_right.position, _char_arrow_right.texture.get_size())
	return r.grow(ARROW_HIT_PAD)


func border_color() -> Color:
	return _border_color


func outer_border_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(CARD_W, CARD_H))


func zone_name_text() -> String:
	return _zone_bar_text.text if _zone_bar_text != null and _zone_bar_text.visible else ""


func badge_label_text() -> String:
	return _badge_text.text if _badge_text != null and _badge_text.visible else ""


func lives_label_text() -> String:
	return _lives_text.text if _lives_text != null and _lives_text.visible else ""


func char_name_label_text() -> String:
	return _char_name_text.text if _char_name_text != null and _char_name_text.visible else ""


func _resolve_border_color() -> Color:
	if is_delete_mode:
		if kind == Kind.SLOT_OCCUPIED:
			return COLOR_BORDER_DELETE
		return COLOR_BORDER_IDLE
	if is_selected:
		return COLOR_BORDER_SELECTED
	if kind == Kind.DELETE:
		return COLOR_BORDER_DELETE_IDLE
	return COLOR_BORDER_IDLE


func _hide_dynamic_parts() -> void:
	_thumb_sprite.visible = false
	_zone_bar_text.visible = false
	_badge_text.visible = false
	_show_badge = false
	_show_zone_bar = false
	_zone_arrow_up.visible = false
	_zone_arrow_down.visible = false
	_frame_sprite.visible = false
	_special_label_sprite.visible = false
	_robotnik_sprite.visible = false
	_portrait_sprite.visible = false
	_portrait_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_locked_label.visible = false
	for sp in _emerald_sprites:
		sp.visible = false
	_lives_text.visible = false
	_char_name_text.visible = false
	_char_arrow_left.visible = false
	_char_arrow_right.visible = false


func _apply_no_save(state: Dictionary) -> void:
	_frame_sprite.texture = _assets.marco_no_save
	_frame_sprite.visible = _frame_sprite.texture != null
	_frame_sprite.position = Vector2(SPECIAL_FRAME_POS)

	_special_label_sprite.texture = _assets.etiqueta_no_save
	_special_label_sprite.visible = _special_label_sprite.texture != null
	if _special_label_sprite.texture != null:
		var lw := int(_special_label_sprite.texture.get_width())
		_special_label_sprite.position = Vector2(int((CARD_W - lw) / 2), SPECIAL_LABEL_Y)

	_place_portrait(str(state.get("portrait_path", "")), SPECIAL_PORTRAIT_Y, char_ready, true)
	_place_char_selector(str(state.get("character_name", "")), NO_SAVE_CHAR_ROW_Y, char_ready)


func _apply_empty_slot(state: Dictionary) -> void:
	_thumb_sprite.texture = _assets.nuevo
	_thumb_sprite.visible = _thumb_sprite.texture != null
	_thumb_sprite.region_enabled = true
	_thumb_sprite.region_rect = THUMB_CROP
	_thumb_sprite.position = Vector2(THUMB_RECT.position)

	_show_zone_bar = true
	_zone_bar_text.visible = true
	_zone_bar_text.text = LABEL_EMPTY
	_zone_bar_text.selected = false
	_zone_bar_text.disabled = false
	_zone_bar_text.position = Vector2(int(CARD_W / 2), THUMB_RECT.end.y - ZONE_BAR_H + 2)

	_place_portrait(str(state.get("portrait_path", "")), SLOT_PORTRAIT_Y, char_ready, false)
	_place_char_selector(str(state.get("character_name", "")), CHAR_ROW_Y, char_ready)


func _apply_occupied_slot(state: Dictionary) -> void:
	var thumb_path := str(state.get("zone_thumb_path", ""))
	var thumb_tex: Texture2D = _assets.load_thumbnail(thumb_path)
	_thumb_sprite.texture = thumb_tex
	_thumb_sprite.visible = thumb_tex != null
	_thumb_sprite.region_enabled = true
	_thumb_sprite.region_rect = THUMB_CROP
	_thumb_sprite.position = Vector2(THUMB_RECT.position)

	_show_zone_bar = true
	_zone_bar_text.visible = true
	_zone_bar_text.text = str(state.get("zone_name", ""))
	_zone_bar_text.selected = is_selected and not is_delete_mode
	_zone_bar_text.disabled = false
	_zone_bar_text.position = Vector2(int(CARD_W / 2), THUMB_RECT.end.y - ZONE_BAR_H + 2)

	var badge := LABEL_CLEAR if is_clear else str(state.get("act_badge", "ACT 1"))
	if badge != "":
		_show_badge = true
		_badge_text.visible = true
		_badge_text.text = badge
		_badge_text.selected = is_clear
		_badge_text.disabled = false
		_badge_text.position = Vector2(BADGE_POS.x + BADGE_PAD_X, BADGE_POS.y + BADGE_PAD_Y)
		var bw := UiText.text_width(badge) + 2 * BADGE_PAD_X
		var bh := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD + 2 * BADGE_PAD_Y
		_badge_bg_rect = Rect2(BADGE_POS.x, BADGE_POS.y, bw, bh)
		_badge_border_color = COLOR_BADGE_CLEAR_BORDER if is_clear else COLOR_BADGE_ACT_BORDER

	if is_selected and not is_delete_mode:
		if can_zone_up and _assets.arrow_up != null:
			_zone_arrow_up.visible = true
			var aw := int(_assets.arrow_up.get_width())
			_zone_arrow_up.position = Vector2(int((CARD_W - aw) / 2), THUMB_RECT.position.y + 1)
		if can_zone_down and _assets.arrow_down != null:
			_zone_arrow_down.visible = true
			var aw := int(_assets.arrow_down.get_width())
			var ah := int(_assets.arrow_down.get_height())
			_zone_arrow_down.position = Vector2(int((CARD_W - aw) / 2), THUMB_RECT.end.y - ZONE_BAR_H - ah - 1)

	_place_portrait(str(state.get("portrait_path", "")), SLOT_PORTRAIT_Y, true, false)

	var raw_emeralds: Variant = state.get("emeralds", [])
	var emeralds: Array = raw_emeralds if typeof(raw_emeralds) == TYPE_ARRAY else []
	for i in EMERALD_RING_POS.size():
		var has_it := i < emeralds.size() and bool(emeralds[i])
		var sp := _emerald_sprites[i]
		sp.texture = _assets.emerald_texture(i, has_it)
		sp.position = EMERALD_RING_POS[i]
		sp.visible = sp.texture != null

	var lives := maxi(int(state.get("lives", 0)), 0)
	_lives_text.visible = true
	_lives_text.text = "1UP %02d" % lives
	_lives_text.selected = is_selected and not is_delete_mode
	_lives_text.disabled = false
	_lives_text.position = Vector2(int(CARD_W / 2), LIVES_Y)


func _apply_delete() -> void:
	_special_label_sprite.texture = _assets.etiqueta_delete
	_special_label_sprite.visible = _special_label_sprite.texture != null
	if _special_label_sprite.texture != null:
		var lw := int(_special_label_sprite.texture.get_width())
		_special_label_sprite.position = Vector2(int((CARD_W - lw) / 2), DELETE_LABEL_Y)

	_robotnik_sprite.texture = _assets.robotnik_del
	_robotnik_sprite.visible = _robotnik_sprite.texture != null
	if _robotnik_sprite.texture != null:
		var rw := int(_robotnik_sprite.texture.get_width())
		_robotnik_sprite.position = Vector2(int((CARD_W - rw) / 2), DELETE_ROBOTNIK_Y)


func _place_portrait(path: String, top_y: int, ready: bool, show_locked: bool) -> void:
	var tex: Texture2D = _assets.load_portrait(path)
	if tex == null:
		return
	var tw := int(tex.get_width())
	var th := int(tex.get_height())
	_portrait_sprite.texture = tex
	_portrait_sprite.visible = true
	_portrait_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) if ready else COLOR_SILHOUETTE
	_portrait_sprite.position = Vector2(int((CARD_W - tw) / 2), top_y + maxi(0, int((42 - th) / 2)))
	if not ready:
		_locked_label.visible = true
		_locked_label.text = LABEL_LOCKED
		_locked_label.disabled = true
		_locked_label.selected = false
		_locked_label.position = Vector2(int(CARD_W / 2), top_y + 16)
	elif show_locked:
		_locked_label.visible = false


func _place_char_selector(char_name: String, row_y: int, ready: bool) -> void:
	_char_name_text.visible = char_name != ""
	_char_name_text.text = char_name
	_char_name_text.selected = is_selected and ready and not is_delete_mode
	_char_name_text.disabled = not ready
	_char_name_text.position = Vector2(int(CARD_W / 2), row_y)

	if is_selected and not is_delete_mode:
		var name_w := UiText.text_width(char_name)
		var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		var gap := 4
		if _assets.arrow_left != null:
			_char_arrow_left.visible = true
			var lw := int(_assets.arrow_left.get_width())
			var lh := int(_assets.arrow_left.get_height())
			_char_arrow_left.position = Vector2(
				int(CARD_W / 2) - int(name_w / 2) - gap - lw,
				row_y + int((text_h - lh) / 2)
			)
		if _assets.arrow_right != null:
			_char_arrow_right.visible = true
			var rh := int(_assets.arrow_right.get_height())
			_char_arrow_right.position = Vector2(
				int(CARD_W / 2) + int(name_w / 2) + gap,
				row_y + int((text_h - rh) / 2)
			)


func _build_nodes() -> void:
	_outer_label = _make_text("ColumnLabel", UiText.Align.CENTER)
	_cursor_sprite = _make_sprite("Cursor", _assets.cursor)
	_thumb_sprite = _make_sprite("Thumb", null)
	_zone_bar_text = _make_text("ZoneName", UiText.Align.CENTER)
	_badge_text = _make_text("Badge", UiText.Align.LEFT)
	_zone_arrow_up = _make_sprite("ZoneArrowUp", _assets.arrow_up)
	_zone_arrow_down = _make_sprite("ZoneArrowDown", _assets.arrow_down)
	_frame_sprite = _make_sprite("SpecialFrame", null)
	_special_label_sprite = _make_sprite("SpecialLabel", null)
	_robotnik_sprite = _make_sprite("Robotnik", _assets.robotnik_del)
	_portrait_sprite = _make_sprite("Portrait", null)
	_locked_label = _make_text("LockedLabel", UiText.Align.CENTER)

	_emerald_sprites.clear()
	for i in EMERALD_RING_POS.size():
		_emerald_sprites.append(_make_sprite("Emerald_%d" % i, _assets.emerald_grey))

	_lives_text = _make_text("Lives", UiText.Align.CENTER)
	_char_name_text = _make_text("CharacterName", UiText.Align.CENTER)
	_char_arrow_left = _make_sprite("CharArrowLeft", _assets.arrow_left)
	_char_arrow_right = _make_sprite("CharArrowRight", _assets.arrow_right)

	_hide_dynamic_parts()


func _make_sprite(node_name: String, tex: Texture2D) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = tex
	add_child(sp)
	return sp


func _make_text(node_name: String, alignment: UiText.Align) -> UiText:
	var t := UiText.new()
	t.name = node_name
	t.align = alignment
	add_child(t)
	return t


func _draw() -> void:
	var panel_color := COLOR_PANEL_SLOT
	if kind == Kind.NO_SAVE:
		panel_color = COLOR_PANEL_NO_SAVE
	elif kind == Kind.DELETE:
		panel_color = COLOR_PANEL_DELETE

	# Fondo interior único de la tarjeta (cubre ventana superior y recuadro inferior).
	draw_rect(Rect2(CONTENT_X, CONTENT_X, CONTENT_W, CARD_H - 2 * CONTENT_X), panel_color, true)

	# Divisor sutil interno solo en tarjetas de ranura (sin partir el marco dorado exterior).
	if kind == Kind.SLOT_EMPTY or kind == Kind.SLOT_OCCUPIED:
		draw_rect(Rect2(CONTENT_X, DIVIDER_Y, CONTENT_W, DIVIDER_H), COLOR_DIVIDER, true)

	# Barra oscura tras el nombre de zona en la ventana superior.
	if _show_zone_bar:
		draw_rect(
			Rect2(THUMB_RECT.position.x, THUMB_RECT.end.y - ZONE_BAR_H, THUMB_RECT.size.x, ZONE_BAR_H),
			COLOR_ZONE_BAR_BG,
			true
		)

	# Fondo y borde de la insignia ACT N / CLEAR.
	if _show_badge and _badge_bg_rect.size != Vector2.ZERO:
		var bg := COLOR_BADGE_CLEAR_BG if is_clear else COLOR_BADGE_BG
		draw_rect(_badge_bg_rect, bg, true)
		_draw_outline(_badge_bg_rect, _badge_border_color, 1.0)

	# Fondo oscuro tras las etiquetas gráficas de NO SAVE y DELETE.
	if kind == Kind.NO_SAVE and _special_label_sprite != null and _special_label_sprite.visible and _special_label_sprite.texture != null:
		var r := Rect2(_special_label_sprite.position - Vector2(4, 2), _special_label_sprite.texture.get_size() + Vector2(8, 4))
		draw_rect(r, COLOR_LABEL_BAR_BG, true)
	elif kind == Kind.DELETE and _special_label_sprite != null and _special_label_sprite.visible and _special_label_sprite.texture != null:
		var r := Rect2(_special_label_sprite.position - Vector2(4, 2), _special_label_sprite.texture.get_size() + Vector2(8, 4))
		draw_rect(r, COLOR_LABEL_BAR_BG, true)

	# Línea interior oscura (1 px) + UN SOLO rectángulo exterior de selección.
	_draw_outline(
		Rect2(BORDER_W, BORDER_W, CARD_W - 2 * BORDER_W, CARD_H - 2 * BORDER_W),
		COLOR_INNER_DARK,
		float(INNER_LINE)
	)
	_draw_outline(Rect2(0.0, 0.0, CARD_W, CARD_H), _border_color, float(BORDER_W))


func _draw_outline(rect: Rect2, color: Color, thickness: float) -> void:
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, thickness), color, true)
	draw_rect(Rect2(rect.position.x, rect.end.y - thickness, rect.size.x, thickness), color, true)
	draw_rect(Rect2(rect.position.x, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)
	draw_rect(Rect2(rect.end.x - thickness, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)
