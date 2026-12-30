extends RefCounted
## A214: Data Select táctil (DataSelectTouchView y su unión con la pantalla).

const DATA_SELECT := preload("res://menus/data_select/data_select_screen.tscn")

const SAVE_PATH := "user://test_a214_saves.json"
const CONFIG_PATH := "user://test_a214_settings.cfg"
const VIEW := Vector2i(520, 240)
const WIDTHS: Array[int] = [320, 384, 426, 520]
const STEP := 1.0 / 60.0

const CURSOR := "blip"
const ACCEPT := "ding_fix"
const PICK := "41"
const ERASE := "54"
const NEW_GAME := "warp"
const START := "warpring"


static func _isolate() -> Dictionary:
	var state := {"save": SaveStore.save_path, "config": ScreenMode.config_path}
	SaveStore.save_path = SAVE_PATH
	ScreenMode.config_path = CONFIG_PATH
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.load_saves()
	_reset_runtime()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	MenuAudio.enter()
	GameAudio.shared().stop_all()
	return state


static func _restore(state: Dictionary, screen: Node = null) -> void:
	if screen != null:
		screen.free()
	GameAudio.shared().stop_all()
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.save_path = str(state["save"])
	SaveStore.load_saves()
	ScreenMode.config_path = str(state["config"])
	_reset_runtime()


static func _reset_runtime() -> void:
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


## Ranura 1: Sonic en FINAL FALL, guardado en el Acto 2 (sigue ahí). Ranura 2: completada.
static func _seed() -> void:
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 1,
			"emeralds": [true, true, false, false, false, false, false]})
	SaveStore.new_game(2, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 0,
			"last_finished": {"zone_id": "peak_panic", "act_index": 1}})


## Catálogo con Tails y Knuckles sin listo, para probar el bloqueo (en el real
## ya están los tres, A312).
static func _locked_characters() -> Array:
	var out: Array = CharacterCatalog.CHARACTERS.duplicate(true)
	out[1]["listo"] = false
	out[2]["listo"] = false
	return out


static func _screen(column := 1, view := VIEW, characters: Variant = null) -> DataSelectScreen:
	var screen: DataSelectScreen = DATA_SELECT.instantiate()
	screen.auto_step = false
	screen.auto_change_scene = false
	screen.setup(view, true, null, column, characters)
	GameAudio.shared().stop_effects(true)
	return screen


static func _touch(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _drag(pos: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	return ev


static func _key(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	return ev


static func _press_release(screen: DataSelectScreen, pos: Vector2) -> void:
	screen.handle_input(_touch(pos, true))
	screen.handle_input(_touch(pos, false))


## Toque completo y deja acabar el parpadeo.
static func _tap(screen: DataSelectScreen, pos: Vector2) -> void:
	_press_release(screen, pos)
	screen.touch_view().advance(0.3)


## "" si desde la última llamada sonó exactamente `want` ("" = nada).
static func _heard(what: String, want: String) -> String:
	var audio := GameAudio.shared()
	var total := audio.active_effect_count()
	var matches := audio.sample_count(want) if want != "" else 0
	audio.stop_effects(true)
	var expected := 0 if want == "" else 1
	if total == expected and matches == expected:
		return ""
	return "%s: se esperaba '%s', efectos=%d de esa muestra=%d; " % [what, want, total, matches]


static func _medal_pos(screen: DataSelectScreen) -> Vector2:
	return screen.touch_view().medal().position


static func _center(piece: TouchPiece) -> Vector2:
	return piece.hit_rect().get_center()


func test_lista_elegida_y_textos() -> Variant:
	var st := _isolate()
	_seed()
	var screen := _screen(1)
	var view := screen.touch_view()
	var err := ""
	if not view.visible or screen.classic_view().visible:
		err += "en táctil debe verse solo la vista táctil; "
	if screen.get_node_or_null("MenuTouchControls") != null:
		err += "sigue la palanca con OK y BACK; "
	var chosen := view.row_plate(1)
	if chosen.logical_rect().size.y != 32.0 or chosen.state() != TouchPlate.State.SELECTED:
		err += "la elegida no es dorada de 32 px; "
	if view.row_plate(2).logical_rect().size.y != 32.0 or view.row_plate(2).state() != TouchPlate.State.NORMAL:
		err += "las demás no son placas normales; "
	if view.row_texts(1) != ["1  FINAL FALL", "ACT 2", "HYPER"]:
		err += "textos de la elegida: %s; " % str(view.row_texts(1))
	if view.row_texts(0) != ["NO SAVE", "FREE PLAY"] or view.row_texts(2) != ["2  COMPLETE", "HYPER"] \
			or view.row_texts(3) != ["3  NEW GAME"]:
		err += "textos: %s %s %s; " % [str(view.row_texts(0)), str(view.row_texts(2)), str(view.row_texts(3))]
	var emeralds := view.row_emeralds(1)
	if emeralds.size() != 7 or emeralds[0] == emeralds[2] or emeralds[2] != emeralds[6]:
		err += "faltan las siete esmeraldas de la partida; "
	if view.row_portrait(1).texture == null or not view.row_portrait(1).visible:
		err += "sin retrato; "
	# Tocar otra placa la elige y no la arranca.
	_press_release(screen, view.row_hit_rect(3).get_center())
	err += _heard("elegir fila", CURSOR)
	view.advance(1.0)
	if screen.selected_column != 3 or screen.phase != DataSelectScreen.Phase.BROWSE:
		err += "tocar placa: columna %d fase %d; " % [screen.selected_column, screen.phase]
	_press_release(screen, view.row_hit_rect(3).get_center())
	err += _heard("fila ya elegida", "")
	view.advance(1.0)
	if screen.phase != DataSelectScreen.Phase.BROWSE:
		err += "tocar la elegida arranca; "
	_restore(st, screen)
	return true if err == "" else err


func test_arrastre_inercia_y_elegida_entera() -> Variant:
	var st := _isolate()
	_seed()
	var screen := _screen(1)
	var view := screen.touch_view()
	var err := ""
	var list := view.list_rect()
	var from := Vector2(list.get_center().x, list.end.y - 10)
	var to := from - Vector2(0, 40)
	screen.handle_input(_touch(from, true))
	for i in 8:
		view.advance(STEP)
		screen.handle_input(_drag(from - Vector2(0, 5 * (i + 1))))
	screen.handle_input(_touch(to, false))
	var released := view.scroll_position()
	var positions: Array[float] = []
	for _i in 6:
		view.advance(STEP)
		positions.append(view.scroll_position())
	if not (released > 30.0 and positions[0] > released and positions[5] > positions[2]
			and positions[2] > positions[0]):
		err += "sin inercia: %s %s; " % [str(released), str(positions)]
	if screen.selected_column != 1:
		err += "arrastrar cambió la elegida; "
	var rect := view.row_hit_rect(1)
	if rect.size.y != 32.0 or not list.encloses(rect):
		err += "la elegida no se ve entera: %s en %s; " % [str(rect), str(list)]
	err += _heard("desplazar", "")
	view.advance(2.0)
	# Al elegir una fila que no se ve, la lista va hasta ella con recorrido.
	var before := view.scroll_position()
	screen.selected_column = 0
	screen._refresh_all()
	view.advance(STEP)
	var middle := view.scroll_position()
	view.advance(1.0)
	if not (middle < before and view.scroll_position() < middle):
		err += "la lista salta al elegir: %s %s %s; " % [str(before), str(middle), str(view.scroll_position())]
	_restore(st, screen)
	return true if err == "" else err


func test_play_y_medallon() -> Variant:
	var st := _isolate()
	_seed()
	var err := ""
	for case: Array in [[1, "play", START], [3, "play", NEW_GAME], [0, "medal", START]]:
		var screen := _screen(case[0])
		var view := screen.touch_view()
		var pos := _center(view.play_plate()) if case[1] == "play" else _medal_pos(screen)
		var launched: Array = []
		screen.session_launched.connect(func(slot: int, _s: String, _c: String) -> void: launched.append(slot))
		_press_release(screen, pos)
		err += _heard("jugar %d" % case[0], case[2] if case[0] == 1 else "ding_fix")
		if screen.phase != DataSelectScreen.Phase.BROWSE:
			err += "%d: actúa antes de parpadear; " % case[0]
		view.advance(0.3)
		if case[0] != 1:
			if screen.phase != DataSelectScreen.Phase.FORM_SELECT:
				err += "%d: no pregunta la forma; " % case[0]
			_press_release(screen, view.confirm_window().hit_rect(true).get_center())
			err += _heard("forma %d" % case[0], case[2])
			view.advance(0.3)
		err += _heard("tras el parpadeo %d" % case[0], "")
		if screen.phase != DataSelectScreen.Phase.FADE_OUT:
			err += "%d: no juega; " % case[0]
		for _i in DataSelectScreen.FADE_OUT_TICKS:
			screen.step()
		if case[0] != 1 and SaveStore.slot_form(SaveStore.get_slot(case[0])) != UserSettings.DoomsdayForm.SUPER:
			err += "%d: no guardó SUPER; " % case[0]
		if launched != [case[0]]:
			err += "%d: lanzó %s; " % [case[0], str(launched)]
		screen.free()
		GameAudio.shared().stop_all()
	_restore(st)
	return true if err == "" else err


func test_flechas_personaje_bloqueado_y_zona() -> Variant:
	var st := _isolate()
	GameProgress.force_debug_build = false
	_seed()
	var screen := _screen(3, VIEW, _locked_characters())
	var view := screen.touch_view()
	var err := ""
	if not view.arrow(1).visible or not view.medal_portrait().visible or view.medal_locked().visible:
		err += "ranura vacía: faltan flechas o personaje; "
	_press_release(screen, _center(view.arrow(1)))
	err += _heard("cambiar personaje", PICK)
	if str(screen.selected_character_for_column(3).get("id", "")) != "tails":
		err += "la flecha no cambia el personaje; "
	if not view.medal_locked().visible or view.play_plate().state() != TouchPlate.State.LOCKED:
		err += "personaje no listo sin apagar; "
	if view.row_texts(3) != ["3  NEW GAME", "TAILS"]:
		err += "placa: %s; " % str(view.row_texts(3))
	_tap(screen, _center(view.play_plate()))
	_tap(screen, _medal_pos(screen))
	err += _heard("PLAY bloqueado", "")
	if screen.phase != DataSelectScreen.Phase.BROWSE or bool(SaveStore.get_slot(3).get("occupied", false)):
		err += "PLAY bloqueado jugó; "
	_tap(screen, Vector2(VIEW.x - 2, 2))
	err += _heard("toque fuera", "")
	# Partida completada: las flechas cambian la zona y su nombre sale en el medallón.
	_press_release(screen, view.row_hit_rect(2).get_center())
	view.advance(1.0)
	GameAudio.shared().stop_effects(true)
	var zone := screen.selected_zone_index_for_slot(2)
	_press_release(screen, _center(view.arrow(1)))
	err += _heard("cambiar zona", PICK)
	if screen.selected_zone_index_for_slot(2) != zone + 1:
		err += "la flecha no cambia la zona; "
	if not view.medal_locked().visible or view.medal_locked().text != str(ActCatalog.ZONES[zone + 1]["nombre"]):
		err += "sin nombre de zona en medallón: %s; " % view.medal_locked().text
	# Partida incompleta: sin flechas.
	screen.free()
	SaveStore.new_game(4, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({"zone_id": "the_doomsday", "max_zone_index": 0})
	screen = _screen(4)
	if screen.touch_view().arrow(1).visible:
		err += "flechas en partida incompleta; "
	screen.free()
	# Un solo personaje: sin flechas en ranura vacía.
	screen = DATA_SELECT.instantiate()
	screen.auto_change_scene = false
	screen.setup(VIEW, true, null, 5, [CharacterCatalog.CHARACTERS[0]])
	if screen.touch_view().arrow(1).visible:
		err += "flechas con un solo personaje; "
	_restore(st, screen)
	return true if err == "" else err


func test_borrar_no_yes_y_volver() -> Variant:
	var st := _isolate()
	_seed()
	var screen := _screen(3)
	var view := screen.touch_view()
	var err := ""
	_tap(screen, _center(view.delete_plate()))
	err += _heard("DELETE en ranura vacía", "")
	if screen.phase != DataSelectScreen.Phase.BROWSE or view.delete_plate().state() != TouchPlate.State.LOCKED:
		err += "DELETE activo sin partida; "
	screen.free()
	screen = _screen(1)
	view = screen.touch_view()
	_press_release(screen, _center(view.delete_plate()))
	err += _heard("DELETE", ACCEPT)
	view.advance(0.3)
	var window := view.confirm_window()
	if not window.visible or screen.phase != DataSelectScreen.Phase.DELETE_CONFIRM or screen.confirm_choice != 0:
		err += "sin ventana con foco en NO; "
	if window.plate(false).state() != TouchPlate.State.NORMAL:
		err += "NO se ve elegido sin mando; "
	_tap(screen, view.row_hit_rect(3).get_center())
	err += _heard("tocar detrás de la ventana", "")
	_press_release(screen, window.hit_rect(false).get_center())
	err += _heard("NO", ACCEPT)
	view.advance(0.3)
	err += _heard("tras NO", "")
	if window.visible or screen.phase != DataSelectScreen.Phase.BROWSE \
			or not bool(SaveStore.get_slot(1).get("occupied", false)):
		err += "NO mal: fase %d; " % screen.phase
	_tap(screen, _center(view.delete_plate()))
	GameAudio.shared().stop_effects(true)
	_press_release(screen, window.hit_rect(true).get_center())
	err += _heard("YES", ERASE)
	view.advance(0.3)
	err += _heard("tras YES", "")
	if bool(SaveStore.get_slot(1).get("occupied", true)) or screen.selected_column != 1 \
			or screen.phase != DataSelectScreen.Phase.BROWSE or view.row_texts(1)[0] != "1  NEW GAME":
		err += "YES no borró; "
	var requested: Array[String] = []
	screen.scene_requested.connect(func(p: String) -> void: requested.append(p))
	_press_release(screen, _center(view.back_button()))
	err += _heard("volver", ACCEPT)
	view.advance(0.3)
	err += _heard("tras volver", "")
	if requested != [MenuRoutes.MAIN_MENU_SCENE]:
		err += "volver: %s; " % str(requested)
	_restore(st, screen)
	return true if err == "" else err


func test_cambio_de_vista_cancelacion_y_boton_de_volumen() -> Variant:
	var st := _isolate()
	_seed()
	var screen := _screen(1)
	var view := screen.touch_view()
	var err := ""
	screen.handle_input(_key(KEY_VOLUMEUP))
	if not view.visible:
		err += "el volumen cambia a la clásica; "
	# Perder el foco o cambiar de vista cancela: no borra ni juega.
	_press_release(screen, _center(view.play_plate()))
	view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	view.advance(0.3)
	screen.handle_input(_touch(_center(view.delete_plate()), true))
	if not view.delete_plate().is_pressed():
		err += "la pieza no se hunde; "
	view.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	screen.handle_input(_touch(_center(view.delete_plate()), false))
	view.advance(0.3)
	if screen.phase != DataSelectScreen.Phase.BROWSE:
		err += "el gesto cancelado actuó (fase %d); " % screen.phase
	# Con teclado vuelve la clásica con la misma selección.
	_press_release(screen, view.row_hit_rect(2).get_center())
	screen.handle_input(_key(KEY_F1))
	if view.visible or not screen.classic_view().visible:
		err += "con teclado no vuelve la clásica; "
	if screen.selected_column != 2 or not is_equal_approx(screen.classic_view().camera_x_px(), screen.classic_view().target_camera_x_px()):
		err += "la clásica no conserva la selección; "
	GameAudio.shared().stop_effects(true)
	# El toque que cambia de vista no activa nada.
	_tap(screen, _center(view.play_plate()))
	err += _heard("toque que cambia de vista", "")
	if not view.visible or screen.phase != DataSelectScreen.Phase.BROWSE:
		err += "el primer toque actuó; "
	# Desde la columna DELETE o en modo borrado, la táctil enseña una ranura.
	screen.handle_input(_key(KEY_F1))
	screen.selected_column = DataSelectScreen.COL_DELETE
	_tap(screen, Vector2(1, 1))
	if view.selected_column() != 2 or screen.selected_column != DataSelectScreen.COL_DELETE:
		err += "columna DELETE: vista %d pantalla %d; " % [view.selected_column(), screen.selected_column]
	_restore(st, screen)
	return true if err == "" else err


func test_cuatro_vistas_sin_salirse_ni_pisarse() -> Variant:
	var st := _isolate()
	_seed()
	var err := ""
	for width: int in WIDTHS:
		for column: int in [1, 3]:
			var view_size := Vector2i(width, 240)
			var screen := _screen(column, view_size)
			var view := screen.touch_view()
			var safe := Rect2(ScreenMode.safe_rect(view_size))
			var rects := view.occupied_rects()
			for i in rects.size():
				if not safe.encloses(rects[i]):
					err += "%d: %s fuera de %s; " % [width, str(rects[i]), str(safe)]
				if rects[i].size.x < 28.0 or rects[i].size.y < 28.0:
					err += "%d: zona pequeña %s; " % [width, str(rects[i])]
				for j in range(i + 1, rects.size()):
					if rects[i].intersects(rects[j]):
						err += "%d: %s pisa %s; " % [width, str(rects[i]), str(rects[j])]
			if view.list_rect().position.y < float(screen.header().bottom_y()):
				err += "%d: la lista pisa el encabezado; " % width
			# Ningún texto de la placa se sale ni pisa a otro.
			for row in 5:
				var root := view.row_plate(row).get_parent()
				var texts: Array[Rect2] = []
				for child in root.get_children():
					var text := child as UiText
					if text != null and text.visible:
						texts.append(Rect2(text.position + Vector2(text.align_offset_x(), 0),
								Vector2(UiText.text_width(text.text), UiStyle.glyph_height())))
				for i in texts.size():
					if texts[i].position.x < 0.0 or texts[i].end.x > view.row_plate(row).logical_rect().size.x:
						err += "%d fila %d: texto fuera %s; " % [width, row, str(texts[i])]
					for j in range(i + 1, texts.size()):
						if texts[i].intersects(texts[j]):
							err += "%d fila %d: textos pisados; " % [width, row]
			screen.free()
	_restore(st)
	return true if err == "" else err


## A336: con la pregunta abierta, volver la cierra y no sale de Data Select.
func test_volver_cierra_la_pregunta() -> Variant:
	var st := _isolate()
	var err := ""
	for width: int in [320, 427, 533]:
		_seed()
		for case: Array in [[3, "forma"], [1, "borrar"]]:
			var screen := _screen(case[0], Vector2i(width, 240))
			var view := screen.touch_view()
			var asked: Array = []
			screen.scene_requested.connect(func(p: String) -> void: asked.append(p))
			_tap(screen, _center(view.play_plate() if case[0] == 3 else view.delete_plate()))
			var what := "%s %d" % [case[1], width]
			if not view.confirm_window().visible:
				err += "%s: no pregunta; " % what
			if view.confirm_window().panel_rect().intersects(view.back_button().hit_rect()):
				err += "%s: la ventana pisa el botón; " % what
			if view.back_button().get_index() < view.confirm_window().get_index():
				err += "%s: el botón queda debajo; " % what
			_heard("abrir", "")
			_press_release(screen, _center(view.back_button()))
			err += _heard(what, ACCEPT)
			view.advance(0.3)
			err += _heard("tras el parpadeo, " + what, "")
			if view.confirm_window().visible or screen.phase != DataSelectScreen.Phase.BROWSE or not asked.is_empty():
				err += "%s: no volvió a la lista; " % what
			if bool(SaveStore.get_slot(3).get("occupied", false)) or not bool(SaveStore.get_slot(1).get("occupied", false)):
				err += "%s: cambió las partidas; " % what
			_tap(screen, _center(view.back_button()))
			if asked.size() != 1:
				err += "%s: el segundo toque no sale al menú; " % what
			screen.free()
	_restore(st)
	return true if err == "" else err
