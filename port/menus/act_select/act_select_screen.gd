class_name ActSelectScreen
extends Node2D
## Pantalla Act Select (A88 / A97).
##
## Reutiliza MenuBackground, MenuHeader, UiText, UiInputHints,
## MenuTouchControls, UiInput, MenuRoutes, GameProgress, ActCatalog y
## CharacterCatalog. Muestra todo el juego con sus estados (LISTO,
## EN_DESARROLLO o PENDIENTE) y la columna de personajes a la izquierda.

signal scene_requested(scene_path: String)
signal act_launched(scene_path: String, character_id: String)

enum Phase {
	SELECT,
	FADE_OUT,
}


class SlotBorder extends Node2D:
	var box_size: Vector2 = Vector2.ZERO
	var fill_color: Color = Color(0.0, 0.0, 0.03, 0.72)
	var border_color: Color = Color(0.18, 0.18, 0.24, 1.0)
	var border_width: float = 1.0

	func configure(p_size: Vector2, p_border_color: Color, p_border_width: float) -> void:
		box_size = p_size
		border_color = p_border_color
		border_width = p_border_width
		queue_redraw()

	func _draw() -> void:
		if box_size.x <= 0.0 or box_size.y <= 0.0:
			return
		draw_rect(Rect2(Vector2.ZERO, box_size), fill_color, true)
		var bw := border_width
		if bw <= 0.0:
			return
		draw_rect(Rect2(0.0, 0.0, box_size.x, bw), border_color, true)
		draw_rect(Rect2(0.0, box_size.y - bw, box_size.x, bw), border_color, true)
		draw_rect(Rect2(0.0, bw, bw, maxf(box_size.y - 2.0 * bw, 0.0)), border_color, true)
		draw_rect(Rect2(box_size.x - bw, bw, bw, maxf(box_size.y - 2.0 * bw, 0.0)), border_color, true)


const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const FADE_OUT_TICKS := 25
const DEBUG_LABEL := "DEBUG"
const LOCKED_LABEL := "LOCKED"
const DEV_LABEL := "DEV"
const DEBUG_POS := Vector2i(8, 8)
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

static var _remembered_scene: String = ""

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
var main_menu_scene_path: String = MenuRoutes.MAIN_MENU_SCENE

var phase: Phase = Phase.SELECT
var fade_tick: int = 0
var pending_scene_path: String = ""
var pending_character_id: String = ""
var selected_zone_index: int = 0
var selected_act_index: int = 0
var selected_character_index: int = 0
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false
var _settings: UserSettings = null
var _catalog_source: Array = ActCatalog.ZONES
var _character_source: Array = CharacterCatalog.CHARACTERS
var _check_scene_exists := true
var _visible_zones: Array[Dictionary] = []
var _characters: Array[Dictionary] = []
var _chosen_character_id: String = CharacterCatalog.ID_SONIC

var _background: MenuBackground = null
var _debug_label: UiText = null
var _classic_root: Node2D = null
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
## [{data, border, sprite, locked_label, rect}]
var _char_slots: Array[Dictionary] = []
var _char_name_text: UiText = null
var _header: MenuHeader = null
var _input_hints: UiInputHints = null
var _touch_view: ActSelectTouchView = null
var _fade_rect: ColorRect = null
var _thumb_cache: Dictionary = {}
var _portrait_cache: Dictionary = {}
## Área segura con la que está dispuesta la pantalla.
var _safe := Rect2i()
## TouchAvailability.view_state() con el que está montada la pantalla.
var _view_state: Array = []


static func remembered_scene() -> String:
	return _remembered_scene


static func reset_remembered_selection() -> void:
	_remembered_scene = ""


func _ready() -> void:
	if not _setup_done:
		var s := UserSettings.active()
		var size := ScreenMode.size_of(ScreenMode.current(OS.get_cmdline_user_args()))
		setup(size, null, s)
		ScreenMode.apply_display(get_window(), size, s.fullscreen, s.scaling, _is_mobile)


func setup(
	p_size: Vector2i = VIEW_WIDE,
	p_mobile: Variant = null,
	p_settings: UserSettings = null,
	p_catalog: Variant = null,
	p_check_scenes: bool = true,
	p_characters: Variant = null
) -> void:
	DebugLevelReturn.disarm()
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	_settings = p_settings if p_settings != null else UserSettings.active()
	_catalog_source = p_catalog if typeof(p_catalog) == TYPE_ARRAY else ActCatalog.ZONES
	_character_source = p_characters if typeof(p_characters) == TYPE_ARRAY else CharacterCatalog.CHARACTERS
	_check_scene_exists = p_check_scenes
	phase = Phase.SELECT
	fade_tick = 0
	pending_scene_path = ""
	pending_character_id = ""
	selected_zone_index = 0
	selected_act_index = 0
	selected_character_index = 0
	missing_assets.clear()
	_thumb_cache.clear()
	_portrait_cache.clear()

	_clear_children()
	_build_nodes()
	_init_characters()

	_setup_done = true
	refresh_catalog(true)
	_sync_controls_and_hints()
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
		if fade_tick == FADE_OUT_TICKS:
			_finish_fade_out()
	elif TouchAvailability.view_state() != _view_state:
		_sync_controls_and_hints()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	if UiInput.is_emulated_mouse(event) or UiInput.is_system_button(event):
		return false
	if phase == Phase.FADE_OUT:
		return false

	var touch_was_visible := _touch_view != null and _touch_view.visible
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	_sync_controls_and_hints()

	event = TouchAvailability.as_pointer(event)
	if TouchAvailability.is_real_touch_event(event):
		if touch_was_visible and _touch_view != null:
			_touch_view.handle_input(event)
		return _touch_view != null and _touch_view.visible

	# Atrás lo resuelve la pantalla; lo demás, el cursor de la vista.
	if TouchAvailability.is_touch_forced() and not UiInput.is_back(event):
		return _touch_view.handle_pad(event)

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and (_touch_view == null or not _touch_view.visible):
			return _try_pointer(mb.position)
		return false

	if UiInput.is_char_prev(event):
		_move_character(-1)
		return true
	if UiInput.is_char_next(event):
		_move_character(1)
		return true
	if UiInput.is_left(event):
		_move_act(-1)
		return true
	if UiInput.is_right(event):
		_move_act(1)
		return true
	if UiInput.is_up(event):
		_move_zone(-1)
		return true
	if UiInput.is_down(event):
		_move_zone(1)
		return true
	if UiInput.is_back(event):
		MenuAudio.back()
		_go_back_to_main_menu()
		return true
	if UiInput.is_accept(event):
		return _start_selected_act()
	return false


func refresh_catalog(restore_remembered: bool = false) -> void:
	var prev_scene := _remembered_scene if restore_remembered else selected_act_scene()
	_visible_zones = ActCatalog.visible_zones(_catalog_source, _check_scene_exists)
	selected_zone_index = 0
	selected_act_index = 0

	if prev_scene != "":
		var found := false
		for zi in _visible_zones.size():
			var acts: Array = _visible_zones[zi]["actos"]
			for ai in acts.size():
				if str((acts[ai] as Dictionary)["escena"]) == prev_scene:
					selected_zone_index = zi
					selected_act_index = ai
					found = true
					break
			if found:
				break

	if _debug_label != null:
		_debug_label.visible = GameProgress.is_debug_build()

	_rebuild_zone_view()
	_apply_layout()
	_push_touch_state()
	_apply_fade_visuals()


func visible_zone_count() -> int:
	return _visible_zones.size()


func visible_zones() -> Array[Dictionary]:
	return _visible_zones


func current_zone() -> Dictionary:
	if selected_zone_index < 0 or selected_zone_index >= _visible_zones.size():
		return {}
	return _visible_zones[selected_zone_index]


func current_zone_acts() -> Array:
	var z := current_zone()
	if z.is_empty():
		return []
	return z["actos"] as Array


func current_act() -> Dictionary:
	var acts := current_zone_acts()
	if selected_act_index < 0 or selected_act_index >= acts.size():
		return {}
	return acts[selected_act_index] as Dictionary


func selected_zone_name() -> String:
	var z := current_zone()
	return str(z.get("nombre", "")) if not z.is_empty() else ""


func selected_act_name() -> String:
	var act := current_act()
	return str(act.get("nombre", "")) if not act.is_empty() else ""


func selected_act_scene() -> String:
	var act := current_act()
	return str(act.get("escena", "")) if not act.is_empty() else ""


func selected_act_state() -> ActCatalog.ActState:
	var act := current_act()
	if act.is_empty():
		return ActCatalog.ActState.PENDIENTE
	return int(act.get("estado", ActCatalog.ActState.PENDIENTE)) as ActCatalog.ActState


func is_selected_act_playable() -> bool:
	var act := current_act()
	return not act.is_empty() and bool(act.get("jugable", false))


func is_current_zone_playable() -> bool:
	var z := current_zone()
	return not z.is_empty() and bool(z.get("jugable", false))


func characters() -> Array[Dictionary]:
	return _characters


func selected_character() -> Dictionary:
	if selected_character_index < 0 or selected_character_index >= _characters.size():
		return {}
	return _characters[selected_character_index]


func selected_character_id() -> String:
	var ch := selected_character()
	return str(ch.get("id", "")) if not ch.is_empty() else ""


func chosen_character_id() -> String:
	return _chosen_character_id


func is_selected_character_ready() -> bool:
	var ch := selected_character()
	return not ch.is_empty() and bool(ch.get("listo", false))


func is_debug_label_visible() -> bool:
	return _debug_label != null and _debug_label.visible


func debug_label_node() -> UiText:
	return _debug_label


func frame_sprite() -> Sprite2D:
	return _frame_sprite


func thumb_sprite() -> Sprite2D:
	return _thumb_sprite


func thumb_locked_label_node() -> UiText:
	return _thumb_locked_label


func arrow_left_node() -> UiText:
	return _arrow_left


func arrow_right_node() -> UiText:
	return _arrow_right


func arrows_visible() -> bool:
	return _arrow_left != null and _arrow_left.visible and _arrow_right != null and _arrow_right.visible


func zone_name_node() -> UiText:
	return _zone_name_text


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
	return border.border_color if border != null else Color()


func char_name_node() -> UiText:
	return _char_name_text


func header() -> MenuHeader:
	return _header


func header_sprite() -> Sprite2D:
	return _header


func fade_rect() -> ColorRect:
	return _fade_rect


func input_hints() -> UiInputHints:
	return _input_hints


func touch_view() -> ActSelectTouchView:
	return _touch_view


func classic_root() -> Node2D:
	return _classic_root


func act_hit_rect(index: int) -> Rect2:
	if index < 0 or index >= _act_nodes.size():
		return Rect2()
	var r := _text_rect(_act_nodes[index])
	if r.size == Vector2.ZERO:
		return Rect2()
	if index < _act_dev_nodes.size() and _act_dev_nodes[index] != null and _act_dev_nodes[index].visible:
		var dr := _text_rect(_act_dev_nodes[index])
		if dr.size != Vector2.ZERO:
			r = r.merge(dr)
	return r.grow(HIT_PAD)


func arrow_left_hit_rect() -> Rect2:
	if _arrow_left == null or not _arrow_left.visible:
		return Rect2()
	return _text_rect(_arrow_left).grow(HIT_PAD)


func arrow_right_hit_rect() -> Rect2:
	if _arrow_right == null or not _arrow_right.visible:
		return Rect2()
	return _text_rect(_arrow_right).grow(HIT_PAD)


func all_visible_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var dbg_r := _text_rect(_debug_label)
	if dbg_r.size != Vector2.ZERO:
		out.append(dbg_r)
	var hr := _header.rect() if _header != null else Rect2()
	if _touch_view != null and _touch_view.visible:
		if hr.size != Vector2.ZERO:
			out.append(hr)
		out.append_array(_touch_view.occupied_rects())
		return out
	if _frame_sprite != null and _frame_sprite.visible:
		var fsize := _frame_sprite.texture.get_size() if _frame_sprite.texture != null else Vector2(FRAME_SIZE)
		out.append(Rect2(_frame_sprite.position, fsize))
	var al_r := _text_rect(_arrow_left)
	if al_r.size != Vector2.ZERO:
		out.append(al_r)
	var ar_r := _text_rect(_arrow_right)
	if ar_r.size != Vector2.ZERO:
		out.append(ar_r)
	var zn_r := _text_rect(_zone_name_text)
	if zn_r.size != Vector2.ZERO:
		out.append(zn_r)
	for i in _act_nodes.size():
		var ar := _text_rect(_act_nodes[i])
		if i == selected_act_index and _underline_rect != null and _underline_rect.visible:
			var ur := Rect2(_underline_rect.position, _underline_rect.size)
			ar = ar.merge(ur) if ar.size != Vector2.ZERO else ur
		if ar.size != Vector2.ZERO:
			out.append(ar)
		if i < _act_dev_nodes.size() and _act_dev_nodes[i] != null and _act_dev_nodes[i].visible:
			var dr := _text_rect(_act_dev_nodes[i])
			if dr.size != Vector2.ZERO:
				out.append(dr)
	for slot in _char_slots:
		var sr: Rect2 = slot["rect"]
		if sr.size != Vector2.ZERO:
			out.append(sr)
	var cn_r := _text_rect(_char_name_text)
	if cn_r.size != Vector2.ZERO:
		out.append(cn_r)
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
	_act_nodes.clear()
	_act_dev_nodes.clear()
	_char_slots.clear()
	_background = null
	_debug_label = null
	_classic_root = null
	_frame_sprite = null
	_thumb_sprite = null
	_thumb_locked_label = null
	_arrow_left = null
	_arrow_right = null
	_zone_name_text = null
	_acts_root = null
	_underline_rect = null
	_chars_root = null
	_char_name_text = null
	_header = null
	_input_hints = null
	_touch_view = null
	_fade_rect = null


func _build_nodes() -> void:
	_background = MenuBackground.new()
	_background.name = "Background"
	_background.auto_step = false
	add_child(_background)
	_background.setup(view_size)
	for path in _background.missing_assets:
		missing_assets.append(path)

	_debug_label = UiText.new()
	_debug_label.name = "DebugLabel"
	_debug_label.text = DEBUG_LABEL
	_debug_label.selected = true
	_debug_label.align = UiText.Align.LEFT
	_debug_label.visible = GameProgress.is_debug_build()
	add_child(_debug_label)

	_classic_root = Node2D.new()
	_classic_root.name = "ClassicView"
	add_child(_classic_root)

	_frame_sprite = _make_sprite(_classic_root, "ZoneFrame", _load_texture(UiStyle.MENU_ZONE_FRAME_PATH))
	_thumb_sprite = _make_sprite(_classic_root, "ZoneThumb", null)

	_thumb_locked_label = UiText.new()
	_thumb_locked_label.name = "ThumbLockedLabel"
	_thumb_locked_label.text = LOCKED_LABEL
	_thumb_locked_label.selected = false
	_thumb_locked_label.disabled = false
	_thumb_locked_label.align = UiText.Align.CENTER
	_thumb_locked_label.visible = false
	_classic_root.add_child(_thumb_locked_label)

	_arrow_left = UiText.new()
	_arrow_left.name = "ArrowLeft"
	_arrow_left.text = "<"
	_arrow_left.selected = true
	_arrow_left.align = UiText.Align.LEFT
	_arrow_left.visible = false
	_classic_root.add_child(_arrow_left)

	_arrow_right = UiText.new()
	_arrow_right.name = "ArrowRight"
	_arrow_right.text = ">"
	_arrow_right.selected = true
	_arrow_right.align = UiText.Align.LEFT
	_arrow_right.visible = false
	_classic_root.add_child(_arrow_right)

	_zone_name_text = UiText.new()
	_zone_name_text.name = "ZoneName"
	_zone_name_text.selected = false
	_zone_name_text.align = UiText.Align.CENTER
	_classic_root.add_child(_zone_name_text)

	_acts_root = Node2D.new()
	_acts_root.name = "Acts"
	_classic_root.add_child(_acts_root)

	_underline_rect = ColorRect.new()
	_underline_rect.name = "ActUnderline"
	_underline_rect.color = _underline_color()
	_underline_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_underline_rect.visible = false
	_classic_root.add_child(_underline_rect)

	_chars_root = Node2D.new()
	_chars_root.name = "Characters"
	_classic_root.add_child(_chars_root)

	_char_name_text = UiText.new()
	_char_name_text.name = "CharacterName"
	_char_name_text.align = UiText.Align.CENTER
	_chars_root.add_child(_char_name_text)

	_header = MenuHeader.new()
	_header.name = "Header"
	add_child(_header)
	_header.setup(UiStyle.ACT_SELECT_HEADER_PATH, view_size)
	for path in _header.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)

	_touch_view = ActSelectTouchView.new()
	_touch_view.name = "TouchView"
	_touch_view.visible = false
	add_child(_touch_view)
	_touch_view.zone_focused.connect(_on_touch_zone_focused)
	_touch_view.zone_restored.connect(_on_touch_zone_restored)
	_touch_view.act_tapped.connect(_on_touch_act_tapped)
	_touch_view.act_activated.connect(_on_touch_act_activated)
	_touch_view.character_selected.connect(_select_character)
	_touch_view.back_tapped.connect(MenuAudio.back)
	_touch_view.back_requested.connect(_go_back_to_main_menu)
	_connect_pad_signals()
	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(view_size)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	add_child(_fade_rect)


func _connect_pad_signals() -> void:
	_touch_view.act_stepped.connect(_move_act)
	_touch_view.zone_stepped.connect(_move_zone)
	_touch_view.cursor_moved.connect(func() -> void: MenuAudio.cursor())


func _init_characters() -> void:
	_characters = CharacterCatalog.all_characters(_character_source)
	_char_slots.clear()

	var remembered_char := MenuRoutes.selected_character()
	_chosen_character_id = CharacterCatalog.default_character_id(_character_source)
	if CharacterCatalog.is_ready(remembered_char, _character_source):
		_chosen_character_id = remembered_char

	selected_character_index = 0
	for i in _characters.size():
		var ch: Dictionary = _characters[i]
		if str(ch["id"]) == _chosen_character_id:
			selected_character_index = i

		var border := SlotBorder.new()
		border.name = "CharBorder_%d" % i
		_chars_root.add_child(border)

		var tex := _load_portrait(str(ch["retrato"]))
		var sprite := _make_sprite(_chars_root, "CharPortrait_%d" % i, tex)

		var locked := UiText.new()
		locked.name = "CharLocked_%d" % i
		locked.text = LOCKED_LABEL
		locked.disabled = true
		locked.selected = false
		locked.align = UiText.Align.CENTER
		locked.visible = not bool(ch["listo"])
		_chars_root.add_child(locked)

		_char_slots.append({
			"data": ch,
			"border": border,
			"sprite": sprite,
			"locked_label": locked,
			"rect": Rect2(),
		})


func _push_touch_state() -> void:
	if _touch_view == null:
		return
	_touch_view.set_state(
		_visible_zones,
		selected_zone_index,
		selected_act_index,
		_characters,
		selected_character_index,
		_chosen_character_id,
		GameProgress.is_debug_build()
	)
	for path in _touch_view.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)


func _on_touch_zone_focused(index: int) -> void:
	if index < 0 or index >= _visible_zones.size():
		return
	if index == selected_zone_index:
		return
	selected_zone_index = index
	var acts := current_zone_acts()
	selected_act_index = clampi(selected_act_index, 0, maxi(acts.size() - 1, 0))
	_remember_current()
	_rebuild_zone_view()
	_apply_layout()
	_push_touch_state()
	MenuAudio.cursor()


func _on_touch_zone_restored(index: int) -> void:
	if index < 0 or index >= _visible_zones.size():
		return
	selected_zone_index = index
	var acts := current_zone_acts()
	selected_act_index = clampi(selected_act_index, 0, maxi(acts.size() - 1, 0))
	_rebuild_zone_view()
	_apply_layout()
	_push_touch_state()


## Al tocar: elige el acto, lo recuerda y suena. Se juega al acabar el parpadeo.
func _on_touch_act_tapped(index: int) -> void:
	var acts := current_zone_acts()
	if index < 0 or index >= acts.size():
		return
	selected_act_index = index
	_remember_current()
	_apply_act_selection_visuals()
	_push_touch_state()
	MenuAudio.start_game()


## El dedo juega con el personaje elegido, que es el que se ve; el señalado con
## las teclas no se toca.
func _on_touch_act_activated() -> void:
	_launch_selected_act(_chosen_character_id)


func _rebuild_zone_view() -> void:
	for node in _act_nodes:
		if is_instance_valid(node):
			_acts_root.remove_child(node)
			node.free()
	_act_nodes.clear()
	for dev_node in _act_dev_nodes:
		if is_instance_valid(dev_node):
			_acts_root.remove_child(dev_node)
			dev_node.free()
	_act_dev_nodes.clear()

	var has_zones := not _visible_zones.is_empty()
	_frame_sprite.visible = has_zones
	_thumb_sprite.visible = has_zones
	_zone_name_text.visible = has_zones
	var show_arrows := _visible_zones.size() > 1
	_arrow_left.visible = show_arrows
	_arrow_right.visible = show_arrows

	if not has_zones:
		_thumb_sprite.texture = null
		_thumb_locked_label.visible = false
		_zone_name_text.text = ""
		_underline_rect.visible = false
		return

	selected_zone_index = clampi(selected_zone_index, 0, _visible_zones.size() - 1)
	var zone: Dictionary = _visible_zones[selected_zone_index]
	var acts: Array = zone["actos"]
	selected_act_index = clampi(selected_act_index, 0, maxi(acts.size() - 1, 0))

	_zone_name_text.text = str(zone.get("nombre", ""))
	var thumb_path := str(zone.get("miniatura", ""))
	_thumb_sprite.texture = _load_thumb(thumb_path)

	var is_debug := GameProgress.is_debug_build()
	for i in acts.size():
		var act: Dictionary = acts[i]
		var label := UiText.new()
		label.name = "Act_%d" % i
		label.text = str(act.get("nombre", ""))
		label.align = UiText.Align.LEFT
		_acts_root.add_child(label)
		_act_nodes.append(label)

		var state := int(act.get("estado", ActCatalog.ActState.PENDIENTE)) as ActCatalog.ActState
		if is_debug and state == ActCatalog.ActState.EN_DESARROLLO:
			var dev_tag := UiText.new()
			dev_tag.name = "ActDev_%d" % i
			dev_tag.text = DEV_LABEL
			dev_tag.selected = true
			dev_tag.disabled = false
			dev_tag.align = UiText.Align.LEFT
			_acts_root.add_child(dev_tag)
			_act_dev_nodes.append(dev_tag)
		else:
			_act_dev_nodes.append(null)

	_apply_act_selection_visuals()


func _apply_layout() -> void:
	if not _setup_done:
		return

	_safe = ScreenMode.safe_rect(view_size)
	if _debug_label != null:
		_debug_label.position = Vector2(_safe.position + DEBUG_POS)

	if _header != null:
		_header.layout(view_size)

	var is_classic := _is_classic_view()
	var frame_w := int(_frame_sprite.texture.get_width()) if _frame_sprite != null and _frame_sprite.texture != null else FRAME_SIZE.x
	var frame_h := int(_frame_sprite.texture.get_height()) if _frame_sprite != null and _frame_sprite.texture != null else FRAME_SIZE.y
	@warning_ignore("integer_division")
	var frame_x := FRAME_X_CLASSIC if is_classic else (view_size.x - frame_w) / 2
	var frame_y := FRAME_Y_CLASSIC if is_classic else FRAME_Y_WIDE
	@warning_ignore("integer_division")
	var frame_center_x := frame_x + frame_w / 2

	if _frame_sprite != null:
		_frame_sprite.position = Vector2(frame_x, frame_y)
	if _thumb_sprite != null:
		_thumb_sprite.position = Vector2(frame_x + THUMB_OFFSET.x, frame_y + THUMB_OFFSET.y)

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	if _thumb_locked_label != null:
		@warning_ignore("integer_division")
		var thumb_cx := frame_x + THUMB_OFFSET.x + THUMB_SIZE.x / 2
		@warning_ignore("integer_division")
		var thumb_cy := frame_y + THUMB_OFFSET.y + (THUMB_SIZE.y - text_h) / 2
		_thumb_locked_label.position = Vector2(thumb_cx, thumb_cy)

	var arrow_gap := ARROW_GAP_CLASSIC if is_classic else ARROW_GAP_WIDE
	@warning_ignore("integer_division")
	var arrow_y := frame_y + (frame_h - text_h) / 2
	if _arrow_left != null:
		var lw := UiText.text_width(_arrow_left.text)
		_arrow_left.position = Vector2(frame_x - arrow_gap - lw, arrow_y)
	if _arrow_right != null:
		_arrow_right.position = Vector2(frame_x + frame_w + arrow_gap, arrow_y)

	var zone_name_gap := ZONE_NAME_GAP_CLASSIC if is_classic else ZONE_NAME_GAP_WIDE
	var acts_row_gap := ACTS_ROW_GAP_CLASSIC if is_classic else ACTS_ROW_GAP_WIDE
	var act_item_gap := ACT_ITEM_GAP_CLASSIC if is_classic else ACT_ITEM_GAP_WIDE

	var zone_y := frame_y + frame_h + zone_name_gap
	if _zone_name_text != null:
		_zone_name_text.position = Vector2(frame_center_x, zone_y)

	var acts_y := zone_y + text_h + acts_row_gap
	var total_w := 0
	for i in _act_nodes.size():
		if i > 0:
			total_w += act_item_gap
		total_w += _act_entry_width(i)

	@warning_ignore("integer_division")
	var cursor_x := frame_center_x - total_w / 2
	for i in _act_nodes.size():
		var node := _act_nodes[i]
		node.position = Vector2(cursor_x, acts_y)
		var w := UiText.text_width(node.text)
		if i < _act_dev_nodes.size() and _act_dev_nodes[i] != null:
			_act_dev_nodes[i].position = Vector2(cursor_x + w + DEV_TAG_GAP, acts_y)
		cursor_x += _act_entry_width(i) + act_item_gap

	_apply_act_selection_visuals()
	_layout_characters(is_classic, text_h)

	if _fade_rect != null:
		_fade_rect.size = Vector2(view_size)
	if _input_hints != null:
		_input_hints.layout(view_size, _header.rect() if _header != null else Rect2())
	if _touch_view != null:
		var header_end := _header.bottom_y() if _header != null else MenuHeader.TOP_Y + MenuHeader.DEFAULT_HEIGHT
		_touch_view.set_layout(view_size, header_end)


func _act_entry_width(index: int) -> int:
	if index < 0 or index >= _act_nodes.size():
		return 0
	var w := UiText.text_width(_act_nodes[index].text)
	if index < _act_dev_nodes.size() and _act_dev_nodes[index] != null:
		w += DEV_TAG_GAP + UiText.text_width(_act_dev_nodes[index].text)
	return w


func _layout_characters(is_classic: bool, text_h: int) -> void:
	var slot_h := _char_slot_height()
	var top_y := CHAR_TOP_Y_CLASSIC if is_classic else CHAR_TOP_Y_WIDE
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

		var sprite: Sprite2D = slot["sprite"]
		if sprite != null and sprite.texture != null:
			var tw := float(sprite.texture.get_width())
			var th := float(sprite.texture.get_height())
			var avail_w := float(CHAR_SLOT_WIDTH - 2 * CHAR_SPRITE_PAD)
			var avail_h := float(slot_h - 2 * CHAR_SPRITE_PAD)
			var sc := minf(1.0, minf(avail_w / maxf(tw, 1.0), avail_h / maxf(th, 1.0)))
			sprite.scale = Vector2(sc, sc)
			var drawn_w := tw * sc
			var drawn_h := th * sc
			sprite.position = Vector2(
				roundf(rect.position.x + (float(CHAR_SLOT_WIDTH) - drawn_w) * 0.5),
				roundf(rect.position.y + (float(slot_h) - drawn_h) * 0.5)
			)

		var locked: UiText = slot["locked_label"]
		if locked != null:
			@warning_ignore("integer_division")
			var ly := y + (slot_h - text_h) / 2
			locked.position = Vector2(center_x, ly)

	if _char_name_text != null:
		var name_y := top_y + _char_slots.size() * slot_h + maxi(_char_slots.size() - 1, 0) * CHAR_SLOT_GAP + CHAR_NAME_GAP
		_char_name_text.position = Vector2(center_x, name_y)

	_apply_character_visuals()


func _char_column_center_x() -> int:
	@warning_ignore("integer_division")
	var safe_center := ScreenMode.safe_rect(view_size).position.x + CHAR_SLOT_WIDTH / 2
	return maxi(_char_column_base_x(), safe_center)


func _char_column_base_x() -> int:
	match ScreenMode.aspect_for_width(view_size.x):
		ScreenMode.Aspect.ASPECT_4_3:
			return CHAR_CENTER_X_CLASSIC
		ScreenMode.Aspect.ASPECT_16_10:
			return CHAR_CENTER_X_16_10
		_:
			return CHAR_CENTER_X_16_9


## Casillas bajas en 4:3 y cuando el área segura recorta por abajo, para que el
## nombre quede por encima de la palanca táctil.
func _char_slot_height() -> int:
	var compact := _is_classic_view() or ScreenMode.safe_rect(view_size).end.y < view_size.y
	return CHAR_SLOT_HEIGHT_CLASSIC if compact else CHAR_SLOT_HEIGHT_WIDE


func _apply_character_visuals() -> void:
	if _char_slots.is_empty():
		if _char_name_text != null:
			_char_name_text.visible = false
		return

	selected_character_index = clampi(selected_character_index, 0, _char_slots.size() - 1)
	var slot_size := Vector2(CHAR_SLOT_WIDTH, _char_slot_height())

	for i in _char_slots.size():
		var slot: Dictionary = _char_slots[i]
		var ch: Dictionary = slot["data"]
		var is_ready := bool(ch["listo"])
		var is_chosen := str(ch["id"]) == _chosen_character_id and is_ready
		var is_pointed := i == selected_character_index

		var sprite: Sprite2D = slot["sprite"]
		if sprite != null:
			sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_ready else CHAR_SILHOUETTE_MODULATE

		var locked: UiText = slot["locked_label"]
		if locked != null:
			locked.visible = not is_ready

		var border: SlotBorder = slot["border"]
		if border != null:
			if is_chosen:
				border.configure(slot_size, _underline_color(), 2.0)
			elif is_pointed:
				border.configure(slot_size, UiStyle.COLOR_LOCKED, 2.0)
			else:
				border.configure(slot_size, CHAR_BORDER_IDLE, 1.0)

	var sel_ch: Dictionary = _characters[selected_character_index]
	var sel_ready := bool(sel_ch["listo"])
	if _char_name_text != null:
		_char_name_text.visible = true
		_char_name_text.text = str(sel_ch["nombre"])
		_char_name_text.selected = sel_ready
		_char_name_text.disabled = not sel_ready


func _apply_act_selection_visuals() -> void:
	var acts := current_zone_acts()
	if _act_nodes.is_empty() or acts.is_empty():
		if _underline_rect != null:
			_underline_rect.visible = false
		if _thumb_sprite != null:
			_thumb_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		if _thumb_locked_label != null:
			_thumb_locked_label.visible = false
		return

	selected_act_index = clampi(selected_act_index, 0, _act_nodes.size() - 1)
	for i in _act_nodes.size():
		var playable := bool((acts[i] as Dictionary).get("jugable", false))
		_act_nodes[i].disabled = not playable
		_act_nodes[i].selected = (i == selected_act_index) and playable

	var sel_playable := is_selected_act_playable()
	if _thumb_sprite != null:
		_thumb_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) if sel_playable else THUMB_LOCKED_MODULATE
	if _thumb_locked_label != null:
		_thumb_locked_label.visible = not sel_playable

	var sel_node := _act_nodes[selected_act_index]
	var sel_w := UiText.text_width(sel_node.text)
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	if _underline_rect != null:
		_underline_rect.visible = sel_w > 0
		_underline_rect.color = _underline_color() if sel_playable else UiStyle.COLOR_LOCKED
		_underline_rect.position = Vector2(sel_node.position.x, sel_node.position.y + text_h + UNDERLINE_GAP)
		_underline_rect.size = Vector2(sel_w, UNDERLINE_HEIGHT)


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
		if touch_shown and not _touch_view.visible:
			_push_touch_state()
		_touch_view.set_active(touch_shown)
		if _classic_root != null:
			_classic_root.visible = not touch_shown
	if _input_hints != null:
		_input_hints.visible = (not _is_mobile) and (not touch_shown)
	if _setup_done:
		_apply_layout()


func _move_character(delta: int) -> void:
	if _characters.size() <= 1:
		return
	var next_idx := posmod(selected_character_index + delta, _characters.size())
	_select_character(next_idx)


func _select_character(index: int) -> void:
	if index < 0 or index >= _characters.size():
		return
	var moved := index != selected_character_index
	selected_character_index = index
	var ch: Dictionary = _characters[index]
	if bool(ch["listo"]):
		_chosen_character_id = str(ch["id"])
		MenuRoutes.set_selected_character(_chosen_character_id)
	_apply_character_visuals()
	_push_touch_state()
	if moved:
		MenuAudio.cursor()


func _move_act(delta: int) -> void:
	if _visible_zones.is_empty():
		return
	var acts := current_zone_acts()
	if acts.is_empty():
		return
	var next_act := selected_act_index + delta
	if next_act >= 0 and next_act < acts.size():
		selected_act_index = next_act
		_remember_current()
		_apply_act_selection_visuals()
		_push_touch_state()
		MenuAudio.cursor()
		return
	var before := Vector2i(selected_zone_index, selected_act_index)
	if delta > 0:
		selected_zone_index = posmod(selected_zone_index + 1, _visible_zones.size())
		selected_act_index = 0
	else:
		selected_zone_index = posmod(selected_zone_index - 1, _visible_zones.size())
		var prev_acts := current_zone_acts()
		selected_act_index = maxi(prev_acts.size() - 1, 0)
	_remember_current()
	_rebuild_zone_view()
	_apply_layout()
	_push_touch_state()
	if Vector2i(selected_zone_index, selected_act_index) != before:
		MenuAudio.cursor()


func _move_zone(delta: int) -> void:
	if _visible_zones.size() <= 1:
		return
	selected_zone_index = posmod(selected_zone_index + delta, _visible_zones.size())
	var acts := current_zone_acts()
	selected_act_index = clampi(selected_act_index, 0, maxi(acts.size() - 1, 0))
	_remember_current()
	_rebuild_zone_view()
	_apply_layout()
	_push_touch_state()
	MenuAudio.cursor()


func _try_pointer(pos: Vector2) -> bool:
	for i in _char_slots.size():
		if char_slot_rect(i).has_point(pos):
			_select_character(i)
			return true
	if arrows_visible():
		if arrow_left_hit_rect().has_point(pos):
			_move_zone(-1)
			return true
		if arrow_right_hit_rect().has_point(pos):
			_move_zone(1)
			return true
	for i in _act_nodes.size():
		if act_hit_rect(i).has_point(pos):
			var moved := i != selected_act_index
			selected_act_index = i
			_remember_current()
			_apply_act_selection_visuals()
			if moved:
				MenuAudio.cursor()
			return true
	return false


func _start_selected_act() -> bool:
	if not is_selected_character_ready():
		return false
	if not _launch_selected_act(selected_character_id()):
		return false
	MenuAudio.start_game()
	return true


## Empieza el fundido hacia el acto elegido, sin sonido.
func _launch_selected_act(char_id: String) -> bool:
	if not is_selected_act_playable():
		return false
	var target := selected_act_scene()
	if target == "":
		return false
	_remember_current()
	MenuRoutes.set_selected_character(char_id)
	pending_scene_path = target
	pending_character_id = char_id
	phase = Phase.FADE_OUT
	fade_tick = 0
	_apply_fade_visuals()
	return true


func _finish_fade_out() -> void:
	var target := pending_scene_path
	if target == "":
		return
	MenuAudio.stop_music()
	MenuRoutes.register_act_launch(target, pending_character_id)
	if is_inside_tree():
		DebugLevelReturn.arm_for_level(get_tree())
	act_launched.emit(target, pending_character_id)
	scene_requested.emit(target)
	if auto_change_scene and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(target)


func _go_back_to_main_menu() -> void:
	DebugLevelReturn.disarm()
	MenuRoutes.request_main_menu_row(MainMenuScreen.ROW_ID_ACT_SELECT)
	scene_requested.emit(main_menu_scene_path)
	if auto_change_scene and main_menu_scene_path != "" and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(main_menu_scene_path)


func _remember_current() -> void:
	var s := selected_act_scene()
	if s != "":
		_remembered_scene = s


func _is_classic_view() -> bool:
	return ScreenMode.aspect_for_width(view_size.x) == ScreenMode.Aspect.ASPECT_4_3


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
		push_error("ActSelectScreen: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


func _load_thumb(path: String) -> Texture2D:
	if path == "":
		return null
	if _thumb_cache.has(path):
		return _thumb_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		if _check_scene_exists:
			missing_assets.append(path)
			push_error("ActSelectScreen: falta la miniatura %s" % path)
		return null
	var tex := load(path) as Texture2D
	_thumb_cache[path] = tex
	return tex


func _load_portrait(path: String) -> Texture2D:
	if path == "":
		return null
	if _portrait_cache.has(path):
		return _portrait_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("ActSelectScreen: falta el retrato %s" % path)
		return null
	var tex := load(path) as Texture2D
	_portrait_cache[path] = tex
	return tex


static func _underline_color() -> Color:
	var grad := UiStyle.gradient_selected()
	if not grad.is_empty():
		return grad[0]
	return Color(1.0, 0.85, 0.0, 1.0)


static func _text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)
