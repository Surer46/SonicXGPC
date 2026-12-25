class_name TouchControls
extends CanvasLayer
## Controles táctiles en el nivel (A78): palanca de Better Touch Controls y
## botones de Refined MTC (arte exportado en port/assets/ui/tactil/).
##
## SOLO PRESENTACIÓN Y ENTRADA: dispara las mismas acciones de InputMap
## (move_up, move_down, move_left, move_right, jump) mediante Input.action_press
## y Input.action_release. El jugador no distingue origen táctil de teclado o mando
## (regla 6d). Multitáctil: la palanca y los botones funcionan a la vez.

## Un botón táctil del nivel acaba de pulsarse.
signal action_pressed(action: StringName)

const TOUCH_LAYER := 15
const STICK_ACTIONS := {
	"up": &"move_up",
	"down": &"move_down",
	"left": &"move_left",
	"right": &"move_right",
}

var view_size: Vector2i = UiStyle.MENU_VIEW_WIDE:
	set(value):
		if value.x <= 0 or value.y <= 0:
			return
		view_size = value
		if _setup_done:
			_apply_layout()

## En el editor de posiciones se muestran siempre sin disparar acciones.
var preview_mode: bool = false:
	set(value):
		if preview_mode == value:
			return
		preview_mode = value
		if preview_mode:
			release_all()
		if _setup_done:
			_apply_layout()
		_sync_visibility()

## Ocultos durante la tarjeta de acto u otras pantallas que bloquean el control.
var suppressed: bool = false:
	set(value):
		if suppressed == value:
			return
		suppressed = value
		if suppressed:
			release_all()
		_sync_visibility()

## Desplazamientos y tamaños temporales (piece_id -> Vector2i / int) para vista previa del editor.
var override_offsets: Dictionary = {}
var override_sizes: Dictionary = {}
## Anclajes pedidos por la escena actual (piece_id -> {anchor, margin}); vacío en niveles normales.
var piece_anchor_overrides: Dictionary = {}
## Piezas ocultas por la escena actual fuera de preview_mode.
var hidden_pieces: Array[String] = []
var missing_assets: Array[String] = []

## Zonas de la vista con algo dibujado encima de los controles (el editor).
var cover_rects: Array[Rect2] = []

var _hd_mirror: HdLayer.Mirror = null
var _setup_done := false
var _settings: UserSettings = null
var _root: Node2D = null
var _stick_node: Node2D = null
var _stick_base: Sprite2D = null
var _stick_knob: Sprite2D = null
var _stick_arrows: Dictionary = {}
## button_id -> {def, sprite, tex_normal, tex_pressed, fingers, enabled, rect}
var _buttons: Dictionary = {}
var _stick_rect: Rect2i = Rect2i()
## Área segura para las posiciones de fábrica (A167).
var _safe_rect := Rect2i()
## Pantalla completa en coordenadas de la vista (franjas incluidas) para limitar el ajuste.
var _controls_rect := Rect2i()

var _stick_finger: int = -1
var _stick_sector: int = -1
var _stick_motion := StickMotion.new()
var _stick_dirs: Dictionary = {"up": false, "down": false, "left": false, "right": false}
var _pressed_actions: Dictionary = {}
var _swap_use := CharacterMoves.SwapUse.NONE


func _init() -> void:
	layer = TOUCH_LAYER
	visibility_changed.connect(_on_visibility_changed)


func setup(p_view_size: Vector2i = UiStyle.MENU_VIEW_WIDE, p_settings: UserSettings = null, p_preview := false) -> void:
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else UiStyle.MENU_VIEW_WIDE
	_settings = p_settings if p_settings != null else UserSettings.active()
	preview_mode = p_preview
	missing_assets.clear()
	release_all()
	_clear_nodes()
	_build_nodes()
	_setup_done = true
	UserSettings.subscribe(self, apply_settings)
	ScreenOccupancy.register(self)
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


func set_override_offsets(offsets: Dictionary) -> void:
	override_offsets = offsets.duplicate()
	if _setup_done:
		_apply_layout()


func set_override_sizes(sizes: Dictionary) -> void:
	override_sizes = sizes.duplicate()
	if _setup_done:
		_apply_layout()


func set_override_layout(offsets: Dictionary, sizes: Dictionary) -> void:
	override_offsets = offsets.duplicate()
	override_sizes = sizes.duplicate()
	if _setup_done:
		_apply_layout()


func set_piece_anchor(piece_id: String, anchor: String, margin: Vector2i) -> void:
	piece_anchor_overrides[piece_id] = {"anchor": anchor, "margin": margin}
	if _setup_done:
		_apply_layout()


func clear_piece_anchor(piece_id: String) -> void:
	piece_anchor_overrides.erase(piece_id)
	if _setup_done:
		_apply_layout()


func set_hidden_pieces(ids: Array[String]) -> void:
	hidden_pieces = ids.duplicate()
	if _setup_done:
		_apply_layout()


## Uso actual del botón de cambio: sin uso se esconde y suelta su acción.
func set_swap_use(use: CharacterMoves.SwapUse) -> void:
	if use == _swap_use:
		return
	_swap_use = use
	for entry: Dictionary in _buttons.values():
		if TouchLayout.is_situational(entry["def"]):
			_refresh_button(entry)


## Disponibilidad, visibilidad e imágenes de un botón según el modo y el uso.
func _refresh_button(entry: Dictionary) -> void:
	var def: Dictionary = entry["def"]
	var enabled := TouchLayout.is_button_enabled(def)
	if not preview_mode and hidden_pieces.has(str(def["id"])):
		enabled = false
	var paths := [str(def["texture"]), str(def["texture_pressed"])]
	if TouchLayout.is_situational(def) and not preview_mode:
		var uses: Dictionary = def["uses"]
		enabled = enabled and uses.has(_swap_use)
		# Sin las imágenes del uso (tools/pixel_art las genera) queda el de siempre.
		if uses.has(_swap_use) and ResourceLoader.exists(uses[_swap_use][0]):
			paths = uses[_swap_use]
	if not enabled:
		(entry["fingers"] as Array).clear()
	entry["enabled"] = enabled
	entry["tex_normal"] = _load_texture(paths[0])
	entry["tex_pressed"] = _load_texture(paths[1])
	(entry["sprite"] as Sprite2D).visible = true if preview_mode else enabled
	_sync_button_state(entry)


func _input(event: InputEvent) -> void:
	if not _setup_done or preview_mode:
		return
	if handle_input(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func handle_input(event: InputEvent) -> bool:
	if not _setup_done or preview_mode or event == null:
		return false

	TouchAvailability.observe_input(event)
	_sync_visibility()
	if not visible:
		return false

	if not TouchAvailability.is_real_touch_event(event):
		return false

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _stick_finger == -1 and _stick_hit_test(touch.position):
				_stick_finger = touch.index
				_update_stick(touch.position)
				return true
			for id in _buttons.keys():
				var entry: Dictionary = _buttons[id]
				if not bool(entry["enabled"]):
					continue
				var rect: Rect2i = entry["rect"]
				if Rect2(rect).has_point(touch.position):
					var fingers: Array = entry["fingers"]
					if not fingers.has(touch.index):
						fingers.append(touch.index)
					_sync_button_state(entry)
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
					_sync_button_state(entry)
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
		_sync_button_state(entry)
	var actions := _pressed_actions.keys()
	_pressed_actions.clear()
	for action in actions:
		if InputMap.has_action(action):
			Input.action_release(action)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			release_all()
		NOTIFICATION_PREDELETE:
			if _hd_mirror != null:
				_hd_mirror.release()


func _on_visibility_changed() -> void:
	if not visible:
		release_all()


func _exit_tree() -> void:
	release_all()
	if _hd_mirror != null:
		_hd_mirror.release()


## Copia en alta definición de los controles (A209).
func hd_mirror() -> HdLayer.Mirror:
	return _hd_mirror


func piece_rect(piece_id: String) -> Rect2i:
	if piece_id == TouchLayout.STICK_ID:
		return _stick_rect
	if _buttons.has(piece_id):
		return _buttons[piece_id]["rect"]
	return Rect2i()


## Zonas que tapan la palanca y los botones visibles (ver ScreenOccupancy).
func screen_occupied_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not visible or not _setup_done:
		return out
	out.append(Rect2(_stick_rect))
	for id: String in _buttons:
		if is_button_visible(id):
			out.append(Rect2(piece_rect(id)))
	return out


## Destino de la perilla (lo que manda la palanca); lo usan las pruebas que ya
## existían. La posición dibujada, suavizada, está en stick_knob_drawn_offset().
func stick_knob_offset() -> Vector2:
	return _stick_motion.target()


## Posición dibujada de la perilla, con decimales y suavizada (A194).
func stick_knob_drawn_offset() -> Vector2:
	return _stick_motion.drawn()


func stick_active_directions() -> Dictionary:
	return _stick_dirs.duplicate()


func stick_arrow_visible(dir_name: String) -> bool:
	if not _stick_arrows.has(dir_name):
		return false
	return (_stick_arrows[dir_name] as Sprite2D).visible


func is_button_visible(piece_id: String) -> bool:
	if not _buttons.has(piece_id):
		return false
	var entry: Dictionary = _buttons[piece_id]
	return (preview_mode or bool(entry["enabled"])) and (entry["sprite"] as Sprite2D).visible


func is_button_pressed(piece_id: String) -> bool:
	if not _buttons.has(piece_id):
		return false
	return not (_buttons[piece_id]["fingers"] as Array).is_empty()


func button_sprite(piece_id: String) -> Sprite2D:
	if not _buttons.has(piece_id):
		return null
	return _buttons[piece_id]["sprite"] as Sprite2D


func _clear_nodes() -> void:
	if _hd_mirror != null:
		_hd_mirror.close()
		_hd_mirror = null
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
	_root.name = "TouchRoot"
	add_child(_root)

	_stick_node = Node2D.new()
	_stick_node.name = "Stick"
	_root.add_child(_stick_node)

	_stick_base = _make_sprite("Base", _load_texture(TouchLayout.STICK_TEXTURES["base"]), _stick_node)
	_stick_knob = _make_sprite("Knob", _load_texture(TouchLayout.STICK_TEXTURES["knob"]), _stick_node)

	# Flechas añadidas después de la perilla para quedar encima de todo.
	for dir_name in ["up", "down", "left", "right"]:
		var arrow := _make_sprite("Arrow_%s" % dir_name, _load_texture(TouchLayout.STICK_TEXTURES[dir_name]), _stick_node)
		arrow.visible = false
		_stick_arrows[dir_name] = arrow

	for def in TouchLayout.all_button_defs():
		var id := str(def["id"])
		_buttons[id] = {
			"def": def,
			"sprite": _make_sprite("Button_%s" % id, null, _root),
			"tex_normal": null,
			"tex_pressed": null,
			"fingers": [],
			"enabled": false,
			"rect": Rect2i(),
		}
		_refresh_button(_buttons[id])

	_reset_stick_visuals()
	_hd_mirror = HdLayer.Mirror.new(_root, TouchLayout.hd_piece, func() -> Array[Rect2]: return cover_rects)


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
		push_error("TouchControls: falta la imagen %s" % path)
		return null
	return load(path) as Texture2D


## El área segura o las franjas pueden cambiar sin que cambie la vista (giro, escalado).
func _process(delta: float) -> void:
	if _setup_done and (ScreenMode.safe_rect(view_size) != _safe_rect or ScreenMode.controls_rect(view_size) != _controls_rect):
		_apply_layout()
	if _stick_motion.advance(delta):
		_update_stick_visuals()


func _apply_layout() -> void:
	var s := _settings if _settings != null else UserSettings.active()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	_safe_rect = ScreenMode.safe_rect(view_size)
	_controls_rect = ScreenMode.controls_rect(view_size)
	var bounds := _controls_rect

	var stick_eff := _effective_size_for(aspect, TouchLayout.STICK_ID, s)
	var stick_scale := TouchLayout.scale_factor(stick_eff)
	var stick_base_rect := _anchored_rect(TouchLayout.STICK_ID, stick_eff)
	var stick_off := _offset_for(aspect, TouchLayout.STICK_ID, s)
	stick_off = TouchLayout.clamp_offset(stick_base_rect, stick_off, bounds)
	_stick_rect = Rect2i(stick_base_rect.position + stick_off, stick_base_rect.size)
	if _stick_node != null:
		_stick_node.position = Vector2(_stick_rect.position)
		_stick_node.scale = Vector2(stick_scale, stick_scale)

	for id in _buttons.keys():
		var entry: Dictionary = _buttons[id]
		_refresh_button(entry)
		var sprite: Sprite2D = entry["sprite"]
		var b_eff := _effective_size_for(aspect, id, s)
		var b_scale := TouchLayout.scale_factor(b_eff)
		var b_base := _anchored_rect(id, b_eff)
		var b_off := _offset_for(aspect, id, s)
		b_off = TouchLayout.clamp_offset(b_base, b_off, bounds)
		var b_rect := Rect2i(b_base.position + b_off, b_base.size)
		entry["rect"] = b_rect
		sprite.position = Vector2(b_rect.position)
		sprite.scale = Vector2(b_scale, b_scale)

	# Cambió la disposición o el modo: sin animación pendiente (A194, A223).
	# No se toca la dirección activa: el dedo y las acciones siguen como estaban.
	_reset_stick_visuals()


## Sitio de fábrica de una pieza, anclado a los bordes del área segura.
func _anchored_rect(piece_id: String, size_percent: int) -> Rect2i:
	var rect: Rect2i
	if not preview_mode and piece_anchor_overrides.has(piece_id):
		var ov: Dictionary = piece_anchor_overrides[piece_id]
		rect = TouchLayout.base_rect_for_anchor(
			piece_id,
			str(ov["anchor"]),
			ov["margin"] as Vector2i,
			_safe_rect.size,
			size_percent
		)
	else:
		rect = TouchLayout.base_rect_for(piece_id, _safe_rect.size, size_percent)
	rect.position += _safe_rect.position
	return rect


func _effective_size_for(aspect: ScreenMode.Aspect, piece_id: String, s: UserSettings) -> int:
	if TouchLayout.FIXED_PIECE_IDS.has(piece_id):
		return TouchLayout.effective_size_percent(s.touch_button_size, TouchLayout.DEFAULT_PIECE_SIZE)
	var piece_pct := s.touch_piece_size(aspect, piece_id)
	if override_sizes.has(piece_id) and typeof(override_sizes[piece_id]) == TYPE_INT:
		piece_pct = TouchLayout.sanitize_piece_size(int(override_sizes[piece_id]))
	return TouchLayout.effective_size_percent(s.touch_button_size, piece_pct)


func _offset_for(aspect: ScreenMode.Aspect, piece_id: String, s: UserSettings) -> Vector2i:
	if TouchLayout.FIXED_PIECE_IDS.has(piece_id):
		return Vector2i.ZERO
	if override_offsets.has(piece_id) and typeof(override_offsets[piece_id]) == TYPE_VECTOR2I:
		return override_offsets[piece_id] as Vector2i
	return s.touch_offset(aspect, piece_id)


func _sync_visibility() -> void:
	var should_show := true if preview_mode else ((not suppressed) and TouchAvailability.should_show_controls())
	if visible != should_show:
		visible = should_show
		if not visible:
			release_all()


func _stick_hit_test(pos: Vector2) -> bool:
	return Rect2(_stick_rect).has_point(pos)


func _update_stick(pos: Vector2) -> void:
	var s := _settings if _settings != null else UserSettings.active()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	var scale_f := TouchLayout.scale_factor(_effective_size_for(aspect, TouchLayout.STICK_ID, s))
	var center := Vector2(_stick_rect.position) + Vector2(_stick_rect.size) * 0.5
	var local_delta := (pos - center) / maxf(scale_f, 0.01)
	var dist := local_delta.length()
	var is_directional := s.touch_stick_mode == TouchLayout.StickMode.DIRECTIONAL

	var next_dirs := {"up": false, "down": false, "left": false, "right": false}
	var free_knob := local_delta.limit_length(TouchLayout.STICK_MAX_TRAVEL)
	if dist >= TouchLayout.STICK_DEADZONE:
		var angle := atan2(local_delta.y, local_delta.x)
		if is_directional:
			if _stick_sector < 0:
				_stick_sector = posmod(roundi(angle / (PI / 4.0)), 8)
			else:
				var sector_center := float(_stick_sector) * (PI / 4.0)
				var diff := absf(wrapf(angle - sector_center, -PI, PI))
				if diff >= (PI / 8.0) + deg_to_rad(TouchLayout.STICK_HYSTERESIS_DEG):
					_stick_sector = posmod(roundi(angle / (PI / 4.0)), 8)
		else:
			_stick_sector = posmod(roundi(angle / (PI / 4.0)), 8)

		match _stick_sector:
			0:
				next_dirs["right"] = true
			1:
				next_dirs["right"] = true
				next_dirs["down"] = true
			2:
				next_dirs["down"] = true
			3:
				next_dirs["left"] = true
				next_dirs["down"] = true
			4:
				next_dirs["left"] = true
			5:
				next_dirs["left"] = true
				next_dirs["up"] = true
			6:
				next_dirs["up"] = true
			7:
				next_dirs["right"] = true
				next_dirs["up"] = true
	else:
		_stick_sector = -1

	_stick_motion.aim(free_knob, StickMotion.snapped_offset(_stick_sector, 8), is_directional)
	_apply_stick_dirs(next_dirs)
	_update_stick_visuals()


## Suelta la palanca: el destino vuelve al centro y la perilla lo alcanza según
## el modo (StickMotion). Con snap = true (ocultar, pausar, cambiar de escena)
## se centra al instante, sin animación pendiente (A194).
func _reset_stick(snap := false) -> void:
	_stick_sector = -1
	_stick_motion.release()
	if snap:
		_stick_motion.reset()
	_apply_stick_dirs({"up": false, "down": false, "left": false, "right": false})
	_update_stick_visuals()


func _apply_stick_dirs(next_dirs: Dictionary) -> void:
	for dir_name in STICK_ACTIONS.keys():
		var active := bool(next_dirs.get(dir_name, false))
		var was_active := bool(_stick_dirs.get(dir_name, false))
		_stick_dirs[dir_name] = active
		if active != was_active:
			_set_action_pressed(STICK_ACTIONS[dir_name], active)


func _reset_stick_visuals() -> void:
	var s := _settings if _settings != null else UserSettings.active()
	_stick_motion.relayout(s.touch_stick_mode == TouchLayout.StickMode.DIRECTIONAL)
	_update_stick_visuals()


func _update_stick_visuals() -> void:
	if _stick_knob != null:
		var rest := Vector2(
			(TouchLayout.STICK_BASE_SIZE.x - TouchLayout.STICK_KNOB_SIZE.x) * 0.5,
			(TouchLayout.STICK_BASE_SIZE.y - TouchLayout.STICK_KNOB_SIZE.y) * 0.5
		)
		var drawn := _stick_motion.drawn()
		_stick_knob.position = Vector2(roundi(rest.x + drawn.x), roundi(rest.y + drawn.y))
		_stick_knob.set_meta(HdLayer.EXACT_POSITION, rest + drawn)
	var s := _settings if _settings != null else UserSettings.active()
	var preview_directional := preview_mode and s.touch_stick_mode == TouchLayout.StickMode.DIRECTIONAL
	for dir_name in _stick_arrows.keys():
		(_stick_arrows[dir_name] as Sprite2D).visible = preview_directional or bool(_stick_dirs.get(dir_name, false))


func _sync_button_state(entry: Dictionary) -> void:
	var pressed := bool(entry["enabled"]) and not (entry["fingers"] as Array).is_empty()
	var sprite: Sprite2D = entry["sprite"]
	if sprite != null:
		sprite.texture = entry["tex_pressed"] if pressed else entry["tex_normal"]
	var action: StringName = entry["def"]["action"]
	_set_action_pressed(action, pressed)


func _set_action_pressed(action: StringName, pressed: bool) -> void:
	if preview_mode or not InputMap.has_action(action):
		return
	var was_pressed := bool(_pressed_actions.get(action, false))
	if pressed == was_pressed:
		return
	if pressed:
		_pressed_actions[action] = true
		Input.action_press(action)
		action_pressed.emit(action)
	else:
		_pressed_actions.erase(action)
		Input.action_release(action)
