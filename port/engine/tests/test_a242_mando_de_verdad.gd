extends RefCounted
## A242: en móvil, un joypad declarado por el sistema no es un mando hasta que
## manda una entrada; CONTROLS enseña lo táctil y, con mando, ambas cosas.

const CONFIG := "user://test_a242_settings.cfg"
const WIDE := Vector2i(426, 240)
const VIEWS: Array[Vector2i] = [Vector2i(320, 240), WIDE, Vector2i(520, 240)]
const DEVICE := 7
const A217 := preload("res://engine/tests/test_a217_options_tactil.gd")


static func _isolate() -> Dictionary:
	var state := {"config": ScreenMode.config_path, "selected": ScreenMode.selected}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	TouchAvailability.force_joypads = [DEVICE]
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	MenuAudio.enter()
	GameAudio.shared().stop_all()
	return state


static func _restore(state: Dictionary, nodes: Array = []) -> void:
	for node: Node in nodes:
		node.free()
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config"])
	ScreenMode.selected = state["selected"]
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameAudio.shared().stop_all()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


static func _options(view := WIDE) -> OptionsScreen:
	var opt := OptionsScreen.new()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(view, true, UserSettings.active(), CONFIG)
	return opt


static func _pause(view := WIDE) -> PauseMenu:
	var menu := PauseMenu.new()
	menu.options_factory = func() -> Node2D:
		var panel := PauseOptionsPanel.new()
		panel.config_path = CONFIG
		return panel
	menu.setup(view, UserSettings.active(), true)
	menu.open()
	menu.touch_view().advance(1.0)
	menu._activate("options")
	return menu


static func _pad(button: JoyButton = JOY_BUTTON_LEFT_STICK) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = DEVICE
	ev.button_index = button
	ev.pressed = true
	return ev


static func _axis(value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.device = DEVICE
	ev.axis = JOY_AXIS_LEFT_X
	ev.axis_value = value
	return ev


static func _finger(at: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = at
	ev.pressed = pressed
	return ev


func test_solo_cuenta_tras_una_entrada_y_hasta_desconectarse() -> Variant:
	var state := _isolate()
	var err := ""
	if TouchAvailability.has_gamepad() or TouchAvailability.has_interface_option():
		err += "cuenta sin haber mandado nada; "
	TouchAvailability.observe_input(_axis(0.2))
	if TouchAvailability.has_gamepad():
		err += "un eje a medias cuenta; "
	TouchAvailability.observe_input(_axis(-0.9))
	if not TouchAvailability.has_gamepad():
		err += "un eje a fondo no cuenta; "
	Input.joy_connection_changed.emit(DEVICE, false)
	Input.joy_connection_changed.emit(DEVICE, true)
	if TouchAvailability.has_gamepad():
		err += "al reconectar cuenta sin entrada; "
	TouchAvailability.observe_input(_pad())
	if not TouchAvailability.has_gamepad():
		err += "el botón tras reconectar no cuenta; "
	TouchAvailability.force_joypads = []
	if TouchAvailability.has_gamepad():
		err += "cuenta sin estar conectado; "
	TouchAvailability.force_joypads = [DEVICE]
	TouchAvailability.force_mobile = false
	Input.joy_connection_changed.emit(DEVICE, false)
	if not TouchAvailability.has_gamepad():
		err += "en PC basta con que esté conectado; "
	_restore(state)
	return true if err == "" else err


func test_controls_en_options_y_pausa() -> Variant:
	var state := _isolate()
	var opt := _options()
	var menu := _pause()
	var panel := menu.options_panel() as PauseOptionsPanel
	var err := ""
	var controls_idx := opt.visible_tab_ids().find("controls")
	opt._on_touch_tab(controls_idx)
	panel.touch_view().tab_selected.emit(panel.visible_tab_ids().find("controls"))
	for rows: Array in [opt.touch_view().row_ids(), panel.row_ids()]:
		if rows != A217.DIRECT_ROWS:
			err += "joypad mudo: %s; " % str(rows)
	# Cuenta y el dedo sigue mandando: primero lo táctil, con dos RESET.
	TouchAvailability.observe_input(_pad())
	TouchAvailability.forget_buttons()
	opt.step()
	menu.step()
	for rows: Array in [opt.touch_view().row_ids(), panel.row_ids()]:
		# 7 táctiles, las casillas del mando y RESET GAMEPAD.
		if rows.size() != 8 + OptionRows.control_slots().size()or rows.slice(0, 7) != A217.DIRECT_ROWS \
				or rows[7] != "up" or rows[-1] != "reset_pad":
			err += "dedo con mando: %s; " % str(rows)
	var labels := [opt.touch_view().row_label("reset").text, opt.touch_view().row_label("reset_pad").text]
	if labels != ["RESET TOUCH", "RESET GAMEPAD"]:
		err += "rótulos de RESET: %s; " % str(labels)
	Input.joy_connection_changed.emit(DEVICE, false)
	opt.step()
	menu.step()
	for rows: Array in [opt.touch_view().row_ids(), panel.row_ids()]:
		if rows != A217.DIRECT_ROWS:
			err += "desconectado: %s; " % str(rows)
	_restore(state, [opt, menu])
	return true if err == "" else err


func test_con_el_mando_su_tabla_primero_y_el_toque_no_activa() -> Variant:
	var state := _isolate()
	UserSettings.active().interface_mode = UserSettings.InterfaceMode.TOUCH
	TouchAvailability.observe_input(_pad())
	var err := ""
	for in_pause: bool in [false, true]:
		TouchAvailability.forget_buttons()
		var opt: OptionsScreen = null
		var menu: PauseMenu = null
		var view: OptionsTouchView
		var send: Callable
		if in_pause:
			menu = _pause()
			var panel := menu.options_panel() as PauseOptionsPanel
			panel.touch_view().tab_selected.emit(panel.visible_tab_ids().find("controls"))
			view = panel.touch_view()
			send = menu.handle_input
		else:
			opt = _options()
			opt._on_touch_tab(opt.visible_tab_ids().find("controls"))
			view = opt.touch_view()
			send = opt.handle_input
		send.call(_pad())
		if view.row_ids()[0] != "up" or view.row_ids()[-1] != "reset":
			err += "pausa=%s, con mando: %s; " % [str(in_pause), str(view.row_ids())]
		# El primer toque reordena: no puede pulsar lo que ha caído bajo el dedo.
		var at := view.row_rect("up").get_center()
		send.call(_finger(at))
		send.call(_finger(at, false))
		view.advance(1.0)
		if view.row_ids()[0] != "move_controls":
			err += "pausa=%s, con dedo: %s; " % [str(in_pause), str(view.row_ids())]
		if (opt != null and opt.in_layout_editor()) \
				or (menu != null and (menu.options_panel() as PauseOptionsPanel).layout_editor() != null):
			err += "pausa=%s: el toque que reordena activó una fila; " % str(in_pause)
		# El siguiente ya actúa.
		at = view.row_rect("move_controls").get_center()
		send.call(_finger(at))
		send.call(_finger(at, false))
		view.advance(1.0)
		if (opt != null and not opt.in_layout_editor()) \
				or (menu != null and (menu.options_panel() as PauseOptionsPanel).layout_editor() == null):
			err += "pausa=%s: el segundo toque no actuó; " % str(in_pause)
		if opt != null:
			opt.free()
		else:
			menu.free()
	_restore(state)
	return true if err == "" else err


func test_interface_en_la_lista_de_la_pausa_clasica() -> Variant:
	var state := _isolate()
	var menu := _pause()
	var panel := menu.options_panel() as PauseOptionsPanel
	var err := ""
	# El primer botón hace contar el mando y deja la clásica.
	menu.handle_input(_pad())
	menu.step()
	var ids := panel.row_ids()
	if ids.find("interface") != ids.find("animation") - 1:
		err += "filas: %s; " % str(ids)
	for _i in ids.size():
		if panel.row_ids()[panel.selected_row] != "interface":
			menu.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	menu.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if not panel.is_touch_view() or panel.selected_tab != panel.visible_tab_ids().find("video") \
			or panel.touch_view().cursor_id() != "interface":
		err += "a TOUCH: tab=%d cursor=%s; " % [panel.selected_tab, panel.touch_view().cursor_id()]
	menu.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if panel.is_touch_view() or panel.row_ids()[panel.selected_row] != "interface":
		err += "a CLASSIC: fila %d; " % panel.selected_row
	_restore(state, [menu])
	return true if err == "" else err


## VIDEO con INTERFACE y CONTROLS con las dos partes caben en ambas vistas.
func test_caben_a_320_426_y_520() -> Variant:
	var state := _isolate()
	var characters := UserSettings.playable_character_count
	UserSettings.playable_character_count = 2
	TouchAvailability.observe_input(_pad())
	var err := ""
	for size: Vector2i in VIEWS:
		ScreenMode.selected = ScreenMode.Aspect.ASPECT_AUTO if size.x == 520 \
				else ScreenMode.aspect_for_width(size.x)
		TouchAvailability.forget_buttons()
		var opt := _options(size)
		for tab_id: String in ["video", "hud", "controls"]:
			opt._on_touch_tab(opt.visible_tab_ids().find(tab_id))
			var view := opt.touch_view()
			for id: String in view.row_ids():
				view.reveal_row(id)
				view.advance(1.0)
				var row := view.row_rect(id)
				var label := view.row_label(id)
				if not row.has_area() \
						or label.position.x + UiText.text_width(label.text) > row.size.x:
					err += "%s táctil: %s cortada; " % [str(size), id]
				var value := view.value_node(id)
				if view.arrow_rect(id, -1).has_area() and row.position.x + label.position.x \
						+ UiText.text_width(label.text) > view.arrow_rect(id, -1).position.x \
						and absf(value.position.y - label.position.y) < UiStyle.glyph_height():
					err += "%s táctil: %s encimada; " % [str(size), id]
		opt._on_touch_tab(opt.visible_tab_ids().find("video"))
		opt.handle_input(_pad())
		var rects := opt.all_visible_text_rects()
		var bounds := Rect2(Vector2.ZERO, Vector2(size))
		if not opt.visible_row_ids().has("interface") or opt.touch_view().visible:
			err += "%s clásica: %s; " % [str(size), str(opt.visible_row_ids())]
		for i in rects.size():
			if not bounds.encloses(rects[i]):
				err += "%s clásica: fuera %s; " % [str(size), str(rects[i])]
			for j in range(i + 1, rects.size()):
				if rects[i].intersects(rects[j]):
					err += "%s clásica: solape %s %s; " % [str(size), str(rects[i]), str(rects[j])]
		opt.free()
		UiInputHints.reset_runtime_state()
	UserSettings.playable_character_count = characters
	_restore(state)
	return true if err == "" else err
