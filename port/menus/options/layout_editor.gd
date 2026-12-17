class_name LayoutEditor
extends Node2D
## Editor único de posiciones para MOVE CONTROLS y MOVE HUD (A78).
##
## Muestra una vista quieta y oscurecida de un nivel entregada por port/menus,
## «DRAG TO MOVE» arriba y RESET, CANCEL y DONE abajo. Cada pieza editable
## lleva marco (la elegida en amarillo). Se puede arrastrar con dedo o ratón,
## o cambiar de pieza y mover de 1 en 1 px con teclado o mando.

signal closed(saved: bool)

enum Mode { CONTROLS, HUD }

const DARKEN_LAYER := 5
const OVERLAY_LAYER := 30
const DARKEN_COLOR := Color(0.0, 0.0, 0.0, 0.35)
const TITLE_TEXT := "DRAG TO MOVE"
const TITLE_Y := 10
const BOTTOM_MARGIN := 10
const BUTTON_GAP := 24
const BUTTON_HIT_PAD := 4
const FRAME_COLOR_NORMAL := Color(0.75, 0.75, 0.80, 0.90)
const FRAME_COLOR_SELECTED := Color(0.97, 0.72, 0.06, 1.0)
const MOUSE_POINTER_ID := -2
const BUTTON_IDS := ["reset", "cancel", "done"]
const BUTTON_LABELS := ["RESET", "CANCEL", "DONE"]

var mode: Mode = Mode.CONTROLS
var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE
var hud_layout_name: String = HudLayout.MOBILE
## Sobrescritura del área segura en coordenadas de vista (Rect2i o null) para pruebas.
var safe_area_override: Variant = null

var selected_piece_index: int = 0
var focus_in_buttons: bool = false
var selected_button: int = 2 # DONE

var _settings: UserSettings = null
var _preview_level: Node2D = null
var _preview_hud: LevelHud = null
var _preview_touch: TouchControls = null
var _darken_layer: CanvasLayer = null
var _darken_rect: ColorRect = null
var _ui_layer: CanvasLayer = null
var _frames_drawer: _FramesDrawer = null
var _title_text: UiText = null
var _button_nodes: Array[UiText] = []

var _piece_ids: Array[String] = []
var _base_rects: Dictionary = {}
var _working_offsets: Dictionary = {}
var _kb_start_offset: Vector2i = Vector2i.ZERO

var _dragging: bool = false
var _drag_pointer_id: int = -1
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_start_offset: Vector2i = Vector2i.ZERO


class _FramesDrawer extends Node2D:
	var rects: Array[Rect2i] = []
	var selected_idx: int = 0
	var color_normal: Color = Color.WHITE
	var color_selected: Color = Color.YELLOW

	func _draw() -> void:
		for i in rects.size():
			var r := rects[i]
			if r.size.x <= 0 or r.size.y <= 0:
				continue
			var col := color_selected if i == selected_idx else color_normal
			draw_rect(Rect2(r), col, false, 1.0)


func setup(
	p_mode: Mode,
	p_view_size: Vector2i,
	p_settings: UserSettings,
	p_hud_layout_name: String,
	p_preview_level: Node2D = null
) -> void:
	mode = p_mode
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else UiStyle.MENU_VIEW_WIDE
	_settings = p_settings if p_settings != null else UserSettings.active()
	hud_layout_name = p_hud_layout_name if HudLayout.NAMES.has(p_hud_layout_name) else HudLayout.MOBILE
	selected_piece_index = 0
	focus_in_buttons = false
	selected_button = 2
	_dragging = false
	_drag_pointer_id = -1

	_clear_nodes()
	_mount_preview(p_preview_level)
	_build_ui()
	_load_working_offsets()
	_apply_preview_offsets()
	_refresh_visuals()


func piece_ids() -> Array[String]:
	return _piece_ids.duplicate()


func selected_piece_id() -> String:
	if selected_piece_index < 0 or selected_piece_index >= _piece_ids.size():
		return ""
	return _piece_ids[selected_piece_index]


func working_offset(piece_id: String) -> Vector2i:
	var v: Variant = _working_offsets.get(piece_id, Vector2i.ZERO)
	return v as Vector2i if typeof(v) == TYPE_VECTOR2I else Vector2i.ZERO


func piece_rect(piece_id: String) -> Rect2i:
	var base: Rect2i = _base_rects.get(piece_id, Rect2i())
	if base.size == Vector2i.ZERO:
		return Rect2i()
	return Rect2i(base.position + working_offset(piece_id), base.size)


func button_hit_rect(button_id: String) -> Rect2:
	var idx := BUTTON_IDS.find(button_id)
	if idx < 0 or idx >= _button_nodes.size():
		return Rect2()
	return _text_hit_rect(_button_nodes[idx])


func safe_area_rect() -> Rect2i:
	var view_rect := Rect2i(Vector2i.ZERO, view_size)
	if typeof(safe_area_override) == TYPE_RECT2I:
		var ov: Rect2i = safe_area_override
		var clipped := ov.intersection(view_rect)
		return clipped if clipped.size.x > 0 and clipped.size.y > 0 else view_rect

	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return view_rect
	var win := get_window() if is_inside_tree() else null
	if win == null or win.size.x <= 0 or win.size.y <= 0:
		return view_rect
	var win_rect := Rect2i(win.position, win.size)
	var inter := safe.intersection(win_rect)
	if inter.size.x <= 0 or inter.size.y <= 0:
		return view_rect
	var rel_pos := inter.position - win_rect.position
	var sx := float(view_size.x) / float(win.size.x)
	var sy := float(view_size.y) / float(win.size.y)
	var mapped := Rect2i(
		ceili(float(rel_pos.x) * sx),
		ceili(float(rel_pos.y) * sy),
		floori(float(inter.size.x) * sx),
		floori(float(inter.size.y) * sy)
	)
	var clipped := mapped.intersection(view_rect)
	return clipped if clipped.size.x > 0 and clipped.size.y > 0 else view_rect


func handle_input(event: InputEvent) -> bool:
	if event == null:
		return false
	if UiInput.is_emulated_mouse(event):
		return false

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.device == InputEvent.DEVICE_ID_EMULATION:
			return false
		if touch.pressed:
			return _on_pointer_down(touch.position, touch.index)
		return _on_pointer_up(touch.index)

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.device == InputEvent.DEVICE_ID_EMULATION:
			return false
		return _on_pointer_move(drag.position, drag.index)

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			return _on_pointer_down(mb.position, MOUSE_POINTER_ID)
		return _on_pointer_up(MOUSE_POINTER_ID)

	if event is InputEventMouseMotion:
		if _dragging and _drag_pointer_id == MOUSE_POINTER_ID:
			return _on_pointer_move((event as InputEventMouseMotion).position, MOUSE_POINTER_ID)
		return false

	if UiInput.is_back(event):
		cancel()
		return true

	if focus_in_buttons:
		if UiInput.is_left(event):
			selected_button = posmod(selected_button - 1, BUTTON_IDS.size())
			_refresh_visuals()
			return true
		if UiInput.is_right(event):
			selected_button = posmod(selected_button + 1, BUTTON_IDS.size())
			_refresh_visuals()
			return true
		if UiInput.is_up(event):
			focus_in_buttons = false
			_kb_start_offset = working_offset(selected_piece_id())
			_refresh_visuals()
			return true
		if UiInput.is_accept(event):
			_execute_button(BUTTON_IDS[selected_button])
			return true
		return false

	if UiInput.is_tab_next(event) or _is_tab_key(event):
		_commit_kb_or_revert()
		if not _piece_ids.is_empty():
			selected_piece_index = posmod(selected_piece_index + 1, _piece_ids.size())
			_kb_start_offset = working_offset(selected_piece_id())
		_refresh_visuals()
		return true
	if UiInput.is_tab_prev(event):
		_commit_kb_or_revert()
		if not _piece_ids.is_empty():
			selected_piece_index = posmod(selected_piece_index - 1, _piece_ids.size())
			_kb_start_offset = working_offset(selected_piece_id())
		_refresh_visuals()
		return true
	if UiInput.is_left(event):
		_nudge_selected(Vector2i(-1, 0))
		return true
	if UiInput.is_right(event):
		_nudge_selected(Vector2i(1, 0))
		return true
	if UiInput.is_up(event):
		_nudge_selected(Vector2i(0, -1))
		return true
	if UiInput.is_down(event):
		_nudge_selected(Vector2i(0, 1))
		return true
	if UiInput.is_accept(event):
		_commit_kb_or_revert()
		focus_in_buttons = true
		selected_button = 2
		_refresh_visuals()
		return true

	return false


func reset_positions() -> void:
	for id in _piece_ids:
		_working_offsets[id] = Vector2i.ZERO
	_kb_start_offset = Vector2i.ZERO
	_apply_preview_offsets()
	_refresh_visuals()


func cancel() -> void:
	_dragging = false
	_drag_pointer_id = -1
	closed.emit(false)


func done() -> void:
	_dragging = false
	_drag_pointer_id = -1
	_commit_kb_or_revert()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	if mode == Mode.CONTROLS:
		for id in _piece_ids:
			_settings.set_touch_offset(aspect, id, working_offset(id))
	else:
		for id in _piece_ids:
			_settings.set_hud_offset(aspect, hud_layout_name, id, working_offset(id))
	closed.emit(true)


func _on_pointer_down(pos: Vector2, pointer_id: int) -> bool:
	for i in BUTTON_IDS.size():
		if _text_hit_rect(_button_nodes[i]).has_point(pos):
			focus_in_buttons = true
			selected_button = i
			_execute_button(BUTTON_IDS[i])
			return true

	# Probar primero la pieza ya seleccionada y luego el resto.
	var order: Array[int] = []
	if selected_piece_index >= 0 and selected_piece_index < _piece_ids.size():
		order.append(selected_piece_index)
	for i in _piece_ids.size():
		if not order.has(i):
			order.append(i)

	for idx in order:
		var id := _piece_ids[idx]
		if Rect2(piece_rect(id)).has_point(pos):
			focus_in_buttons = false
			selected_piece_index = idx
			_dragging = true
			_drag_pointer_id = pointer_id
			_drag_start_pos = pos
			_drag_start_offset = working_offset(id)
			_kb_start_offset = _drag_start_offset
			_refresh_visuals()
			return true

	return false


func _on_pointer_move(pos: Vector2, pointer_id: int) -> bool:
	if not _dragging or pointer_id != _drag_pointer_id:
		return false
	var id := selected_piece_id()
	if id == "":
		return false
	var delta := Vector2i(roundi(pos.x - _drag_start_pos.x), roundi(pos.y - _drag_start_pos.y))
	var base: Rect2i = _base_rects.get(id, Rect2i())
	_working_offsets[id] = TouchLayout.clamp_offset(base, _drag_start_offset + delta, safe_area_rect())
	_apply_preview_offsets()
	_refresh_visuals()
	return true


func _on_pointer_up(pointer_id: int) -> bool:
	if not _dragging or pointer_id != _drag_pointer_id:
		return false
	_dragging = false
	_drag_pointer_id = -1
	var id := selected_piece_id()
	if id != "" and _overlaps_other(id):
		_working_offsets[id] = _drag_start_offset
		_apply_preview_offsets()
	_kb_start_offset = working_offset(id)
	_refresh_visuals()
	return true


func _nudge_selected(delta: Vector2i) -> void:
	var id := selected_piece_id()
	if id == "":
		return
	var base: Rect2i = _base_rects.get(id, Rect2i())
	_working_offsets[id] = TouchLayout.clamp_offset(base, working_offset(id) + delta, safe_area_rect())
	_apply_preview_offsets()
	_refresh_visuals()


func _commit_kb_or_revert() -> void:
	var id := selected_piece_id()
	if id != "" and _overlaps_other(id):
		_working_offsets[id] = _kb_start_offset
		_apply_preview_offsets()


func _overlaps_other(piece_id: String) -> bool:
	var r := piece_rect(piece_id)
	if r.size == Vector2i.ZERO:
		return false
	for other_id in _piece_ids:
		if other_id == piece_id:
			continue
		var other_r := piece_rect(other_id)
		if other_r.size != Vector2i.ZERO and r.intersects(other_r):
			return true
	return false


func _execute_button(button_id: String) -> void:
	match button_id:
		"reset":
			reset_positions()
		"cancel":
			cancel()
		"done":
			done()


func _clear_nodes() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_preview_level = null
	_preview_hud = null
	_preview_touch = null
	_darken_layer = null
	_darken_rect = null
	_ui_layer = null
	_frames_drawer = null
	_title_text = null
	_button_nodes.clear()


func _mount_preview(p_preview_level: Node2D) -> void:
	if p_preview_level != null:
		_preview_level = p_preview_level
		add_child(_preview_level)
		if _preview_level.get("level") != null:
			(_preview_level.get("level") as Node).process_mode = Node.PROCESS_MODE_DISABLED
		if _preview_level.get("touch_controls") != null:
			var lvl_tc: TouchControls = _preview_level.get("touch_controls")
			lvl_tc.suppressed = true
		if _preview_level.get("hud") != null:
			_preview_hud = _preview_level.get("hud") as LevelHud
			if _preview_hud != null:
				_preview_hud.set_layout(hud_layout_name)
				_preview_hud.set_override_offsets({"stats": Vector2i.ZERO, "lives": Vector2i.ZERO, "effects": Vector2i.ZERO})
				_preview_hud.tick()

	_darken_layer = CanvasLayer.new()
	_darken_layer.name = "DarkenLayer"
	_darken_layer.layer = DARKEN_LAYER
	add_child(_darken_layer)

	_darken_rect = ColorRect.new()
	_darken_rect.name = "Darken"
	_darken_rect.color = DARKEN_COLOR
	_darken_rect.position = Vector2.ZERO
	_darken_rect.size = Vector2(view_size)
	_darken_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_darken_layer.add_child(_darken_rect)

	_preview_touch = TouchControls.new()
	_preview_touch.name = "PreviewTouchControls"
	add_child(_preview_touch)
	_preview_touch.setup(view_size, _settings, true)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "EditorUiLayer"
	_ui_layer.layer = OVERLAY_LAYER
	add_child(_ui_layer)

	_frames_drawer = _FramesDrawer.new()
	_frames_drawer.name = "Frames"
	_frames_drawer.color_normal = FRAME_COLOR_NORMAL
	_frames_drawer.color_selected = FRAME_COLOR_SELECTED
	_ui_layer.add_child(_frames_drawer)

	_title_text = UiText.new()
	_title_text.name = "Title"
	_title_text.text = TITLE_TEXT
	_title_text.align = UiText.Align.CENTER
	@warning_ignore("integer_division")
	_title_text.position = Vector2(view_size.x / 2, TITLE_Y)
	_ui_layer.add_child(_title_text)

	var widths: Array[int] = []
	var total_w := 0
	for lbl in BUTTON_LABELS:
		var w := UiText.text_width(lbl)
		widths.append(w)
		total_w += w
	total_w += BUTTON_GAP * (BUTTON_LABELS.size() - 1)

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	@warning_ignore("integer_division")
	var cursor_x := (view_size.x - total_w) / 2
	var btn_y := view_size.y - text_h - BOTTOM_MARGIN
	for i in BUTTON_LABELS.size():
		var t := UiText.new()
		t.name = "Btn_%s" % BUTTON_IDS[i]
		t.text = BUTTON_LABELS[i]
		t.align = UiText.Align.LEFT
		t.position = Vector2(cursor_x, btn_y)
		_ui_layer.add_child(t)
		_button_nodes.append(t)
		cursor_x += widths[i] + BUTTON_GAP


func _load_working_offsets() -> void:
	_piece_ids.clear()
	_base_rects.clear()
	_working_offsets.clear()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	var bounds := safe_area_rect()

	if mode == Mode.CONTROLS:
		_piece_ids = TouchLayout.editable_piece_ids()
		for id in _piece_ids:
			var base := TouchLayout.base_rect_for(id, view_size, _settings.touch_button_size)
			_base_rects[id] = base
			_working_offsets[id] = TouchLayout.clamp_offset(base, _settings.touch_offset(aspect, id), bounds)
	else:
		for id in HudLayout.HUD_GROUPS:
			_piece_ids.append(id)
			var base := Rect2i()
			if _preview_hud != null:
				base = _preview_hud.group_rect(id)
			else:
				var hl := HudLayout.shared_default()
				base = hl.group_base_rect(hud_layout_name, id, view_size) if hl != null else Rect2i()
			_base_rects[id] = base
			_working_offsets[id] = TouchLayout.clamp_offset(base, _settings.hud_offset(aspect, hud_layout_name, id), bounds)

	_kb_start_offset = working_offset(selected_piece_id())


func _apply_preview_offsets() -> void:
	if mode == Mode.CONTROLS:
		if _preview_touch != null:
			_preview_touch.set_override_offsets(_working_offsets)
	else:
		if _preview_hud != null:
			_preview_hud.set_override_offsets(_working_offsets)


func _refresh_visuals() -> void:
	if _frames_drawer != null:
		var rects: Array[Rect2i] = []
		for id in _piece_ids:
			rects.append(piece_rect(id))
		_frames_drawer.rects = rects
		_frames_drawer.selected_idx = -1 if focus_in_buttons else selected_piece_index
		_frames_drawer.queue_redraw()

	for i in _button_nodes.size():
		_button_nodes[i].selected = focus_in_buttons and (i == selected_button)


static func _is_tab_key(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	return k.pressed and not k.echo and (k.physical_keycode == KEY_TAB or k.keycode == KEY_TAB)


static func _text_hit_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(
		t.position.x + t.align_offset_x() - BUTTON_HIT_PAD,
		t.position.y - BUTTON_HIT_PAD,
		w + BUTTON_HIT_PAD * 2,
		h + BUTTON_HIT_PAD * 2
	)
