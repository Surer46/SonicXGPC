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
## Las 4 direcciones de la palanca de menú, desde la derecha en sentido horario.
const SECTOR_DIRS: Array[String] = ["right", "down", "left", "up"]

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
var _rig := TouchRig.new(missing_assets, "MenuTouchControls")
## button_id -> {def, sprite, label, tex_normal, tex_pressed, fingers, rect, label_rect}
var _buttons: Dictionary = {}

var _stick_finger: int = -1
var _stick_sector: int = -1
var _active_dir: String = ""
var _repeat_ticks: int = 0
var _repeating: bool = false


func setup(p_view_size: Vector2i = UiStyle.MENU_VIEW_WIDE, p_settings: UserSettings = null) -> void:
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else UiStyle.MENU_VIEW_WIDE
	_rig.settings = p_settings if p_settings != null else UserSettings.active()
	missing_assets.clear()
	release_all()
	_rig.clear(self)
	_buttons.clear()
	_build_nodes()
	_setup_done = true
	UserSettings.subscribe(self, apply_settings)
	apply_settings()


func apply_settings() -> void:
	if not _setup_done:
		return
	# Otro estilo: fuera dedos antes de cambiar las imágenes (A506).
	if _rig.style_changed():
		release_all()
		_rig.apply_style()
		_load_button_textures()
		_update_stick_visuals()
	_rig.apply_opacity()
	_apply_layout()
	_sync_visibility()


func sync_visibility() -> void:
	_sync_visibility()


func _process(delta: float) -> void:
	if _setup_done and _rig.area_changed(view_size):
		_apply_layout()
	if _rig.motion.advance(delta):
		_update_stick_visuals()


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
			if _stick_finger == -1 and Rect2(_rig.stick_rect).has_point(touch.position):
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
	_reset_stick(true)
	for id in _buttons.keys():
		var entry: Dictionary = _buttons[id]
		(entry["fingers"] as Array).clear()
		_sync_button_visual(entry)


func _notification(what: int) -> void:
	if _rig.handle_notification(what):
		release_all()


func _exit_tree() -> void:
	release_all()
	_rig.release_mirror()


## Copia en alta definición de los controles (A209).
func hd_mirror() -> HdLayer.Mirror:
	return _rig.hd_mirror


## Los rótulos se quedan en la vista del juego y van por encima de la capa.
func _label_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var text_h := float(UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
	for entry: Dictionary in _buttons.values():
		var label: UiText = entry["label"]
		var box := Rect2(label.align_offset_x(), 0.0, UiText.text_width(label.text), text_h)
		out.append(HdLayer.transform_of(label) * box)
	return out


func piece_rect(piece_id: String) -> Rect2i:
	if piece_id == TouchLayout.STICK_ID:
		return _rig.stick_rect
	if _buttons.has(piece_id):
		return _buttons[piece_id]["rect"]
	return Rect2i()


func active_direction() -> String:
	return _active_dir


## Destino de la perilla (lo que manda la palanca); lo usan las pruebas que ya
## existían. La posición dibujada, suavizada, está en stick_knob_drawn_offset().
func stick_knob_offset() -> Vector2:
	return _rig.motion.target()


## Posición dibujada de la perilla, con decimales y suavizada (A194).
func stick_knob_drawn_offset() -> Vector2:
	return _rig.motion.drawn()


func occupied_rects() -> Array[Rect2]:
	if not visible or suppressed:
		return []
	return compute_occupied_rects(view_size, _rig.current_settings())


static func compute_occupied_rects(p_view: Vector2i, p_settings: UserSettings) -> Array[Rect2]:
	var s := p_settings if p_settings != null else UserSettings.active()
	var aspect := ScreenMode.aspect_for_width(p_view.x)
	var safe := ScreenMode.safe_rect(p_view)
	var bounds := ScreenMode.controls_rect(p_view)
	var out: Array[Rect2] = []

	var stick_eff := s.effective_touch_size(aspect, TouchLayout.STICK_ID)
	out.append(Rect2(_placed_rect(TouchLayout.STICK_ID, stick_eff, safe, bounds, s, aspect)))

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	for def in TouchLayout.MENU_BUTTON_DEFS:
		var layout_id := str(def["layout_id"])
		var b_eff := s.effective_touch_size(aspect, layout_id)
		var b_rect := Rect2(_placed_rect(layout_id, b_eff, safe, bounds, s, aspect))
		var lbl_w := UiText.text_width(str(def["label"]))
		var lbl_x := floorf(b_rect.position.x + b_rect.size.x * 0.5 - float(lbl_w) * 0.5)
		var lbl_y := floorf(b_rect.position.y + (b_rect.size.y - float(text_h)) * 0.5)
		var lbl_rect := Rect2(lbl_x, lbl_y, float(lbl_w), float(text_h))
		out.append(b_rect.merge(lbl_rect))
	return out


## Sitio de una pieza: anclada a los bordes del área segura, más el ajuste del
## usuario sin salirse de los límites de controles (franjas incluidas).
static func _placed_rect(
	piece_id: String, size_percent: int, safe: Rect2i, bounds: Rect2i, s: UserSettings, aspect: ScreenMode.Aspect
) -> Rect2i:
	var rect := TouchLayout.base_rect_for(piece_id, safe.size, size_percent)
	rect.position += safe.position
	rect.position += TouchLayout.clamp_offset(rect, s.touch_offset(aspect, piece_id), bounds)
	return rect


func _build_nodes() -> void:
	_rig.build(self, "MenuTouchRoot")
	for def in TouchLayout.MENU_BUTTON_DEFS:
		var id := str(def["id"])
		var sprite := _rig.make_sprite("Button_%s" % id, null, _rig.root)
		var label := UiText.new()
		label.name = "Label_%s" % id
		label.text = str(def["label"])
		label.align = UiText.Align.CENTER
		_rig.root.add_child(label)
		_buttons[id] = {
			"def": def,
			"sprite": sprite,
			"label": label,
			"tex_normal": null,
			"tex_pressed": null,
			"fingers": [],
			"rect": Rect2i(),
		}

	_load_button_textures()
	_rig.relayout_stick()
	_update_stick_visuals()
	_rig.mirror(_label_rects)


## Las imágenes de los botones en el estilo actual.
func _load_button_textures() -> void:
	for entry: Dictionary in _buttons.values():
		entry["tex_normal"] = _rig.texture(str(entry["def"]["texture"]))
		entry["tex_pressed"] = _rig.texture(str(entry["def"]["texture_pressed"]))
		_sync_button_visual(entry)


func _apply_layout() -> void:
	var s := _rig.current_settings()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	_rig.read_area(view_size)
	var safe := _rig.safe_rect
	var bounds := _rig.controls_rect

	var stick_eff := s.effective_touch_size(aspect, TouchLayout.STICK_ID)
	_rig.place_stick(_placed_rect(TouchLayout.STICK_ID, stick_eff, safe, bounds, s, aspect), stick_eff)

	var text_h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	for id in _buttons.keys():
		var entry: Dictionary = _buttons[id]
		var layout_id := str(entry["def"]["layout_id"])
		var b_eff := s.effective_touch_size(aspect, layout_id)
		var b_scale := TouchLayout.scale_factor(b_eff)
		var b_rect := _placed_rect(layout_id, b_eff, safe, bounds, s, aspect)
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

	# Cambió la disposición o el modo: sin animación pendiente (A194, A223).
	# No se toca la dirección activa: el dedo y las acciones siguen como estaban.
	_rig.relayout_stick()
	_update_stick_visuals()


func _sync_visibility() -> void:
	var should_show := (not suppressed) and TouchAvailability.should_show_controls()
	if visible != should_show:
		visible = should_show
		if not visible:
			release_all()


func _update_stick(pos: Vector2) -> void:
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	var size_percent := _rig.current_settings().effective_touch_size(aspect, TouchLayout.STICK_ID)
	var local_delta := _rig.stick_delta(pos, size_percent)
	var dist := local_delta.length()
	var is_directional := _rig.is_directional()

	var next_dir := ""
	var free_knob := local_delta.limit_length(TouchLayout.STICK_MAX_TRAVEL)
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
			next_dir = SECTOR_DIRS[_stick_sector]
		else:
			if absf(local_delta.x) >= absf(local_delta.y):
				next_dir = "right" if local_delta.x > 0.0 else "left"
			else:
				next_dir = "down" if local_delta.y > 0.0 else "up"
	else:
		_stick_sector = -1

	var snapped_knob := StickMotion.snapped_offset(SECTOR_DIRS.find(next_dir), SECTOR_DIRS.size())
	_rig.motion.aim(free_knob, snapped_knob, is_directional)
	if next_dir != _active_dir:
		_active_dir = next_dir
		_repeat_ticks = 0
		_repeating = false
		_update_stick_visuals()
		if _active_dir != "":
			_dispatch_action(STICK_ACTIONS[_active_dir])
	else:
		_update_stick_visuals()


## Suelta la palanca; snap = sin animación (TouchRig.release_stick).
func _reset_stick(snap := false) -> void:
	_stick_sector = -1
	_active_dir = ""
	_repeat_ticks = 0
	_repeating = false
	_rig.release_stick(snap)
	_update_stick_visuals()


func _update_stick_visuals() -> void:
	_rig.draw_knob()
	_rig.light_stick({_active_dir: true})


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
