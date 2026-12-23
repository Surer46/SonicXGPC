class_name MainMenuScreen
extends Node2D
## Pantalla de menú principal (A85).
##
## Fondo común (MenuBackground), encabezado MAIN MENU centrado arriba (MenuHeader),
## filas como lista de datos centradas en vertical entre el título y las ayudas,
## ayudas en PC (UiInputHints) y, con la pantalla táctil en uso, el carrusel de
## medallones (MainMenuTouchView) en lugar de las filas.

signal scene_requested(scene_path: String)
signal quit_requested

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const ROW_STEP_Y := 24
const MIN_ROW_STEP_Y := 14
const HEADER_GAP_Y := 8
const BOTTOM_GAP_Y := 4
const MENU_TEXT_X_WIDE := 163
const MENU_LINE_OFFSET := Vector2i(-4, 7)
const MENU_CURSOR_OFFSET := Vector2i(-22, 1)
const LOCKED_GAP := 8
const HIT_LEFT_PAD := 24
const HIT_RIGHT_PAD := 4
const HIT_TOP_PAD := 4
const HIT_HEIGHT := 16

const ROW_ID_CONTINUE := "continue"
const ROW_ID_START := "start_game"
const ROW_ID_TIME_ATTACK := "time_attack"
const ROW_ID_ACT_SELECT := "act_select"
const ROW_ID_SOUND_TEST := "sound_test"
const ROW_ID_OPTIONS := "options"
const ROW_ID_QUIT := "quit"

const LABEL_LOCKED := "LOCKED"

const ROW_DEFS := [
	{"id": ROW_ID_CONTINUE, "label": "CONTINUE"},
	{"id": ROW_ID_START, "label": "START GAME"},
	{"id": ROW_ID_TIME_ATTACK, "label": "TIME ATTACK"},
	{"id": ROW_ID_ACT_SELECT, "label": "ACT SELECT"},
	{"id": ROW_ID_SOUND_TEST, "label": "SOUND TEST"},
	{"id": ROW_ID_OPTIONS, "label": "OPTIONS"},
	{"id": ROW_ID_QUIT, "label": "EXIT"},
]

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			if _background != null:
				_background.view_size = value
			_apply_layout()

var auto_step: bool = true
var auto_change_scene: bool = true
var auto_quit: bool = true

var title_scene_path: String = MenuRoutes.TITLE_SCENE
var continue_scene_path: String = ""
var start_game_scene_path: String = MenuRoutes.DATA_SELECT_SCENE
var time_attack_scene_path: String = MenuRoutes.TIME_ATTACK_SCENE:
	set(value):
		time_attack_scene_path = value
		if _setup_done:
			refresh_rows()
var act_select_scene_path: String = MenuRoutes.ACT_SELECT_SCENE:
	set(value):
		act_select_scene_path = value
		if _setup_done:
			refresh_rows()
var sound_test_scene_path: String = MenuRoutes.SOUND_TEST_SCENE
var options_scene_path: String = MenuRoutes.OPTIONS_SCENE

var selected_index: int = 0
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false

var _background: MenuBackground = null
var _rows_root: Node2D = null
var _cursor_sprite: Sprite2D = null
var _header: MenuHeader = null
var _input_hints: UiInputHints = null
var _touch_view: MainMenuTouchView = null
## TouchAvailability.view_state() con el que está montada la pantalla.
var _view_state: Array = []

var _line_tex: Texture2D = null
var _line_selected_tex: Texture2D = null
var _row_nodes: Array[Dictionary] = []
var _visible_rows: Array[Dictionary] = []
var _row_step_y: int = ROW_STEP_Y
## Área segura con la que está dispuesta la pantalla.
var _safe := Rect2i()


func _ready() -> void:
	if not _setup_done:
		var s := UserSettings.active()
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size, null, s)
		ScreenMode.apply_display(get_window(), size, s.fullscreen, s.scaling, _is_mobile)


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	_p_settings: UserSettings = null
) -> void:
	DebugLevelReturn.disarm()
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	selected_index = 0
	TouchAvailability.forget_buttons()
	missing_assets.clear()

	_clear_children()
	_build_nodes()

	_setup_done = true
	refresh_rows()

	var target_row := MenuRoutes.consume_main_menu_row()
	if target_row != "":
		for i in _visible_rows.size():
			if str(_visible_rows[i]["id"]) == target_row:
				selected_index = i
				break

	_apply_layout()
	_apply_selection_visuals()
	_sync_controls_and_hints()
	# La fila de vuelta se elige después de crear la vista.
	_push_touch_options()
	MenuAudio.enter()


func _physics_process(_delta: float) -> void:
	ScenePreloader.advance()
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
	if TouchAvailability.view_state() != _view_state:
		_sync_controls_and_hints()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false

	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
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

	if _touch_view.visible and TouchAvailability.is_touch_forced():
		return _touch_view.handle_pad(event)

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _touch_view.visible:
			return _try_pointer_row(mb.position)
		return false

	if UiInput.is_up(event):
		_move_selection(-1)
		return true
	if UiInput.is_down(event):
		_move_selection(1)
		return true
	if UiInput.is_back(event):
		_go_back()
		return true
	if UiInput.is_accept(event):
		return _activate_selected()
	return false


func refresh_rows() -> void:
	var prev_id := selected_row_id()
	_visible_rows.clear()
	for row in _row_nodes:
		var id := str(row["id"])
		var show := _is_row_visible(id)
		var locked := _is_row_locked(id)
		row["locked"] = locked
		var text_node: UiText = row["text"]
		var line_node: Sprite2D = row["line"]
		var locked_node: UiText = row["locked_text"]
		text_node.visible = show
		line_node.visible = show
		locked_node.visible = show and locked
		if show:
			_visible_rows.append(row)

	selected_index = 0
	if prev_id != "":
		for i in _visible_rows.size():
			if str(_visible_rows[i]["id"]) == prev_id:
				selected_index = i
				break
	if _setup_done:
		_apply_layout()
		_apply_selection_visuals()
		_push_touch_options()


func is_mobile() -> bool:
	return _is_mobile


func background() -> MenuBackground:
	return _background


func header() -> MenuHeader:
	return _header


func header_sprite() -> Sprite2D:
	return _header


func cursor_sprite() -> Sprite2D:
	return _cursor_sprite


func input_hints() -> UiInputHints:
	return _input_hints


func touch_view() -> MainMenuTouchView:
	return _touch_view


func visible_row_ids() -> Array[String]:
	var ids: Array[String] = []
	for row in _visible_rows:
		ids.append(str(row["id"]))
	return ids


func selected_row_id() -> String:
	if selected_index < 0 or selected_index >= _visible_rows.size():
		return ""
	return str(_visible_rows[selected_index]["id"])


func is_row_locked(row_id: String) -> bool:
	for row in _visible_rows:
		if str(row["id"]) == row_id:
			return bool(row["locked"])
	return _is_row_locked(row_id)


func row_text_node(row_id: String) -> UiText:
	for row in _row_nodes:
		if str(row["id"]) == row_id:
			return row["text"] as UiText
	return null


func row_locked_node(row_id: String) -> UiText:
	for row in _row_nodes:
		if str(row["id"]) == row_id:
			return row["locked_text"] as UiText
	return null


func row_hit_rect(visible_index: int) -> Rect2:
	if visible_index < 0 or visible_index >= _visible_rows.size():
		return Rect2()
	var row: Dictionary = _visible_rows[visible_index]
	var text_node: UiText = row["text"]
	var line_sprite: Sprite2D = row["line"]
	var line_w := int(line_sprite.texture.get_width()) if line_sprite.texture != null else 126
	var left := line_sprite.position.x - HIT_LEFT_PAD
	var width := line_w + HIT_LEFT_PAD + HIT_RIGHT_PAD
	var hit_h := mini(HIT_HEIGHT, _row_step_y)
	var top := text_node.position.y - mini(HIT_TOP_PAD, maxi(0, hit_h - (UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)))
	return Rect2(left, top, width, hit_h)


func all_visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _touch_view != null and _touch_view.visible:
		out.assign(_touch_view.occupied_rects())
		if _header != null and _header.rect().size != Vector2.ZERO:
			out.append(_header.rect())
		return out
	for row in _visible_rows:
		var tr := _text_rect(row["text"] as UiText)
		var line_sp := row["line"] as Sprite2D
		var combined := tr
		if line_sp != null and line_sp.visible and line_sp.texture != null:
			var lr := Rect2(line_sp.position, line_sp.texture.get_size())
			combined = combined.merge(lr) if combined.size != Vector2.ZERO else lr
		if combined.size != Vector2.ZERO:
			out.append(combined)
		var lock_r := _text_rect(row["locked_text"] as UiText)
		if lock_r.size != Vector2.ZERO:
			out.append(lock_r)
	if _cursor_sprite != null and _cursor_sprite.visible and _cursor_sprite.texture != null:
		out.append(Rect2(_cursor_sprite.position, _cursor_sprite.texture.get_size()))
	var hr := _header.rect() if _header != null else Rect2()
	if hr.size != Vector2.ZERO:
		out.append(hr)
	if _input_hints != null and _input_hints.visible:
		for r in _input_hints.visible_rects():
			out.append(r)
	return out


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_row_nodes.clear()
	_visible_rows.clear()
	_background = null
	_rows_root = null
	_cursor_sprite = null
	_header = null
	_input_hints = null
	_touch_view = null


func _build_nodes() -> void:
	_background = MenuBackground.new()
	_background.name = "Background"
	_background.auto_step = false
	add_child(_background)
	_background.setup(view_size)
	for path in _background.missing_assets:
		missing_assets.append(path)

	_rows_root = Node2D.new()
	_rows_root.name = "Rows"
	add_child(_rows_root)

	_line_tex = _load_texture(UiStyle.LINE_PATH)
	_line_selected_tex = _load_texture(UiStyle.LINE_SELECTED_PATH)
	_cursor_sprite = _make_sprite(_rows_root, "Cursor", _load_texture(UiStyle.CURSOR_PATH))

	for i in ROW_DEFS.size():
		var def: Dictionary = ROW_DEFS[i]
		var id := str(def["id"])
		var line := _make_sprite(_rows_root, "Line_%s" % id, _line_tex)
		var label := UiText.new()
		label.name = "Row_%s" % id
		label.text = str(def["label"])
		label.align = UiText.Align.LEFT
		_rows_root.add_child(label)

		var locked_text := UiText.new()
		locked_text.name = "Locked_%s" % id
		locked_text.text = LABEL_LOCKED
		locked_text.disabled = true
		locked_text.align = UiText.Align.LEFT
		locked_text.visible = false
		_rows_root.add_child(locked_text)

		_row_nodes.append({
			"id": id,
			"text": label,
			"line": line,
			"locked_text": locked_text,
			"locked": false,
		})

	_header = MenuHeader.new()
	_header.name = "Header"
	add_child(_header)
	_header.setup(UiStyle.MAIN_MENU_HEADER_PATH, view_size)
	for path in _header.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)

	_touch_view = MainMenuTouchView.new()
	_touch_view.name = "TouchView"
	_touch_view.visible = false
	add_child(_touch_view)
	_touch_view.option_focused.connect(_on_touch_focused)
	_touch_view.option_tapped.connect(_on_touch_tapped)
	_touch_view.back_tapped.connect(_cue_back)
	_touch_view.option_activated.connect(_on_touch_activated)
	_touch_view.back_requested.connect(_go_back.bind(false))


func _push_touch_options() -> void:
	if _touch_view == null:
		return
	var options: Array[Dictionary] = []
	for row in _visible_rows:
		var id := str(row["id"])
		var option := {
			"id": id,
			"label": (row["text"] as UiText).text,
			"locked": bool(row["locked"]),
		}
		if id == ROW_ID_CONTINUE:
			option["thumbnail"] = _saved_zone_thumbnail()
		options.append(option)
	_touch_view.set_options(options, selected_index)
	for path in _touch_view.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)


## Miniatura de la zona de la partida que abriría CONTINUE, o "" si no la hay.
func _saved_zone_thumbnail() -> String:
	var zone_id := str(SaveStore.get_slot(SaveStore.last_slot).get("zone_id", ""))
	for zone in ActCatalog.ZONES:
		if str(zone["id"]) == zone_id:
			return str(zone["miniatura"])
	return ""


func _on_touch_focused(index: int) -> void:
	selected_index = index
	_apply_selection_visuals()
	MenuAudio.cursor()


## El sonido sale al tocar; la opción se abre al acabar el parpadeo.
func _on_touch_tapped(index: int) -> void:
	selected_index = index
	_apply_selection_visuals()
	_cue_selected()


func _on_touch_activated(index: int) -> void:
	selected_index = index
	_apply_selection_visuals()
	_activate_selected(false)


func _cue_selected() -> void:
	var row_id := selected_row_id()
	if row_id == ROW_ID_CONTINUE and _continue_enters_level():
		MenuAudio.start_game()
	elif row_id == ROW_ID_CONTINUE or row_id == ROW_ID_QUIT or _row_scene(row_id) != "":
		MenuAudio.accept()


func _row_scene(row_id: String) -> String:
	match row_id:
		ROW_ID_START:
			return start_game_scene_path
		ROW_ID_TIME_ATTACK:
			return time_attack_scene_path
		ROW_ID_ACT_SELECT:
			return act_select_scene_path
		ROW_ID_SOUND_TEST:
			return sound_test_scene_path
		ROW_ID_OPTIONS:
			return options_scene_path
	return ""


## Lo que hará _activate_continue(), sin abrir la sesión todavía.
func _continue_enters_level() -> bool:
	return continue_scene_path != "" or SaveStore.last_slot == SaveStore.NO_SAVE \
			or bool(SaveStore.get_slot(SaveStore.last_slot).get("occupied", false))


func _cue_back() -> void:
	if title_scene_path != "":
		MenuAudio.back()


func _go_back(cue := true) -> void:
	if cue:
		_cue_back()
	_go_to_scene(title_scene_path)


func _is_row_visible(row_id: String) -> bool:
	match row_id:
		ROW_ID_CONTINUE:
			return GameProgress.has_save()
		ROW_ID_SOUND_TEST:
			return GameProgress.is_debug_build()
		_:
			return true


func _is_row_locked(row_id: String) -> bool:
	match row_id:
		ROW_ID_TIME_ATTACK:
			return (not GameProgress.is_time_attack_unlocked()) or (not _scene_exists(time_attack_scene_path))
		ROW_ID_ACT_SELECT:
			return (not GameProgress.is_act_select_unlocked()) or (not _scene_exists(act_select_scene_path))
		_:
			return false


func _scene_exists(path: String) -> bool:
	if path == "":
		return false
	return FileAccess.file_exists(path) or ResourceLoader.exists(path)


func _menu_text_x() -> int:
	@warning_ignore("integer_division")
	var center_dx := (view_size.x - VIEW_WIDE.x) / 2
	return MENU_TEXT_X_WIDE + center_dx


func _bottom_bound_y(rows_left: float, rows_right: float) -> int:
	var bound := _safe.end.y
	if _input_hints != null and _input_hints.visible:
		for r in _input_hints.visible_rects():
			if r.end.x > rows_left and r.position.x < rows_right:
				bound = mini(bound, int(floorf(r.position.y)) - BOTTOM_GAP_Y)
	return bound


func _apply_layout() -> void:
	if not _setup_done:
		return

	_safe = ScreenMode.safe_rect(view_size)
	if _header != null:
		_header.layout(view_size)
	var header_r := _header.rect() if _header != null else Rect2()
	if _input_hints != null:
		_input_hints.layout(view_size, header_r)
	if _touch_view != null:
		var header_end := _header.bottom_y() if _header != null else MenuHeader.TOP_Y + MenuHeader.DEFAULT_HEIGHT
		_touch_view.set_layout(view_size, header_end)

	var count := _visible_rows.size()
	var menu_x := _menu_text_x()
	var line_w := int(_line_tex.get_width()) if _line_tex != null else 126
	var line_h := int(_line_tex.get_height()) if _line_tex != null else 3
	var locked_x := menu_x + MENU_LINE_OFFSET.x + line_w + LOCKED_GAP
	var rows_left := float(menu_x + MENU_CURSOR_OFFSET.x)
	var rows_right := float(menu_x + MENU_LINE_OFFSET.x + line_w)
	var locked_w := UiText.text_width(LABEL_LOCKED)
	for row in _visible_rows:
		if bool(row["locked"]):
			rows_right = maxf(rows_right, float(locked_x + locked_w))

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	var row_h := maxi(text_h, MENU_LINE_OFFSET.y + line_h)
	var header_bottom := _header.bottom_y() if _header != null else MenuHeader.TOP_Y + MenuHeader.DEFAULT_HEIGHT
	var min_top_y := header_bottom + HEADER_GAP_Y
	var bottom_y := _bottom_bound_y(rows_left, rows_right)
	var avail_h := bottom_y - min_top_y

	_row_step_y = ROW_STEP_Y
	if count > 1 and avail_h > row_h:
		@warning_ignore("integer_division")
		var max_step := (avail_h - row_h) / (count - 1)
		_row_step_y = clampi(mini(ROW_STEP_Y, max_step), MIN_ROW_STEP_Y, ROW_STEP_Y)

	var total_h := (count - 1) * _row_step_y + row_h if count > 0 else 0
	@warning_ignore("integer_division")
	var start_y := min_top_y + maxi(0, (avail_h - total_h) / 2)

	for i in count:
		var row: Dictionary = _visible_rows[i]
		var y := start_y + i * _row_step_y
		(row["text"] as UiText).position = Vector2(menu_x, y)
		(row["line"] as Sprite2D).position = Vector2(menu_x + MENU_LINE_OFFSET.x, y + MENU_LINE_OFFSET.y)
		(row["locked_text"] as UiText).position = Vector2(locked_x, y)

	_apply_selection_visuals()


func _apply_selection_visuals() -> void:
	if _visible_rows.is_empty():
		if _cursor_sprite != null:
			_cursor_sprite.visible = false
		return
	selected_index = clampi(selected_index, 0, _visible_rows.size() - 1)
	var selected_row: Dictionary = _visible_rows[selected_index]
	for row in _visible_rows:
		var is_sel := row == selected_row
		var locked := bool(row["locked"])
		var label: UiText = row["text"]
		label.disabled = locked
		label.selected = is_sel and not locked
		(row["line"] as Sprite2D).texture = _line_selected_tex if is_sel else _line_tex
		(row["locked_text"] as UiText).disabled = true
	var sel_text: UiText = selected_row["text"]
	_cursor_sprite.visible = true
	_cursor_sprite.position = Vector2(
		sel_text.position.x + MENU_CURSOR_OFFSET.x,
		sel_text.position.y + MENU_CURSOR_OFFSET.y
	)


func _sync_controls_and_hints() -> void:
	var touch_shown := TouchAvailability.use_touch_view()
	_view_state = TouchAvailability.view_state()
	if _touch_view != null:
		_touch_view.show_cursor = TouchAvailability.show_cursor()
		if touch_shown and not _touch_view.visible:
			# Vuelve con la opción que se eligió con mando o teclado.
			_push_touch_options()
		_touch_view.set_active(touch_shown)
		_rows_root.visible = not touch_shown
	if _input_hints != null:
		_input_hints.visible = (not _is_mobile) and (not touch_shown)
	if _setup_done:
		_apply_layout()


func _move_selection(delta: int) -> void:
	if _visible_rows.size() <= 1:
		return
	selected_index = posmod(selected_index + delta, _visible_rows.size())
	_apply_selection_visuals()
	MenuAudio.cursor()


func _try_pointer_row(pos: Vector2) -> bool:
	for i in _visible_rows.size():
		if row_hit_rect(i).has_point(pos):
			var moved := i != selected_index
			selected_index = i
			_apply_selection_visuals()
			if not bool(_visible_rows[i]["locked"]):
				_activate_selected()
			elif moved:
				MenuAudio.cursor()
			return true
	return false


## cue false: el sonido ya salió al tocar.
func _activate_selected(cue := true) -> bool:
	if _visible_rows.is_empty():
		return false
	var row: Dictionary = _visible_rows[selected_index]
	if bool(row["locked"]):
		return true
	var row_id := str(row["id"])
	match row_id:
		ROW_ID_CONTINUE:
			_activate_continue(cue)
		ROW_ID_START, ROW_ID_TIME_ATTACK, ROW_ID_ACT_SELECT, ROW_ID_OPTIONS:
			_accept_and_go(_row_scene(row_id), cue)
		ROW_ID_SOUND_TEST:
			if not GameProgress.is_debug_build():
				return false
			_accept_and_go(_row_scene(row_id), cue)
		ROW_ID_QUIT:
			if cue:
				MenuAudio.accept()
			quit_requested.emit()
			if auto_quit and is_inside_tree():
				var tree := get_tree()
				if tree != null:
					tree.quit()
		_:
			return false
	return true


func _activate_continue(cue := true) -> void:
	if continue_scene_path != "":
		_enter_level(continue_scene_path, cue)
		return
	if SaveStore.start_session(SaveStore.last_slot):
		var slot_data := SaveStore.get_slot(SaveStore.active_slot)
		var target := SaveStore.start_scene(SaveStore.active_slot)
		var char_id := str(slot_data.get("character_id", ""))
		MenuRoutes.register_act_launch(target, char_id)
		_enter_level(target, cue)
		return
	_accept_and_go(MenuRoutes.DATA_SELECT_SCENE, cue)


## CONTINUE entra sin fundido de pantalla: la música se corta en el acto.
func _enter_level(target: String, cue: bool) -> void:
	if target == "":
		return
	if cue:
		MenuAudio.start_game()
	MenuAudio.stop_music()
	_go_to_scene(target)


func _accept_and_go(target: String, cue: bool) -> void:
	if target == "":
		return
	if cue:
		MenuAudio.accept()
	_go_to_scene(target)


func _go_to_scene(target: String) -> void:
	if target == "":
		return
	if is_inside_tree():
		if not target.begins_with("res://menus/"):
			DebugLevelReturn.arm_for_level(get_tree())
		else:
			DebugLevelReturn.disarm()
	scene_requested.emit(target)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(target)


func _make_sprite(parent: Node, node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = tex
	parent.add_child(sprite)
	return sprite


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("MainMenuScreen: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


static func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)
