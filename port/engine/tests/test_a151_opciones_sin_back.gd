extends RefCounted
## A151: OPTIONS oculta la fila BACK cuando la guía de controles o el botón
## táctil BACK ya están visibles, y permite volver pulsando la guía.

const TEST_CONFIG := "user://test_a151_settings.cfg"
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const WIDE := Vector2i(427, 240)
const CLASSIC := Vector2i(320, 224)


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	var prev_chars := UserSettings.playable_character_count
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	UserSettings.playable_character_count = UserSettings.PLAYABLE_CHARACTER_COUNT
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	GamepadIcons.reset_overrides()
	GamepadIcons.force_connected = false
	UiInputHints.reset_runtime_state()
	MenuRoutes.consume_main_menu_row()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg, "chars": prev_chars}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	UserSettings.playable_character_count = int(state["chars"])
	TouchAvailability.reset_runtime_state()
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	MenuRoutes.consume_main_menu_row()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _make_options(view: Vector2i, mobile: bool, s: UserSettings) -> OptionsScreen:
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(view, mobile, s, TEST_CONFIG)
	return opt


static func _key(code: Key, pressed: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	return ev


static func _joy(btn: JoyButton, pressed: bool) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	return ev


static func _mouse(pos: Vector2, pressed: bool, device_id: int = 0) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.device = device_id
	return ev


static func _touch(pos: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	ev.device = 0
	return ev


func test_sin_back_con_guia_visible_en_todas_las_pestanas_y_pagina_tactil() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	for pad in [false, true]:
		TouchAvailability.force_mobile = false
		TouchAvailability.force_touchscreen = false
		GamepadIcons.force_connected = pad
		UiInputHints.reset_runtime_state()
		var opt := _make_options(WIDE, false, s)
		if not opt.input_hints().visible:
			err = "guía no visible en PC (pad=%s)" % str(pad)
			opt.free()
			break

		var hint_top_before := opt.input_hints().top_y()
		var tab_rects_before := opt.tab_bar().text_rects()

		for tab_i in opt.visible_tab_ids().size():
			if tab_i > 0:
				opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
			var tab_id := opt.visible_tab_ids()[tab_i]
			if opt.visible_row_ids().has("back"):
				err = "%s (pad=%s): no debe mostrar BACK con la guía visible" % [tab_id, str(pad)]
				break
			if tab_id == "video":
				var r_scan := opt.option_row("scanlines")
				var r_fps := opt.option_row("fps_counter")
				var dy := int(r_fps.row_hit_rect().position.y - r_scan.row_hit_rect().position.y)
				if dy != OptionsClassicView.LIST_STEP_Y:
					err = "VIDEO (pad=%s): separación inesperada scanlines->fps_counter=%d (esperado %d)" % [
						str(pad), dy, OptionsClassicView.LIST_STEP_Y
					]
					break

		if err == "":
			if opt.input_hints().top_y() != hint_top_before:
				err = "la guía se movió al cambiar de pestaña (pad=%s)" % str(pad)
			elif opt.tab_bar().text_rects() != tab_rects_before:
				err = "las pestañas se movieron al cambiar de pestaña (pad=%s)" % str(pad)
		opt.free()
		if err != "":
			break

	_restore(st)
	return true if err == "" else err


func test_sin_back_con_tactil_visible_y_con_back_si_no_se_ve_ninguna() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	# Móvil en 16:9: vista táctil sin fila BACK ni palanca (A217).
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	GamepadIcons.force_connected = false
	UiInputHints.reset_runtime_state()
	var opt_mob := _make_options(WIDE, true, s)
	if not opt_mob.touch_view().visible or opt_mob.are_touch_controls_visible():
		err = "en móvil 16:9 debe verse la vista táctil sin palanca"
	elif opt_mob.input_hints().visible:
		err = "guía visible en móvil"
	elif opt_mob.visible_row_ids().has("back"):
		err = "VIDEO móvil con táctil visible no debe tener fila BACK"
	opt_mob.free()

	# Móvil 4:3: vista táctil en todas las pestañas y en la subpágina, sin fila BACK.
	if err == "":
		TouchAvailability.reset_runtime_state()
		TouchAvailability.force_mobile = true
		TouchAvailability.force_touchscreen = true
		GamepadIcons.force_connected = false
		UiInputHints.reset_runtime_state()
		var opt_43 := _make_options(CLASSIC, true, s)
		for tab_i in opt_43.visible_tab_ids().size():
			opt_43._on_touch_tab(tab_i)
			var tab_id := opt_43.visible_tab_ids()[tab_i]
			if not opt_43.touch_view().visible:
				err = "móvil 4:3/%s: sin vista táctil" % tab_id
				break
			if opt_43.visible_row_ids().has("back"):
				err = "móvil 4:3/%s: fila BACK en la vista táctil" % tab_id
				break
			if tab_id == "controls":
				opt_43._on_touch_button("touch_controls")
				if not opt_43.in_touch_page() or opt_43.visible_row_ids().has("back"):
					err = "móvil 4:3/touch_page: no abrió o muestra BACK"
					break
				opt_43._on_touch_back()
		opt_43.free()

	_restore(st)
	return true if err == "" else err


func test_volver_con_escape_b_y_clic_o_toque_en_guia() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	var methods := ["esc", "joy_b", "hint_click"]
	for method in methods:
		for tab_idx in 4:
			TouchAvailability.reset_runtime_state()
			TouchAvailability.force_mobile = false
			TouchAvailability.force_touchscreen = false
			GamepadIcons.force_connected = (method == "joy_b")
			UiInputHints.reset_runtime_state()
			var opt := _make_options(WIDE, false, s)
			for _k in tab_idx:
				opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
			# Si venimos de _joy en method distinto, devolver a teclado para que se vea ESC BACK.
			if method == "hint_click":
				opt.handle_input(_key(KEY_DOWN, true))
			var tab_id := opt.visible_tab_ids()[tab_idx]
			opt.selected_row = mini(1, opt.visible_row_ids().size() - 1)
			var requested: Array[String] = []
			opt.scene_requested.connect(func(p: String) -> void: requested.append(p))

			var hit := opt.input_hints().back_hit_rect()
			if hit.size == Vector2.ZERO:
				err = "%s/%s: back_hit_rect vacío" % [tab_id, method]
				opt.free()
				break

			match method:
				"esc":
					opt.handle_input(_key(KEY_ESCAPE, true))
				"joy_b":
					opt.handle_input(_joy(JOY_BUTTON_B, true))
				"hint_click":
					opt.handle_input(_mouse(hit.get_center(), true))

			var ok := requested == [MenuRoutes.MAIN_MENU_SCENE]
			opt.free()
			if not ok:
				err = "%s/%s: no pidió MAIN_MENU_SCENE (%s)" % [tab_id, method, str(requested)]
				break
		if err != "":
			break

	# Desde página TOUCH CONTROLS: volver (tecla o botón, que además cambia a la
	# clásica) regresa a CONTROLS, no al menú principal.
	if err == "":
		for method in ["esc", "joy_b"]:
			TouchAvailability.reset_runtime_state()
			TouchAvailability.force_mobile = false
			TouchAvailability.force_touchscreen = true
			GamepadIcons.force_connected = (method == "joy_b")
			UiInputHints.reset_runtime_state()
			TouchAvailability.observe_input(_touch(Vector2(1, 1), true))
			var opt_tp := _make_options(WIDE, false, s)
			opt_tp._on_touch_tab(1)
			opt_tp._on_touch_button("touch_controls")
			if not opt_tp.in_touch_page():
				err = "touch_page/%s: no abrió la página" % method
				opt_tp.free()
				break
			var requested_tp: Array[String] = []
			opt_tp.scene_requested.connect(func(p: String) -> void: requested_tp.append(p))
			match method:
				"esc":
					opt_tp.handle_input(_key(KEY_ESCAPE, true))
				"joy_b":
					opt_tp.handle_input(_joy(JOY_BUTTON_B, true))
			var still_tp := opt_tp.in_touch_page()
			opt_tp.free()
			if still_tp or not requested_tp.is_empty():
				err = "touch_page/%s: no volvió a CONTROLS (in_tp=%s req=%s)" % [method, str(still_tp), str(requested_tp)]
				break

	_restore(st)
	return true if err == "" else err


func test_cambio_en_marcha_conserva_fila_y_ajusta_si_era_back() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	# En PC 4:3 con touchscreen: con teclado se ve la guía; al tocar pasa a la
	# vista táctil (A217) y en ninguna hay BACK. La fila clásica se conserva.
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = true
	GamepadIcons.force_connected = false
	UiInputHints.reset_runtime_state()
	var opt := _make_options(CLASSIC, false, s)
	opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true)) # CONTROLS
	opt.handle_input(_key(KEY_UP, true))
	opt.handle_input(_key(KEY_DOWN, true)) # modo teclado -> guía visible, sin BACK
	if opt.visible_row_ids().has("back"):
		err = "PC 4:3 con teclado no debe tener BACK"
	else:
		opt.selected_row = 2
		opt.handle_input(_touch(Vector2(160, 12), true))
		if not opt.touch_view().visible or opt.visible_row_ids().has("back"):
			err = "PC 4:3 tras toque: falta la vista táctil o sobra BACK"
		elif opt.selected_row != 2:
			err = "perdió fila intermedia al pasar a táctil: %d" % opt.selected_row
		else:
			opt.handle_input(_key(KEY_LEFT, true))
			if opt.touch_view().visible or opt.selected_row != 2:
				err = "perdió fila intermedia al volver a teclado: %d" % opt.selected_row
	opt.free()

	_restore(st)
	return true if err == "" else err
