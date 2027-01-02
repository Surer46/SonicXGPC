extends RefCounted
## A77: Opciones con pestañas, controles reasignables y ajustes guardados.
##
## Todas las pruebas usan un archivo temporal propio, restauran ScreenMode.config_path,
## UserSettings.playable_character_count y el InputMap al terminar, y nunca tocan
## user://settings.cfg.

const TEST_CONFIG := "user://test_a77_settings.cfg"
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")
const LEVEL_SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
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
	GamepadIcons.joy_name_override = null
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	MenuRoutes.consume_main_menu_row()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	# El contador de FPS se aparta de lo que otra prueba haya dejado registrado.
	ScreenOccupancy.clear()
	return {"config_path": prev_cfg, "chars": prev_chars}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	UserSettings.playable_character_count = int(state["chars"])
	TouchAvailability.reset_runtime_state()
	GamepadIcons.joy_name_override = null
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	MenuRoutes.consume_main_menu_row()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _key_event(key: Key, pressed := true, echo := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	ev.echo = echo
	return ev


static func _joy_event(btn: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	return ev


static func _touch_event(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _mouse_event(pos: Vector2, pressed := true, device := 0) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.pressed = pressed
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.device = device
	return ev


static func _make_options(size := WIDE, mobile := false, settings: UserSettings = null) -> OptionsScreen:
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(size, mobile, settings, TEST_CONFIG)
	return opt


func test_guardar_y_cargar_ajustes_conserva_claves() -> Variant:
	var st := _isolate()
	# Preescribir video/hud para comprobar que no se pierde.
	var pre := ConfigFile.new()
	pre.set_value(HudLayout.CONFIG_SECTION, HudLayout.CONFIG_KEY, HudLayout.MOBILE)
	pre.save(TEST_CONFIG)

	var s := UserSettings.new()
	s.aspect = ScreenMode.Aspect.ASPECT_4_3
	s.fullscreen = true
	s.scaling = ScreenMode.Scaling.SHARP
	s.scanlines = true
	s.fps_counter = true
	s.hud_style = UserSettings.HudStyle.CLASSIC
	s.animation = UserSettings.AnimationStyle.CLASSIC
	s.rebind_key("up", KEY_W)
	s.rebind_key("jump", KEY_J)
	s.rebind_joy("jump_2", JOY_BUTTON_Y)
	var saved := s.save_to(TEST_CONFIG)

	var loaded := UserSettings.new()
	var ok_load := loaded.load_from(TEST_CONFIG)

	var raw_cfg := ConfigFile.new()
	raw_cfg.load(TEST_CONFIG)
	var kept_hud := str(raw_cfg.get_value(HudLayout.CONFIG_SECTION, HudLayout.CONFIG_KEY, ""))
	var sm_aspect := ScreenMode.load_config()

	_restore(st)

	if not saved or not ok_load:
		return "save=%s load=%s" % [str(saved), str(ok_load)]
	if kept_hud != HudLayout.MOBILE:
		return "video/hud no se conservó: '%s'" % kept_hud
	if sm_aspect != ScreenMode.Aspect.ASPECT_4_3 or loaded.aspect != ScreenMode.Aspect.ASPECT_4_3:
		return "aspect no coincidió con ScreenMode: sm=%d loaded=%d" % [sm_aspect, loaded.aspect]
	if not loaded.fullscreen or loaded.scaling != ScreenMode.Scaling.SHARP:
		return "fullscreen=%s scaling=%d" % [str(loaded.fullscreen), loaded.scaling]
	if not loaded.scanlines or not loaded.fps_counter:
		return "scanlines=%s fps=%s" % [str(loaded.scanlines), str(loaded.fps_counter)]
	if loaded.hud_style != UserSettings.HudStyle.CLASSIC or loaded.animation != UserSettings.AnimationStyle.CLASSIC:
		return "hud_style=%d anim=%d" % [loaded.hud_style, loaded.animation]
	if int(loaded.key_bindings["up"]) != KEY_W or int(loaded.key_bindings["jump"]) != KEY_J:
		return "teclas cargadas incorrectas: %s" % str(loaded.key_bindings)
	if int(loaded.joy_bindings["jump_2"]) != JOY_BUTTON_Y:
		return "mando cargado incorrecto: %s" % str(loaded.joy_bindings)
	return true


func test_archivo_danado_y_valores_invalidos_usan_fabrica() -> Variant:
	var st := _isolate()
	# Archivo corrupto (texto no válido para ConfigFile).
	var f := FileAccess.open(TEST_CONFIG, FileAccess.WRITE)
	f.store_string("[[esto no es un ini válido\n===???\n")
	f.close()

	var s1 := UserSettings.new()
	var loaded_bad := s1.load_from(TEST_CONFIG)

	# Archivo válido sintácticamente pero con valores fuera de rango.
	var cfg := ConfigFile.new()
	cfg.set_value("video", "aspect", "21:9")
	cfg.set_value("video", "fullscreen", "quizas")
	cfg.set_value("video", "scaling", "stretched")
	cfg.set_value("video", "scanlines", 99)
	cfg.set_value("video", "fps_counter", "si")
	cfg.set_value("video", "hud_style", "neon")
	cfg.set_value("game", "animation", "turbo")
	cfg.set_value("controls", "key_up", -5)
	cfg.set_value("controls", "joy_jump", -1)
	cfg.save(TEST_CONFIG)

	var s2 := UserSettings.new()
	s2.load_from(TEST_CONFIG)
	var defaults := UserSettings.read_project_default_controls()
	_restore(st)

	if loaded_bad:
		return "archivo corrupto devolvió load_from=true"
	if s1.aspect != ScreenMode.DEFAULT_ASPECT or s1.fullscreen or s1.scaling != ScreenMode.DEFAULT_SCALING:
		return "archivo corrupto no dejó fábrica: aspect=%d fs=%s sc=%d" % [s1.aspect, str(s1.fullscreen), s1.scaling]
	if s2.aspect != ScreenMode.DEFAULT_ASPECT or s2.fullscreen or s2.scaling != ScreenMode.DEFAULT_SCALING:
		return "valores inválidos de video no se ignoraron"
	if s2.scanlines or s2.fps_counter or s2.hud_style != UserSettings.HudStyle.PLUS or s2.animation != UserSettings.AnimationStyle.CLASSIC:
		return "valores inválidos de hud/anim/scanlines/fps no se ignoraron"
	if s2.key_bindings != defaults["keys"] or s2.joy_bindings != defaults["joy"]:
		return "controles inválidos no conservaron fábrica"
	return true


func test_intercambio_cancelar_timeout_y_reset() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var opt := _make_options(WIDE, false, s)

	# Ir a pestaña CONTROLS (tab 2).
	opt.handle_input(_joy_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	opt.handle_input(_joy_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	var tab_id := opt.visible_tab_ids()[opt.selected_tab]

	# Fila 0 = UP, columna KEYBOARD. Empezar captura y asignar DOWN -> intercambio.
	var orig_up := int(s.key_bindings["up"])
	var orig_down := int(s.key_bindings["down"])
	opt.handle_input(_key_event(KEY_ENTER, true))
	var cap_on := opt.capturing
	opt.handle_input(_key_event(orig_down as Key, true))
	var swapped_up := int(s.key_bindings["up"])
	var swapped_down := int(s.key_bindings["down"])
	var cap_after := opt.capturing

	# Capturar y cancelar con Esc -> no cambia.
	opt.handle_input(_key_event(KEY_ENTER, true))
	opt.handle_input(_key_event(KEY_ESCAPE, true))
	var cap_after_esc := opt.capturing
	var after_esc_up := int(s.key_bindings["up"])

	# Capturar y esperar 8 segundos (480 ticks) -> cancela solo.
	opt.handle_input(_key_event(KEY_ENTER, true))
	for _i in OptionsScreen.CAPTURE_TIMEOUT_TICKS - 1:
		opt.step()
	var cap_at_479 := opt.capturing
	opt.step()
	var cap_at_480 := opt.capturing

	# Cambiar a columna GAMEPAD e intercambiar UP y JUMP.
	var orig_joy_up := int(s.joy_bindings["up"])
	var orig_joy_jump := int(s.joy_bindings["jump"])
	opt.handle_input(_key_event(KEY_RIGHT, true))
	opt.handle_input(_key_event(KEY_ENTER, true))
	opt.handle_input(_joy_event(orig_joy_jump as JoyButton, true))
	var swapped_joy_up := int(s.joy_bindings["up"])
	var swapped_joy_jump := int(s.joy_bindings["jump"])

	# Activar RESET tocando el texto RESET -> vuelve a valores de project.godot.
	var reset_rect := opt.control_action_hit_rect("reset")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = reset_rect.get_center()
	opt.handle_input(click)
	var reset_up := int(s.key_bindings["up"])
	var reset_down := int(s.key_bindings["down"])
	var reset_joy_up := int(s.joy_bindings["up"])
	var reset_joy_jump := int(s.joy_bindings["jump"])

	opt.free()
	_restore(st)

	if tab_id != "controls":
		return "R no cambió a controls: %s" % tab_id
	if not cap_on or cap_after or swapped_up != orig_down or swapped_down != orig_up:
		return "intercambio de teclas falló: up=%d down=%d" % [swapped_up, swapped_down]
	if cap_after_esc or after_esc_up != swapped_up:
		return "Esc no canceló captura limpiamente"
	if not cap_at_479 or cap_at_480:
		return "timeout 8s falló: at479=%s at480=%s" % [str(cap_at_479), str(cap_at_480)]
	if swapped_joy_up != orig_joy_jump or swapped_joy_jump != orig_joy_up:
		return "intercambio de mando falló: up=%d jump=%d" % [swapped_joy_up, swapped_joy_jump]
	if reset_up != orig_up or reset_down != orig_down or reset_joy_up != orig_joy_up or reset_joy_jump != orig_joy_jump:
		return "RESET no restauró project.godot"
	return true


func test_tecla_reasignada_llega_a_human_input_y_menus_siempre_responden() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.rebind_key("right", KEY_D)
	s.rebind_key("down", KEY_S)
	s.rebind_key("jump_2", KEY_K)
	s.apply_controls_to_input_map()

	var hi := HumanInput.new()
	# Simular pulsación física de KEY_D y KEY_K en Input.
	Input.parse_input_event(_key_event(KEY_D, true))
	Input.parse_input_event(_key_event(KEY_K, true))
	Input.flush_buffered_events()
	var state_pressed := hi.poll()
	Input.parse_input_event(_key_event(KEY_D, false))
	Input.parse_input_event(_key_event(KEY_K, false))
	Input.flush_buffered_events()
	var state_released := hi.poll()

	# Aunque move_down sea KEY_S, flecha abajo sigue navegando en opciones.
	var opt := _make_options(WIDE, false, s)
	var row0 := opt.selected_row
	opt.handle_input(_key_event(KEY_DOWN, true))
	var row1 := opt.selected_row
	opt.free()
	_restore(st)

	if not state_pressed.right or not state_pressed.jump_held or not state_pressed.jump_pressed:
		return "HumanInput no leyó teclas reasignadas: right=%s jump=%s/%s" % [
			str(state_pressed.right), str(state_pressed.jump_held), str(state_pressed.jump_pressed)
		]
	if state_released.right or state_released.jump_held:
		return "HumanInput no soltó teclas reasignadas"
	if row0 != 0 or row1 != 1:
		return "flechas dejaron de navegar tras reasignar: %d -> %d" % [row0, row1]
	return true


func test_solo_se_dibuja_lo_que_funciona_y_hud_style_condicional() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	# Escritorio, 1 personaje jugable (Sonic).
	var opt_pc := _make_options(WIDE, false, s)
	var tabs := opt_pc.visible_tab_ids()
	var video_pc := opt_pc.visible_row_ids()
	opt_pc.handle_input(_joy_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	var hud_pc := opt_pc.visible_row_ids()
	opt_pc.handle_input(_joy_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	var ctrl_rows := opt_pc.visible_row_ids()
	opt_pc.handle_input(_joy_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	var game_rows := opt_pc.visible_row_ids()
	opt_pc.free()

	# Móvil: FULLSCREEN no aparece.
	var opt_mob := _make_options(WIDE, true, s)
	var video_mob := opt_mob.visible_row_ids()
	opt_mob.free()

	# Con 2 personajes jugables, HUD STYLE sí aparece en HUD.
	UserSettings.playable_character_count = 2
	var opt_two := _make_options(WIDE, false, s)
	var video_two := opt_two.visible_row_ids()
	opt_two.handle_input(_joy_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	var hud_two := opt_two.visible_row_ids()
	opt_two.free()

	_restore(st)

	if tabs != ["video", "hud", "controls", "game", "engine"]:
		return "pestañas inesperadas: %s" % str(tabs)
	if video_pc != ["screen_size", "fullscreen", "scaling", "scanlines", "fps_counter"]:
		return "filas VIDEO PC: %s" % str(video_pc)
	if hud_pc != ["global_hud_style", "hud_levels", "hud_special", "hud_bonus", "effect_hud_style"]:
		return "filas HUD PC (1 personaje): %s" % str(hud_pc)
	if video_mob.has("fullscreen"):
		return "FULLSCREEN salió en móvil: %s" % str(video_mob)
	if video_two.has("hud_style"):
		return "HUD STYLE sigue en VIDEO: %s" % str(video_two)
	if not hud_two.has("hud_style"):
		return "HUD STYLE no salió en HUD con 2 personajes: %s" % str(hud_two)
	# A302: en depuración Tails es elegible y suma SWITCH.
	if ctrl_rows != ["up", "down", "left", "right", "jump", "jump_2", "swap", "reset"]:
		return "filas CONTROLS: %s" % str(ctrl_rows)
	if game_rows != ["super_stars", "super_cancel", "tails_flight_cancel", "animation", "camera",
			"background_style", "sprite_style", "jump_style", "music_volume", "sfx_volume"]:
		return "filas GAME: %s" % str(game_rows)
	return true


func test_hud_animator_y_overlay_reciben_cambios_al_momento() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	# Montar nivel real (sin abrir ventana) para probar LevelHud y PlayerAnimator.
	var sc: Node2D = LEVEL_SCENE.instantiate()
	sc.setup(WIDE, true, ReplayInput.new())
	var hud: LevelHud = sc.hud
	var anim := PlayerAnimator.new()
	anim.target = sc.player
	anim._ready()

	var overlay := ScreenOverlay.new()
	overlay._ready()

	var init_hud := hud.style
	var init_rot := anim.classic_rotation
	var init_scan := overlay.scanlines_enabled
	var init_fps := overlay.fps_enabled

	# Cambiar ajustes y aplicar.
	s.hud_style = UserSettings.HudStyle.CLASSIC
	s.animation = UserSettings.AnimationStyle.SMOOTH
	s.scanlines = true
	s.fps_counter = true
	s.apply_all(null)

	var after_hud := hud.style
	var after_rot := anim.classic_rotation
	var after_scan := overlay.scanlines_enabled
	var after_fps := overlay.fps_enabled
	var fps_pos := overlay.fps_node().position

	# Volver a valores por defecto.
	s.hud_style = UserSettings.HudStyle.PLUS
	s.animation = UserSettings.AnimationStyle.CLASSIC
	s.scanlines = false
	s.fps_counter = false
	s.apply_all(null)
	var back_hud := hud.style
	var back_rot := anim.classic_rotation

	overlay.free()
	anim.free()
	sc.free()
	_restore(st)

	if init_hud != LevelHud.Style.PLUS or after_hud != LevelHud.Style.CLASSIC or back_hud != LevelHud.Style.PLUS:
		return "HUD style no se actualizó al momento: %d -> %d -> %d" % [init_hud, after_hud, back_hud]
	if not init_rot or after_rot or not back_rot:
		return "PlayerAnimator no recibió CLASSIC/SMOOTH al momento"
	if init_scan or init_fps or not after_scan or not after_fps:
		return "ScreenOverlay no recibió scanlines/fps al momento"
	if fps_pos.x < WIDE.x - 16 or fps_pos.y < WIDE.y - 20:
		return "FPS counter no está en esquina inferior derecha: %s" % str(fps_pos)
	return true


func test_volver_al_titulo_con_menu_abierto_y_toque_emulado() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var opt := _make_options(WIDE, false, s)

	# Ignora ratón emulado desde toque.
	var back_hint_rect := opt.input_hints().back_hit_rect()
	var requested: Array[String] = []
	opt.scene_requested.connect(func(p: String) -> void: requested.append(p))
	var emu_handled := opt.handle_input(_mouse_event(back_hint_rect.get_center(), true, InputEvent.DEVICE_ID_EMULATION))
	var req_after_emu := requested.size()

	# Dos clics reales en la flecha izquierda de SCREEN SIZE: 16:9 -> AUTO -> 4:3 al momento.
	var ss_row := opt.option_row("screen_size")
	opt.handle_input(_mouse_event(ss_row.left_arrow_hit_rect().get_center(), true, 0))
	opt.handle_input(_mouse_event(ss_row.left_arrow_hit_rect().get_center(), true, 0))
	var size_after_toggle := opt.view_size

	# Esc vuelve al menú principal seleccionado en OPTIONS.
	opt.handle_input(_key_event(KEY_ESCAPE, true))
	opt.free()

	var mm: MainMenuScreen = MAIN_MENU_SCENE.instantiate()
	mm.auto_step = false
	mm.auto_change_scene = false
	mm.setup(ScreenMode.size_of(ScreenMode.current()), false)
	var menu_row := mm.selected_row_id()
	var menu_size := mm.view_size
	mm.free()

	_restore(st)

	if emu_handled or req_after_emu != 0:
		return "ratón emulado no fue ignorado: handled=%s req=%d" % [str(emu_handled), req_after_emu]
	if size_after_toggle != CLASSIC:
		return "SCREEN SIZE no actualizó view_size al momento: %s" % str(size_after_toggle)
	if requested != [MenuRoutes.MAIN_MENU_SCENE]:
		return "Esc no pidió MAIN_MENU_SCENE: %s" % str(requested)
	if menu_row != MainMenuScreen.ROW_ID_OPTIONS:
		return "menú principal no quedó en OPTIONS tras volver de opciones: %s" % menu_row
	if menu_size != CLASSIC:
		return "menú principal no heredó el 4:3 guardado: %s" % str(menu_size)
	return true


func test_sin_solapes_ni_cortes_en_ambas_vistas() -> Variant:
	var st := _isolate()
	# Activar 2 personajes para validar también con la fila HUD STYLE presente.
	UserSettings.playable_character_count = 2
	var s := UserSettings.active()

	for view in [WIDE, CLASSIC]:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		var opt := _make_options(view, false, s)
		for tab_i in opt.visible_tab_ids().size():
			if tab_i > 0:
				opt.handle_input(_joy_event(JOY_BUTTON_RIGHT_SHOULDER, true))
			var err := _check_rects(opt, bounds, "%s/%s" % [str(view), opt.visible_tab_ids()[tab_i]])
			if err != "":
				opt.free()
				_restore(st)
				return err
			# En CONTROLS, comprobar también con PRESS KEY y PRESS BUTTON activos.
			if opt.visible_tab_ids()[tab_i] == "controls":
				opt.handle_input(_key_event(KEY_ENTER, true))
				var err_pk := _check_rects(opt, bounds, "%s/controls/PRESS_KEY" % str(view))
				opt.handle_input(_key_event(KEY_ESCAPE, true))
				opt.handle_input(_key_event(KEY_RIGHT, true))
				opt.handle_input(_key_event(KEY_ENTER, true))
				var err_pb := _check_rects(opt, bounds, "%s/controls/PRESS_BUTTON" % str(view))
				opt.handle_input(_key_event(KEY_ESCAPE, true))
				if err_pk != "":
					opt.free()
					_restore(st)
					return err_pk
				if err_pb != "":
					opt.free()
					_restore(st)
					return err_pb
		opt.free()

	_restore(st)
	return true


static func _check_rects(opt: OptionsScreen, bounds: Rect2, tag: String) -> String:
	var rects := opt.all_visible_text_rects()
	if rects.is_empty():
		return "%s: sin rectángulos visibles" % tag
	for i in rects.size():
		var r := rects[i]
		if not bounds.encloses(r):
			return "%s: rect %d (%s) se sale de %s" % [tag, i, str(r), str(bounds)]
		for j in range(i + 1, rects.size()):
			if r.intersects(rects[j]):
				return "%s: solape entre %s y %s" % [tag, str(r), str(rects[j])]
	return ""
