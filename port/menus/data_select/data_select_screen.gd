class_name DataSelectScreen
extends Node2D
## Pantalla Data Select (A112).
##
## Fila horizontal desplazable con NO SAVE (0), SLOT 1..8 (1..8) y DELETE (9),
## desplazamiento suave determinista en subpíxeles por tick, borrado con
## confirmación NO/YES (foco inicial en NO), un único rectángulo de selección
## aparte dibujado encima de la fila centrada y soporte de teclado, mando y ratón
## (incluido deslizamiento horizontal). Con la pantalla táctil en uso se ve
## DataSelectTouchView en lugar de la fila (A214).

signal scene_requested(scene_path: String)
signal session_launched(slot: int, scene_path: String, character_id: String)

enum Phase {
	BROWSE,
	DELETE_SELECT,
	DELETE_CONFIRM,
	FADE_OUT,
}

const DataSelectAssets := preload("res://menus/data_select/data_select_assets.gd")
const DataSelectCard := preload("res://menus/data_select/data_select_card.gd")
const DataSelectChrome := preload("res://menus/data_select/data_select_chrome.gd")

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const COL_NO_SAVE := 0
const COL_FIRST_SLOT := 1
const COL_LAST_SLOT := SaveStore.SLOT_COUNT
const COL_DELETE := SaveStore.SLOT_COUNT + 1
const COLUMN_COUNT := COL_DELETE + 1

const COLUMN_PITCH := 124
const SUBPIXEL_SCALE := 256
const SCROLL_MAX_SPEED_SUB := 12 * SUBPIXEL_SCALE
const SCROLL_MIN_STEP_SUB := 2 * SUBPIXEL_SCALE
const SCROLL_DIVISOR := 4
const DRAG_THRESHOLD_PX := 8.0

const CARD_Y_WIDE := 36
const CARD_Y_CLASSIC := 34

## Rectángulo único de selección, dibujado por encima de la fila (A126).
const SELECTION_OFFSET := Vector2(4, -3)
const SELECTION_SIZE := Vector2(104, 177)
const SELECTION_OUTER_PX := 1
const SELECTION_MAIN_PX := 3
const SELECTION_INNER_PX := 1
const COLOR_SELECTION_GOLD := Color(0.97, 0.85, 0.0, 1.0)
const COLOR_SELECTION_DELETE := Color(0.88, 0.19, 0.19, 1.0)
const COLOR_SELECTION_DARK := Color(0.03, 0.03, 0.05, 1.0)

const FADE_OUT_TICKS := 25
const MOUSE_POINTER_ID := -100


class _SelectionFrame extends Node2D:
	var frame_size: Vector2 = SELECTION_SIZE
	var frame_color: Color = COLOR_SELECTION_GOLD:
		set(value):
			if frame_color.is_equal_approx(value):
				return
			frame_color = value
			queue_redraw()

	func _draw() -> void:
		var outer := Rect2(Vector2.ZERO, frame_size)
		_draw_outline(outer, COLOR_SELECTION_DARK, float(SELECTION_OUTER_PX))
		var mid := outer.grow(-float(SELECTION_OUTER_PX))
		_draw_outline(mid, frame_color, float(SELECTION_MAIN_PX))
		var inner := mid.grow(-float(SELECTION_MAIN_PX))
		_draw_outline(inner, COLOR_SELECTION_DARK, float(SELECTION_INNER_PX))

	func _draw_outline(rect: Rect2, color: Color, thickness: float) -> void:
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, thickness), color, true)
		draw_rect(Rect2(rect.position.x, rect.end.y - thickness, rect.size.x, thickness), color, true)
		draw_rect(Rect2(rect.position.x, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)
		draw_rect(Rect2(rect.end.x - thickness, rect.position.y + thickness, thickness, maxf(rect.size.y - 2.0 * thickness, 0.0)), color, true)

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			if _background != null:
				_background.view_size = value
			_apply_layout()
			_refresh_all()

var auto_step: bool = true
var auto_change_scene: bool = true
var main_menu_scene_path: String = MenuRoutes.MAIN_MENU_SCENE

var phase: Phase = Phase.BROWSE
var selected_column: int = 1
var confirm_choice: int = 0 # 0 = NO, 1 = YES
var confirm_slot: int = 0
var fade_tick: int = 0
var pending_slot: int = SaveStore.NO_SAVE
var pending_scene_path: String = ""
var pending_character_id: String = ""
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false
var _assets = null
var _characters: Array[Dictionary] = []
var _character_source: Array = CharacterCatalog.CHARACTERS

## Índice de personaje elegido por columna cuando es NO SAVE (0) o ranura vacía (1..8).
var _col_char_index: Array[int] = []
## Índice de zona seleccionada en ActCatalog.ZONES por ranura (1..8 -> índice de zona).
var _slot_zone_selection: Dictionary = {}

## Posición de cámara en subpíxeles (0 = columna 0 centrada).
var _camera_x_sub: int = 0

## Estado de arrastre horizontal.
var _dragging := false
var _drag_moved := false
var _drag_pointer_id := 0
var _drag_start_x := 0.0
var _drag_start_cam_sub := 0

var _background: MenuBackground = null
var _row_root: Node2D = null
var _cards: Array = []
var _selection_frame: _SelectionFrame = null
var _chrome = null
var _header: MenuHeader = null
var _input_hints: UiInputHints = null
var _touch_view: DataSelectTouchView = null
var _fade_rect: ColorRect = null
## Área segura con la que está dispuesta la pantalla.
var _safe := Rect2i()
## TouchAvailability.view_state() con el que está montada la pantalla.
var _view_state: Array = []


func _ready() -> void:
	if not _setup_done:
		var s := UserSettings.active()
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size, null, s)
		ScreenMode.apply_display(get_window(), size, s.fullscreen, s.scaling, _is_mobile)


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	_p_settings: UserSettings = null,
	p_initial_column: int = -1,
	p_characters: Variant = null
) -> void:
	DebugLevelReturn.disarm()
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	_character_source = p_characters if typeof(p_characters) == TYPE_ARRAY else CharacterCatalog.CHARACTERS

	SaveStore.load_saves()
	_characters = CharacterCatalog.all_characters(_character_source)
	_init_selections()

	phase = Phase.BROWSE
	confirm_choice = 0
	confirm_slot = 0
	fade_tick = 0
	pending_slot = SaveStore.NO_SAVE
	pending_scene_path = ""
	pending_character_id = ""
	_dragging = false
	_drag_moved = false
	missing_assets.clear()

	if p_initial_column >= COL_NO_SAVE and p_initial_column <= COL_DELETE:
		selected_column = p_initial_column
	else:
		selected_column = clampi(SaveStore.last_slot, COL_FIRST_SLOT, COL_LAST_SLOT)
	_camera_x_sub = _target_camera_x_sub()

	_clear_children()
	_build_nodes()

	_setup_done = true
	_apply_layout()
	_refresh_all()
	_sync_controls_and_hints()
	_apply_fade_visuals()
	MenuAudio.enter()


func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


func _input(event: InputEvent) -> void:
	if handle_input(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func step() -> void:
	if not _setup_done:
		return
	var next := ScreenMode.follow_menu(get_window() if is_inside_tree() else null, view_size, _safe)
	if next != Vector2i.ZERO:
		view_size = next
	if _background != null:
		_background.step()
	if phase == Phase.FADE_OUT:
		fade_tick += 1
		_apply_fade_visuals()
		MenuAudio.fade_music(fade_tick, FADE_OUT_TICKS)
		if fade_tick >= FADE_OUT_TICKS:
			_finish_fade_out()
		return
	if TouchAvailability.view_state() != _view_state:
		_sync_controls_and_hints()
	if not _dragging:
		_step_camera_scroll()
	_position_row()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
		return false
	if phase == Phase.FADE_OUT:
		return false

	var touch_was_visible := _touch_view.visible
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	_sync_controls_and_hints()

	event = TouchAvailability.as_pointer(event)
	if TouchAvailability.is_real_touch_event(event):
		# El toque que cambia de vista no activa nada.
		if touch_was_visible:
			_touch_view.handle_input(event)
		return _touch_view.visible
	if event is InputEventMouse and _touch_view.visible:
		return false
	# Atrás, y el NO / YES de la confirmación, los resuelve la pantalla.
	if TouchAvailability.is_touch_forced() and not UiInput.is_back(event) \
			and (phase != Phase.DELETE_CONFIRM or UiInput.is_accept(event)):
		return _touch_view.handle_pad(event)

	if _handle_pointer_event(event):
		return true

	if phase == Phase.DELETE_CONFIRM:
		return _handle_confirm_input(event)

	if UiInput.is_left(event):
		_move_column(-1)
		return true
	if UiInput.is_right(event):
		_move_column(1)
		return true
	if phase == Phase.BROWSE:
		if UiInput.is_up(event):
			_change_vertical(-1)
			return true
		if UiInput.is_down(event):
			_change_vertical(1)
			return true
		if UiInput.is_char_prev(event):
			_cycle_character(-1)
			return true
		if UiInput.is_char_next(event):
			_cycle_character(1)
			return true
	if UiInput.is_back(event):
		MenuAudio.back()
		if phase == Phase.DELETE_SELECT:
			phase = Phase.BROWSE
			selected_column = COL_DELETE
			_refresh_all()
		else:
			_go_back_to_main_menu()
		return true
	if UiInput.is_accept(event):
		return _activate_selected()
	return false


func snap_camera() -> void:
	_camera_x_sub = _target_camera_x_sub()
	_position_row()


func camera_x_px() -> float:
	return float(_camera_x_sub) / float(SUBPIXEL_SCALE)


func target_camera_x_px() -> float:
	return float(_target_camera_x_sub()) / float(SUBPIXEL_SCALE)


func selected_zone_index_for_slot(slot: int) -> int:
	if slot < 1 or slot > SaveStore.SLOT_COUNT:
		return -1
	return int(_slot_zone_selection.get(slot, 0))


func selected_character_index_for_column(col: int) -> int:
	if col < 0 or col >= _col_char_index.size():
		return 0
	return _col_char_index[col]


func selected_character_for_column(col: int) -> Dictionary:
	var idx := selected_character_index_for_column(col)
	if idx < 0 or idx >= _characters.size():
		return {}
	return _characters[idx]


func card_node(col: int):
	if col < 0 or col >= _cards.size():
		return null
	return _cards[col]


func card_screen_rect(col: int) -> Rect2:
	var card = card_node(col)
	if card == null or _row_root == null:
		return Rect2()
	var r: Rect2 = card.card_rect_in_parent()
	return Rect2(_row_root.position + r.position, r.size)


func zone_arrow_up_screen_rect(col: int) -> Rect2:
	var card = card_node(col)
	if card == null or _row_root == null:
		return Rect2()
	var r: Rect2 = card.zone_arrow_up_rect_in_parent()
	return Rect2(_row_root.position + r.position, r.size) if r.size != Vector2.ZERO else Rect2()


func zone_arrow_down_screen_rect(col: int) -> Rect2:
	var card = card_node(col)
	if card == null or _row_root == null:
		return Rect2()
	var r: Rect2 = card.zone_arrow_down_rect_in_parent()
	return Rect2(_row_root.position + r.position, r.size) if r.size != Vector2.ZERO else Rect2()


func char_arrow_left_screen_rect(col: int) -> Rect2:
	var card = card_node(col)
	if card == null or _row_root == null:
		return Rect2()
	var r: Rect2 = card.char_arrow_left_rect_in_parent()
	return Rect2(_row_root.position + r.position, r.size) if r.size != Vector2.ZERO else Rect2()


func char_arrow_right_screen_rect(col: int) -> Rect2:
	var card = card_node(col)
	if card == null or _row_root == null:
		return Rect2()
	var r: Rect2 = card.char_arrow_right_rect_in_parent()
	return Rect2(_row_root.position + r.position, r.size) if r.size != Vector2.ZERO else Rect2()


func selection_frame_node() -> Node2D:
	return _selection_frame


func selection_frame_rect() -> Rect2:
	if _selection_frame == null:
		return Rect2()
	return Rect2(_selection_frame.position, _selection_frame.frame_size)


func selection_frame_local_rect() -> Rect2:
	return Rect2(SELECTION_OFFSET, SELECTION_SIZE)


func selection_frame_color() -> Color:
	return _selection_frame.frame_color if _selection_frame != null else Color()


func chrome_node():
	return _chrome


func header() -> MenuHeader:
	return _header


func input_hints() -> UiInputHints:
	return _input_hints


func touch_view() -> DataSelectTouchView:
	return _touch_view


func fade_rect() -> ColorRect:
	return _fade_rect


func _min_allowed_column() -> int:
	return COL_FIRST_SLOT if phase == Phase.DELETE_SELECT else COL_NO_SAVE


func _max_allowed_column() -> int:
	return COL_LAST_SLOT if phase == Phase.DELETE_SELECT else COL_DELETE


func _target_camera_x_sub() -> int:
	return selected_column * COLUMN_PITCH * SUBPIXEL_SCALE


func _card_top_y() -> int:
	return CARD_Y_CLASSIC if view_size.y <= 224 else CARD_Y_WIDE


func _init_selections() -> void:
	_col_char_index.clear()
	var default_idx := 0
	var default_id := CharacterCatalog.default_character_id(_character_source)
	for i in _characters.size():
		if str(_characters[i].get("id", "")) == default_id:
			default_idx = i
			break
	for _c in COLUMN_COUNT:
		_col_char_index.append(default_idx)

	_slot_zone_selection.clear()
	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		_init_slot_zone(slot)


func _init_slot_zone(slot: int) -> void:
	var data := SaveStore.get_slot(slot)
	if not bool(data.get("occupied", false)):
		_slot_zone_selection.erase(slot)
		return
	var saved_zone_idx := _zone_index_by_id(str(data.get("zone_id", "")))
	var bounds := _slot_zone_bounds(data)
	if saved_zone_idx < 0:
		saved_zone_idx = bounds.x
	_slot_zone_selection[slot] = clampi(saved_zone_idx, bounds.x, bounds.y)


func _slot_zone_bounds(data: Dictionary) -> Vector2i:
	var total := ActCatalog.ZONES.size()
	if total <= 0:
		return Vector2i(0, 0)
	var char_id := str(data.get("character_id", CharacterCatalog.ID_SONIC))
	var min_z := 0 if char_id == CharacterCatalog.ID_SONIC else mini(1, total - 1)
	var max_z := total - 1
	if not bool(data.get("game_complete", false)):
		max_z = clampi(int(data.get("max_zone_index", min_z)), min_z, total - 1)
	return Vector2i(min_z, max_z)


func _zone_index_by_id(zone_id: String) -> int:
	if zone_id == "":
		return -1
	for i in ActCatalog.ZONES.size():
		if str(ActCatalog.ZONES[i].get("id", "")) == zone_id:
			return i
	return -1


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_cards.clear()
	_background = null
	_row_root = null
	_selection_frame = null
	_chrome = null
	_header = null
	_input_hints = null
	_touch_view = null
	_fade_rect = null


func _build_nodes() -> void:
	_assets = DataSelectAssets.new()
	_assets.load_all()
	for p in _assets.missing_assets:
		missing_assets.append(p)

	_background = MenuBackground.new()
	_background.name = "Background"
	_background.auto_step = false
	add_child(_background)
	_background.setup(view_size)
	for p in _background.missing_assets:
		if not missing_assets.has(p):
			missing_assets.append(p)

	_row_root = Node2D.new()
	_row_root.name = "CarouselRow"
	add_child(_row_root)

	_cards.clear()
	for col in COLUMN_COUNT:
		var card = DataSelectCard.new()
		card.name = "Column_%d" % col
		_row_root.add_child(card)
		card.setup(col, _assets)
		_cards.append(card)

	_selection_frame = _SelectionFrame.new()
	_selection_frame.name = "SelectionFrame"
	_selection_frame.frame_size = SELECTION_SIZE
	_selection_frame.frame_color = COLOR_SELECTION_GOLD
	add_child(_selection_frame)

	_header = MenuHeader.new()
	_header.name = "Header"
	add_child(_header)
	_header.setup(DataSelectAssets.HEADER_PATH, view_size)
	for p in _header.missing_assets:
		if not missing_assets.has(p):
			missing_assets.append(p)

	_chrome = DataSelectChrome.new()
	_chrome.name = "Chrome"
	add_child(_chrome)
	_chrome.setup(_assets)

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)

	_touch_view = DataSelectTouchView.new()
	_touch_view.name = "TouchView"
	_touch_view.visible = false
	add_child(_touch_view)
	_touch_view.setup(_assets)
	_touch_view.row_tapped.connect(_on_touch_row)
	_touch_view.arrow_tapped.connect(_on_touch_arrow)
	_touch_view.play_tapped.connect(_on_touch_play_tapped)
	_touch_view.play_activated.connect(_on_touch_play)
	_touch_view.delete_tapped.connect(_on_touch_delete_tapped)
	_touch_view.delete_activated.connect(_on_touch_delete)
	_touch_view.back_tapped.connect(func() -> void: MenuAudio.back())
	_touch_view.back_activated.connect(_go_back_to_main_menu)
	_touch_view.answer_tapped.connect(_on_touch_answer_tapped)
	_touch_view.answer_activated.connect(_on_touch_answer)
	_touch_view.cursor_moved.connect(func() -> void: MenuAudio.cursor())

	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(view_size)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	add_child(_fade_rect)


## Ranura o NO SAVE que la vista táctil enseña elegida: ella no tiene DELETE.
func _touch_column() -> int:
	if selected_column <= COL_LAST_SLOT:
		return selected_column
	return clampi(SaveStore.last_slot, COL_FIRST_SLOT, COL_LAST_SLOT)


## Antes de actuar desde la vista táctil: sin columna DELETE ni modo borrado.
func _adopt_touch_selection() -> void:
	selected_column = _touch_column()
	if phase == Phase.DELETE_SELECT:
		phase = Phase.BROWSE


func _on_touch_row(column: int) -> void:
	_adopt_touch_selection()
	if column == selected_column:
		return
	selected_column = column
	_refresh_all()
	MenuAudio.cursor()


func _on_touch_arrow(delta: int) -> void:
	_adopt_touch_selection()
	_change_vertical(delta)


func _on_touch_play_tapped() -> void:
	_adopt_touch_selection()
	_refresh_all()
	var occupied := bool(SaveStore.get_slot(selected_column).get("occupied", false))
	if selected_column == COL_NO_SAVE or occupied:
		MenuAudio.start_game()
	else:
		MenuAudio.new_game()


func _on_touch_play() -> void:
	_activate_selected(false)


func _on_touch_delete_tapped() -> void:
	_adopt_touch_selection()
	_refresh_all()
	MenuAudio.accept()


func _on_touch_delete() -> void:
	confirm_slot = selected_column
	confirm_choice = 0
	phase = Phase.DELETE_CONFIRM
	_refresh_all()


func _on_touch_answer_tapped(yes: bool) -> void:
	if yes:
		MenuAudio.erase_slot()
	else:
		MenuAudio.back()


func _on_touch_answer(yes: bool) -> void:
	_execute_confirm_choice(1 if yes else 0, false, Phase.BROWSE)


## Lo que la vista táctil enseña, ya decidido.
func _touch_state(confirm_title: String, confirm_hint: String) -> Dictionary:
	var column := _touch_column()
	var rows: Array[Dictionary] = []
	for col in range(COL_NO_SAVE, COL_LAST_SLOT + 1):
		rows.append(_build_card_state(col, false))
	var data := rows[column]
	var occupied := bool(data.get("occupied", false))
	var several := _characters.size() > 1
	var can_prev := several
	var can_next := several
	var arrows := several
	if occupied:
		can_prev = bool(data["can_zone_up"])
		can_next = bool(data["can_zone_down"])
		arrows = can_prev or can_next
	return {
		"rows": rows,
		"selected": column,
		"can_play": occupied or bool(data.get("char_ready", false)),
		"can_delete": occupied,
		"arrows": arrows,
		"can_prev": can_prev,
		"can_next": can_next,
		"confirm": phase == Phase.DELETE_CONFIRM,
		"confirm_yes": confirm_choice == 1,
		"confirm_title": confirm_title,
		"confirm_hint": confirm_hint,
	}


func _push_touch_state() -> void:
	var zone_name := ""
	if phase == Phase.DELETE_CONFIRM:
		zone_name = _confirm_zone_name()
	_touch_view.show_state(_touch_state("DELETE SLOT %d" % confirm_slot, zone_name))


## Nombre de la zona guardada en la ranura que se pregunta borrar.
func _confirm_zone_name() -> String:
	var zone := _zone_index_by_id(str(SaveStore.get_slot(confirm_slot).get("zone_id", "")))
	return str(ActCatalog.ZONES[zone].get("nombre", "")) if zone >= 0 else ""


func _apply_layout() -> void:
	if not _setup_done:
		return
	_safe = ScreenMode.safe_rect(view_size)
	if _header != null:
		_header.layout(view_size)
	if _input_hints != null:
		_input_hints.layout(view_size, _header.rect() if _header != null else Rect2())
	if _fade_rect != null:
		_fade_rect.size = Vector2(view_size)
	if _touch_view != null:
		var header_end := _header.bottom_y() if _header != null else MenuHeader.TOP_Y + MenuHeader.DEFAULT_HEIGHT
		_touch_view.set_layout(view_size, header_end)
	var card_y := _card_top_y()
	for col in _cards.size():
		_cards[col].position = Vector2(col * COLUMN_PITCH, card_y)
	if _selection_frame != null:
		@warning_ignore("integer_division")
		var center_offset_x := int((view_size.x - DataSelectCard.CARD_W) / 2)
		_selection_frame.position = Vector2(center_offset_x, card_y) + SELECTION_OFFSET
	_position_row()


func _position_row() -> void:
	if _row_root == null:
		return
	@warning_ignore("integer_division")
	var center_offset_x := int((view_size.x - DataSelectCard.CARD_W) / 2)
	var cam_px := roundi(float(_camera_x_sub) / float(SUBPIXEL_SCALE))
	_row_root.position = Vector2(center_offset_x - cam_px, 0)


func _step_camera_scroll() -> void:
	var target := _target_camera_x_sub()
	var diff := target - _camera_x_sub
	if diff == 0:
		return
	if absi(diff) <= SCROLL_MIN_STEP_SUB:
		_camera_x_sub = target
		return
	@warning_ignore("integer_division")
	var delta := diff / SCROLL_DIVISOR
	if delta > 0:
		delta = clampi(delta, SCROLL_MIN_STEP_SUB, SCROLL_MAX_SPEED_SUB)
	else:
		delta = clampi(delta, -SCROLL_MAX_SPEED_SUB, -SCROLL_MIN_STEP_SUB)
	if absi(delta) >= absi(diff):
		_camera_x_sub = target
	else:
		_camera_x_sub += delta


func _refresh_all() -> void:
	if not _setup_done:
		return
	var delete_mode := (phase == Phase.DELETE_SELECT or phase == Phase.DELETE_CONFIRM)
	if _selection_frame != null:
		_selection_frame.frame_color = COLOR_SELECTION_DELETE if delete_mode else COLOR_SELECTION_GOLD
	var slot_summary: Array[Dictionary] = []

	for col in COLUMN_COUNT:
		var card = _cards[col]
		var state := _build_card_state(col, delete_mode)
		card.configure(state)
		if col >= COL_FIRST_SLOT and col <= COL_LAST_SLOT:
			slot_summary.append({
				"occupied": bool(state.get("occupied", false)),
				"game_complete": bool(state.get("game_complete", false)),
			})

	var confirm_zone_name := ""
	if phase == Phase.DELETE_CONFIRM and confirm_slot >= 1 and confirm_slot <= SaveStore.SLOT_COUNT:
		confirm_zone_name = _confirm_zone_name()

	_chrome.update_state({
		"view_size": view_size,
		"safe_rect": ScreenMode.safe_rect(view_size),
		"card_center_y": _card_top_y() + int(DataSelectCard.CARD_H / 2),
		"selected_col": selected_column,
		"min_col": _min_allowed_column(),
		"max_col": _max_allowed_column(),
		"delete_mode": delete_mode,
		"confirm_open": phase == Phase.DELETE_CONFIRM,
		"confirm_choice": confirm_choice,
		"confirm_slot": confirm_slot,
		"confirm_zone_name": confirm_zone_name,
		"slots": slot_summary,
	})
	_position_row()
	if _touch_view != null and _touch_view.visible:
		_push_touch_state()


func _build_card_state(col: int, delete_mode: bool) -> Dictionary:
	var is_sel := (col == selected_column)
	if col == COL_NO_SAVE:
		var ch := selected_character_for_column(col)
		return {
			"kind": DataSelectCard.Kind.NO_SAVE,
			"selected": is_sel,
			"delete_mode": delete_mode,
			"hide_label": delete_mode and is_sel,
			"column_label": DataSelectCard.LABEL_NO_SAVE,
			"portrait_path": str(ch.get("retrato", "")),
			"character_name": str(ch.get("nombre", "")),
			"char_ready": bool(ch.get("listo", false)),
		}
	if col == COL_DELETE:
		return {
			"kind": DataSelectCard.Kind.DELETE,
			"selected": is_sel,
			"delete_mode": delete_mode,
			"hide_label": delete_mode and is_sel,
			"column_label": DataSelectCard.LABEL_DELETE,
		}

	var data := SaveStore.get_slot(col)
	var occupied := bool(data.get("occupied", false))
	if not occupied:
		var ch := selected_character_for_column(col)
		return {
			"kind": DataSelectCard.Kind.SLOT_EMPTY,
			"occupied": false,
			"selected": is_sel,
			"delete_mode": delete_mode,
			"hide_label": delete_mode and is_sel,
			"column_label": "SLOT %d" % col,
			"portrait_path": str(ch.get("retrato", "")),
			"character_name": str(ch.get("nombre", "")),
			"char_ready": bool(ch.get("listo", false)),
		}

	var char_id := str(data.get("character_id", CharacterCatalog.ID_SONIC))
	var ch_data := CharacterCatalog.find_character(char_id, _character_source)
	var bounds := _slot_zone_bounds(data)
	var sel_zone := clampi(int(_slot_zone_selection.get(col, bounds.x)), bounds.x, bounds.y)
	_slot_zone_selection[col] = sel_zone
	var zone_dict: Dictionary = ActCatalog.ZONES[sel_zone] if sel_zone < ActCatalog.ZONES.size() else {}
	var saved_zone_idx := _zone_index_by_id(str(data.get("zone_id", "")))
	var acts: Array = zone_dict.get("actos", []) if typeof(zone_dict.get("actos", [])) == TYPE_ARRAY else []
	var act_idx := 0
	if sel_zone == saved_zone_idx:
		act_idx = clampi(int(data.get("act_index", 0)), 0, maxi(acts.size() - 1, 0))
	var act_badge := "ACT 1"
	if act_idx < acts.size() and typeof(acts[act_idx]) == TYPE_DICTIONARY:
		act_badge = str((acts[act_idx] as Dictionary).get("nombre", "ACT 1"))

	return {
		"kind": DataSelectCard.Kind.SLOT_OCCUPIED,
		"occupied": true,
		"game_complete": bool(data.get("game_complete", false)),
		"selected": is_sel,
		"delete_mode": delete_mode,
		"hide_label": delete_mode and is_sel,
		"column_label": "SLOT %d" % col,
		"zone_name": str(zone_dict.get("nombre", "")),
		"zone_thumb_path": str(zone_dict.get("miniatura", "")),
		"act_badge": act_badge,
		"can_zone_up": sel_zone > bounds.x,
		"can_zone_down": sel_zone < bounds.y,
		"portrait_path": str(ch_data.get("retrato", "")),
		"emeralds": data.get("emeralds", []),
		"lives": int(data.get("lives", SaveStore.DEFAULT_LIVES)),
	}


func _handle_confirm_input(event: InputEvent) -> bool:
	if UiInput.is_left(event) or UiInput.is_right(event) or UiInput.is_up(event) or UiInput.is_down(event):
		confirm_choice = 1 - confirm_choice
		_refresh_all()
		MenuAudio.delete_move()
		return true
	if UiInput.is_back(event):
		MenuAudio.back()
		# La vista táctil no tiene modo borrado.
		phase = Phase.BROWSE if _touch_view.visible else Phase.DELETE_SELECT
		confirm_choice = 0
		confirm_slot = 0
		_refresh_all()
		return true
	if UiInput.is_accept(event):
		_execute_confirm_choice(confirm_choice)
		return true
	return false


## cue false: el sonido ya salió al tocar. after: fase en la que se queda.
func _execute_confirm_choice(choice: int, cue := true, after := Phase.DELETE_SELECT) -> void:
	if choice == 1 and confirm_slot >= 1 and confirm_slot <= SaveStore.SLOT_COUNT:
		SaveStore.delete(confirm_slot)
		_slot_zone_selection.erase(confirm_slot)
		if cue:
			MenuAudio.erase_slot()
	elif cue:
		MenuAudio.accept()
	confirm_choice = 0
	confirm_slot = 0
	phase = after
	_refresh_all()


func _handle_pointer_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			return _on_pointer_down(mb.position, MOUSE_POINTER_ID)
		return _on_pointer_up(mb.position, MOUSE_POINTER_ID)

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging and _drag_pointer_id == MOUSE_POINTER_ID:
			return _on_pointer_move(mm.position, MOUSE_POINTER_ID)

	return false


func _on_pointer_down(pos: Vector2, pointer_id: int) -> bool:
	if phase == Phase.DELETE_CONFIRM:
		if _chrome.button_no_rect().has_point(pos):
			_execute_confirm_choice(0)
			return true
		if _chrome.button_yes_rect().has_point(pos):
			_execute_confirm_choice(1)
			return true
		return false

	var ind_col: int = _chrome.indicator_hit_column(pos)
	if ind_col >= 0:
		if ind_col >= _min_allowed_column() and ind_col <= _max_allowed_column():
			_set_column(ind_col)
		return true

	if _chrome.left_arrow_hit_rect().has_point(pos):
		_move_column(-1)
		return true
	if _chrome.right_arrow_hit_rect().has_point(pos):
		_move_column(1)
		return true

	if not _dragging:
		_dragging = true
		_drag_moved = false
		_drag_pointer_id = pointer_id
		_drag_start_x = pos.x
		_drag_start_cam_sub = _camera_x_sub
		return true
	return false


func _on_pointer_move(pos: Vector2, pointer_id: int) -> bool:
	if not _dragging or pointer_id != _drag_pointer_id:
		return false
	var dx := pos.x - _drag_start_x
	if absf(dx) >= DRAG_THRESHOLD_PX:
		_drag_moved = true
	if _drag_moved:
		var min_sub := _min_allowed_column() * COLUMN_PITCH * SUBPIXEL_SCALE
		var max_sub := _max_allowed_column() * COLUMN_PITCH * SUBPIXEL_SCALE
		var raw_sub := _drag_start_cam_sub - roundi(dx * float(SUBPIXEL_SCALE))
		_camera_x_sub = clampi(raw_sub, min_sub, max_sub)
		_position_row()
	return true


func _on_pointer_up(pos: Vector2, pointer_id: int) -> bool:
	if not _dragging or pointer_id != _drag_pointer_id:
		return false
	var was_drag := _drag_moved
	_dragging = false
	_drag_moved = false

	if was_drag:
		var min_col := _min_allowed_column()
		var max_col := _max_allowed_column()
		var raw_col := roundi((float(_camera_x_sub) / float(SUBPIXEL_SCALE)) / float(COLUMN_PITCH))
		_set_column(clampi(raw_col, min_col, max_col))
		return true

	return _handle_tap(pos)


func _handle_tap(pos: Vector2) -> bool:
	if phase == Phase.BROWSE:
		if zone_arrow_up_screen_rect(selected_column).has_point(pos):
			_change_vertical(-1)
			return true
		if zone_arrow_down_screen_rect(selected_column).has_point(pos):
			_change_vertical(1)
			return true
		if char_arrow_left_screen_rect(selected_column).has_point(pos):
			_cycle_character(-1)
			return true
		if char_arrow_right_screen_rect(selected_column).has_point(pos):
			_cycle_character(1)
			return true

	var min_col := _min_allowed_column()
	var max_col := _max_allowed_column()
	for col in COLUMN_COUNT:
		if card_screen_rect(col).has_point(pos):
			if col < min_col or col > max_col:
				return true
			if col == selected_column:
				return _activate_selected()
			_set_column(col)
			return true
	return false


func _move_column(delta: int) -> void:
	var min_col := _min_allowed_column()
	var max_col := _max_allowed_column()
	var next_col := clampi(selected_column + delta, min_col, max_col)
	if next_col == selected_column:
		return
	_set_column(next_col)


## Cambio de columna pedido por el jugador. Refresca aunque no cambie (encaja la
## fila tras un arrastre), pero solo suena si cambia.
func _set_column(col: int) -> void:
	var moved := col != selected_column
	selected_column = col
	_refresh_all()
	if not moved:
		return
	if phase == Phase.DELETE_SELECT:
		MenuAudio.delete_move()
	else:
		MenuAudio.accept()


func _change_vertical(delta: int) -> void:
	if selected_column == COL_DELETE:
		return
	if selected_column == COL_NO_SAVE:
		_cycle_character(delta)
		return
	var data := SaveStore.get_slot(selected_column)
	if not bool(data.get("occupied", false)):
		_cycle_character(delta)
		return
	var bounds := _slot_zone_bounds(data)
	var cur := clampi(int(_slot_zone_selection.get(selected_column, bounds.x)), bounds.x, bounds.y)
	var nxt := clampi(cur + delta, bounds.x, bounds.y)
	if nxt != cur:
		_slot_zone_selection[selected_column] = nxt
		_refresh_all()
		MenuAudio.pick()


func _cycle_character(delta: int) -> void:
	if _characters.size() <= 1:
		return
	if selected_column == COL_DELETE:
		return
	if selected_column >= COL_FIRST_SLOT and selected_column <= COL_LAST_SLOT:
		var data := SaveStore.get_slot(selected_column)
		if bool(data.get("occupied", false)):
			return
	_col_char_index[selected_column] = posmod(_col_char_index[selected_column] + delta, _characters.size())
	_refresh_all()
	MenuAudio.pick()


## cue false: el sonido ya salió al tocar.
func _activate_selected(cue := true) -> bool:
	if phase == Phase.DELETE_SELECT:
		if selected_column < COL_FIRST_SLOT or selected_column > COL_LAST_SLOT:
			return false
		var data := SaveStore.get_slot(selected_column)
		if not bool(data.get("occupied", false)):
			return false
		confirm_slot = selected_column
		confirm_choice = 0 # foco inicial siempre en NO
		phase = Phase.DELETE_CONFIRM
		_refresh_all()
		MenuAudio.accept()
		return true

	if selected_column == COL_DELETE:
		phase = Phase.DELETE_SELECT
		var target_col := clampi(SaveStore.last_slot, COL_FIRST_SLOT, COL_LAST_SLOT)
		if not bool(SaveStore.get_slot(target_col).get("occupied", false)):
			var found := _first_occupied_column()
			if found >= COL_FIRST_SLOT:
				target_col = found
		selected_column = target_col
		_refresh_all()
		MenuAudio.eraser()
		return true

	if selected_column == COL_NO_SAVE:
		var ch := selected_character_for_column(COL_NO_SAVE)
		var char_id := str(ch.get("id", ""))
		if not CharacterCatalog.is_ready(char_id, _character_source):
			return false
		if not SaveStore.new_game(SaveStore.NO_SAVE, char_id):
			return false
		return _begin_fade_to_session(SaveStore.NO_SAVE, char_id, false, cue)

	var slot_num := selected_column
	var slot_data := SaveStore.get_slot(slot_num)
	if bool(slot_data.get("occupied", false)):
		if not SaveStore.start_session(slot_num):
			return false
		var bounds := _slot_zone_bounds(slot_data)
		var sel_zone := clampi(int(_slot_zone_selection.get(slot_num, bounds.x)), bounds.x, bounds.y)
		if sel_zone >= 0 and sel_zone < ActCatalog.ZONES.size():
			var chosen_zone_id := str(ActCatalog.ZONES[sel_zone].get("id", ""))
			var saved_zone_id := str(slot_data.get("zone_id", ""))
			var chosen_act := int(slot_data.get("act_index", 0)) if chosen_zone_id == saved_zone_id else 0
			SaveStore.update_progress({"zone_id": chosen_zone_id, "act_index": chosen_act})
		var char_id := str(slot_data.get("character_id", CharacterCatalog.default_character_id(_character_source)))
		return _begin_fade_to_session(slot_num, char_id, false, cue)

	var new_ch := selected_character_for_column(slot_num)
	var new_char_id := str(new_ch.get("id", ""))
	if not CharacterCatalog.is_ready(new_char_id, _character_source):
		return false
	if not SaveStore.new_game(slot_num, new_char_id):
		return false
	_init_slot_zone(slot_num)
	return _begin_fade_to_session(slot_num, new_char_id, true, cue)


func _first_occupied_column() -> int:
	for col in range(COL_FIRST_SLOT, COL_LAST_SLOT + 1):
		if bool(SaveStore.get_slot(col).get("occupied", false)):
			return col
	return -1


func _begin_fade_to_session(slot: int, character_id: String, is_new: bool, cue: bool) -> bool:
	var target := SaveStore.start_scene(slot)
	if target == "":
		return false
	MenuRoutes.set_selected_character(character_id)
	pending_slot = slot
	pending_scene_path = target
	pending_character_id = character_id
	phase = Phase.FADE_OUT
	fade_tick = 0
	_apply_fade_visuals()
	if cue and is_new:
		MenuAudio.new_game()
	elif cue:
		MenuAudio.start_game()
	return true


func _finish_fade_out() -> void:
	var target := pending_scene_path
	if target == "":
		return
	MenuAudio.stop_music()
	MenuRoutes.register_act_launch(target, pending_character_id)
	if is_inside_tree():
		DebugLevelReturn.arm_for_level(get_tree())
	session_launched.emit(pending_slot, target, pending_character_id)
	scene_requested.emit(target)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(target)


func _go_back_to_main_menu() -> void:
	DebugLevelReturn.disarm()
	MenuRoutes.request_main_menu_row(MainMenuScreen.ROW_ID_START)
	scene_requested.emit(main_menu_scene_path)
	if auto_change_scene and main_menu_scene_path != "" and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(main_menu_scene_path)


func _apply_fade_visuals() -> void:
	if _fade_rect == null:
		return
	if phase == Phase.FADE_OUT:
		var alpha := clampf(float(fade_tick) / float(FADE_OUT_TICKS), 0.0, 1.0)
		_fade_rect.visible = true
		_fade_rect.color = Color(1.0, 1.0, 1.0, alpha)
	else:
		_fade_rect.visible = false
		_fade_rect.color = Color(1.0, 1.0, 1.0, 0.0)


func _sync_controls_and_hints() -> void:
	var touch_shown := TouchAvailability.use_touch_view()
	_view_state = TouchAvailability.view_state()
	if _touch_view != null:
		_touch_view.show_cursor = TouchAvailability.show_cursor()
	if _touch_view != null and touch_shown != _touch_view.visible:
		_touch_view.set_active(touch_shown)
		_row_root.visible = not touch_shown
		_selection_frame.visible = not touch_shown
		_chrome.visible = not touch_shown
		_dragging = false
		if touch_shown:
			# Con la elegida a la vista, sin recorrido desde donde quedó.
			_push_touch_state()
			_touch_view.snap_to_selection()
		else:
			_refresh_all()
			snap_camera()
	if _input_hints != null:
		_input_hints.visible = (not _is_mobile) and (not touch_shown)
		if _input_hints.visible:
			_input_hints.layout(view_size, _header.rect() if _header != null else Rect2())
