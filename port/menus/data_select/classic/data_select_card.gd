extends Node2D
## Tarjeta individual de una columna de Data Select (A112 / A126).
##
## Dibuja NO SAVE (solo su marco original y etiqueta), ranuras SLOT 1..8 con
## marco propio en forma de T (pantalla ancha arriba + marco_ranura.png detrás
## abajo) o DELETE (solo Robotnik y su cartel). El rectángulo de selección
## aparte lo dibuja DataSelectClassicView encima de la fila.

const Kind := DataSelectColumns.Kind

const CARD_W := 112
const CARD_H := 170
const TOP_FRAME_RECT := Rect2(0, 0, 112, 82)
const TOP_BORDER_W := 3
const INNER_LINE := 1
const TOP_SHADOW_OFFSET := Vector2(3, 3)
const CONTENT_X := TOP_BORDER_W + INNER_LINE # 4
const CONTENT_W := CARD_W - 2 * CONTENT_X # 104
const THUMB_RECT := Rect2i(4, 4, 104, 74)
const THUMB_CROP := Rect2(4.0, 19.0, 104.0, 74.0)

const LOWER_FRAME_POS := Vector2i(10, 78)
const LOWER_FRAME_SIZE := Vector2i(92, 93)
## Hueco transparente interior de marco_ranura.png (92x93) colocado en (10, 78).
const LOWER_HOLE_RECT := Rect2(17, 86, 78, 77)

const SAFE_CONTENT_X := 10
const SAFE_CONTENT_MAX_W := 92

const COLOR_FRAME_WHITE := Color(248.0 / 255.0, 248.0 / 255.0, 248.0 / 255.0, 1.0)
const COLOR_FRAME_SHADOW := Color(8.0 / 255.0, 0.0, 0.0, 1.0)
const COLOR_INNER_DARK := Color(0.03, 0.03, 0.05, 1.0)
const COLOR_PANEL_SLOT := Color(0.06, 0.06, 0.12, 1.0)
const COLOR_BADGE_BG := Color(0.05, 0.06, 0.12, 0.82)
const COLOR_BADGE_CLEAR_BG := Color(0.18, 0.11, 0.02, 0.88)
const COLOR_ZONE_BAR_BG := Color(0.04, 0.04, 0.09, 0.86)
const COLOR_IDLE_MODULATE := Color(0.62, 0.62, 0.68, 1.0)
const COLOR_SELECTED_MODULATE := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_SILHOUETTE := Color(0.08, 0.08, 0.12, 1.0)
const COLOR_BADGE_CLEAR_BORDER := Color(0.97, 0.80, 0.08, 1.0)
const COLOR_BADGE_ACT_BORDER := Color(0.55, 0.62, 0.78, 0.85)
const COLOR_LABEL_BAR_BG := Color(0.04, 0.04, 0.08, 0.90)

const ZONE_BAR_H_1 := 12
const ZONE_BAR_H_2 := 21
const ZONE_LINE_GAP := 1
const BADGE_X := 8
const BADGE_PAD_X := 1
const BADGE_PAD_Y := 1
const BADGE_POS := Vector2i(BADGE_X, THUMB_RECT.position.y + 2)
const ARROW_HIT_PAD := 6
const CURSOR_GAP := 4
const LABEL_OFFSET_Y := -12
const SLOT_PORTRAIT_Y := 96
const SLOT_PORTRAIT_BOX_H := 42
const LIVES_Y := 152
const CHAR_ROW_Y := 150
const NO_SAVE_CHAR_ROW_Y := 148
const SPECIAL_FRAME_POS := Vector2i(10, 42)
## Hueco transparente interior de marco_no_save.png (92x93) en (10, 42): x=7..84, y=8..84.
const NO_SAVE_HOLE_Y := SPECIAL_FRAME_POS.y + 8
const NO_SAVE_HOLE_H := 77
const SPECIAL_LABEL_Y := 18
const DELETE_LABEL_Y := 138
const DELETE_ROBOTNIK_Y := 54

## Posiciones locales (relativas a la esquina superior izquierda de la tarjeta)
## para las 7 esmeraldas de 12x8 alrededor del retrato dentro del hueco de
## marco_ranura.png (x: 17..95, y: 86..163).
## Índice = fase especial (0=verde, 1=roja, 2=azul, 3=azul_claro, 4=morada,
## 5=dorada, 6=naranja).
const EMERALD_RING_POS: Array[Vector2] = [
	Vector2(50, 86),  # 0 verde (arriba centro)
	Vector2(20, 96),  # 1 roja (arriba izquierda)
	Vector2(34, 136), # 2 azul (abajo izquierda)
	Vector2(80, 96),  # 3 azul claro (arriba derecha)
	Vector2(82, 118), # 4 morada (media derecha)
	Vector2(18, 118), # 5 dorada (media izquierda)
	Vector2(66, 136), # 6 naranja (abajo derecha)
]

const LABEL_EMPTY := "EMPTY"
const LABEL_CLEAR := "CLEAR"
const LABEL_LOCKED := "LOCKED"
const LABEL_DEV := "DEV"

var column_index: int = 0
var kind: Kind = Kind.SLOT_EMPTY
var is_selected: bool = false
var is_delete_mode: bool = false
var is_clear: bool = false
var can_zone_up: bool = false
var can_zone_down: bool = false
var char_ready: bool = true
var char_dev: bool = false

class _TopFrameDrawer extends Node2D:
	var active: bool = false

	func _draw() -> void:
		if not active:
			return
		# Sombra negra desplazada 3 px a la derecha y abajo.
		draw_rect(
			Rect2(TOP_FRAME_RECT.position + TOP_SHADOW_OFFSET, TOP_FRAME_RECT.size),
			COLOR_FRAME_SHADOW,
			true
		)
		# Fondo interior oscuro de la pantalla superior.
		draw_rect(Rect2(THUMB_RECT), COLOR_PANEL_SLOT, true)
		# Borde blanco de 3 px y línea interior oscura de 1 px.
		_draw_box_outline(TOP_FRAME_RECT, COLOR_FRAME_WHITE, float(TOP_BORDER_W))
		_draw_box_outline(
			Rect2(
				TOP_BORDER_W,
				TOP_BORDER_W,
				TOP_FRAME_RECT.size.x - 2.0 * TOP_BORDER_W,
				TOP_FRAME_RECT.size.y - 2.0 * TOP_BORDER_W
			),
			COLOR_INNER_DARK,
			float(INNER_LINE)
		)

	func _draw_box_outline(rect: Rect2, color: Color, thickness: float) -> void:
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, thickness), color, true)
		draw_rect(Rect2(rect.position.x, rect.end.y - thickness, rect.size.x, thickness), color, true)
		draw_rect(Rect2(rect.position.x, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)
		draw_rect(Rect2(rect.end.x - thickness, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)


class _OverlayDrawer extends Node2D:
	var show_zone_bar: bool = false
	var zone_bar_h: int = ZONE_BAR_H_1
	var show_badge: bool = false
	var badge_rect: Rect2 = Rect2()
	var badge_bg: Color = COLOR_BADGE_BG
	var badge_border: Color = COLOR_BADGE_ACT_BORDER
	var label_bar_rect: Rect2 = Rect2()

	func _draw() -> void:
		if show_zone_bar:
			draw_rect(
				Rect2(THUMB_RECT.position.x, THUMB_RECT.end.y - zone_bar_h, THUMB_RECT.size.x, zone_bar_h),
				COLOR_ZONE_BAR_BG,
				true
			)
		if show_badge and badge_rect.size != Vector2.ZERO:
			draw_rect(badge_rect, badge_bg, true)
			draw_rect(Rect2(badge_rect.position.x, badge_rect.position.y, badge_rect.size.x, 1.0), badge_border, true)
			draw_rect(Rect2(badge_rect.position.x, badge_rect.end.y - 1.0, badge_rect.size.x, 1.0), badge_border, true)
			draw_rect(Rect2(badge_rect.position.x, badge_rect.position.y + 1.0, 1.0, maxf(badge_rect.size.y - 2.0, 0.0)), badge_border, true)
			draw_rect(Rect2(badge_rect.end.x - 1.0, badge_rect.position.y + 1.0, 1.0, maxf(badge_rect.size.y - 2.0, 0.0)), badge_border, true)
		if label_bar_rect.size != Vector2.ZERO:
			draw_rect(label_bar_rect, COLOR_LABEL_BAR_BG, true)


var _assets = null
var _lower_frame_sprite: Sprite2D = null
var _top_frame_drawer: _TopFrameDrawer = null
var _overlay_drawer: _OverlayDrawer = null
var _outer_label: UiText = null
var _cursor_sprite: Sprite2D = null
var _thumb_sprite: Sprite2D = null
var _zone_full_name: String = ""
var _zone_lines: Array[String] = []
var _zone_bar_text: UiText = null
var _zone_bar_text_2: UiText = null
var _badge_text: UiText = null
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


static func split_zone_name(full_name: String, max_width: int = SAFE_CONTENT_MAX_W) -> Array[String]:
	if full_name == "":
		return []
	if UiText.text_width(full_name) <= max_width:
		return [full_name]
	var words := full_name.split(" ", false)
	if words.size() <= 1:
		return [full_name]
	var best_idx := 1
	var best_max_w := 999999
	for split_i in range(1, words.size()):
		var left := " ".join(words.slice(0, split_i))
		var right := " ".join(words.slice(split_i))
		var w := maxi(UiText.text_width(left), UiText.text_width(right))
		if w < best_max_w:
			best_max_w = w
			best_idx = split_i
	var line1 := " ".join(words.slice(0, best_idx))
	var line2 := " ".join(words.slice(best_idx))
	return [line1, line2]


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
	char_dev = bool(state.get("char_dev", false))
	var hide_label := bool(state.get("hide_label", false))

	modulate = COLOR_SELECTED_MODULATE if is_selected else COLOR_IDLE_MODULATE

	var label_str := str(state.get("column_label", ""))
	if state.has("form_name"):
		label_str += " " + str(state["form_name"])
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

	_update_label_bar()
	_top_frame_drawer.queue_redraw()
	_overlay_drawer.queue_redraw()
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


func top_frame_rect() -> Rect2:
	return TOP_FRAME_RECT


func lower_frame_rect() -> Rect2:
	return Rect2(Vector2(LOWER_FRAME_POS), Vector2(LOWER_FRAME_SIZE))


func frame_signature() -> Dictionary:
	var is_slot := (kind == Kind.SLOT_EMPTY or kind == Kind.SLOT_OCCUPIED)
	return {
		"is_slot": is_slot,
		"top_visible": _top_frame_drawer != null and _top_frame_drawer.active,
		"top_rect": TOP_FRAME_RECT,
		"top_border_color": COLOR_FRAME_WHITE,
		"lower_visible": _lower_frame_sprite != null and _lower_frame_sprite.visible,
		"lower_rect": lower_frame_rect(),
	}


func zone_name_text() -> String:
	return _zone_full_name if _zone_bar_text != null and _zone_bar_text.visible else ""


func badge_label_text() -> String:
	return _badge_text.text if _badge_text != null and _badge_text.visible else ""


func badge_rect() -> Rect2:
	return _overlay_drawer.badge_rect if _overlay_drawer != null and _overlay_drawer.show_badge else Rect2()


func zone_arrow_up_visual_rect() -> Rect2:
	if _zone_arrow_up == null or not _zone_arrow_up.visible or _zone_arrow_up.texture == null:
		return Rect2()
	return Rect2(_zone_arrow_up.position, _zone_arrow_up.texture.get_size())


func portrait_rect() -> Rect2:
	if _portrait_sprite == null or not _portrait_sprite.visible or _portrait_sprite.texture == null:
		return Rect2()
	return Rect2(_portrait_sprite.position, _portrait_sprite.texture.get_size())


func lives_label_text() -> String:
	return _lives_text.text if _lives_text != null and _lives_text.visible else ""


func _enable_slot_frame(enabled: bool) -> void:
	_lower_frame_sprite.visible = enabled and _lower_frame_sprite.texture != null
	_top_frame_drawer.active = enabled


func _set_zone_bar(full_name: String, selected_style: bool) -> int:
	_zone_full_name = full_name
	_zone_lines = split_zone_name(full_name, SAFE_CONTENT_MAX_W)
	var two_lines := _zone_lines.size() > 1
	var bar_h := ZONE_BAR_H_2 if two_lines else ZONE_BAR_H_1
	_overlay_drawer.show_zone_bar = true
	_overlay_drawer.zone_bar_h = bar_h

	if two_lines:
		var line_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		var top_y := THUMB_RECT.end.y - bar_h + 2
		_zone_bar_text.visible = true
		_zone_bar_text.text = _zone_lines[0]
		_zone_bar_text.selected = selected_style
		_zone_bar_text.disabled = false
		_zone_bar_text.position = Vector2(int(CARD_W / 2), top_y)
		_zone_bar_text_2.visible = true
		_zone_bar_text_2.text = _zone_lines[1]
		_zone_bar_text_2.selected = selected_style
		_zone_bar_text_2.disabled = false
		_zone_bar_text_2.position = Vector2(int(CARD_W / 2), top_y + line_h + ZONE_LINE_GAP)
	else:
		_zone_bar_text.visible = true
		_zone_bar_text.text = _zone_lines[0] if not _zone_lines.is_empty() else ""
		_zone_bar_text.selected = selected_style
		_zone_bar_text.disabled = false
		_zone_bar_text.position = Vector2(int(CARD_W / 2), THUMB_RECT.end.y - bar_h + 2)
		_zone_bar_text_2.visible = false
		_zone_bar_text_2.text = ""
	return bar_h


func _update_label_bar() -> void:
	if (kind == Kind.NO_SAVE or kind == Kind.DELETE) and _special_label_sprite != null and _special_label_sprite.visible and _special_label_sprite.texture != null:
		_overlay_drawer.label_bar_rect = Rect2(
			_special_label_sprite.position - Vector2(4, 2),
			_special_label_sprite.texture.get_size() + Vector2(8, 4)
		)
	else:
		_overlay_drawer.label_bar_rect = Rect2()


func _hide_dynamic_parts() -> void:
	_enable_slot_frame(false)
	_thumb_sprite.visible = false
	_zone_full_name = ""
	_zone_lines.clear()
	_zone_bar_text.visible = false
	_zone_bar_text_2.visible = false
	_badge_text.visible = false
	_overlay_drawer.show_zone_bar = false
	_overlay_drawer.show_badge = false
	_overlay_drawer.badge_rect = Rect2()
	_overlay_drawer.label_bar_rect = Rect2()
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

	_place_portrait(str(state.get("portrait_path", "")), NO_SAVE_HOLE_Y, char_ready, true, NO_SAVE_HOLE_H)
	_place_char_selector(str(state.get("character_name", "")), NO_SAVE_CHAR_ROW_Y, char_ready)


func _apply_empty_slot(state: Dictionary) -> void:
	_enable_slot_frame(true)
	_thumb_sprite.texture = _assets.nuevo
	_thumb_sprite.visible = _thumb_sprite.texture != null
	_thumb_sprite.region_enabled = true
	_thumb_sprite.region_rect = THUMB_CROP
	_thumb_sprite.position = Vector2(THUMB_RECT.position)

	_set_zone_bar(LABEL_EMPTY, false)

	_place_portrait(str(state.get("portrait_path", "")), SLOT_PORTRAIT_Y, char_ready, false)
	_place_char_selector(str(state.get("character_name", "")), CHAR_ROW_Y, char_ready)


func _apply_occupied_slot(state: Dictionary) -> void:
	_enable_slot_frame(true)
	var thumb_path := str(state.get("zone_thumb_path", ""))
	var thumb_tex: Texture2D = _assets.load_thumbnail(thumb_path)
	_thumb_sprite.texture = thumb_tex
	_thumb_sprite.visible = thumb_tex != null
	_thumb_sprite.region_enabled = true
	_thumb_sprite.region_rect = THUMB_CROP
	_thumb_sprite.position = Vector2(THUMB_RECT.position)

	var bar_h := _set_zone_bar(str(state.get("zone_name", "")), is_selected and not is_delete_mode)

	var badge := LABEL_CLEAR if is_clear else str(state.get("act_badge", "ACT 1"))
	if badge != "":
		_overlay_drawer.show_badge = true
		_badge_text.visible = true
		_badge_text.text = badge
		_badge_text.selected = is_clear
		_badge_text.disabled = false
		_badge_text.position = Vector2(BADGE_POS.x + BADGE_PAD_X, BADGE_POS.y + BADGE_PAD_Y)
		var bw := UiText.text_width(badge) + 2 * BADGE_PAD_X
		var bh := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD + 2 * BADGE_PAD_Y
		_overlay_drawer.badge_rect = Rect2(BADGE_POS.x, BADGE_POS.y, bw, bh)
		_overlay_drawer.badge_bg = COLOR_BADGE_CLEAR_BG if is_clear else COLOR_BADGE_BG
		_overlay_drawer.badge_border = COLOR_BADGE_CLEAR_BORDER if is_clear else COLOR_BADGE_ACT_BORDER

	if is_selected and not is_delete_mode:
		if can_zone_up and _assets.arrow_up != null:
			_zone_arrow_up.visible = true
			var aw := int(_assets.arrow_up.get_width())
			_zone_arrow_up.position = Vector2(int((CARD_W - aw) / 2), THUMB_RECT.position.y + 1)
		if can_zone_down and _assets.arrow_down != null:
			_zone_arrow_down.visible = true
			var aw := int(_assets.arrow_down.get_width())
			var ah := int(_assets.arrow_down.get_height())
			_zone_arrow_down.position = Vector2(int((CARD_W - aw) / 2), THUMB_RECT.end.y - bar_h - ah - 1)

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


func _place_portrait(path: String, top_y: int, ready: bool, show_locked: bool, box_h: int = SLOT_PORTRAIT_BOX_H) -> void:
	var tex: Texture2D = _assets.load_portrait(path)
	if tex == null:
		return
	var tw := int(tex.get_width())
	var th := int(tex.get_height())
	_portrait_sprite.texture = tex
	_portrait_sprite.visible = true
	_portrait_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) if ready else COLOR_SILHOUETTE
	_portrait_sprite.position = Vector2(int((CARD_W - tw) / 2), top_y + maxi(0, int((box_h - th) / 2)))
	if not ready:
		var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		_locked_label.visible = true
		_locked_label.text = LABEL_LOCKED
		_locked_label.disabled = true
		_locked_label.selected = false
		_locked_label.position = Vector2(int(CARD_W / 2), top_y + maxi(0, int((box_h - text_h) / 2)))
	elif char_dev:
		# DEV va abajo para no tapar el retrato.
		var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
		_locked_label.visible = true
		_locked_label.text = LABEL_DEV
		_locked_label.disabled = false
		_locked_label.selected = true
		_locked_label.position = Vector2(int(CARD_W / 2), top_y + box_h - text_h)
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
		var min_left := LOWER_FRAME_POS.x + 4 # 14
		var max_right := LOWER_FRAME_POS.x + LOWER_FRAME_SIZE.x - 4 # 98
		if _assets.arrow_left != null:
			_char_arrow_left.visible = true
			var lw := int(_assets.arrow_left.get_width())
			var lh := int(_assets.arrow_left.get_height())
			var lx := maxi(int(CARD_W / 2) - int(name_w / 2) - gap - lw, min_left)
			_char_arrow_left.position = Vector2(lx, row_y + int((text_h - lh) / 2))
		if _assets.arrow_right != null:
			_char_arrow_right.visible = true
			var rw := int(_assets.arrow_right.get_width())
			var rh := int(_assets.arrow_right.get_height())
			var rx := mini(int(CARD_W / 2) + int(name_w / 2) + gap, max_right - rw)
			_char_arrow_right.position = Vector2(rx, row_y + int((text_h - rh) / 2))


func _build_nodes() -> void:
	# Orden de dibujo estricto (sin z_index):
	# 1. _draw() del nodo: panel oscuro solo dentro del hueco de marco_ranura.
	# 2. marco_ranura.png detrás de la pantalla superior.
	_lower_frame_sprite = _make_sprite("LowerFrame", _assets.marco_ranura)
	_lower_frame_sprite.position = Vector2(LOWER_FRAME_POS)

	# 3. Marco superior blanco con sombra + fondo oscuro de la miniatura.
	_top_frame_drawer = _TopFrameDrawer.new()
	_top_frame_drawer.name = "TopFrame"
	add_child(_top_frame_drawer)

	# 4. Miniatura y capas de texto/insignia encima de la miniatura.
	_thumb_sprite = _make_sprite("Thumb", null)
	_overlay_drawer = _OverlayDrawer.new()
	_overlay_drawer.name = "Overlay"
	add_child(_overlay_drawer)

	_outer_label = _make_text("ColumnLabel", UiText.Align.CENTER)
	_cursor_sprite = _make_sprite("Cursor", _assets.cursor)
	_zone_bar_text = _make_text("ZoneName", UiText.Align.CENTER)
	_zone_bar_text_2 = _make_text("ZoneNameLine2", UiText.Align.CENTER)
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
	# Panel oscuro solo dentro del hueco de marco_ranura.png en ranuras.
	# NO SAVE y DELETE no llevan tarjeta rectangular de fondo.
	if kind == Kind.SLOT_EMPTY or kind == Kind.SLOT_OCCUPIED:
		draw_rect(LOWER_HOLE_RECT, COLOR_PANEL_SLOT, true)
