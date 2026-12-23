extends RefCounted
## A209: capa a la resolución real de la ventana para los controles táctiles, y
## perilla que no se monta sobre el aro.

const TEST_CONFIG := "user://test_a209_settings.cfg"
const WIDE := Vector2i(427, 240)
const TOL := 0.01
const WINDOWS := [Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2772, 1280)]


static func _isolate(mobile := true) -> Dictionary:
	var root := (Engine.get_main_loop() as SceneTree).root
	var state := {
		"config_path": ScreenMode.config_path,
		"screen": ScreenMode.screen_size_override,
		"view": root.content_scale_size,
		"stretch": root.content_scale_stretch,
	}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = false
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	ScreenMode.screen_size_override = Vector2i(1920, 1080)
	root.content_scale_size = WIDE
	root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	HdLayer.force_enabled = true
	return state


static func _restore(state: Dictionary) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	HdLayer.force_enabled = false
	ScreenMode.config_path = str(state["config_path"])
	ScreenMode.screen_size_override = state["screen"]
	root.content_scale_size = state["view"]
	root.content_scale_stretch = state["stretch"]
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	for action in [&"move_up", &"move_down", &"move_left", &"move_right", &"jump"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _touch(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _drag(pos: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	return ev


## Entradas dibujadas en la capa, por nombre del sprite.
static func _drawn(control: Object) -> Dictionary:
	var out := {}
	for entry: Dictionary in (control.call("hd_mirror") as HdLayer.Mirror).drawn:
		out[str((entry["sprite"] as Sprite2D).name)] = entry
	return out


static func _view_rect(entry: Dictionary) -> Rect2:
	return (entry["transform"] as Transform2D) * (entry["rect"] as Rect2)


func test_conversion_vista_a_ventana() -> Variant:
	var aspects := [ScreenMode.Aspect.ASPECT_16_9, ScreenMode.Aspect.ASPECT_4_3,
			ScreenMode.Aspect.ASPECT_16_10, ScreenMode.Aspect.ASPECT_AUTO]
	for window: Vector2i in WINDOWS:
		for aspect: ScreenMode.Aspect in aspects:
			var view := ScreenMode.size_of(aspect, window)
			for integer in [true, false]:
				var rect := HdLayer.screen_rect(view, window, integer)
				var xf := HdLayer.view_transform(view, rect)
				var where := "%s en %s entera=%s -> %s" % [view, window, integer, rect]
				if not Rect2(Vector2.ZERO, window).encloses(rect):
					return "fuera de la ventana: " + where
				if (rect.get_center() - Vector2(window) * 0.5).length() > 1.0:
					return "sin centrar: " + where
				if not (xf * Vector2.ZERO).is_equal_approx(rect.position) \
						or not (xf * Vector2(view)).is_equal_approx(rect.end):
					return "esquinas mal convertidas: " + where
				var back := xf.affine_inverse() * (xf * Vector2(100.0, 50.0))
				if back.distance_to(Vector2(100.0, 50.0)) > TOL:
					return "ida y vuelta: " + where
				var scale := rect.size / Vector2(view)
				if integer and (scale.x != floorf(scale.x) or scale.x != scale.y):
					return "escala no entera: " + where
				if not integer and absf(rect.size.x - window.x) > 1.0 and absf(rect.size.y - window.y) > 1.0:
					return "no llena ningún lado: " + where
	var cases := [
		[Vector2i(427, 240), Vector2i(1920, 1080), true, Rect2(106, 60, 1708, 960)],
		[Vector2i(427, 240), Vector2i(1920, 1080), false, Rect2(0, 1, 1920, 1079)],
		[Vector2i(384, 240), Vector2i(1920, 1200), false, Rect2(0, 0, 1920, 1200)],
		[Vector2i(320, 224), Vector2i(1920, 1080), true, Rect2(320, 92, 1280, 896)],
		[Vector2i(520, 240), Vector2i(2772, 1280), true, Rect2(86, 40, 2600, 1200)],
	]
	for case: Array in cases:
		var got := HdLayer.screen_rect(case[0], case[1], case[2])
		if got != case[3]:
			return "%s en %s: %s != %s" % [case[0], case[1], got, case[3]]
	return true


func test_crea_libera_y_sigue_el_tamano() -> Variant:
	var st := _isolate()
	var err := ""
	var tc := TouchControls.new()
	tc.setup(WIDE, UserSettings.active(), false)
	var mtc := MenuTouchControls.new()
	mtc.setup(WIDE, UserSettings.active())
	if HdLayer.shared() != null:
		err = "la capa existe antes de dibujar nada"
	tc.hd_mirror().sync()
	mtc.hd_mirror().sync()
	var layer := HdLayer.shared()
	if err == "" and layer == null:
		err = "no se creó la capa"
	if err == "":
		var first := layer.window_rect()
		ScreenMode.screen_size_override = Vector2i(2772, 1280)
		layer.refresh()
		if layer.window_rect() != HdLayer.screen_rect(WIDE, Vector2i(2772, 1280), false) \
				or layer.window_rect() == first:
			err = "no siguió el cambio de tamaño: %s -> %s" % [first, layer.window_rect()]
	if err == "":
		tc.suppressed = true
		tc.hd_mirror().sync()
		if tc.hd_mirror().active() or HdLayer.shared() == null:
			err = "con los controles ocultos debe soltar solo su uso"
	if err == "":
		mtc.suppressed = true
		mtc.hd_mirror().sync()
		if HdLayer.shared() != null:
			err = "sin usuarios la capa sigue viva"
	if err == "" and tc.button_sprite("jump").visibility_layer != 1:
		err = "al liberar la capa los sprites no volvieron a la vista"
	if err == "":
		tc.suppressed = false
		tc.hd_mirror().sync()
		tc.free()
		if HdLayer.shared() != null:
			err = "liberar los controles no soltó la capa"
	else:
		tc.free()
	mtc.free()
	_restore(st)
	return true if err == "" else err


func test_sin_tactil_o_sin_pantalla_no_existe() -> Variant:
	var st := _isolate(false)
	var tc := TouchControls.new()
	tc.setup(WIDE, UserSettings.active(), false)
	tc.hd_mirror().sync()
	var without_touch := HdLayer.shared() != null
	tc.free()

	TouchAvailability.force_mobile = true
	HdLayer.force_enabled = false
	var headless := TouchControls.new()
	headless.setup(WIDE, UserSettings.active(), false)
	headless.hd_mirror().sync()
	var in_headless := HdLayer.shared() != null
	var layer_bit := headless.button_sprite("jump").visibility_layer
	headless.free()
	_restore(st)

	if without_touch:
		return "se creó la capa sin controles táctiles"
	if in_headless or layer_bit != 1:
		return "en headless: capa=%s visibility_layer=%d" % [in_headless, layer_bit]
	return true


func test_dibuja_las_piezas_nuevas_en_su_sitio() -> Variant:
	var st := _isolate()
	var tc := TouchControls.new()
	tc.setup(WIDE, UserSettings.active(), false)
	var stick := tc.piece_rect(TouchLayout.STICK_ID)
	var jump := tc.piece_rect("jump")
	tc.handle_input(_touch(Vector2(stick.get_center()) + Vector2(30.0, 30.0)))
	tc.handle_input(_touch(Vector2(stick.get_center()) + Vector2(30.0, 30.0), false))
	tc.handle_input(_touch(Vector2(stick.get_center()) + Vector2(20.0, 20.0)))
	for i in 60:
		tc._process(1.0 / 60.0)
	tc.hd_mirror().sync()
	var drawn := _drawn(tc)
	var names: Array = drawn.keys()
	var pause_layer := tc.button_sprite("pause").visibility_layer
	var jump_layer := tc.button_sprite("jump").visibility_layer
	var err := ""
	if not drawn.has("Button_jump") or not drawn.has("Base") or not drawn.has("Knob"):
		err = "faltan piezas: %s" % str(names)
	elif drawn.has("Button_pause") or pause_layer != 1:
		err = "el botón de pausa no debe pasar a la capa"
	elif jump_layer != 0:
		err = "el salto se dibuja dos veces"
	elif names.find("Arrow_right") < names.find("Knob"):
		err = "la flecha debe ir sobre la perilla: %s" % str(names)
	else:
		var jr := _view_rect(drawn["Button_jump"])
		var kr := _view_rect(drawn["Knob"])
		var want_knob := Vector2(stick.get_center()) + tc.stick_knob_drawn_offset()
		if jr != Rect2(jump).grow(4.0):
			err = "salto en %s, pieza %s" % [jr, jump]
		elif kr.get_center().distance_to(want_knob) > TOL:
			err = "perilla redondeada: %s != %s" % [kr.get_center(), want_knob]
		elif not str((drawn["Button_jump"]["texture"] as Texture2D).resource_path).begins_with(TouchLayout.HD_DIR):
			err = "el salto no usa la pieza nueva"
		elif absf(float(drawn["Base"]["alpha"]) - 0.85) > TOL:
			err = "opacidad %s != 0,85" % str(drawn["Base"]["alpha"])
	if err == "":
		tc.handle_input(_touch(Vector2(stick.get_center()), false))
		tc.handle_input(_touch(Vector2(jump.get_center())))
		tc.hd_mirror().sync()
		var path := str((_drawn(tc)["Button_jump"]["texture"] as Texture2D).resource_path)
		if path != TouchLayout.HD_DIR + "salto_pulsado.png":
			err = "pulsado dibuja %s" % path
	tc.free()
	_restore(st)
	return true if err == "" else err


func test_fundido_por_encima_atenua_y_el_de_debajo_no() -> Variant:
	var st := _isolate()
	var root := (Engine.get_main_loop() as SceneTree).root
	var tc := TouchControls.new()
	tc.setup(WIDE, UserSettings.active(), false)
	tc.hd_mirror().sync()
	var layers: Array[CanvasLayer] = []
	var fades: Array[ColorRect] = []
	for order in [90, 5]:
		var layer := CanvasLayer.new()
		layer.layer = order
		var fade := ColorRect.new()
		fade.color = Color(0.0, 0.0, 0.0, 0.0)
		fade.size = Vector2(WIDE)
		layer.add_child(fade)
		root.add_child(layer)
		# Fuera del árbol la señal no sale sola.
		(Engine.get_main_loop() as SceneTree).node_added.emit(fade)
		layers.append(layer)
		fades.append(fade)

	var alphas: Array[float] = []
	for step: Array in [[0.0, 0.0], [0.5, 0.0], [1.0, 0.0], [0.0, 1.0]]:
		fades[0].color.a = step[0]
		fades[1].color.a = step[1]
		tc.hd_mirror().sync()
		alphas.append(float(_drawn(tc)["Base"]["alpha"]))
	for layer in layers:
		root.remove_child(layer)
		layer.free()
	tc.free()
	_restore(st)

	var want: Array[float] = [0.85, 0.425, 0.0, 0.85]
	for i in want.size():
		if absf(alphas[i] - want[i]) > TOL:
			return "alfas con fundido %s != %s" % [alphas, want]
	return true


func test_rotulos_y_editor_quedan_encima() -> Variant:
	var st := _isolate()
	var mtc := MenuTouchControls.new()
	mtc.setup(WIDE, UserSettings.active())
	var rects := mtc._label_rects()
	var ok := Rect2(mtc.piece_rect("ok"))
	var err := ""
	if rects.size() != 2 or not ok.encloses(rects[0]):
		err = "rótulos fuera de su botón: %s, OK en %s" % [rects, ok]
	mtc.free()

	var ed := LayoutEditor.new()
	ed.setup(LayoutEditor.Mode.CONTROLS, WIDE, UserSettings.active(), HudLayout.MOBILE, null)
	var covers := ed.preview_touch().cover_rects
	var done := ed.button_hit_rect("done").grow(-LayoutEditor.BUTTON_HIT_PAD)
	if err == "" and not covers.has(done):
		err = "DONE no está entre lo que tapa a los controles: %s" % str(covers)
	ed.free()
	_restore(st)
	return true if err == "" else err


func test_perilla_dentro_del_aro() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var radius := float(TouchLayout.STICK_KNOB_SIZE.x) * 0.5
	var err := ""
	for mode in [TouchLayout.StickMode.FREE, TouchLayout.StickMode.DIRECTIONAL]:
		s.touch_stick_mode = mode
		var tc := TouchControls.new()
		tc.setup(WIDE, s, false)
		var mtc := MenuTouchControls.new()
		mtc.setup(WIDE, s)
		for control: Node in [tc, mtc]:
			var center := Vector2((control.call("piece_rect", TouchLayout.STICK_ID) as Rect2i).get_center())
			control.call("handle_input", _touch(center))
			for deg in range(0, 360, 3):
				for distance in [3.0, 6.0, 8.0, 40.0]:
					control.call("handle_input", _drag(center + Vector2.from_angle(deg_to_rad(deg)) * distance))
					for frame in 3:
						control.call("_process", 1.0 / 60.0)
						(control.call("hd_mirror") as HdLayer.Mirror).sync()
						var drawn := _drawn(control)
						var knob := _view_rect(drawn["Knob"]).get_center()
						var reach := knob.distance_to(_view_rect(drawn["Base"]).get_center()) + radius
						if err == "" and reach > TouchLayout.STICK_RING_INNER_RADIUS + TOL:
							err = "modo %d, %d°, %.0f px: la perilla llega a %.2f" % [mode, deg, distance, reach]
			control.call("handle_input", _touch(center, false))
		tc.free()
		mtc.free()
	_restore(st)
	return true if err == "" else err
