class_name TitleScreen
extends Node2D
## Pantalla de título con su menú (A76).
##
## Gestiona fases, aviso inicial, menú, fundido y entrada. Delega el dibujo y
## movimiento del fondo a TitleBackdrop. Determinista por ticks mediante step(),
## sin Tween. Usa únicamente los componentes de port/engine/presentation/ui
## (UiText, UiStyle), ScreenMode y MenuRoutes.

signal scene_requested(scene_path: String)

enum Phase {
	FADE_IN,
	PROMPT,
	MENU,
	FADE_OUT,
}

const VIEW_WIDE := TitleBackdrop.VIEW_WIDE
const VIEW_CLASSIC := TitleBackdrop.VIEW_CLASSIC
const CLASSIC_CENTER_SHIFT_X := TitleBackdrop.CLASSIC_CENTER_SHIFT.x

const FADE_IN_TICKS := 30
const FADE_OUT_TICKS := 25
const BLINK_TICKS := 25

## Posiciones del aviso y del menú en 427x240 y 320x224.
const PROMPT_Y_WIDE := 221
const PROMPT_Y_CLASSIC := 213
const MENU_TEXT_X_WIDE := 163
const MENU_ROW_Y_WIDE := [211, 227]
const MENU_ROW_Y_CLASSIC := [204, 214]
const MENU_LINE_OFFSET := Vector2i(-4, 7)
const MENU_CURSOR_OFFSET := Vector2i(-22, 1)
const MENU_HIT_LEFT_PAD := 24
const MENU_HIT_RIGHT_PAD := 4
const MENU_HIT_TOP_PAD_WIDE := 2
const MENU_HIT_HEIGHT_WIDE := 13
const MENU_HIT_TOP_PAD_CLASSIC := 1
const MENU_HIT_HEIGHT_CLASSIC := 10

const ROW_ID_START := "start_game"
const ROW_ID_OPTIONS := "options"
const ROW_LABEL_START := "START GAME"
const ROW_LABEL_OPTIONS := "OPTIONS"

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		view_size = value
		if _setup_done:
			if _backdrop != null:
				_backdrop.view_size = value
			_apply_layout()

var auto_step: bool = true
var auto_change_scene: bool = true
var start_game_scene_path: String = MenuRoutes.START_GAME_SCENE
var options_scene_path: String = MenuRoutes.OPTIONS_SCENE:
	set(value):
		options_scene_path = value
		if _setup_done:
			_refresh_menu_options()

var phase: Phase = Phase.FADE_IN
var tick: int = 0
var phase_tick: int = 0
var blink_tick: int = 0
var selected_index: int = 0
var pending_scene_path: String = ""
var missing_assets: Array[String] = []

var sea_braking: bool:
	get:
		return _backdrop.sea_braking if _backdrop != null else false

var sea_stopped: bool:
	get:
		return _backdrop.sea_stopped if _backdrop != null else false

var _setup_done := false
var _is_mobile := false

var _backdrop: TitleBackdrop = null
var _prompt_text: UiText = null
var _menu_root: Node2D = null
var _cursor_sprite: Sprite2D = null
var _line_tex: Texture2D = null
var _line_selected_tex: Texture2D = null
var _row_nodes: Array[Dictionary] = []
var _visible_rows: Array[Dictionary] = []
var _fade_rect: ColorRect = null


func _ready() -> void:
	if not _setup_done:
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size)
		ScreenMode.apply(get_window(), size)


func setup(p_size: Vector2i = VIEW_WIDE, p_mobile: Variant = null) -> void:
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else MenuRoutes.is_mobile_platform()
	tick = 0
	phase = Phase.FADE_IN
	phase_tick = 0
	blink_tick = 0
	selected_index = 0
	pending_scene_path = ""
	missing_assets.clear()

	_clear_children()
	_build_nodes()

	_setup_done = true
	_refresh_menu_options()
	var menu_req := MenuRoutes.consume_title_menu_request()
	if bool(menu_req.get("open_in_menu", false)):
		phase = Phase.MENU
		phase_tick = 0
		var target_row := str(menu_req.get("row_id", ""))
		if target_row != "":
			for i in _visible_rows.size():
				if str(_visible_rows[i]["id"]) == target_row:
					selected_index = i
					break
	_apply_layout()
	_apply_phase_visuals()


func set_mobile(value: bool) -> void:
	_is_mobile = value
	if _prompt_text != null:
		_prompt_text.text = MenuRoutes.title_prompt(_is_mobile)


func is_mobile() -> bool:
	return _is_mobile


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
	tick += 1
	if _backdrop != null:
		_backdrop.step()
	_step_phase()
	_apply_phase_visuals()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	# Godot emula eventos de ratón a partir de toques (emulate_mouse_from_touch);
	# ignorarlos evita que un solo toque abra el menú y además elija la fila debajo.
	if UiInput.is_emulated_mouse(event):
		return false
	match phase:
		Phase.FADE_IN, Phase.FADE_OUT:
			return false
		Phase.PROMPT:
			if _is_any_start_input(event):
				phase = Phase.MENU
				phase_tick = 0
				selected_index = 0
				_apply_phase_visuals()
				return true
			return false
		Phase.MENU:
			return _handle_menu_input(event)
	return false


func backdrop() -> TitleBackdrop:
	return _backdrop


func prompt_node() -> UiText:
	return _prompt_text


func menu_node() -> Node2D:
	return _menu_root


func fade_rect() -> ColorRect:
	return _fade_rect


func visible_row_ids() -> Array[String]:
	var ids: Array[String] = []
	for row in _visible_rows:
		ids.append(str(row["id"]))
	return ids


func row_hit_rect(visible_index: int) -> Rect2:
	if visible_index < 0 or visible_index >= _visible_rows.size():
		return Rect2()
	var row: Dictionary = _visible_rows[visible_index]
	var text_node: UiText = row["text"]
	var line_sprite: Sprite2D = row["line"]
	var line_w := int(line_sprite.texture.get_width()) if line_sprite.texture != null else 126
	var left := line_sprite.position.x - MENU_HIT_LEFT_PAD
	var width := line_w + MENU_HIT_LEFT_PAD + MENU_HIT_RIGHT_PAD
	var classic := _is_classic_view()
	var top_pad := MENU_HIT_TOP_PAD_CLASSIC if classic else MENU_HIT_TOP_PAD_WIDE
	var hit_h := MENU_HIT_HEIGHT_CLASSIC if classic else MENU_HIT_HEIGHT_WIDE
	var top := text_node.position.y - top_pad
	return Rect2(left, top, width, hit_h)


func piece_sprite(piece_name: String) -> Sprite2D:
	if piece_name == "cursor":
		return _cursor_sprite
	return _backdrop.piece_sprite(piece_name) if _backdrop != null else null


func cloud_sprites(layer_name: String) -> Array[Sprite2D]:
	return _backdrop.cloud_sprites(layer_name) if _backdrop != null else []


func sonic_frame_index() -> int:
	return _backdrop.sonic_frame_index() if _backdrop != null else 0


func knuckles_frame_index() -> int:
	return _backdrop.knuckles_frame_index() if _backdrop != null else 0


func tails_frame_index() -> int:
	return _backdrop.tails_frame_index() if _backdrop != null else 0


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_row_nodes.clear()
	_visible_rows.clear()
	_backdrop = null
	_prompt_text = null
	_menu_root = null
	_cursor_sprite = null
	_fade_rect = null


func _build_nodes() -> void:
	# Fondo animado
	_backdrop = TitleBackdrop.new()
	_backdrop.name = "Backdrop"
	add_child(_backdrop)
	_backdrop.setup(view_size)
	for path in _backdrop.missing_assets:
		missing_assets.append(path)

	# Aviso inicial (PC / móvil)
	_prompt_text = UiText.new()
	_prompt_text.name = "PromptText"
	_prompt_text.text = MenuRoutes.title_prompt(_is_mobile)
	_prompt_text.selected = true
	_prompt_text.align = UiText.Align.CENTER
	add_child(_prompt_text)

	# Menú (START GAME / OPTIONS)
	_menu_root = Node2D.new()
	_menu_root.name = "Menu"
	add_child(_menu_root)

	_line_tex = _load_texture(UiStyle.LINE_PATH)
	_line_selected_tex = _load_texture(UiStyle.LINE_SELECTED_PATH)
	_cursor_sprite = _make_sprite(_menu_root, "Cursor", _load_texture(UiStyle.CURSOR_PATH))

	var row_defs := [
		{"id": ROW_ID_START, "label": ROW_LABEL_START},
		{"id": ROW_ID_OPTIONS, "label": ROW_LABEL_OPTIONS},
	]
	for i in row_defs.size():
		var def: Dictionary = row_defs[i]
		var line := _make_sprite(_menu_root, "Line%d" % i, _line_tex)
		var label := UiText.new()
		label.name = "Option%d" % i
		label.text = str(def["label"])
		label.align = UiText.Align.LEFT
		_menu_root.add_child(label)
		_row_nodes.append({
			"id": str(def["id"]),
			"text": label,
			"line": line,
		})

	# Fundido blanco encima de todo
	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(view_size)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)


func _is_classic_view() -> bool:
	return ScreenMode.aspect_for_width(view_size.x) == ScreenMode.Aspect.ASPECT_4_3


func _has_options_scene() -> bool:
	if options_scene_path == "":
		return false
	return FileAccess.file_exists(options_scene_path) or ResourceLoader.exists(options_scene_path)


func _refresh_menu_options() -> void:
	_visible_rows.clear()
	var show_options := _has_options_scene()
	for row in _row_nodes:
		var is_opt := str(row["id"]) == ROW_ID_OPTIONS
		var active := (not is_opt) or show_options
		(row["text"] as UiText).visible = active
		(row["line"] as Sprite2D).visible = active
		if active:
			_visible_rows.append(row)
	if _visible_rows.is_empty():
		selected_index = 0
	else:
		selected_index = clampi(selected_index, 0, _visible_rows.size() - 1)
	_apply_menu_selection_visuals()


func _step_phase() -> void:
	match phase:
		Phase.FADE_IN:
			phase_tick += 1
			if phase_tick >= FADE_IN_TICKS:
				phase = Phase.PROMPT
				phase_tick = 0
				blink_tick = 0
		Phase.PROMPT:
			blink_tick += 1
		Phase.MENU:
			phase_tick += 1
		Phase.FADE_OUT:
			phase_tick += 1
			if phase_tick == FADE_OUT_TICKS:
				var target := pending_scene_path
				scene_requested.emit(target)
				if auto_change_scene and target != "" and is_inside_tree():
					var tree := get_tree()
					if tree != null:
						tree.change_scene_to_file(target)


func _apply_layout() -> void:
	var classic := _is_classic_view()
	var center_dx := TitleBackdrop.center_shift_for(view_size).x

	# Texto de aviso
	var prompt_y := PROMPT_Y_CLASSIC if classic else PROMPT_Y_WIDE
	_prompt_text.position = Vector2(int(view_size.x / 2), prompt_y)

	# Filas del menú
	var menu_x := MENU_TEXT_X_WIDE + center_dx
	var row_ys: Array = MENU_ROW_Y_CLASSIC if classic else MENU_ROW_Y_WIDE
	for i in _row_nodes.size():
		var row: Dictionary = _row_nodes[i]
		var row_y: int = row_ys[i]
		(row["text"] as UiText).position = Vector2(menu_x, row_y)
		(row["line"] as Sprite2D).position = Vector2(menu_x + MENU_LINE_OFFSET.x, row_y + MENU_LINE_OFFSET.y)

	_apply_menu_selection_visuals()

	if _fade_rect != null:
		_fade_rect.size = Vector2(view_size)


func _apply_phase_visuals() -> void:
	match phase:
		Phase.FADE_IN:
			_prompt_text.visible = false
			_menu_root.visible = false
			_fade_rect.visible = true
			_fade_rect.color.a = clampf(1.0 - float(phase_tick) / float(FADE_IN_TICKS), 0.0, 1.0)
		Phase.PROMPT:
			_prompt_text.visible = (int(blink_tick / BLINK_TICKS) % 2) == 0
			_menu_root.visible = false
			_fade_rect.visible = false
			_fade_rect.color.a = 0.0
		Phase.MENU:
			_prompt_text.visible = false
			_menu_root.visible = true
			_fade_rect.visible = false
			_fade_rect.color.a = 0.0
			_apply_menu_selection_visuals()
		Phase.FADE_OUT:
			_prompt_text.visible = false
			_menu_root.visible = true
			_fade_rect.visible = true
			_fade_rect.color.a = clampf(float(phase_tick) / float(FADE_OUT_TICKS), 0.0, 1.0)


func _apply_menu_selection_visuals() -> void:
	if _visible_rows.is_empty():
		if _cursor_sprite != null:
			_cursor_sprite.visible = false
		return
	var selected_row: Dictionary = _visible_rows[selected_index]
	for row in _visible_rows:
		var is_sel := row == selected_row
		(row["text"] as UiText).selected = is_sel
		(row["line"] as Sprite2D).texture = _line_selected_tex if is_sel else _line_tex
	var sel_text: UiText = selected_row["text"]
	_cursor_sprite.visible = true
	_cursor_sprite.position = Vector2(
		sel_text.position.x + MENU_CURSOR_OFFSET.x,
		sel_text.position.y + MENU_CURSOR_OFFSET.y
	)


func _is_any_start_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		return k.pressed and not k.echo
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return false
		return not (
			mb.button_index == MOUSE_BUTTON_WHEEL_UP
			or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN
			or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT
			or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT
		)
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	return false


func _handle_menu_input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			return _try_touch_row(touch.position)
		return false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			return _try_touch_row(mb.position)
		return false

	if UiInput.is_up(event):
		_move_selection(-1)
		return true
	if UiInput.is_down(event):
		_move_selection(1)
		return true
	if UiInput.is_back(event):
		phase = Phase.PROMPT
		phase_tick = 0
		blink_tick = 0
		_apply_phase_visuals()
		return true
	if UiInput.is_accept(event):
		_activate_selected()
		return true
	return false


func _try_touch_row(pos: Vector2) -> bool:
	for i in _visible_rows.size():
		if row_hit_rect(i).has_point(pos):
			selected_index = i
			_apply_menu_selection_visuals()
			_activate_selected()
			return true
	return false


func _move_selection(delta: int) -> void:
	if _visible_rows.size() <= 1:
		return
	selected_index = posmod(selected_index + delta, _visible_rows.size())
	_apply_menu_selection_visuals()


func _activate_selected() -> void:
	if _visible_rows.is_empty():
		return
	var row_id := str(_visible_rows[selected_index]["id"])
	if row_id == ROW_ID_START:
		pending_scene_path = start_game_scene_path
	elif row_id == ROW_ID_OPTIONS:
		pending_scene_path = options_scene_path
	else:
		return
	phase = Phase.FADE_OUT
	phase_tick = 0
	_apply_phase_visuals()


func _make_sprite(parent: Node, node_name: String, tex: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.texture = tex
	parent.add_child(sprite)
	return sprite


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("TitleScreen: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D
