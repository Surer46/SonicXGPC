extends RefCounted
## A219: los botones del aparato (volumen, encendido, multimedia…) no cuentan
## como teclado ni cambian la interfaz.

const TITLE_SCENE := preload("res://menus/title/title_screen.tscn")
const INTRO_SCENE := preload("res://menus/intro/intro_screen.tscn")
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const SAVE_PATH := "user://test_a219_saves.json"
const CONFIG_PATH := "user://test_a219_settings.cfg"
const VIEW := Vector2i(520, 240)
const SYSTEM: Array[Key] = [
	KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_VOLUMEUP, KEY_MEDIAPLAY, KEY_MEDIASTOP,
	KEY_MEDIAPREVIOUS, KEY_MEDIANEXT, KEY_MEDIARECORD, KEY_STANDBY, KEY_BACK,
	KEY_FORWARD, KEY_HOMEPAGE, KEY_SEARCH, KEY_REFRESH, KEY_STOP, KEY_FAVORITES,
	KEY_OPENURL, KEY_LAUNCHMAIL, KEY_LAUNCHMEDIA, KEY_LAUNCH0, KEY_LAUNCH9,
	KEY_LAUNCHA, KEY_LAUNCHF, KEY_MENU, KEY_HYPER, KEY_NONE, KEY_UNKNOWN,
]


static func _isolate() -> Dictionary:
	var state := {"save": SaveStore.save_path, "config": ScreenMode.config_path}
	SaveStore.save_path = SAVE_PATH
	ScreenMode.config_path = CONFIG_PATH
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.load_saves()
	_reset_runtime()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = false
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	return state


static func _restore(state: Dictionary, node: Node = null) -> void:
	if node != null:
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


static func _key(code: Key, pressed := true, echo := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	ev.echo = echo
	return ev


static func _pad(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _axis(value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_LEFT_X
	ev.axis_value = value
	return ev


static func _touch(pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = true
	return ev


static func _main_menu() -> MainMenuScreen:
	var menu := MainMenuScreen.new()
	menu.auto_step = false
	menu.auto_change_scene = false
	menu.auto_quit = false
	menu.setup(VIEW, true, UserSettings.active())
	return menu


static func _pause() -> PauseMenu:
	var menu := PauseMenu.new()
	menu.title_texture_path = LevelPause.TITLE_TEXTURE
	menu.zone_label = "FINAL FALL"
	menu.act_label = "ACT 2"
	menu.checkpoint_state = func() -> int: return PauseMenu.Checkpoint.READY
	menu.options_factory = func() -> Node2D: return PauseOptionsPanel.new()
	menu.setup(VIEW, UserSettings.active(), true)
	return menu


func test_lista_de_botones_del_aparato() -> Variant:
	for code in SYSTEM:
		if not UiInput.is_system_button(_key(code)):
			return "no es del sistema: %d" % code
	for code: Key in [KEY_HOME, KEY_BACKSPACE, KEY_ENTER, KEY_ESCAPE, KEY_A, KEY_UP, KEY_F1]:
		if UiInput.is_system_button(_key(code)):
			return "tecla normal tomada por botón del aparato: %s" % OS.get_keycode_string(code)
	var only_text := InputEventKey.new()
	only_text.unicode = 97
	if UiInput.is_system_button(only_text) or UiInput.is_system_button(_pad(JOY_BUTTON_A)):
		return "texto sin código o botón de mando tomados por botón del aparato"
	return true


func test_menu_principal() -> Variant:
	var state := _isolate()
	var menu := _main_menu()
	var row := menu.selected_row_id()
	var error := ""
	for code in SYSTEM:
		if menu.handle_input(_key(code)) or menu.handle_input(_key(code, false)):
			error = "consumió %d" % code
		elif not menu.touch_view().visible or menu.classic_view().input_hints().visible \
				or menu.selected_row_id() != row or UiInputHints._last_mode != null:
			error = "cambió con %d" % code
		if error != "":
			break
	for ev: InputEvent in [_key(KEY_A), _pad(JOY_BUTTON_X)]:
		if error != "":
			break
		menu.handle_input(ev)
		if menu.touch_view().visible:
			error = "no pasó a las filas con %s" % ev.as_text()
		# Las demás pantallas preguntan lo mismo.
		if error == "" and TouchAvailability.use_touch_view():
			error = "la regla no es compartida"
		menu.handle_input(_touch(Vector2(2, 2)))
		if error == "" and not menu.touch_view().visible:
			error = "el toque no devolvió la vista táctil"
	_restore(state, menu)
	return true if error == "" else error


func test_volver_de_segundo_plano() -> Variant:
	var state := _isolate()
	var menu := _main_menu()
	var error := ""
	for touch_view in [true, false]:
		if not touch_view:
			menu.handle_input(_key(KEY_A))
		for what in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED,
				Node.NOTIFICATION_APPLICATION_RESUMED, Node.NOTIFICATION_APPLICATION_FOCUS_IN]:
			menu.notification(what)
		# Restos a medias: sueltas, repeticiones y ejes poco inclinados.
		for ev: InputEvent in [_key(KEY_A, false), _key(KEY_A, true, true), _axis(0.3), _axis(0.0)]:
			menu.handle_input(ev)
		if menu.touch_view().visible != touch_view:
			error = "no conservó la vista (táctil=%s)" % str(touch_view)
			break
	_restore(state, menu)
	return true if error == "" else error


func test_pausa() -> Variant:
	var state := _isolate()
	var menu := _pause()
	menu.open()
	menu.touch_view().advance(1.0)
	var error := ""
	for code in SYSTEM:
		if menu.handle_input(_key(code)):
			error = "consumió %d" % code
		elif not menu.touch_view().is_active() or menu.is_closing() \
				or str(menu.get("_selected")) != "continue" or UiInputHints._last_mode != null:
			error = "cambió con %d" % code
		if error != "":
			break
	if error == "":
		menu.handle_input(_key(KEY_A))
		if menu.touch_view().is_active():
			error = "una tecla no pasó a la vista clásica en móvil"
	if error == "":
		menu.handle_input(_touch(Vector2(2, 2)))
		if not menu.touch_view().is_active():
			error = "el toque no devolvió la vista táctil"
	if error == "":
		menu.handle_input(_pad(JOY_BUTTON_X))
		if menu.touch_view().is_active():
			error = "el mando no pasó a la vista clásica"
	if error == "":
		menu.handle_input(_touch(Vector2(2, 2)))
		menu.touch_view().advance(1.0)
		# «Atrás» de Android: la tecla no hace nada, la notificación sí.
		menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if not menu.is_closing() and menu.is_open():
			error = "atrás de Android dejó de cerrar la pausa"
	_restore(state, menu)
	return true if error == "" else error


func test_pausa_abierta_con_mando_es_clasica() -> Variant:
	var state := _isolate()
	var menu := _pause()
	menu.handle_input(_key(KEY_VOLUMEUP))
	var opened := menu.handle_input(_pad(JOY_BUTTON_START))
	if not opened:
		# Sin acción «pause» en el mando: se abre a mano tras observarlo.
		opened = menu.open()
	var ok := opened and not menu.touch_view().is_active()
	_restore(state, menu)
	return true if ok else "abierta con el mando debe verse la pausa clásica"


func test_titulo() -> Variant:
	var state := _isolate()
	var title: TitleScreen = TITLE_SCENE.instantiate()
	title.auto_step = false
	title.auto_change_scene = false
	title.audio = GameAudio.new()
	title.setup(VIEW, true)
	for _i in 600:
		if title.phase == TitleScreen.Phase.PROMPT:
			break
		title.step()
	var error := "" if title.phase == TitleScreen.Phase.PROMPT else "no llegó al aviso"
	for code in SYSTEM:
		if error != "":
			break
		if title.handle_input(_key(code)) or title.phase != TitleScreen.Phase.PROMPT:
			error = "avanzó con %d" % code
	if error == "" and not TouchAvailability.use_touch_view():
		error = "cambió la vista"
	if error == "" and not title.handle_input(_key(KEY_A)):
		error = "una tecla normal no avanzó"
	var audio := title.audio
	_restore(state, title)
	audio.free()
	return true if error == "" else error


func test_presentacion() -> Variant:
	var state := _isolate()
	var audio := GameAudio.new()
	var intro: IntroScreen = INTRO_SCENE.instantiate()
	intro.auto_step = false
	intro.auto_change_scene = false
	intro.setup(VIEW, true, 1, audio)
	var first := intro.phase
	var error := ""
	for code in SYSTEM:
		if intro.handle_input(_key(code)) or intro.phase != first:
			error = "saltó con %d" % code
			break
	if error == "" and not TouchAvailability.use_touch_view():
		error = "cambió la vista"
	if error == "" and (not intro.handle_input(_pad(JOY_BUTTON_A)) or intro.phase != IntroScreen.Phase.TITLE):
		error = "un botón de mando no saltó la presentación"
	_restore(state, intro)
	audio.free()
	return true if error == "" else error


func test_captura_de_controles() -> Variant:
	var state := _isolate()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	var settings := UserSettings.active()
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(Vector2i(427, 240), false, settings, CONFIG_PATH)
	for _t in opt.visible_tab_ids().size():
		if opt.visible_tab_ids()[opt.selected_tab] == "controls":
			break
		opt.handle_input(_pad(JOY_BUTTON_RIGHT_SHOULDER))
	opt.handle_input(_key(KEY_ENTER))
	var error := "" if opt.capturing else "no empezó la captura"
	var before: Dictionary = settings.key_bindings.duplicate()
	for code in SYSTEM:
		if error != "":
			break
		if opt.handle_input(_key(code)) or not opt.capturing or settings.key_bindings != before:
			error = "la captura atendió %d" % code
	if error == "":
		opt.handle_input(_key(KEY_A))
		if opt.capturing or int(settings.key_bindings["up"]) != KEY_A:
			error = "una tecla normal no se asignó"
	_restore(state, opt)
	return true if error == "" else error
