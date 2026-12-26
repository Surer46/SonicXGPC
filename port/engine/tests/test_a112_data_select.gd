extends RefCounted
## Pruebas de A112: pantalla Data Select.
##
## Usa SaveStore con save_path temporal para no tocar las partidas reales del
## usuario. Verifica las 10 columnas, desplazamiento suave determinista,
## contorno único de selección, personajes bloqueados, borrado con NO/YES,
## NO SAVE en memoria, CLEAR, táctil/deslizamiento y rutas START GAME / CONTINUE.

const DATA_SELECT_SCENE := preload("res://menus/data_select/data_select_screen.tscn")
const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")
const TEST_SAVE_PATH := "user://test_a112_saves.json"
const TEST_CONFIG_PATH := "user://test_a112_settings.cfg"

const VIEW_16_10 := Vector2i(384, 240)
const VIEW_16_9 := Vector2i(427, 240)
const VIEW_4_3 := Vector2i(320, 224)


static func _isolate() -> Dictionary:
	var prev_save := SaveStore.save_path
	var prev_cfg := ScreenMode.config_path
	SaveStore.save_path = TEST_SAVE_PATH
	ScreenMode.config_path = TEST_CONFIG_PATH
	DirAccess.remove_absolute(TEST_SAVE_PATH)
	DirAccess.remove_absolute(TEST_CONFIG_PATH)
	SaveStore.load_saves()
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"save_path": prev_save, "config_path": prev_cfg}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_SAVE_PATH)
	DirAccess.remove_absolute(TEST_CONFIG_PATH)
	SaveStore.save_path = str(state["save_path"])
	SaveStore.load_saves()
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _key(keycode: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = pressed
	ev.echo = false
	return ev


static func _mouse_btn(pos: Vector2, pressed := true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _mouse_move(pos: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	return ev


## Catálogo con Tails y Knuckles sin listo, para probar el bloqueo (en el real
## ya están los tres, A312).
static func _locked_characters() -> Array:
	var out: Array = CharacterCatalog.CHARACTERS.duplicate(true)
	out[1]["listo"] = false
	out[2]["listo"] = false
	return out


static func _make_screen(view: Vector2i = VIEW_16_10, mobile: Variant = false,
		characters: Variant = null) -> DataSelectScreen:
	var ds: DataSelectScreen = DATA_SELECT_SCENE.instantiate()
	ds.auto_step = false
	ds.auto_change_scene = false
	ds.setup(view, mobile, null, -1, characters)
	return ds


static func _seed_slots() -> void:
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({
		"zone_id": "final_fall",
		"act_index": 1,
		"lives": 5,
		"score": 12000,
		"emeralds": [true, true, false, true, true, false, false],
		"special_rings_used": {"final_fall_1": [0]},
		"game_complete": false,
	})
	SaveStore.new_game(2, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({
		"zone_id": "final_fall",
		"act_index": 0,
		"lives": 9,
		"score": 95000,
		"emeralds": [true, true, true, true, true, true, true],
		"special_rings_used": {"final_fall_1": [1, 2]},
		"game_complete": true,
	})
	# Dejar last_slot en 2.
	SaveStore.start_session(2)


func test_navegacion_10_columnas_scroll_y_contorno_unico() -> Variant:
	var st := _isolate()
	_seed_slots()

	var ds := _make_screen(VIEW_16_10, false)
	var missing := ds.missing_assets.duplicate()
	var init_col := ds.selected_column
	var init_cam := ds.classic_view().camera_x_px()

	# Verificar que el rectángulo de selección aparte es único, distinto del marco de la ranura.
	var sel_node: Node2D = ds.classic_view().selection_frame_node()
	var sel_local: Rect2 = ds.classic_view().selection_frame_local_rect()
	var sel_screen: Rect2 = ds.classic_view().selection_frame_rect()
	var sel_border_col: Color = ds.classic_view().selection_frame_color()
	var slot1_badge: String = ds.classic_view().card_node(1).badge_label_text()
	var slot1_lives: String = ds.classic_view().card_node(1).lives_label_text()
	var slot2_badge: String = ds.classic_view().card_node(2).badge_label_text()
	var sel_frame_count := 0
	for ch in ds.classic_view().get_children():
		if ch.name == "SelectionFrame":
			sel_frame_count += 1
	var sel_above_row := sel_node != null and sel_node.get_index() > ds.classic_view().get_node("CarouselRow").get_index()
	var slot2_sig_sel: Dictionary = ds.classic_view().card_node(2).frame_signature()
	var slot1_sig_idle: Dictionary = ds.classic_view().card_node(1).frame_signature()

	# Ir hasta NO SAVE (0) y comprobar que no baja de 0.
	for _i in 4:
		ds.handle_input(_key(KEY_LEFT, true))
	var min_col := ds.selected_column
	var slot2_sig_idle: Dictionary = ds.classic_view().card_node(2).frame_signature()

	# Desplazamiento suave determinista: en 1 tick no ha saltado de golpe.
	var cam_before_step := ds.classic_view().camera_x_px()
	ds.step()
	var cam_after_1 := ds.classic_view().camera_x_px()
	for _i in 80:
		ds.step()
	var cam_settled_0 := ds.classic_view().camera_x_px()

	# Recorrer hasta DELETE (9), comprobar límites y que el rectángulo mide igual en las 10 columnas.
	var visited: Array[int] = [ds.selected_column]
	var sel_rects_ok := (ds.classic_view().selection_frame_rect() == sel_screen)
	for _i in 12:
		ds.handle_input(_key(KEY_RIGHT, true))
		if ds.classic_view().selection_frame_rect() != sel_screen:
			sel_rects_ok = false
		if visited.back() != ds.selected_column:
			visited.append(ds.selected_column)
	var max_col := ds.selected_column

	# Verificar volver atrás pide MAIN_MENU_SCENE y enfoca START GAME.
	var requested: Array[String] = []
	ds.scene_requested.connect(func(p: String) -> void: requested.append(p))
	ds.handle_input(_key(KEY_ESCAPE, true))
	var ret_row := MenuRoutes.consume_main_menu_row()
	ds.free()
	_restore(st)

	if not missing.is_empty():
		return "faltan assets en Data Select: %s" % str(missing)
	if init_col != 2:
		return "debe preseleccionar last_slot=2, dio %d" % init_col
	if not is_equal_approx(init_cam, float(2 * DataSelectClassicView.COLUMN_PITCH)):
		return "cámara inicial no centrada en ranura 2: %s" % str(init_cam)
	if sel_frame_count != 1 or not sel_above_row:
		return "debe haber un único SelectionFrame encima de CarouselRow: count=%d above=%s" % [sel_frame_count, str(sel_above_row)]
	if sel_local != Rect2(4, -3, 104, 177):
		return "el rectángulo de selección debe ser Rect(4,-3,104,177), dio %s" % str(sel_local)
	if not sel_rects_ok:
		return "el rectángulo de selección cambió de tamaño o posición entre columnas"
	if slot2_sig_sel != slot2_sig_idle or slot1_sig_idle != slot2_sig_idle:
		return "el marco propio de la ranura cambió al seleccionarla: sel=%s idle=%s" % [str(slot2_sig_sel), str(slot2_sig_idle)]
	if not sel_border_col.r > 0.9 or not sel_border_col.g > 0.7 or sel_border_col.b > 0.1:
		return "el rectángulo de selección debe ser dorado: %s" % str(sel_border_col)
	if slot1_badge != "ACT 1" or slot1_lives != "1UP 05" or slot2_badge != "CLEAR":
		return "etiquetas inesperadas: s1_badge='%s' s1_lives='%s' s2_badge='%s'" % [slot1_badge, slot1_lives, slot2_badge]
	if min_col != 0 or max_col != 9:
		return "límites de columnas inválidos: min=%d max=%d" % [min_col, max_col]
	if visited != [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]:
		return "no recorrió las 10 columnas en orden: %s" % str(visited)
	if not (cam_after_1 < cam_before_step and cam_after_1 > 0.0):
		return "scroll debe ser suave: antes=%s tick1=%s" % [str(cam_before_step), str(cam_after_1)]
	if not is_equal_approx(cam_settled_0, 0.0):
		return "scroll no llegó a columna 0: %s" % str(cam_settled_0)
	if requested != [MenuRoutes.MAIN_MENU_SCENE] or ret_row != MainMenuScreen.ROW_ID_START:
		return "Atrás falló: req=%s row=%s" % [str(requested), ret_row]
	return true


func test_personajes_bloqueados_y_partida_nueva() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = false
	var ds := _make_screen(VIEW_16_10, false, _locked_characters())
	var launched: Array = []
	var requested: Array[String] = []
	ds.session_launched.connect(func(slot: int, scene: String, ch: String) -> void:
		launched.append({"slot": slot, "scene": scene, "char": ch})
	)
	ds.scene_requested.connect(func(p: String) -> void: requested.append(p))

	# En ranura 1 vacía: Sonic (listo) -> bajar a Tails (bloqueado).
	var char_0 := str(ds.selected_character_for_column(1).get("id", ""))
	ds.handle_input(_key(KEY_DOWN, true))
	var char_1 := str(ds.selected_character_for_column(1).get("id", ""))
	var ready_1 := bool(ds.selected_character_for_column(1).get("listo", true))
	var started_locked := ds.handle_input(_key(KEY_ENTER, true))
	var phase_after_locked := ds.phase

	# Bajar a Knuckles (bloqueado) y verificar también bloqueo.
	ds.handle_input(_key(KEY_DOWN, true))
	var char_2 := str(ds.selected_character_for_column(1).get("id", ""))
	var started_knux := ds.handle_input(_key(KEY_ENTER, true))

	# Vuelta circular a Sonic (listo) y confirmar partida nueva en ranura 1.
	ds.handle_input(_key(KEY_DOWN, true))
	var char_wrap := str(ds.selected_character_for_column(1).get("id", ""))
	ds.handle_input(_key(KEY_ENTER, true))
	var phase_asking := ds.phase
	ds.handle_input(_key(KEY_RIGHT, true)) # HYPER -> SUPER
	ds.handle_input(_key(KEY_ENTER, true))
	var phase_fading := ds.phase
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds.step()

	var slot1 := SaveStore.get_slot(1)
	var expected_scene := SaveStore.start_scene(1)
	ds.free()
	_restore(st)

	if char_0 != "sonic" or char_1 != "tails" or char_2 != "knuckles" or char_wrap != "sonic":
		return "ciclo de personajes inválido: %s -> %s -> %s -> %s" % [char_0, char_1, char_2, char_wrap]
	if ready_1 or started_locked or started_knux or phase_after_locked != DataSelectScreen.Phase.BROWSE:
		return "personaje bloqueado permitió iniciar partida: ready=%s sl=%s sk=%s phase=%d" % [
			str(ready_1), str(started_locked), str(started_knux), phase_after_locked
		]
	if phase_asking != DataSelectScreen.Phase.FORM_SELECT or slot1.get("form") != "super":
		return "no preguntó la forma o no la guardó: fase=%d %s" % [phase_asking, str(slot1)]
	if phase_fading != DataSelectScreen.Phase.FADE_OUT:
		return "no inició fundido tras elegir Sonic"
	if not bool(slot1.get("occupied", false)) or str(slot1.get("character_id", "")) != "sonic":
		return "no guardó ranura 1 con Sonic: %s" % str(slot1)
	if requested != [expected_scene] or launched.size() != 1:
		return "escena pedida incorrecta: req=%s exp=%s launched=%s" % [str(requested), expected_scene, str(launched)]
	return true


func test_no_save_no_escribe_en_disco() -> Variant:
	var st := _isolate()
	var exists_before := FileAccess.file_exists(TEST_SAVE_PATH)
	GameProgress.force_debug_build = false

	var ds := _make_screen(VIEW_16_10, false, _locked_characters())
	var requested: Array[String] = []
	var launched_slots: Array[int] = []
	ds.scene_requested.connect(func(p: String) -> void: requested.append(p))
	ds.session_launched.connect(func(slot: int, _scene: String, _ch: String) -> void: launched_slots.append(slot))

	# Ir a NO SAVE (columna 0).
	ds.handle_input(_key(KEY_LEFT, true))
	var col_no_save := ds.selected_column

	# Bloquear personaje no listo también en NO SAVE.
	ds.handle_input(_key(KEY_DOWN, true))
	var blocked_ok := not ds.handle_input(_key(KEY_ENTER, true))
	ds.handle_input(_key(KEY_UP, true))

	# Iniciar con Sonic en NO SAVE.
	ds.handle_input(_key(KEY_ENTER, true))
	ds.handle_input(_key(KEY_ENTER, true)) # HYPER
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds.step()

	var exists_after := FileAccess.file_exists(TEST_SAVE_PATH)
	var active_after := SaveStore.active_slot
	var expected := SaveStore.start_scene(SaveStore.NO_SAVE)
	ds.free()
	_restore(st)

	if exists_before or exists_after:
		return "NO SAVE escribió en disco: antes=%s después=%s" % [str(exists_before), str(exists_after)]
	if col_no_save != 0 or not blocked_ok:
		return "NO SAVE inválido: col=%d blocked_ok=%s" % [col_no_save, str(blocked_ok)]
	if active_after != SaveStore.NO_SAVE or launched_slots != [SaveStore.NO_SAVE] or requested != [expected]:
		return "sesión NO SAVE incorrecta: active=%d slots=%s req=%s exp=%s" % [
			active_after, str(launched_slots), str(requested), expected
		]
	return true


func test_selector_zona_recordado_y_clear_todas_las_zonas() -> Variant:
	var st := _isolate()
	_seed_slots()

	var ds := _make_screen(VIEW_16_10, false)
	# Ranura 2 tiene game_complete=true -> permite bajar por todas las zonas.
	var start_z2 := ds.selected_zone_index_for_slot(2)
	ds.handle_input(_key(KEY_DOWN, true))
	ds.handle_input(_key(KEY_DOWN, true))
	var after_down_z2 := ds.selected_zone_index_for_slot(2)
	var z2_card_name: String = ds.classic_view().card_node(2).zone_name_text()

	# Navegar a ranura 1 y volver a ranura 2: debe recordar la zona seleccionada (corrige #131-#133).
	ds.handle_input(_key(KEY_LEFT, true))
	var max_z1 := ds.selected_zone_index_for_slot(1)
	ds.handle_input(_key(KEY_DOWN, true)) # ranura 1 no debe superar max_zone_index=1 (final_fall)
	var clamped_z1 := ds.selected_zone_index_for_slot(1)
	ds.handle_input(_key(KEY_RIGHT, true))
	var remembered_z2 := ds.selected_zone_index_for_slot(2)

	# Elegir zona en ranura 1 (The Doomsday = 0) y lanzar.
	ds.handle_input(_key(KEY_LEFT, true))
	ds.handle_input(_key(KEY_UP, true)) # final_fall -> the_doomsday
	var chosen_z1 := ds.selected_zone_index_for_slot(1)
	var requested: Array[String] = []
	ds.scene_requested.connect(func(p: String) -> void: requested.append(p))
	ds.handle_input(_key(KEY_ENTER, true))
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds.step()
	var s1_after := SaveStore.get_slot(1)
	ds.free()
	_restore(st)

	if start_z2 != 1 or after_down_z2 != 3:
		return "CLEAR no permitió recorrer todas las zonas: start=%d after=%d" % [start_z2, after_down_z2]
	if z2_card_name != str(ActCatalog.ZONES[3]["nombre"]):
		return "nombre de zona CLEAR inesperado: %s" % z2_card_name
	if max_z1 != 1 or clamped_z1 != 1:
		return "ranura normal superó max_zone_index: %d -> %d" % [max_z1, clamped_z1]
	if remembered_z2 != 3:
		return "no recordó la zona elegida en ranura 2: %d" % remembered_z2
	if chosen_z1 != 0 or requested != ["res://levels/the_doomsday/flight/the_doomsday.tscn"]:
		return "lanzar zona elegida falló: z=%d req=%s" % [chosen_z1, str(requested)]
	if int(s1_after.get("max_zone_index", 0)) != 1:
		return "rejugar zona anterior no debe bajar max_zone_index: %s" % str(s1_after)
	return true


func test_borrado_bloquea_no_save_y_vacias_no_y_yes() -> Variant:
	var st := _isolate()
	_seed_slots()

	var ds := _make_screen(VIEW_16_10, false)
	# Ir a DELETE (columna 9) y activar modo borrado.
	for _i in 7:
		ds.handle_input(_key(KEY_RIGHT, true))
	ds.handle_input(_key(KEY_ENTER, true))
	var phase_del := ds.phase

	# Intentar ir más allá de ranura 1 hacia NO SAVE: bloqueado.
	for _i in 5:
		ds.handle_input(_key(KEY_LEFT, true))
	var clamped_left := ds.selected_column

	# Intentar borrar ranura 3 vacía: no abre diálogo.
	ds.handle_input(_key(KEY_RIGHT, true)) # 2
	ds.handle_input(_key(KEY_RIGHT, true)) # 3 (vacía)
	var empty_confirm := ds.handle_input(_key(KEY_ENTER, true))
	var phase_after_empty := ds.phase

	# Ir a ranura 2 (CLEAR, ocupada) y abrir confirmación: foco inicial en NO (0).
	ds.handle_input(_key(KEY_LEFT, true)) # 2
	var border_red: Color = ds.classic_view().selection_frame_color()
	ds.handle_input(_key(KEY_ENTER, true))
	var phase_confirm := ds.phase
	var init_choice := ds.confirm_choice

	# Pulsar ENTER con foco en NO: cancela y NO borra.
	ds.handle_input(_key(KEY_ENTER, true))
	var s2_after_no := SaveStore.get_slot(2)

	# Abrir de nuevo, mover a YES (1) y confirmar: borra atómicamente incluyendo game_complete y special_rings_used.
	ds.handle_input(_key(KEY_ENTER, true))
	ds.handle_input(_key(KEY_RIGHT, true))
	var yes_choice := ds.confirm_choice
	ds.handle_input(_key(KEY_ENTER, true))
	var s2_after_yes := SaveStore.get_slot(2)

	# Salir de DELETE MODE con ESC.
	ds.handle_input(_key(KEY_ESCAPE, true))
	var phase_after_esc := ds.phase
	var col_after_esc := ds.selected_column
	ds.free()
	_restore(st)

	if phase_del != DataSelectScreen.Phase.DELETE_SELECT:
		return "no activó DELETE MODE"
	if clamped_left != 1:
		return "DELETE MODE permitió llegar a columna %d (NO SAVE)" % clamped_left
	if empty_confirm or phase_after_empty != DataSelectScreen.Phase.DELETE_SELECT:
		return "permitió abrir borrado sobre ranura vacía"
	if not (border_red.r > 0.8 and border_red.g < 0.3):
		return "el rectángulo de selección en DELETE MODE debe ser rojo: %s" % str(border_red)
	if phase_confirm != DataSelectScreen.Phase.DELETE_CONFIRM or init_choice != 0:
		return "confirmación debe abrir con foco en NO: phase=%d choice=%d" % [phase_confirm, init_choice]
	if not bool(s2_after_no.get("occupied", false)):
		return "elegir NO borró la ranura"
	if yes_choice != 1 or bool(s2_after_yes.get("occupied", true)):
		return "elegir YES no borró la ranura: choice=%d slot=%s" % [yes_choice, str(s2_after_yes)]
	if bool(s2_after_yes.get("game_complete", true)) or not (s2_after_yes.get("special_rings_used", {}) as Dictionary).is_empty():
		return "borrado dejó game_complete o special_rings_used: %s" % str(s2_after_yes)
	if phase_after_esc != DataSelectScreen.Phase.BROWSE or col_after_esc != DataSelectScreen.COL_DELETE:
		return "ESC no salió limpiamente de DELETE MODE: phase=%d col=%d" % [phase_after_esc, col_after_esc]
	return true


func test_start_game_y_continue_en_menu_principal() -> Variant:
	var st := _isolate()

	# 1. Sin partida: CONTINUE oculto, START GAME abre Data Select.
	var mm_empty: MainMenuScreen = MAIN_MENU_SCENE.instantiate()
	mm_empty.auto_step = false
	mm_empty.auto_change_scene = false
	mm_empty.auto_quit = false
	mm_empty.setup(VIEW_16_9, false)
	var rows_empty := mm_empty.visible_row_ids()
	var req_empty: Array[String] = []
	mm_empty.scene_requested.connect(func(p: String) -> void: req_empty.append(p))
	mm_empty.handle_input(_key(KEY_ENTER, true)) # START GAME
	mm_empty.free()

	# 2. Con partidas: CONTINUE visible y entra directo a la última ranura jugada.
	_seed_slots()
	var mm_saved: MainMenuScreen = MAIN_MENU_SCENE.instantiate()
	mm_saved.auto_step = false
	mm_saved.auto_change_scene = false
	mm_saved.auto_quit = false
	mm_saved.setup(VIEW_16_9, false)
	var rows_saved := mm_saved.visible_row_ids()
	var req_saved: Array[String] = []
	mm_saved.scene_requested.connect(func(p: String) -> void: req_saved.append(p))
	mm_saved.handle_input(_key(KEY_ENTER, true)) # CONTINUE
	var active_slot := SaveStore.active_slot
	var expected_continue := SaveStore.start_scene(2)
	mm_saved.free()
	_restore(st)

	if rows_empty.has(MainMenuScreen.ROW_ID_CONTINUE):
		return "CONTINUE no debe verse sin partidas: %s" % str(rows_empty)
	if req_empty != [MenuRoutes.DATA_SELECT_SCENE]:
		return "START GAME debe abrir DATA_SELECT_SCENE: %s" % str(req_empty)
	if not rows_saved.has(MainMenuScreen.ROW_ID_CONTINUE):
		return "CONTINUE debe verse cuando hay partida: %s" % str(rows_saved)
	if active_slot != 2 or req_saved != [expected_continue]:
		return "CONTINUE no entró a la última ranura: active=%d req=%s exp=%s" % [
			active_slot, str(req_saved), expected_continue
		]
	return true


## La fila clásica con el ratón; la vista táctil se prueba en A214.
func test_raton_deslizar_toque_flechas_casillas_y_confirm() -> Variant:
	var st := _isolate()
	_seed_slots()

	var ds := _make_screen(VIEW_16_10, false)
	# Empieza en columna 2. Tocar ranura lateral 1 la centra sin lanzar.
	var r1 := ds.classic_view().card_screen_rect(1)
	ds.handle_input(_mouse_btn(r1.get_center(), true))
	ds.handle_input(_mouse_btn(r1.get_center(), false))
	var after_side_tap := ds.selected_column
	var phase_after_side := ds.phase
	ds.classic_view().snap_camera()

	# Deslizar hacia la izquierda (mueve la cámara a la derecha hacia columna 3).
	var start_pt := Vector2(200, 120)
	var end_pt := Vector2(200 - DataSelectClassicView.COLUMN_PITCH * 2, 120)
	ds.handle_input(_mouse_btn(start_pt, true))
	ds.handle_input(_mouse_move(end_pt))
	ds.handle_input(_mouse_btn(end_pt, false))
	var after_swipe := ds.selected_column
	ds.classic_view().snap_camera()

	# Tocar flecha lateral derecha -> columna 4.
	var r_arrow: Rect2 = ds.classic_view().chrome_node().right_arrow_hit_rect()
	ds.handle_input(_mouse_btn(r_arrow.get_center(), true))
	var after_arrow := ds.selected_column

	# Tocar la casilla 9 (DELETE) del indicador inferior.
	var bar: Rect2 = ds.classic_view().chrome_node().indicator_bar_rect()
	var col9_pt := Vector2(bar.end.x - 7, bar.get_center().y)
	ds.handle_input(_mouse_btn(col9_pt, true))
	var after_ind := ds.selected_column
	ds.classic_view().snap_camera()

	# Tocar la tarjeta centrada (DELETE) activa modo borrado.
	var r9 := ds.classic_view().card_screen_rect(9)
	ds.handle_input(_mouse_btn(r9.get_center(), true))
	ds.handle_input(_mouse_btn(r9.get_center(), false))
	var del_phase := ds.phase
	ds.classic_view().snap_camera()

	# Tocar ranura 2 ocupada abre diálogo de confirmación.
	var r2 := ds.classic_view().card_screen_rect(ds.selected_column)
	ds.handle_input(_mouse_btn(r2.get_center(), true))
	ds.handle_input(_mouse_btn(r2.get_center(), false))
	var confirm_phase := ds.phase

	# Tocar botón YES borra ranura 2.
	var yes_r: Rect2 = ds.classic_view().chrome_node().confirm_window().answer_rect(1)
	ds.handle_input(_mouse_btn(yes_r.get_center(), true))
	var s2_occ := bool(SaveStore.get_slot(2).get("occupied", true))

	# Abrir ranura 1 y tocar NO la conserva.
	ds.handle_input(_key(KEY_LEFT, true))
	ds.classic_view().snap_camera()
	ds.handle_input(_key(KEY_ENTER, true))
	var no_r: Rect2 = ds.classic_view().chrome_node().confirm_window().answer_rect(0)
	ds.handle_input(_mouse_btn(no_r.get_center(), true))
	var s1_occ := bool(SaveStore.get_slot(1).get("occupied", false))

	ds.free()
	_restore(st)

	if after_side_tap != 1 or phase_after_side != DataSelectScreen.Phase.BROWSE:
		return "toque en ranura lateral debe centrar sin lanzar: col=%d phase=%d" % [after_side_tap, phase_after_side]
	if after_swipe != 3:
		return "deslizar horizontal no encajó en columna 3: dio %d" % after_swipe
	if after_arrow != 4:
		return "toque en flecha lateral no pasó a columna 4: dio %d" % after_arrow
	if after_ind != 9:
		return "toque en casilla DELETE del indicador no saltó a 9: dio %d" % after_ind
	if del_phase != DataSelectScreen.Phase.DELETE_SELECT or confirm_phase != DataSelectScreen.Phase.DELETE_CONFIRM:
		return "flujo táctil DELETE falló: del=%d confirm=%d" % [del_phase, confirm_phase]
	if s2_occ or not s1_occ:
		return "toque en YES/NO falló: s2_occ=%s s1_occ=%s" % [str(s2_occ), str(s1_occ)]
	return true


func test_geometria_tres_vistas_sin_solapes() -> Variant:
	var st := _isolate()
	_seed_slots()
	for view: Vector2i in [VIEW_16_10, VIEW_16_9, VIEW_4_3]:
		var ds := _make_screen(view, false)
		var hdr_bottom := float(ds.header().bottom_y())
		var card_r := ds.classic_view().card_screen_rect(ds.selected_column)
		var sel_r := ds.classic_view().selection_frame_rect()
		var label_top := card_r.position.y + float(DataSelectClassicView.DataSelectCard.LABEL_OFFSET_Y)
		var label_bottom := label_top + float(UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
		var ind_top: float = ds.classic_view().chrome_node().indicator_bar_rect().position.y
		var hints_top := float(ds.classic_view().input_hints().top_y())
		ds.free()
		if label_top < hdr_bottom + 2.0:
			_restore(st)
			return "vista %s: etiqueta pisa encabezado (label_top=%s hdr_bottom=%s)" % [
				str(view), str(label_top), str(hdr_bottom)
			]
		if sel_r.position.y < label_bottom:
			_restore(st)
			return "vista %s: rectángulo de selección tapa etiqueta SLOT N (sel_top=%s label_bottom=%s)" % [
				str(view), str(sel_r.position.y), str(label_bottom)
			]
		if sel_r.end.y > ind_top:
			_restore(st)
			return "vista %s: rectángulo de selección pisa indicador (sel_end=%s ind_top=%s)" % [
				str(view), str(sel_r.end.y), str(ind_top)
			]
		if sel_r.end.y >= hints_top:
			_restore(st)
			return "vista %s: rectángulo de selección pisa ayudas (sel_end=%s hints_top=%s)" % [
				str(view), str(sel_r.end.y), str(hints_top)
			]
	_restore(st)
	return true


func test_a126_marco_en_t_no_save_delete_y_contenido_seguro() -> Variant:
	var st := _isolate()
	_seed_slots()

	var ds := _make_screen(VIEW_16_10, false)
	var sel_local := ds.classic_view().selection_frame_local_rect()
	var slot_card = ds.classic_view().card_node(1)
	var top_r: Rect2 = slot_card.top_frame_rect()
	var lower_r: Rect2 = slot_card.lower_frame_rect()
	var no_save_sig: Dictionary = ds.classic_view().card_node(DataSelectScreen.COL_NO_SAVE).frame_signature()
	var delete_sig: Dictionary = ds.classic_view().card_node(DataSelectScreen.COL_DELETE).frame_signature()
	var no_save_portrait: Rect2 = ds.classic_view().card_node(DataSelectScreen.COL_NO_SAVE).portrait_rect()
	# Ranura 2 (CLEAR) arranca seleccionada con can_zone_up=true.
	var badge_s2: Rect2 = ds.classic_view().card_node(2).badge_rect()
	var arrow_up_s2: Rect2 = ds.classic_view().card_node(2).zone_arrow_up_visual_rect()
	# Seleccionar ranura 1 (ACT 1) con can_zone_up=true.
	ds.handle_input(_key(KEY_LEFT, true))
	var badge_s1: Rect2 = ds.classic_view().card_node(1).badge_rect()
	var arrow_up_s1: Rect2 = ds.classic_view().card_node(1).zone_arrow_up_visual_rect()
	ds.free()
	_restore(st)

	# Ancho: más estrecho que la pantalla de arriba (112) y más ancho que el recuadro inferior (92).
	if not (sel_local.size.x < top_r.size.x and sel_local.size.x > lower_r.size.x):
		return "ancho de selección inválido: sel=%s top=%s lower=%s" % [
			str(sel_local.size.x), str(top_r.size.x), str(lower_r.size.x)
		]
	if bool(no_save_sig.get("is_slot", true)) or bool(no_save_sig.get("top_visible", true)) or bool(no_save_sig.get("lower_visible", true)):
		return "NO SAVE no debe usar marco de ranura: %s" % str(no_save_sig)
	if bool(delete_sig.get("is_slot", true)) or bool(delete_sig.get("top_visible", true)) or bool(delete_sig.get("lower_visible", true)):
		return "DELETE no debe usar marco de ranura: %s" % str(delete_sig)
	# NO SAVE: retrato centrado en vertical dentro del hueco de marco_no_save (y=50, h=77).
	var hole_y := float(DataSelectClassicView.DataSelectCard.NO_SAVE_HOLE_Y)
	var hole_h := float(DataSelectClassicView.DataSelectCard.NO_SAVE_HOLE_H)
	var expected_portrait_y := hole_y + maxf(0.0, float(int((hole_h - no_save_portrait.size.y) / 2.0)))
	if no_save_portrait.size == Vector2.ZERO or absf(no_save_portrait.position.y - expected_portrait_y) > 1.0:
		return "retrato de NO SAVE no está centrado en vertical: rect=%s esperado_y=%s" % [
			str(no_save_portrait), str(expected_portrait_y)
		]
	# Insignias ACT N / CLEAR empiezan en x=8 y caben antes de x=102.
	if not is_equal_approx(badge_s1.position.x, 8.0) or badge_s1.end.x > 102.0:
		return "insignia ACT fuera de x=8..102: %s" % str(badge_s1)
	if not is_equal_approx(badge_s2.position.x, 8.0) or badge_s2.end.x > 102.0:
		return "insignia CLEAR fuera de x=8..102: %s" % str(badge_s2)
	# La flecha de zona hacia arriba no debe cruzarse con CLEAR ni con ACT N.
	if arrow_up_s1.size == Vector2.ZERO or badge_s1.intersects(arrow_up_s1):
		return "insignia ACT %s se cruza con flecha arriba %s" % [str(badge_s1), str(arrow_up_s1)]
	if arrow_up_s2.size == Vector2.ZERO or badge_s2.intersects(arrow_up_s2):
		return "insignia CLEAR %s se cruza con flecha arriba %s" % [str(badge_s2), str(arrow_up_s2)]
	# Esmeraldas (12x8) dentro del hueco de marco_ranura (x: 17..95, y: 86..163).
	var hole: Rect2 = DataSelectClassicView.DataSelectCard.LOWER_HOLE_RECT
	for pos: Vector2 in DataSelectClassicView.DataSelectCard.EMERALD_RING_POS:
		var er := Rect2(pos, Vector2(12, 8))
		if not hole.encloses(er):
			return "esmeralda %s se sale del hueco inferior %s" % [str(er), str(hole)]
	# Ningún nombre de zona de ActCatalog pasa de 92 px por línea.
	for z in ActCatalog.ZONES:
		var zname := str(z.get("nombre", ""))
		var lines: Array[String] = DataSelectClassicView.DataSelectCard.split_zone_name(zname, DataSelectClassicView.DataSelectCard.SAFE_CONTENT_MAX_W)
		if lines.is_empty() or lines.size() > 2:
			return "zona '%s' generó %d líneas: %s" % [zname, lines.size(), str(lines)]
		for line in lines:
			var lw := UiText.text_width(line)
			if lw > 92:
				return "línea '%s' de zona '%s' mide %d px (> 92)" % [line, zname, lw]
	return true
