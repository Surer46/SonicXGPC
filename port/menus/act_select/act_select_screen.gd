class_name ActSelectScreen
extends Node2D
## Pantalla Act Select (A88).
##
## Reutiliza MenuBackground, UiText, UiInputHints, MenuTouchControls, UiInput,
## MenuRoutes, GameProgress y ActCatalog. En debug muestra todos los actos del
## catálogo y el rótulo amarillo «DEBUG» arriba a la izquierda; en publicación,
## solo los actos terminados según GameProgress.

signal scene_requested(scene_path: String)

enum Phase {
	SELECT,
	FADE_OUT,
}

const VIEW_WIDE := UiStyle.MENU_VIEW_WIDE
const VIEW_CLASSIC := UiStyle.MENU_VIEW_CLASSIC

const FADE_OUT_TICKS := 25
const DEBUG_LABEL := "DEBUG"
const DEBUG_POS := Vector2i(8, 8)
const FRAME_SIZE := Vector2i(124, 124)
const THUMB_OFFSET := Vector2i(4, 4)
const FRAME_Y_WIDE := 22
const FRAME_Y_CLASSIC := 14
const ARROW_GAP := 12
const ZONE_NAME_GAP := 8
const ACTS_ROW_GAP := 10
const ACT_ITEM_GAP := 16
const UNDERLINE_GAP := 1
const UNDERLINE_HEIGHT := 2
const HEADER_BOTTOM_PAD := 4
const HIT_PAD := 4

static var _remembered_scene: String = ""

var view_size: Vector2i = VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			if _background != null:
				_background.view_size = value
			if _touch_controls != null:
				_touch_controls.view_size = value
			_apply_layout()

var auto_step: bool = true
var auto_change_scene: bool = true
var main_menu_scene_path: String = MenuRoutes.MAIN_MENU_SCENE

var phase: Phase = Phase.SELECT
var fade_tick: int = 0
var pending_scene_path: String = ""
var selected_zone_index: int = 0
var selected_act_index: int = 0
var missing_assets: Array[String] = []

var _setup_done := false
var _is_mobile := false
var _settings: UserSettings = null
var _catalog_source: Array = ActCatalog.ZONES
var _check_scene_exists := true
var _visible_zones: Array[Dictionary] = []

var _background: MenuBackground = null
var _debug_label: UiText = null
var _frame_sprite: Sprite2D = null
var _thumb_sprite: Sprite2D = null
var _arrow_left: UiText = null
var _arrow_right: UiText = null
var _zone_name_text: UiText = null
var _acts_root: Node2D = null
var _act_nodes: Array[UiText] = []
var _underline_rect: ColorRect = null
var _header_sprite: Sprite2D = null
var _input_hints: UiInputHints = null
var _touch_controls: MenuTouchControls = null
var _fade_rect: ColorRect = null
var _thumb_cache: Dictionary = {}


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
	p_check_scenes: bool = true
) -> void:
	DebugLevelReturn.disarm()
	view_size = p_size if p_size.x > 0 and p_size.y > 0 else VIEW_WIDE
	_is_mobile = bool(p_mobile) if typeof(p_mobile) == TYPE_BOOL else TouchAvailability.is_mobile()
	_settings = p_settings if p_settings != null else UserSettings.active()
	_catalog_source = p_catalog if typeof(p_catalog) == TYPE_ARRAY else ActCatalog.ZONES
	_check_scene_exists = p_check_scenes
	phase = Phase.SELECT
	fade_tick = 0
	pending_scene_path = ""
	selected_zone_index = 0
	selected_act_index = 0
	missing_assets.clear()
	_thumb_cache.clear()

	_clear_children()
	_build_nodes()

	_setup_done = true
	refresh_catalog(true)
	_sync_controls_and_hints()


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
	if _background != null:
		_background.step()
	if _touch_controls != null:
		_touch_controls.step()
	if phase == Phase.FADE_OUT:
		fade_tick += 1
		_apply_fade_visuals()
		if fade_tick == FADE_OUT_TICKS:
			_finish_fade_out()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false
	if UiInput.is_emulated_mouse(event):
		return false
	if phase == Phase.FADE_OUT:
		return false

	var touch_was_visible := _touch_controls != null and _touch_controls.visible
	TouchAvailability.observe_input(event)
	UiInputHints.observe_input(event)
	_sync_controls_and_hints()

	if touch_was_visible and _touch_controls != null and _touch_controls.handle_input(event):
		return true

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch.device != InputEvent.DEVICE_ID_EMULATION:
			return _try_pointer(touch.position)
		return false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			return _try_pointer(mb.position)
		return false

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


func selected_zone_name() -> String:
	var z := current_zone()
	return str(z.get("nombre", "")) if not z.is_empty() else ""


func selected_act_name() -> String:
	var acts := current_zone_acts()
	if selected_act_index < 0 or selected_act_index >= acts.size():
		return ""
	return str((acts[selected_act_index] as Dictionary).get("nombre", ""))


func selected_act_scene() -> String:
	var acts := current_zone_acts()
	if selected_act_index < 0 or selected_act_index >= acts.size():
		return ""
	return str((acts[selected_act_index] as Dictionary).get("escena", ""))


func is_debug_label_visible() -> bool:
	return _debug_label != null and _debug_label.visible


func debug_label_node() -> UiText:
	return _debug_label


func frame_sprite() -> Sprite2D:
	return _frame_sprite


func thumb_sprite() -> Sprite2D:
	return _thumb_sprite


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


func underline_rect() -> ColorRect:
	return _underline_rect


func header_sprite() -> Sprite2D:
	return _header_sprite


func fade_rect() -> ColorRect:
	return _fade_rect


func input_hints() -> UiInputHints:
	return _input_hints


func touch_controls() -> MenuTouchControls:
	return _touch_controls


func act_hit_rect(index: int) -> Rect2:
	if index < 0 or index >= _act_nodes.size():
		return Rect2()
	var r := _text_rect(_act_nodes[index])
	if r.size == Vector2.ZERO:
		return Rect2()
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
	var hr := _header_rect()
	if hr.size != Vector2.ZERO:
		out.append(hr)
	if _input_hints != null and _input_hints.visible:
		for r in _input_hints.visible_rects():
			out.append(r)
	if _touch_controls != null and _touch_controls.visible:
		for r in _touch_controls.occupied_rects():
			out.append(r)
	return out


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_act_nodes.clear()
	_background = null
	_debug_label = null
	_frame_sprite = null
	_thumb_sprite = null
	_arrow_left = null
	_arrow_right = null
	_zone_name_text = null
	_acts_root = null
	_underline_rect = null
	_header_sprite = null
	_input_hints = null
	_touch_controls = null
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

	_frame_sprite = _make_sprite(self, "ZoneFrame", _load_texture(UiStyle.MENU_ZONE_FRAME_PATH))
	_thumb_sprite = _make_sprite(self, "ZoneThumb", null)

	_arrow_left = UiText.new()
	_arrow_left.name = "ArrowLeft"
	_arrow_left.text = "<"
	_arrow_left.selected = true
	_arrow_left.align = UiText.Align.LEFT
	_arrow_left.visible = false
	add_child(_arrow_left)

	_arrow_right = UiText.new()
	_arrow_right.name = "ArrowRight"
	_arrow_right.text = ">"
	_arrow_right.selected = true
	_arrow_right.align = UiText.Align.LEFT
	_arrow_right.visible = false
	add_child(_arrow_right)

	_zone_name_text = UiText.new()
	_zone_name_text.name = "ZoneName"
	_zone_name_text.selected = false
	_zone_name_text.align = UiText.Align.CENTER
	add_child(_zone_name_text)

	_acts_root = Node2D.new()
	_acts_root.name = "Acts"
	add_child(_acts_root)

	_underline_rect = ColorRect.new()
	_underline_rect.name = "ActUnderline"
	_underline_rect.color = _underline_color()
	_underline_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_underline_rect.visible = false
	add_child(_underline_rect)

	_header_sprite = _make_sprite(self, "Header", _load_texture(UiStyle.ACT_SELECT_HEADER_PATH))

	_input_hints = UiInputHints.new()
	_input_hints.name = "InputHints"
	add_child(_input_hints)

	_touch_controls = MenuTouchControls.new()
	_touch_controls.name = "MenuTouchControls"
	add_child(_touch_controls)
	_touch_controls.setup(view_size, _settings)
	_touch_controls.action_event_fallback.connect(_on_touch_fallback_event)
	for path in _touch_controls.missing_assets:
		if not missing_assets.has(path):
			missing_assets.append(path)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "WhiteFade"
	_fade_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_fade_rect.position = Vector2.ZERO
	_fade_rect.size = Vector2(view_size)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	add_child(_fade_rect)


func _on_touch_fallback_event(ev: InputEventAction) -> void:
	handle_input(ev)


func _rebuild_zone_view() -> void:
	for node in _act_nodes:
		if is_instance_valid(node):
			_acts_root.remove_child(node)
			node.free()
	_act_nodes.clear()

	var has_zones := not _visible_zones.is_empty()
	_frame_sprite.visible = has_zones
	_thumb_sprite.visible = has_zones
	_zone_name_text.visible = has_zones
	var show_arrows := _visible_zones.size() > 1
	_arrow_left.visible = show_arrows
	_arrow_right.visible = show_arrows

	if not has_zones:
		_thumb_sprite.texture = null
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

	for i in acts.size():
		var act: Dictionary = acts[i]
		var label := UiText.new()
		label.name = "Act_%d" % i
		label.text = str(act.get("nombre", ""))
		label.align = UiText.Align.LEFT
		_acts_root.add_child(label)
		_act_nodes.append(label)

	_apply_act_selection_visuals()


func _apply_layout() -> void:
	if not _setup_done:
		return

	if _debug_label != null:
		_debug_label.position = Vector2(DEBUG_POS)

	if _header_sprite != null and _header_sprite.texture != null:
		var tex_size := _header_sprite.texture.get_size()
		@warning_ignore("integer_division")
		var hx := int((view_size.x - int(tex_size.x)) / 2)
		_header_sprite.position = Vector2(hx, _header_top_y())

	var frame_w := int(_frame_sprite.texture.get_width()) if _frame_sprite != null and _frame_sprite.texture != null else FRAME_SIZE.x
	var frame_h := int(_frame_sprite.texture.get_height()) if _frame_sprite != null and _frame_sprite.texture != null else FRAME_SIZE.y
	@warning_ignore("integer_division")
	var frame_x := (view_size.x - frame_w) / 2
	var frame_y := FRAME_Y_CLASSIC if _is_classic_view() else FRAME_Y_WIDE

	if _frame_sprite != null:
		_frame_sprite.position = Vector2(frame_x, frame_y)
	if _thumb_sprite != null:
		_thumb_sprite.position = Vector2(frame_x + THUMB_OFFSET.x, frame_y + THUMB_OFFSET.y)

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	@warning_ignore("integer_division")
	var arrow_y := frame_y + (frame_h - text_h) / 2
	if _arrow_left != null:
		var lw := UiText.text_width(_arrow_left.text)
		_arrow_left.position = Vector2(frame_x - ARROW_GAP - lw, arrow_y)
	if _arrow_right != null:
		_arrow_right.position = Vector2(frame_x + frame_w + ARROW_GAP, arrow_y)

	var zone_y := frame_y + frame_h + ZONE_NAME_GAP
	if _zone_name_text != null:
		@warning_ignore("integer_division")
		_zone_name_text.position = Vector2(view_size.x / 2, zone_y)

	var acts_y := zone_y + text_h + ACTS_ROW_GAP
	var total_w := 0
	for i in _act_nodes.size():
		if i > 0:
			total_w += ACT_ITEM_GAP
		total_w += UiText.text_width(_act_nodes[i].text)

	@warning_ignore("integer_division")
	var cursor_x := (view_size.x - total_w) / 2
	for i in _act_nodes.size():
		var node := _act_nodes[i]
		node.position = Vector2(cursor_x, acts_y)
		cursor_x += UiText.text_width(node.text) + ACT_ITEM_GAP

	_apply_act_selection_visuals()

	if _fade_rect != null:
		_fade_rect.size = Vector2(view_size)
	if _input_hints != null:
		_input_hints.layout(view_size, _header_rect())


func _apply_act_selection_visuals() -> void:
	if _act_nodes.is_empty():
		if _underline_rect != null:
			_underline_rect.visible = false
		return
	selected_act_index = clampi(selected_act_index, 0, _act_nodes.size() - 1)
	for i in _act_nodes.size():
		_act_nodes[i].selected = (i == selected_act_index)

	var sel_node := _act_nodes[selected_act_index]
	var sel_w := UiText.text_width(sel_node.text)
	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	if _underline_rect != null:
		_underline_rect.visible = sel_w > 0
		_underline_rect.color = _underline_color()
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
	if _touch_controls != null:
		_touch_controls.sync_visibility()
	var touch_shown := _touch_controls != null and _touch_controls.visible
	if _input_hints != null:
		_input_hints.visible = (not _is_mobile) and (not touch_shown)
		if _input_hints.visible:
			_input_hints.layout(view_size, _header_rect())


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
		return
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


func _move_zone(delta: int) -> void:
	if _visible_zones.size() <= 1:
		return
	selected_zone_index = posmod(selected_zone_index + delta, _visible_zones.size())
	var acts := current_zone_acts()
	selected_act_index = clampi(selected_act_index, 0, maxi(acts.size() - 1, 0))
	_remember_current()
	_rebuild_zone_view()
	_apply_layout()


func _try_pointer(pos: Vector2) -> bool:
	if arrows_visible():
		if arrow_left_hit_rect().has_point(pos):
			_move_zone(-1)
			return true
		if arrow_right_hit_rect().has_point(pos):
			_move_zone(1)
			return true
	for i in _act_nodes.size():
		if act_hit_rect(i).has_point(pos):
			selected_act_index = i
			_remember_current()
			_apply_act_selection_visuals()
			return true
	return false


func _start_selected_act() -> bool:
	var target := selected_act_scene()
	if target == "":
		return false
	_remember_current()
	pending_scene_path = target
	phase = Phase.FADE_OUT
	fade_tick = 0
	_apply_fade_visuals()
	return true


func _finish_fade_out() -> void:
	var target := pending_scene_path
	if target == "":
		return
	if is_inside_tree():
		DebugLevelReturn.arm_for_level(get_tree())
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


func _header_top_y() -> int:
	var h := int(_header_sprite.texture.get_height()) if _header_sprite != null and _header_sprite.texture != null else 14
	return view_size.y - h - HEADER_BOTTOM_PAD


func _header_rect() -> Rect2:
	if _header_sprite == null or _header_sprite.texture == null:
		return Rect2()
	return Rect2(_header_sprite.position, _header_sprite.texture.get_size())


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
