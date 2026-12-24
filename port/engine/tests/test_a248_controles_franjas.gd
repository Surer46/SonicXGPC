extends RefCounted
## A248: los controles táctiles se pueden colocar y usar en las franjas negras,
## respetando muescas/esquinas redondeadas y sin mover MOVE HUD ni posiciones
## de fábrica.

const TEST_CONFIG := "user://test_a248_settings.cfg"
const SCREENS: Array[Vector2i] = [Vector2i(2772, 1280), Vector2i(1920, 1200)]
const ASPECTS: Array[ScreenMode.Aspect] = [
	ScreenMode.Aspect.ASPECT_16_9,
	ScreenMode.Aspect.ASPECT_16_10,
	ScreenMode.Aspect.ASPECT_4_3,
	ScreenMode.Aspect.ASPECT_AUTO,
]


static func _isolate(screen: Vector2i, aspect: ScreenMode.Aspect, integer: bool, safe_area := Rect2i()) -> Dictionary:
	var root := (Engine.get_main_loop() as SceneTree).root
	var state := {
		"config_path": ScreenMode.config_path,
		"screen": ScreenMode.screen_size_override,
		"safe": ScreenMode.safe_area_override,
		"aspect": ScreenMode.selected,
		"view": root.content_scale_size,
		"mode": root.content_scale_mode,
		"keep": root.content_scale_aspect,
		"stretch": root.content_scale_stretch,
		"hd": HdLayer.force_enabled,
	}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.screen_size_override = screen
	ScreenMode.safe_area_override = safe_area
	ScreenMode.select(aspect)
	root.content_scale_size = ScreenMode.size_of(aspect, screen)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if integer else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	UiInputHints.reset_runtime_state()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().scaling = ScreenMode.Scaling.SHARP if integer else ScreenMode.Scaling.FILL
	return state


static func _restore(state: Dictionary) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	HdLayer.force_enabled = bool(state["hd"])
	ScreenMode.config_path = str(state["config_path"])
	ScreenMode.screen_size_override = state["screen"]
	ScreenMode.safe_area_override = state["safe"]
	ScreenMode.select(state["aspect"])
	root.content_scale_size = state["view"]
	root.content_scale_mode = state["mode"]
	root.content_scale_aspect = state["keep"]
	root.content_scale_stretch = state["stretch"]
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	for action in [&"move_up", &"move_down", &"move_left", &"move_right", &"jump"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	UserSettings.active().reset_to_defaults()


static func _touch(pos: Vector2, pressed := true, idx := 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _drag(pos: Vector2, idx := 0) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	return ev


static func _expected_controls_rect(view: Vector2i, screen: Vector2i, integer: bool, safe_area: Rect2i) -> Rect2i:
	var rect := HdLayer.screen_rect(view, screen, integer)
	var scale := rect.size / Vector2(view)
	var area := safe_area if safe_area.has_area() else Rect2i(Vector2i.ZERO, screen)
	var from := Vector2i(((Vector2(area.position) - rect.position) / scale).ceil())
	var to := Vector2i(((Vector2(area.end) - rect.position) / scale).floor())
	return Rect2i(from, to - from)


func test_controls_rect_aspectos_escalado_y_muesca() -> Variant:
	var st := _isolate(SCREENS[0], ScreenMode.Aspect.ASPECT_16_9, false)
	var root := (Engine.get_main_loop() as SceneTree).root
	var err := ""
	for screen: Vector2i in SCREENS:
		var notch := Rect2i(110, 0, screen.x - 150, screen.y - 40)
		for aspect: ScreenMode.Aspect in ASPECTS:
			for integer: bool in [false, true]:
				ScreenMode.screen_size_override = screen
				ScreenMode.select(aspect)
				var view := ScreenMode.size_of(aspect, screen)
				root.content_scale_size = view
				root.content_scale_stretch = (
					Window.CONTENT_SCALE_STRETCH_INTEGER if integer else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
				)
				for safe_area: Rect2i in [Rect2i(), notch]:
					ScreenMode.safe_area_override = safe_area
					var got := ScreenMode.controls_rect(view)
					var want := _expected_controls_rect(view, screen, integer, safe_area)
					if got != want:
						err = "screen=%s aspect=%d int=%s notch=%s: got=%s want=%s" % [
							str(screen), aspect, str(integer), str(safe_area), str(got), str(want)
						]
						break
					# El área de controles convertida a ventana nunca se sale del área segura de la ventana.
					var sr := HdLayer.screen_rect(view, screen, integer)
					var xf := HdLayer.view_transform(view, sr)
					var area := safe_area if safe_area.has_area() else Rect2i(Vector2i.ZERO, screen)
					var tl := xf * Vector2(got.position)
					var br := xf * Vector2(got.end)
					if tl.x < float(area.position.x) - 0.01 or tl.y < float(area.position.y) - 0.01 \
							or br.x > float(area.end.x) + 0.01 or br.y > float(area.end.y) + 0.01:
						err = "fuera del área segura de ventana: %s -> (%s..%s) en %s" % [str(got), str(tl), str(br), str(area)]
						break
				if err != "":
					break
			if err != "":
				break
		if err != "":
			break

	# Con AUTO y sin franjas (1920x1200, FILL), controls_rect coincide con safe_rect.
	if err == "":
		var auto_screen := Vector2i(1920, 1200)
		ScreenMode.screen_size_override = auto_screen
		ScreenMode.select(ScreenMode.Aspect.ASPECT_AUTO)
		ScreenMode.safe_area_override = Rect2i()
		var auto_view := ScreenMode.size_of(ScreenMode.Aspect.ASPECT_AUTO, auto_screen)
		root.content_scale_size = auto_view
		root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		if ScreenMode.controls_rect(auto_view) != ScreenMode.safe_rect(auto_view):
			err = "AUTO sin franjas difiere: controls=%s safe=%s" % [
				str(ScreenMode.controls_rect(auto_view)), str(ScreenMode.safe_rect(auto_view))
			]

	# En 4:3 dentro de 2772x1280 FILL, hay franjas a ambos lados (x < 0 y end.x > view.x).
	if err == "":
		ScreenMode.screen_size_override = Vector2i(2772, 1280)
		ScreenMode.select(ScreenMode.Aspect.ASPECT_4_3)
		ScreenMode.safe_area_override = Rect2i()
		var v43 := ScreenMode.size_of(ScreenMode.Aspect.ASPECT_4_3)
		var c43 := ScreenMode.controls_rect(v43)
		if c43.position.x >= 0 or c43.end.x <= v43.x:
			err = "4:3 en 2772x1280 debe incluir franjas: %s" % str(c43)

	# En 16:9 con SCALING SHARP en 1920x1200, hay franjas en los 4 lados.
	if err == "":
		ScreenMode.screen_size_override = Vector2i(1920, 1200)
		ScreenMode.select(ScreenMode.Aspect.ASPECT_16_9)
		var v169 := ScreenMode.size_of(ScreenMode.Aspect.ASPECT_16_9)
		root.content_scale_size = v169
		root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
		var c169 := ScreenMode.controls_rect(v169)
		if c169.position.x >= 0 or c169.position.y >= 0 or c169.end.x <= v169.x or c169.end.y <= v169.y:
			err = "16:9 SHARP en 1920x1200 debe incluir franjas en los 4 lados: %s" % str(c169)

	_restore(st)
	return true if err == "" else err


func test_palanca_y_salto_en_franja_guardar_cargar_y_cambio_ventana() -> Variant:
	var screen := Vector2i(2772, 1280)
	var st := _isolate(screen, ScreenMode.Aspect.ASPECT_4_3, false)
	var view := ScreenMode.size_of(ScreenMode.Aspect.ASPECT_4_3)
	var s := UserSettings.active()

	# Posiciones de fábrica siguen dentro de la vista (no se mueven a las franjas).
	var tc := TouchControls.new()
	tc.setup(view, s, false)
	var factory_stick := tc.piece_rect("stick")
	var factory_jump := tc.piece_rect("jump")
	var view_rect := Rect2i(Vector2i.ZERO, view)
	if not view_rect.encloses(factory_stick) or not view_rect.encloses(factory_jump):
		tc.free()
		_restore(st)
		return "fábrica fuera de la vista: stick=%s jump=%s" % [str(factory_stick), str(factory_jump)]

	# Mover palanca a la franja izquierda y salto a la derecha.
	var want_stick_off := Vector2i(-80, 0)
	var want_jump_off := Vector2i(100, 0)
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_4_3, "stick", want_stick_off)
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_4_3, "jump", want_jump_off)
	s.save_to(TEST_CONFIG)

	var loaded := UserSettings.new()
	loaded.load_from(TEST_CONFIG)
	tc.free()

	var tc2 := TouchControls.new()
	tc2.setup(view, loaded, false)
	var stick_margin := tc2.piece_rect("stick")
	var jump_margin := tc2.piece_rect("jump")
	var err := ""
	if stick_margin.position.x >= 0 or jump_margin.end.x <= view.x:
		err = "no quedaron en las franjas: stick=%s jump=%s" % [str(stick_margin), str(jump_margin)]

	# Pulsar palanca y salto en las franjas.
	if err == "":
		var sc := Vector2(stick_margin.get_center())
		tc2.handle_input(_touch(sc, true, 0))
		tc2.handle_input(_drag(sc + Vector2(18, 0), 0))
		tc2.handle_input(_touch(Vector2(jump_margin.get_center()), true, 1))
		if not bool(tc2.stick_active_directions().get("right", false)) or not tc2.is_button_pressed("jump"):
			err = "no responden toques en las franjas: dirs=%s jump=%s" % [
				str(tc2.stick_active_directions()), str(tc2.is_button_pressed("jump"))
			]
		tc2.release_all()

	# MenuTouchControls también usa controls_rect.
	if err == "":
		var mtc := MenuTouchControls.new()
		mtc.setup(view, loaded)
		var ok_rect := mtc.piece_rect("ok")
		var ms_rect := mtc.piece_rect("stick")
		if ms_rect.position.x >= 0 or ok_rect.end.x <= view.x:
			err = "MenuTouchControls no quedó en franjas: stick=%s ok=%s" % [str(ms_rect), str(ok_rect)]
		mtc.free()

	# Al reducir la ventana (sin franjas), se acerca al borde al dibujar sin alterar el ajuste guardado.
	if err == "":
		ScreenMode.screen_size_override = Vector2i(960, 672)
		tc2._process(1.0 / 60.0)
		var clamped_stick := tc2.piece_rect("stick")
		var clamped_jump := tc2.piece_rect("jump")
		if not view_rect.encloses(clamped_stick) or not view_rect.encloses(clamped_jump):
			err = "al quitar franjas no se acercó al borde: stick=%s jump=%s" % [str(clamped_stick), str(clamped_jump)]
		elif loaded.touch_offset(ScreenMode.Aspect.ASPECT_4_3, "stick") != want_stick_off \
				or loaded.touch_offset(ScreenMode.Aspect.ASPECT_4_3, "jump") != want_jump_off:
			err = "cambiar ventana alteró el ajuste guardado"

	# Al volver a la ventana ancha, regresa a su sitio en la franja.
	if err == "":
		ScreenMode.screen_size_override = screen
		tc2._process(1.0 / 60.0)
		if tc2.piece_rect("stick") != stick_margin or tc2.piece_rect("jump") != jump_margin:
			err = "no regresó a la franja: stick=%s/%s jump=%s/%s" % [
				str(tc2.piece_rect("stick")), str(stick_margin),
				str(tc2.piece_rect("jump")), str(jump_margin)
			]

	tc2.free()
	_restore(st)
	return true if err == "" else err


func test_editor_move_controls_en_franja_y_move_hud_en_vista() -> Variant:
	var screen := Vector2i(1386, 640)
	var st := _isolate(screen, ScreenMode.Aspect.ASPECT_4_3, false)
	HdLayer.force_enabled = true
	var view := Vector2i(320, 240)
	(Engine.get_main_loop() as SceneTree).root.content_scale_size = view
	var s := UserSettings.active()
	var bounds := ScreenMode.controls_rect(view)
	var err := ""

	# MOVE CONTROLS: arrastrar a la franja izquierda y verificar marco, tirador, tamaño y etiqueta en HdLayer.
	var ed := LayoutEditor.new()
	ed.setup(LayoutEditor.Mode.CONTROLS, view, s, HudLayout.MOBILE, null)
	var stick_0 := ed.piece_rect("stick")
	var start := Vector2(stick_0.get_center())
	ed.handle_input(_touch(start, true, 0))
	ed.handle_input(_drag(start + Vector2(-95, 0), 0))
	ed.handle_input(_touch(start + Vector2(-95, 0), false, 0))
	var stick_1 := ed.piece_rect("stick")
	var handle_1 := ed.resize_handle_rect("stick")
	var size_pos := ed.size_label_node().position
	var drawn := ed.frames_drawer().hd_drawn_rects
	if stick_1.position.x >= 0:
		err = "no se pudo arrastrar palanca a la franja: %s (bounds=%s)" % [str(stick_1), str(bounds)]
	elif not bounds.encloses(stick_1) or not bounds.encloses(handle_1):
		err = "palanca o tirador fuera de controls_rect: stick=%s handle=%s bounds=%s" % [
			str(stick_1), str(handle_1), str(bounds)
		]
	elif size_pos.x >= 0.0:
		err = "número de tamaño no siguió a la palanca en la franja: %s" % str(size_pos)
	elif not ed.frames_drawer().hd_active() or drawn.is_empty():
		err = "marcos/tirador/número no se enviaron a HdLayer"
	else:
		var has_negative_in_hd := false
		for r: Rect2 in drawn:
			if r.position.x < 0.0:
				has_negative_in_hd = true
				break
		if not has_negative_in_hd:
			err = "HdLayer no recibió ningún rectángulo en la franja: %s" % str(drawn)

	# Cambiar de tamaño en la franja usando tecla E.
	if err == "":
		var sz_before := ed.working_piece_size("stick")
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.physical_keycode = KEY_E
		ed.handle_input(ev)
		if ed.working_piece_size("stick") <= sz_before:
			err = "no dejó cambiar de tamaño en la franja: %d -> %d" % [sz_before, ed.working_piece_size("stick")]

	# Etiqueta WHEN AVAILABLE de un botón no disponible (cambio) también acompaña en la franja.
	if err == "":
		ed.handle_input(_touch(Vector2(ed.piece_rect("super").get_center()), true, 1))
		ed.handle_input(_drag(Vector2(ed.piece_rect("super").get_center()) + Vector2(95, 0), 1))
		ed.handle_input(_touch(Vector2(ed.piece_rect("super").get_center()), false, 1))
		if ed.availability_label_node().visible and ed.availability_label_node().position.x <= float(view.x) * 0.5:
			err = "etiqueta WHEN AVAILABLE no siguió al botón en la franja: %s" % str(ed.availability_label_node().position)

	# RESET devuelve la palanca dentro de la vista.
	if err == "":
		ed.reset_positions()
		if not Rect2i(Vector2i.ZERO, view).encloses(ed.piece_rect("stick")):
			err = "RESET no devolvió la palanca a la imagen: %s" % str(ed.piece_rect("stick"))
	ed.free()

	# MOVE HUD no sale de la imagen aunque haya franjas.
	if err == "":
		var ed_hud := LayoutEditor.new()
		ed_hud.setup(LayoutEditor.Mode.HUD, view, s, HudLayout.MOBILE, null)
		var stats_0 := ed_hud.piece_rect("stats")
		var hs := Vector2(stats_0.get_center())
		ed_hud.handle_input(_touch(hs, true, 0))
		ed_hud.handle_input(_drag(hs + Vector2(-200, -100), 0))
		ed_hud.handle_input(_touch(hs + Vector2(-200, -100), false, 0))
		var stats_1 := ed_hud.piece_rect("stats")
		if not Rect2i(Vector2i.ZERO, view).encloses(stats_1):
			err = "MOVE HUD salió de la imagen: %s" % str(stats_1)
		ed_hud.free()

	_restore(st)
	return true if err == "" else err


func test_toques_parse_input_event_en_franjas() -> Variant:
	var godot_exe := OS.get_executable_path()
	var script_path := ProjectSettings.globalize_path("res://.scratch/test_a248_live_touch.gd")
	var src := """extends SceneTree

var _step := 0
var _tc: TouchControls = null
var _log_node: Node = null

class InputLogger extends Node:
	var hits: Array[String] = []
	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var t := event as InputEventScreenTouch
			hits.append("touch:%d:%s:(%.1f,%.1f)" % [t.index, str(t.pressed), t.position.x, t.position.y])
		elif event is InputEventScreenDrag:
			var d := event as InputEventScreenDrag
			hits.append("drag:%d:(%.1f,%.1f)" % [d.index, d.position.x, d.position.y])

func _process(_delta: float) -> bool:
	_step += 1
	if _step == 2:
		var win := Vector2i(1386, 640)
		var view := Vector2i(320, 240)
		ScreenMode.screen_size_override = win
		ScreenMode.safe_area_override = Rect2i()
		ScreenMode.select(ScreenMode.Aspect.ASPECT_4_3)
		root.size = win
		root.content_scale_size = view
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL

		TouchAvailability.reset_runtime_state()
		TouchAvailability.force_mobile = true
		TouchAvailability.force_touchscreen = true

		var s := UserSettings.active()
		s.reset_to_defaults()
		s.set_touch_offset(ScreenMode.Aspect.ASPECT_4_3, "stick", Vector2i(-100, 0))
		s.set_touch_offset(ScreenMode.Aspect.ASPECT_4_3, "jump", Vector2i(140, 0))

		_tc = TouchControls.new()
		root.add_child(_tc)
		_tc.setup(view, s, false)
		_log_node = InputLogger.new()
		root.add_child(_log_node)

		var sr := HdLayer.screen_rect(view, win, false)
		var xf := HdLayer.view_transform(view, sr)
		var stick_v := Vector2(_tc.piece_rect("stick").get_center())
		var drag_v := stick_v + Vector2(20.0, 0.0)
		var jump_v := Vector2(_tc.piece_rect("jump").get_center())

		var t1 := InputEventScreenTouch.new()
		t1.index = 0
		t1.pressed = true
		t1.position = xf * stick_v
		Input.parse_input_event(t1)

		var d1 := InputEventScreenDrag.new()
		d1.index = 0
		d1.position = xf * drag_v
		Input.parse_input_event(d1)

		var t2 := InputEventScreenTouch.new()
		t2.index = 1
		t2.pressed = true
		t2.position = xf * jump_v
		Input.parse_input_event(t2)
	elif _step == 4:
		var ok := bool(_tc.stick_active_directions().get("right", false)) and _tc.is_button_pressed("jump")
		print("A248_LIVE:%s:%s" % [str(ok), ",".join((_log_node as InputLogger).hits)])
		_tc.release_all()
		quit(0 if ok else 2)
	return false
"""
	DirAccess.make_dir_recursive_absolute(script_path.get_base_dir())
	var f := FileAccess.open(script_path, FileAccess.WRITE)
	if f == null:
		return "no se pudo escribir %s" % script_path
	f.store_string(src)
	f.close()
	var output := []
	var code := OS.execute(
		godot_exe,
		PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", script_path]),
		output,
		true
	)
	DirAccess.remove_absolute(script_path)
	var joined := "\n".join(output)
	if code != 0 or not joined.contains("A248_LIVE:true:"):
		return "subproceso falló (code=%d): %s" % [code, joined]
	return true
