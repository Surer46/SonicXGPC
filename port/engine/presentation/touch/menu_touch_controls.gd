class_name MenuTouchControls
extends Node2D
## Controles táctiles para pantallas de menú (menú principal y Opciones) (A85).
##
## Reutiliza la geometría, texturas y ajustes de TouchLayout / UserSettings /
## TouchAvailability: palanca en 4 direcciones (la dominante) y dos botones
## (salto = OK, vacio en el sitio de super = BACK) con su nombre encima en
## UiText. Envía InputEventAction mediante Input.parse_input_event (pulsar y
## soltar), con repetición de palanca a los 20 ticks y después cada 6.

## Solo se emite cuando el nodo no está en un SceneTree vivo (pruebas unitarias
## sin árbol), para que handle_input() de la pantalla reciba la acción.
signal action_event_fallback(event: InputEventAction)

const STICK_ACTIONS := TouchControls.STICK_ACTIONS

var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			_apply_layout()

var suppressed: bool = false:
	set(value):
		if suppressed == value:
			return
		suppressed = value
		if suppressed:
			release_all()
		_sync_visibility()

var missing_assets: Array[String] = []

var _setup_done := false
var _settings: UserSettings = null
var _root: Node2D = null
var _stick_node: Node2D = null
var _stick_base: Sprite2D = null
var _stick_knob: Sprite2D = null
var _stick_arrows: Dictionary = {}
## button_id -> {def, sprite, label, tex_normal, tex_pressed, fingers, rect, label_rect}
var _buttons: Dictionary = {}
var _stick_rect: Rect2i = Rect2i()

var _stick_finger: int = -1
var _stick_sector: int = -1
var _stick_knob_offset: Vector2 = Vector2.ZERO
var _active_dir: String = ""
var _repeat_ticks: int = 0
var _repeating: bool = false


func setup(p_view_size: Vector2i = UiStyle.MENU_VIEW_WIDE, p_settings: UserSettings = null) -> void:
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else UiStyle.MENU_VIEW_WIDE
	_settings = p_settings if p_settings != null else UserSettings.active()
	missing_assets.clear()
	release_all()
	_clear_nodes()
	_build_nodes()
	_setup_done = true
	UserSettings.subscribe(self, apply_settings)
	apply_settings()


func apply_settings() -> void:
	if not _setup_done:
		return
	var s := _settings if _settings != null else UserSettings.active()
	var alpha := clampf(float(s.touch_opacity) / 100.0, 0.0, 1.0)
	if _root != null:
		_root.modulate = Color(1.0, 1.0, 1.0, alpha)
	_apply_layout()
	_sync_visibility()


func sync_visibility() -> void:
	_sync_visibility()


func step() -> void:
	if not _setup_done or not visible or suppressed or _active_dir == "":
		return
	_repeat_ticks += 1
	if not _repeating:
		if _repeat_ticks >= TouchLayout.MENU_REPEAT_DELAY_TICKS:
			_repeating = true
			_repeat_ticks = 0
			_dispatch_action(STICK_ACTIONS[_active_dir])
	else:
		if _repeat_ticks >= TouchLayout.MENU_REPEAT_INTERVAL_TICKS:
			_repeat_ticks = 0
			_dispatch_action(STICK_ACTIONS[_active_dir])


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or event == null:
		return false

	_sync_visibility()
	if not visible or suppressed:
		return false

	if not TouchAvailability.is_real_touch_event(event):
		return false

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _stick_finger == -1 and Rect2(_stick_rect).has_point(touch.position):
				_stick_finger = touch.index
				_update_stick(touch.position)
				return true
			for id in _buttons.keys():
				var entry: Dictionary = _buttons[id]
				var rect: Rect2i = entry["rect"]
				if Rect2(rect).has_point(touch.position):
					var fingers: Array = entry["fingers"]
					var was_empty := fingers.is_empty()
					if not fingers.has(touch.index):
						fingers.append(touch.index)
					_sync_button_visual(entry)
					if was_empty:
						_dispatch_action(entry["def"]["action"])
					return true
			return false
		else:
			if touch.index == _stick_finger:
				_stick_finger = -1
				_reset_stick()
				return true
			for id in _buttons.keys():
				var entry: Dictionary = _buttons[id]
				var fingers: Array = entry["fingers"]
				if fingers.has(touch.index):
					fingers.erase(touch.index)
					_sync_button_visual(entry)
					return true
			return false

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _stick_finger:
			_update_stick(drag.position)
			return true

	return false


func release_all() -> void:
	_stick_finger = -1
	_reset_stick()
	for id in _buttons.keys():
		var entry: Dictionary = _buttons[id]
		(entry["fingers"] as Array).clear()
		_sync_button_visual(entry)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			release_all()


func _exit_tree() -> void:
	release_all()


func piece_rect(piece_id: String) -> Rect2i:
	if piece_id == TouchLayout.STICK_ID:
		return _stick_rect
	if _buttons.has(piece_id):
		return _buttons[piece_id]["rect"]
	return Rect2i()


func button_label_node(piece_id: String) -> UiText:
	if _buttons.has(piece_id):
		return _buttons[piece_id]["label"] as UiText
	return null


func active_direction() -> String:
	return _active_dir


func stick_knob_offset() -> Vector2:
	return _stick_knob_offset


func occupied_rects() -> Array[Rect2]:
	if not visible or suppressed:
		return []
	return compute_occupied_rects(view_size, _settings if _settings != null else UserSettings.active())


static func compute_occupied_rects(p_view: Vector2i, p_settings: UserSettings) -> Array[Rect2]:
	var s := p_settings if p_settings != null else UserSettings.active()
	var aspect := ScreenMode.aspect_for_width(p_view.x)
	var bounds := Rect2i(Vector2i.ZERO, p_view)
	var out: Array[Rect2] = []

	var stick_eff := s.effective_touch_size(aspect, TouchLayout.STICK_ID)
	var stick_base := TouchLayout.base_rect_for(TouchLayout.STICK_ID, p_view, stick_eff)
	var stick_off := TouchLayout.clamp_offset(stick_base, s.touch_offset(aspect, TouchLayout.STICK_ID), bounds)
	out.append(Rect2(stick_base.position + stick_off, stick_base.size))

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	for def in TouchLayout.MENU_BUTTON_DEFS:
		var layout_id := str(def["layout_id"])
		var b_eff := s.effective_touch_size(aspect, layout_id)
		var b_base := TouchLayout.base_rect_for(layout_id, p_view, b_eff)
		var b_off := TouchLayout.clamp_offset(b_base, s.touch_offset(aspect, layout_id), bounds)
		var b_rect := Rect2(b_base.position + b_off, b_base.size)
		var lbl_w := UiText.text_width(str(def["label"]))
		var lbl_x := floorf(b_rect.position.x + b_rect.size.x * 0.5 - float(lbl_w) * 0.5)
		var lbl_y := floorf(b_rect.position.y + (b_rect.size.y - float(text_h)) * 0.5)
		var lbl_rect := Rect2(lbl_x, lbl_y, float(lbl_w), float(text_h))
		out.append(b_rect.merge(lbl_rect))
	return out


func _clear_nodes() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_root = null
	_stick_node = null
	_stick_base = null
	_stick_knob = null
	_stick_arrows.clear()
	_buttons.clear()


func _build_nodes() -> void:
	_root = Node2D.new()
	_root.name = "MenuTouchRoot"
	add_child(_root)

	_stick_node = Node2D.new()
	_stick_node.name = "Stick"
	_root.add_child(_stick_node)

	_stick_base = _make_sprite("Base", _load_texture(TouchLayout.STICK_TEXTURES["base"]), _stick_node)
	_stick_knob = _make_sprite("Knob", _load_texture(TouchLayout.STICK_TEXTURES["knob"]), _stick_node)

	for dir_name in ["up", "down", "left", "right"]:
		var arrow := _make_sprite("Arrow_%s" % dir_name, _load_texture(TouchLayout.STICK_TEXTURES[dir_name]), _stick_node)
		arrow.visible = false
		_stick_arrows[dir_name] = arrow

	for def in TouchLayout.MENU_BUTTON_DEFS:
		var id := str(def["id"])
		var tex_normal := _load_texture(str(def["texture"]))
		var tex_pressed := _load_texture(str(def["texture_pressed"]))
		var sprite := _make_sprite("Button_%s" % id, tex_normal, _root)
		var label := UiText.new()
		label.name = "Label_%s" % id
		label.text = str(def["label"])
		label.align = UiText.Align.CENTER
		_root.add_child(label)
		_buttons[id] = {
			"def": def,
			"sprite": sprite,
			"label": label,
			"tex_normal": tex_normal,
			"tex_pressed": tex_pressed,
			"fingers": [],
			"rect": Rect2i(),
		}

	_reset_stick_visuals()


func _make_sprite(node_name: String, tex: Texture2D, parent: Node) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = node_name
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture = tex
	parent.add_child(s)
	return s


func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		missing_assets.append(path)
		push_error("MenuTouchControls: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


func _apply_layout() -> void:
	var s := _settings if _settings != null else UserSettings.active()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	var bounds := Rect2i(Vector2i.ZERO, view_size)

	var stick_eff := s.effective_touch_size(aspect, TouchLayout.STICK_ID)
	var stick_scale := TouchLayout.scale_factor(stick_eff)
	var stick_base_rect := TouchLayout.base_rect_for(TouchLayout.STICK_ID, view_size, stick_eff)
	var stick_off := TouchLayout.clamp_offset(stick_base_rect, s.touch_offset(aspect, TouchLayout.STICK_ID), bounds)
	_stick_rect = Rect2i(stick_base_rect.position + stick_off, stick_base_rect.size)
	if _stick_node != null:
		_stick_node.position = Vector2(_stick_rect.position)
		_stick_node.scale = Vector2(stick_scale, stick_scale)

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	for id in _buttons.keys():
		var entry: Dictionary = _buttons[id]
		var layout_id := str(entry["def"]["layout_id"])
		var b_eff := s.effective_touch_size(aspect, layout_id)
		var b_scale := TouchLayout.scale_factor(b_eff)
		var b_base := TouchLayout.base_rect_for(layout_id, view_size, b_eff)
		var b_off := TouchLayout.clamp_offset(b_base, s.touch_offset(aspect, layout_id), bounds)
		var b_rect := Rect2i(b_base.position + b_off, b_base.size)
		entry["rect"] = b_rect
		var sprite: Sprite2D = entry["sprite"]
		sprite.position = Vector2(b_rect.position)
		sprite.scale = Vector2(b_scale, b_scale)
		var label: UiText = entry["label"]
		@warning_ignore("integer_division")
		var cx := b_rect.position.x + b_rect.size.x / 2
		@warning_ignore("integer_division")
		var cy := b_rect.position.y + (b_rect.size.y - text_h) / 2
		label.position = Vector2(cx, cy)


func _sync_visibility() -> void:
	var should_show := (not suppressed) and TouchAvailability.should_show_controls()
	if visible != should_show:
		visible = should_show
		if not visible:
			release_all()


func _update_stick(pos: Vector2) -> void:
	var s := _settings if _settings != null else UserSettings.active()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	var scale_f := TouchLayout.scale_factor(s.effective_touch_size(aspect, TouchLayout.STICK_ID))
	var center := Vector2(_stick_rect.position) + Vector2(_stick_rect.size) * 0.5
	var local_delta := (pos - center) / maxf(scale_f, 0.01)
	var dist := local_delta.length()
	var is_directional := s.touch_stick_mode == TouchLayout.StickMode.DIRECTIONAL

	var next_dir := ""
	if dist >= TouchLayout.STICK_DEADZONE:
		var angle := atan2(local_delta.y, local_delta.x)
		if is_directional:
			if _stick_sector < 0:
				_stick_sector = posmod(roundi(angle / (PI / 2.0)), 4)
			else:
				var sector_center := float(_stick_sector) * (PI / 2.0)
				var diff := absf(wrapf(angle - sector_center, -PI, PI))
				if diff >= (PI / 4.0) + deg_to_rad(TouchLayout.STICK_HYSTERESIS_DEG):
					_stick_sector = posmod(roundi(angle / (PI / 2.0)), 4)
			var snap_ang := float(_stick_sector) * (PI / 2.0)
			_stick_knob_offset = Vector2(cos(snap_ang), sin(snap_ang)) * TouchLayout.STICK_MAX_TRAVEL
			match _stick_sector:
				0: next_dir = "right"
				1: next_dir = "down"
				2: next_dir = "left"
				3: next_dir = "up"
		else:
			if dist > TouchLayout.STICK_MAX_TRAVEL:
				_stick_knob_offset = local_delta.normalized() * TouchLayout.STICK_MAX_TRAVEL
			else:
				_stick_knob_offset = local_delta
			if absf(local_delta.x) >= absf(local_delta.y):
				next_dir = "right" if local_delta.x > 0.0 else "left"
			else:
				next_dir = "down" if local_delta.y > 0.0 else "up"
	else:
		_stick_sector = -1
		_stick_knob_offset = Vector2.ZERO if is_directional else local_delta

	if next_dir != _active_dir:
		_active_dir = next_dir
		_repeat_ticks = 0
		_repeating = false
		_update_stick_visuals()
		if _active_dir != "":
			_dispatch_action(STICK_ACTIONS[_active_dir])
	else:
		_update_stick_visuals()


func _reset_stick() -> void:
	_stick_sector = -1
	_active_dir = ""
	_repeat_ticks = 0
	_repeating = false
	_reset_stick_visuals()


func _reset_stick_visuals() -> void:
	_stick_knob_offset = Vector2.ZERO
	_update_stick_visuals()


func _update_stick_visuals() -> void:
	if _stick_knob != null:
		var rest := Vector2(
			(TouchLayout.STICK_BASE_SIZE.x - TouchLayout.STICK_KNOB_SIZE.x) * 0.5,
			(TouchLayout.STICK_BASE_SIZE.y - TouchLayout.STICK_KNOB_SIZE.y) * 0.5
		)
		_stick_knob.position = Vector2(roundi(rest.x + _stick_knob_offset.x), roundi(rest.y + _stick_knob_offset.y))
	for dir_name in _stick_arrows.keys():
		(_stick_arrows[dir_name] as Sprite2D).visible = (dir_name == _active_dir)


func _sync_button_visual(entry: Dictionary) -> void:
	var pressed := not (entry["fingers"] as Array).is_empty()
	var sprite: Sprite2D = entry["sprite"]
	if sprite != null:
		sprite.texture = entry["tex_pressed"] if pressed else entry["tex_normal"]
	var label: UiText = entry["label"]
	if label != null:
		label.selected = pressed


func _dispatch_action(action: StringName) -> void:
	if action == &"" or not InputMap.has_action(action):
		return
	var ev_press := InputEventAction.new()
	ev_press.action = action
	ev_press.pressed = true
	var ev_release := InputEventAction.new()
	ev_release.action = action
	ev_release.pressed = false

	var live_tree := is_inside_tree() and get_tree() != null and get_tree().root != null and get_tree().root.is_inside_tree()
	Input.parse_input_event(ev_press)
	Input.parse_input_event(ev_release)
	if not live_tree:
		action_event_fallback.emit(ev_press)
