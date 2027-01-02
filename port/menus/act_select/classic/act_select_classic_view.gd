class_name ActSelectClassicView
extends Node2D
## Vista clásica de Act Select (A88 / A97): marco con la miniatura de la zona,
## flechas, fila de actos, columna de personajes y ayudas de teclas.
##
## Solo dibujo y lectura de teclado, mando y ratón. Recibe el estado ya calculado
## y avisa con señales: no cambia de escena, no suena, no guarda y no decide qué
## está bloqueado.

signal act_stepped(delta: int)
signal zone_stepped(delta: int)
signal character_stepped(delta: int)
signal character_clicked(index: int)
signal character_confirmed
signal act_clicked(index: int)
signal accept_requested
signal back_requested
## Paso de la sección (A618).
signal section_stepped(delta: int)
signal section_clicked(index: int)
signal section_confirmed

const SlotBorder := preload("res://menus/act_select/classic/act_select_slot_border.gd")

const LOCKED_LABEL := "LOCKED"
const DEV_LABEL := "DEV"
const FRAME_SIZE := Vector2i(124, 124)
const THUMB_OFFSET := Vector2i(4, 4)
const THUMB_SIZE := Vector2i(112, 112)
const FRAME_Y_WIDE := 36
const FRAME_Y_CLASSIC := 24
const FRAME_X_CLASSIC := 102
const ARROW_GAP_WIDE := 12
const ARROW_GAP_CLASSIC := 8
const ZONE_NAME_GAP_WIDE := 8
const ZONE_NAME_GAP_CLASSIC := 6
const ACTS_ROW_GAP_WIDE := 10
const ACTS_ROW_GAP_CLASSIC := 8
const ACT_ITEM_GAP_WIDE := 16
const ACT_ITEM_GAP_CLASSIC := 12
const DEV_TAG_GAP := 3
const UNDERLINE_GAP := 1
const UNDERLINE_HEIGHT := 2
const HIT_PAD := 4

const THUMB_LOCKED_MODULATE := Color(0.4, 0.4, 0.4, 1.0)
## El lado que no manda en el paso actual.
const IDLE_SIDE_MODULATE := Color(0.4, 0.4, 0.4, 1.0)
const CHAR_SILHOUETTE_MODULATE := Color(0.08, 0.08, 0.12, 1.0)
const CHAR_BORDER_IDLE := Color(0.18, 0.18, 0.24, 1.0)
const CHAR_SLOT_WIDTH := 56
const CHAR_SLOT_HEIGHT_WIDE := 38
const CHAR_SLOT_HEIGHT_CLASSIC := 34
const CHAR_SLOT_GAP := 4
const CHAR_TOP_Y_WIDE := 22
const CHAR_TOP_Y_CLASSIC := 20
const CHAR_NAME_GAP := 3
const CHAR_CENTER_X_16_9 := 46
const CHAR_CENTER_X_16_10 := 42
const CHAR_CENTER_X_CLASSIC := 38
const CHAR_SPRITE_PAD := 3
const SECTION_SLOT_WIDTH := 62
## Ampliación de la esmeralda de una fase dentro del marco.
const FIGURE_SCALE := 4

var missing_assets: Array[String] = []
## Rectángulo del encabezado, para que las ayudas no lo pisen.
var header_rect := Rect2()
## false en móvil: no se enseñan las ayudas de teclas.
var show_hints := true
## false con un catálogo de prueba: una miniatura que falta no se anota.
var report_missing_thumbs := true

var _view := Vector2i.ZERO
var _zones: Array[Dictionary] = []
var _selected_zone := 0
var _selected_act := 0
var _selected_char := 0
var _chosen_char_id := ""
var _is_debug := false
## true: manda la columna de personajes; false: la zona y sus actos.
var _picking_character := true
## Lo que decide si hay que rehacer los rótulos de actos y las casillas.
var _acts_key: Array = []
var _characters: Array[Dictionary] = []

var _frame_sprite: Sprite2D = null
var _thumb_sprite: Sprite2D = null
var _thumb_locked_label: UiText = null
var _arrow_left: UiText = null
var _arrow_right: UiText = null
var _zone_name_text: UiText = null
var _acts_root: Node2D = null
var _act_nodes: Array[UiText] = []
var _act_dev_nodes: Array[UiText] = []
var _underline_rect: ColorRect = null
var _chars_root: Node2D = null
## [{border, sprite, locked_label, rect}]
var _char_slots: Array[Dictionary] = []
var _char_name_text: UiText = null
## La columna de secciones ocupa el sitio de la de personajes en su paso.
var _picking_section := false
var _selected_section := 0
var _sections_root: Node2D = null
## [{border, label, rect}]
var _section_slots: Array[Dictionary] = []
var _input_hints: UiInputHints = null
var _thumb_cache: Dictionary = {}
var _portrait_cache: Dictionary = {}


func _init() -> void:
	_frame_sprite = MenuTextures.make_sprite(self, "ZoneFrame", _load_frame())
	_thumb_sprite = MenuTextures.make_sprite(self, "ZoneThumb", null)
	_thumb_locked_label = _make_text(self, "ThumbLockedLabel", LOCKED_LABEL, UiText.Align.CENTER)
	_thumb_locked_label.visible = false
	_arrow_left = _make_arrow("ArrowLeft", "<")
	_arrow_right = _make_arrow("ArrowRight", ">")
	_zone_name_text = _make_text(self, "ZoneName", "", UiText.Align.CENTER)

	_acts_root = Node2D.new()
	_acts_root.name = "Acts"
	add_child(_acts_root)

	_underline_rect = ColorRect.new()
	_underline_rect.name = "ActUnderline"
	_underline_rect.color = _underline_color()
	_underline_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_underline_rect.visible = false
	add_child(_underline_rect)

	_chars_root = Node2D.new()
	_chars_root.name = "Characters"
	add_child(_chars_root)
	_char_name_text = _make_text(_chars_root, "CharacterName", "", UiText.Align.CENTER)
	_build_section_slots()

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)


## Antes de set_state(). En el paso de la sección, set_state() recibe además
## picking_character = true: la zona queda atenuada igual.
func set_section_step(picking: bool, selected: int) -> void:
	_picking_section = picking
	_selected_section = selected
	_chars_root.visible = not picking
	_sections_root.visible = picking


func set_state(
	zones: Array[Dictionary],
	selected_zone: int,
	selected_act: int,
	characters: Array[Dictionary],
	selected_char: int,
	chosen_char_id: String,
	is_debug: bool,
	picking_character: bool
) -> void:
	_picking_character = picking_character
	_zones = zones
	_selected_zone = selected_zone
	_selected_act = selected_act
	_selected_char = selected_char
	_chosen_char_id = chosen_char_id
	_is_debug = is_debug
	if characters != _characters:
		_characters = characters.duplicate(true)
		_rebuild_characters()

	var zone: Dictionary = {} if zones.is_empty() else zones[selected_zone]
	var key: Array = [zones.size(), zone.duplicate(true), is_debug]
	if key != _acts_key:
		_acts_key = key
		_rebuild_zone(zone)

	if _view != Vector2i.ZERO:
		_apply_layout()
	else:
		_apply_act_selection_visuals()
		_apply_character_visuals()


func set_layout(view_size: Vector2i, _header_bottom: int) -> void:
	_view = view_size
	_apply_layout()
	_input_hints.layout(view_size, header_rect)


func set_active(value: bool) -> void:
	visible = value
	_input_hints.visible = value and show_hints


func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and visible:
			return _click(mb.position)
		return false

	if UiInput.is_back(event):
		back_requested.emit()
		return true
	if _picking_section:
		return _handle_column_input(event, section_stepped, section_confirmed)
	if _picking_character:
		return _handle_column_input(event, character_stepped, character_confirmed)
	if UiInput.is_left(event):
		act_stepped.emit(-1)
		return true
	if UiInput.is_right(event):
		act_stepped.emit(1)
		return true
	if UiInput.is_up(event):
		zone_stepped.emit(-1)
		return true
	if UiInput.is_down(event):
		zone_stepped.emit(1)
		return true
	if UiInput.is_accept(event):
		accept_requested.emit()
		return true
	return false


## Pasos de columna (sección y personaje): izquierda no hace nada.
func _handle_column_input(event: InputEvent, stepped: Signal, confirmed: Signal) -> bool:
	if UiInput.is_up(event):
		stepped.emit(-1)
		return true
	if UiInput.is_down(event):
		stepped.emit(1)
		return true
	if UiInput.is_right(event) or UiInput.is_accept(event):
		confirmed.emit()
		return true
	return false


func input_hints() -> UiInputHints:
	return _input_hints


func frame_sprite() -> Sprite2D:
	return _frame_sprite


func thumb_sprite() -> Sprite2D:
	return _thumb_sprite


func thumb_locked_label_node() -> UiText:
	return _thumb_locked_label


func arrows_visible() -> bool:
	return _arrow_left.visible and _arrow_right.visible


func act_nodes() -> Array[UiText]:
	return _act_nodes


func act_dev_nodes() -> Array[UiText]:
	return _act_dev_nodes


func underline_rect() -> ColorRect:
	return _underline_rect


func char_slot_count() -> int:
	return _char_slots.size()


func char_slot_rect(index: int) -> Rect2:
	if index < 0 or index >= _char_slots.size():
		return Rect2()
	return _char_slots[index]["rect"] as Rect2


func char_slot_sprite(index: int) -> Sprite2D:
	if index < 0 or index >= _char_slots.size():
		return null
	return _char_slots[index]["sprite"] as Sprite2D


func char_slot_locked_label(index: int) -> UiText:
	if index < 0 or index >= _char_slots.size():
		return null
	return _char_slots[index]["locked_label"] as UiText


func char_slot_border_color(index: int) -> Color:
	if index < 0 or index >= _char_slots.size():
		return Color()
	var border: SlotBorder = _char_slots[index]["border"]
	return border.border_color


func char_name_node() -> UiText:
	return _char_name_text


## Casilla de una sección; vacía fuera de su paso.
func section_slot_rect(index: int) -> Rect2:
	if not _picking_section or index < 0 or index >= _section_slots.size():
		return Rect2()
	return _section_slots[index]["rect"] as Rect2


func section_slot_border_color(index: int) -> Color:
	var border: SlotBorder = _section_slots[index]["border"]
	return border.border_color


func act_hit_rect(index: int) -> Rect2:
	if index < 0 or index >= _act_nodes.size():
		return Rect2()
	var r := UiText.visible_rect(_act_nodes[index])
	if r.size == Vector2.ZERO:
		return Rect2()
	var dr := UiText.visible_rect(_act_dev_nodes[index])
	if dr.size != Vector2.ZERO:
		r = r.merge(dr)
	return r.grow(HIT_PAD)


func arrow_left_hit_rect() -> Rect2:
	if not _arrow_left.visible:
		return Rect2()
	return UiText.visible_rect(_arrow_left).grow(HIT_PAD)


func arrow_right_hit_rect() -> Rect2:
	if not _arrow_right.visible:
		return Rect2()
	return UiText.visible_rect(_arrow_right).grow(HIT_PAD)


func occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _frame_sprite.visible:
		var fsize := _frame_sprite.texture.get_size() if _frame_sprite.texture != null else Vector2(FRAME_SIZE)
		out.append(Rect2(_frame_sprite.position, fsize))
	for text_node: UiText in [_arrow_left, _arrow_right, _zone_name_text]:
		var tr := UiText.visible_rect(text_node)
		if tr.size != Vector2.ZERO:
			out.append(tr)
	for i in _act_nodes.size():
		var ar := UiText.visible_rect(_act_nodes[i])
		if i == _selected_act and _underline_rect.visible:
			var ur := Rect2(_underline_rect.position, _underline_rect.size)
			ar = ar.merge(ur) if ar.size != Vector2.ZERO else ur
		if ar.size != Vector2.ZERO:
			out.append(ar)
		var dr := UiText.visible_rect(_act_dev_nodes[i])
		if dr.size != Vector2.ZERO:
			out.append(dr)
	for slot in (_section_slots if _picking_section else _char_slots):
		var sr: Rect2 = slot["rect"]
		if sr.size != Vector2.ZERO:
			out.append(sr)
	var cn_r := UiText.visible_rect(_char_name_text)
	if cn_r.size != Vector2.ZERO and not _picking_section:
		out.append(cn_r)
	out.append_array(_input_hints.visible_rects())
	return out


func _rebuild_characters() -> void:
	for slot in _char_slots:
		for key: String in ["border", "sprite", "locked_label"]:
			var node: Node = slot[key]
			_chars_root.remove_child(node)
			node.free()
	_char_slots.clear()

	for i in _characters.size():
		var ch: Dictionary = _characters[i]
		var border := SlotBorder.new()
		border.name = "CharBorder_%d" % i
		_chars_root.add_child(border)

		var tex := MenuTextures.load_cached(
			str(ch["retrato"]), _portrait_cache, missing_assets, "ActSelectClassicView: falta el retrato"
		)
		var sprite := MenuTextures.make_sprite(_chars_root, "CharPortrait_%d" % i, tex)

		# El mismo rótulo dice LOCKED o, en los personajes en desarrollo, DEV.
		var dev := _is_dev_character(ch)
		var locked := _make_text(_chars_root, "CharLocked_%d" % i,
				DEV_LABEL if dev else LOCKED_LABEL, UiText.Align.CENTER)
		locked.disabled = not dev
		locked.selected = dev
		locked.visible = dev or not bool(ch["jugable"])

		_char_slots.append({"border": border, "sprite": sprite, "locked_label": locked, "rect": Rect2()})


static func _is_dev_character(ch: Dictionary) -> bool:
	return bool(ch["jugable"]) and not bool(ch["listo"])


## zone vacía: no hay nada que enseñar.
func _rebuild_zone(zone: Dictionary) -> void:
	for node in _act_nodes + _act_dev_nodes:
		if node != null:
			_acts_root.remove_child(node)
			node.free()
	_act_nodes.clear()
	_act_dev_nodes.clear()

	var has_zones := not zone.is_empty()
	_frame_sprite.visible = has_zones
	_thumb_sprite.visible = has_zones
	_zone_name_text.visible = has_zones

	if not has_zones:
		_thumb_sprite.texture = null
		_thumb_locked_label.visible = false
		_zone_name_text.text = ""
		_underline_rect.visible = false
		return

	_zone_name_text.text = str(zone.get("nombre", ""))
	var missing: Variant = missing_assets if report_missing_thumbs else null
	_thumb_sprite.texture = MenuTextures.load_cached(
		str(zone.get("miniatura", "")), _thumb_cache, missing, "ActSelectClassicView: falta la miniatura"
	)

	var acts: Array = zone["actos"]
	for i in acts.size():
		var act: Dictionary = acts[i]
		var label := _make_text(_acts_root, "Act_%d" % i, str(act.get("nombre", "")), UiText.Align.LEFT)
		_act_nodes.append(label)

		var state := int(act.get("estado", ActCatalog.ActState.PENDIENTE)) as ActCatalog.ActState
		if _is_debug and state == ActCatalog.ActState.EN_DESARROLLO:
			var dev_tag := _make_text(_acts_root, "ActDev_%d" % i, DEV_LABEL, UiText.Align.LEFT)
			dev_tag.selected = true
			_act_dev_nodes.append(dev_tag)
		else:
			_act_dev_nodes.append(null)


func _apply_layout() -> void:
	var is_narrow := _is_narrow()
	var frame_w := int(_frame_sprite.texture.get_width()) if _frame_sprite.texture != null else FRAME_SIZE.x
	var frame_h := int(_frame_sprite.texture.get_height()) if _frame_sprite.texture != null else FRAME_SIZE.y
	@warning_ignore("integer_division")
	var frame_x := FRAME_X_CLASSIC if is_narrow else (_view.x - frame_w) / 2
	var frame_y := FRAME_Y_CLASSIC if is_narrow else FRAME_Y_WIDE
	@warning_ignore("integer_division")
	var frame_center_x := frame_x + frame_w / 2

	_frame_sprite.position = Vector2(frame_x, frame_y)
	_place_thumb(Vector2(frame_x + THUMB_OFFSET.x, frame_y + THUMB_OFFSET.y))

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	@warning_ignore("integer_division")
	var thumb_cx := frame_x + THUMB_OFFSET.x + THUMB_SIZE.x / 2
	@warning_ignore("integer_division")
	var thumb_cy := frame_y + THUMB_OFFSET.y + (THUMB_SIZE.y - text_h) / 2
	_thumb_locked_label.position = Vector2(thumb_cx, thumb_cy)

	var arrow_gap := ARROW_GAP_CLASSIC if is_narrow else ARROW_GAP_WIDE
	@warning_ignore("integer_division")
	var arrow_y := frame_y + (frame_h - text_h) / 2
	var lw := UiText.text_width(_arrow_left.text)
	_arrow_left.position = Vector2(frame_x - arrow_gap - lw, arrow_y)
	_arrow_right.position = Vector2(frame_x + frame_w + arrow_gap, arrow_y)

	var zone_y := frame_y + frame_h + (ZONE_NAME_GAP_CLASSIC if is_narrow else ZONE_NAME_GAP_WIDE)
	_zone_name_text.position = Vector2(frame_center_x, zone_y)

	var acts_y := zone_y + text_h + (ACTS_ROW_GAP_CLASSIC if is_narrow else ACTS_ROW_GAP_WIDE)
	_layout_acts(frame_center_x, acts_y, ACT_ITEM_GAP_CLASSIC if is_narrow else ACT_ITEM_GAP_WIDE)
	_apply_act_selection_visuals()
	_layout_characters(is_narrow, text_h)
	_layout_sections(is_narrow)


## La miniatura llena el hueco; la esmeralda de una fase va ampliada y centrada.
func _place_thumb(at: Vector2) -> void:
	var zone: Dictionary = {} if _zones.is_empty() else _zones[_selected_zone]
	var figure := bool(zone.get("figura", false)) and _thumb_sprite.texture != null
	_thumb_sprite.scale = Vector2.ONE * (FIGURE_SCALE if figure else 1)
	if figure:
		at += ((Vector2(THUMB_SIZE) - _thumb_sprite.texture.get_size() * FIGURE_SCALE) * 0.5).floor()
	_thumb_sprite.position = at


func _build_section_slots() -> void:
	_sections_root = Node2D.new()
	_sections_root.name = "Sections"
	_sections_root.visible = false
	add_child(_sections_root)
	for i in ActSelectSections.LABELS.size():
		var border := SlotBorder.new()
		border.name = "SectionBorder_%d" % i
		_sections_root.add_child(border)
		var label := ActSelectSections.add_label(_sections_root, i as ActSelectSections.Section)
		_section_slots.append({"border": border, "label": label, "rect": Rect2()})


## La misma columna que la de personajes, algo más ancha para el rótulo.
func _layout_sections(is_narrow: bool) -> void:
	var slot_size := Vector2(SECTION_SLOT_WIDTH, _char_slot_height())
	var top_y := CHAR_TOP_Y_CLASSIC if is_narrow else CHAR_TOP_Y_WIDE
	@warning_ignore("integer_division")
	var slot_x := maxi(_char_column_center_x() - SECTION_SLOT_WIDTH / 2,
			ScreenMode.safe_rect(_view).position.x)
	for i in _section_slots.size():
		var slot: Dictionary = _section_slots[i]
		var rect := Rect2(Vector2(slot_x, top_y + i * (slot_size.y + CHAR_SLOT_GAP)), slot_size)
		slot["rect"] = rect
		var border: SlotBorder = slot["border"]
		border.position = rect.position
		var chosen := i == _selected_section
		if chosen:
			border.configure(slot_size, _underline_color(), 2.0)
		else:
			border.configure(slot_size, CHAR_BORDER_IDLE, 1.0)
		var label: Array[UiText] = slot["label"]
		ActSelectSections.place_label(label, rect.position, rect.size)
		for line in label:
			line.selected = chosen


func _layout_acts(center_x: int, acts_y: int, item_gap: int) -> void:
	var total_w := 0
	for i in _act_nodes.size():
		if i > 0:
			total_w += item_gap
		total_w += _act_entry_width(i)

	@warning_ignore("integer_division")
	var cursor_x := center_x - total_w / 2
	for i in _act_nodes.size():
		var node := _act_nodes[i]
		node.position = Vector2(cursor_x, acts_y)
		if _act_dev_nodes[i] != null:
			var w := UiText.text_width(node.text)
			_act_dev_nodes[i].position = Vector2(cursor_x + w + DEV_TAG_GAP, acts_y)
		cursor_x += _act_entry_width(i) + item_gap


func _act_entry_width(index: int) -> int:
	var w := UiText.text_width(_act_nodes[index].text)
	if _act_dev_nodes[index] != null:
		w += DEV_TAG_GAP + UiText.text_width(_act_dev_nodes[index].text)
	return w


func _layout_characters(is_narrow: bool, text_h: int) -> void:
	var slot_h := _char_slot_height()
	var top_y := CHAR_TOP_Y_CLASSIC if is_narrow else CHAR_TOP_Y_WIDE
	var center_x := _char_column_center_x()
	@warning_ignore("integer_division")
	var slot_x := center_x - CHAR_SLOT_WIDTH / 2

	for i in _char_slots.size():
		var slot: Dictionary = _char_slots[i]
		var y := top_y + i * (slot_h + CHAR_SLOT_GAP)
		var rect := Rect2(Vector2(slot_x, y), Vector2(CHAR_SLOT_WIDTH, slot_h))
		slot["rect"] = rect

		var border: SlotBorder = slot["border"]
		border.position = rect.position
		_fit_portrait(slot["sprite"], rect)

		@warning_ignore("integer_division")
		var ly := y + (slot_h - text_h) / 2
		# DEV va abajo para no tapar el retrato.
		if _is_dev_character(_characters[i]):
			ly = y + slot_h - text_h
		(slot["locked_label"] as UiText).position = Vector2(center_x, ly)

	var name_y := top_y + _char_slots.size() * slot_h + maxi(_char_slots.size() - 1, 0) * CHAR_SLOT_GAP + CHAR_NAME_GAP
	_char_name_text.position = Vector2(center_x, name_y)

	_apply_character_visuals()


func _fit_portrait(sprite: Sprite2D, rect: Rect2) -> void:
	if sprite.texture == null:
		return
	var tw := float(sprite.texture.get_width())
	var th := float(sprite.texture.get_height())
	var avail_w := float(CHAR_SLOT_WIDTH - 2 * CHAR_SPRITE_PAD)
	var avail_h := rect.size.y - 2 * CHAR_SPRITE_PAD
	var sc := minf(1.0, minf(avail_w / maxf(tw, 1.0), avail_h / maxf(th, 1.0)))
	sprite.scale = Vector2(sc, sc)
	sprite.position = Vector2(
		roundf(rect.position.x + (rect.size.x - tw * sc) * 0.5),
		roundf(rect.position.y + (rect.size.y - th * sc) * 0.5)
	)


func _char_column_center_x() -> int:
	@warning_ignore("integer_division")
	var safe_center := ScreenMode.safe_rect(_view).position.x + CHAR_SLOT_WIDTH / 2
	return maxi(_char_column_base_x(), safe_center)


func _char_column_base_x() -> int:
	match ScreenMode.aspect_for_width(_view.x):
		ScreenMode.Aspect.ASPECT_4_3:
			return CHAR_CENTER_X_CLASSIC
		ScreenMode.Aspect.ASPECT_16_10:
			return CHAR_CENTER_X_16_10
		_:
			return CHAR_CENTER_X_16_9


## Casillas bajas en 4:3 y cuando el área segura recorta por abajo, para que el
## nombre quede por encima de la palanca táctil.
func _char_slot_height() -> int:
	var compact := _is_narrow() or ScreenMode.safe_rect(_view).end.y < _view.y
	return CHAR_SLOT_HEIGHT_CLASSIC if compact else CHAR_SLOT_HEIGHT_WIDE


func _is_narrow() -> bool:
	return ScreenMode.aspect_for_width(_view.x) == ScreenMode.Aspect.ASPECT_4_3


func _apply_character_visuals() -> void:
	if _char_slots.is_empty():
		_char_name_text.visible = false
		return

	var slot_size := Vector2(CHAR_SLOT_WIDTH, _char_slot_height())
	for i in _char_slots.size():
		var slot: Dictionary = _char_slots[i]
		var ch: Dictionary = _characters[i]
		var is_ready := bool(ch["jugable"])
		var is_chosen := str(ch["id"]) == _chosen_char_id and is_ready

		var dim := Color.WHITE if _picking_character else IDLE_SIDE_MODULATE
		var sprite: Sprite2D = slot["sprite"]
		sprite.modulate = (Color.WHITE if is_ready else CHAR_SILHOUETTE_MODULATE) * dim
		var locked: UiText = slot["locked_label"]
		locked.visible = not is_ready or _is_dev_character(ch)
		locked.modulate = dim

		# Borde dorado: el señalado al elegir personaje; después, el elegido.
		var marked := i == _selected_char if _picking_character else is_chosen
		var border: SlotBorder = slot["border"]
		border.modulate = Color.WHITE if marked else dim
		if marked:
			border.configure(slot_size, _underline_color() if is_ready else UiStyle.COLOR_LOCKED, 2.0)
		else:
			border.configure(slot_size, CHAR_BORDER_IDLE, 1.0)

	_char_name_text.modulate = Color.WHITE if _picking_character else IDLE_SIDE_MODULATE
	var sel_ch: Dictionary = _characters[_selected_char]
	var sel_ready := bool(sel_ch["jugable"])
	_char_name_text.visible = true
	_char_name_text.text = str(sel_ch["nombre"])
	_char_name_text.selected = sel_ready
	_char_name_text.disabled = not sel_ready


func _apply_act_selection_visuals() -> void:
	var dim := IDLE_SIDE_MODULATE if _picking_character else Color.WHITE
	for node: CanvasItem in [_frame_sprite, _thumb_locked_label, _zone_name_text, _acts_root]:
		node.modulate = dim
	var show_arrows := _zones.size() > 1 and not _picking_character
	_arrow_left.visible = show_arrows
	_arrow_right.visible = show_arrows

	if _act_nodes.is_empty():
		_underline_rect.visible = false
		_thumb_sprite.modulate = dim
		_thumb_locked_label.visible = false
		return

	var acts: Array = _zones[_selected_zone]["actos"]
	var sel_playable := false
	for i in _act_nodes.size():
		var playable := bool((acts[i] as Dictionary).get("jugable", false))
		_act_nodes[i].disabled = not playable
		_act_nodes[i].selected = (i == _selected_act) and playable and not _picking_character
		if i == _selected_act:
			sel_playable = playable

	_thumb_sprite.modulate = (Color.WHITE if sel_playable else THUMB_LOCKED_MODULATE) * dim
	_thumb_locked_label.visible = not sel_playable

	var sel_node := _act_nodes[_selected_act]
	var sel_w := UiText.text_width(sel_node.text)
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	_underline_rect.visible = sel_w > 0 and not _picking_character
	_underline_rect.color = _underline_color() if sel_playable else UiStyle.COLOR_LOCKED
	_underline_rect.position = Vector2(sel_node.position.x, sel_node.position.y + text_h + UNDERLINE_GAP)
	_underline_rect.size = Vector2(sel_w, UNDERLINE_HEIGHT)


## Lo que se pulsa: personajes, flechas y actos.
func _click(pos: Vector2) -> bool:
	for i in _section_slots.size():
		if section_slot_rect(i).has_point(pos):
			section_clicked.emit(i)
			return true
	for i in _char_slots.size():
		if not _picking_section and char_slot_rect(i).has_point(pos):
			character_clicked.emit(i)
			return true
	if arrows_visible():
		if arrow_left_hit_rect().has_point(pos):
			zone_stepped.emit(-1)
			return true
		if arrow_right_hit_rect().has_point(pos):
			zone_stepped.emit(1)
			return true
	for i in _act_nodes.size():
		if act_hit_rect(i).has_point(pos):
			act_clicked.emit(i)
			return true
	return false


func _make_arrow(node_name: String, value: String) -> UiText:
	var arrow := _make_text(self, node_name, value, UiText.Align.LEFT)
	arrow.selected = true
	arrow.visible = false
	return arrow


static func _make_text(parent: Node, node_name: String, value: String, align: UiText.Align) -> UiText:
	var text_node := UiText.new()
	text_node.name = node_name
	text_node.text = value
	text_node.align = align
	parent.add_child(text_node)
	return text_node


func _load_frame() -> Texture2D:
	return MenuTextures.load_cached(
		UiStyle.MENU_ZONE_FRAME_PATH, _portrait_cache, missing_assets, "ActSelectClassicView: falta la imagen"
	)


static func _underline_color() -> Color:
	var grad := UiStyle.gradient_selected()
	if not grad.is_empty():
		return grad[0]
	return Color(1.0, 0.85, 0.0, 1.0)
