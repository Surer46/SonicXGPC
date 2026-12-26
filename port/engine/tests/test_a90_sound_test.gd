extends RefCounted
## Pruebas de A90: base de audio (AudioCatalog / GameAudio), fila SOUND TEST
## solo en debug en el menú principal y pantalla Sound Test.

const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")
const SOUND_TEST_SCENE := preload("res://menus/sound_test/sound_test_screen.tscn")

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const TEST_CONFIG := "user://test_a90_settings.cfg"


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
	GameAudio.reset_shared()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg}


static func _restore(state: Dictionary) -> void:
	GameAudio.reset_shared()
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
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


static func _make_sound_test(
	size: Vector2i = VIEW_16_9,
	mobile: Variant = false,
	settings: UserSettings = null,
	audio_node: GameAudio = null
) -> SoundTestScreen:
	var st: SoundTestScreen = SOUND_TEST_SCENE.instantiate()
	st.auto_step = false
	st.auto_change_scene = false
	st.setup(size, mobile, settings, audio_node)
	return st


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


func test_fila_sound_test_solo_en_debug_y_layout_siete_filas() -> Variant:
	var st := _isolate()

	# 1. En publicación (no debug): SOUND TEST no aparece ni se puede abrir.
	GameProgress.force_debug_build = false
	GameProgress.force_has_save = true
	GameProgress.force_completed_acts = 0
	var mm_rel := _make_menu(VIEW_16_9, false)
	var rows_rel := mm_rel.visible_row_ids()
	var st_node_rel := mm_rel.classic_view().row_text_node(MainMenuScreen.ROW_ID_SOUND_TEST)
	var st_vis_rel := st_node_rel != null and st_node_rel.visible
	mm_rel.free()

	if rows_rel.has(MainMenuScreen.ROW_ID_SOUND_TEST) or st_vis_rel:
		_restore(st)
		return "SOUND TEST visible fuera de debug: rows=%s vis=%s" % [str(rows_rel), str(st_vis_rel)]

	# 2. En debug: SOUND TEST entre ACT SELECT y OPTIONS, y al elegirla pide SOUND_TEST_SCENE.
	GameProgress.force_debug_build = true
	var mm_dbg := _make_menu(VIEW_16_9, false)
	var rows_dbg := mm_dbg.visible_row_ids()
	var idx_as := rows_dbg.find(MainMenuScreen.ROW_ID_ACT_SELECT)
	var idx_st := rows_dbg.find(MainMenuScreen.ROW_ID_SOUND_TEST)
	var idx_opt := rows_dbg.find(MainMenuScreen.ROW_ID_OPTIONS)
	var req: Array[String] = []
	mm_dbg.scene_requested.connect(func(p: String) -> void: req.append(p))
	mm_dbg.selected_index = idx_st
	mm_dbg.handle_input(_key(KEY_ENTER, true))
	mm_dbg.free()

	if idx_st < 0 or idx_st != idx_as + 1 or idx_opt != idx_st + 1:
		_restore(st)
		return "posición de SOUND TEST inesperada: %s" % str(rows_dbg)
	if req != [MenuRoutes.SOUND_TEST_SCENE]:
		_restore(st)
		return "activar SOUND TEST no pidió SOUND_TEST_SCENE: %s" % str(req)

	# 3. Con 7 filas en PC (CONTINUE + SOUND TEST + QUIT) y 6 en móvil, en las 3 vistas,
	# sin solapes y con al menos 8 px bajo el título.
	var s := UserSettings.active()
	for view: Vector2i in ALL_VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		for cfg in [
			{"tag": "pc_kb", "mobile": false, "pad": false},
			{"tag": "pc_pad", "mobile": false, "pad": true},
			{"tag": "touch", "mobile": true, "pad": false},
		]:
			TouchAvailability.force_mobile = bool(cfg["mobile"])
			TouchAvailability.force_gamepad = bool(cfg["pad"])
			UiInputHints.reset_runtime_state()
			var mm := _make_menu(view, bool(cfg["mobile"]), s)
			var tag := "main_menu_dbg/%s/%s" % [str(view), str(cfg["tag"])]
			var err := _check_rects(mm.all_visible_rects(), bounds, tag)
			var first_id := mm.visible_row_ids()[0]
			var first_y := mm.classic_view().row_text_node(first_id).position.y
			var header_bottom := float(mm.header().bottom_y())
			mm.free()
			if err != "":
				_restore(st)
				return err
			if first_y < header_bottom + 8.0:
				_restore(st)
				return "%s: primera fila muy pegada al título (y=%s, header_bottom=%s)" % [tag, str(first_y), str(header_bottom)]

	_restore(st)
	return true


func test_catalogo_completo_y_carga_todos_los_ids() -> Variant:
	var st := _isolate()
	var raw := FileAccess.get_file_as_string(AudioCatalog.CATALOG_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		_restore(st)
		return "audio.json no es un diccionario válido"
	var raw_demo := FileAccess.get_file_as_string(AudioCatalog.DEMO_CATALOG_JSON_PATH)
	var parsed_demo: Variant = JSON.parse_string(raw_demo)
	if typeof(parsed_demo) != TYPE_DICTIONARY:
		_restore(st)
		return "audio_demo/audio.json no es un diccionario válido"
	var json_audios: Array = (parsed as Dictionary).get("audios", [])
	var json_demo_audios: Array = (parsed_demo as Dictionary).get("audios", [])
	var expected_total := json_audios.size() + json_demo_audios.size()
	var all_entries := AudioCatalog.all_entries()
	var music := AudioCatalog.music_entries()
	var effects := AudioCatalog.effect_entries()

	if all_entries.size() != expected_total:
		_restore(st)
		return "cantidad en AudioCatalog (%d) != audio.json + audio_demo/audio.json (%d)" % [all_entries.size(), expected_total]
	if music.is_empty() or effects.is_empty() or (music.size() + effects.size() != all_entries.size()):
		_restore(st)
		return "categorías incompletas: music=%d effects=%d total=%d" % [music.size(), effects.size(), all_entries.size()]

	for entry in all_entries:
		var id := str(entry["id"])
		var is_music := str(entry["categoria"]) == AudioCatalog.CATEGORY_MUSIC
		var stream := AudioCatalog.load_stream(id, is_music)
		if stream == null:
			_restore(st)
			return "no cargó el audio '%s' (%s)" % [id, str(entry.get("path", ""))]

	_restore(st)
	return true


func test_buses_bucle_y_una_sola_musica() -> Variant:
	var st := _isolate()
	GameAudio.ensure_buses()
	var music_bus_idx := AudioServer.get_bus_index(GameAudio.BUS_MUSIC)
	var fx_bus_idx := AudioServer.get_bus_index(GameAudio.BUS_EFFECTS)
	if music_bus_idx < 0 or fx_bus_idx < 0:
		_restore(st)
		return "faltan buses: Music=%d Effects=%d" % [music_bus_idx, fx_bus_idx]
	if AudioServer.get_bus_send(music_bus_idx) != GameAudio.BUS_MASTER or AudioServer.get_bus_send(fx_bus_idx) != GameAudio.BUS_MASTER:
		_restore(st)
		return "los buses Music/Effects no envían a Master"

	var music_list := AudioCatalog.music_entries()
	var fx_list := AudioCatalog.effect_entries()
	var m1 := str(music_list[0]["id"])
	var m2 := str(music_list[1]["id"])

	# Buscar un efecto WAV y uno OGG si existe para comprobar ambos loop_mode / loop.
	var fx_wav := ""
	var fx_ogg := ""
	for entry in fx_list:
		var arch := str(entry["archivo"])
		if fx_wav == "" and arch.ends_with(".wav"):
			fx_wav = str(entry["id"])
		elif fx_ogg == "" and arch.ends_with(".ogg"):
			fx_ogg = str(entry["id"])
	if fx_wav == "":
		fx_wav = str(fx_list[0]["id"])

	var ga := GameAudio.shared()
	ga.stop_all()

	var ok1 := ga.play_music(m1, true, false)
	var m1_stream := ga.music_player().stream
	var m1_loop := (m1_stream as AudioStreamOggVorbis).loop if m1_stream is AudioStreamOggVorbis else false
	var m1_id := ga.current_music_id()
	var m1_dur := ga.music_duration()

	# Reproducir segunda música sustituye la primera (una sola música a la vez).
	var ok2 := ga.play_music(m2, true, true)
	var m2_id := ga.current_music_id()

	# Persistencia entre pantallas: con persist=true sigue; con persist=false se detiene.
	ga.on_screen_exit()
	var still_playing_persist := ga.is_music_playing() and ga.current_music_id() == m2
	ga.play_music(m1, true, false)
	ga.on_screen_exit()
	var stopped_no_persist := not ga.is_music_playing()

	# Efectos: sin bucle y se pueden encimar con pool fijo.
	var fx_ok1 := ga.play_effect(fx_wav)
	var fx_wav_stream := AudioCatalog.load_stream(fx_wav, false)
	var wav_no_loop := (fx_wav_stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED if fx_wav_stream is AudioStreamWAV else true
	var fx_ok2 := ga.play_effect(fx_ogg if fx_ogg != "" else fx_wav)
	var fx_ogg_stream := AudioCatalog.load_stream(fx_ogg, false) if fx_ogg != "" else null
	var ogg_no_loop := (not (fx_ogg_stream as AudioStreamOggVorbis).loop) if fx_ogg_stream is AudioStreamOggVorbis else true
	var pool_size := ga.effect_players().size()
	var fx_active := ga.active_effect_count()

	ga.stop_all()
	_restore(st)

	if not ok1 or not ok2 or not m1_loop or m1_id != m1 or m1_dur <= 0.0:
		return "reproducción de música falló: ok1=%s ok2=%s loop=%s id=%s dur=%s" % [
			str(ok1), str(ok2), str(m1_loop), m1_id, str(m1_dur)
		]
	if m2_id != m2:
		return "la segunda música no sustituyó a la primera: %s" % m2_id
	if not still_playing_persist or not stopped_no_persist:
		return "persistencia entre pantallas falló: persist=%s no_persist=%s" % [
			str(still_playing_persist), str(stopped_no_persist)
		]
	if not fx_ok1 or not fx_ok2 or not wav_no_loop or not ogg_no_loop:
		return "efectos o bucle de efecto inválido: ok1=%s ok2=%s wav=%s ogg=%s" % [
			str(fx_ok1), str(fx_ok2), str(wav_no_loop), str(ogg_no_loop)
		]
	if pool_size != GameAudio.EFFECT_PLAYER_COUNT or fx_active < 2:
		return "pool de efectos inválido: pool=%d active=%d" % [pool_size, fx_active]
	return true


func test_navegacion_extremos_saltos_pestanas_y_reproduccion() -> Variant:
	var st := _isolate()
	var ga := GameAudio.shared()
	ga.stop_all()
	var scr := _make_sound_test(VIEW_16_9, false, null, ga)

	var missing := scr.missing_assets.duplicate()
	var header_y := int(scr.header().position.y)
	var vis_rows := scr.classic_view().visible_row_count()

	# Extremo superior: subir desde 0 mantiene 0.
	scr.handle_input(_key(KEY_UP, true))
	var idx_top := scr.selected_index
	var scroll_top := scr.scroll_offset

	# Salto de 8 a la derecha y vuelta a la izquierda.
	scr.handle_input(_key(KEY_RIGHT, true))
	var idx_jump_r := scr.selected_index
	scr.handle_input(_key(KEY_LEFT, true))
	var idx_jump_l := scr.selected_index

	# Ir al final y comprobar extremo inferior.
	var music_count := scr.current_items().size()
	for _i in range(music_count + 4):
		scr.handle_input(_key(KEY_DOWN, true))
	var idx_bottom := scr.selected_index
	var scroll_bottom := scr.scroll_offset
	var expected_max_scroll := maxi(0, music_count - vis_rows)

	# Aceptar reproduce música; aceptar otra vez sobre la misma la detiene.
	var target_music := scr.selected_item_id()
	scr.handle_input(_key(KEY_ENTER, true))
	var playing_after_accept := ga.is_music_playing() and ga.current_music_id() == target_music
	var arrow_vis_play := scr.classic_view().playing_arrow_node().visible
	scr.handle_input(_key(KEY_ENTER, true))
	var stopped_after_second := not ga.is_music_playing()
	var arrow_vis_stop := scr.classic_view().playing_arrow_node().visible

	# Cambiar a pestaña SOUNDS con R, reproducir dos efectos y arrastrar la lista.
	scr.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
	var tab_after_r := scr.selected_tab
	scr.handle_input(_key(KEY_ENTER, true))
	scr.handle_input(_key(KEY_DOWN, true))
	scr.handle_input(_key(KEY_ENTER, true))
	var fx_count := ga.active_effect_count()

	# El primer toque cambia a la vista táctil y no activa nada; el segundo
	# arrastra la lista y desplaza scroll_offset.
	scr.handle_input(_touch(Vector2(2, 200), true, 0, 0))
	scr.handle_input(_touch(Vector2(2, 200), false, 0, 0))
	var r0_center := scr.touch_view().list_rect().get_center()
	var drag_to := r0_center - Vector2(0, SoundTestClassicView.ROW_STEP_Y * 3)
	scr.handle_input(_touch(r0_center, true, 0, 0))
	scr.handle_input(_drag(drag_to, 0, 0))
	scr.handle_input(_touch(drag_to, false, 0, 0))
	var scroll_after_drag := scr.scroll_offset

	# Atrás detiene todo y vuelve al menú principal en la fila SOUND TEST.
	var req: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: req.append(p))
	scr.handle_input(_key(KEY_ESCAPE, true))
	var music_after_back := ga.is_music_playing()
	var fx_after_back := ga.active_effect_count()
	var return_row := MenuRoutes.consume_main_menu_row()

	scr.free()
	_restore(st)

	if not missing.is_empty():
		return "faltan assets en SoundTestScreen: %s" % str(missing)
	if header_y != MenuHeader.TOP_Y:
		return "el título SOUND TEST debe ir arriba (y=%d, esperado %d)" % [header_y, MenuHeader.TOP_Y]
	if vis_rows != 8:
		return "en 427x240 deberían verse 8 renglones, vistos=%d" % vis_rows
	if idx_top != 0 or scroll_top != 0:
		return "extremo superior inválido: idx=%d scroll=%d" % [idx_top, scroll_top]
	if idx_jump_r != mini(8, music_count - 1) or idx_jump_l != 0:
		return "salto de ocho inválido: right=%d left=%d" % [idx_jump_r, idx_jump_l]
	if idx_bottom != music_count - 1 or scroll_bottom != expected_max_scroll:
		return "extremo inferior inválido: idx=%d/%d scroll=%d/%d" % [idx_bottom, music_count - 1, scroll_bottom, expected_max_scroll]
	if not playing_after_accept or not arrow_vis_play or not stopped_after_second or arrow_vis_stop:
		return "aceptar/detener música o flecha falló: play=%s arr1=%s stop=%s arr2=%s" % [
			str(playing_after_accept), str(arrow_vis_play), str(stopped_after_second), str(arrow_vis_stop)
		]
	if tab_after_r != SoundTestScreen.TAB_SOUNDS or fx_count < 2:
		return "pestaña SOUNDS o efectos encimados falló: tab=%d fx=%d" % [tab_after_r, fx_count]
	if scroll_after_drag <= 0:
		return "arrastrar la lista no desplazó scroll_offset: %d" % scroll_after_drag
	if music_after_back or fx_after_back != 0 or req != [MenuRoutes.MAIN_MENU_SCENE] or return_row != MainMenuScreen.ROW_ID_SOUND_TEST:
		return "atrás falló: music=%s fx=%d req=%s row=%s" % [
			str(music_after_back), fx_after_back, str(req), return_row
		]
	return true


func test_nombres_tiempo_y_barra_con_posicion_dada() -> Variant:
	var st := _isolate()
	var clean := SoundTestText.sanitize_name("final_fall-act (1)!")
	var cut := SoundTestText.sanitize_name("sonic 3d blast (...")
	if clean != "FINAL FALL ACT (1)" or cut != "SONIC 3D BLAST":
		_restore(st)
		return "sanitize_name inesperado: '%s' '%s'" % [clean, cut]

	var truncated := SoundTestText.fit_text_width("A VERY LONG TRACK TITLE THAT CANNOT FIT", 60)
	if truncated == "" or UiText.text_width(truncated) > 60:
		_restore(st)
		return "fit_text_width no recortó al ancho 60: '%s' (%d px)" % [truncated, UiText.text_width(truncated)]

	var scr := _make_sound_test(VIEW_16_9, false)
	scr.set_progress_display(21.0, 54.0)
	var cur1 := scr.classic_view().time_cur_node().text
	var tot1 := scr.classic_view().time_tot_node().text
	var bar1 := scr.classic_view().progress_bar().value

	scr.set_progress_display(0.0, 125.0)
	var cur2 := scr.classic_view().time_cur_node().text
	var tot2 := scr.classic_view().time_tot_node().text
	var bar2 := scr.classic_view().progress_bar().value

	scr.set_progress_display(125.0, 125.0)
	var cur3 := scr.classic_view().time_cur_node().text
	var tot3 := scr.classic_view().time_tot_node().text
	var bar3 := scr.classic_view().progress_bar().value

	scr.free()
	_restore(st)

	if cur1 != "0:21" or tot1 != "0:54" or bar1 != 6:
		return "progreso 21/54 inválido: cur='%s' tot='%s' bar=%d" % [cur1, tot1, bar1]
	if cur2 != "0:00" or tot2 != "2:05" or bar2 != 0:
		return "progreso 0/125 inválido: cur='%s' tot='%s' bar=%d" % [cur2, tot2, bar2]
	if cur3 != "2:05" or tot3 != "2:05" or bar3 != 16:
		return "progreso 125/125 inválido: cur='%s' tot='%s' bar=%d" % [cur3, tot3, bar3]
	return true


func test_tres_vistas_sound_test_con_y_sin_tactiles() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()

	for view: Vector2i in ALL_VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		for cfg in [
			{"tag": "pc_kb", "mobile": false, "pad": false},
			{"tag": "pc_pad", "mobile": false, "pad": true},
			{"tag": "touch", "mobile": true, "pad": false},
		]:
			TouchAvailability.force_mobile = bool(cfg["mobile"])
			TouchAvailability.force_gamepad = bool(cfg["pad"])
			UiInputHints.reset_runtime_state()
			var ga := GameAudio.shared()
			ga.stop_all()
			var scr := _make_sound_test(view, bool(cfg["mobile"]), s, ga)
			for tab_i in [SoundTestScreen.TAB_MUSIC, SoundTestScreen.TAB_SOUNDS]:
				scr.set_tab(tab_i)
				scr.handle_input(_key(KEY_ENTER, true))
				scr.set_progress_display(21.0, 54.0)
				var tag := "sound_test/%s/%s/tab%d" % [str(view), str(cfg["tag"]), tab_i]
				var err := _check_rects(scr.all_visible_rects(), bounds, tag)
				if err != "":
					scr.free()
					_restore(st)
					return err
				if view == VIEW_4_3 and bool(cfg["mobile"]):
					var vr := scr.classic_view().visible_row_count()
					if vr < 1 or vr > SoundTestClassicView.MAX_VISIBLE_ROWS:
						scr.free()
						_restore(st)
						return "%s: visible_row_count inválido=%d" % [tag, vr]
					var before_idx := scr.selected_index
					scr.handle_input(_key(KEY_RIGHT, true))
					var expected_idx := mini(before_idx + vr, scr.current_items().size() - 1)
					if scr.selected_index != expected_idx:
						scr.free()
						_restore(st)
						return "%s: salto derecha=%d esperado=%d (vis=%d)" % [tag, scr.selected_index, expected_idx, vr]
					scr.handle_input(_key(KEY_LEFT, true))
			scr.free()

	_restore(st)
	return true
