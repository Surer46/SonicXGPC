class_name ActSelectTouchView
extends TouchScreenView
## Vista táctil de Act Select (A215): carrusel de zonas, placas de actos y
## columna de personajes en medallones.
##
## Solo dibujo y gestos. Recibe el estado ya calculado y avisa con señales: no
## cambia de escena, no suena, no guarda y no decide qué está bloqueado.

signal zone_focused(index: int)
signal zone_restored(index: int)
## *_tapped avisa al tocar (elige el acto y suena); act_activated y
## back_requested, al acabar el parpadeo.
signal act_tapped(index: int)
signal back_tapped
signal act_activated
signal character_selected(index: int)
signal back_requested
## Cursor del mando (A221): paso de acto o de zona, y salto a los personajes.
signal act_stepped(delta: int)
signal zone_stepped(delta: int)
signal cursor_moved
## Pestañas de sección (A618).
signal section_selected(index: int)

const TAB_HEIGHT := 26
const TAB_MAX_WIDTH := 100
const TAB_GAP := 2
const FIGURE_SCALE := 2.0
const LABEL_LOCKED := "LOCKED"
const LABEL_DEV := "DEV"

const CENTER_RADIUS := 56
const SIDE_RADIUS := 34
const MIN_SIDE_RADIUS := 25
const CHAR_RADIUS := 25
const BACK_RADIUS := 19

const MAX_SPACING := 135
const MIN_SPACING := 80
const EDGE_MARGIN := 3
const HEADER_GAP := 4
const COMPACT_WIDTH := 360

const RIBBON_LEFT_Y := 30
const RIBBON_RIGHT_Y := -16
const LEFT_DROP := 16.0
const RIGHT_DROP := -6.0

const CHAR_X_WIDE := 36
const CHAR_X_COMPACT := 28
const CHAR_TOP_Y := 56
const CHAR_STEP_Y := 62
const CHAR_MIN_STEP_Y := 54
const CHAR_COL_GAP := 4
const CHAR_DIM_MODULATE := Color(0.28, 0.28, 0.28, 1.0)
const CHAR_PORTRAIT_PAD := 4

const PLATE_HEIGHT_WIDE := 34
const PLATE_HEIGHT_COMPACT := 30
## Con este ancho ACT 1 y START van centrados sin rozar la franja a cuadros.
const PLATE_MAX_WIDTH := 116
const PLATE_MIN_WIDTH := 48
const PLATE_GAP := 2
const DEV_TAG_GAP := 2

const TITLE_GAP_ABOVE_PLATES := 4
const PLATES_FROM_BOTTOM_WIDE := 66
const PLATES_FROM_BOTTOM_COMPACT := 78
const DOTS_FROM_BOTTOM := 10
const BACK_FROM_CORNER := 27
const BACK_FROM_CORNER_COMPACT := 23

const TITLE_DEFAULT_HEIGHT := 16

var missing_assets: Array[String] = []
## true: enseña el acto elegido (mando). Con el dedo no hay selección fija.
var show_cursor := false:
	set(value):
		show_cursor = value
		_refresh()
## El cursor del mando está en la columna de personajes.
var _chars_focus := false
## El cursor del mando está en las pestañas.
var _tabs_focus := false
var _sections_enabled := false
var _section := 0
var _tabs_root: Node2D = null
## Por sección: {plate, label}.
var _tab_items: Array[Dictionary] = []

var _zones: Array[Dictionary] = []
var _selected_zone: int = 0
var _selected_act: int = 0
var _characters: Array[Dictionary] = []
var _selected_char: int = 0
var _chosen_char_id: String = ""
var _is_debug: bool = false

## Por zona: {medal, state_label}.
var _zone_items: Array[Dictionary] = []
## Por acto de la zona actual: {plate, title, fallback_label, dev_label}.
var _act_items: Array[Dictionary] = []
## Por personaje: {medal, portrait}.
var _char_items: Array[Dictionary] = []

var _motion := CarouselMotion.new()
var _center := Vector2.ZERO
var _center_radius := CENTER_RADIUS
var _side_radius := SIDE_RADIUS
var _spacing := float(MAX_SPACING)
var _content_cx := 0
var _char_col_right := 0
var _plate_width := PLATE_MAX_WIDTH
var _plate_height := PLATE_HEIGHT_WIDE
var _plates_y := 0
var _drag_origin_index := 0
var _last_drag_center := -1
var _dragging := false
var _thumb_cache: Dictionary = {}
var _portrait_cache: Dictionary = {}

var _ribbon: TouchRibbon = null
var _medals_root: Node2D = null
var _chars_root: Node2D = null
var _title: TouchTitle = null
var _plates_root: Node2D = null
var _dots: TouchDots = null
var _back: TouchRoundButton = null


func _init() -> void:
	super()
	_ribbon = TouchRibbon.new()
	_ribbon.name = "Ribbon"
	add_child(_ribbon)
	_medals_root = Node2D.new()
	_medals_root.name = "ZoneMedals"
	add_child(_medals_root)
	_chars_root = Node2D.new()
	_chars_root.name = "CharacterMedals"
	add_child(_chars_root)
	_title = TouchTitle.new()
	_title.name = "ZoneTitle"
	_title.set_align(UiText.Align.CENTER)
	add_child(_title)
	_plates_root = Node2D.new()
	_plates_root.name = "ActPlates"
	add_child(_plates_root)
	_build_tabs()
	_dots = TouchDots.new()
	_dots.name = "Dots"
	add_child(_dots)
	_back = TouchRoundButton.new()
	_back.name = "Back"
	_back.set_radius(BACK_RADIUS)
	_back.set_icon("volver")
	add_child(_back)


## Antes de set_state(). Sin secciones (publicación) no hay pestañas.
func set_sections(enabled: bool, selected: int) -> void:
	_sections_enabled = enabled
	_section = selected
	_tabs_root.visible = enabled


func set_state(
	zones: Array[Dictionary],
	selected_zone: int,
	selected_act: int,
	characters: Array[Dictionary],
	selected_char: int,
	chosen_char_id: String,
	is_debug: bool
) -> void:
	_blink.cancel()
	var zones_changed := _zones_differ(zones)
	var chars_changed := _characters_differ(characters)
	_zones = zones.duplicate(true)
	_selected_zone = clampi(selected_zone, 0, maxi(_zones.size() - 1, 0))
	_selected_act = maxi(0, selected_act)
	_characters = characters.duplicate(true)
	_selected_char = clampi(selected_char, 0, maxi(_characters.size() - 1, 0))
	_chosen_char_id = chosen_char_id
	_is_debug = is_debug

	if zones_changed:
		_rebuild_zones()
	if chars_changed:
		_rebuild_characters()
	_sync_motion()
	_rebuild_act_plates()
	if _view != Vector2i.ZERO:
		_apply_layout()
	else:
		_refresh()


func _on_shown() -> void:
	_sync_motion(true)
	_refresh()


## Mando (A221): izquierda y derecha recorren los actos (a la izquierda del
## primero están los personajes), arriba y abajo las zonas. Aceptar hace lo mismo
## que tocar la placa. Atrás lo resuelve la pantalla.
func handle_pad(event: InputEvent) -> bool:
	if _blink.is_running():
		return true
	if UiInput.is_char_prev(event) or UiInput.is_char_next(event):
		_pad_character(-1 if UiInput.is_char_prev(event) else 1)
		return true
	var vertical := -1 if UiInput.is_up(event) else (1 if UiInput.is_down(event) else 0)
	var horizontal := -1 if UiInput.is_left(event) else (1 if UiInput.is_right(event) else 0)
	var accept := UiInput.is_accept(event)
	if vertical == 0 and horizontal == 0 and not accept:
		return false
	if _tabs_focus:
		_pad_tabs(horizontal, vertical > 0 or accept)
	elif _chars_focus:
		# Subir desde el primer personaje lleva a las pestañas.
		if vertical < 0 and _sections_enabled and _selected_char == 0:
			_set_tabs_focus(true)
		elif vertical != 0:
			_pad_character(vertical)
		elif horizontal > 0 or accept:
			_set_chars_focus(false)
	elif vertical != 0:
		zone_stepped.emit(vertical)
	elif accept:
		_play_act(_selected_act)
	elif horizontal < 0 and _selected_act == 0 and _characters.size() > 1:
		_set_chars_focus(true)
	else:
		act_stepped.emit(horizontal)
	return true


## Izquierda y derecha cambian de sección; abajo o aceptar vuelven a los
## personajes.
func _pad_tabs(horizontal: int, leave: bool) -> void:
	if horizontal != 0:
		section_selected.emit(posmod(_section + horizontal, _tab_items.size()))
	elif leave:
		_set_tabs_focus(false)


func _set_tabs_focus(value: bool) -> void:
	_tabs_focus = value
	_chars_focus = not value
	_refresh()
	cursor_moved.emit()


func _set_chars_focus(value: bool) -> void:
	_chars_focus = value
	_refresh()
	cursor_moved.emit()


func _pad_character(delta: int) -> void:
	if _characters.size() <= 1:
		return
	var next := posmod(_selected_char + delta, _characters.size())
	character_selected.emit(next)


func advance(delta: float) -> void:
	_gesture.advance(delta)
	if _motion.advance(delta):
		_refresh()
	for item in _act_items:
		var plate: TouchPlate = item["plate"]
		plate.advance(delta)
	_blink.advance(delta)


func selected_zone_index() -> int:
	return _motion.target_index()


func center_index() -> int:
	if _zones.is_empty():
		return -1
	return clampi(roundi(_motion.position_index()), 0, _zones.size() - 1)


func zone_medal(index: int) -> TouchMedal:
	return _zone_items[index]["medal"]


func zone_state_label(index: int) -> UiText:
	return _zone_items[index]["state_label"]


func act_plate(index: int) -> TouchPlate:
	return _act_items[index]["plate"]


func act_plate_count() -> int:
	return _act_items.size()


func act_title_node(index: int) -> TouchTitle:
	return _act_items[index]["title"]


func act_dev_label(index: int) -> UiText:
	return _act_items[index]["dev_label"]


func char_medal(index: int) -> TouchMedal:
	return _char_items[index]["medal"]


func char_count() -> int:
	return _char_items.size()


func tab_plate(index: int) -> TouchPlate:
	return _tab_items[index]["plate"]


func tabs_visible() -> bool:
	return _tabs_root.visible


func title_node() -> TouchTitle:
	return _title


func dots_node() -> TouchDots:
	return _dots


func back_button() -> TouchRoundButton:
	return _back


func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible:
		return out
	for item in _zone_items:
		var medal: TouchMedal = item["medal"]
		if medal.visible:
			out.append(_placed(medal))
	for item in _char_items:
		var medal: TouchMedal = item["medal"]
		if medal.visible:
			out.append(_placed(medal))
	if _tabs_root.visible:
		for item in _tab_items:
			out.append(_placed(item["plate"]))
	if _title.visible:
		out.append(_placed(_title))
	for item in _act_items:
		var plate: TouchPlate = item["plate"]
		if plate.visible:
			out.append(_placed(plate))
	if _dots.visible:
		out.append(_placed(_dots))
	if _back.visible:
		out.append(_placed(_back))
	return out


func _zones_differ(next: Array[Dictionary]) -> bool:
	if next.size() != _zones.size():
		return true
	for i in next.size():
		if str(next[i].get("id", "")) != str(_zones[i].get("id", "")):
			return true
		if str(next[i].get("miniatura", "")) != str(_zones[i].get("miniatura", "")):
			return true
	return false


func _characters_differ(next: Array[Dictionary]) -> bool:
	if next.size() != _characters.size():
		return true
	for i in next.size():
		if str(next[i].get("id", "")) != str(_characters[i].get("id", "")):
			return true
		if bool(next[i].get("jugable", false)) != bool(_characters[i].get("jugable", false)):
			return true
	return false


func _rebuild_zones() -> void:
	for child in _medals_root.get_children():
		_medals_root.remove_child(child)
		child.free()
	_zone_items.clear()
	for zone in _zones:
		var id := str(zone.get("id", ""))
		var medal := TouchMedal.new()
		medal.name = "Zone_%s" % id
		var image := MenuTextures.load_cached(str(zone.get("miniatura", "")), _thumb_cache)
		if bool(zone.get("figura", false)) and image != null:
			medal.set_figure(image, -image.get_size() * FIGURE_SCALE * 0.5, FIGURE_SCALE)
		else:
			medal.set_image(image)
		_medals_root.add_child(medal)

		var state_label := UiText.new()
		state_label.name = "StateLabel"
		state_label.align = UiText.Align.CENTER
		state_label.disabled = false
		state_label.selected = false
		state_label.visible = false
		medal.add_child(state_label)

		_zone_items.append({
			"medal": medal,
			"state_label": state_label,
		})


func _rebuild_characters() -> void:
	for child in _chars_root.get_children():
		_chars_root.remove_child(child)
		child.free()
	_char_items.clear()
	for ch in _characters:
		var id := str(ch.get("id", ""))
		var is_ready := bool(ch.get("jugable", false))
		var medal := TouchMedal.new()
		medal.name = "Char_%s" % id
		medal.set_radius(CHAR_RADIUS)
		medal.set_locked(not is_ready)
		_chars_root.add_child(medal)

		var portrait := Sprite2D.new()
		portrait.name = "Portrait"
		portrait.centered = false
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.texture = MenuTextures.load_cached(
			str(ch.get("retrato", "")), _portrait_cache,
			missing_assets, "ActSelectTouchView: falta el retrato"
		)
		medal.add_child(portrait)

		if is_ready and not bool(ch.get("listo", false)):
			var dev_tag := UiText.new()
			dev_tag.name = "DevTag"
			dev_tag.text = LABEL_DEV
			dev_tag.selected = true
			dev_tag.align = UiText.Align.CENTER
			dev_tag.position = Vector2(0, CHAR_RADIUS - UiStyle.glyph_height())
			medal.add_child(dev_tag)

		_char_items.append({
			"medal": medal,
			"portrait": portrait,
		})


func _rebuild_act_plates() -> void:
	for child in _plates_root.get_children():
		_plates_root.remove_child(child)
		child.free()
	_act_items.clear()
	if _zones.is_empty():
		return
	var z_idx := clampi(_selected_zone, 0, _zones.size() - 1)
	var acts: Array = _zones[z_idx].get("actos", [])
	for i in acts.size():
		var plate := TouchPlate.new()
		plate.name = "ActPlate_%d" % i
		_plates_root.add_child(plate)

		var title := TouchTitle.new()
		title.name = "ActTitle"
		title.set_align(UiText.Align.CENTER)
		plate.add_child(title)

		var fallback := UiText.new()
		fallback.name = "ActFallback"
		fallback.align = UiText.Align.CENTER
		fallback.visible = false
		plate.add_child(fallback)

		var dev_label := UiText.new()
		dev_label.name = "DevTag"
		dev_label.text = LABEL_DEV
		dev_label.selected = true
		dev_label.disabled = false
		dev_label.align = UiText.Align.RIGHT
		dev_label.visible = false
		plate.add_child(dev_label)

		_act_items.append({
			"plate": plate,
			"title": title,
			"fallback_label": fallback,
			"dev_label": dev_label,
		})


func _apply_layout() -> void:
	if _view == Vector2i.ZERO:
		return
	var is_compact := _safe.size.x < COMPACT_WIDTH
	var back_corner := BACK_FROM_CORNER_COMPACT if is_compact else BACK_FROM_CORNER
	_back.position = Vector2(_safe.end - Vector2i(back_corner, back_corner))

	var char_x := _safe.position.x + (CHAR_X_COMPACT if is_compact else CHAR_X_WIDE)
	_char_col_right = char_x + CHAR_RADIUS + CHAR_COL_GAP
	var char_count_n := _char_items.size()
	var char_step := CHAR_STEP_Y
	var char_top := _safe.position.y + CHAR_TOP_Y
	if char_count_n > 1:
		var max_step := (_safe.end.y - CHAR_RADIUS - EDGE_MARGIN - char_top) / (char_count_n - 1)
		char_step = clampi(max_step, CHAR_MIN_STEP_Y, CHAR_STEP_Y)
	for i in char_count_n:
		var medal: TouchMedal = _char_items[i]["medal"]
		medal.position = Vector2(char_x, char_top + i * char_step)

	@warning_ignore("integer_division")
	var raw_cx := _safe.position.x + _safe.size.x / 2
	@warning_ignore("integer_division")
	var compact_cx := (_char_col_right + _safe.end.x - EDGE_MARGIN) / 2
	_content_cx = compact_cx if is_compact else raw_cx

	_dots.position = Vector2(_content_cx, _safe.end.y - DOTS_FROM_BOTTOM)

	_plate_height = PLATE_HEIGHT_COMPACT if is_compact else PLATE_HEIGHT_WIDE
	_plates_y = _safe.end.y - (PLATES_FROM_BOTTOM_COMPACT if is_compact else PLATES_FROM_BOTTOM_WIDE)

	var title_h := int(_title.logical_rect().size.y)
	if title_h <= 0:
		title_h = TITLE_DEFAULT_HEIGHT
	var title_y := _plates_y - title_h - TITLE_GAP_ABOVE_PLATES
	_title.position = Vector2(_content_cx, title_y)

	var top_limit := _header_bottom + HEADER_GAP
	if _sections_enabled:
		_layout_tabs(top_limit)
		top_limit += TAB_HEIGHT + HEADER_GAP
	var bottom_limit := title_y - TITLE_GAP_ABOVE_PLATES
	var avail_h := maxi(bottom_limit - top_limit, 2 * MIN_SIDE_RADIUS)
	@warning_ignore("integer_division")
	var max_r := mini(CENTER_RADIUS, avail_h / 2)
	_center_radius = MIN_SIDE_RADIUS
	for radius in TouchAssets.sizes_of("medallon_aro_", "_normal"):
		if radius <= max_r:
			_center_radius = maxi(_center_radius, radius)
	@warning_ignore("integer_division")
	_center = Vector2(_content_cx, top_limit + avail_h / 2)

	_side_radius = SIDE_RADIUS if _center_radius >= 48 else MIN_SIDE_RADIUS
	var max_left := _content_cx - (_char_col_right + _side_radius)
	var max_right := (_safe.end.x - EDGE_MARGIN) - (_content_cx + _side_radius)
	var room := mini(max_left, max_right)
	if room < MIN_SPACING and _side_radius > MIN_SIDE_RADIUS:
		_side_radius = MIN_SIDE_RADIUS
		max_left = _content_cx - (_char_col_right + _side_radius)
		max_right = (_safe.end.x - EDGE_MARGIN) - (_content_cx + _side_radius)
		room = mini(max_left, max_right)
	_spacing = float(clampi(room, MIN_SPACING, MAX_SPACING))
	_sync_motion()

	_ribbon.set_points(PackedVector2Array([
		Vector2(_char_col_right, _center.y + RIBBON_LEFT_Y),
		Vector2(_view.x, _center.y + RIBBON_RIGHT_Y),
	]))
	_refresh()


func _build_tabs() -> void:
	_tabs_root = Node2D.new()
	_tabs_root.name = "SectionTabs"
	_tabs_root.visible = false
	add_child(_tabs_root)
	for i in ActSelectSections.LABELS.size():
		var plate := TouchPlate.new()
		plate.name = "Tab_%d" % i
		_tabs_root.add_child(plate)
		var label := ActSelectSections.add_label(plate, i as ActSelectSections.Section)
		_tab_items.append({"plate": plate, "label": label})


## Arriba, a la derecha de la columna de personajes.
func _layout_tabs(top: int) -> void:
	var count := _tab_items.size()
	var left := _char_col_right
	var room := _safe.end.x - EDGE_MARGIN - left
	@warning_ignore("integer_division")
	var width := (mini(TAB_MAX_WIDTH, (room - (count - 1) * TAB_GAP) / count) / 4) * 4
	var total := count * width + (count - 1) * TAB_GAP
	@warning_ignore("integer_division")
	var start := clampi(_content_cx - total / 2, left, _safe.end.x - EDGE_MARGIN - total)
	for i in count:
		var plate: TouchPlate = _tab_items[i]["plate"]
		plate.set_size(width, TAB_HEIGHT)
		plate.position = Vector2(start + i * (width + TAB_GAP), top)


func _refresh_tabs() -> void:
	for i in _tab_items.size():
		var plate: TouchPlate = _tab_items[i]["plate"]
		var chosen := i == _section
		plate.set_state(TouchPlate.State.SELECTED if chosen else TouchPlate.State.NORMAL)
		# Con el cursor en las pestañas, la elegida se ve además hundida.
		if plate != _pressed_piece:
			plate.set_pressed(show_cursor and _tabs_focus and chosen)
		var label: Array[UiText] = _tab_items[i]["label"]
		var box := plate.logical_rect().size
		ActSelectSections.place_label(label, Vector2.ZERO, box)
		for line in label:
			line.selected = chosen


func _sync_motion(snap: bool = false) -> void:
	var count := _zones.size()
	if snap or _motion.count() != count or not is_equal_approx(_motion.spacing(), _spacing):
		_motion.configure(count, _spacing, _selected_zone)
	elif not _dragging and _selected_zone != _motion.target_index():
		_motion.go_to(_selected_zone)


func _refresh() -> void:
	var middle := center_index()
	for i in _zone_items.size():
		var item: Dictionary = _zone_items[i]
		var zone: Dictionary = _zones[i]
		var at := (_center + _motion.wave_offset(i, _spacing, LEFT_DROP, RIGHT_DROP)).round()
		var medal: TouchMedal = item["medal"]
		medal.position = at
		medal.set_radius(roundi(lerpf(_side_radius, _center_radius, _motion.proximity(i))))
		medal.set_selected(i == middle)
		var locked := _is_zone_medal_locked(i, middle)
		medal.set_locked(locked)
		medal.visible = _motion.is_in_view(i)

		var state_label: UiText = item["state_label"]
		if locked and i == middle:
			state_label.text = _locked_badge_for_zone(i)
			state_label.visible = true
			var sink := TouchMedal.PRESS_SINK if medal.is_pressed() else 0.0
			state_label.position = Vector2(0, roundf(-UiStyle.glyph_height() * 0.5 + sink))
		elif locked and not bool(zone.get("jugable", false)):
			state_label.text = LABEL_LOCKED
			state_label.visible = true
			state_label.position = Vector2(0, roundf(-UiStyle.glyph_height() * 0.5))
		else:
			state_label.visible = false

	_refresh_tabs()
	_refresh_characters()
	_refresh_act_plates()

	if middle >= 0 and middle < _zones.size():
		var cur_zone: Dictionary = _zones[middle]
		_title.set_text(str(cur_zone.get("nombre", "")))
		_title.set_silver(not bool(cur_zone.get("jugable", false)))
		_title.visible = true
	else:
		_title.visible = false

	_dots.set_dots(_zones.size(), middle)
	_dots.visible = _zones.size() > 1


func _refresh_characters() -> void:
	for i in _char_items.size():
		var item: Dictionary = _char_items[i]
		var ch: Dictionary = _characters[i]
		var is_ready := bool(ch.get("jugable", false))
		var is_chosen := is_ready and str(ch.get("id", "")) == _chosen_char_id
		var medal: TouchMedal = item["medal"]
		medal.set_selected(is_chosen)
		medal.set_locked(not is_ready)
		# Con el cursor en los personajes, el señalado se ve además hundido.
		if medal != _pressed_piece:
			medal.set_pressed(show_cursor and _chars_focus and i == _selected_char)

		var portrait: Sprite2D = item["portrait"]
		if portrait.texture != null:
			var max_side := float(medal.hole_radius() * 2 - CHAR_PORTRAIT_PAD)
			var tw := float(portrait.texture.get_width())
			var th := float(portrait.texture.get_height())
			var sc := minf(1.0, minf(max_side / maxf(tw, 1.0), max_side / maxf(th, 1.0)))
			portrait.scale = Vector2(sc, sc)
			var sink := TouchMedal.PRESS_SINK if medal.is_pressed() else 0.0
			portrait.position = Vector2(
				roundf(-tw * sc * 0.5),
				roundf(-th * sc * 0.5 + sink)
			)
			portrait.modulate = Color.WHITE if is_ready else CHAR_DIM_MODULATE


func _refresh_act_plates() -> void:
	var count := _act_items.size()
	if count == 0 or _zones.is_empty():
		return
	var z_idx := clampi(_selected_zone, 0, _zones.size() - 1)
	var acts: Array = _zones[z_idx].get("actos", [])
	if acts.size() != count:
		return

	var right_limit := _safe.end.x - EDGE_MARGIN
	var back_top := int(_back.position.y) - _back.radius()
	if _plates_y + _plate_height > back_top:
		right_limit = mini(right_limit, int(_back.position.x) - _back.radius() - EDGE_MARGIN)
	var avail_w := maxi(right_limit - _char_col_right, PLATE_MIN_WIDTH)
	@warning_ignore("integer_division")
	var raw_w := mini(PLATE_MAX_WIDTH, (avail_w - (count - 1) * PLATE_GAP) / count)
	_plate_width = maxi(PLATE_MIN_WIDTH, (raw_w / 4) * 4)
	var total_w := count * _plate_width + (count - 1) * PLATE_GAP
	@warning_ignore("integer_division")
	var start_x := _content_cx - total_w / 2

	for i in count:
		var item: Dictionary = _act_items[i]
		var act: Dictionary = acts[i]
		var act_name := str(act.get("nombre", ""))
		var playable := bool(act.get("jugable", false))
		var state := int(act.get("estado", ActCatalog.ActState.PENDIENTE)) as ActCatalog.ActState
		var is_sel := i == _selected_act
		var is_dev := _is_debug and state == ActCatalog.ActState.EN_DESARROLLO

		var plate: TouchPlate = item["plate"]
		var cursor := show_cursor and is_sel and not _chars_focus
		var chosen := playable and (_blink.lit_for(plate) or cursor)
		plate.set_size(_plate_width, _plate_height)
		if plate != _pressed_piece: # Un acto bloqueado no se dora: se hunde.
			plate.set_pressed(cursor and not playable)
		if not playable:
			plate.set_state(TouchPlate.State.LOCKED)
		elif cursor:
			plate.set_state(TouchPlate.State.SELECTED)
		else:
			plate.set_state(TouchPlate.State.NORMAL)
		plate.position = Vector2(start_x + i * (_plate_width + PLATE_GAP), _plates_y)

		var title: TouchTitle = item["title"]
		var fallback: UiText = item["fallback_label"]
		var dev_label: UiText = item["dev_label"]
		var big_w := TouchTitle.text_width(act_name)
		var use_big := TouchPlate.LABEL_MIN_LEFT + big_w + TouchPlate.LABEL_MIN_RIGHT <= _plate_width
		var text_cx := TouchPlate.label_center_x(
				_plate_width, big_w if use_big else UiText.text_width(act_name))
		var sink := TouchTitle.PRESS_SINK if plate.is_pressed() and playable else 0.0

		if use_big:
			title.set_text(act_name)
			title.set_silver(not chosen)
			var th := int(title.logical_rect().size.y)
			if th <= 0:
				th = TITLE_DEFAULT_HEIGHT
			title.position = Vector2(text_cx, roundf((_plate_height - th) * 0.5 + sink))
			title.visible = true
			fallback.visible = false
		else:
			title.visible = false
			fallback.text = act_name
			fallback.selected = chosen
			fallback.disabled = not playable
			var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
			fallback.position = Vector2(text_cx, roundf((_plate_height - text_h) * 0.5 + sink))
			fallback.visible = true
		if is_dev:
			dev_label.visible = true
			dev_label.position = Vector2(_plate_width - 6, DEV_TAG_GAP)
		else:
			dev_label.visible = false


func _is_zone_medal_locked(zone_idx: int, middle_idx: int) -> bool:
	var zone: Dictionary = _zones[zone_idx]
	# Sin cursor no hay acto elegido a la vista: manda la zona entera.
	if show_cursor and zone_idx == middle_idx and zone_idx == _selected_zone:
		var acts: Array = zone.get("actos", [])
		if _selected_act >= 0 and _selected_act < acts.size():
			return not bool((acts[_selected_act] as Dictionary).get("jugable", false))
	return not bool(zone.get("jugable", false))


func _locked_badge_for_zone(zone_idx: int) -> String:
	if _is_debug and zone_idx == _selected_zone:
		var acts: Array = _zones[zone_idx].get("actos", [])
		if _selected_act >= 0 and _selected_act < acts.size():
			var st := int((acts[_selected_act] as Dictionary).get("estado", ActCatalog.ActState.PENDIENTE))
			if st == ActCatalog.ActState.EN_DESARROLLO:
				return LABEL_DEV
	return LABEL_LOCKED


func _piece_at(pos: Vector2) -> TouchPiece:
	if _back.visible and _back.hit_rect().has_point(pos):
		return _back
	for item in _tab_items:
		var tab: TouchPlate = item["plate"]
		if _tabs_root.visible and tab.hit_rect().has_point(pos):
			return tab
	for item in _char_items:
		var medal: TouchMedal = item["medal"]
		if medal.visible and medal.hit_rect().has_point(pos):
			return medal
	for item in _act_items:
		var plate: TouchPlate = item["plate"]
		if plate.visible and plate.hit_rect().has_point(pos):
			return plate
	var middle := center_index()
	if middle >= 0 and middle < _zone_items.size():
		var center_medal: TouchMedal = _zone_items[middle]["medal"]
		if center_medal.visible and center_medal.hit_rect().has_point(pos):
			return center_medal
	for item in _zone_items:
		var medal: TouchMedal = item["medal"]
		if medal.visible and medal.hit_rect().has_point(pos):
			return medal
	return null


func _on_pressed_piece_changed() -> void:
	_refresh()


func _on_pressed(pos: Vector2) -> void:
	_set_pressed_piece(_piece_at(pos))


func _on_tapped(pos: Vector2) -> void:
	var piece := _piece_at(pos)
	_set_pressed_piece(null)
	if piece == null:
		return
	if piece == _back:
		back_tapped.emit()
		_blink.start([_back], func() -> void: back_requested.emit())
		return
	for i in _tab_items.size():
		if _tab_items[i]["plate"] == piece:
			section_selected.emit(i)
			return
	for i in _char_items.size():
		if _char_items[i]["medal"] == piece:
			if bool(_characters[i].get("jugable", false)):
				character_selected.emit(i)
			return
	for i in _act_items.size():
		if _act_items[i]["plate"] == piece:
			_play_act(i)
			return
	for i in _zone_items.size():
		if _zone_items[i]["medal"] != piece:
			continue
		if i == _motion.target_index():
			_play_first_act(i)
		else:
			_motion.go_to(i)
			zone_focused.emit(i)
		return


func _is_playable(zone_idx: int, act_idx: int) -> bool:
	var acts: Array = _zones[zone_idx].get("actos", [])
	return act_idx >= 0 and act_idx < acts.size() \
			and bool((acts[act_idx] as Dictionary).get("jugable", false))


func _play_act(index: int) -> void:
	if not _is_playable(_selected_zone, index):
		return
	# La pantalla elige el acto y rehace las placas antes de que parpadee.
	act_tapped.emit(index)
	_blink.start([_act_items[index]["plate"]], func() -> void: act_activated.emit(), _refresh)


## El medallón del centro juega el primer acto jugable de su zona.
func _play_first_act(zone_idx: int) -> void:
	var acts: Array = _zones[zone_idx].get("actos", [])
	for i in acts.size():
		if _is_playable(zone_idx, i):
			act_tapped.emit(i)
			_blink.start([_zone_items[zone_idx]["medal"]], func() -> void: act_activated.emit())
			return


func _on_drag_started(_pos: Vector2) -> void:
	_set_pressed_piece(null)
	_dragging = true
	_drag_origin_index = _motion.target_index()
	_last_drag_center = center_index()
	_motion.begin_drag()


func _on_dragged(delta: Vector2) -> void:
	_motion.drag(delta.x)
	var cur := center_index()
	if cur != _last_drag_center and cur >= 0:
		_last_drag_center = cur
		zone_focused.emit(cur)
	_refresh()


func _on_drag_ended(velocity: Vector2) -> void:
	_dragging = false
	_motion.end_drag(velocity.x)
	var target := _motion.target_index()
	if target != _last_drag_center:
		_last_drag_center = target
		zone_focused.emit(target)
	_refresh()


func _on_cancelled() -> void:
	var was_dragging := _dragging
	_dragging = false
	if was_dragging:
		_motion.go_to(_drag_origin_index)
		if _last_drag_center != _drag_origin_index:
			zone_restored.emit(_drag_origin_index)
		_last_drag_center = _drag_origin_index
	else:
		_motion.go_to(_motion.target_index())
	_set_pressed_piece(null)
