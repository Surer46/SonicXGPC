extends RefCounted
## A221: con un mando conectado en el móvil se elige la interfaz (INTERFACE).

const SAVE_PATH := "user://test_a221_saves.json"
const CONFIG_PATH := "user://test_a221_settings.cfg"
const VIEW := Vector2i(520, 240)


static func _isolate(mode := UserSettings.InterfaceMode.AUTO, mobile := true, pad := true) -> Dictionary:
	var state := {"save": SaveStore.save_path, "config": ScreenMode.config_path}
	SaveStore.save_path = SAVE_PATH
	ScreenMode.config_path = CONFIG_PATH
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.load_saves()
	_reset_runtime()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	TouchAvailability.force_gamepad = pad
	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = true
	UserSettings.active().reset_to_defaults()
	UserSettings.active().interface_mode = mode
	UserSettings.active().apply_all(null)
	MenuAudio.enter()
	GameAudio.shared().stop_all()
	return state


static func _restore(state: Dictionary, nodes: Array = []) -> void:
	for node: Node in nodes:
		node.free()
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.save_path = str(state["save"])
	SaveStore.load_saves()
	ScreenMode.config_path = str(state["config"])
	_reset_runtime()
	GameAudio.shared().stop_all()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)


static func _reset_runtime() -> void:
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()


static func _pad(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _finger(at: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = at
	ev.pressed = pressed
	return ev


static func _screens() -> Dictionary:
	var main := MainMenuScreen.new()
	main.auto_change_scene = false
	main.auto_quit = false
	main.setup(VIEW, true)
	var data := DataSelectScreen.new()
	data.auto_change_scene = false
	data.setup(VIEW, true)
	var acts := ActSelectScreen.new()
	acts.auto_change_scene = false
	acts.setup(VIEW, true)
	var sound := SoundTestScreen.new()
	sound.auto_change_scene = false
	sound.setup(VIEW, true)
	var options := OptionsScreen.new()
	options.auto_change_scene = false
	options.setup(VIEW, true, null, CONFIG_PATH)
	return {"main": main, "data": data, "acts": acts, "sound": sound, "options": options}


static func _pause() -> PauseMenu:
	var menu := PauseMenu.new()
	menu.options_factory = func() -> Node2D:
		var panel := PauseOptionsPanel.new()
		panel.config_path = CONFIG_PATH
		return panel
	menu.setup(VIEW, null, true)
	menu.open()
	if menu.touch_view().is_active():
		menu.touch_view().advance(1.0)
	return menu


func test_guardado_y_saneado() -> Variant:
	var st := _isolate()
	var err := ""
	var settings := UserSettings.new()
	if settings.interface_mode != UserSettings.InterfaceMode.AUTO:
		err += "de fábrica no es AUTO. "
	settings.interface_mode = UserSettings.InterfaceMode.CLASSIC
	settings.save_to(CONFIG_PATH)
	var loaded := UserSettings.new()
	loaded.load_from(CONFIG_PATH)
	if loaded.interface_mode != UserSettings.InterfaceMode.CLASSIC:
		err += "no se guardó CLASSIC. "
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("game", "interface", "tablet")
	cfg.save(CONFIG_PATH)
	loaded.load_from(CONFIG_PATH)
	if loaded.interface_mode != UserSettings.InterfaceMode.AUTO:
		err += "un valor desconocido no quedó en AUTO. "
	_restore(st)
	return true if err == "" else err


func test_los_tres_valores_en_las_seis_pantallas() -> Variant:
	var err := ""
	for mode: int in UserSettings.InterfaceMode.values():
		var st := _isolate(mode)
		var screens := _screens()
		var menu := _pause()
		# AUTO: se venía tocando. TOUCH y CLASSIC aguantan una pulsación del mando.
		if mode != UserSettings.InterfaceMode.AUTO:
			for name: String in screens:
				screens[name].handle_input(_pad(JOY_BUTTON_LEFT_STICK))
			menu.handle_input(_pad(JOY_BUTTON_LEFT_STICK))
		var want: bool = mode != UserSettings.InterfaceMode.CLASSIC
		for name: String in screens:
			if screens[name].touch_view().visible != want:
				err += "%s en modo %d: táctil=%s. " % [name, mode, str(not want)]
		if menu.touch_view().is_active() != want:
			err += "pausa en modo %d: táctil=%s. " % [mode, str(not want)]
		if screens["options"].are_touch_controls_visible() \
				and mode == UserSettings.InterfaceMode.CLASSIC:
			err += "CLASSIC enseña la palanca de menú. "
		_restore(st, screens.values() + [menu])
	return true if err == "" else err


func test_conectar_y_quitar_en_vivo() -> Variant:
	var st := _isolate(UserSettings.InterfaceMode.CLASSIC, true, false)
	var screens := _screens()
	var menu := _pause()
	var err := ""
	for connected: bool in [false, true, false, true]:
		TouchAvailability.force_gamepad = connected
		for name: String in screens:
			screens[name].step()
			if screens[name].touch_view().visible == connected:
				err += "%s con mando=%s no cambió. " % [name, str(connected)]
		menu.step()
		if menu.touch_view().is_active() == connected:
			err += "pausa con mando=%s no cambió. " % str(connected)
	_restore(st, screens.values() + [menu])
	return true if err == "" else err


func test_fila_solo_en_movil_con_mando() -> Variant:
	var err := ""
	for case: Array in [[true, true], [true, false], [false, true]]:
		var st := _isolate(UserSettings.InterfaceMode.AUTO, case[0], case[1])
		var opts := OptionsScreen.new()
		opts.auto_change_scene = false
		opts.setup(VIEW, case[0], null, CONFIG_PATH)
		opts.handle_input(_pad(JOY_BUTTON_LEFT_STICK))
		var want: bool = case[0] and case[1]
		var ids := opts.visible_row_ids().filter(func(id: String) -> bool: return id != "back")
		if ids.has("interface") != want or (want and ids[-1] != "interface"):
			err += "clásica móvil=%s mando=%s: %s. " % [str(case[0]), str(case[1]), str(ids)]
		if case[0]:
			TouchAvailability.forget_buttons()
			opts.rebuild_tabs()
			ids = opts.touch_view().row_ids()
			if ids.has("interface") != want or (want and ids[-1] != "interface"):
				err += "táctil mando=%s: %s. " % [str(case[1]), str(ids)]
			opts._on_touch_tab(2)
			if opts.touch_view().row_ids().has("interface"):
				err += "INTERFACE sigue en CONTROLS. "
		if not case[0] and (TouchAvailability.is_touch_forced() or TouchAvailability.has_interface_option()):
			err += "en PC existe el ajuste. "
		_restore(st, [opts])
	return true if err == "" else err


func test_ida_y_vuelta_desde_las_dos_vistas() -> Variant:
	var st := _isolate()
	var opts := OptionsScreen.new()
	opts.auto_change_scene = false
	opts.setup(VIEW, true, null, CONFIG_PATH)
	var err := ""
	# Clásica (AUTO con mando): se baja hasta INTERFACE, en VIDEO.
	for _i in 10:
		if opts.visible_row_ids()[opts.selected_row] != "interface" or opts.touch_view().visible:
			opts.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	if opts.visible_row_ids()[opts.selected_row] != "interface":
		err += "no se llega a INTERFACE. "
	opts.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if not opts.touch_view().visible or opts.touch_view().cursor_id() != "interface" \
			or not opts.touch_view().show_cursor:
		err += "AUTO -> TOUCH: táctil=%s cursor=%s. " % [
			str(opts.touch_view().visible), opts.touch_view().cursor_id()]
	opts.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if opts.touch_view().visible or opts.visible_row_ids()[opts.selected_row] != "interface" \
			or opts.settings().interface_mode != UserSettings.InterfaceMode.CLASSIC \
			or opts.selected_tab != 0:
		err += "TOUCH -> CLASSIC: tab=%d fila=%d. " % [opts.selected_tab, opts.selected_row]
	# Con el dedo en la clásica: tocar la fila vuelve a TOUCH (CLASSIC -> AUTO -> TOUCH).
	opts.handle_input(_pad(JOY_BUTTON_DPAD_LEFT))
	if opts.settings().interface_mode != UserSettings.InterfaceMode.TOUCH:
		err += "no volvió a TOUCH. "
	_restore(st, [opts])
	return true if err == "" else err


func test_dedo_en_clasica() -> Variant:
	var st := _isolate(UserSettings.InterfaceMode.CLASSIC)
	var main := MainMenuScreen.new()
	main.auto_change_scene = false
	main.setup(VIEW, true)
	var asked: Array[String] = []
	main.scene_requested.connect(func(p: String) -> void: asked.append(p))
	var index := main.visible_row_ids().find("options")
	main.handle_input(_finger(main.classic_view().row_hit_rect(index).get_center()))
	var err := ""
	if main.touch_view().visible or asked != [MenuRoutes.OPTIONS_SCENE]:
		err += "tocar OPTIONS en la clásica: %s. " % str(asked)
	_restore(st, [main])
	return true if err == "" else err


func test_cursor_del_mando_y_del_dedo() -> Variant:
	var st := _isolate(UserSettings.InterfaceMode.TOUCH)
	var menu := _pause()
	var err := ""
	menu.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	if not menu.touch_view().show_cursor or menu.selected_id() != "restart":
		err += "mando: cursor=%s elegida=%s. " % [str(menu.touch_view().show_cursor), menu.selected_id()]
	menu.handle_input(_finger(Vector2(1, 1)))
	menu.handle_input(_finger(Vector2(1, 1), false))
	if menu.touch_view().show_cursor:
		err += "tocar no quitó el cursor. "
	_restore(st, [menu])
	return true if err == "" else err


func test_recorrido_con_mando_en_touch() -> Variant:
	var st := _isolate(UserSettings.InterfaceMode.TOUCH)
	var screens := _screens()
	var err := ""

	var main: MainMenuScreen = screens["main"]
	var asked: Array[String] = []
	main.scene_requested.connect(func(p: String) -> void: asked.append(p))
	var before := main.selected_row_id()
	main.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if main.selected_row_id() == before:
		err += "menú: derecha no movió. "
	while main.selected_row_id() != "options" and err == "":
		main.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	main.handle_input(_pad(JOY_BUTTON_A))
	if not asked.is_empty():
		err += "menú: A no parpadea antes de actuar. "
	main.touch_view().advance(1.0)
	if asked != [MenuRoutes.OPTIONS_SCENE]:
		err += "menú: A no abrió OPTIONS: %s. " % str(asked)

	var data: DataSelectScreen = screens["data"]
	var view := data.touch_view()
	data.handle_input(_pad(JOY_BUTTON_DPAD_UP))
	var column := view.selected_column()
	data.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	if view.selected_column() != column + 1:
		err += "partidas: abajo no movió. "
	if view.play_plate().state() == TouchPlate.State.SELECTED:
		err += "partidas: PLAY dorada sin estar elegida. "
	data.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if view.focus() != DataSelectTouchView.Focus.PLAY \
			or view.play_plate().state() != TouchPlate.State.SELECTED:
		err += "partidas: derecha no llega a PLAY. "
	data.handle_input(_pad(JOY_BUTTON_DPAD_UP))
	if view.focus() != DataSelectTouchView.Focus.MEDAL:
		err += "partidas: no se llega a las flechas. "

	var acts: ActSelectScreen = screens["acts"]
	var zone := acts.selected_zone_index
	acts.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	if acts.selected_zone_index == zone:
		err += "actos: abajo no cambió de zona. "
	var act := acts.selected_act_index
	acts.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if acts.selected_act_index == act:
		err += "actos: derecha no cambió de acto. "

	var sound: SoundTestScreen = screens["sound"]
	var tracks := sound.touch_view()
	sound.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	if sound.selected_index != 1:
		err += "sonido: abajo no movió. "
	sound.handle_input(_pad(JOY_BUTTON_A))
	if not GameAudio.shared().is_music_playing():
		err += "sonido: A no reprodujo. "
	sound.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if tracks.focus() != SoundTestTouchView.Focus.MEDAL:
		err += "sonido: no se llega al medallón. "
	sound.handle_input(_pad(JOY_BUTTON_DPAD_LEFT))
	sound.handle_input(_pad(JOY_BUTTON_DPAD_UP))
	sound.handle_input(_pad(JOY_BUTTON_DPAD_UP))
	sound.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if sound.selected_tab != SoundTestScreen.TAB_SOUNDS:
		err += "sonido: no se cambia de pestaña. "
	# La primera letra no pisa los cuadros de la placa elegida.
	if tracks.row_label(0).position.x < 16.0:
		err += "sonido: texto sobre los cuadros. "

	var opts: OptionsScreen = screens["options"]
	var options_view := opts.touch_view()
	opts.handle_input(_pad(JOY_BUTTON_DPAD_UP))
	opts.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	opts.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	if opts.selected_tab != 2:
		err += "opciones: abajo en pestañas no cambió: %d. " % opts.selected_tab
	opts.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	opts.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	# Con el mando, su tabla va primero.
	if options_view.row_ids()[0] != "up" or options_view.cursor_id() != "down":
		err += "opciones: cursor en %s de %s. " % [options_view.cursor_id(), str(options_view.row_ids())]

	_restore(st, screens.values())
	return true if err == "" else err


## CONTROLS enseña siempre los ajustes táctiles; con mando, además su tabla.
func test_controles_sin_boton_intermedio() -> Variant:
	var st := _isolate(UserSettings.InterfaceMode.AUTO, true, false)
	var opts := OptionsScreen.new()
	opts.auto_change_scene = false
	opts.setup(VIEW, true, null, CONFIG_PATH)
	var view := opts.touch_view()
	var menu := _pause()
	var err := ""
	opts._on_touch_tab(2)
	menu._activate("options")
	var panel := menu.options_panel() as PauseOptionsPanel
	panel.touch_view().tab_selected.emit(2)
	for rows: Array in [view.row_ids(), panel.row_ids()]:
		if rows.has("touch_controls") or not rows.has("move_controls") or not rows.has("opacity"):
			err += "sin mando: %s. " % str(rows)
	TouchAvailability.force_gamepad = true
	opts.step()
	menu.step()
	for rows: Array in [view.row_ids(), panel.row_ids()]:
		if rows[0] != "move_controls" or not rows.has("jump") or rows.has("interface") \
				or rows.has("touch_controls"):
			err += "con mando: %s. " % str(rows)
	TouchAvailability.force_gamepad = false
	opts.step()
	menu.step()
	for rows: Array in [view.row_ids(), panel.row_ids()]:
		if rows.has("jump"):
			err += "quitar el mando no quitó la tabla: %s. " % str(rows)
	_restore(st, [opts, menu])
	return true if err == "" else err


## En la vista más estrecha el texto de las pestañas libra los cuadros.
func test_pestanas_estrechas_libran_los_cuadros() -> Variant:
	var st := _isolate()
	ScreenMode.select(ScreenMode.Aspect.ASPECT_4_3)
	var view := OptionsTouchView.new()
	view.set_layout(Vector2i(320, 240), 40)
	view.set_tabs(["VIDEO", "HUD", "CONTROLS", "GAME", "ENGINE"], 2)
	var err := ""
	for i in 5:
		var label := view.tab_plate(i).get_node("Label") as UiText
		var left := label.position.x - UiText.text_width(label.text) / 2.0
		if left < OptionsTouchView.ROW_TEXT_X:
			err += "%s empieza en %.1f. " % [label.text, left]
	_restore(st, [view])
	return true if err == "" else err


func test_pausa_con_mando_en_touch() -> Variant:
	var st := _isolate(UserSettings.InterfaceMode.TOUCH)
	var menu := _pause()
	var err := ""
	menu.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	menu.handle_input(_pad(JOY_BUTTON_A))
	if menu.screen() != PauseMenu.Screen.MAIN:
		err += "A no parpadea antes de actuar. "
	menu.touch_view().advance(1.0)
	if menu.screen() != PauseMenu.Screen.CONFIRM:
		err += "no salió la confirmación. "
	menu.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
	if not menu.confirm_is_yes():
		err += "no se llega a YES. "
	menu.handle_input(_pad(JOY_BUTTON_B))
	if menu.screen() != PauseMenu.Screen.MAIN:
		err += "B no volvió. "
	while menu.selected_id() != "options" and err == "":
		menu.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
	menu.handle_input(_pad(JOY_BUTTON_A))
	menu.touch_view().advance(1.0)
	var panel := menu.options_panel() as PauseOptionsPanel
	if panel == null or not panel.is_touch_view():
		err += "OPTIONS no abrió la vista táctil. "
	else:
		for _i in 10:
			if panel.touch_view().cursor_id() != "interface":
				menu.handle_input(_pad(JOY_BUTTON_DPAD_DOWN))
		if panel.touch_view().cursor_id() != "interface":
			err += "cursor en %s. " % panel.touch_view().cursor_id()
		menu.handle_input(_pad(JOY_BUTTON_DPAD_RIGHT))
		if panel.is_touch_view() or panel.row_ids()[panel.selected_row] != "interface":
			err += "pausa TOUCH -> CLASSIC: táctil=%s. " % str(panel.is_touch_view())
		menu.handle_input(_pad(JOY_BUTTON_DPAD_LEFT))
		if not panel.is_touch_view() or panel.touch_view().cursor_id() != "interface":
			err += "pausa CLASSIC -> TOUCH falló. "
		menu.handle_input(_pad(JOY_BUTTON_B))
		if menu.screen() != PauseMenu.Screen.MAIN:
			err += "B no cerró OPTIONS. "
	_restore(st, [menu])
	return true if err == "" else err
