extends RefCounted
## Pruebas de A85: menú principal, progreso, ayudas en PC y controles táctiles
## en los menús (menú principal y Opciones).

const TITLE_SCENE := preload("res://menus/title/title_screen.tscn")
const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const TEST_CONFIG := "user://test_a85_settings.cfg"


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	var prev_chars := UserSettings.playable_character_count
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	UserSettings.playable_character_count = UserSettings.PLAYABLE_CHARACTER_COUNT
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	OptionsControlsTab.joy_name_override = null
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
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
	OptionsControlsTab.joy_name_override = null
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _key(keycode: Key, pressed := true, echo := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = pressed
	ev.echo = echo
	return ev


static func _joy(btn: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	return ev


static func _touch(pos: Vector2, pressed := true, index := 0, device := 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	ev.device = device
	return ev


static func _drag(pos: Vector2, index := 0, device := 0) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	ev.index = index
	ev.device = device
	return ev


static func _make_menu(size: Vector2i = VIEW_16_9, mobile: Variant = false, settings: UserSettings = null) -> MainMenuScreen:
	var mm: MainMenuScreen = MAIN_MENU_SCENE.instantiate()
	mm.auto_step = false
	mm.auto_change_scene = false
	mm.auto_quit = false
	mm.setup(size, mobile, settings)
	return mm


static func _make_options(size: Vector2i = VIEW_16_9, mobile: Variant = false, settings: UserSettings = null) -> OptionsScreen:
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(size, mobile, settings, TEST_CONFIG)
	return opt


static func _check_rects(rects: Array[Rect2], bounds: Rect2, tag: String) -> String:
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


func test_filas_visibles_bloqueadas_progreso_y_exit_siempre() -> Variant:
	var st := _isolate()

	# 1. Por defecto (sin partida, 0 actos, no debug) en PC: sin CONTINUE,
	# TIME ATTACK y ACT SELECT bloqueadas (484854 + LOCKED), EXIT visible.
	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = false
	var mm := _make_menu(VIEW_16_9, false)
	var rows_pc := mm.visible_row_ids()
	var ta_locked := mm.is_row_locked(MainMenuScreen.ROW_ID_TIME_ATTACK)
	var as_locked := mm.is_row_locked(MainMenuScreen.ROW_ID_ACT_SELECT)
	var ta_node := mm.row_text_node(MainMenuScreen.ROW_ID_TIME_ATTACK)
	var ta_lock_node := mm.row_locked_node(MainMenuScreen.ROW_ID_TIME_ATTACK)
	var ta_img := ta_node.compose_image()
	var ta_has_locked_color := false
	if ta_img != null:
		for y in ta_img.get_height():
			for x in ta_img.get_width():
				var px := ta_img.get_pixel(x, y)
				if px.is_equal_approx(UiStyle.COLOR_LOCKED):
					ta_has_locked_color = true
					break
			if ta_has_locked_color:
				break
	var ta_lock_vis := ta_lock_node.visible
	var ta_lock_txt := ta_lock_node.text
	var missing := mm.missing_assets.duplicate()
	var text_x_wide := int(mm.row_text_node(MainMenuScreen.ROW_ID_START).position.x)
	var step_y := int(mm.row_text_node(MainMenuScreen.ROW_ID_TIME_ATTACK).position.y - mm.row_text_node(MainMenuScreen.ROW_ID_START).position.y)

	# Pasar por encima de TIME ATTACK y elegirla no hace nada.
	var requested: Array[String] = []
	mm.scene_requested.connect(func(p: String) -> void: requested.append(p))
	mm.handle_input(_key(KEY_DOWN, true))
	var sel_ta := mm.selected_row_id()
	mm.handle_input(_key(KEY_ENTER, true))
	var req_after_locked := requested.size()

	# Pulsar EXIT emite quit_requested.
	var quit_calls: Array[int] = []
	mm.quit_requested.connect(func() -> void: quit_calls.append(1))
	mm.handle_input(_key(KEY_DOWN, true)) # act_select
	mm.handle_input(_key(KEY_DOWN, true)) # options
	mm.handle_input(_key(KEY_DOWN, true)) # quit
	var sel_quit := mm.selected_row_id()
	mm.handle_input(_key(KEY_ENTER, true))
	mm.free()

	if not missing.is_empty():
		_restore(st)
		return "faltan assets en menú principal: %s" % str(missing)
	if rows_pc != ["start_game", "time_attack", "act_select", "options", "quit"]:
		_restore(st)
		return "filas PC sin partida: %s" % str(rows_pc)
	if text_x_wide != 163 or step_y != 24:
		_restore(st)
		return "geometría 427x240 inesperada: x=%d step_y=%d" % [text_x_wide, step_y]
	if not ta_locked or not as_locked or not ta_has_locked_color or not ta_lock_vis or ta_lock_txt != "LOCKED":
		_restore(st)
		return "estado bloqueado inválido: ta=%s as=%s color=%s vis=%s txt='%s'" % [
			str(ta_locked), str(as_locked), str(ta_has_locked_color), str(ta_lock_vis), ta_lock_txt
		]
	if sel_ta != "time_attack" or req_after_locked != 0:
		_restore(st)
		return "fila bloqueada actuó o no dejó pasar por encima: sel=%s req=%d" % [sel_ta, req_after_locked]
	if sel_quit != "quit" or quit_calls.size() != 1:
		_restore(st)
		return "EXIT en PC falló: sel=%s quit_count=%d" % [sel_quit, quit_calls.size()]

	# 2. En móvil con partida guardada: CONTINUE aparece y EXIT también se dibuja.
	GameProgress.force_has_save = true
	var mm_mob := _make_menu(VIEW_16_9, true)
	var rows_mob := mm_mob.visible_row_ids()
	mm_mob.free()
	if rows_mob != ["continue", "start_game", "time_attack", "act_select", "options", "quit"]:
		_restore(st)
		return "filas móvil con partida: %s" % str(rows_mob)

	# 3. Debug vs release y existencia de escena para ACT SELECT / TIME ATTACK.
	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = true
	var gp_as_debug := GameProgress.is_act_select_unlocked()
	var gp_ta_debug := GameProgress.is_time_attack_unlocked()
	var mm_dbg := _make_menu(VIEW_16_9, false)
	# Con MenuRoutes.ACT_SELECT_SCENE existente, en debug ACT SELECT está desbloqueada (TIME ATTACK no).
	var as_locked_with_scene_dbg := mm_dbg.is_row_locked(MainMenuScreen.ROW_ID_ACT_SELECT)
	var ta_locked_with_scene_dbg := mm_dbg.is_row_locked(MainMenuScreen.ROW_ID_TIME_ATTACK)
	# Si la escena de ACT SELECT no existe, sigue en LOCKED incluso en debug.
	mm_dbg.act_select_scene_path = "res://menus/act_select/no_existe.tscn"
	var as_locked_missing_scene := mm_dbg.is_row_locked(MainMenuScreen.ROW_ID_ACT_SELECT)
	mm_dbg.act_select_scene_path = MenuRoutes.ACT_SELECT_SCENE
	# Con un acto terminado y escena existente, ambas se desbloquean.
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 1
	mm_dbg.time_attack_scene_path = MenuRoutes.OPTIONS_SCENE
	mm_dbg.refresh_rows()
	var as_locked_after_act := mm_dbg.is_row_locked(MainMenuScreen.ROW_ID_ACT_SELECT)
	var ta_locked_after_act := mm_dbg.is_row_locked(MainMenuScreen.ROW_ID_TIME_ATTACK)
	mm_dbg.free()

	_restore(st)
	if not gp_as_debug or gp_ta_debug:
		return "GameProgress en debug: act_select=%s time_attack=%s" % [str(gp_as_debug), str(gp_ta_debug)]
	if not as_locked_missing_scene:
		return "ACT SELECT debería seguir LOCKED mientras su escena no exista"
	if as_locked_with_scene_dbg or not ta_locked_with_scene_dbg:
		return "con escena en debug: as_locked=%s ta_locked=%s" % [str(as_locked_with_scene_dbg), str(ta_locked_with_scene_dbg)]
	if as_locked_after_act or ta_locked_after_act:
		return "con 1 acto terminado y escenas existentes: as=%s ta=%s" % [str(as_locked_after_act), str(ta_locked_after_act)]
	if MenuRoutes.ACT_SELECT_SCENE != "res://menus/act_select/act_select_screen.tscn":
		return "MenuRoutes.ACT_SELECT_SCENE inesperada: %s" % MenuRoutes.ACT_SELECT_SCENE
	return true


func test_ayudas_pc_teclado_y_mando_por_marca() -> Variant:
	var st := _isolate()

	# Sin mando: texto ENTER y ESC.
	GamepadIcons.force_connected = false
	var mm := _make_menu(VIEW_16_9, false)
	var gp_no_pad := mm.input_hints().is_showing_gamepad()

	# Con mando conectado (Nintendo): iconos nintendo_b (A físico) y nintendo_a (B físico).
	GamepadIcons.force_connected = true
	GamepadIcons.joy_name_override = "Nintendo Switch Pro Controller"
	UiInputHints.reset_runtime_state()
	mm.handle_input(_joy(JOY_BUTTON_DPAD_DOWN, true))
	var gp_nin := mm.input_hints().is_showing_gamepad()
	var nin_sel := mm.input_hints().select_icon_path().get_file()
	var nin_back := mm.input_hints().back_icon_path().get_file()

	# Al usar teclado cambia a ENTER / ESC.
	mm.handle_input(_key(KEY_DOWN, true))
	var gp_after_key := mm.input_hints().is_showing_gamepad()

	# Al volver a usar mando (PlayStation) cambia a ps_cruz / ps_circulo.
	GamepadIcons.joy_name_override = "DualSense Wireless Controller"
	mm.handle_input(_joy(JOY_BUTTON_DPAD_UP, true))
	var gp_ps := mm.input_hints().is_showing_gamepad()
	var ps_sel := mm.input_hints().select_icon_path().get_file()
	var ps_back := mm.input_hints().back_icon_path().get_file()
	mm.free()

	# En Opciones también se muestran ayudas PC y se ocultan con controles táctiles.
	var opt := _make_options(VIEW_16_9, false)
	var opt_hints_pc := opt.input_hints().visible
	TouchAvailability.force_touchscreen = true
	opt.handle_input(_touch(Vector2(200, 120), true, 0, 0))
	var opt_hints_touch := opt.input_hints().visible
	var opt_touch_vis := opt.are_touch_controls_visible()
	opt.free()

	_restore(st)
	if gp_no_pad:
		return "sin mando mostró iconos de mando"
	if not gp_nin or nin_sel != "nintendo_b.png" or nin_back != "nintendo_a.png":
		return "Nintendo hints: gp=%s sel=%s back=%s" % [str(gp_nin), nin_sel, nin_back]
	if gp_after_key:
		return "tras teclado siguió mostrando mando"
	if not gp_ps or ps_sel != "ps_cruz.png" or ps_back != "ps_circulo.png":
		return "PlayStation hints: gp=%s sel=%s back=%s" % [str(gp_ps), ps_sel, ps_back]
	if not opt_hints_pc or opt_hints_touch or not opt_touch_vis:
		return "Opciones hints/táctil: pc=%s touch_hints=%s touch_vis=%s" % [
			str(opt_hints_pc), str(opt_hints_touch), str(opt_touch_vis)
		]
	return true


func test_palanca_repeticion_ok_back_y_toque_unico() -> Variant:
	var st := _isolate()
	TouchAvailability.force_mobile = true
	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = false

	var mm := _make_menu(VIEW_16_9, true)
	var requested: Array[String] = []
	mm.scene_requested.connect(func(p: String) -> void: requested.append(p))

	var tc := mm.touch_controls()
	var tc_vis := tc.visible
	var ok_lbl := tc.button_label_node("ok").text
	var back_lbl := tc.button_label_node("back").text

	# Inclinar palanca abajo (dominante vertical): mueve 1 vez al instante.
	var stick_r := tc.piece_rect(TouchLayout.STICK_ID)
	var center := Vector2(stick_r.position) + Vector2(stick_r.size) * 0.5
	var down_pos := center + Vector2(3.0, 18.0) # componente Y dominante
	mm.handle_input(_touch(down_pos, true, 0, 0))
	var idx_0 := mm.selected_index # 0 -> 1

	# 19 ticks sin repetir.
	for _i in 19:
		mm.step()
	var idx_19 := mm.selected_index

	# Tick 20: primera repetición (1 -> 2).
	mm.step()
	var idx_20 := mm.selected_index

	# 5 ticks sin repetir.
	for _i in 5:
		mm.step()
	var idx_25 := mm.selected_index

	# Tick 26 (20 + 6): segunda repetición (2 -> 3 = OPTIONS).
	mm.step()
	var idx_26 := mm.selected_index

	# Soltar palanca detiene repetición.
	mm.handle_input(_touch(down_pos, false, 0, 0))
	for _i in 20:
		mm.step()
	var idx_after_release := mm.selected_index

	# Pulsar OK elige la fila seleccionada (OPTIONS).
	var ok_center := Rect2(tc.piece_rect("ok")).get_center()
	mm.handle_input(_touch(ok_center, true, 1, 0))
	mm.handle_input(_touch(ok_center, false, 1, 0))
	var req_after_ok := requested.duplicate()

	# Pulsar BACK vuelve al título.
	var back_center := Rect2(tc.piece_rect("back")).get_center()
	mm.handle_input(_touch(back_center, true, 2, 0))
	mm.handle_input(_touch(back_center, false, 2, 0))
	var req_after_back := requested.duplicate()

	# Toque directo en fila START GAME funciona una sola vez (emulated mouse ignorado).
	var start_center := mm.row_hit_rect(0).get_center()
	mm.handle_input(_touch(start_center, true, 3, 0))
	var emu := InputEventMouseButton.new()
	emu.position = start_center
	emu.button_index = MOUSE_BUTTON_LEFT
	emu.pressed = true
	emu.device = InputEvent.DEVICE_ID_EMULATION
	mm.handle_input(emu)
	var req_after_direct := requested.duplicate()

	mm.free()
	_restore(st)

	if not tc_vis or ok_lbl != "OK" or back_lbl != "BACK":
		return "controles táctiles de menú: vis=%s ok='%s' back='%s'" % [str(tc_vis), ok_lbl, back_lbl]
	if idx_0 != 1 or idx_19 != 1 or idx_20 != 2 or idx_25 != 2 or idx_26 != 3 or idx_after_release != 3:
		return "repetición de palanca inválida: t0=%d t19=%d t20=%d t25=%d t26=%d rel=%d" % [
			idx_0, idx_19, idx_20, idx_25, idx_26, idx_after_release
		]
	if req_after_ok != [MenuRoutes.OPTIONS_SCENE]:
		return "OK no abrió OPTIONS: %s" % str(req_after_ok)
	if req_after_back != [MenuRoutes.OPTIONS_SCENE, MenuRoutes.TITLE_SCENE]:
		return "BACK no pidió TITLE_SCENE: %s" % str(req_after_back)
	if req_after_direct != [MenuRoutes.OPTIONS_SCENE, MenuRoutes.TITLE_SCENE, MenuRoutes.DATA_SELECT_SCENE]:
		return "toque directo actuó mal o doble: %s" % str(req_after_direct)
	return true


func test_flujo_completo_con_entrada_real() -> Variant:
	# En runner.gd las pruebas corren dentro de SceneTree._initialize() donde
	# root.is_inside_tree() es false y Input.parse_input_event no llega a _input().
	# Si root no está en el árbol, lanzamos un subproceso headless mínimo cuyo
	# _process() prueba el flujo completo con Input.parse_input_event() real.
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root.is_inside_tree():
		return _run_real_input_flow(tree.root)

	var probe_path := "user://test_a85_flow_probe.gd"
	var code := """extends SceneTree
var _done := false
func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var t_script := load("res://engine/tests/test_a85_menu_principal.gd") as GDScript
	var res: Variant = t_script.call("_run_real_input_flow", root)
	if typeof(res) == TYPE_BOOL and res:
		print("A85_FLOW_OK")
		quit(0)
	else:
		print("A85_FLOW_FAIL:", str(res))
		quit(1)
	return true
"""
	var f := FileAccess.open(probe_path, FileAccess.WRITE)
	if f == null:
		return "no se pudo escribir %s" % probe_path
	f.store_string(code)
	f.close()

	var out: Array = []
	var rc := OS.execute(
		OS.get_executable_path(),
		[
			"--headless",
			"--path",
			ProjectSettings.globalize_path("res://"),
			"--script",
			ProjectSettings.globalize_path(probe_path),
		],
		out,
		true
	)
	DirAccess.remove_absolute(probe_path)
	var joined := "\n".join(out)
	if rc == 0 and joined.find("A85_FLOW_OK") != -1:
		return true
	var fail_idx := joined.find("A85_FLOW_FAIL:")
	if fail_idx != -1:
		return joined.substr(fail_idx + "A85_FLOW_FAIL:".length()).strip_edges()
	return "subproceso flujo real falló (rc=%d): %s" % [rc, joined.strip_edges()]


static func _run_real_input_flow(root_win: Window) -> Variant:
	var st := _isolate()
	var prev_size := root_win.size
	var prev_scale := root_win.content_scale_size
	root_win.content_scale_size = VIEW_16_9
	root_win.size = VIEW_16_9

	# 1. Título -> cualquier botón funde en 25 ticks -> MAIN_MENU_SCENE.
	var ts: TitleScreen = TITLE_SCENE.instantiate()
	ts.auto_step = false
	ts.auto_change_scene = false
	ts.setup(VIEW_16_9, false)
	var ts_req: Array[String] = []
	ts.scene_requested.connect(func(p: String) -> void: ts_req.append(p))
	root_win.add_child(ts)
	for _i in TitleScreen.FADE_IN_TICKS:
		ts.step()
	Input.parse_input_event(_key(KEY_SPACE, true))
	Input.parse_input_event(_key(KEY_SPACE, false))
	Input.flush_buffered_events()
	for _i in TitleScreen.FADE_OUT_TICKS:
		ts.step()
	root_win.remove_child(ts)
	ts.free()

	if ts_req != [MenuRoutes.MAIN_MENU_SCENE]:
		root_win.content_scale_size = prev_scale
		root_win.size = prev_size
		_restore(st)
		return "título no pidió MAIN_MENU_SCENE con entrada real: %s" % str(ts_req)

	# 2. Menú principal con controles táctiles activos (móvil): palanca abajo
	# hasta OPTIONS y botón OK envían InputEventAction real por Input.parse_input_event.
	GameProgress.force_debug_build = false
	TouchAvailability.force_mobile = true
	var mm := _make_menu(VIEW_16_9, true)
	var mm_req: Array[String] = []
	mm.scene_requested.connect(func(p: String) -> void: mm_req.append(p))
	root_win.add_child(mm)
	var stick_r := mm.touch_controls().piece_rect(TouchLayout.STICK_ID)
	var stick_c := Vector2(stick_r.position) + Vector2(stick_r.size) * 0.5
	Input.parse_input_event(_touch(stick_c + Vector2(0, 18), true, 0, 0))
	Input.flush_buffered_events()
	for _i in 26: # 1 inmediato + 20 + 6 -> índice 3 (OPTIONS)
		mm.step()
	Input.flush_buffered_events()
	Input.parse_input_event(_touch(stick_c + Vector2(0, 18), false, 0, 0))
	Input.flush_buffered_events()
	var sel_before_ok := mm.selected_row_id()
	var ok_c := Rect2(mm.touch_controls().piece_rect("ok")).get_center()
	Input.parse_input_event(_touch(ok_c, true, 1, 0))
	Input.parse_input_event(_touch(ok_c, false, 1, 0))
	Input.flush_buffered_events()
	root_win.remove_child(mm)
	mm.free()

	if sel_before_ok != MainMenuScreen.ROW_ID_OPTIONS or mm_req != [MenuRoutes.OPTIONS_SCENE]:
		root_win.content_scale_size = prev_scale
		root_win.size = prev_size
		_restore(st)
		return "menú táctil real no abrió OPTIONS: sel=%s req=%s" % [sel_before_ok, str(mm_req)]

	# 3. Opciones -> botón táctil BACK -> MAIN_MENU_SCENE.
	var opt := _make_options(VIEW_16_9, true)
	var opt_req: Array[String] = []
	opt.scene_requested.connect(func(p: String) -> void: opt_req.append(p))
	root_win.add_child(opt)
	var opt_back_vis := opt.visible_row_ids().has("back")
	var opt_back_c := Rect2(opt.touch_controls().piece_rect("back")).get_center()
	Input.parse_input_event(_touch(opt_back_c, true, 2, 0))
	Input.parse_input_event(_touch(opt_back_c, false, 2, 0))
	Input.flush_buffered_events()
	root_win.remove_child(opt)
	opt.free()

	if opt_back_vis or opt_req != [MenuRoutes.MAIN_MENU_SCENE]:
		root_win.content_scale_size = prev_scale
		root_win.size = prev_size
		_restore(st)
		return "Opciones táctil real: back_row_vis=%s req=%s" % [str(opt_back_vis), str(opt_req)]

	# 4. Menú principal abre en OPTIONS y Esc / B vuelve al título.
	TouchAvailability.force_mobile = false
	var mm2 := _make_menu(VIEW_16_9, false)
	var mm2_req: Array[String] = []
	mm2.scene_requested.connect(func(p: String) -> void: mm2_req.append(p))
	root_win.add_child(mm2)
	var returned_row := mm2.selected_row_id()
	Input.parse_input_event(_key(KEY_ESCAPE, true))
	Input.parse_input_event(_key(KEY_ESCAPE, false))
	Input.flush_buffered_events()
	root_win.remove_child(mm2)
	mm2.free()

	root_win.content_scale_size = prev_scale
	root_win.size = prev_size
	_restore(st)

	if returned_row != MainMenuScreen.ROW_ID_OPTIONS or mm2_req != [MenuRoutes.TITLE_SCENE]:
		return "vuelta de Opciones o Esc al título falló: row=%s req=%s" % [returned_row, str(mm2_req)]
	return true


func test_tres_vistas_con_y_sin_controles_sin_solapes() -> Variant:
	var st := _isolate()
	UserSettings.playable_character_count = 2
	GameProgress.force_has_save = true
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = false
	var s := UserSettings.active()

	# A. Menú principal en las 3 vistas: PC teclado, PC mando y táctil móvil.
	for view: Vector2i in ALL_VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		for cfg in [
			{"tag": "pc_kb", "mobile": false, "pad": false},
			{"tag": "pc_pad", "mobile": false, "pad": true},
			{"tag": "touch", "mobile": true, "pad": false},
		]:
			TouchAvailability.force_mobile = bool(cfg["mobile"])
			GamepadIcons.force_connected = bool(cfg["pad"])
			UiInputHints.reset_runtime_state()
			var mm := _make_menu(view, bool(cfg["mobile"]), s)
			var err := _check_rects(mm.all_visible_rects(), bounds, "main_menu/%s/%s" % [str(view), str(cfg["tag"])])
			var first_id := mm.visible_row_ids()[0]
			var first_y := mm.row_text_node(first_id).position.y
			var header_bottom := float(mm.header().bottom_y())
			mm.free()
			if err != "":
				_restore(st)
				return err
			if first_y < header_bottom + 8.0:
				_restore(st)
				return "main_menu/%s/%s: primera fila muy cerca del título (y=%s, header_bottom=%s)" % [
					str(view), str(cfg["tag"]), str(first_y), str(header_bottom)
				]

	# B. Opciones en las 3 vistas: PC teclado, PC mando y táctil móvil.
	# En móvil (incluido 4:3) los controles táctiles permanecen visibles y sin fila BACK (A166).
	for view: Vector2i in ALL_VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		for cfg in [
			{"tag": "pc_kb", "mobile": false, "pad": false},
			{"tag": "pc_pad", "mobile": false, "pad": true},
			{"tag": "touch", "mobile": true, "pad": false},
		]:
			TouchAvailability.force_mobile = bool(cfg["mobile"])
			TouchAvailability.force_touchscreen = true
			GamepadIcons.force_connected = bool(cfg["pad"])
			UiInputHints.reset_runtime_state()
			var opt := _make_options(view, bool(cfg["mobile"]), s)
			for tab_i in opt.visible_tab_ids().size():
				if tab_i > 0:
					opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
				var tab_id := opt.visible_tab_ids()[tab_i]
				var tag := "options/%s/%s/%s" % [str(view), str(cfg["tag"]), tab_id]
				var err := _check_rects(opt.all_visible_text_rects(), bounds, tag)
				if err != "":
					opt.free()
					_restore(st)
					return err
				var has_back := opt.visible_row_ids().has("back")
				if bool(cfg["mobile"]):
					var tc_on := opt.are_touch_controls_visible()
					if not tc_on:
						opt.free()
						_restore(st)
						return "%s: controles táctiles deben seguir visibles en móvil" % tag
					if has_back:
						opt.free()
						_restore(st)
						return "%s: fila BACK visible con controles táctiles a la vista" % tag
				elif opt.input_hints().visible and has_back:
					opt.free()
					_restore(st)
					return "%s: fila BACK visible con guía de controles a la vista" % tag
				if tab_id == "controls":
					var touch_r := opt.control_action_hit_rect("touch_controls")
					opt.handle_input(_touch(touch_r.get_center(), true, 0, 0))
					var err_tp := _check_rects(opt.all_visible_text_rects(), bounds, "%s/touch_page" % tag)
					var tp_tc := opt.are_touch_controls_visible()
					var tp_back := opt.visible_row_ids().has("back")
					opt.handle_input(_key(KEY_ESCAPE, true))
					if err_tp != "":
						opt.free()
						_restore(st)
						return err_tp
					if bool(cfg["mobile"]) and (not tp_tc or tp_back):
						opt.free()
						_restore(st)
						return "%s/touch_page: en móvil debe tener táctil visible y sin BACK (tc=%s back=%s)" % [tag, str(tp_tc), str(tp_back)]
			opt.free()

	_restore(st)
	return true
