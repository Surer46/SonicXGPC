extends RefCounted
## A87: editor táctil con todos los botones, tamaño propio por control (50..200 %),
## una sola pausa, posiciones de fábrica sin solapes y opción STICK (FREE / DIRECTIONAL).

const TEST_CONFIG := "user://test_a87_editor.cfg"
const LEVEL_SCENE := preload("res://levels/final_fall/final_fall_1.tscn")
const WIDE := Vector2i(427, 240)
const MEDIUM := Vector2i(384, 240)
const CLASSIC := Vector2i(320, 224)


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchLayout.extra_button_defs.clear()
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	LevelHud.cmdline_args_override = PackedStringArray()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchLayout.extra_button_defs.clear()
	TouchAvailability.reset_runtime_state()
	LevelHud.cmdline_args_override = null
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


static func _mouse_btn(pos: Vector2, button: MouseButton, pressed := true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = button
	ev.pressed = pressed
	return ev


static func _mouse_motion(pos: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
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


## 1) Las cinco piezas salen en el editor (con «WHEN AVAILABLE» si no están
## activas hoy), solo las disponibles salen en el nivel, y una definición de
## prueba añadida a la lista aparece sola en el editor.
func test_todas_las_piezas_en_editor_nivel_y_definicion_extra() -> Variant:
	var st := _isolate()
	TouchAvailability.force_mobile = true
	var s := UserSettings.active()

	# En el editor salen las cinco piezas de fábrica.
	var ed := LayoutEditor.new()
	ed.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)
	var ids := ed.piece_ids()
	var ptc := ed.preview_touch()
	var ed_vis := {}
	for id in ["jump", "super", "cambio", "pause"]:
		ed_vis[id] = ptc.is_button_visible(id)

	# Etiqueta WHEN AVAILABLE: oculta en stick y jump, visible en super/cambio/pause.
	var avail_stick := ed.availability_label_node().visible
	ed.handle_input(_key(KEY_TAB, true)) # jump
	var avail_jump := ed.availability_label_node().visible
	ed.handle_input(_key(KEY_TAB, true)) # super
	var avail_super := ed.availability_label_node().visible and ed.availability_label_node().text == "WHEN AVAILABLE"
	ed.free()

	# En el nivel (preview_mode = false) solo sale jump.
	var tc_lvl := TouchControls.new()
	tc_lvl.setup(WIDE, s, false)
	var lvl_jump := tc_lvl.is_button_visible("jump")
	var lvl_super := tc_lvl.is_button_visible("super")
	var lvl_cambio := tc_lvl.is_button_visible("cambio")
	var lvl_pause := tc_lvl.is_button_visible("pause")
	tc_lvl.free()

	# Añadir una definición de prueba a la lista de datos -> sale sola en el editor.
	TouchLayout.extra_button_defs.append({
		"id": "extra_test",
		"action": &"extra_nonexistent_action",
		"texture": TouchLayout.VACIO_TEXTURE_PATH,
		"texture_pressed": TouchLayout.VACIO_PRESSED_TEXTURE_PATH,
		"size": Vector2i(24, 24),
		"anchor": "arriba_izquierda",
		"margin": Vector2i(160, 16),
	})
	var ed_extra := LayoutEditor.new()
	ed_extra.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)
	var extra_in_ids := ed_extra.piece_ids().has("extra_test")
	var extra_in_preview := ed_extra.preview_touch().is_button_visible("extra_test")
	var extra_rect := ed_extra.piece_rect("extra_test")
	ed_extra.free()

	var tc_extra := TouchControls.new()
	tc_extra.setup(WIDE, s, false)
	var extra_in_level := tc_extra.is_button_visible("extra_test")
	tc_extra.free()

	_restore(st)

	if ids != ["stick", "jump", "super", "cambio", "pause"]:
		return "piezas en editor incorrectas: %s" % str(ids)
	for id in ed_vis.keys():
		if not bool(ed_vis[id]):
			return "botón %s no visible en editor" % id
	if avail_stick or avail_jump or not avail_super:
		return "WHEN AVAILABLE incorrecto: stick=%s jump=%s super=%s" % [str(avail_stick), str(avail_jump), str(avail_super)]
	if not lvl_jump or lvl_super or lvl_cambio or lvl_pause:
		return "visibilidad en nivel incorrecta: jump=%s super=%s cambio=%s pause=%s" % [
			str(lvl_jump), str(lvl_super), str(lvl_cambio), str(lvl_pause)
		]
	if not extra_in_ids or not extra_in_preview or extra_rect.size != Vector2i(24, 24) or extra_in_level:
		return "definición extra falló: ids=%s prev=%s rect=%s lvl=%s" % [
			str(extra_in_ids), str(extra_in_preview), str(extra_rect), str(extra_in_level)
		]
	return true


## 2) Una sola pausa cuando los controles están a la vista y fuera de MOVE HUD.
func test_una_sola_pausa_y_fuera_de_move_hud() -> Variant:
	var st := _isolate()
	TouchAvailability.force_mobile = true
	var s := UserSettings.active()

	var sc: Node2D = LEVEL_SCENE.instantiate()
	sc.setup(WIDE, true, ReplayInput.new())
	var hud: LevelHud = sc.hud
	hud.tick()
	var hud_pause_with_touch := hud.pause_button.visible
	var lives_rect_with_touch := hud.group_rect("lives")
	var hud_pause_rect := Rect2i(hud.layouts.position_of(HudLayout.MOBILE, "pausa", WIDE), Vector2i(14, 15))
	sc.free()

	# En MOVE HUD, pausa no es pieza editable ni entra en la caja de lives.
	var sc_prev: Node2D = LEVEL_SCENE.instantiate()
	sc_prev.setup(WIDE, true, ReplayInput.new())
	var ed_hud := LayoutEditor.new()
	ed_hud.setup(LayoutEditor.Mode.HUD, WIDE, s, HudLayout.MOBILE, sc_prev)
	var hud_ids := ed_hud.piece_ids()
	var prev_hud_pause_vis := ed_hud.preview_hud().pause_button.visible
	var ed_lives_rect := ed_hud.piece_rect("lives")
	ed_hud.free()

	# En MOVE CONTROLS, pause sí es pieza editable y guarda posición y tamaño.
	var ed_ctrl := LayoutEditor.new()
	ed_ctrl.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)
	var ctrl_has_pause := ed_ctrl.piece_ids().has("pause")
	if ctrl_has_pause:
		for _i in ed_ctrl.piece_ids().size():
			if ed_ctrl.selected_piece_id() == "pause":
				break
			ed_ctrl.handle_input(_key(KEY_TAB, true))
		ed_ctrl.handle_input(_key(KEY_E, true))
		ed_ctrl.handle_input(_key(KEY_E, true)) # 110
		ed_ctrl.handle_input(_key(KEY_LEFT, true))
		ed_ctrl.done()
	ed_ctrl.free()

	var saved_pause_size := s.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "pause")
	var saved_pause_off := s.touch_offset(ScreenMode.Aspect.ASPECT_16_9, "pause")
	_restore(st)

	if hud_pause_with_touch or prev_hud_pause_vis:
		return "marcador de pausa del HUD visible con controles táctiles: lvl=%s ed=%s" % [
			str(hud_pause_with_touch), str(prev_hud_pause_vis)
		]
	if hud_ids.has("pause") or lives_rect_with_touch.intersects(hud_pause_rect) or ed_lives_rect.intersects(hud_pause_rect):
		return "pausa contó en MOVE HUD: ids=%s lives=%s ed_lives=%s pause=%s" % [
			str(hud_ids), str(lives_rect_with_touch), str(ed_lives_rect), str(hud_pause_rect)
		]
	if not ctrl_has_pause or saved_pause_size != 110 or saved_pause_off != Vector2i(-1, 0):
		return "pausa en MOVE CONTROLS no guardó: has=%s size=%d off=%s" % [
			str(ctrl_has_pause), saved_pause_size, str(saved_pause_off)
		]
	return true


## 3) Tamaño por control: pellizco, tirador, rueda, Q/E, L/R, centro, límites,
## solape y multiplicación por BUTTON SIZE.
func test_tamano_por_control_gestos_limites_solape_y_multiplicador() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	var ed := LayoutEditor.new()
	ed.safe_area_override = Rect2i(10, 10, 407, 220)
	ed.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)

	# Seleccionar stick y moverlo lejos de bordes y botones para probar crecimiento desde su centro.
	var stick0 := ed.piece_rect("stick")
	ed.handle_input(_touch(Vector2(stick0.get_center()), true, 0))
	ed.handle_input(_drag(Vector2(85, 110), 0))
	ed.handle_input(_touch(Vector2(85, 110), false, 0))
	var centered_rect := ed.piece_rect("stick")
	var centered_c := Vector2(centered_rect.position) + Vector2(centered_rect.size) * 0.5
	var lbl_100 := ed.size_label_node().text

	# Teclas E / Q y mando R / L en pasos de 5.
	ed.handle_input(_key(KEY_E, true))
	var after_e := ed.working_piece_size("stick")
	ed.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
	var after_r := ed.working_piece_size("stick")
	ed.handle_input(_key(KEY_Q, true))
	var after_q := ed.working_piece_size("stick")
	ed.handle_input(_joy(JOY_BUTTON_LEFT_SHOULDER, true))
	var after_l := ed.working_piece_size("stick")

	# Rueda de ratón sube y baja en pasos de 5, creciendo desde el centro sin deformarse.
	for _i in 4:
		ed.handle_input(_mouse_btn(Vector2(85, 110), MOUSE_BUTTON_WHEEL_UP, true))
	var after_wheel_up := ed.working_piece_size("stick")
	var lbl_120 := ed.size_label_node().text
	var grown_rect := ed.piece_rect("stick")
	var grown_c := Vector2(grown_rect.position) + Vector2(grown_rect.size) * 0.5
	var center_kept := absf(grown_c.x - centered_c.x) <= 1.0 and absf(grown_c.y - centered_c.y) <= 1.0
	var aspect_kept := grown_rect.size.x == grown_rect.size.y and grown_rect.size.x == roundi(64.0 * 1.2)
	ed.handle_input(_mouse_btn(Vector2(85, 110), MOUSE_BUTTON_WHEEL_DOWN, true))
	var after_wheel_down := ed.working_piece_size("stick")

	# Tirador 10x10 (zona de toque 20x20): arrastrar con ratón para agrandar.
	var h_rect := ed.resize_handle_rect("stick")
	var h_hit := ed.resize_handle_hit_rect("stick")
	var h_start := h_hit.get_center()
	var size_before_handle := ed.working_piece_size("stick")
	ed.handle_input(_mouse_btn(h_start, MOUSE_BUTTON_LEFT, true))
	ed.handle_input(_mouse_motion(h_start + Vector2(18, 18)))
	ed.handle_input(_mouse_btn(h_start + Vector2(18, 18), MOUSE_BUTTON_LEFT, false))
	var size_after_handle := ed.working_piece_size("stick")

	# Pellizco con dos dedos sobre la pieza elegida: separar agranda, juntar encoge.
	var r_pre_pinch := ed.piece_rect("stick")
	var c_pinch := Vector2(r_pre_pinch.get_center())
	var size_pre_pinch := ed.working_piece_size("stick")
	ed.handle_input(_touch(c_pinch + Vector2(-10, 0), true, 10))
	ed.handle_input(_touch(c_pinch + Vector2(10, 0), true, 11))
	ed.handle_input(_drag(c_pinch + Vector2(-20, 0), 10))
	ed.handle_input(_drag(c_pinch + Vector2(20, 0), 11))
	ed.handle_input(_touch(c_pinch + Vector2(20, 0), false, 11))
	ed.handle_input(_touch(c_pinch + Vector2(-20, 0), false, 10))
	var size_after_pinch_out := ed.working_piece_size("stick")

	# Pellizco hacia dentro encoge hasta límite mínimo 50.
	ed.handle_input(_touch(c_pinch + Vector2(-20, 0), true, 12))
	ed.handle_input(_touch(c_pinch + Vector2(20, 0), true, 13))
	ed.handle_input(_drag(c_pinch + Vector2(-2, 0), 12))
	ed.handle_input(_drag(c_pinch + Vector2(2, 0), 13))
	ed.handle_input(_touch(c_pinch + Vector2(2, 0), false, 13))
	ed.handle_input(_touch(c_pinch + Vector2(-2, 0), false, 12))
	var size_min_clamped := ed.working_piece_size("stick")

	# Límite máximo 200 y dentro del área segura aunque se agrande cerca del borde.
	ed.reset_positions()
	for _i in 30:
		ed.handle_input(_key(KEY_E, true))
	var size_max_clamped := ed.working_piece_size("stick")
	var safe_encloses := Rect2i(10, 10, 407, 220).encloses(ed.piece_rect("stick"))

	# Solape al agrandar con tirador: seleccionar jump y agrandar hasta pisar super -> vuelve al tamaño previo.
	ed.reset_positions()
	ed.handle_input(_key(KEY_TAB, true)) # jump
	var jump_before := ed.working_piece_size("jump")
	var jump_rect_before := ed.piece_rect("jump")
	var jh := ed.resize_handle_hit_rect("jump").get_center()
	ed.handle_input(_touch(jh, true, 20))
	ed.handle_input(_drag(jh + Vector2(40, 40), 20))
	ed.handle_input(_touch(jh + Vector2(40, 40), false, 20))
	var jump_after_overlap := ed.working_piece_size("jump")
	var jump_rect_after_overlap := ed.piece_rect("jump")
	ed.free()

	# BUTTON SIZE multiplica al de cada pieza y se limita entre 50 y 200 %.
	var eff_cap_hi := TouchLayout.effective_size_percent(150, 200)
	var eff_cap_lo := TouchLayout.effective_size_percent(50, 50)
	var eff_mid := TouchLayout.effective_size_percent(120, 125)

	_restore(st)

	if lbl_100 != "100" or after_e != 105 or after_r != 110 or after_q != 105 or after_l != 100:
		return "teclas/mando fallaron: lbl=%s e=%d r=%d q=%d l=%d" % [lbl_100, after_e, after_r, after_q, after_l]
	if after_wheel_up != 120 or lbl_120 != "120" or after_wheel_down != 115:
		return "rueda falló: up=%d lbl=%s down=%d" % [after_wheel_up, lbl_120, after_wheel_down]
	if not center_kept or not aspect_kept:
		return "crecimiento no centró o deformó: c0=%s c1=%s rect=%s" % [str(centered_c), str(grown_c), str(grown_rect)]
	if h_rect.size != Vector2i(10, 10) or h_hit.size != Vector2(20, 20) or size_after_handle <= size_before_handle:
		return "tirador falló: rect=%s hit=%s %d -> %d" % [str(h_rect), str(h_hit), size_before_handle, size_after_handle]
	if size_after_pinch_out <= size_pre_pinch or size_min_clamped != 50 or size_max_clamped != 200 or not safe_encloses:
		return "pellizco/límites fallaron: pre=%d out=%d min=%d max=%d safe=%s" % [
			size_pre_pinch, size_after_pinch_out, size_min_clamped, size_max_clamped, str(safe_encloses)
		]
	if jump_after_overlap != jump_before or jump_rect_after_overlap != jump_rect_before:
		return "solape al soltar no revirtió: %d/%s != %d/%s" % [
			jump_after_overlap, str(jump_rect_after_overlap), jump_before, str(jump_rect_before)
		]
	if eff_cap_hi != 200 or eff_cap_lo != 50 or eff_mid != 150:
		return "multiplicador BUTTON SIZE falló: hi=%d lo=%d mid=%d" % [eff_cap_hi, eff_cap_lo, eff_mid]
	return true


## 4) DONE, CANCEL, RESET y guardar/cargar por vista (con sanitización de dañados).
func test_done_cancel_reset_y_guardar_cargar_por_vista() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	# Cambiar tamaño y posición en 16:9 y confirmar con DONE.
	var ed := LayoutEditor.new()
	ed.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)
	ed.handle_input(_key(KEY_E, true))
	ed.handle_input(_key(KEY_E, true))
	ed.handle_input(_key(KEY_E, true)) # 115
	ed.handle_input(_key(KEY_RIGHT, true))
	ed.handle_input(_key(KEY_RIGHT, true))
	ed.done()
	ed.free()

	# Cambiar en 4:3 de forma independiente.
	var ed43 := LayoutEditor.new()
	ed43.setup(LayoutEditor.Mode.CONTROLS, CLASSIC, s, HudLayout.MOBILE, null)
	ed43.handle_input(_key(KEY_Q, true))
	ed43.handle_input(_key(KEY_Q, true)) # 90
	ed43.done()
	ed43.free()

	# Reabrir en 16:9, pulsar RESET (sin guardar todavía) y luego CANCEL.
	var ed2 := LayoutEditor.new()
	ed2.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)
	ed2.handle_input(_touch(ed2.button_hit_rect("reset").get_center(), true, 0))
	var work_size_after_reset := ed2.working_piece_size("stick")
	var work_off_after_reset := ed2.working_offset("stick")
	var settings_before_cancel := s.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "stick")
	ed2.handle_input(_touch(ed2.button_hit_rect("cancel").get_center(), true, 0))
	var settings_after_cancel := s.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "stick")
	ed2.free()

	# Guardar y recargar.
	s.save_to(TEST_CONFIG)
	var loaded := UserSettings.new()
	loaded.load_from(TEST_CONFIG)
	var l_169 := loaded.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "stick")
	var l_43 := loaded.touch_piece_size(ScreenMode.Aspect.ASPECT_4_3, "stick")
	var l_1610 := loaded.touch_piece_size(ScreenMode.Aspect.ASPECT_16_10, "stick")

	# Archivo sin datos de tamaño da 100 %; valores dañados se corrigen.
	var cfg := ConfigFile.new()
	cfg.set_value(UserSettings.SECTION_TOUCH, "size_16_9_stick", "mal")
	cfg.set_value(UserSettings.SECTION_TOUCH, "size_16_9_jump", 999)
	cfg.set_value(UserSettings.SECTION_TOUCH, "size_16_9_super", 10)
	cfg.set_value(UserSettings.SECTION_TOUCH, "size_16_9_cambio", 123)
	cfg.save(TEST_CONFIG)
	var san := UserSettings.new()
	san.load_from(TEST_CONFIG)
	var san_stick := san.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "stick")
	var san_jump := san.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "jump")
	var san_super := san.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "super")
	var san_cambio := san.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "cambio")
	var san_pause := san.touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "pause")

	_restore(st)

	if work_size_after_reset != 100 or work_off_after_reset != Vector2i.ZERO or settings_before_cancel != 115 or settings_after_cancel != 115:
		return "RESET/CANCEL falló: work=%d/%s pre=%d post=%d" % [
			work_size_after_reset, str(work_off_after_reset), settings_before_cancel, settings_after_cancel
		]
	if l_169 != 115 or l_43 != 90 or l_1610 != 100:
		return "cargar por vista falló: 16:9=%d 4:3=%d 16:10=%d" % [l_169, l_43, l_1610]
	if san_stick != 100 or san_jump != 200 or san_super != 50 or san_cambio != 125 or san_pause != 100:
		return "sanitización falló: stick=%d jump=%d super=%d cambio=%d pause=%d" % [
			san_stick, san_jump, san_super, san_cambio, san_pause
		]
	return true


## 5) Zona de toque según el tamaño dibujado, palanca escalada (deadzone/recorrido)
## y menús con tamaños propios sin dejar textos debajo.
func test_zona_toque_palanca_escalada_y_menus() -> Variant:
	var st := _isolate()
	TouchAvailability.force_mobile = true
	var s := UserSettings.active()

	# Jump al 100 % -> rect base.
	var r100 := TouchLayout.base_rect_for("jump", WIDE, 100)
	# Jump al 150 % -> un punto fuera de r100 pero dentro de r150 activa jump.
	s.set_touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "jump", 150)
	s.set_touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "stick", 150)
	var tc := TouchControls.new()
	tc.setup(WIDE, s, false)
	var r150 := tc.piece_rect("jump")
	var edge_pt := Vector2(r150.position.x + 2, r150.get_center().y)
	var edge_outside_100 := not Rect2(r100).has_point(edge_pt)
	tc.handle_input(_touch(edge_pt, true, 0))
	var hit_at_150 := tc.is_button_pressed("jump")
	tc.handle_input(_touch(edge_pt, false, 0))

	# Palanca al 150 %: deadzone = 6 * 1.5 = 9 px. A 7.5 px no activa; a 11 px sí.
	var stick_c := Vector2(tc.piece_rect("stick").get_center())
	tc.handle_input(_touch(stick_c + Vector2(7.5, 0.0), true, 1))
	var dead_scaled := not bool(tc.stick_active_directions()["right"])
	tc.handle_input(_drag(stick_c + Vector2(11.0, 0.0), 1))
	var active_scaled := bool(tc.stick_active_directions()["right"])
	tc.handle_input(_touch(stick_c + Vector2(11.0, 0.0), false, 1))

	# Jump al 50 %: un punto dentro de r100 pero fuera de r50 NO activa jump.
	s.set_touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "jump", 50)
	tc.apply_settings()
	var r50 := tc.piece_rect("jump")
	var pt_100_not_50 := Vector2(r100.position.x + 2, r100.get_center().y)
	var outside_50 := not Rect2(r50).has_point(pt_100_not_50)
	tc.handle_input(_touch(pt_100_not_50, true, 2))
	var miss_at_50 := not tc.is_button_pressed("jump")
	tc.free()

	# Menús usan el mismo tamaño y Opciones no deja textos debajo.
	s.set_touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "jump", 150)
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_16_9, "super", Vector2i(-16, 0))
	var opt := OptionsScreen.new()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(WIDE, true, s, TEST_CONFIG)
	var menu_ok_rect := opt.touch_controls().piece_rect("ok")
	var rects := opt.all_visible_text_rects()
	var bounds := Rect2(Vector2.ZERO, Vector2(WIDE))
	var opt_overlap := ""
	for i in rects.size():
		if not bounds.encloses(rects[i]):
			opt_overlap = "rect fuera de vista: %s" % str(rects[i])
			break
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				opt_overlap = "solape en Opciones: %s vs %s" % [str(rects[i]), str(rects[j])]
				break
		if opt_overlap != "":
			break
	opt.free()

	_restore(st)

	if not edge_outside_100 or not hit_at_150 or not outside_50 or not miss_at_50:
		return "zona de toque según tamaño falló: out100=%s hit150=%s out50=%s miss50=%s" % [
			str(edge_outside_100), str(hit_at_150), str(outside_50), str(miss_at_50)
		]
	if not dead_scaled or not active_scaled:
		return "deadzone escalada de palanca falló: dead=%s active=%s" % [str(dead_scaled), str(active_scaled)]
	if menu_ok_rect.size != r150.size or opt_overlap != "":
		return "menús con tamaño propio fallaron: ok=%s r150=%s overlap=%s" % [str(menu_ok_rect), str(r150), opt_overlap]
	return true


## 6) STICK FREE vs DIRECTIONAL: 16 ángulos, mismas acciones, histéresis de 6°,
## base fija, menús, vista previa del editor, guardar/cargar y RESET.
func test_stick_free_y_directional() -> Variant:
	var st := _isolate()
	TouchAvailability.force_mobile = true
	var s := UserSettings.active()

	var tc := TouchControls.new()
	tc.setup(WIDE, s, false)
	var stick_rect_0 := tc.piece_rect("stick")
	var center := Vector2(stick_rect_0.get_center())

	# 16 ángulos (desplazados 5° de las fronteras para ser inequívocos).
	var angle_err := ""
	for i in 16:
		var deg := float(i) * 22.5 + 5.0
		var rad := deg_to_rad(deg)
		var pt := center + Vector2(cos(rad), sin(rad)) * 12.0

		s.touch_stick_mode = TouchLayout.StickMode.FREE
		tc.handle_input(_touch(pt, true, 0))
		var dirs_free := tc.stick_active_directions()
		var knob_free := tc.stick_knob_offset()
		tc.handle_input(_touch(pt, false, 0))

		s.touch_stick_mode = TouchLayout.StickMode.DIRECTIONAL
		tc.handle_input(_touch(pt, true, 0))
		var dirs_dir := tc.stick_active_directions()
		var knob_dir := tc.stick_knob_offset()
		tc.handle_input(_touch(pt, false, 0))

		if dirs_free != dirs_dir:
			angle_err = "ángulo %.1f° dio acciones distintas: free=%s dir=%s" % [deg, str(dirs_free), str(dirs_dir)]
			break
		var want_free := Vector2(cos(rad), sin(rad)) * TouchLayout.STICK_MAX_TRAVEL
		if knob_free.distance_to(want_free) > 0.1:
			angle_err = "FREE en %.1f° perilla=%s != %s" % [deg, str(knob_free), str(want_free)]
			break
		var expected_sector := posmod(roundi(rad / (PI / 4.0)), 8)
		var snap_rad := float(expected_sector) * (PI / 4.0)
		var want_dir := Vector2(cos(snap_rad), sin(snap_rad)) * TouchLayout.STICK_MAX_TRAVEL
		if knob_dir.distance_to(want_dir) > 0.1:
			angle_err = "DIRECTIONAL en %.1f° perilla=%s != %s" % [deg, str(knob_dir), str(want_dir)]
			break

	# Histéresis de 6° en DIRECTIONAL: cruzar 22.5° hasta 26° ida y vuelta no tiembla;
	# llegar a 30° (>= 28.5°) sí cambia al sector 1 (right+down).
	s.touch_stick_mode = TouchLayout.StickMode.DIRECTIONAL
	tc.handle_input(_touch(center + Vector2(14.0, 0.0), true, 0)) # 0° -> sector 0 (right)
	var d_start := tc.stick_active_directions()
	var pt_26 := center + Vector2(cos(deg_to_rad(26.0)), sin(deg_to_rad(26.0))) * 14.0
	var pt_20 := center + Vector2(cos(deg_to_rad(20.0)), sin(deg_to_rad(20.0))) * 14.0
	var pt_30 := center + Vector2(cos(deg_to_rad(30.0)), sin(deg_to_rad(30.0))) * 14.0
	tc.handle_input(_drag(pt_26, 0))
	var d_at_26 := tc.stick_active_directions()
	tc.handle_input(_drag(pt_20, 0))
	var d_back_20 := tc.stick_active_directions()
	tc.handle_input(_drag(pt_26, 0))
	var d_again_26 := tc.stick_active_directions()
	tc.handle_input(_drag(pt_30, 0))
	var d_at_30 := tc.stick_active_directions()
	tc.handle_input(_touch(pt_30, false, 0))

	# Base fija: tocar en otra parte de la pantalla no mueve la palanca.
	tc.handle_input(_touch(Vector2(200, 60), true, 5))
	var stick_rect_after_far := tc.piece_rect("stick")
	tc.handle_input(_touch(Vector2(200, 60), false, 5))
	tc.free()

	# Menús (A85) respetan DIRECTIONAL en 4 direcciones.
	var mtc := MenuTouchControls.new()
	mtc.setup(WIDE, s)
	var mc := Vector2(mtc.piece_rect("stick").get_center())
	var m_pt := mc + Vector2(cos(deg_to_rad(20.0)), sin(deg_to_rad(20.0))) * 14.0
	mtc.handle_input(_touch(m_pt, true, 0))
	var m_knob_dir := mtc.stick_knob_offset()
	var m_dir := mtc.active_direction()
	mtc.free()

	# Vista previa del editor refleja DIRECTIONAL vs FREE.
	var ed := LayoutEditor.new()
	ed.setup(LayoutEditor.Mode.CONTROLS, WIDE, s, HudLayout.MOBILE, null)
	var prev_arrows_dir := ed.preview_touch().stick_arrow_visible("up") and ed.preview_touch().stick_arrow_visible("right")
	s.touch_stick_mode = TouchLayout.StickMode.FREE
	ed.preview_touch().apply_settings()
	var prev_arrows_free := ed.preview_touch().stick_arrow_visible("up") or ed.preview_touch().stick_arrow_visible("right")
	ed.free()

	# OptionsTouchPage: fila STICK, alternar, guardar/cargar, dañado -> FREE, RESET -> FREE.
	var tp := OptionsTouchPage.new()
	tp.setup(s, true)
	var has_stick_row := tp.row_ids().has("stick_mode")
	var idx_stick := tp.row_ids().find("stick_mode")
	tp.selected_row = idx_stick
	tp.refresh(false)
	var txt_free := tp.value_text("stick_mode")
	tp.handle_horizontal(1)
	tp.refresh(false)
	var txt_dir := tp.value_text("stick_mode")

	s.save_to(TEST_CONFIG)
	var loaded := UserSettings.new()
	loaded.load_from(TEST_CONFIG)
	var loaded_mode := loaded.touch_stick_mode

	var cfg := ConfigFile.new()
	cfg.load(TEST_CONFIG)
	cfg.set_value(UserSettings.SECTION_TOUCH, UserSettings.KEY_TOUCH_STICK_MODE, "roto")
	cfg.save(TEST_CONFIG)
	var san := UserSettings.new()
	san.load_from(TEST_CONFIG)
	var san_mode := san.touch_stick_mode

	tp.selected_row = tp.row_ids().find("reset")
	tp.activate_selected()
	var mode_after_reset := s.touch_stick_mode
	tp.free()

	_restore(st)

	if angle_err != "":
		return angle_err
	var right_only := {"up": false, "down": false, "left": false, "right": true}
	var right_down := {"up": false, "down": true, "left": false, "right": true}
	if d_start != right_only or d_at_26 != right_only or d_back_20 != right_only or d_again_26 != right_only or d_at_30 != right_down:
		return "histéresis 6° falló: 0=%s 26=%s 20=%s 26b=%s 30=%s" % [
			str(d_start), str(d_at_26), str(d_back_20), str(d_again_26), str(d_at_30)
		]
	if stick_rect_after_far != stick_rect_0:
		return "la base de la palanca se movió: %s != %s" % [str(stick_rect_after_far), str(stick_rect_0)]
	if m_dir != "right" or m_knob_dir.distance_to(Vector2(TouchLayout.STICK_MAX_TRAVEL, 0.0)) > 0.1:
		return "menú DIRECTIONAL falló: dir=%s knob=%s" % [m_dir, str(m_knob_dir)]
	if not prev_arrows_dir or prev_arrows_free:
		return "vista previa editor STICK falló: dir=%s free=%s" % [str(prev_arrows_dir), str(prev_arrows_free)]
	if not has_stick_row or txt_free != "FREE" or txt_dir != "DIRECTIONAL":
		return "OptionsTouchPage STICK falló: has=%s free=%s dir=%s" % [str(has_stick_row), txt_free, txt_dir]
	if loaded_mode != TouchLayout.StickMode.DIRECTIONAL or san_mode != TouchLayout.StickMode.FREE or mode_after_reset != TouchLayout.StickMode.FREE:
		return "persistencia/RESET STICK falló: loaded=%d san=%d reset=%d" % [loaded_mode, san_mode, mode_after_reset]
	return true


static func _ui_text_rect(t: UiText) -> Rect2:
	if t == null or not t.visible or t.text == "":
		return Rect2()
	var w := UiText.text_width(t.text)
	var h := UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD
	return Rect2(t.position.x + t.align_offset_x(), t.position.y, w, h)


## 7) Disposición visual del editor en 427x240, 384x240 y 320x224:
## WHEN AVAILABLE a escala 1, botones y título centrados sin pisar piezas ni HUD,
## vista previa HUD «movil» en MOVE CONTROLS y tirador fuera del marco.
func test_disposicion_visual_editor_en_tres_vistas() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var views: Array[Vector2i] = [WIDE, MEDIUM, CLASSIC]
	var err := ""

	for view in views:
		var view_rect := Rect2(Vector2.ZERO, Vector2(view))
		var view_rect_i := Rect2i(Vector2i.ZERO, view)

		# 1) MOVE CONTROLS con nivel en modo PC -> la vista previa debe usar HUD «movil».
		var sc: Node2D = LEVEL_SCENE.instantiate()
		sc.setup(view, true, ReplayInput.new())
		var ed := LayoutEditor.new()
		ed.setup(LayoutEditor.Mode.CONTROLS, view, s, HudLayout.PC, sc)

		if ed.hud_layout_name != HudLayout.MOBILE or ed.preview_hud().layout_name != HudLayout.MOBILE:
			err = "%s: MOVE CONTROLS no usó HUD movil (ed=%s hud=%s)" % [
				str(view), ed.hud_layout_name, ed.preview_hud().layout_name
			]

		# 2) Título y botones centrados sin pisar piezas ni grupos del HUD.
		var title_r := _ui_text_rect(ed.title_node())
		var btn_rects: Array[Rect2] = []
		for bid in LayoutEditor.BUTTON_IDS:
			btn_rects.append(ed.button_hit_rect(bid))

		if err == "":
			if not view_rect.encloses(title_r):
				err = "%s: título fuera de vista %s" % [str(view), str(title_r)]
			elif title_r.position.y <= float(view.y) * 0.25 or title_r.end.y >= float(view.y) * 0.75:
				err = "%s: título no centrado verticalmente %s" % [str(view), str(title_r)]
		if err == "":
			for i in btn_rects.size():
				var br := btn_rects[i]
				if not view_rect.encloses(br):
					err = "%s: botón %s fuera de vista %s" % [str(view), LayoutEditor.BUTTON_IDS[i], str(br)]
					break
				if br.position.y <= title_r.end.y or br.end.y >= float(view.y) * 0.75:
					err = "%s: botón %s no está centrado bajo el título (%s vs %s)" % [
						str(view), LayoutEditor.BUTTON_IDS[i], str(br), str(title_r)
					]
					break
				for id in ed.piece_ids():
					var pr := Rect2(ed.piece_rect(id))
					if title_r.intersects(pr) or br.intersects(pr):
						err = "%s: UI central pisa pieza %s (%s / %s vs %s)" % [
							str(view), id, str(title_r), str(br), str(pr)
						]
						break
				if err != "":
					break
				for g in HudLayout.HUD_GROUPS:
					var hr := Rect2(ed.preview_hud().group_rect(g))
					if hr.size.x > 0.0 and (title_r.intersects(hr) or br.intersects(hr)):
						err = "%s: UI central pisa HUD %s (%s / %s vs %s)" % [
							str(view), g, str(title_r), str(br), str(hr)
						]
						break
				if err != "":
					break

		# 3) Cada pieza elegida: tirador fuera del marco, etiquetas a escala 1, dentro de la vista y sin encimarse.
		if err == "":
			var ids := ed.piece_ids()
			for idx in ids.size():
				if idx > 0:
					ed.handle_input(_key(KEY_TAB, true))
				var id := ed.selected_piece_id()
				var pr_i := ed.piece_rect(id)
				var pr := Rect2(pr_i)
				var h_i := ed.resize_handle_rect(id)
				var h_r := Rect2(h_i)

				if h_i.size != Vector2i(LayoutEditor.HANDLE_SIZE, LayoutEditor.HANDLE_SIZE):
					err = "%s/%s: tamaño tirador %s" % [str(view), id, str(h_i)]
					break
				if not view_rect_i.encloses(h_i):
					err = "%s/%s: tirador fuera de vista %s" % [str(view), id, str(h_i)]
					break
				if pr_i.intersects(h_i):
					err = "%s/%s: tirador tapa la pieza (%s vs %s)" % [str(view), id, str(h_i), str(pr_i)]
					break
				var br_cand := Rect2i(pr_i.end.x, pr_i.end.y, LayoutEditor.HANDLE_SIZE, LayoutEditor.HANDLE_SIZE)
				if view_rect_i.encloses(br_cand) and h_i != br_cand:
					err = "%s/%s: tirador no está en esquina inferior derecha exterior (%s != %s)" % [
						str(view), id, str(h_i), str(br_cand)
					]
					break

				var sz_node := ed.size_label_node()
				var sz_r := _ui_text_rect(sz_node)
				if not sz_node.visible or sz_node.scale != Vector2.ONE or not view_rect.encloses(sz_r):
					err = "%s/%s: etiqueta tamaño inválida vis=%s scale=%s r=%s" % [
						str(view), id, str(sz_node.visible), str(sz_node.scale), str(sz_r)
					]
					break
				if sz_r.intersects(pr) or sz_r.intersects(title_r):
					err = "%s/%s: etiqueta tamaño pisa pieza o título (%s vs %s / %s)" % [
						str(view), id, str(sz_r), str(pr), str(title_r)
					]
					break
				for br in btn_rects:
					if sz_r.intersects(br):
						err = "%s/%s: etiqueta tamaño pisa botón (%s vs %s)" % [str(view), id, str(sz_r), str(br)]
						break
				if err != "":
					break

				var av_node := ed.availability_label_node()
				if av_node.visible:
					var av_r := _ui_text_rect(av_node)
					if av_node.scale != Vector2.ONE:
						err = "%s/%s: WHEN AVAILABLE no está a escala 1 (%s)" % [str(view), id, str(av_node.scale)]
						break
					if not view_rect.encloses(av_r):
						err = "%s/%s: WHEN AVAILABLE fuera de vista (%s)" % [str(view), id, str(av_r)]
						break
					if av_r.intersects(pr) or av_r.intersects(sz_r) or av_r.intersects(h_r) or av_r.intersects(title_r):
						err = "%s/%s: WHEN AVAILABLE pisa pieza/tamaño/tirador/título (%s)" % [str(view), id, str(av_r)]
						break
					for br in btn_rects:
						if av_r.intersects(br):
							err = "%s/%s: WHEN AVAILABLE pisa botón (%s vs %s)" % [str(view), id, str(av_r), str(br)]
							break
					if err != "":
						break

		# 4) Arrastrar tirador en esquina alternativa (super, que no cabe abajo-derecha) agranda al alejarse del centro.
		if err == "":
			for _i in ed.piece_ids().size():
				if ed.selected_piece_id() == "super":
					break
				ed.handle_input(_key(KEY_TAB, true))
			var sup_r := ed.piece_rect("super")
			var sup_c := Vector2(sup_r.get_center())
			var sup_h := ed.resize_handle_hit_rect("super").get_center()
			var dir_out := (sup_h - sup_c).normalized()
			var sup_before := ed.working_piece_size("super")
			ed.handle_input(_mouse_btn(sup_h, MOUSE_BUTTON_LEFT, true))
			ed.handle_input(_mouse_motion(sup_h + dir_out * 14.0))
			var sup_during := ed.working_piece_size("super")
			ed.handle_input(_mouse_btn(sup_h + dir_out * 14.0, MOUSE_BUTTON_LEFT, false))
			if sup_during <= sup_before:
				err = "%s/super: arrastrar tirador hacia fuera no agrandó (%d -> %d)" % [
					str(view), sup_before, sup_during
				]

		ed.free()
		if err != "":
			break

		# 5) MOVE HUD en pc y movil: título y botones centrados sin pisar ningún grupo del HUD.
		for hud_name in [HudLayout.MOBILE, HudLayout.PC]:
			var sc_h: Node2D = LEVEL_SCENE.instantiate()
			sc_h.setup(view, true, ReplayInput.new())
			var ed_h := LayoutEditor.new()
			ed_h.setup(LayoutEditor.Mode.HUD, view, s, hud_name, sc_h)
			var t_h := _ui_text_rect(ed_h.title_node())
			if not view_rect.encloses(t_h) or t_h.position.y <= float(view.y) * 0.25 or t_h.end.y >= float(view.y) * 0.75:
				err = "%s/HUD(%s): título no centrado %s" % [str(view), hud_name, str(t_h)]
			if err == "":
				for bid in LayoutEditor.BUTTON_IDS:
					var br := ed_h.button_hit_rect(bid)
					if not view_rect.encloses(br) or br.position.y <= t_h.end.y:
						err = "%s/HUD(%s): botón %s mal colocado %s" % [str(view), hud_name, bid, str(br)]
						break
					for g in HudLayout.HUD_GROUPS:
						var gr := Rect2(ed_h.piece_rect(g))
						if gr.size.x > 0.0 and (t_h.intersects(gr) or br.intersects(gr)):
							err = "%s/HUD(%s): UI central pisa grupo %s (%s / %s vs %s)" % [
								str(view), hud_name, g, str(t_h), str(br), str(gr)
							]
							break
					if err != "":
						break
			ed_h.free()
			if err != "":
				break
		if err != "":
			break

	_restore(st)
	return true if err == "" else err


## 8) MOVE HUD usa la misma disposición que el nivel: tras un toque real abre
## «movil» con controles táctiles en la vista previa; tras una tecla, «pc» sin ellos.
func test_move_hud_usa_disposicion_vigente_y_vista_previa() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var opt := OptionsScreen.new()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.preview_provider = func(size: Vector2i) -> Node2D:
		var sc: Node2D = LEVEL_SCENE.instantiate()
		sc.setup(size, true, ReplayInput.new())
		return sc
	opt.setup(WIDE, false, s, TEST_CONFIG)

	var open_move_hud := func() -> bool:
		opt.selected_tab = opt.visible_tab_ids().find("controls")
		opt._open_touch_page()
		if opt.touch_page() == null:
			return false
		var idx := opt.touch_page().row_ids().find("move_hud")
		if idx < 0:
			return false
		opt._set_active_row(idx)
		opt._refresh_values_and_selection()
		return opt._activate_selected()

	# Toque real (no emulado): los controles táctiles pasan a estar a la vista.
	opt.handle_input(_touch(Vector2(200, 10), true, 0))
	var touch_shows_controls := TouchAvailability.should_show_controls()
	var opened_touch: Variant = open_move_hud.call()
	var ed_touch := opt.layout_editor()
	var ed_touch_ok := ed_touch != null
	var touch_layout := ed_touch.hud_layout_name if ed_touch_ok else ""
	var touch_preview_visible := ed_touch_ok and ed_touch.preview_touch() != null and ed_touch.preview_touch().visible
	if ed_touch_ok:
		ed_touch.cancel()

	# Tecla: los controles se ocultan y la disposición vigente vuelve a «pc».
	opt.handle_input(_key(KEY_A, true))
	var key_shows_controls := TouchAvailability.should_show_controls()
	var opened_key: Variant = open_move_hud.call()
	var ed_key := opt.layout_editor()
	var ed_key_ok := ed_key != null
	var key_layout := ed_key.hud_layout_name if ed_key_ok else ""
	var key_preview_visible := ed_key_ok and ed_key.preview_touch() != null and ed_key.preview_touch().visible
	if ed_key_ok:
		ed_key.cancel()
	opt.free()
	_restore(st)

	if not touch_shows_controls or not opened_touch or not ed_touch_ok:
		return "no se abrió MOVE HUD tras toque real: controles=%s opened=%s ed=%s" % [
			str(touch_shows_controls), str(opened_touch), str(ed_touch_ok)
		]
	if touch_layout != HudLayout.MOBILE or not touch_preview_visible:
		return "MOVE HUD tras toque real: layout=%s preview_touch_visible=%s" % [
			touch_layout, str(touch_preview_visible)
		]
	if key_shows_controls or not opened_key or not ed_key_ok:
		return "no se abrió MOVE HUD tras tecla: controles=%s opened=%s ed=%s" % [
			str(key_shows_controls), str(opened_key), str(ed_key_ok)
		]
	if key_layout != HudLayout.PC or key_preview_visible:
		return "MOVE HUD tras tecla: layout=%s preview_touch_visible=%s" % [
			key_layout, str(key_preview_visible)
		]
	return true
