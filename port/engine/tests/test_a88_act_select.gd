extends RefCounted
## Pruebas de A88: catálogo único de actos, pantalla Act Select (debug vs
## publicación), navegación con 3 zonas, apertura real de actos con fundido y
## tarjeta, retorno rápido con F1 solo en debug, toques y las tres vistas.

const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")
const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")

const A97 := preload("res://engine/tests/test_a97_act_select_completo.gd")
const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const TEST_CONFIG := "user://test_a88_settings.cfg"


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
	check_scenes: bool = true
) -> ActSelectScreen:
	var scr: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	scr.setup(size, mobile, settings, catalog, check_scenes)
	A97.skip_section_step(scr)
	return scr


static func _three_zone_catalog() -> Array[Dictionary]:
	var thumb := "res://assets/ui/zonas/final_fall.png"
	return [
		{
			"id": "final_fall",
			"nombre": "FINAL FALL",
			"miniatura": thumb,
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/final_fall/act_1/final_fall_1.tscn"},
				{"nombre": "ACT 2", "escena": "res://levels/final_fall/act_2/final_fall_2.tscn"},
			],
		},
		{
			"id": "peak_panic",
			"nombre": "PEAK PANIC",
			"miniatura": thumb,
			"actos": [
				{"nombre": "ACT 1", "escena": "res://fake/peak_panic_1.tscn"},
			],
		},
		{
			"id": "metro_zone",
			"nombre": "METRO ZONE",
			"miniatura": thumb,
			"actos": [
				{"nombre": "ACT 1", "escena": "res://fake/metro_1.tscn"},
				{"nombre": "ACT 2", "escena": "res://fake/metro_2.tscn"},
			],
		},
	]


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


func test_catalogo_escenas_existen_sin_repetidos_y_filtro() -> Variant:
	var st := _isolate()
	var zones := ActCatalog.available_zones()
	var scenes := ActCatalog.all_act_scenes()
	var first := ActCatalog.first_act_scene()
	var start_game := MenuRoutes.first_level_scene()

	# Comprobar que el filtro omite actos inexistentes y zonas vacías.
	var mixed := [
		{
			"id": "vacia",
			"nombre": "VACIA",
			"miniatura": "",
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/no_existe_1.tscn"},
			],
		},
		{
			"id": "parcial",
			"nombre": "PARCIAL",
			"miniatura": "res://assets/ui/zonas/final_fall.png",
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/final_fall/act_1/final_fall_1.tscn"},
				{"nombre": "ACT 2", "escena": "res://levels/no_existe_2.tscn"},
			],
		},
	]
	var filtered := ActCatalog.available_zones(mixed, true)
	_restore(st)

	if zones.size() != 3:
		return "esperaba 3 zonas en catálogo real, hay %d" % zones.size()
	if str(zones[0]["nombre"]) != "THE DOOMSDAY" or bool(zones[0].get("en_desarrollo", false)):
		return "primera zona inesperada: %s" % str(zones[0])
	if str(zones[1]["nombre"]) != "FINAL FALL" or bool(zones[1].get("en_desarrollo", false)):
		return "segunda zona inesperada: %s" % str(zones[1])
	if str(zones[2]["nombre"]) != "PEAK PANIC" or bool(zones[2].get("en_desarrollo", false)):
		return "tercera zona inesperada: %s" % str(zones[2])
	if scenes.size() != 5:
		return "esperaba 5 actos en catálogo real (1 Doomsday + 2 Final Fall + 2 Peak Panic), hay %d" % scenes.size()
	var seen := {}
	for sc in scenes:
		if not ActCatalog.scene_exists(sc):
			return "la escena del catálogo no existe: %s" % sc
		if seen.has(sc):
			return "escena repetida en el catálogo: %s" % sc
		seen[sc] = true
	if first != "res://levels/the_doomsday/flight/the_doomsday.tscn" or start_game != first:
		return "START GAME debe iniciar en The Doomsday: first=%s start=%s" % [first, start_game]
	if filtered.size() != 1 or str(filtered[0]["id"]) != "parcial" or (filtered[0]["actos"] as Array).size() != 1:
		return "filtro de actos/zonas inexistentes falló: %s" % str(filtered)
	return true


func test_debug_contra_publicacion_cero_uno_y_dos_actos() -> Variant:
	var st := _isolate()

	# 1. Debug con 0 actos terminados: todas las zonas visibles (14), los actos
	# listos jugables y rótulo DEBUG amarillo.
	GameProgress.force_debug_build = true
	GameProgress.force_completed_acts = 0
	var s_dbg := _make_act_select(VIEW_16_9, false)
	s_dbg.handle_input(_key(KEY_ENTER, true)) # paso ACTO
	var dbg_zones := s_dbg.visible_zone_count()
	var dbg_acts := s_dbg.current_zone_acts().size()
	var dbg_playable := s_dbg.is_selected_act_playable()
	var dbg_vis := s_dbg.is_debug_label_visible()
	var dbg_sel := s_dbg.debug_label_node().selected
	var dbg_text := s_dbg.debug_label_node().text
	var dbg_missing := s_dbg.missing_assets.duplicate()
	var dbg_arrows := s_dbg.classic_view().arrows_visible()
	var frame_pos := s_dbg.classic_view().frame_sprite().position
	var thumb_pos := s_dbg.classic_view().thumb_sprite().position
	s_dbg.free()

	# 2. Publicación con 0 actos terminados: las 14 zonas visibles pero bloqueadas, sin DEBUG.
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 0
	var s_rel0 := _make_act_select(VIEW_16_9, false)
	var rel0_zones := s_rel0.visible_zone_count()
	var rel0_playable := s_rel0.is_selected_act_playable()
	var rel0_dbg := s_rel0.is_debug_label_visible()
	s_rel0.handle_input(_key(KEY_ENTER, true)) # paso ACTO
	var rel0_accept := s_rel0.handle_input(_key(KEY_ENTER, true))
	s_rel0.free()

	# 3. Publicación con 1 acto terminado: The Doomsday jugable, Final Fall bloqueada, sin DEBUG.
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 1
	var s_rel1 := _make_act_select(VIEW_16_9, false)
	var rel1_zones := s_rel1.visible_zone_count()
	var rel1_acts := s_rel1.current_zone_acts().size()
	var rel1_name := s_rel1.selected_act_name()
	var rel1_playable0 := s_rel1.is_selected_act_playable()
	s_rel1.handle_input(_key(KEY_ENTER, true)) # paso ACTO
	s_rel1.handle_input(_key(KEY_DOWN, true))
	var rel1_playable1 := s_rel1.is_selected_act_playable()
	var rel1_dbg := s_rel1.is_debug_label_visible()
	s_rel1.free()

	# 4. Publicación con 2 actos terminados: The Doomsday y Final Fall Act 1 jugables; Act 2 bloqueado.
	ActSelectScreen.reset_remembered_selection()
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 2
	var s_rel2 := _make_act_select(VIEW_16_9, false)
	var rel2_zones := s_rel2.visible_zone_count()
	var rel2_acts := s_rel2.current_zone_acts().size()
	var rel2_playable0 := s_rel2.is_selected_act_playable()
	s_rel2.handle_input(_key(KEY_ENTER, true)) # paso ACTO
	s_rel2.handle_input(_key(KEY_RIGHT, true))
	var rel2_playable1 := s_rel2.is_selected_act_playable()
	s_rel2.handle_input(_key(KEY_RIGHT, true))
	var rel2_playable2 := s_rel2.is_selected_act_playable()
	var rel2_dbg := s_rel2.is_debug_label_visible()
	s_rel2.free()

	_restore(st)

	var total_zones := ActCatalog.ZONES.size()
	if not dbg_missing.is_empty():
		return "faltan assets en ActSelectScreen: %s" % str(dbg_missing)
	if dbg_zones != total_zones or dbg_acts != 1 or not dbg_playable:
		return "en debug con 0 actos esperaba %d zonas y 1 acto jugable en THE DOOMSDAY, dio %d/%d playable=%s" % [total_zones, dbg_zones, dbg_acts, str(dbg_playable)]
	if not dbg_vis or not dbg_sel or dbg_text != "DEBUG":
		return "rótulo DEBUG inválido en modo debug: vis=%s sel=%s txt=%s" % [str(dbg_vis), str(dbg_sel), dbg_text]
	if not dbg_arrows:
		return "con %d zonas en debug las flechas deben estar visibles" % total_zones
	if thumb_pos != frame_pos + Vector2(4, 4):
		return "miniatura no está a (+4, +4) del marco: frame=%s thumb=%s" % [str(frame_pos), str(thumb_pos)]
	if rel0_zones != total_zones or rel0_playable or rel0_dbg or rel0_accept:
		return "publicación con 0 actos: zones=%d playable=%s dbg=%s accept=%s" % [rel0_zones, str(rel0_playable), str(rel0_dbg), str(rel0_accept)]
	if rel1_zones != total_zones or rel1_acts != 1 or rel1_name != "START" or not rel1_playable0 or rel1_playable1 or rel1_dbg:
		return "publicación con 1 acto: zones=%d acts=%d name=%s p0=%s p1=%s dbg=%s" % [rel1_zones, rel1_acts, rel1_name, str(rel1_playable0), str(rel1_playable1), str(rel1_dbg)]
	if rel2_zones != total_zones or rel2_acts != 1 or not rel2_playable0 or not rel2_playable1 or rel2_playable2 or rel2_dbg:
		return "publicación con 2 actos: zones=%d acts=%d p0=%s p1=%s p2=%s dbg=%s" % [rel2_zones, rel2_acts, str(rel2_playable0), str(rel2_playable1), str(rel2_playable2), str(rel2_dbg)]
	return true


func test_navegacion_tres_zonas_memoria_y_vuelta() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = true
	var cat := _three_zone_catalog()
	var scr := _make_act_select(VIEW_16_9, false, null, cat, false)
	scr.handle_input(_key(KEY_ENTER, true)) # paso ACTO

	var arrows_on := scr.classic_view().arrows_visible()
	var start_state := [scr.selected_zone_name(), scr.selected_act_name()]
	var ul_vis0 := scr.classic_view().underline_rect().visible
	var act0_sel0 := scr.classic_view().act_nodes()[0].selected
	var act1_sel0 := scr.classic_view().act_nodes()[1].selected

	# Derecha recorre actos y pasa a la siguiente zona al salir del último.
	scr.handle_input(_key(KEY_RIGHT, true))
	var after_r1 := [scr.selected_zone_name(), scr.selected_act_name()]
	var act0_sel1 := scr.classic_view().act_nodes()[0].selected
	var act1_sel1 := scr.classic_view().act_nodes()[1].selected
	var ul_x1 := scr.classic_view().underline_rect().position.x
	var act1_x := scr.classic_view().act_nodes()[1].position.x

	scr.handle_input(_key(KEY_RIGHT, true))
	var after_r2 := [scr.selected_zone_name(), scr.selected_act_name()]

	scr.handle_input(_key(KEY_RIGHT, true))
	var after_r3 := [scr.selected_zone_name(), scr.selected_act_name()]

	scr.handle_input(_key(KEY_RIGHT, true))
	scr.handle_input(_key(KEY_RIGHT, true))
	var after_wrap_r := [scr.selected_zone_name(), scr.selected_act_name()]

	# Izquierda desde el primer acto de la primera zona vuelve al último acto de la última zona.
	scr.handle_input(_key(KEY_LEFT, true))
	var after_wrap_l := [scr.selected_zone_name(), scr.selected_act_name()]

	# Arriba y abajo cambian de zona y ajustan el índice de acto si la zona tiene menos actos.
	scr.handle_input(_key(KEY_UP, true))
	var after_up := [scr.selected_zone_name(), scr.selected_act_name()]
	scr.handle_input(_key(KEY_DOWN, true))
	var after_down := [scr.selected_zone_name(), scr.selected_act_name()]

	# Volver con Esc (una vez al personaje, otra al menú) regresa al menú principal
	# en la fila ACT SELECT.
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	scr.handle_input(_key(KEY_ESCAPE, true))
	scr.handle_input(_key(KEY_ESCAPE, true))
	scr.handle_input(_key(KEY_ESCAPE, true)) # De la sección al menú (A618).
	var remembered_before_reopen := ActSelectScreen.remembered_scene()
	scr.free()

	# El menú principal abre seleccionado en ACT SELECT.
	var mm: MainMenuScreen = MAIN_MENU_SCENE.instantiate()
	mm.auto_step = false
	mm.auto_change_scene = false
	mm.auto_quit = false
	mm.setup(VIEW_16_9, false)
	var mm_row := mm.selected_row_id()
	mm.free()

	# Reabrir Act Select recuerda el último acto elegido mientras el juego esté abierto.
	var scr2 := _make_act_select(VIEW_16_9, false, null, cat, false)
	var reopened := [scr2.selected_zone_name(), scr2.selected_act_name(), scr2.selected_act_scene()]
	scr2.free()

	_restore(st)

	if not arrows_on:
		return "con 3 zonas las flechas deben estar visibles"
	if start_state != ["FINAL FALL", "ACT 1"] or not ul_vis0 or not act0_sel0 or act1_sel0:
		return "estado inicial inválido: %s ul=%s sel=%s/%s" % [str(start_state), str(ul_vis0), str(act0_sel0), str(act1_sel0)]
	if after_r1 != ["FINAL FALL", "ACT 2"] or act0_sel1 or not act1_sel1 or absf(ul_x1 - act1_x) > 0.5:
		return "derecha a ACT 2 falló: %s ul_x=%s act1_x=%s" % [str(after_r1), str(ul_x1), str(act1_x)]
	if after_r2 != ["PEAK PANIC", "ACT 1"]:
		return "pasar del último acto a zona 2 falló: %s" % str(after_r2)
	if after_r3 != ["METRO ZONE", "ACT 1"]:
		return "pasar de zona 2 a zona 3 falló: %s" % str(after_r3)
	if after_wrap_r != ["FINAL FALL", "ACT 1"]:
		return "wrap derecha a zona 1 falló: %s" % str(after_wrap_r)
	if after_wrap_l != ["METRO ZONE", "ACT 2"]:
		return "wrap izquierda a última zona/acto falló: %s" % str(after_wrap_l)
	if after_up != ["PEAK PANIC", "ACT 1"] or after_down != ["METRO ZONE", "ACT 1"]:
		return "arriba/abajo falló: up=%s down=%s" % [str(after_up), str(after_down)]
	if requested != [MenuRoutes.MAIN_MENU_SCENE] or mm_row != MainMenuScreen.ROW_ID_ACT_SELECT:
		return "vuelta al menú principal falló: req=%s mm_row=%s" % [str(requested), mm_row]
	if remembered_before_reopen != "res://fake/metro_1.tscn" or reopened != ["METRO ZONE", "ACT 1", "res://fake/metro_1.tscn"]:
		return "no recordó el último acto elegido: mem=%s reopened=%s" % [remembered_before_reopen, str(reopened)]
	return true


func test_abrir_cada_acto_real_con_fundido_y_tarjeta() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = true
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		_restore(st)
		return "sin SceneTree"

	var expected_scenes := ActCatalog.all_act_scenes()
	for idx in expected_scenes.size():
		ActSelectScreen.reset_remembered_selection()
		var scr := _make_act_select(VIEW_16_9, false)
		scr.handle_input(_key(KEY_ENTER, true)) # paso ACTO
		for _step in idx:
			scr.handle_input(_key(KEY_RIGHT, true))

		var requested: Array[String] = []
		scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
		var accepted := scr.handle_input(_key(KEY_ENTER, true))
		scr.handle_input(_key(KEY_ENTER, true)) # HYPER
		var phase_after := scr.phase
		# Durante el fundido ignora más entradas.
		var ignored_in_fade := not scr.handle_input(_key(KEY_ESCAPE, true))
		for _t in ActSelectScreen.FADE_OUT_TICKS:
			scr.step()
		var alpha_end := scr.fade_rect().color.a
		scr.step()
		var req_after_extra := requested.size()
		scr.free()

		if not accepted or phase_after != ActSelectScreen.Phase.FADE_OUT or not ignored_in_fade:
			_restore(st)
			return "acto %d: fundido no arrancó bien" % idx
		if requested != [expected_scenes[idx]] or absf(alpha_end - 1.0) > 0.001 or req_after_extra != 1:
			_restore(st)
			return "acto %d: req=%s alpha=%s extra=%d" % [idx, str(requested), str(alpha_end), req_after_extra]

		# Instanciar la escena real del acto y comprobar que carga y monta su tarjeta.
		var packed := load(expected_scenes[idx]) as PackedScene
		if packed == null:
			_restore(st)
			return "no se pudo cargar PackedScene: %s" % expected_scenes[idx]
		var sc: Node2D = packed.instantiate()
		tree.root.add_child(sc)
		if not sc.is_node_ready():
			sc._ready()
		var loaded_ok: bool = sc.level != null and sc.level.loaded and sc.player != null
		var has_card: bool = sc.act_card != null
		tree.root.remove_child(sc)
		sc.free()
		if not loaded_ok or not has_card:
			_restore(st)
			return "acto %d (%s) no cargó con tarjeta: loaded=%s card=%s" % [idx, expected_scenes[idx], str(loaded_ok), str(has_card)]

	_restore(st)
	return true


func test_f1_solo_en_debug_y_en_nivel_abierto_desde_menu() -> Variant:
	var st := _isolate()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		_restore(st)
		return "sin SceneTree"

	# 1. En publicación: no se arma y F1 no actúa.
	GameProgress.force_debug_build = false
	var rel_inst := DebugLevelReturn.arm_for_level(tree)

	# 2. En debug, sin abrir desde menú (simulación/replay): no está armado.
	GameProgress.force_debug_build = true
	var unarm_inst := DebugLevelReturn.active_instance()

	# 3. En debug, armado al abrir un nivel desde el menú: F1 regresa a Act Select una vez.
	var dbg_inst := DebugLevelReturn.arm_for_level(tree)
	var has_dbg := dbg_inst != null
	var returned: Array[String] = []
	if dbg_inst != null:
		dbg_inst.auto_change_scene = false
		dbg_inst.return_requested.connect(func(p: String) -> void: returned.append(p))
	var other_key := dbg_inst.handle_input(_key(KEY_SPACE, true)) if dbg_inst != null else true
	var f1_first := dbg_inst.handle_input(_key(KEY_F1, true)) if dbg_inst != null else false
	var f1_second := dbg_inst.handle_input(_key(KEY_F1, true)) if dbg_inst != null else true

	# 4. Si se rearma pero se desactiva debug antes de pulsar F1, no actúa.
	DebugLevelReturn.arm_for_level(tree)
	GameProgress.force_debug_build = false
	var f1_in_release := dbg_inst.handle_input(_key(KEY_F1, true)) if dbg_inst != null else true

	_restore(st)

	if rel_inst != null:
		return "DebugLevelReturn no debe armarse en publicación"
	if unarm_inst != null:
		return "DebugLevelReturn no debe existir si no se abrió desde menú"
	if not has_dbg or other_key or not f1_first or f1_second:
		return "F1 en debug falló: other=%s first=%s second=%s" % [str(other_key), str(f1_first), str(f1_second)]
	if returned != [MenuRoutes.ACT_SELECT_SCENE]:
		return "F1 no pidió Act Select: %s" % str(returned)
	if f1_in_release:
		return "F1 actuó con force_debug_build=false"
	return true


func test_toques_en_actos_flechas_y_controles_tactiles() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = true
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	var cat := _three_zone_catalog()
	var scr := _make_act_select(VIEW_16_9, true, null, cat, false)

	# Tocar ACT 2 lo elige y parpadea; el fundido espera al parpadeo, que aquí se
	# cancela para seguir en la pantalla.
	var view := scr.touch_view()
	var act2_center := view.act_plate(1).hit_rect().get_center()
	var hit_act2 := scr.handle_input(_touch(act2_center, true, 0, 0))
	scr.handle_input(_touch(act2_center, false, 0, 0))
	var after_act2 := [scr.selected_zone_name(), scr.selected_act_name(), scr.phase]
	view.cancel_gesture()

	# Tocar medallón vecino cambia a zona 2; volver a la 1.
	var r_medal := view.zone_medal(1).position
	var hit_right := scr.handle_input(_touch(r_medal, true, 0, 0))
	scr.handle_input(_touch(r_medal, false, 0, 0))
	view.advance(1.0)
	var after_right := scr.selected_zone_name()
	var l_medal := view.zone_medal(0).position
	var hit_left := scr.handle_input(_touch(l_medal, true, 0, 0))
	scr.handle_input(_touch(l_medal, false, 0, 0))
	view.advance(1.0)
	var after_left := scr.selected_zone_name()

	# Botón BACK táctil vuelve al menú principal.
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	var back_center := view.back_button().position
	scr.handle_input(_touch(back_center, true, 1, 0))
	scr.handle_input(_touch(back_center, false, 1, 0))
	view.advance(1.0)
	var req_back := requested.duplicate()

	# Tras volver de una zona de 1 acto, el índice está en 0 (ACT 1); tocar ACT 1
	# (o el medallón central) pregunta la forma y luego inicia el fundido.
	var act1_center := view.act_plate(0).hit_rect().get_center()
	scr.handle_input(_touch(act1_center, true, 2, 0))
	scr.handle_input(_touch(act1_center, false, 2, 0))
	view.advance(1.0)
	var answer := scr.form_question().touch_window().hit_rect(true).get_center()
	scr.handle_input(_touch(answer, true, 3, 0))
	scr.handle_input(_touch(answer, false, 3, 0))
	scr.form_question().advance(1.0)
	var phase_ok := scr.phase
	scr.free()

	_restore(st)

	if not hit_act2 or after_act2 != ["FINAL FALL", "ACT 2", ActSelectScreen.Phase.SELECT]:
		return "tocar ACT 2 falló: hit=%s state=%s" % [str(hit_act2), str(after_act2)]
	if not hit_right or after_right != "PEAK PANIC" or not hit_left or after_left != "FINAL FALL":
		return "tocar medallones falló: r=%s(%s) l=%s(%s)" % [str(hit_right), after_right, str(hit_left), after_left]
	if req_back != [MenuRoutes.MAIN_MENU_SCENE]:
		return "botón BACK táctil falló: %s" % str(req_back)
	if phase_ok != ActSelectScreen.Phase.FADE_OUT:
		return "tocar una placa no inició fundido: phase=%d" % phase_ok
	return true


func test_tres_vistas_con_y_sin_controles_sin_solapes() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = true
	var s := UserSettings.active()
	var cat3 := _three_zone_catalog()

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

			# 1. Catálogo real (1 zona, sin flechas).
			var scr1 := _make_act_select(view, bool(cfg["mobile"]), s)
			var err1 := _check_rects(scr1.all_visible_rects(), bounds, "act_select_1z/%s/%s" % [str(view), str(cfg["tag"])])
			scr1.free()
			if err1 != "":
				_restore(st)
				return err1

			# 2. Catálogo de 3 zonas (con flechas visibles).
			var scr3 := _make_act_select(view, bool(cfg["mobile"]), s, cat3, false)
			var err3 := _check_rects(scr3.all_visible_rects(), bounds, "act_select_3z/%s/%s" % [str(view), str(cfg["tag"])])
			scr3.free()
			if err3 != "":
				_restore(st)
				return err3

	_restore(st)
	return true
