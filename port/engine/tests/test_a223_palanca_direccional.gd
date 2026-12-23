extends RefCounted
## A223: en DIRECTIONAL la perilla salta al instante entre sus posiciones (nunca
## se dibuja un ángulo ni una distancia intermedios); FREE sigue suavizada. Se
## mide lo que se dibuja (el nodo Knob) en las dos clases de controles.

const TEST_CONFIG := "user://test_a223_settings.cfg"
const WIDE := Vector2i(427, 240)
const TOL := 1e-3
const MAX_TRAVEL := TouchLayout.STICK_MAX_TRAVEL
const FRAME := 1.0 / 60.0
const HYSTERESIS := TouchLayout.STICK_HYSTERESIS_DEG
const FREE := TouchLayout.StickMode.FREE
const DIRECTIONAL := TouchLayout.StickMode.DIRECTIONAL


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = false
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	for action in [&"move_up", &"move_down", &"move_left", &"move_right", &"jump"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _make(is_menu: bool) -> Node:
	if is_menu:
		var menu := MenuTouchControls.new()
		menu.setup(WIDE, UserSettings.active())
		return menu
	var level := TouchControls.new()
	level.setup(WIDE)
	return level


static func _touch(control: Node, pos: Vector2, pressed := true) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	control.call("handle_input", ev)


static func _drag(control: Node, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	control.call("handle_input", ev)


## Punto de pantalla a `deg` grados del centro y `radius` px de la palanca.
static func _point(control: Node, deg: float, radius := 18.0) -> Vector2:
	var rect: Rect2i = control.call("piece_rect", TouchLayout.STICK_ID)
	var scale_f := float(rect.size.x) / float(TouchLayout.STICK_BASE_SIZE.x)
	var center := Vector2(rect.position) + Vector2(rect.size) * 0.5
	return center + Vector2.from_angle(deg_to_rad(deg)) * radius * scale_f


## Desplazamiento de la perilla dibujada respecto del centro.
static func _knob(control: Node) -> Vector2:
	var knob := control.find_child("Knob", true, false) as Sprite2D
	var rest := Vector2(TouchLayout.STICK_BASE_SIZE - TouchLayout.STICK_KNOB_SIZE) * 0.5
	return (knob.get_meta(HdLayer.EXACT_POSITION) as Vector2) - rest


static func _is_snapped(offset: Vector2) -> bool:
	if offset.length() < TOL:
		return true
	var nearest := roundf(offset.angle() / (PI / 4.0)) * (PI / 4.0)
	return offset.distance_to(Vector2.from_angle(nearest) * MAX_TRAVEL) < TOL


## Direcciones que se están enviando, como texto ordenado.
static func _sent(control: Node) -> String:
	if control is MenuTouchControls:
		return (control as MenuTouchControls).active_direction()
	var out := ""
	for dir_name in ["right", "down", "left", "up"]:
		if Input.is_action_pressed(TouchControls.STICK_ACTIONS[dir_name]):
			out += dir_name
	return out


## Lo que debe enviarse con el dedo a `deg` grados (regla anterior a A223).
static func _expected(is_menu: bool, directional: bool, deg: float, sector: int) -> Array:
	var rad := deg_to_rad(deg)
	var count := 4 if is_menu else 8
	var width := 360.0 / float(count)
	var nearest := posmod(roundi(deg / width), count)
	if not directional:
		if is_menu:
			if absf(cos(rad)) >= absf(sin(rad)):
				return ["right" if cos(rad) > 0.0 else "left", nearest]
			return ["down" if sin(rad) > 0.0 else "up", nearest]
	elif sector >= 0 and absf(wrapf(deg - float(sector) * width, -180.0, 180.0)) < width * 0.5 + HYSTERESIS:
		nearest = sector
	if is_menu:
		return [["right", "down", "left", "up"][nearest], nearest]
	return [["right", "rightdown", "down", "downleft", "left", "leftup", "up", "rightup"][nearest], nearest]


static func _sweep(is_menu: bool, mode: TouchLayout.StickMode) -> String:
	var directional := mode == DIRECTIONAL
	UserSettings.active().touch_stick_mode = mode
	var control := _make(is_menu)
	var label := "%s %s" % ["menú" if is_menu else "nivel", "DIRECTIONAL" if directional else "FREE"]
	var error := ""
	var sector := -1
	var between := 0
	var seen := {}
	for i in 73:
		var deg := float(i) * 5.0 + 2.0
		if i == 0:
			_touch(control, _point(control, deg))
		else:
			_drag(control, _point(control, deg))
		var at_event := _knob(control)
		control.call("_process", FRAME)
		var at_frame := _knob(control)
		var want := _expected(is_menu, directional, deg, sector)
		sector = want[1]
		if _sent(control) != str(want[0]):
			error = "%s a %.0f°: envía %s y no %s" % [label, deg, _sent(control), want[0]]
			break
		if directional:
			var target := Vector2.from_angle(float(sector) * TAU / (4.0 if is_menu else 8.0)) * MAX_TRAVEL
			if at_event.distance_to(target) > TOL or at_frame.distance_to(target) > TOL:
				error = "%s a %.0f°: dibuja %s y %s, no %s" % [label, deg, at_event, at_frame, target]
				break
			seen[sector] = true
		elif not _is_snapped(at_frame):
			between += 1
	if error == "" and directional and seen.size() != (4 if is_menu else 8):
		error = "%s: solo recorrió %d posiciones" % [label, seen.size()]
	if error == "" and not directional and between < 36:
		error = "%s: solo %d fotogramas en posiciones intermedias" % [label, between]

	# Zona muerta y soltar.
	if error == "" and directional:
		_drag(control, _point(control, 30.0, 0.0))
		var dead := _knob(control)
		_drag(control, _point(control, 90.0))
		_touch(control, _point(control, 90.0), false)
		var released := _knob(control)
		if dead != Vector2.ZERO or released != Vector2.ZERO:
			error = "%s: zona muerta %s, al soltar %s" % [label, dead, released]
	control.free()
	return error


func test_giro_completo_en_los_dos_modos_y_controles() -> Variant:
	var st := _isolate()
	var error := ""
	for is_menu in [false, true]:
		for mode in [FREE, DIRECTIONAL]:
			if error == "":
				error = _sweep(is_menu, mode)
			for action in TouchControls.STICK_ACTIONS.values():
				Input.action_release(action)
	_restore(st)
	return true if error == "" else error


static func _switch_to(mode: TouchLayout.StickMode) -> void:
	UserSettings.active().touch_stick_mode = mode
	UserSettings.notify_subscribers()


static func _live_change(is_menu: bool) -> String:
	var label := "menú" if is_menu else "nivel"
	UserSettings.active().touch_stick_mode = FREE
	var control := _make(is_menu)
	var held := Vector2(MAX_TRAVEL, 0.0)
	var free_pos := Vector2.from_angle(deg_to_rad(30.0)) * MAX_TRAVEL
	# En el menú (4 direcciones) 30° es "right"; en el nivel (8), la diagonal.
	if not is_menu:
		held = Vector2.from_angle(PI / 4.0) * MAX_TRAVEL

	# Pulsada y animándose: FREE -> DIRECTIONAL -> FREE.
	_touch(control, _point(control, 30.0))
	control.call("_process", FRAME)
	var sent := _sent(control)
	_switch_to(DIRECTIONAL)
	var to_directional := _knob(control)
	control.call("_process", FRAME)
	var after_directional := _knob(control)
	var sent_directional := _sent(control)
	_switch_to(FREE)
	var to_free := _knob(control)
	control.call("_process", FRAME)
	var after_free := _knob(control)

	# Animándose de vuelta al centro tras soltar.
	_touch(control, _point(control, 30.0), false)
	control.call("_process", FRAME)
	var returning := _knob(control)
	_switch_to(DIRECTIONAL)
	var settled := _knob(control)
	control.call("_process", FRAME)
	var still := _knob(control)
	control.free()

	if to_directional.distance_to(held) > TOL or after_directional.distance_to(held) > TOL:
		return "%s: a DIRECTIONAL dibuja %s y %s, no %s" % [label, to_directional, after_directional, held]
	if sent == "" or sent_directional != sent:
		return "%s: el cambio de modo cambió lo enviado: %s -> %s" % [label, sent, sent_directional]
	if to_free.distance_to(free_pos) > TOL or after_free.distance_to(free_pos) > TOL:
		return "%s: a FREE dibuja %s y %s, no %s" % [label, to_free, after_free, free_pos]
	if returning.length() < TOL:
		return "%s: la perilla no estaba volviendo al soltar en FREE" % label
	if settled != Vector2.ZERO or still != Vector2.ZERO:
		return "%s: cambiar al volver deja animación: %s %s" % [label, settled, still]
	return ""


func test_cambiar_de_modo_en_vivo() -> Variant:
	var st := _isolate()
	var error := _live_change(false)
	for action in TouchControls.STICK_ACTIONS.values():
		Input.action_release(action)
	if error == "":
		error = _live_change(true)
	_restore(st)
	return true if error == "" else error


func test_modo_guardado_llega_al_nivel_al_cargar() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.touch_stick_mode = DIRECTIONAL
	s.save_to(TEST_CONFIG)
	s.reset_to_defaults()
	s.load_from(TEST_CONFIG)

	# Como act_loader: los controles del nivel usan los ajustes activos.
	var control := _make(false)
	_touch(control, _point(control, 30.0))
	var drawn := _knob(control)
	control.free()
	_restore(st)

	var want := Vector2.from_angle(PI / 4.0) * MAX_TRAVEL
	if drawn.distance_to(want) > TOL:
		return "tras cargar settings.cfg dibuja %s y no %s" % [drawn, want]
	return true
