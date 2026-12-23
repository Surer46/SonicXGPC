extends RefCounted
## A194: la perilla de la palanca táctil se mueve con suavidad, como en los
## ports móviles de Sonic 1 y 2: recorre el 25 % de lo que le falta por fotograma
## a 60 Hz (corregido por delta), sin retrasar ninguna acción.

const TEST_CONFIG := "user://test_a194_settings.cfg"
const WIDE := Vector2i(427, 240)
const TOL := 1e-4
const MAX_TRAVEL := TouchLayout.STICK_MAX_TRAVEL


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


static func _touch(pos: Vector2, pressed := true, index := 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	return ev


static func _drag(pos: Vector2, index := 0) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	ev.index = index
	return ev


static func _center(control: Object) -> Vector2:
	var rect: Rect2i = control.call("piece_rect", TouchLayout.STICK_ID)
	return Vector2(rect.position) + Vector2(rect.size) * 0.5


static func _frames(control: Object, count: int, delta: float) -> void:
	for i in count:
		control.call("_process", delta)


func test_nivel_suaviza_perilla_sin_retrasar_acciones() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.touch_stick_mode = TouchLayout.StickMode.FREE
	var tc := TouchControls.new()
	tc.setup(WIDE, s, false)
	var center := _center(tc)

	tc.handle_input(_touch(center + Vector2(18.0, 0.0), true, 0))
	var pressed_now := Input.is_action_pressed("move_right")
	var arrow_now := tc.stick_arrow_visible("right")
	var target := tc.stick_knob_offset()
	var drawn_at_touch := tc.stick_knob_drawn_offset()

	_frames(tc, 1, 1.0 / 60.0)
	var d1 := tc.stick_knob_drawn_offset()
	_frames(tc, 1, 1.0 / 60.0)
	var d2 := tc.stick_knob_drawn_offset()
	_frames(tc, 1, 1.0 / 60.0)
	var d3 := tc.stick_knob_drawn_offset()
	tc.free()
	_restore(st)

	if not pressed_now or not arrow_now:
		return "acción o flecha con retardo: pressed=%s arrow=%s" % [str(pressed_now), str(arrow_now)]
	if drawn_at_touch != Vector2.ZERO:
		return "la perilla saltó al tocar: %s" % str(drawn_at_touch)
	if target.distance_to(Vector2(MAX_TRAVEL, 0.0)) > TOL:
		return "destino tras tocar a la derecha: %s" % str(target)
	var full := Vector2(MAX_TRAVEL, 0.0)
	if d1.distance_to(full * 0.25) > TOL:
		return "primer fotograma %s != 25 %% (%s)" % [str(d1), str(full * 0.25)]
	if d2.distance_to(full * 0.4375) > TOL:
		return "segundo fotograma %s != 43,75 %% (%s)" % [str(d2), str(full * 0.4375)]
	if d3.distance_to(full * 0.578125) > TOL:
		return "tercer fotograma %s != 57,8 %% (%s)" % [str(d3), str(full * 0.578125)]
	return true


func test_120hz_mismo_recorrido_que_60hz() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.touch_stick_mode = TouchLayout.StickMode.FREE
	var tc := TouchControls.new()
	tc.setup(WIDE, s, false)
	var center := _center(tc)

	tc.handle_input(_touch(center + Vector2(18.0, 0.0), true, 0))
	# Cuatro fotogramas a 120 Hz equivalen a dos a 60 Hz: 43,75 %.
	_frames(tc, 4, 1.0 / 120.0)
	var at_120 := tc.stick_knob_drawn_offset()
	tc.free()
	_restore(st)

	var expected := Vector2(MAX_TRAVEL * 0.4375, 0.0)
	if at_120.distance_to(expected) > TOL:
		return "120 Hz tras el mismo tiempo: %s != 43,75 %% (%s)" % [str(at_120), str(expected)]
	return true


func test_soltar_cambiar_de_lado_y_arrastre_continuo() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.touch_stick_mode = TouchLayout.StickMode.FREE
	var tc := TouchControls.new()
	tc.setup(WIDE, s, false)
	var center := _center(tc)

	tc.handle_input(_touch(center + Vector2(-18.0, 0.0), true, 0))
	_frames(tc, 3, 1.0 / 60.0)
	var left_target := tc.stick_knob_offset()
	var drawn_left := tc.stick_knob_drawn_offset()

	# Cambiar de izquierda a derecha sin soltar: destino al instante, dibujo suave.
	tc.handle_input(_drag(center + Vector2(18.0, 0.0), 0))
	var right_target := tc.stick_knob_offset()
	var dirs_flip := tc.stick_active_directions()
	var drawn_flip := tc.stick_knob_drawn_offset()

	# Arrastre continuo: el destino nunca pasa del recorrido máximo.
	var max_len := 0.0
	for dx in [3.0, 5.5, 9.0, 12.0, 25.0, 60.0]:
		tc.handle_input(_drag(center + Vector2(dx, 0.0), 0))
		max_len = maxf(max_len, tc.stick_knob_offset().length())

	# Soltar: destino al centro y vuelta suave (95 % en unos 11 fotogramas).
	tc.handle_input(_touch(center, false, 0))
	var release_target := tc.stick_knob_offset()
	var drawn_release := tc.stick_knob_drawn_offset()
	_frames(tc, 11, 1.0 / 60.0)
	var after_11 := tc.stick_knob_drawn_offset().length()
	_frames(tc, 10, 1.0 / 60.0)
	var settled := tc.stick_knob_drawn_offset()
	tc.free()
	_restore(st)

	if left_target.distance_to(Vector2(-MAX_TRAVEL, 0.0)) > TOL:
		return "destino izquierda: %s" % str(left_target)
	if right_target.distance_to(Vector2(MAX_TRAVEL, 0.0)) > TOL:
		return "destino derecha tras cambiar de lado: %s" % str(right_target)
	if not bool(dirs_flip["right"]) or bool(dirs_flip["left"]):
		return "direcciones no cambiaron al instante: %s" % str(dirs_flip)
	if drawn_flip != drawn_left:
		return "la perilla saltó al cambiar de lado: %s -> %s" % [str(drawn_left), str(drawn_flip)]
	if max_len > MAX_TRAVEL + TOL:
		return "el arrastre pasó del recorrido máximo: %.3f" % max_len
	if release_target != Vector2.ZERO:
		return "al soltar el destino no es el centro: %s" % str(release_target)
	if after_11 > drawn_release.length() * 0.05 + TOL:
		return "a los 11 fotogramas queda %.3f px (más del 5 %% de %.3f)" % [after_11, drawn_release.length()]
	if settled != Vector2.ZERO:
		return "la perilla no terminó en el centro: %s" % str(settled)
	return true


func test_reposo_al_ocultar_pausar_y_cambiar_disposicion() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.touch_stick_mode = TouchLayout.StickMode.FREE
	var tc := TouchControls.new()
	tc.setup(WIDE, s, false)
	var center := _center(tc)
	var right := center + Vector2(18.0, 0.0)

	tc.handle_input(_touch(right, true, 0))
	_frames(tc, 3, 1.0 / 60.0)
	var moving := tc.stick_knob_drawn_offset().length() > TOL

	tc.suppressed = true
	var hidden_drawn := tc.stick_knob_drawn_offset()
	var hidden_target := tc.stick_knob_offset()
	tc.suppressed = false

	tc.handle_input(_touch(right, true, 0))
	_frames(tc, 3, 1.0 / 60.0)
	tc._notification(Node.NOTIFICATION_PAUSED)
	var paused_drawn := tc.stick_knob_drawn_offset()
	var paused_target := tc.stick_knob_offset()

	tc.handle_input(_touch(right, true, 0))
	_frames(tc, 3, 1.0 / 60.0)
	tc.set_override_sizes({"stick": 120})
	var layout_drawn := tc.stick_knob_drawn_offset()
	var layout_target := tc.stick_knob_offset()
	tc.free()
	_restore(st)

	if not moving:
		return "la perilla no se movió antes de ocultar"
	if hidden_drawn != Vector2.ZERO or hidden_target != Vector2.ZERO:
		return "ocultar no centró: drawn=%s target=%s" % [str(hidden_drawn), str(hidden_target)]
	if paused_drawn != Vector2.ZERO or paused_target != Vector2.ZERO:
		return "pausar no centró: drawn=%s target=%s" % [str(paused_drawn), str(paused_target)]
	if layout_drawn != Vector2.ZERO or layout_target != Vector2.ZERO:
		return "cambiar disposición no centró: drawn=%s target=%s" % [str(layout_drawn), str(layout_target)]
	return true


func test_menus_suavizan_en_free_y_saltan_en_directional() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""
	for mode in [TouchLayout.StickMode.FREE, TouchLayout.StickMode.DIRECTIONAL]:
		s.touch_stick_mode = mode
		var mtc := MenuTouchControls.new()
		mtc.setup(WIDE, s)
		var center := _center(mtc)

		mtc.handle_input(_touch(center + Vector2(18.0, 0.0), true, 0))
		var dir_now := mtc.active_direction()
		var target := mtc.stick_knob_offset()
		var drawn0 := mtc.stick_knob_drawn_offset()
		_frames(mtc, 1, 1.0 / 60.0)
		var d1 := mtc.stick_knob_drawn_offset()
		mtc.handle_input(_touch(center, false, 0))
		var release_target := mtc.stick_knob_offset()
		mtc.free()

		if dir_now != "right":
			err = "modo %d: dirección %s != right" % [int(mode), dir_now]
			break
		var instant: bool = mode == TouchLayout.StickMode.DIRECTIONAL
		var want_touch := Vector2(MAX_TRAVEL if instant else 0.0, 0.0)
		var want_d1 := Vector2(MAX_TRAVEL * (1.0 if instant else 0.25), 0.0)
		if drawn0.distance_to(want_touch) > TOL:
			err = "modo %d: al tocar %s != %s" % [int(mode), str(drawn0), str(want_touch)]
			break
		if target.distance_to(Vector2(MAX_TRAVEL, 0.0)) > TOL:
			err = "modo %d: destino %s" % [int(mode), str(target)]
			break
		if d1.distance_to(want_d1) > TOL:
			err = "modo %d: primer fotograma %s != %s" % [int(mode), str(d1), str(want_d1)]
			break
		if release_target != Vector2.ZERO:
			err = "modo %d: soltar no volvió el destino al centro: %s" % [int(mode), str(release_target)]
			break
	_restore(st)
	return true if err == "" else err
