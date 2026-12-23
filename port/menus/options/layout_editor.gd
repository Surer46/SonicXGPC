class_name LayoutEditor
extends Node2D
## Editor único de posiciones para MOVE CONTROLS y MOVE HUD (A78).
##
## Muestra una vista quieta y oscurecida de un nivel entregada por port/menus,
## «DRAG TO MOVE» y RESET, CANCEL y DONE en el centro de la pantalla. Cada pieza editable
## lleva marco (la elegida en amarillo). Se puede arrastrar con dedo o ratón,
## o cambiar de pieza y mover de 1 en 1 px con teclado o mando.

signal closed(saved: bool)

enum Mode { CONTROLS, HUD }

const DARKEN_LAYER := 5
const OVERLAY_LAYER := 30
const DARKEN_COLOR := Color(0.0, 0.0, 0.0, 0.35)
const TITLE_TEXT := "DRAG TO MOVE"
const CENTER_BLOCK_GAP := 8
const BUTTON_GAP := 24
const BUTTON_HIT_PAD := 4
const FRAME_COLOR_NORMAL := Color(0.75, 0.75, 0.80, 0.90)
const FRAME_COLOR_SELECTED := Color(0.97, 0.72, 0.06, 1.0)
const HANDLE_BORDER_COLOR := Color(0.08, 0.08, 0.12, 1.0)
const HANDLE_SIZE := 10
const HANDLE_HIT_SIZE := 20
const WHEN_AVAILABLE_TEXT := "WHEN AVAILABLE"
const LABEL_GAP := 2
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
## HUD del nivel en pausa, editado en su sitio: se devuelve como estaba al salir.
var _live_hud: LevelHud = null
var _preview_touch: TouchControls = null
var _darken_layer: CanvasLayer = null
var _darken_rect: ColorRect = null
var _ui_layer: CanvasLayer = null
var _frames_drawer: _FramesDrawer = null
var _title_text: UiText = null
var _size_label: UiText = null
var _avail_label: UiText = null
var _button_nodes: Array[UiText] = []

var _piece_ids: Array[String] = []
var _base_rects: Dictionary = {}
var _working_offsets: Dictionary = {}
var _working_sizes: Dictionary = {}
var _kb_start_offset: Vector2i = Vector2i.ZERO
var _kb_start_size: int = TouchLayout.DEFAULT_PIECE_SIZE

var _active_touches: Dictionary = {}
var _dragging: bool = false
var _drag_pointer_id: int = -1
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_start_offset: Vector2i = Vector2i.ZERO

var _resizing: bool = false
var _resize_pointer_id: int = -1
var _resize_start_pos: Vector2 = Vector2.ZERO
var _resize_center: Vector2 = Vector2.ZERO
var _resize_start_size: int = TouchLayout.DEFAULT_PIECE_SIZE
var _resize_start_offset: Vector2i = Vector2i.ZERO

var _pinching: bool = false
var _pinch_finger_a: int = -1
var _pinch_finger_b: int = -1
var _pinch_start_dist: float = 1.0
var _pinch_start_size: int = TouchLayout.DEFAULT_PIECE_SIZE
var _pinch_start_offset: Vector2i = Vector2i.ZERO
var _pinch_gesture_start_size: int = TouchLayout.DEFAULT_PIECE_SIZE
var _pinch_gesture_start_offset: Vector2i = Vector2i.ZERO


class _FramesDrawer extends Node2D:
	var rects: Array[Rect2i] = []
	var selected_idx: int = 0
	var color_normal: Color = Color.WHITE
	var color_selected: Color = Color.YELLOW
	var handle_rect: Rect2i = Rect2i()
	var handle_border_color: Color = Color.BLACK

	func _draw() -> void:
		for i in rects.size():
			var r := rects[i]
			if r.size.x <= 0 or r.size.y <= 0:
				continue
			var col := color_selected if i == selected_idx else color_normal
			draw_rect(Rect2(r), col, false, 1.0)
		if handle_rect.size.x > 0 and handle_rect.size.y > 0:
			draw_rect(Rect2(handle_rect), color_selected, true)
			draw_rect(Rect2(handle_rect), handle_border_color, false, 1.0)


func setup(
	p_mode: Mode,
	p_view_size: Vector2i,
	p_settings: UserSettings,
	p_hud_layout_name: String,
	p_preview_level: Node2D = null,
	p_live_hud: LevelHud = null
) -> void:
	_release_live_hud()
	_live_hud = p_live_hud
	mode = p_mode
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else UiStyle.MENU_VIEW_WIDE
	_settings = p_settings if p_settings != null else UserSettings.active()
	if mode == Mode.CONTROLS:
		hud_layout_name = HudLayout.MOBILE
	else:
		hud_layout_name = p_hud_layout_name if HudLayout.NAMES.has(p_hud_layout_name) else HudLayout.MOBILE
	selected_piece_index = 0
	focus_in_buttons = false
	selected_button = 2
	_active_touches.clear()
	_dragging = false
	_drag_pointer_id = -1
	_resizing = false
	_resize_pointer_id = -1
	_pinching = false
	_pinch_finger_a = -1
	_pinch_finger_b = -1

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


func working_piece_size(piece_id: String) -> int:
	var v: Variant = _working_sizes.get(piece_id, TouchLayout.DEFAULT_PIECE_SIZE)
	return TouchLayout.sanitize_piece_size(int(v)) if typeof(v) == TYPE_INT else TouchLayout.DEFAULT_PIECE_SIZE


func _base_rect_for_piece(piece_id: String) -> Rect2i:
	if mode == Mode.CONTROLS:
		var eff := TouchLayout.effective_size_percent(_settings.touch_button_size, working_piece_size(piece_id))
		# Anclada al área segura, como la dibuja TouchControls.
		var safe := ScreenMode.safe_rect(view_size)
		var rect := TouchLayout.base_rect_for(piece_id, safe.size, eff)
		rect.position += safe.position
		return rect
	return _base_rects.get(piece_id, Rect2i())


func piece_rect(piece_id: String) -> Rect2i:
	var base := _base_rect_for_piece(piece_id)
	if base.size == Vector2i.ZERO:
		return Rect2i()
	return Rect2i(base.position + working_offset(piece_id), base.size)


func resize_handle_rect(piece_id: String) -> Rect2i:
	if mode != Mode.CONTROLS or piece_id == "":
		return Rect2i()
	var r := piece_rect(piece_id)
	if r.size == Vector2i.ZERO:
		return Rect2i()
	var view_rect := Rect2i(Vector2i.ZERO, view_size)
	var candidates: Array[Rect2i] = [
		Rect2i(r.end.x, r.end.y, HANDLE_SIZE, HANDLE_SIZE),
		Rect2i(r.end.x, r.position.y - HANDLE_SIZE, HANDLE_SIZE, HANDLE_SIZE),
		Rect2i(r.position.x - HANDLE_SIZE, r.end.y, HANDLE_SIZE, HANDLE_SIZE),
		Rect2i(r.position.x - HANDLE_SIZE, r.position.y - HANDLE_SIZE, HANDLE_SIZE, HANDLE_SIZE),
	]
	for cand in candidates:
		if view_rect.encloses(cand):
			return cand
	return Rect2i(
		clampi(r.end.x, 0, maxi(0, view_size.x - HANDLE_SIZE)),
		clampi(r.end.y, 0, maxi(0, view_size.y - HANDLE_SIZE)),
		HANDLE_SIZE,
		HANDLE_SIZE
	)


func resize_handle_hit_rect(piece_id: String) -> Rect2:
	var hr := resize_handle_rect(piece_id)
	if hr.size == Vector2i.ZERO:
		return Rect2()
	var pad := float(HANDLE_HIT_SIZE - HANDLE_SIZE) * 0.5
	return Rect2(float(hr.position.x) - pad, float(hr.position.y) - pad, float(HANDLE_HIT_SIZE), float(HANDLE_HIT_SIZE))


func title_node() -> UiText:
	return _title_text


func size_label_node() -> UiText:
	return _size_label


func availability_label_node() -> UiText:
	return _avail_label


func preview_touch() -> TouchControls:
	return _preview_touch


func preview_hud() -> LevelHud:
	return _preview_hud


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

	if ScreenMode.selected == ScreenMode.Aspect.ASPECT_AUTO:
		return ScreenMode.safe_rect(view_size)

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
		if mode == Mode.CONTROLS and not focus_in_buttons and mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_step_selected_size(TouchLayout.PIECE_SIZE_STEP)
				return true
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_step_selected_size(-TouchLayout.PIECE_SIZE_STEP)
				return true
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			return _on_pointer_down(mb.position, MOUSE_POINTER_ID)
		return _on_pointer_up(MOUSE_POINTER_ID)

	if event is InputEventMouseMotion:
		if (_dragging and _drag_pointer_id == MOUSE_POINTER_ID) or (_resizing and _resize_pointer_id == MOUSE_POINTER_ID):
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
			_kb_start_size = working_piece_size(selected_piece_id())
			_refresh_visuals()
			return true
		if UiInput.is_accept(event):
			_execute_button(BUTTON_IDS[selected_button])
			return true
		return false

	if mode == Mode.CONTROLS:
		if _is_key_pressed(event, KEY_Q) or UiInput.is_tab_prev(event):
			_step_selected_size(-TouchLayout.PIECE_SIZE_STEP)
			return true
		if _is_key_pressed(event, KEY_E) or UiInput.is_tab_next(event):
			_step_selected_size(TouchLayout.PIECE_SIZE_STEP)
			return true
		if _is_tab_key(event) or _is_joy_pressed(event, JOY_BUTTON_Y):
			_commit_kb_or_revert()
			if not _piece_ids.is_empty():
				var step := -1 if (event is InputEventKey and (event as InputEventKey).shift_pressed) else 1
				selected_piece_index = posmod(selected_piece_index + step, _piece_ids.size())
				_kb_start_offset = working_offset(selected_piece_id())
				_kb_start_size = working_piece_size(selected_piece_id())
			_refresh_visuals()
			return true
		if _is_joy_pressed(event, JOY_BUTTON_X):
			_commit_kb_or_revert()
			if not _piece_ids.is_empty():
				selected_piece_index = posmod(selected_piece_index - 1, _piece_ids.size())
				_kb_start_offset = working_offset(selected_piece_id())
				_kb_start_size = working_piece_size(selected_piece_id())
			_refresh_visuals()
			return true
	else:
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
		if mode == Mode.CONTROLS:
			_working_sizes[id] = TouchLayout.DEFAULT_PIECE_SIZE
	_kb_start_offset = Vector2i.ZERO
	_kb_start_size = TouchLayout.DEFAULT_PIECE_SIZE
	_apply_preview_offsets()
	_refresh_visuals()


func cancel() -> void:
	_clear_pointer_state()
	_release_live_hud()
	closed.emit(false)


func done() -> void:
	_clear_pointer_state()
	_commit_kb_or_revert()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	if mode == Mode.CONTROLS:
		for id in _piece_ids:
			_settings.set_touch_piece_size(aspect, id, working_piece_size(id))
			_settings.set_touch_offset(aspect, id, working_offset(id))
	else:
		for id in _piece_ids:
			_settings.set_hud_offset(aspect, hud_layout_name, id, working_offset(id))
	_release_live_hud()
	closed.emit(true)


func _release_live_hud() -> void:
	if not is_instance_valid(_live_hud):
		_live_hud = null
		return
	_live_hud.suppress_hud_pause = false
	_live_hud.set_override_offsets({})
	_live_hud.sync_touch_layout()
	_live_hud = null


func _clear_pointer_state() -> void:
	_active_touches.clear()
	_dragging = false
	_drag_pointer_id = -1
	_resizing = false
	_resize_pointer_id = -1
	_pinching = false
	_pinch_finger_a = -1
	_pinch_finger_b = -1


func _on_pointer_down(pos: Vector2, pointer_id: int) -> bool:
	if pointer_id != MOUSE_POINTER_ID:
		_active_touches[pointer_id] = pos
		if mode == Mode.CONTROLS and _active_touches.size() == 2 and not focus_in_buttons:
			var sel_id := selected_piece_id()
			if sel_id != "" and (_dragging or Rect2(piece_rect(sel_id)).has_point(pos)):
				var keys := _active_touches.keys()
				_pinch_finger_a = int(keys[0])
				_pinch_finger_b = int(keys[1])
				var pa: Vector2 = _active_touches[_pinch_finger_a]
				var pb: Vector2 = _active_touches[_pinch_finger_b]
				_pinch_start_dist = maxf(pa.distance_to(pb), 1.0)
				_pinch_start_size = working_piece_size(sel_id)
				_pinch_start_offset = working_offset(sel_id)
				_pinch_gesture_start_size = _pinch_start_size
				_pinch_gesture_start_offset = _drag_start_offset if _dragging else _pinch_start_offset
				_pinching = true
				_dragging = false
				_drag_pointer_id = -1
				_resizing = false
				_resize_pointer_id = -1
				_refresh_visuals()
				return true

	for i in BUTTON_IDS.size():
		if _text_hit_rect(_button_nodes[i]).has_point(pos):
			focus_in_buttons = true
			selected_button = i
			_execute_button(BUTTON_IDS[i])
			return true

	if mode == Mode.CONTROLS and not focus_in_buttons:
		var sel_id := selected_piece_id()
		if sel_id != "" and resize_handle_hit_rect(sel_id).has_point(pos):
			_resizing = true
			_resize_pointer_id = pointer_id
			_resize_start_pos = pos
			_resize_center = Vector2(piece_rect(sel_id).get_center())
			_resize_start_size = working_piece_size(sel_id)
			_resize_start_offset = working_offset(sel_id)
			_kb_start_offset = _resize_start_offset
			_kb_start_size = _resize_start_size
			_refresh_visuals()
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
			_kb_start_size = working_piece_size(id)
			_refresh_visuals()
			return true

	return false


func _on_pointer_move(pos: Vector2, pointer_id: int) -> bool:
	if pointer_id != MOUSE_POINTER_ID and _active_touches.has(pointer_id):
		_active_touches[pointer_id] = pos

	if _pinching and (pointer_id == _pinch_finger_a or pointer_id == _pinch_finger_b):
		var id := selected_piece_id()
		if id == "" or not _active_touches.has(_pinch_finger_a) or not _active_touches.has(_pinch_finger_b):
			return false
		var cur_dist := (_active_touches[_pinch_finger_a] as Vector2).distance_to(_active_touches[_pinch_finger_b] as Vector2)
		var ratio := cur_dist / maxf(_pinch_start_dist, 1.0)
		var target_size := TouchLayout.sanitize_piece_size(roundi(float(_pinch_start_size) * ratio))
		_apply_working_size(id, target_size, _pinch_start_offset)
		return true

	if _resizing and pointer_id == _resize_pointer_id:
		var id := selected_piece_id()
		if id == "":
			return false
		var start_v := _resize_start_pos - _resize_center
		var cur_v := pos - _resize_center
		var ratio := 1.0
		if start_v.length() > 1.0:
			ratio = cur_v.dot(start_v.normalized()) / start_v.length()
		var target_size := TouchLayout.sanitize_piece_size(roundi(float(_resize_start_size) * maxf(ratio, 0.0)))
		_apply_working_size(id, target_size, _resize_start_offset)
		return true

	if not _dragging or pointer_id != _drag_pointer_id:
		return false
	var id := selected_piece_id()
	if id == "":
		return false
	var delta := Vector2i(roundi(pos.x - _drag_start_pos.x), roundi(pos.y - _drag_start_pos.y))
	var base := _base_rect_for_piece(id)
	_working_offsets[id] = TouchLayout.clamp_offset(base, _drag_start_offset + delta, safe_area_rect())
	_apply_preview_offsets()
	_refresh_visuals()
	return true


func _on_pointer_up(pointer_id: int) -> bool:
	if pointer_id != MOUSE_POINTER_ID:
		_active_touches.erase(pointer_id)

	if _pinching and (pointer_id == _pinch_finger_a or pointer_id == _pinch_finger_b):
		_pinching = false
		_pinch_finger_a = -1
		_pinch_finger_b = -1
		var id := selected_piece_id()
		if id != "" and _overlaps_other(id):
			_working_sizes[id] = _pinch_gesture_start_size
			_working_offsets[id] = _pinch_gesture_start_offset
			_apply_preview_offsets()
		_kb_start_offset = working_offset(id)
		_kb_start_size = working_piece_size(id)
		_refresh_visuals()
		return true

	if _resizing and pointer_id == _resize_pointer_id:
		_resizing = false
		_resize_pointer_id = -1
		var id := selected_piece_id()
		if id != "" and _overlaps_other(id):
			_working_sizes[id] = _resize_start_size
			_working_offsets[id] = _resize_start_offset
			_apply_preview_offsets()
		_kb_start_offset = working_offset(id)
		_kb_start_size = working_piece_size(id)
		_refresh_visuals()
		return true

	if not _dragging or pointer_id != _drag_pointer_id:
		return false
	_dragging = false
	_drag_pointer_id = -1
	var id := selected_piece_id()
	if id != "" and _overlaps_other(id):
		_working_offsets[id] = _drag_start_offset
		_apply_preview_offsets()
	_kb_start_offset = working_offset(id)
	_kb_start_size = working_piece_size(id)
	_refresh_visuals()
	return true


func _apply_working_size(piece_id: String, size_pct: int, ref_offset: Vector2i) -> void:
	_working_sizes[piece_id] = TouchLayout.sanitize_piece_size(size_pct)
	var base := _base_rect_for_piece(piece_id)
	_working_offsets[piece_id] = TouchLayout.clamp_offset(base, ref_offset, safe_area_rect())
	_apply_preview_offsets()
	_refresh_visuals()


func _step_selected_size(delta_pct: int) -> void:
	if mode != Mode.CONTROLS:
		return
	var id := selected_piece_id()
	if id == "":
		return
	var prev_size := working_piece_size(id)
	var prev_off := working_offset(id)
	var next_size := TouchLayout.sanitize_piece_size(prev_size + delta_pct)
	if next_size == prev_size:
		return
	_apply_working_size(id, next_size, prev_off)
	if _overlaps_other(id):
		_working_sizes[id] = prev_size
		_working_offsets[id] = prev_off
		_apply_preview_offsets()
		_refresh_visuals()
		return
	_kb_start_size = next_size
	_kb_start_offset = working_offset(id)


func _nudge_selected(delta: Vector2i) -> void:
	var id := selected_piece_id()
	if id == "":
		return
	var base := _base_rect_for_piece(id)
	_working_offsets[id] = TouchLayout.clamp_offset(base, working_offset(id) + delta, safe_area_rect())
	_apply_preview_offsets()
	_refresh_visuals()


func _commit_kb_or_revert() -> void:
	var id := selected_piece_id()
	if id != "" and _overlaps_other(id):
		_working_offsets[id] = _kb_start_offset
		if mode == Mode.CONTROLS:
			_working_sizes[id] = _kb_start_size
		_apply_preview_offsets()


func _overlaps_other(piece_id: String) -> bool:
	var r := piece_rect(piece_id)
	if r.size == Vector2i.ZERO:
		return false
	var others := _piece_ids.duplicate()
	# Las piezas fijas no se editan, pero tampoco se pueden tapar.
	if mode == Mode.CONTROLS:
		others.append_array(TouchLayout.FIXED_PIECE_IDS)
	for other_id: String in others:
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
	_size_label = null
	_avail_label = null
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
				_prepare_hud()
				_preview_hud.tick()
	if _live_hud != null:
		_preview_hud = _live_hud
		_prepare_hud()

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
	_preview_touch.visible = hud_layout_name == HudLayout.MOBILE


func _prepare_hud() -> void:
	_preview_hud.suppress_hud_pause = true
	_preview_hud.set_layout(hud_layout_name)
	_preview_hud.set_override_offsets({"stats": Vector2i.ZERO, "lives": Vector2i.ZERO, "effects": Vector2i.ZERO})


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "EditorUiLayer"
	_ui_layer.layer = OVERLAY_LAYER
	add_child(_ui_layer)

	_frames_drawer = _FramesDrawer.new()
	_frames_drawer.name = "Frames"
	_frames_drawer.color_normal = FRAME_COLOR_NORMAL
	_frames_drawer.color_selected = FRAME_COLOR_SELECTED
	_frames_drawer.handle_border_color = HANDLE_BORDER_COLOR
	_ui_layer.add_child(_frames_drawer)

	_size_label = UiText.new()
	_size_label.name = "SizeLabel"
	_size_label.align = UiText.Align.CENTER
	_size_label.selected = true
	_size_label.visible = false
	_ui_layer.add_child(_size_label)

	_avail_label = UiText.new()
	_avail_label.name = "AvailabilityLabel"
	_avail_label.text = WHEN_AVAILABLE_TEXT
	_avail_label.align = UiText.Align.CENTER
	_avail_label.visible = false
	_ui_layer.add_child(_avail_label)

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var block_h := text_h * 2 + CENTER_BLOCK_GAP
	@warning_ignore("integer_division")
	var title_y := (view_size.y - block_h) / 2
	var btn_y := title_y + text_h + CENTER_BLOCK_GAP

	_title_text = UiText.new()
	_title_text.name = "Title"
	_title_text.text = TITLE_TEXT
	_title_text.align = UiText.Align.CENTER
	@warning_ignore("integer_division")
	_title_text.position = Vector2(view_size.x / 2, title_y)
	_ui_layer.add_child(_title_text)

	var widths: Array[int] = []
	var total_w := 0
	for lbl in BUTTON_LABELS:
		var w := UiText.text_width(lbl)
		widths.append(w)
		total_w += w
	total_w += BUTTON_GAP * (BUTTON_LABELS.size() - 1)

	@warning_ignore("integer_division")
	var cursor_x := (view_size.x - total_w) / 2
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
	_working_sizes.clear()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	var bounds := safe_area_rect()

	if mode == Mode.CONTROLS:
		_piece_ids = TouchLayout.editable_piece_ids()
		for id in _piece_ids:
			var psz := _settings.touch_piece_size(aspect, id)
			_working_sizes[id] = psz
			var base := _base_rect_for_piece(id)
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
	_kb_start_size = working_piece_size(selected_piece_id())


func _apply_preview_offsets() -> void:
	if mode == Mode.CONTROLS:
		if _preview_touch != null:
			_preview_touch.set_override_layout(_working_offsets, _working_sizes)
	else:
		if _preview_hud != null:
			_preview_hud.set_override_offsets(_working_offsets)


func _refresh_visuals() -> void:
	var sel_id := "" if focus_in_buttons else selected_piece_id()
	if _frames_drawer != null:
		var rects: Array[Rect2i] = []
		for id in _piece_ids:
			rects.append(piece_rect(id))
		_frames_drawer.rects = rects
		_frames_drawer.selected_idx = -1 if focus_in_buttons else selected_piece_index
		_frames_drawer.handle_rect = resize_handle_rect(sel_id) if (mode == Mode.CONTROLS and sel_id != "") else Rect2i()
		_frames_drawer.queue_redraw()

	_refresh_piece_labels(sel_id)

	for i in _button_nodes.size():
		_button_nodes[i].selected = focus_in_buttons and (i == selected_button)

	if _preview_touch != null:
		_preview_touch.cover_rects = _ui_rects()


## Lo que el editor dibuja encima de los controles (marcos, tirador y textos),
## para que la capa en alta definición no lo tape.
func _ui_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _frames_drawer != null:
		for r in _frames_drawer.rects:
			if r.size.x <= 0 or r.size.y <= 0:
				continue
			var outer := Rect2(r).grow(1.0)
			out.append(Rect2(outer.position, Vector2(outer.size.x, 2.0)))
			out.append(Rect2(outer.position.x, outer.end.y - 2.0, outer.size.x, 2.0))
			out.append(Rect2(outer.position, Vector2(2.0, outer.size.y)))
			out.append(Rect2(outer.end.x - 2.0, outer.position.y, 2.0, outer.size.y))
		if _frames_drawer.handle_rect.has_area():
			out.append(Rect2(_frames_drawer.handle_rect))
	var texts: Array[UiText] = [_title_text, _size_label, _avail_label]
	texts.append_array(_button_nodes)
	for t in texts:
		var r := _text_visual_rect(t)
		if r.has_area():
			out.append(r)
	return out


func _refresh_piece_labels(sel_id: String) -> void:
	var show_controls_labels := mode == Mode.CONTROLS and sel_id != ""
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var handle_r := Rect2(resize_handle_rect(sel_id)) if show_controls_labels else Rect2()
	if _size_label != null:
		_size_label.visible = show_controls_labels
		if show_controls_labels:
			var r := piece_rect(sel_id)
			_size_label.text = str(working_piece_size(sel_id))
			var sw := UiText.text_width(_size_label.text)
			@warning_ignore("integer_division")
			var s_left := sw / 2
			var s_right := sw - s_left
			var safe := ScreenMode.safe_rect(view_size)
			var cx := clampi(roundi(float(r.position.x) + float(r.size.x) * 0.5),
					safe.position.x + s_left, safe.end.x - s_right)
			var ly := r.position.y - text_h - LABEL_GAP
			if ly < 0:
				ly = r.end.y + LABEL_GAP
			ly = clampi(ly, safe.position.y, safe.end.y - text_h)
			_size_label.position = Vector2(cx, ly)

	if _avail_label != null:
		var show_avail := false
		if show_controls_labels and sel_id != TouchLayout.STICK_ID:
			var def := TouchLayout.button_def(sel_id)
			show_avail = (not def.is_empty()) and (not TouchLayout.is_button_enabled(def))
		_avail_label.visible = show_avail
		if show_avail:
			var r := piece_rect(sel_id)
			var aw := UiText.text_width(WHEN_AVAILABLE_TEXT)
			@warning_ignore("integer_division")
			var a_left := aw / 2
			var a_right := aw - a_left
			var safe := ScreenMode.safe_rect(view_size)
			var cx := clampi(roundi(float(r.position.x) + float(r.size.x) * 0.5),
					safe.position.x + a_left, safe.end.x - a_right)
			var size_r := _text_visual_rect(_size_label)
			var ay := _place_avail_label_y(r, cx - a_left, aw, text_h, size_r, handle_r)
			_avail_label.position = Vector2(cx, ay)


func _place_avail_label_y(
	piece_r: Rect2i,
	left_x: int,
	aw: int,
	ah: int,
	size_r: Rect2,
	handle_r: Rect2
) -> int:
	# Preferir debajo de la pieza sin pisar el número de tamaño ni el tirador.
	var below_y := piece_r.end.y + LABEL_GAP
	for _i in 3:
		var cand := Rect2(left_x, below_y, aw, ah)
		var next_y := below_y
		if size_r.size.x > 0.0 and cand.intersects(size_r):
			next_y = maxi(next_y, ceili(size_r.end.y) + LABEL_GAP)
		if handle_r.size.x > 0.0 and cand.intersects(handle_r):
			next_y = maxi(next_y, ceili(handle_r.end.y) + LABEL_GAP)
		if next_y == below_y:
			break
		below_y = next_y
	if below_y + ah <= view_size.y:
		return below_y

	# Si no cabe debajo, colocar encima sin pisar el número de tamaño ni el tirador.
	var above_y := piece_r.position.y - ah - LABEL_GAP
	for _i in 3:
		var cand := Rect2(left_x, above_y, aw, ah)
		var next_y := above_y
		if size_r.size.x > 0.0 and cand.intersects(size_r):
			next_y = mini(next_y, floori(size_r.position.y) - ah - LABEL_GAP)
		if handle_r.size.x > 0.0 and cand.intersects(handle_r):
			next_y = mini(next_y, floori(handle_r.position.y) - ah - LABEL_GAP)
		if next_y == above_y:
			break
		above_y = next_y
	if above_y >= 0:
		return above_y

	return clampi(above_y, 0, view_size.y - ah)


static func _text_visual_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(
		t.position.x + t.align_offset_x(),
		t.position.y,
		w,
		h
	)


static func _is_key_pressed(event: InputEvent, key: Key) -> bool:
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	return k.pressed and not k.echo and (k.physical_keycode == key or k.keycode == key)


static func _is_joy_pressed(event: InputEvent, btn: JoyButton) -> bool:
	if not (event is InputEventJoypadButton):
		return false
	var jb := event as InputEventJoypadButton
	return jb.pressed and jb.button_index == btn


static func _is_tab_key(event: InputEvent) -> bool:
	return _is_key_pressed(event, KEY_TAB)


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
