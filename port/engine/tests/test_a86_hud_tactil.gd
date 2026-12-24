extends RefCounted
## A86: cuando los controles táctiles están a la vista en el nivel, el HUD usa
## la disposición "movil" y regresa a "pc" al ocultarlos con teclado o mando,
## respetando siempre --hud y video/hud; y textura de pausa única en hud_layouts.json.

const TEST_CONFIG := "user://test_a86_hud_tactil.cfg"
const SCENE_1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const SCENE_2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const WIDE := Vector2i(427, 240)
const MEDIUM := Vector2i(384, 240)
const CLASSIC := Vector2i(320, 224)


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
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


static func _scene(view: Vector2i, packed: PackedScene = SCENE_1) -> Node2D:
	var sc: Node2D = packed.instantiate()
	sc.setup(view, true, ReplayInput.new())
	return sc


## Cambio inmediato en los dos sentidos con toque y tecla/mando reales en ambos
## actos, conservando los desplazamientos guardados de cada disposición.
func test_cambio_inmediato_con_toque_tecla_y_offsets_por_disposicion() -> Variant:
	var st := _isolate()
	TouchAvailability.force_touchscreen = true
	var s := UserSettings.active()
	var off_pc := Vector2i(8, -4)
	var off_movil := Vector2i(-6, 5)
	s.set_hud_offset(ScreenMode.Aspect.ASPECT_16_9, HudLayout.PC, "lives", off_pc)
	s.set_hud_offset(ScreenMode.Aspect.ASPECT_16_9, HudLayout.MOBILE, "lives", off_movil)

	var error := ""
	for packed: PackedScene in [SCENE_1, SCENE_2]:
		TouchAvailability.reset_runtime_state()
		TouchAvailability.force_mobile = false
		TouchAvailability.force_touchscreen = true
		var sc := _scene(WIDE, packed)
		var hud: LevelHud = sc.hud
		var tc: TouchControls = sc.touch_controls

		# Inicio en PC: controles ocultos, HUD en "pc" con su offset.
		var init_layout := hud.layout_name
		var init_tc_vis := tc.visible
		var init_pause_vis := hud.pause_button.visible
		var init_icon_pos := Vector2i(hud.icon.position)

		# Toque emulado con ratón no cambia el HUD ni muestra controles.
		tc.handle_input(_touch(Vector2(20, 20), true, 0, InputEvent.DEVICE_ID_EMULATION))
		var after_emu_layout := hud.layout_name
		var after_emu_vis := tc.visible

		# Toque real -> al instante pasa a "movil" con su offset propio (sin tick()).
		tc.handle_input(_touch(Vector2(20, 20), true, 0, 0))
		var after_touch_layout := hud.layout_name
		var after_touch_vis := tc.visible
		var after_touch_pause := hud.pause_button.visible
		var after_touch_icon_pos := Vector2i(hud.icon.position)

		# Tecla real -> al instante regresa a "pc" con su offset propio (sin tick()).
		tc.handle_input(_key(KEY_RIGHT, true))
		var after_key_layout := hud.layout_name
		var after_key_vis := tc.visible
		var after_key_pause := hud.pause_button.visible
		var after_key_icon_pos := Vector2i(hud.icon.position)

		# Toque real y vuelta con mando -> regresa a "pc".
		tc.handle_input(_touch(Vector2(20, 20), true, 0, 0))
		var after_touch2_layout := hud.layout_name
		tc.handle_input(_joy(JOY_BUTTON_A, true))
		var after_joy_layout := hud.layout_name

		var d := hud.layouts.position_of(HudLayout.MOBILE, "icono", WIDE) + off_movil
		var icon_hs: Vector2i = PlayerAnimationData.for_object(LevelHud.ICON_OBJECT).get_direction(0, 0).hotspots[0]
		var want_movil_icon := d - icon_hs
		var want_pc_icon := hud.layouts.position_of(HudLayout.PC, "icono", WIDE) + off_pc - icon_hs
		sc.free()

		if init_layout != HudLayout.PC or init_tc_vis or init_pause_vis or init_icon_pos != want_pc_icon:
			error = "%s inicio: layout=%s tc=%s pausa=%s icon=%s != %s" % [
				packed.resource_path, init_layout, str(init_tc_vis), str(init_pause_vis),
				str(init_icon_pos), str(want_pc_icon)]
			break
		if after_emu_layout != HudLayout.PC or after_emu_vis:
			error = "%s toque emulado cambió layout=%s tc=%s" % [
				packed.resource_path, after_emu_layout, str(after_emu_vis)]
			break
		if after_touch_layout != HudLayout.MOBILE or not after_touch_vis or after_touch_pause \
				or after_touch_icon_pos != want_movil_icon:
			error = "%s tras toque: layout=%s tc=%s pausa=%s icon=%s != %s" % [
				packed.resource_path, after_touch_layout, str(after_touch_vis), str(after_touch_pause),
				str(after_touch_icon_pos), str(want_movil_icon)]
			break
		if after_key_layout != HudLayout.PC or after_key_vis or after_key_pause \
				or after_key_icon_pos != want_pc_icon:
			error = "%s tras tecla: layout=%s tc=%s pausa=%s icon=%s != %s" % [
				packed.resource_path, after_key_layout, str(after_key_vis), str(after_key_pause),
				str(after_key_icon_pos), str(want_pc_icon)]
			break
		if after_touch2_layout != HudLayout.MOBILE or after_joy_layout != HudLayout.PC:
			error = "%s tras mando: touch2=%s joy=%s" % [
				packed.resource_path, after_touch2_layout, after_joy_layout]
			break

	_restore(st)
	return true if error == "" else error


## La preferencia fijada (--hud o video/hud) manda siempre; en móvil sin
## preferencia siempre queda en "movil".
func test_preferencia_fijada_manda_y_movil_no_cambia() -> Variant:
	var st := _isolate()
	TouchAvailability.force_touchscreen = true

	# 1) --hud pc manda incluso con toque real y controles táctiles visibles.
	LevelHud.cmdline_args_override = PackedStringArray(["--hud", HudLayout.PC])
	var sc_cli_pc := _scene(WIDE)
	sc_cli_pc.touch_controls.handle_input(_touch(Vector2(20, 20), true, 0, 0))
	var cli_pc_tc_vis: bool = sc_cli_pc.touch_controls.visible
	var cli_pc_layout: String = sc_cli_pc.hud.layout_name
	sc_cli_pc.free()

	# 2) --hud movil manda incluso tras tecla real.
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = true
	LevelHud.cmdline_args_override = PackedStringArray(["--hud", HudLayout.MOBILE])
	var sc_cli_mob := _scene(WIDE)
	sc_cli_mob.touch_controls.handle_input(_touch(Vector2(20, 20), true, 0, 0))
	sc_cli_mob.touch_controls.handle_input(_key(KEY_LEFT, true))
	var cli_mob_layout: String = sc_cli_mob.hud.layout_name
	sc_cli_mob.free()

	# 3) video/hud = "pc" en configuración manda incluso con toque real.
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = true
	LevelHud.cmdline_args_override = PackedStringArray()
	var cfg := ConfigFile.new()
	cfg.set_value(HudLayout.CONFIG_SECTION, HudLayout.CONFIG_KEY, HudLayout.PC)
	cfg.save(TEST_CONFIG)
	var sc_cfg_pc := _scene(WIDE)
	sc_cfg_pc.touch_controls.handle_input(_touch(Vector2(20, 20), true, 0, 0))
	var cfg_pc_tc_vis: bool = sc_cfg_pc.touch_controls.visible
	var cfg_pc_layout: String = sc_cfg_pc.hud.layout_name
	sc_cfg_pc.free()

	# 4) video/hud = "movil" en configuración manda incluso tras tecla real.
	cfg.set_value(HudLayout.CONFIG_SECTION, HudLayout.CONFIG_KEY, HudLayout.MOBILE)
	cfg.save(TEST_CONFIG)
	var sc_cfg_mob := _scene(WIDE)
	sc_cfg_mob.touch_controls.handle_input(_key(KEY_LEFT, true))
	var cfg_mob_layout: String = sc_cfg_mob.hud.layout_name
	sc_cfg_mob.free()
	DirAccess.remove_absolute(TEST_CONFIG)

	# 5) En móvil sin preferencia: siempre "movil" aunque llegue una tecla.
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	var sc_mob := _scene(WIDE)
	var mob_init: String = sc_mob.hud.layout_name
	sc_mob.touch_controls.handle_input(_key(KEY_RIGHT, true))
	var mob_after_key: String = sc_mob.hud.layout_name
	sc_mob.free()

	_restore(st)

	if not cli_pc_tc_vis or cli_pc_layout != HudLayout.PC:
		return "--hud pc no mandó con toque: tc=%s layout=%s" % [str(cli_pc_tc_vis), cli_pc_layout]
	if cli_mob_layout != HudLayout.MOBILE:
		return "--hud movil no mandó con tecla: layout=%s" % cli_mob_layout
	if not cfg_pc_tc_vis or cfg_pc_layout != HudLayout.PC:
		return "video/hud=pc no mandó con toque: tc=%s layout=%s" % [str(cfg_pc_tc_vis), cfg_pc_layout]
	if cfg_mob_layout != HudLayout.MOBILE:
		return "video/hud=movil no mandó con tecla: layout=%s" % cfg_mob_layout
	if mob_init != HudLayout.MOBILE or mob_after_key != HudLayout.MOBILE:
		return "móvil cambió de disposición: init=%s key=%s" % [mob_init, mob_after_key]
	return true


## Con los controles a la vista en 427x240, 384x240 y 320x224 al 100 %,
## ninguna de las cinco piezas táctiles toca a otra ni a ninguna pieza del HUD movil.
func test_hud_movil_no_toca_palanca_ni_salto() -> Variant:
	var st := _isolate()
	var error := ""

	for view: Vector2i in [WIDE, MEDIUM, CLASSIC]:
		TouchAvailability.reset_runtime_state()
		TouchAvailability.force_mobile = false
		TouchAvailability.force_touchscreen = true
		var sc := _scene(view)
		var hud: LevelHud = sc.hud
		var tc: TouchControls = sc.touch_controls
		tc.handle_input(_touch(Vector2(20, 20), true, 0, 0))
		sc.player.score = 999999
		sc.player.rings = 999
		sc.player.lives = 99
		hud.tick()

		var layout := hud.layout_name
		var tc_vis := tc.visible
		var hud_rects := {
			"stats": hud.group_rect("stats"),
			"lives": hud.group_rect("lives"),
			"effects": hud.group_rect("effects"),
		}
		var piece_ids := TouchLayout.editable_piece_ids()
		var touch_rects := {}
		for pid in piece_ids:
			touch_rects[pid] = TouchLayout.base_rect_for(pid, view, TouchLayout.DEFAULT_BUTTON_SIZE)
		sc.free()

		if layout != HudLayout.MOBILE or not tc_vis:
			error = "%s: layout=%s tc=%s" % [str(view), layout, str(tc_vis)]
			break
		for i in piece_ids.size():
			var id_a := piece_ids[i]
			var ra: Rect2i = touch_rects[id_a]
			for j in range(i + 1, piece_ids.size()):
				var id_b := piece_ids[j]
				var rb: Rect2i = touch_rects[id_b]
				if ra.intersects(rb):
					error = "%s: piezas táctiles %s %s y %s %s se pisan" % [str(view), id_a, str(ra), id_b, str(rb)]
					break
			if error != "":
				break
			for gid in hud_rects.keys():
				var gr: Rect2i = hud_rects[gid]
				if ra.intersects(gr):
					error = "%s: pieza %s %s toca HUD %s %s" % [str(view), id_a, str(ra), gid, str(gr)]
					break
			if error != "":
				break
		if error != "":
			break

	_restore(st)
	return true if error == "" else error


## Sin táctil, el HUD queda idéntico a la disposición "pc" y la textura de pausa
## viene directamente de hud_layouts.json sin sustitución por código.
func test_sin_tactil_identico_y_pausa_en_json() -> Variant:
	var st := _isolate()
	var error := ""

	for view: Vector2i in [WIDE, CLASSIC]:
		var sc := _scene(view)
		var hud: LevelHud = sc.hud
		var tc: TouchControls = sc.touch_controls
		hud.tick()

		var layout := hud.layout_name
		var tc_vis := tc.visible
		var pause_vis := hud.pause_button.visible
		var json_pause_tex := str(hud.layouts.style("pausa").get("textura", ""))
		var loaded_pause_tex := hud.pause_button.texture.resource_path if hud.pause_button.texture != null else ""
		var panel_pos := Vector2i(hud.panel.position)
		var want_panel := hud.layouts.position_of(HudLayout.PC, "rotulos", view)
		var icon_bottom := int(hud.icon.position.y + hud.icon.texture.get_size().y)
		var bar_rect := hud.effect_bar.rect
		var want_bar_pos := hud.layouts.position_of(HudLayout.PC, "barra", view)
		sc.free()

		if layout != HudLayout.PC or tc_vis or pause_vis:
			error = "%s sin táctil: layout=%s tc=%s pausa=%s" % [str(view), layout, str(tc_vis), str(pause_vis)]
			break
		if panel_pos != want_panel or icon_bottom != view.y - 7 or bar_rect.position != want_bar_pos:
			error = "%s sin táctil cambió geometría: panel=%s icon_bottom=%d bar=%s" % [
				str(view), str(panel_pos), icon_bottom, str(bar_rect)]
			break
		if json_pause_tex != "res://assets/ui/tactil/pausa.png" or loaded_pause_tex != json_pause_tex:
			error = "%s pausa en JSON=%s, cargada=%s" % [str(view), json_pause_tex, loaded_pause_tex]
			break

	_restore(st)
	return true
