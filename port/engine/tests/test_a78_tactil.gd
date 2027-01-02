extends RefCounted
## A78: controles táctiles, iconos de mando, página TOUCH CONTROLS, editor de
## posiciones (MOVE CONTROLS / MOVE HUD), desplazamientos del HUD y FPS abajo a
## la derecha.

const TEST_CONFIG := "user://test_a78_settings.cfg"
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const LEVEL_SCENE := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const WIDE := Vector2i(427, 240)
const CLASSIC := Vector2i(320, 224)


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	GamepadIcons.joy_name_override = null
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	GamepadIcons.joy_name_override = null
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	for action in [&"move_up", &"move_down", &"move_left", &"move_right", &"jump"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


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


static func _key(key: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	return ev


static func _joy(btn: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	return ev


static func _make_options(size := WIDE, mobile := false, settings: UserSettings = null) -> OptionsScreen:
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(size, mobile, settings, TEST_CONFIG)
	return opt


func test_deteccion_tactil_pc_y_movil_y_opcion_oculta() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	# PC sin pantalla táctil: no disponible, controles ocultos, sin TOUCH CONTROLS.
	var avail_pc_no := TouchAvailability.is_available()
	var show_pc_no := TouchAvailability.should_show_controls()
	var opt_no := _make_options(WIDE, false, s)
	for _t in opt_no.visible_tab_ids().size():
		if opt_no.visible_tab_ids()[opt_no.selected_tab] == "controls":
			break
		opt_no.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
	var rows_no := opt_no.visible_row_ids()
	opt_no.free()

	# Toque emulado con ratón NO activa táctil.
	TouchAvailability.observe_input(_touch(Vector2(20, 20), true, 0, InputEvent.DEVICE_ID_EMULATION))
	var avail_after_emu := TouchAvailability.is_available()

	# PC con pantalla táctil: disponible, pero controles ocultos hasta el primer toque real.
	TouchAvailability.force_touchscreen = true
	var avail_pc_yes := TouchAvailability.is_available()
	var show_before_touch := TouchAvailability.should_show_controls()
	TouchAvailability.observe_input(_touch(Vector2(20, 20), true, 0, 0))
	var show_after_touch := TouchAvailability.should_show_controls()
	TouchAvailability.observe_input(_key(KEY_RIGHT, true))
	var show_after_key := TouchAvailability.should_show_controls()
	TouchAvailability.observe_input(_touch(Vector2(20, 20), true, 0, 0))
	TouchAvailability.observe_input(_joy(JOY_BUTTON_A, true))
	var show_after_joy := TouchAvailability.should_show_controls()

	# Con táctil disponible, la clásica de CONTROLS ofrece MOVE HUD.
	var opt_yes := _make_options(WIDE, false, s)
	for _t in opt_yes.visible_tab_ids().size():
		if opt_yes.visible_tab_ids()[opt_yes.selected_tab] == "controls":
			break
		opt_yes.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
	var rows_yes := opt_yes.visible_row_ids()
	opt_yes.free()
	# Los demás ajustes táctiles solo están en la vista táctil (A217).
	TouchAvailability.observe_input(_touch(Vector2(20, 20), true, 0, 0))
	var opt_touch := _make_options(WIDE, false, s)
	opt_touch._on_touch_tab(opt_touch.visible_tab_ids().find("controls"))
	var rows_touch := opt_touch.visible_row_ids()
	opt_touch.free()

	# En móvil siempre disponible y visible.
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	var avail_mob := TouchAvailability.is_available()
	var show_mob := TouchAvailability.should_show_controls()

	_restore(st)

	if avail_pc_no or show_pc_no or rows_no.has("move_hud"):
		return "PC sin táctil mostró ajustes táctiles: %s" % str(rows_no)
	if avail_after_emu:
		return "toque emulado activó disponibilidad táctil"
	if not avail_pc_yes or show_before_touch or not show_after_touch or show_after_key or show_after_joy:
		return "ciclo PC táctil falló: avail=%s before=%s after=%s key=%s joy=%s" % [
			str(avail_pc_yes), str(show_before_touch), str(show_after_touch), str(show_after_key), str(show_after_joy)
		]
	if not rows_yes.has("move_hud"):
		return "clásica con táctil: falta MOVE HUD: %s" % str(rows_yes)
	if not rows_touch.has("move_controls"):
		return "sin mando la vista táctil debe enseñar los ajustes directos: %s" % str(rows_touch)
	if not avail_mob or not show_mob:
		return "móvil no activó táctil"
	return true


func test_palanca_sectores_zona_muerta_dedo_fuera_y_multitactil() -> Variant:
	var st := _isolate()
	TouchAvailability.force_mobile = true
	var s := UserSettings.active()

	var tc := TouchControls.new()
	tc.setup(WIDE, s, false)
	var stick_r := tc.piece_rect(TouchLayout.STICK_ID)
	var jump_r := tc.piece_rect("jump")
	var center := Vector2(stick_r.position) + Vector2(stick_r.size) * 0.5

	# Posiciones de fábrica en 427x240 y opacidad 85 %.
	var default_ok := (
		stick_r == Rect2i(16, 160, 64, 64)
		and jump_r == Rect2i(345, 176, 48, 48)
		and s.touch_opacity == 85
	)
	# Botones sin acción en InputMap no son visibles.
	var jump_vis := tc.is_button_visible("jump")
	var super_vis := tc.is_button_visible("super")
	var cambio_vis := tc.is_button_visible("cambio")
	var pause_vis := tc.is_button_visible("pause")

	# Zona muerta (< 6 px): no activa ninguna dirección.
	tc.handle_input(_touch(center + Vector2(4.0, 0.0), true, 0))
	var dead_dirs := tc.stick_active_directions()
	var dead_any: bool = bool(dead_dirs["up"]) or bool(dead_dirs["down"]) or bool(dead_dirs["left"]) or bool(dead_dirs["right"])

	# Probar los 8 sectores de 45 grados (empezando desde derecha, sentido horario).
	var expected := [
		{"right": true, "down": false, "left": false, "up": false},
		{"right": true, "down": true, "left": false, "up": false},
		{"right": false, "down": true, "left": false, "up": false},
		{"right": false, "down": true, "left": true, "up": false},
		{"right": false, "down": false, "left": true, "up": false},
		{"right": false, "down": false, "left": true, "up": true},
		{"right": false, "down": false, "left": false, "up": true},
		{"right": true, "down": false, "left": false, "up": true},
	]
	var sector_err := ""
	for i in 8:
		var ang := float(i) * (PI / 4.0)
		var pt := center + Vector2(cos(ang), sin(ang)) * 18.0
		tc.handle_input(_drag(pt, 0))
		var dirs := tc.stick_active_directions()
		var exp: Dictionary = expected[i]
		if dirs != exp:
			sector_err = "sector %d: %s != %s" % [i, str(dirs), str(exp)]
			break
		for dname in ["up", "down", "left", "right"]:
			if tc.stick_arrow_visible(dname) != bool(exp[dname]):
				sector_err = "flecha %s en sector %d no coincide" % [dname, i]
				break
		if sector_err != "":
			break

	# Dedo fuera del círculo (80 px a la derecha): sigue mandando y la perilla topa en 10 px.
	tc.handle_input(_drag(center + Vector2(80.0, 0.0), 0))
	var far_right := Input.is_action_pressed("move_right")
	var knob_len := tc.stick_knob_offset().length()

	# Multitáctil: saltar con dedo 1 mientras dedo 0 mueve a la derecha.
	tc.handle_input(_touch(Vector2(jump_r.get_center()), true, 1))
	var both_held := Input.is_action_pressed("move_right") and Input.is_action_pressed("jump")

	# Soltar al ocultar / suprimir (tarjeta de acto).
	tc.suppressed = true
	var after_suppress := Input.is_action_pressed("move_right") or Input.is_action_pressed("jump") or tc.visible

	# Restaurar y probar soltado al pasar a teclado en PC.
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = true
	tc.suppressed = false
	tc.handle_input(_touch(center + Vector2(20.0, 0.0), true, 0))
	var pc_right := Input.is_action_pressed("move_right")
	tc.handle_input(_key(KEY_LEFT, true))
	var after_pc_key := Input.is_action_pressed("move_right") or tc.visible

	tc.free()
	_restore(st)

	if not default_ok:
		return "posiciones/opacidad de fábrica incorrectas: stick=%s jump=%s op=%d" % [str(stick_r), str(jump_r), s.touch_opacity]
	if not jump_vis or super_vis or cambio_vis or not pause_vis:
		return "visibilidad botones incorrecta: jump=%s super=%s cambio=%s pause=%s" % [
			str(jump_vis), str(super_vis), str(cambio_vis), str(pause_vis)
		]
	if dead_any:
		return "zona muerta activó dirección: %s" % str(dead_dirs)
	if sector_err != "":
		return sector_err
	if not far_right or absf(knob_len - TouchLayout.STICK_MAX_TRAVEL) > 0.05:
		return "dedo fuera del círculo falló: right=%s knob_len=%.2f" % [str(far_right), knob_len]
	if not both_held:
		return "multitáctil palanca + salto falló"
	if after_suppress:
		return "suprimir controles (tarjeta de acto) no soltó acciones u ocultó"
	if not pc_right or after_pc_key:
		return "cambio a teclado en PC no ocultó/soltó: pc_right=%s after=%s" % [str(pc_right), str(after_pc_key)]
	return true


func test_editor_arrastre_limites_solape_done_cancel_reset() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	# 1) Editor de controles con área segura reducida.
	var ed := LayoutEditor.new()
	ed.safe_area_override = Rect2i(10, 10, 407, 220)
	ed.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)

	var stick0 := ed.piece_rect("stick")
	var jump0 := ed.piece_rect("jump")

	# Arrastrar palanca más allá del borde superior izquierdo -> queda dentro del área segura.
	ed.handle_input(_touch(Vector2(stick0.get_center()), true, 0))
	ed.handle_input(_drag(Vector2(-100, -100), 0))
	ed.handle_input(_touch(Vector2(-100, -100), false, 0))
	var stick_clamped := ed.piece_rect("stick")
	var clamped_ok := Rect2i(10, 10, 407, 220).encloses(stick_clamped)

	# Arrastrar la palanca encima de salto: se queda donde se soltó (A559).
	ed.handle_input(_touch(Vector2(stick_clamped.get_center()), true, 0))
	ed.handle_input(_drag(Vector2(jump0.get_center()), 0))
	ed.handle_input(_touch(Vector2(jump0.get_center()), false, 0))
	var stick_after_overlap := ed.piece_rect("stick")

	# Teclado: mover 1 px a la izquierda y 1 px arriba.
	var before_kb := ed.working_offset("stick")
	ed.handle_input(_key(KEY_LEFT, true))
	ed.handle_input(_key(KEY_UP, true))
	var after_kb := ed.working_offset("stick")

	# RESET vuelve a (0,0) en el editor SIN guardar todavía en settings.
	var saved_flags: Array[bool] = []
	ed.closed.connect(func(saved: bool) -> void: saved_flags.append(saved))
	_press_button(ed, "done")
	var saved_after_done := s.touch_offset(ScreenMode.Aspect.ASPECT_16_9, "stick")
	ed.free()

	# Reabrir, pulsar RESET y luego CANCEL -> no debe perder lo guardado.
	var ed2 := LayoutEditor.new()
	ed2.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)
	_press_button(ed2, "reset")
	var working_after_reset := ed2.working_offset("stick")
	var settings_before_done := s.touch_offset(ScreenMode.Aspect.ASPECT_16_9, "stick")
	_press_button(ed2, "cancel")
	var settings_after_cancel := s.touch_offset(ScreenMode.Aspect.ASPECT_16_9, "stick")
	ed2.free()

	_restore(st)

	if not clamped_ok:
		return "arrastre se salió del área segura: %s" % str(stick_clamped)
	if not stick_after_overlap.intersects(jump0):
		return "soltar sobre salto devolvió la pieza: %s" % str(stick_after_overlap)
	if after_kb != before_kb - Vector2i(1, 1):
		return "movimiento 1 px teclado falló: %s -> %s" % [str(before_kb), str(after_kb)]
	if saved_flags != [true] or saved_after_done != after_kb:
		return "DONE no guardó el desplazamiento: saved=%s off=%s" % [str(saved_flags), str(saved_after_done)]
	if working_after_reset != Vector2i.ZERO or settings_before_done != after_kb or settings_after_cancel != after_kb:
		return "RESET/CANCEL no respetó guardado diferido: work=%s pre=%s post=%s" % [
			str(working_after_reset), str(settings_before_done), str(settings_after_cancel)
		]
	return true


## Toca un botón y espera a que acabe su parpadeo.
static func _press_button(ed: LayoutEditor, id: String) -> void:
	ed.handle_input(_touch(ed.button_hit_rect(id).get_center(), true, 0))
	if ed.bar() is LayoutEditorTouchBar:
		(ed.bar() as LayoutEditorTouchBar).advance(1.0)


func test_guardar_cargar_por_vista_y_disposicion_y_sanitizar() -> Variant:
	var st := _isolate()
	var s := UserSettings.new()
	s.touch_button_size = 120
	s.touch_opacity = 65
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_16_9, "stick", Vector2i(20, -15))
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_4_3, "stick", Vector2i(10, -5))
	s.set_hud_offset(ScreenMode.Aspect.ASPECT_16_9, HudLayout.PC, "stats", Vector2i(12, 8))
	s.set_hud_offset(ScreenMode.Aspect.ASPECT_16_9, HudLayout.MOBILE, "stats", Vector2i(4, 16))
	s.set_hud_offset(ScreenMode.Aspect.ASPECT_4_3, HudLayout.PC, "effects", Vector2i(-10, 6))
	s.save_to(TEST_CONFIG)

	var loaded := UserSettings.new()
	loaded.load_from(TEST_CONFIG)

	# Inyectar valores dañados y fuera de pantalla en el archivo.
	var cfg := ConfigFile.new()
	cfg.load(TEST_CONFIG)
	cfg.set_value(UserSettings.SECTION_TOUCH, UserSettings.KEY_TOUCH_BUTTON_SIZE, 999)
	cfg.set_value(UserSettings.SECTION_TOUCH, UserSettings.KEY_TOUCH_OPACITY, "mal")
	cfg.set_value(UserSettings.SECTION_TOUCH, "offset_16_9_stick", Vector2i(-5000, 5000))
	cfg.set_value(UserSettings.SECTION_HUD_OFFSETS, "offset_16_9_pc_stats", Vector2i(9000, -9000))
	cfg.save(TEST_CONFIG)

	var sanitized := UserSettings.new()
	sanitized.load_from(TEST_CONFIG)
	var raw_stick_off := sanitized.touch_offset(ScreenMode.Aspect.ASPECT_16_9, "stick")
	var tc := TouchControls.new()
	tc.setup(WIDE, sanitized, false)
	var stick_rect := tc.piece_rect("stick")
	tc.free()
	var hl := HudLayout.shared_default()
	var stats_base := hl.group_base_rect(HudLayout.PC, "stats", WIDE)
	var stats_rect := Rect2i(stats_base.position + sanitized.hud_offset(ScreenMode.Aspect.ASPECT_16_9, HudLayout.PC, "stats"), stats_base.size)

	_restore(st)

	if loaded.touch_button_size != 120 or loaded.touch_opacity != 65:
		return "tamaño/opacidad no cargaron: %d / %d" % [loaded.touch_button_size, loaded.touch_opacity]
	if loaded.touch_offset(ScreenMode.Aspect.ASPECT_16_9, "stick") != Vector2i(20, -15):
		return "touch offset 16:9 incorrecto"
	if loaded.touch_offset(ScreenMode.Aspect.ASPECT_4_3, "stick") != Vector2i(10, -5):
		return "touch offset 4:3 incorrecto"
	if loaded.hud_offset(ScreenMode.Aspect.ASPECT_16_9, HudLayout.PC, "stats") != Vector2i(12, 8):
		return "hud offset 16:9 pc incorrecto"
	if loaded.hud_offset(ScreenMode.Aspect.ASPECT_16_9, HudLayout.MOBILE, "stats") != Vector2i(4, 16):
		return "hud offset 16:9 movil incorrecto"
	if loaded.hud_offset(ScreenMode.Aspect.ASPECT_4_3, HudLayout.PC, "effects") != Vector2i(-10, 6):
		return "hud offset 4:3 pc incorrecto"
	if sanitized.touch_button_size != TouchLayout.MAX_BUTTON_SIZE or sanitized.touch_opacity != TouchLayout.DEFAULT_OPACITY:
		return "valores dañados de tamaño/opacidad no se corrigieron: %d / %d" % [sanitized.touch_button_size, sanitized.touch_opacity]
	# A248: el offset táctil guardado no se recorta al cargar; se ajusta al dibujar con controls_rect.
	if raw_stick_off != Vector2i(-5000, 5000):
		return "offset táctil no se conservó al cargar: %s" % str(raw_stick_off)
	var wide_bounds := Rect2i(Vector2i.ZERO, WIDE)
	if not ScreenMode.controls_rect(WIDE).encloses(stick_rect) or not wide_bounds.encloses(stats_rect):
		return "offsets fuera de límites al dibujar/cargar: stick=%s stats=%s" % [str(stick_rect), str(stats_rect)]
	return true


func test_iconos_mando_por_marca_y_cancelar_captura_tocando_fuera() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	# Verificar marcas y asignación por posición física (Nintendo intercambia A/B y X/Y).
	var xbox_a := GamepadIcons.icon_path_for_button(JOY_BUTTON_A, GamepadIcons.detect_brand("Xbox Series Controller")).get_file()
	var ps_a := GamepadIcons.icon_path_for_button(JOY_BUTTON_A, GamepadIcons.detect_brand("DualSense Wireless Controller")).get_file()
	var nin_a := GamepadIcons.icon_path_for_button(JOY_BUTTON_A, GamepadIcons.detect_brand("Nintendo Switch Pro Controller")).get_file()
	var nin_b := GamepadIcons.icon_path_for_button(JOY_BUTTON_B, GamepadIcons.detect_brand("Nintendo Switch Pro Controller")).get_file()
	var nin_x := GamepadIcons.icon_path_for_button(JOY_BUTTON_X, GamepadIcons.detect_brand("Nintendo Switch Pro Controller")).get_file()
	var nin_y := GamepadIcons.icon_path_for_button(JOY_BUTTON_Y, GamepadIcons.detect_brand("Nintendo Switch Pro Controller")).get_file()
	var unk_a := GamepadIcons.icon_path_for_button(JOY_BUTTON_A, GamepadIcons.detect_brand("Generic Pad XYZ")).get_file()
	var start_icon := GamepadIcons.icon_path_for_button(JOY_BUTTON_START, GamepadIcons.Brand.XBOX)

	# Botón sin icono conserva su texto en la columna GAMEPAD; con icono muestra el sprite.
	GamepadIcons.joy_name_override = "Nintendo Switch Pro Controller"
	s.rebind_joy("jump_2", JOY_BUTTON_START)
	TouchAvailability.force_touchscreen = true
	var opt := _make_options(WIDE, false, s)
	for _t in opt.visible_tab_ids().size():
		if opt.visible_tab_ids()[opt.selected_tab] == "controls":
			break
		opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
	var ctab := opt.controls_tab()
	var jump_sp := ctab.gamepad_icon_sprite("jump")
	var jump2_sp := ctab.gamepad_icon_sprite("jump_2")
	var jump2_txt := ctab.gamepad_text_node("jump_2")
	var jump_icon_file := jump_sp.texture.resource_path.get_file() if jump_sp != null and jump_sp.texture != null else ""
	var jump2_text_ok := jump2_sp != null and not jump2_sp.visible and jump2_txt != null and jump2_txt.visible and jump2_txt.text == "START"

	# Cancelar captura tocando fuera de la celda.
	opt.handle_input(_key(KEY_ENTER, true))
	var cap_started := opt.capturing
	opt.handle_input(_touch(Vector2(2, 2), true, 0))
	var cap_after_outside := opt.capturing

	opt.free()
	_restore(st)

	if xbox_a != "xbox_a.png" or ps_a != "ps_cruz.png" or unk_a != "xbox_a.png":
		return "iconos xbox/ps/desconocido incorrectos: %s / %s / %s" % [xbox_a, ps_a, unk_a]
	if nin_a != "nintendo_b.png" or nin_b != "nintendo_a.png" or nin_x != "nintendo_y.png" or nin_y != "nintendo_x.png":
		return "iconos Nintendo no respetan posición física: A=%s B=%s X=%s Y=%s" % [nin_a, nin_b, nin_x, nin_y]
	if start_icon != "" or jump_icon_file != "nintendo_b.png" or not jump2_text_ok:
		return "render de icono/texto falló: jump=%s jump2_ok=%s" % [jump_icon_file, str(jump2_text_ok)]
	if not cap_started or cap_after_outside:
		return "toque fuera de la celda no canceló captura: started=%s after=%s" % [str(cap_started), str(cap_after_outside)]
	return true


func test_fps_no_toca_hud_ni_salto_y_hud_sin_offsets_identico() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.fps_counter = true
	s.apply_all(null)

	var overlay := ScreenOverlay.new()
	overlay._ready()

	for view in [WIDE, CLASSIC]:
		overlay.view_size = view
		overlay.fps_node().text = "60 FPS"
		var fps_r := overlay.fps_rect()
		var jump_r := Rect2(TouchLayout.base_rect_for("jump", view, TouchLayout.DEFAULT_BUTTON_SIZE))
		if fps_r.intersects(jump_r):
			overlay.free()
			_restore(st)
			return "FPS %s toca botón de salto %s en %s" % [str(fps_r), str(jump_r), str(view)]

		var sc: Node2D = LEVEL_SCENE.instantiate()
		sc.setup(view, true, ReplayInput.new())
		var hud: LevelHud = sc.hud
		for layout_name in HudLayout.NAMES:
			hud.set_layout(layout_name)
			hud.tick()
			for gid in HudLayout.HUD_GROUPS:
				var gr := Rect2(hud.group_rect(gid))
				if fps_r.intersects(gr):
					sc.free()
					overlay.free()
					_restore(st)
					return "FPS %s toca HUD %s (%s) en %s/%s" % [str(fps_r), gid, str(gr), str(view), layout_name]
		# Comprobar que la textura de pausa en móvil es pausa.png de Refined MTC y en PC está oculta.
		hud.set_layout(HudLayout.PC)
		hud.tick()
		var pc_pause_vis := hud.pause_button.visible
		hud.set_layout(HudLayout.MOBILE)
		hud.tick()
		var mob_pause_file := hud.pause_button.texture.resource_path.get_file() if hud.pause_button.texture != null else ""
		# Comprobar que con desplazamiento 0, la placa score coincide con hud_layouts.json de fábrica.
		var expected_score_pos := hud.layouts.position_of(HudLayout.MOBILE, "placa_score", view)
		var actual_score_pos: Vector2i = (hud.plates["score"] as HudPlate).rect.position
		sc.free()
		if pc_pause_vis or mob_pause_file != "pausa.png":
			overlay.free()
			_restore(st)
			return "pausa HUD incorrecta: pc_vis=%s mob_file=%s" % [str(pc_pause_vis), mob_pause_file]
		if actual_score_pos != expected_score_pos:
			overlay.free()
			_restore(st)
			return "HUD sin offsets cambió posición score: %s != %s" % [str(actual_score_pos), str(expected_score_pos)]

	overlay.free()
	_restore(st)
	return true


func test_paginas_controls_y_touch_sin_solapes_en_ambas_vistas() -> Variant:
	var st := _isolate()
	TouchAvailability.force_touchscreen = true
	var s := UserSettings.active()

	for view in [WIDE, CLASSIC]:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		TouchAvailability.observe_input(_touch(Vector2(20, 20), true, 0, 0))
		var opt := _make_options(view, false, s)
		opt._on_touch_tab(opt.visible_tab_ids().find("controls")) # CONTROLS
		var err_ctrl := _check_rects(opt, bounds, "%s/controls_touch" % str(view))
		opt.free()
		if err_ctrl != "":
			_restore(st)
			return err_ctrl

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
