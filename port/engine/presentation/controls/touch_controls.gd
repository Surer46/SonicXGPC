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

const C = preload("res://engine/physics_constants.gd")
const TOUCH_LAYER := 15
const PAUSE_ID := "pause"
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

var _setup_done := false
var _rig := TouchRig.new(missing_assets, "TouchControls")
## button_id -> {def, sprite, tex_normal, tex_pressed, fingers, enabled, rect}
var _buttons: Dictionary = {}

var _stick_finger: int = -1
var _stick_sector: int = -1
var _stick_dirs: Dictionary = {"up": false, "down": false, "left": false, "right": false}
var _pressed_actions: Dictionary = {}
var _swap_use := CharacterMoves.SwapUse.NONE
var _super_usable := false


func _init() -> void:
	layer = TOUCH_LAYER
	visibility_changed.connect(_on_visibility_changed)


func setup(p_view_size: Vector2i = UiStyle.MENU_VIEW_WIDE, p_settings: UserSettings = null, p_preview := false) -> void:
	view_size = p_view_size if p_view_size.x > 0 and p_view_size.y > 0 else UiStyle.MENU_VIEW_WIDE
	_rig.settings = p_settings if p_settings != null else UserSettings.active()
	preview_mode = p_preview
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
	# Otro estilo: fuera dedos y acciones antes de cambiar las imágenes (A506).
	if _rig.style_changed():
		release_all()
		_rig.apply_style()
	_rig.apply_opacity()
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


## El botón Super solo está mientras sirve.
func set_super_usable(usable: bool) -> void:
	if usable == _super_usable:
		return
	_super_usable = usable
	for entry: Dictionary in _buttons.values():
		if (entry["def"] as Dictionary).has("needs_super"):
			_refresh_button(entry)


## Con lo que lleva, el botón sirve en el próximo salto: para transformarse o, con
## SUPER CANCEL, para dejar la forma Super. Solo lectura.
static func can_use_super(p: Player) -> bool:
	if p == null or p.dead:
		return false
	if p.super_form.active:
		return UserSettings.active().super_cancel and p.super_form.transform_ticks == 0
	return p.super_allowed and p.rings >= C.SUPER_MIN_RINGS


## La escena que monta los controles dice quién juega con su propiedad player.
func _physics_process(_delta: float) -> void:
	var host := get_parent()
	if host != null and "player" in host:
		set_super_usable(can_use_super(host.get("player") as Player))


## Disponibilidad, visibilidad e imágenes de un botón según el modo y el uso.
func _refresh_button(entry: Dictionary) -> void:
	var def: Dictionary = entry["def"]
	var enabled := TouchLayout.is_button_enabled(def)
	if not preview_mode and hidden_pieces.has(str(def["id"])):
		enabled = false
	var paths := [str(def["texture"]), str(def["texture_pressed"])]
	if def.has("needs_super") and not preview_mode:
		enabled = enabled and _super_usable
	if def.has("uses") and not preview_mode:
		var uses: Dictionary = def["uses"]
		enabled = enabled and uses.has(_swap_use)
		# Sin las imágenes del uso (tools/pixel_art las genera) queda el de siempre.
		if uses.has(_swap_use) and ResourceLoader.exists(uses[_swap_use][0]):
			paths = uses[_swap_use]
	if not enabled:
		(entry["fingers"] as Array).clear()
	entry["enabled"] = enabled
	entry["tex_normal"] = _rig.texture(paths[0])
	entry["tex_pressed"] = _rig.texture(paths[1])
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
			var hit := _piece_at(touch.position)
			if hit == "":
				return false
			if hit == TouchLayout.STICK_ID:
				_stick_finger = touch.index
				_update_stick(touch.position)
				return true
			var entry: Dictionary = _buttons[hit]
			var fingers: Array = entry["fingers"]
			if not fingers.has(touch.index):
				fingers.append(touch.index)
			_sync_button_state(entry)
			return true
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
	if _rig.handle_notification(what):
		release_all()


func _on_visibility_changed() -> void:
	if not visible:
		release_all()


func _exit_tree() -> void:
	release_all()
	_rig.release_mirror()


## Copia en alta definición de los controles (A209).
func hd_mirror() -> HdLayer.Mirror:
	return _rig.hd_mirror


func piece_rect(piece_id: String) -> Rect2i:
	if piece_id == TouchLayout.STICK_ID:
		return _rig.stick_rect
	if _buttons.has(piece_id):
		return _buttons[piece_id]["rect"]
	return Rect2i()


## Destino de la perilla (lo que manda la palanca); lo usan las pruebas que ya
## existían. La posición dibujada, suavizada, está en stick_knob_drawn_offset().
func stick_knob_offset() -> Vector2:
	return _rig.motion.target()


## Posición dibujada de la perilla, con decimales y suavizada (A194).
func stick_knob_drawn_offset() -> Vector2:
	return _rig.motion.drawn()


func stick_active_directions() -> Dictionary:
	return _stick_dirs.duplicate()


func stick_arrow_visible(dir_name: String) -> bool:
	if not _rig.stick_arrows.has(dir_name):
		return false
	return (_rig.stick_arrows[dir_name] as Sprite2D).visible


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


func _build_nodes() -> void:
	_rig.build(self, "TouchRoot")
	for def in TouchLayout.all_button_defs():
		var id := str(def["id"])
		_buttons[id] = {
			"def": def,
			# La pausa va fuera de la raíz: su opacidad depende del estilo.
			"sprite": _rig.make_sprite("Button_%s" % id, null, self if id == PAUSE_ID else _rig.root),
			"tex_normal": null,
			"tex_pressed": null,
			"fingers": [],
			"enabled": false,
			"rect": Rect2i(),
		}
		_refresh_button(_buttons[id])

	_rig.relayout_stick()
	_update_stick_visuals()
	_rig.mirror(_covers)


## Lo que va por encima de los controles; también el contador de FPS (A343).
func _covers() -> Array[Rect2]:
	var out := cover_rects.duplicate()
	if ScreenOverlay.shown_rect.has_area():
		out.append(ScreenOverlay.shown_rect)
	return out


func _process(delta: float) -> void:
	if _setup_done and _rig.area_changed(view_size):
		_apply_layout()
	if _rig.motion.advance(delta):
		_update_stick_visuals()


func _apply_layout() -> void:
	var s := _rig.current_settings()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	_rig.read_area(view_size)
	var bounds := _rig.controls_rect

	var stick_eff := _effective_size_for(aspect, TouchLayout.STICK_ID, s)
	var stick_base_rect := _anchored_rect(TouchLayout.STICK_ID, stick_eff)
	var stick_off := _offset_for(aspect, TouchLayout.STICK_ID, s)
	stick_off = TouchLayout.clamp_offset(stick_base_rect, stick_off, bounds)
	_rig.place_stick(Rect2i(stick_base_rect.position + stick_off, stick_base_rect.size), stick_eff)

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
		if id == PAUSE_ID:
			_style_pause(sprite, b_scale, s)

	# Cambió la disposición o el modo: sin animación pendiente (A194, A223).
	# No se toca la dirección activa: el dedo y las acciones siguen como estaban.
	_rig.relayout_stick()
	_update_stick_visuals()


## Tamaño de dibujo y opacidad de la pausa, que son datos del estilo (A506).
func _style_pause(sprite: Sprite2D, piece_scale: float, s: UserSettings) -> void:
	var style := TouchStyle.data(_rig.style)
	sprite.scale = Vector2.ONE * piece_scale * float(style["pause_scale"])
	sprite.offset = style["pause_offset"]
	sprite.modulate.a = 1.0 if bool(style["opaque_pause"]) \
			else clampf(float(s.touch_opacity) / 100.0, 0.0, 1.0)


## Sitio de fábrica de una pieza, anclado a los bordes del área segura; lo
## centrado usa el ancho de la vista entera.
func _anchored_rect(piece_id: String, size_percent: int) -> Rect2i:
	var rect: Rect2i
	var area := _rig.safe_rect
	if not preview_mode and piece_anchor_overrides.has(piece_id):
		var ov: Dictionary = piece_anchor_overrides[piece_id]
		if str(ov["anchor"]) == TouchLayout.ANCHOR_TOP_CENTER:
			area.position.x = 0
			area.size.x = view_size.x
		rect = TouchLayout.base_rect_for_anchor(
			piece_id,
			str(ov["anchor"]),
			ov["margin"] as Vector2i,
			area.size,
			size_percent
		)
	else:
		rect = TouchLayout.base_rect_for(piece_id, area.size, size_percent)
	rect.position += area.position
	return rect


func _effective_size_for(aspect: ScreenMode.Aspect, piece_id: String, s: UserSettings) -> int:
	if piece_id == PAUSE_ID and bool(TouchStyle.data(_rig.style)["fixed_pause"]):
		return TouchLayout.DEFAULT_BUTTON_SIZE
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


## Pieza que recibe un dedo nuevo, o "". Las piezas pueden estar encimadas
## (A559): en la zona común manda la pausa y, si no, el centro más cercano.
func _piece_at(pos: Vector2) -> String:
	var hits := {}
	if _stick_finger == -1 and Rect2(_rig.stick_rect).has_point(pos):
		hits[TouchLayout.STICK_ID] = _rig.stick_rect
	for id: String in _buttons:
		var entry: Dictionary = _buttons[id]
		if bool(entry["enabled"]) and Rect2(entry["rect"] as Rect2i).has_point(pos):
			hits[id] = entry["rect"]
	return PAUSE_ID if hits.has(PAUSE_ID) else nearest_center(hits, pos)


## Clave del rectángulo (id -> Rect2/Rect2i) de centro más cercano, o "".
static func nearest_center(rects: Dictionary, pos: Vector2) -> String:
	var best := ""
	var best_distance := INF
	for id: String in rects:
		var distance := pos.distance_squared_to(Rect2(rects[id]).get_center())
		if distance < best_distance:
			best = id
			best_distance = distance
	return best


func _update_stick(pos: Vector2) -> void:
	var s := _rig.current_settings()
	var aspect := ScreenMode.aspect_for_width(view_size.x)
	var local_delta := _rig.stick_delta(pos, _effective_size_for(aspect, TouchLayout.STICK_ID, s))
	var dist := local_delta.length()
	var is_directional := _rig.is_directional()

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

	_rig.motion.aim(free_knob, StickMotion.snapped_offset(_stick_sector, 8), is_directional)
	_apply_stick_dirs(next_dirs)
	_update_stick_visuals()


## Suelta la palanca; snap = sin animación (TouchRig.release_stick).
func _reset_stick(snap := false) -> void:
	_stick_sector = -1
	_rig.release_stick(snap)
	_apply_stick_dirs({"up": false, "down": false, "left": false, "right": false})
	_update_stick_visuals()


func _apply_stick_dirs(next_dirs: Dictionary) -> void:
	for dir_name in STICK_ACTIONS.keys():
		var active := bool(next_dirs.get(dir_name, false))
		var was_active := bool(_stick_dirs.get(dir_name, false))
		_stick_dirs[dir_name] = active
		if active != was_active:
			_set_action_pressed(STICK_ACTIONS[dir_name], active)


func _update_stick_visuals() -> void:
	_rig.draw_knob()
	var preview_directional := preview_mode and _rig.is_directional()
	_rig.light_stick({"up": true, "down": true, "left": true, "right": true} if preview_directional
			else _stick_dirs)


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
