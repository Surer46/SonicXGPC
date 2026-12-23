extends RefCounted
## Pruebas de A216: Sound Test táctil.
##
## Cubren las dos pestañas, la lista en placas reutilizadas con arrastre e
## inercia, la barra de posición, el medallón de reproducir/pausa, la barra de
## progreso que solo informa, el botón de volver y los sonidos de cada acción,
## en las cuatro vistas (320x240, 384x240, 426x240 y 520x240) con área segura.

const SOUND_TEST_SCENE := preload("res://menus/sound_test/sound_test_screen.tscn")
const VIEWS: Array[Vector2i] = [
	Vector2i(320, 240), Vector2i(384, 240), Vector2i(426, 240), Vector2i(520, 240)
]
const CONFIG := "user://test_a216_settings.cfg"
const SCALE := 4
const SAFE_SIDE := 24
const SAFE_TOP := 4
const SAFE_BOTTOM := 8
const AUTO := ScreenMode.Aspect.ASPECT_AUTO


static func _isolate(mobile := true) -> Dictionary:
	var state := {"config": ScreenMode.config_path}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuAudio._pending_back = false
	GameAudio.reset_shared()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return state


static func _restore(state: Dictionary) -> void:
	GameAudio.shared().stop_all()
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config"])
	ScreenMode.screen_size_override = Vector2i.ZERO
	ScreenMode.safe_area_override = Rect2i()
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuAudio._pending_back = false
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _set_phone(view: Vector2i) -> void:
	ScreenMode.screen_size_override = view * SCALE
	ScreenMode.safe_area_override = Rect2i(
		Vector2i(SAFE_SIDE, SAFE_TOP) * SCALE,
		Vector2i(view.x - 2 * SAFE_SIDE, 240 - SAFE_TOP - SAFE_BOTTOM) * SCALE
	)
	UserSettings.active().aspect = AUTO
	ScreenMode.select(AUTO)


static func _safe_rect(view: Vector2i) -> Rect2:
	return Rect2(SAFE_SIDE, SAFE_TOP, view.x - 2 * SAFE_SIDE, 240 - SAFE_TOP - SAFE_BOTTOM)


static func _make(view: Vector2i = Vector2i(520, 240), mobile := true, with_safe := false) -> SoundTestScreen:
	if with_safe:
		_set_phone(view)
	var scr: SoundTestScreen = SOUND_TEST_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	scr.setup(view, mobile, UserSettings.active(), GameAudio.shared())
	return scr


static func _audio() -> GameAudio:
	return GameAudio.shared()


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


static func _key(code: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	return ev


static func _tap(screen: SoundTestScreen, pos: Vector2) -> void:
	screen.handle_input(_touch(pos, true))
	screen.handle_input(_touch(pos, false))


## "" si desde la última llamada suena exactamente `want` ("" = nada).
static func _heard(what: String, want: String) -> String:
	var audio := _audio()
	var total := audio.active_effect_count()
	var matches := audio.sample_count(want) if want != "" else 0
	audio.stop_effects(true)
	var expected := 0 if want == "" else 1
	if total == expected and matches == expected:
		return ""
	return "%s: se esperaba '%s', efectos puestos=%d de esa muestra=%d; " % [
		what, want, total, matches
	]


static func _no_menu_sound(what: String) -> String:
	var audio := _audio()
	for id in [MenuAudio.SND_CURSOR, MenuAudio.SND_ACCEPT, MenuAudio.SND_TOGGLE, MenuAudio.SND_PICK]:
		if audio.sample_count(id) > 0:
			return "%s: sonó el efecto de menú '%s'; " % [what, id]
	return ""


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


func test_pestanas_lista_y_barra_en_cuatro_vistas() -> Variant:
	var st := _isolate(true)
	for view: Vector2i in VIEWS:
		var scr := _make(view, true, true)
		var tv := scr.touch_view()
		var tag := "sound_test_tactil/%s" % str(view)
		if tv == null or not tv.visible:
			scr.free()
			_restore(st)
			return "%s: la vista táctil no aparece" % tag
		if scr.touch_controls().visible:
			scr.free()
			_restore(st)
			return "%s: la palanca sigue visible con la vista táctil" % tag
		if scr.classic_view().visible:
			scr.free()
			_restore(st)
			return "%s: la vista clásica no se ocultó" % tag
		if tv.tab_label(0).text != "MUSIC" or tv.tab_label(1).text != "SOUNDS":
			scr.free()
			_restore(st)
			return "%s: rótulos de pestaña %s/%s" % [tag, tv.tab_label(0).text, tv.tab_label(1).text]
		if tv.tab_plate(0).state() != TouchPlate.State.SELECTED \
				or tv.tab_plate(1).state() != TouchPlate.State.NORMAL:
			scr.free()
			_restore(st)
			return "%s: estado de las pestañas incorrecto" % tag
		if tv.row_slots() < 1 or tv.row_slots() >= scr.current_items().size():
			scr.free()
			_restore(st)
			return "%s: placas creadas=%d para %d filas (deben ser solo las que caben)" % [
				tag, tv.row_slots(), scr.current_items().size()
			]
		if tv.row_height() < 28 or tv.tab_plate(0).hit_rect().size.y < 28.0 \
				or tv.medal().hit_rect().size.x < 28.0 or tv.back_button().hit_rect().size.x < 28.0:
			scr.free()
			_restore(st)
			return "%s: zona de toque menor de 28 px" % tag
		var err := _check_rects(scr.all_visible_rects(), _safe_rect(view), tag)
		if err != "":
			scr.free()
			_restore(st)
			return err

		# Reutiliza las placas al desplazar: mismas instancias, otra fila.
		var plate: TouchPlate = tv.row_plate(0)
		var at := tv.list_rect().get_center()
		scr.handle_input(_touch(at, true))
		scr.handle_input(_drag(at - Vector2(0, 90)))
		scr.handle_input(_touch(at - Vector2(0, 90), false))
		if tv.row_item_index(0) <= 0:
			scr.free()
			_restore(st)
			return "%s: la lista no se desplazó (fila0=%d)" % [tag, tv.row_item_index(0)]
		if tv.row_plate(0) != plate:
			scr.free()
			_restore(st)
			return "%s: se recrearon las placas al desplazar" % tag
		scr.free()
	_restore(st)
	return true


func test_tocar_fila_elige_y_reproduce_y_recorta_nombres() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	_audio().stop_music()
	_audio().stop_effects(true)
	var first_id := str(scr.current_items()[0]["id"])
	_tap(scr, tv.row_global_rect(0).get_center())
	var err := ""
	if scr.selected_index != 0 or not _audio().is_music_playing() or _audio().current_music_id() != first_id:
		err += "tocar la fila 0 no la eligió ni la reprodujo: sel=%d id='%s'; " % [
			scr.selected_index, _audio().current_music_id()
		]
	err += _no_menu_sound("reproducir música")
	err += _heard("reproducir música", "")
	scr._sync_playback_ui()
	if tv.now_name_node().text == "":
		err += "el panel táctil no muestra el nombre de lo que suena; "
	if tv.progress_bar().value != scr.classic_view().progress_bar().value \
			or tv.time_cur_node().text != scr.classic_view().time_cur_node().text \
			or tv.time_tot_node().text != scr.classic_view().time_tot_node().text:
		err += "el panel táctil no refleja _sync_playback_ui: barra %d/%d tiempos %s/%s %s/%s; " % [
			tv.progress_bar().value, scr.classic_view().progress_bar().value,
			tv.time_cur_node().text, scr.classic_view().time_cur_node().text,
			tv.time_tot_node().text, scr.classic_view().time_tot_node().text
		]

	var second_id := str(scr.current_items()[1]["id"])
	_tap(scr, tv.row_global_rect(1).get_center())
	if scr.selected_index != 1 or _audio().current_music_id() != second_id:
		err += "tocar la fila 1 no cambió la pista; "

	var long_name := "UNA PISTA CON UN NOMBRE LARGUISIMO QUE NO CABE EN LA PLACA"
	var fitted := SoundTestText.fit_text_width(long_name, 60)
	if fitted == "" or UiText.text_width(fitted) > 60:
		err += "fit_text_width no recortó a 60: '%s' (%d); " % [fitted, UiText.text_width(fitted)]
	var fake: Array[Dictionary] = [{"id": "largo", "display_name": long_name}]
	tv.set_list(fake, 0, 0)
	var row_text := tv.row_label(0).text
	if row_text == long_name or UiText.text_width(row_text) > tv.row_plate(0).logical_rect().size.x - 8.0:
		err += "el nombre largo no se recortó en la placa: '%s'; " % row_text

	scr.free()
	_restore(st)
	return true if err == "" else err


func test_medallon_pausa_reanuda_repite_y_reproduce() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	_audio().stop_music()
	_audio().stop_effects(true)
	var err := ""

	_tap(scr, tv.row_global_rect(0).get_center())
	if not _audio().is_music_playing():
		err += "no arrancó la música al tocar la fila; "
	var paused_before := _audio().music_paused()
	_tap(scr, tv.medal_global_rect().get_center())
	var paused_after := _audio().music_paused()
	var icon_paused := tv.medal_icon().piece()
	err += _heard("pausar", MenuAudio.SND_CURSOR)
	_tap(scr, tv.medal_global_rect().get_center())
	var resumed := not _audio().music_paused()
	var icon_playing := tv.medal_icon().piece()
	err += _heard("reanudar", MenuAudio.SND_CURSOR)
	if paused_before or not paused_after or not resumed:
		err += "el medallón no pausó/reanudó: antes=%s tras=%s reanudada=%s; " % [
			str(paused_before), str(paused_after), str(resumed)
		]
	if icon_paused != "icono_reproducir" or icon_playing != "icono_pausa":
		err += "icono del medallón incorrecto: pausa='%s' suena='%s'; " % [icon_paused, icon_playing]

	_tap(scr, tv.tab_global_rect(1).get_center())
	_heard("pestaña", MenuAudio.SND_CURSOR)
	var fx_id := scr.selected_item_id()
	_tap(scr, tv.row_global_rect(0).get_center())
	err += _no_menu_sound("fila de efecto")
	if _audio().last_effect_id() != fx_id:
		err += "la fila no puso el efecto '%s' (último='%s'); " % [fx_id, _audio().last_effect_id()]
	_tap(scr, tv.medal_global_rect().get_center())
	if _audio().last_effect_id() != fx_id or _audio().sample_count(fx_id) < 1:
		err += "el medallón no repitió el efecto '%s' (último='%s', copias=%d); " % [
			fx_id, _audio().last_effect_id(), _audio().sample_count(fx_id)
		]
	err += _no_menu_sound("medallón con efecto")
	_audio().stop_effects(true)

	# Nada sonando: el medallón reproduce lo elegido (sin sonido de menú).
	_audio().stop_all()
	scr._sync_playback_ui()
	var chosen := scr.selected_item_id()
	_tap(scr, tv.medal_global_rect().get_center())
	var played := _audio().sample_count(chosen) > 0 or _audio().current_music_id() == chosen
	if not played:
		err += "sin nada sonando el medallón no reprodujo '%s'; " % chosen
	err += _no_menu_sound("reproducir desde el medallón")
	_audio().stop_effects(true)

	scr.free()
	_restore(st)
	return true if err == "" else err


func test_barra_de_progreso_solo_informa() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	_audio().stop_music()
	_audio().stop_effects(true)
	var err := ""
	_tap(scr, tv.row_global_rect(0).get_center())
	var bar := tv.progress_bar()
	var before := bar.value
	var scroll_before := tv.scroll_position()
	var sel_before := scr.selected_index
	var center := Vector2(bar.position) + Vector2(UiStyle.BAR_WIDTH, UiStyle.BAR_HEIGHT) * 0.5
	scr.handle_input(_touch(center, true))
	scr.handle_input(_drag(center + Vector2(60, 0)))
	scr.handle_input(_touch(center + Vector2(60, 0), false))
	if bar.value != before or tv.scroll_position() != scroll_before or scr.selected_index != sel_before:
		err += "arrastrar la barra de progreso cambió algo: valor=%d->%d scroll=%s->%s sel=%d->%d; " % [
			before, bar.value, str(scroll_before), str(tv.scroll_position()), sel_before, scr.selected_index
		]
	if bar.get_child_count() != 0:
		err += "la barra de progreso tiene perilla u otros hijos; "
	err += _heard("barra de progreso", "")
	scr.free()
	_restore(st)
	return true if err == "" else err


func test_medallon_imagen_fija_porque_el_catalogo_no_da_zona() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	var err := ""
	for entry in AudioCatalog.music_entries():
		if entry.has("zona") or entry.has("zone") or entry.has("miniatura"):
			err += "audio.json ya permite saber la zona de '%s'; " % str(entry.get("id", ""))
			break
	if not ResourceLoader.exists(SoundTestTouchView.MEDAL_IMAGE):
		err += "falta la imagen fija del medallón %s; " % SoundTestTouchView.MEDAL_IMAGE
	elif tv.medal()._image == null or tv.medal()._image.resource_path != SoundTestTouchView.MEDAL_IMAGE:
		err += "el medallón no usa la imagen fija %s; " % SoundTestTouchView.MEDAL_IMAGE
	scr.free()
	_restore(st)
	return true if err == "" else err


func test_salir_corta_el_sonido_y_suena_el_volver() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	var err := ""
	_tap(scr, tv.row_global_rect(0).get_center())
	var req: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: req.append(p))
	var row_before := MenuRoutes.consume_main_menu_row()
	_tap(scr, tv.back_button().hit_rect().get_center())
	# A221: vuelve al acabar el parpadeo del botón.
	tv.advance(1.0)
	if _audio().is_music_playing():
		err += "la música sigue tras volver; "
	err += _heard("volver", MenuAudio.SND_ACCEPT)
	if MenuAudio._pending_back:
		err += "el volver táctil dejó el sonido pendiente para la pantalla siguiente; "
	if req != [MenuRoutes.MAIN_MENU_SCENE]:
		err += "volver no pidió el menú principal: %s; " % str(req)
	var row_after := MenuRoutes.consume_main_menu_row()
	if row_after != MainMenuScreen.ROW_ID_SOUND_TEST:
		err += "no se recuerda la fila SOUND TEST: '%s' (antes '%s'); " % [row_after, row_before]
	scr.free()
	_restore(st)
	return true if err == "" else err


func test_teclado_vuelve_a_clasica_y_el_primer_toque_no_activa() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	_audio().stop_music()
	_audio().stop_effects(true)
	var err := ""
	if not tv.visible:
		err += "la vista táctil no empieza visible en móvil; "

	scr.handle_input(_key(KEY_DOWN))
	if tv.visible:
		err += "la tecla no volvió a la vista clásica; "
	if not scr.classic_view().visible or not scr.touch_controls().visible:
		err += "la vista clásica (lista y palanca) no reapareció con teclado: lista=%s palanca=%s; " % [
			str(scr.classic_view().visible), str(scr.touch_controls().visible)
		]
	var sel_after_key := scr.selected_index
	if sel_after_key != 1:
		err += "la tecla no movió la selección: %d; " % sel_after_key

	# Botones del teléfono (volumen y encendido) no cambian de vista.
	for code: Key in [KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_STANDBY]:
		var consumed := scr.handle_input(_key(code))
		if consumed or tv.visible or not scr.classic_view().visible:
			err += "el botón del teléfono %s cambió la vista o se consumió; " % str(code)
	if scr.selected_index != sel_after_key:
		err += "un botón del teléfono movió la selección; "
	_audio().stop_effects(true)

	# El primer toque que cambia de vista no activa nada.
	var at := tv.row_global_rect(0).get_center()
	scr.handle_input(_touch(at, true))
	scr.handle_input(_touch(at, false))
	if not tv.visible:
		err += "el toque no volvió a la vista táctil; "
	if _audio().is_music_playing() or _audio().active_effect_count() > 0:
		err += "el primer toque que cambió de vista activó algo; "
	if scr.selected_index != sel_after_key:
		err += "el primer toque cambió la selección: %d -> %d; " % [sel_after_key, scr.selected_index]

	# El segundo toque sí elige y reproduce.
	var id0 := str(scr.current_items()[0]["id"])
	_tap(scr, at)
	if scr.selected_index != 0 or _audio().current_music_id() != id0:
		err += "el segundo toque no eligió y reprodujo la fila 0; "

	scr.free()
	_restore(st)
	return true if err == "" else err


func test_sonidos_de_cada_accion_uno_solo() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	var err := ""

	# Pestaña: cursor (también al repetir la ya elegida).
	_tap(scr, tv.tab_global_rect(1).get_center())
	err += _heard("pestaña SOUNDS", MenuAudio.SND_CURSOR)
	_tap(scr, tv.tab_global_rect(1).get_center())
	err += _heard("pestaña repetida", MenuAudio.SND_CURSOR)

	# Fila de efecto: suena el efecto, sin cursor.
	var fx_id := scr.selected_item_id()
	_tap(scr, tv.row_global_rect(0).get_center())
	err += _no_menu_sound("fila de efecto")
	if _audio().last_effect_id() != fx_id:
		err += "la fila no puso el efecto '%s'; " % fx_id

	# Medallón con efecto: lo repite, sin cursor.
	_tap(scr, tv.medal_global_rect().get_center())
	err += _no_menu_sound("medallón con efecto")
	if _audio().last_effect_id() != fx_id or _audio().sample_count(fx_id) < 1:
		err += "el medallón no repitió el efecto '%s'; " % fx_id
	_audio().stop_effects(true)

	# Fila de música: suena la pista, sin efecto de menú.
	_tap(scr, tv.tab_global_rect(0).get_center())
	_heard("pestaña MUSIC", MenuAudio.SND_CURSOR)
	_tap(scr, tv.row_global_rect(0).get_center())
	err += _heard("fila de música", "")
	err += _no_menu_sound("fila de música")

	# Medallón con música: cursor al pausar y al reanudar.
	_tap(scr, tv.medal_global_rect().get_center())
	err += _heard("pausar música", MenuAudio.SND_CURSOR)
	_tap(scr, tv.medal_global_rect().get_center())
	err += _heard("reanudar música", MenuAudio.SND_CURSOR)

	# Toque fuera y arrastre: nada.
	var outside := Vector2(tv.back_button().position.x - 40, tv.back_button().position.y)
	_tap(scr, outside)
	err += _heard("toque fuera", "")
	var at := tv.list_rect().get_center()
	scr.handle_input(_touch(at, true))
	scr.handle_input(_drag(at - Vector2(0, 30)))
	scr.handle_input(_touch(at - Vector2(0, 30), false))
	err += _heard("arrastre de lista", "")

	# Volver: una sola vez el efecto de volver.
	_tap(scr, tv.back_button().hit_rect().get_center())
	err += _heard("volver", MenuAudio.SND_ACCEPT)
	err += _no_menu_sound("volver")

	scr.free()
	_restore(st)
	return true if err == "" else err


func test_las_piezas_se_hunden_y_el_arrastre_no_activa() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	_audio().stop_music()
	_audio().stop_effects(true)
	var err := ""

	var tab_at := tv.tab_global_rect(0).get_center()
	scr.handle_input(_touch(tab_at, true))
	if not tv.tab_plate(0).is_pressed():
		err += "la placa de la pestaña no se hunde al pulsar; "
	scr.handle_input(_touch(tab_at, false))
	if tv.tab_plate(0).is_pressed():
		err += "la placa de la pestaña sigue hundida tras soltar; "

	var medal_at := tv.medal_global_rect().get_center()
	scr.handle_input(_touch(medal_at, true))
	if not tv.medal().is_pressed() or tv.medal_icon().position.y <= 0.0:
		err += "el medallón no se hunde al pulsar; "
	scr.handle_input(_touch(medal_at, false))

	var back_at := tv.back_button().hit_rect().get_center()
	scr.handle_input(_touch(back_at, true))
	if not tv.back_button().is_pressed():
		err += "el botón de volver no se hunde al pulsar; "
	scr.handle_input(_touch(back_at, false))
	tv.advance(1.0)
	_heard("volver", MenuAudio.SND_ACCEPT)

	# Un arrastre desde una fila no la activa ni deja la placa hundida.
	var at := tv.row_global_rect(0).get_center()
	var thumb_before := tv.scroll_indicator()._thumb_start
	scr.handle_input(_touch(at, true))
	if not tv.row_plate(0).is_pressed():
		err += "la fila no se hunde al pulsar; "
	scr.handle_input(_drag(at - Vector2(0, 60)))
	if tv.row_plate(0).is_pressed():
		err += "la fila sigue hundida al arrastrar; "
	scr.handle_input(_touch(at - Vector2(0, 60), false))
	if scr.selected_index != 0 or _audio().is_music_playing() or _audio().active_effect_count() > 0:
		err += "un arrastre activó una fila o sonó algo; "
	if tv.scroll_indicator()._thumb_start <= thumb_before:
		err += "la barra de posición no acompañó al desplazamiento; "

	scr.free()
	_restore(st)
	return true if err == "" else err


func test_gesto_cancelado_al_cambiar_vista_o_perder_foco() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	var err := ""
	var at := tv.list_rect().get_center()

	scr.handle_input(_touch(at, true))
	scr.handle_input(_drag(at - Vector2(0, 20)))
	if not tv._gesture.is_active():
		err += "el gesto no empezó; "
	tv.set_active(false)
	if tv._gesture.is_active():
		err += "cambiar de vista no canceló el gesto; "
	tv.set_active(true)

	scr.handle_input(_touch(at, true))
	tv.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if tv._gesture.is_active():
		err += "perder el foco no canceló el gesto; "

	scr.handle_input(_touch(at, true))
	tv.notification(Node.NOTIFICATION_PAUSED)
	if tv._gesture.is_active():
		err += "pausar no canceló el gesto; "

	scr.free()
	_restore(st)
	return true if err == "" else err


func test_mando_tambien_vuelve_a_la_clasica() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	var err := ""
	if not tv.visible:
		err += "la vista táctil no empieza visible; "
	var joy := InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_DPAD_DOWN
	joy.pressed = true
	scr.handle_input(joy)
	if tv.visible or not scr.classic_view().visible:
		err += "el mando no volvió a la vista clásica; "
	scr.free()
	_restore(st)
	return true if err == "" else err


func test_en_pc_sin_tactil_sigue_la_clasica() -> Variant:
	var st := _isolate(false)
	var scr := _make(Vector2i(520, 240), false)
	var tv := scr.touch_view()
	var err := ""
	if tv.visible:
		err += "la vista táctil aparece en PC sin pantalla táctil; "
	if not scr.classic_view().visible or not scr.classic_view().tab_bar().visible:
		err += "la vista clásica no está visible en PC sin táctil; "
	scr.free()
	_restore(st)
	return true if err == "" else err


func test_arrastre_con_inercia_y_posiciones_intermedias() -> Variant:
	var st := _isolate(true)
	var scr := _make(Vector2i(520, 240))
	var tv := scr.touch_view()
	var err := ""

	# Cambio de elegido: se desliza, no salta de golpe (nada de configure()).
	var far := mini(scr.current_items().size() - 1, 12)
	tv.set_list(scr.current_items(), far, 0)
	tv.advance(1.0 / 60.0)
	var p1 := tv.scroll_position()
	if p1 <= 0.0 or p1 >= tv._motion._reveal_target:
		err += "el cambio de elegido saltó o no se movió: p1=%s target=%s; " % [
			str(p1), str(tv._motion._reveal_target)
		]

	# Un set_list con el mismo estado no reinicia la posición.
	var before := tv.scroll_position()
	tv.set_list(scr.current_items(), far, 0)
	tv.advance(1.0 / 60.0)
	if tv.scroll_position() < before:
		err += "set_list con el mismo estado devolvió la lista atrás: %s -> %s; " % [
			str(before), str(tv.scroll_position())
		]

	# Arrastre con muestras espaciadas en el tiempo: al soltar hay inercia.
	var at := tv.list_rect().get_center()
	scr.handle_input(_touch(at, true))
	var cur := at
	for i in 4:
		cur -= Vector2(0, 20)
		scr.handle_input(_drag(cur))
		tv.advance(1.0 / 60.0)
	var at_release := tv.scroll_position()
	scr.handle_input(_touch(cur, false))
	var steps: Array[float] = []
	for i in 10:
		tv.advance(1.0 / 60.0)
		steps.append(tv.scroll_position())
	if steps.is_empty() or steps[0] <= at_release:
		err += "soltar un arrastre no dejó inercia: suelta=%s paso0=%s; " % [
			str(at_release), str(steps[0] if not steps.is_empty() else 0.0)
		]
	else:
		var settled := false
		for value in steps:
			if value > at_release and value < steps[steps.size() - 1]:
				settled = true
		if not settled:
			err += "la inercia saltó al final sin posiciones intermedias; "

	scr.free()
	_restore(st)
	return true if err == "" else err
