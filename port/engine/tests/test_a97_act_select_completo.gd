extends RefCounted
## Pruebas de A97: catálogo completo de 14 zonas en orden de juego, estados
## LISTO / EN_DESARROLLO / PENDIENTE, debug contra publicación, navegación por
## zonas bloqueadas sin poder abrirlas, catálogo y columna de personajes con
## entrega de elección al abrir el acto y las tres vistas con y sin táctil.

const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const TEST_CONFIG := "user://test_a97_settings.cfg"

const EXPECTED_ZONES := [
	{"id": "the_doomsday", "nombre": "THE DOOMSDAY", "acts": ["START"]},
	{"id": "final_fall", "nombre": "FINAL FALL", "acts": ["ACT 1", "ACT 2"]},
	{"id": "peak_panic", "nombre": "PEAK PANIC", "acts": ["ACT 1", "ACT 2"]},
	{"id": "wood_works", "nombre": "WOOD WORKS", "acts": ["ACT 1", "ACT 2"]},
	{"id": "desert_dash", "nombre": "DESERT DASH", "acts": ["ACT 1", "ACT 2"]},
	{"id": "palm_paradiso", "nombre": "PALM PARADISO", "acts": ["ACT 1", "ACT 2"]},
	{"id": "cosmic_chasm", "nombre": "COSMIC CHASM", "acts": ["ACT 1", "ACT 2"]},
	{"id": "golden_gate", "nombre": "GOLDEN GATE", "acts": ["ACT 1", "ACT 2"]},
	{"id": "hydro_haven", "nombre": "HYDRO HAVEN", "acts": ["ACT 1", "ACT 2"]},
	{"id": "cyber_city", "nombre": "CYBER CITY", "acts": ["ACT 1"]},
	{"id": "robotic_resort", "nombre": "ROBOTIC RESORT", "acts": ["ACT 1", "ACT 2"]},
	{"id": "chaos_central", "nombre": "CHAOS CENTRAL", "acts": ["ACT 1", "ACT 2"]},
	{"id": "sunken_star", "nombre": "SUNKEN STAR", "acts": ["ACT 1", "ACT 2"]},
	{"id": "furious_finale", "nombre": "FURIOUS FINALE", "acts": ["ACT 1", "ACT 2", "ACT 3"]},
]


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	ActSelectScreen.reset_remembered_selection()
	DebugLevelReturn.cleanup_for_tests()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	ActSelectScreen.reset_remembered_selection()
	DebugLevelReturn.cleanup_for_tests()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _key(keycode: Key, pressed := true, echo := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = pressed
	ev.echo = echo
	return ev


static func _joy(button: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	return ev


static func _click(pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = true
	return ev


static func _touch(pos: Vector2, pressed := true, index := 0, device := 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	ev.device = device
	return ev


static func _make_act_select(
	size: Vector2i = VIEW_16_9,
	mobile: Variant = false,
	settings: UserSettings = null,
	catalog: Variant = null,
	check_scenes: bool = true,
	characters: Variant = null
) -> ActSelectScreen:
	var scr: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	scr.setup(size, mobile, settings, catalog, check_scenes, characters)
	skip_section_step(scr)
	return scr


## En depuración se entra eligiendo sección (A618): estas pruebas parten del
## personaje.
static func skip_section_step(scr: ActSelectScreen) -> void:
	if scr.pick_step == ActSelectScreen.PickStep.SECTION:
		scr.pick_step = ActSelectScreen.PickStep.CHARACTER
		scr.refresh_catalog(true)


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


static func _image_has_color(img: Image, target: Color) -> bool:
	if img == null:
		return false
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).is_equal_approx(target):
				return true
	return false


func test_catalogo_completo_14_zonas_orden_rutas_y_miniaturas() -> Variant:
	var st := _isolate()
	var zones := ActCatalog.ZONES
	if zones.size() != EXPECTED_ZONES.size():
		_restore(st)
		return "esperaba %d zonas en ActCatalog.ZONES, hay %d" % [EXPECTED_ZONES.size(), zones.size()]

	var seen_scenes := {}
	for i in EXPECTED_ZONES.size():
		var exp: Dictionary = EXPECTED_ZONES[i]
		var z: Dictionary = zones[i]
		var zid := str(z.get("id", ""))
		var zname := str(z.get("nombre", ""))
		var thumb := str(z.get("miniatura", ""))
		if zid != str(exp["id"]) or zname != str(exp["nombre"]):
			_restore(st)
			return "zona %d incorrecta: %s/%s vs %s/%s" % [i, zid, zname, str(exp["id"]), str(exp["nombre"])]
		if thumb != "res://assets/ui/zonas/%s.png" % zid:
			_restore(st)
			return "ruta miniatura inesperada en %s: %s" % [zid, thumb]
		if not ResourceLoader.exists(thumb):
			_restore(st)
			return "falta miniatura importada para %s: %s" % [zid, thumb]

		var acts: Array = z.get("actos", [])
		var exp_acts: Array = exp["acts"]
		if acts.size() != exp_acts.size():
			_restore(st)
			return "zona %s: esperaba %d actos, hay %d" % [zid, exp_acts.size(), acts.size()]
		for ai in acts.size():
			var act: Dictionary = acts[ai]
			if str(act.get("nombre", "")) != str(exp_acts[ai]):
				_restore(st)
				return "zona %s acto %d: nombre '%s' != '%s'" % [zid, ai, str(act.get("nombre", "")), str(exp_acts[ai])]
			var escena := str(act.get("escena", ""))
			var expected_scene := (
				"res://levels/the_doomsday/flight/the_doomsday.tscn"
				if zid == "the_doomsday"
				else "res://levels/%s/act_%d/%s_%d.tscn" % [zid, ai + 1, zid, ai + 1]
				if zid in ["final_fall", "peak_panic", "wood_works", "desert_dash"]
				else "res://levels/%s/%s_%d.tscn" % [zid, zid, ai + 1]
			)
			if escena != expected_scene:
				_restore(st)
				return "zona %s acto %d: escena '%s' != '%s'" % [zid, ai, escena, expected_scene]
			if seen_scenes.has(escena):
				_restore(st)
				return "escena duplicada en catálogo: %s" % escena
			seen_scenes[escena] = true

	if seen_scenes.size() != 27:
		_restore(st)
		return "esperaba 27 actos en total, hay %d" % seen_scenes.size()
	if MenuRoutes.first_level_scene() != "res://levels/the_doomsday/flight/the_doomsday.tscn":
		_restore(st)
		return "El primer nivel cambió de escena: %s" % MenuRoutes.first_level_scene()

	_restore(st)
	return true


func test_estados_actos_y_debug_contra_publicacion() -> Variant:
	var st := _isolate()

	var custom_catalog := [
		{
			"id": "the_doomsday",
			"nombre": "THE DOOMSDAY",
			"miniatura": "res://assets/ui/zonas/the_doomsday.png",
			"actos": [
				{"nombre": "START", "escena": "res://levels/the_doomsday/flight/the_doomsday.tscn"},
			],
		},
		{
			"id": "final_fall",
			"nombre": "FINAL FALL",
			"miniatura": "res://assets/ui/zonas/final_fall.png",
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/final_fall/act_1/final_fall_1.tscn"},
				{"nombre": "ACT 2", "escena": "res://levels/final_fall/act_2/final_fall_2.tscn", "en_desarrollo": true},
			],
		},
		{
			"id": "peak_panic",
			"nombre": "PEAK PANIC",
			"miniatura": "res://assets/ui/zonas/peak_panic.png",
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/peak_panic/peak_panic_1.tscn"},
			],
		},
	]

	# 1. Cálculo de estado único: LISTO, EN_DESARROLLO, PENDIENTE.
	var st_listo := ActCatalog.act_state(custom_catalog[1]["actos"][0], false, true)
	var st_dev := ActCatalog.act_state(custom_catalog[1]["actos"][1], false, true)
	var st_pend := ActCatalog.act_state(custom_catalog[2]["actos"][0], false, true)

	# 2. En debug: LISTO y EN_DESARROLLO jugables; PENDIENTE bloqueado; DEV amarillo visible.
	GameProgress.force_debug_build = true
	GameProgress.force_completed_acts = 0
	var vis_dbg := ActCatalog.visible_zones(custom_catalog, true)
	var scr_dbg := _make_act_select(VIEW_16_9, false, null, custom_catalog, true)
	scr_dbg.handle_input(_key(KEY_ENTER, true)) # Sonic: al paso acto
	scr_dbg.handle_input(_key(KEY_DOWN, true)) # Final Fall
	var dev_tag_0 := scr_dbg.classic_view().act_dev_nodes()[0]
	var dev_tag_1 := scr_dbg.classic_view().act_dev_nodes()[1]
	var dev_vis := dev_tag_1 != null and dev_tag_1.visible and dev_tag_1.selected and dev_tag_1.text == "DEV"
	var no_dev_0 := dev_tag_0 == null
	scr_dbg.handle_input(_key(KEY_RIGHT, true)) # Final Fall Act 2 (EN_DESARROLLO)
	var dbg_open_dev := scr_dbg.handle_input(_key(KEY_ENTER, true))
	scr_dbg.free()

	# 3. En publicación con 1 acto terminado: solo The Doomsday jugable; Final Fall Act 1 (no alcanzado),
	# Act 2 (EN_DESARROLLO) y Peak Panic (PENDIENTE) bloqueados, sin etiqueta DEV.
	ActSelectScreen.reset_remembered_selection()
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 1
	var vis_rel1 := ActCatalog.visible_zones(custom_catalog, true)
	var scr_rel := _make_act_select(VIEW_16_9, false, null, custom_catalog, true)
	var rel_dd_ok := scr_rel.is_selected_act_playable()
	scr_rel.handle_input(_key(KEY_ENTER, true)) # Sonic: al paso acto
	scr_rel.handle_input(_key(KEY_DOWN, true)) # Final Fall
	var rel_ff1_ok := scr_rel.is_selected_act_playable()
	var rel_dev_1 := scr_rel.classic_view().act_dev_nodes()[1]
	scr_rel.handle_input(_key(KEY_RIGHT, true)) # Final Fall Act 2 (EN_DESARROLLO)
	var rel_ff2_ok := scr_rel.is_selected_act_playable()
	var rel_open_dev := scr_rel.handle_input(_key(KEY_ENTER, true))
	scr_rel.free()

	_restore(st)

	if st_listo != ActCatalog.ActState.LISTO or st_dev != ActCatalog.ActState.EN_DESARROLLO or st_pend != ActCatalog.ActState.PENDIENTE:
		return "estados de acto incorrectos: listo=%d dev=%d pend=%d" % [st_listo, st_dev, st_pend]
	if vis_dbg.size() != 3 or not bool(vis_dbg[0]["actos"][0]["jugable"]) or not bool(vis_dbg[1]["actos"][0]["jugable"]) or not bool(vis_dbg[1]["actos"][1]["jugable"]) or bool(vis_dbg[2]["actos"][0]["jugable"]):
		return "jugabilidad en debug incorrecta: %s" % str(vis_dbg)
	if not dev_vis or not no_dev_0 or not dbg_open_dev:
		return "EN_DESARROLLO en debug falló: dev_vis=%s no_dev_0=%s open=%s" % [str(dev_vis), str(no_dev_0), str(dbg_open_dev)]
	if vis_rel1.size() != 3 or not bool(vis_rel1[0]["actos"][0]["jugable"]) or bool(vis_rel1[1]["actos"][0]["jugable"]) or bool(vis_rel1[1]["actos"][1]["jugable"]) or bool(vis_rel1[2]["actos"][0]["jugable"]):
		return "jugabilidad en publicación incorrecta: %s" % str(vis_rel1)
	if not rel_dd_ok or rel_ff1_ok or rel_ff2_ok or rel_dev_1 != null or rel_open_dev:
		return "publicación dejó abrir o mostró DEV en acto no jugable: dd=%s ff1=%s ff2=%s dev=%s open=%s" % [
			str(rel_dd_ok), str(rel_ff1_ok), str(rel_ff2_ok), str(rel_dev_1 != null), str(rel_open_dev)
		]
	return true


func test_navegar_zonas_bloqueadas_visual_y_no_abrir_pendiente() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = true
	var scr := _make_act_select(VIEW_16_9, false)

	# Avanzar hasta Desert Dash (índice 4, EN_DESARROLLO) y Palm Paradiso (índice 5, PENDIENTE).
	scr.handle_input(_key(KEY_ENTER, true)) # Sonic: al paso acto
	scr.handle_input(_key(KEY_DOWN, true)) # Final Fall
	scr.handle_input(_key(KEY_DOWN, true)) # Peak Panic
	scr.handle_input(_key(KEY_DOWN, true)) # Wood Works
	scr.handle_input(_key(KEY_DOWN, true)) # Desert Dash
	var dd_name := scr.selected_zone_name()
	var dd_state := scr.selected_act_state()
	var dd_playable := scr.is_selected_act_playable()
	var dd_zone_playable := scr.is_current_zone_playable()

	scr.handle_input(_key(KEY_DOWN, true)) # Palm Paradiso (PENDIENTE)
	var zone_name := scr.selected_zone_name()
	var act_state := scr.selected_act_state()
	var playable := scr.is_selected_act_playable()
	var zone_playable := scr.is_current_zone_playable()
	var thumb_mod := scr.classic_view().thumb_sprite().modulate
	var locked_vis := scr.classic_view().thumb_locked_label_node().visible
	var locked_txt := scr.classic_view().thumb_locked_label_node().text
	var act0_disabled := scr.classic_view().act_nodes()[0].disabled
	var act0_img := scr.classic_view().act_nodes()[0].compose_image()
	var has_locked_gray := _image_has_color(act0_img, UiStyle.COLOR_LOCKED)

	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	var opened := scr.handle_input(_key(KEY_ENTER, true))
	var phase_after := scr.phase

	# Se puede seguir recorriendo actos y zonas bloqueadas hasta Furious Finale (3 actos).
	scr.handle_input(_key(KEY_RIGHT, true)) # Palm Paradiso Act 2
	var act2_name := scr.selected_act_name()
	var opened_act2 := scr.handle_input(_key(KEY_ENTER, true))
	scr.handle_input(_key(KEY_UP, true)) # Desert Dash
	scr.handle_input(_key(KEY_UP, true)) # Wood Works
	scr.handle_input(_key(KEY_UP, true)) # Peak Panic
	scr.handle_input(_key(KEY_UP, true)) # Final Fall
	scr.handle_input(_key(KEY_UP, true)) # The Doomsday
	scr.handle_input(_key(KEY_UP, true)) # wrap -> Furious Finale
	var ff_name := scr.selected_zone_name()
	var ff_acts := scr.current_zone_acts().size()
	var ff_opened := scr.handle_input(_key(KEY_ENTER, true))

	# Volver a Desert Dash (EN_DESARROLLO) y comprobar que sí se abre.
	scr.handle_input(_key(KEY_DOWN, true)) # wrap -> The Doomsday
	scr.handle_input(_key(KEY_DOWN, true)) # Final Fall
	scr.handle_input(_key(KEY_DOWN, true)) # Peak Panic
	scr.handle_input(_key(KEY_DOWN, true)) # Wood Works
	scr.handle_input(_key(KEY_DOWN, true)) # Desert Dash
	var dd_opened := scr.handle_input(_key(KEY_ENTER, true))
	var missing := scr.missing_assets.duplicate()
	scr.free()

	_restore(st)

	if not missing.is_empty():
		return "faltan assets al recorrer zonas: %s" % str(missing)
	if dd_name != "DESERT DASH" or dd_state != ActCatalog.ActState.EN_DESARROLLO or not dd_playable or not dd_zone_playable or not dd_opened:
		return "Desert Dash debería ser EN_DESARROLLO y jugable: name=%s st=%d p=%s zp=%s open=%s" % [dd_name, dd_state, str(dd_playable), str(dd_zone_playable), str(dd_opened)]
	if zone_name != "PALM PARADISO" or act_state != ActCatalog.ActState.PENDIENTE or playable or zone_playable:
		return "Palm Paradiso debería ser PENDIENTE y no jugable:name=%s st=%d p=%s zp=%s" % [zone_name, act_state, str(playable), str(zone_playable)]
	if not thumb_mod.is_equal_approx(Color(0.4, 0.4, 0.4, 1.0)) or not locked_vis or locked_txt != "LOCKED":
		return "miniatura bloqueada inválida: mod=%s vis=%s txt='%s'" % [str(thumb_mod), str(locked_vis), locked_txt]
	if not act0_disabled or not has_locked_gray:
		return "acto bloqueado no se pinta en gris 484854: disabled=%s gray=%s" % [str(act0_disabled), str(has_locked_gray)]
	if opened or opened_act2 or ff_opened or phase_after != ActSelectScreen.Phase.SELECT or not requested.is_empty():
		return "se pudo abrir un acto PENDIENTE: o1=%s o2=%s ff=%s phase=%d req=%s" % [
			str(opened), str(opened_act2), str(ff_opened), phase_after, str(requested)
		]
	if act2_name != "ACT 2" or ff_name != "FURIOUS FINALE" or ff_acts != 3:
		return "navegación por zonas bloqueadas falló: act2=%s ff=%s(%d)" % [act2_name, ff_name, ff_acts]
	return true


func test_personajes_listos_pendientes_controles_y_entrega_al_abrir() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = false

	# 1. SONIC listo, TAILS y KNUCKLES pendientes (copia: en el catálogo real ya
	# están los tres, A312).
	var chars := CharacterCatalog.all_characters()
	var real_ready := [CharacterCatalog.is_ready("sonic"), CharacterCatalog.is_ready("tails"),
			CharacterCatalog.is_ready("knuckles")]
	var locked: Array = CharacterCatalog.CHARACTERS.duplicate(true)
	locked[1]["listo"] = false
	locked[2]["listo"] = false
	var scr := _make_act_select(VIEW_16_9, false, null, null, true, locked)
	var slot_count := scr.classic_view().char_slot_count()
	var init_id := scr.selected_character_id()
	var init_chosen := scr.chosen_character_id()
	var init_name := scr.classic_view().char_name_node().text
	var sonic_border := scr.classic_view().char_slot_border_color(0)
	var sonic_mod := scr.classic_view().char_slot_sprite(0).modulate
	var sonic_locked_vis := scr.classic_view().char_slot_locked_label(0).visible
	var tails_mod := scr.classic_view().char_slot_sprite(1).modulate
	var tails_locked_vis := scr.classic_view().char_slot_locked_label(1).visible
	var tails_locked_txt := scr.classic_view().char_slot_locked_label(1).text
	var knux_locked_vis := scr.classic_view().char_slot_locked_label(2).visible

	# Abajo señala a TAILS (pendiente): no se elige ni deja abrir el acto.
	scr.handle_input(_key(KEY_DOWN, true))
	var after_e_id := scr.selected_character_id()
	var after_e_chosen := scr.chosen_character_id()
	var after_e_ready := scr.is_selected_character_ready()
	var open_with_tails := scr.handle_input(_key(KEY_ENTER, true))

	# Abajo (mando) pasa a KNUCKLES; arriba vuelve a TAILS; tocar SONIC lo elige.
	scr.handle_input(_joy(JOY_BUTTON_DPAD_DOWN, true))
	var after_r_id := scr.selected_character_id()
	scr.handle_input(_key(KEY_UP, true))
	var after_q_id := scr.selected_character_id()
	scr.handle_input(_click(scr.classic_view().char_slot_rect(0).get_center()))
	var after_touch_sonic := scr.selected_character_id()
	scr.free()
	GameProgress.force_debug_build = true

	# 2. Con dos personajes listos (SONIC y TAILS): elegir TAILS se recuerda al
	# reabrir Act Select y llega a MenuRoutes al abrir el acto.
	var custom_chars := [
		{"id": "sonic", "nombre": "SONIC", "retrato": "res://assets/ui/personajes/sonic.png", "listo": true},
		{"id": "tails", "nombre": "TAILS", "retrato": "res://assets/ui/personajes/tails.png", "listo": true},
		{"id": "knuckles", "nombre": "KNUCKLES", "retrato": "res://assets/ui/personajes/knuckles.png", "listo": false},
	]
	var scr2 := _make_act_select(VIEW_16_9, false, null, null, true, custom_chars)
	scr2.handle_input(_click(scr2.classic_view().char_slot_rect(1).get_center()))
	var picked_tails := scr2.chosen_character_id()
	var mem_after_pick := MenuRoutes.selected_character()
	scr2.free()

	# Reabrir Act Select recuerda TAILS. The Doomsday es solo de Sonic (A296),
	# así que ahí no deja abrir y se baja a Final Fall Act 1.
	var scr3 := _make_act_select(VIEW_16_9, false, null, null, true, custom_chars)
	var reopened_id := scr3.selected_character_id()
	var reopened_chosen := scr3.chosen_character_id()
	var launched: Array = []
	scr3.act_launched.connect(func(scene: String, ch: String) -> void: launched.append([scene, ch]))
	scr3.handle_input(_key(KEY_ENTER, true)) # TAILS: al paso acto
	var accept_tails_dd := scr3.handle_input(_key(KEY_ENTER, true))
	scr3.handle_input(_key(KEY_DOWN, true)) # Final Fall Act 1
	var accept_tails := scr3.handle_input(_key(KEY_ENTER, true))
	scr3.handle_input(_key(KEY_ENTER, true)) # HYPER
	for _t in ActSelectScreen.FADE_OUT_TICKS:
		scr3.step()
	var route_scene := MenuRoutes.launched_act_scene
	var route_char := MenuRoutes.launched_character_id
	scr3.free()

	_restore(st)

	if chars.size() != 3 or real_ready != [true, true, true]:
		return "CharacterCatalog real inválido: %s" % str(chars)
	if slot_count != 3 or init_id != "sonic" or init_chosen != "sonic" or init_name != "SONIC":
		return "estado inicial de personajes inválido: slots=%d id=%s chosen=%s name=%s" % [slot_count, init_id, init_chosen, init_name]
	if not sonic_border.is_equal_approx(UiStyle.gradient_selected()[0]) or not sonic_mod.is_equal_approx(Color(1, 1, 1, 1)) or sonic_locked_vis:
		return "aspecto de SONIC listo inválido: border=%s mod=%s locked=%s" % [str(sonic_border), str(sonic_mod), str(sonic_locked_vis)]
	if tails_mod.r >= 0.2 or not tails_locked_vis or tails_locked_txt != "LOCKED" or not knux_locked_vis:
		return "aspecto de pendientes inválido: mod=%s vis=%s/%s txt='%s'" % [str(tails_mod), str(tails_locked_vis), str(knux_locked_vis), tails_locked_txt]
	if after_e_id != "tails" or after_e_chosen != "sonic" or after_e_ready or open_with_tails:
		return "señalar TAILS pendiente falló: id=%s chosen=%s ready=%s open=%s" % [after_e_id, after_e_chosen, str(after_e_ready), str(open_with_tails)]
	if after_r_id != "knuckles" or after_q_id != "tails" or after_touch_sonic != "sonic":
		return "controles L/R/Q/E/toque fallaron: r=%s q=%s touch=%s" % [after_r_id, after_q_id, after_touch_sonic]
	if picked_tails != "tails" or mem_after_pick != "tails" or reopened_id != "tails" or reopened_chosen != "tails":
		return "no recordó el personaje elegido: pick=%s mem=%s reopen=%s/%s" % [picked_tails, mem_after_pick, reopened_id, reopened_chosen]
	if accept_tails_dd or not accept_tails or route_char != "tails" or route_scene != "res://levels/final_fall/act_1/final_fall_1.tscn" or launched != [[route_scene, "tails"]]:
		return "elección de personaje no llegó al abrir el acto: dd=%s ok=%s scene=%s char=%s sig=%s" % [
			str(accept_tails_dd), str(accept_tails), route_scene, route_char, str(launched)
		]
	return true


func test_tres_vistas_con_y_sin_tactil_sin_solapes() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = true
	var s := UserSettings.active()

	var dev_catalog := [
		{
			"id": "final_fall",
			"nombre": "FINAL FALL",
			"miniatura": "res://assets/ui/zonas/final_fall.png",
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/final_fall/act_1/final_fall_1.tscn", "en_desarrollo": true},
				{"nombre": "ACT 2", "escena": "res://levels/final_fall/act_2/final_fall_2.tscn", "en_desarrollo": true},
			],
		},
	]

	for view: Vector2i in ALL_VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		for cfg in [
			{"tag": "pc_kb", "mobile": false, "pad": false},
			{"tag": "pc_pad", "mobile": false, "pad": true},
			{"tag": "touch", "mobile": true, "pad": false},
		]:
			TouchAvailability.force_mobile = bool(cfg["mobile"])
			TouchAvailability.force_touchscreen = bool(cfg["mobile"])
			TouchAvailability.force_gamepad = bool(cfg["pad"])
			UiInputHints.reset_runtime_state()
			ActSelectScreen.reset_remembered_selection()
			MenuRoutes.reset_character_session()

			# 1. Catálogo real en The Doomsday (SONIC) y luego en Furious Finale (3 actos, KNUCKLES).
			var scr := _make_act_select(view, bool(cfg["mobile"]), s)
			var err := _check_rects(scr.all_visible_rects(), bounds, "a97_dd/%s/%s" % [str(view), str(cfg["tag"])])
			if err == "":
				var touch := bool(cfg["mobile"])
				if not touch:
					scr.handle_input(_key(KEY_ENTER, true)) # al paso acto
				scr.handle_input(_key(KEY_UP, true)) # wrap -> Furious Finale (3 actos)
				if not touch:
					scr.handle_input(_key(KEY_ESCAPE, true)) # al paso personaje
				var next_char := KEY_E if touch else KEY_DOWN
				scr.handle_input(_key(next_char, true)) # TAILS
				scr.handle_input(_key(next_char, true)) # KNUCKLES (nombre más largo)
				err = _check_rects(scr.all_visible_rects(), bounds, "a97_ff_knux/%s/%s" % [str(view), str(cfg["tag"])])
			scr.free()
			if err != "":
				_restore(st)
				return err

			# 2. Zona con etiqueta DEV en debug.
			var scr_dev := _make_act_select(view, bool(cfg["mobile"]), s, dev_catalog, true)
			var err_dev := _check_rects(scr_dev.all_visible_rects(), bounds, "a97_dev/%s/%s" % [str(view), str(cfg["tag"])])
			scr_dev.free()
			if err_dev != "":
				_restore(st)
				return err_dev

	_restore(st)
	return true
