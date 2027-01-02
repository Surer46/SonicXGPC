extends RefCounted
## A195: pestaña ENGINE de OPTIONS (crédito del port, «MADE IN» y logo de Godot).

const TEST_CONFIG := "user://test_a195_settings.cfg"
const VIEWS: Array[Vector2i] = [Vector2i(520, 240), Vector2i(427, 240), Vector2i(384, 240), Vector2i(320, 224)]


static func _isolate() -> Dictionary:
	var state := {"config_path": ScreenMode.config_path, "selected": ScreenMode.selected}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	_platform(false)
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	MenuRoutes.consume_main_menu_row()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	ScreenMode.selected = state["selected"]


static func _platform(mobile: bool) -> void:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	UiInputHints.reset_runtime_state()


static func _make(view: Vector2i, mobile: bool) -> OptionsScreen:
	_platform(mobile)
	# 520 solo existe en el modo adaptativo.
	ScreenMode.selected = ScreenMode.Aspect.ASPECT_AUTO if view.x == 520 else ScreenMode.aspect_for_width(view.x)
	var opt := OptionsScreen.new()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(view, mobile, UserSettings.active(), TEST_CONFIG)
	return opt


static func _action(action: StringName) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	return ev


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


static func _joy(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _tap(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _current(opt: OptionsScreen) -> String:
	return opt.visible_tab_ids()[opt.selected_tab]


## Toque en móvil y clic en PC: en PC un toque haría aparecer los controles táctiles.
static func _open_engine(opt: OptionsScreen) -> void:
	var pos := opt.tab_bar().tab_rect(4).get_center()
	if TouchAvailability.force_mobile:
		# Vista táctil (A217): la pestaña es una placa.
		opt.handle_input(_tap(opt.touch_view().tab_rect(4).get_center()))
		opt.handle_input(_tap(opt.touch_view().tab_rect(4).get_center(), false))
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = pos
	opt.handle_input(click)


func test_pestana_es_la_ultima_en_pc_y_movil() -> Variant:
	var st := _isolate()
	var err := ""
	for mobile: bool in [false, true]:
		var opt := _make(Vector2i(427, 240), mobile)
		var ids := opt.visible_tab_ids()
		if ids != ["video", "hud", "controls", "game", "engine"]:
			err = "mobile=%s: pestañas %s" % [str(mobile), str(ids)]
		opt.free()
	_restore(st)
	return true if err == "" else err


func test_contenido_centrado_y_libre_en_los_cuatro_anchos() -> Variant:
	var st := _isolate()
	var err := ""
	for mobile: bool in [false, true]:
		for view in VIEWS:
			var opt := _make(view, mobile)
			_open_engine(opt)
			var where := "%s mobile=%s" % [str(view), str(mobile)]
			var tab := opt.engine_tab()
			if tab == null or not opt.missing_assets.is_empty():
				err = "%s: sin contenido (faltan %s)" % [where, str(opt.missing_assets)]
				opt.free()
				break
			var text := tab.label_rect()
			var logo := tab.logo_rect()
			var safe := Rect2(ScreenMode.safe_rect(view))
			var touch: Array[Rect2] = []
			if opt.are_touch_controls_visible():
				touch = opt.touch_controls().occupied_rects()
			var bottom := safe.end.y
			for r in touch:
				bottom = minf(bottom, r.position.y)
			var tabs_bottom := opt.tab_bar().tab_rect(0).end.y
			var center_x := view.x * 0.5
			# Vista táctil (A217): centrado en la zona de la derecha, sin palanca.
			if mobile:
				var zone := Rect2(opt.touch_view().panel_rect())
				center_x = zone.get_center().x
				tabs_bottom = zone.position.y
				bottom = zone.end.y
			var credit := tab.credit_rect()
			var space_above := credit.position.y - tabs_bottom
			var space_below := bottom - logo.end.y

			if logo.size != Vector2(187, 69):
				err = "%s: logo a %s, no a 1:1" % [where, str(logo.size)]
			elif mobile != opt.touch_view().visible or not touch.is_empty():
				err = "%s: vista táctil o palanca inesperada" % where
			elif absf(text.get_center().x - center_x) > 1.0 or absf(logo.get_center().x - center_x) > 1.0:
				err = "%s: sin centrar en horizontal %s %s" % [where, str(text), str(logo)]
			elif not safe.encloses(text) or not safe.encloses(logo):
				err = "%s: fuera de la zona segura %s %s" % [where, str(text), str(logo)]
			elif not safe.encloses(credit) or credit.end.y > text.position.y \
					or absf(credit.get_center().x - center_x) > 1.0:
				err = "%s: crédito mal puesto %s" % [where, str(credit)]
			elif text.end.y > logo.position.y:
				err = "%s: el texto no queda encima del logo" % where
			elif space_above < 0 or space_below < 0 or absf(space_above - space_below) > 8.0:
				err = "%s: sin centrar en vertical (arriba=%s abajo=%s)" % [where, str(space_above), str(space_below)]
			for r in touch:
				if text.intersects(r) or logo.intersects(r):
					err = "%s: bajo un control táctil %s" % [where, str(r)]
			# Las cuatro pestañas, enteras y sin tocarse.
			var tabs := opt.tab_bar().text_rects()
			for i in tabs.size():
				if not safe.encloses(tabs[i]) or (i > 0 and tabs[i - 1].end.x >= tabs[i].position.x):
					err = "%s: pestañas cortadas o juntas %s" % [where, str(tabs)]
			opt.free()
			if err != "":
				break
		if err != "":
			break
	_restore(st)
	return true if err == "" else err


func test_recorrido_en_los_dos_sentidos_sin_cursor_suelto() -> Variant:
	var st := _isolate()
	var err := ""
	var opt := _make(Vector2i(427, 240), false)

	for step: int in [1, -1]:
		var button := JOY_BUTTON_RIGHT_SHOULDER if step > 0 else JOY_BUTTON_LEFT_SHOULDER
		for i in 10:
			var expected := posmod(opt.selected_tab + step, 5)
			opt.handle_input(_joy(button))
			if opt.selected_tab != expected:
				err = "hombro %d: pestaña %d, esperada %d" % [step, opt.selected_tab, expected]
			elif (opt.engine_tab() != null) != (_current(opt) == "engine"):
				err = "contenido ENGINE mal puesto en %s" % _current(opt)

	# Con flechas en las pestañas se entra y se sale de ENGINE.
	# Al pasar por ENGINE el cursor quedó en las pestañas.
	if not opt.focus_in_tabs:
		err = "tras pasar por ENGINE el cursor no está en las pestañas"
	for code: Key in [KEY_RIGHT, KEY_LEFT]:
		for i in 5:
			var before := opt.selected_tab
			opt.handle_input(_key(code))
			if opt.selected_tab == before:
				err = "la flecha no cambió de pestaña en %s" % _current(opt)

	# Arriba, abajo y aceptar no hacen nada en ENGINE.
	_open_engine(opt)
	for code: Key in [KEY_DOWN, KEY_UP, KEY_ENTER]:
		opt.handle_input(_key(code))
		if _current(opt) != "engine" or not opt.focus_in_tabs or opt.selected_row != 0:
			err = "cursor suelto tras %s" % OS.get_keycode_string(code)
	opt.handle_input(_key(KEY_LEFT))
	opt.handle_input(_key(KEY_DOWN))
	if err == "" and (_current(opt) != "game" or opt.focus_in_tabs):
		err = "al salir de ENGINE no se entra en las filas de GAME"

	opt.free()
	_restore(st)
	return true if err == "" else err


func test_volver_atras_desde_engine() -> Variant:
	var st := _isolate()
	var err := ""
	for method: String in ["key", "joy", "back_row"]:
		var opt := _make(Vector2i(427, 240), false)
		var requested: Array[String] = []
		opt.scene_requested.connect(func(p: String) -> void: requested.append(p))
		_open_engine(opt)
		match method:
			"key":
				opt.handle_input(_key(KEY_ESCAPE))
			"joy":
				opt.handle_input(_joy(JOY_BUTTON_B))
			"back_row":
				# Sin guía ni táctil a la vista, como las demás pestañas, hay fila BACK.
				opt._build_tabs_and_content(true)
				opt._arrange(false)
				if opt.visible_row_ids() != ["back"]:
					err = "ENGINE sin fila BACK: %s" % str(opt.visible_row_ids())
				else:
					opt.handle_input(_action(&"move_down"))
					opt.handle_input(_action(&"menu_accept"))
		if err == "" and requested != [MenuRoutes.MAIN_MENU_SCENE]:
			err = "%s: no volvió al menú (%s)" % [method, str(requested)]
		opt.free()
		if err != "":
			break
	_restore(st)
	return true if err == "" else err
