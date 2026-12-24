extends RefCounted
## A211: pausa táctil (PauseTouchView, TiltedImage y su unión con PauseMenu).

const FF2 := preload("res://levels/final_fall/act_2/final_fall_2.tscn")
const CONFIG := "user://test_a211_settings.cfg"
const VIEW := Vector2i(520, 240)
const WIDTHS: Array[int] = [320, 384, 427, 520]


static func _isolate(mobile := true) -> Dictionary:
	var state := {"config": ScreenMode.config_path}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = true
	UiInputHints.reset_runtime_state()
	MenuRoutes.reset_character_session()
	GameAudio.shared().stop_all()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	return state


static func _restore(state: Dictionary, node: Node = null) -> void:
	if node != null:
		node.free()
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config"])
	ScreenMode.screen_size_override = Vector2i.ZERO
	ScreenMode.safe_area_override = Rect2i()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	MenuRoutes.reset_character_session()
	GameAudio.shared().stop_all()
	Input.action_release(&"jump")
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)


## Menú suelto; counts lleva [opened, resumed, restart, exit, checkpoint].
static func _menu(counts: Array, view := VIEW, checkpoint := PauseMenu.Checkpoint.READY) -> PauseMenu:
	var menu := PauseMenu.new()
	menu.title_texture_path = LevelPause.TITLE_TEXTURE
	menu.zone_label = "FINAL FALL"
	menu.act_label = "ACT 2"
	menu.checkpoint_state = func() -> int: return checkpoint
	menu.options_factory = func() -> Node2D: return PauseOptionsPanel.new()
	menu.setup(view, UserSettings.active(), TouchAvailability.is_mobile())
	counts.resize(5)
	counts.fill(0)
	menu.opened.connect(func() -> void: counts[0] += 1)
	menu.resumed.connect(func() -> void: counts[1] += 1)
	menu.restart_requested.connect(func() -> void: counts[2] += 1)
	menu.exit_requested.connect(func() -> void: counts[3] += 1)
	menu.checkpoint_requested.connect(func() -> void: counts[4] += 1)
	return menu


static func _event(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _tap(menu: PauseMenu, pos: Vector2) -> void:
	menu.handle_input(_event(pos, true))
	menu.handle_input(_event(pos, false))
	# Deja acabar el parpadeo (A224).
	menu.touch_view().advance(0.3)


static func _key(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	return ev


static func _settle(menu: PauseMenu) -> void:
	menu.touch_view().advance(1.0)


func test_animacion_de_entrada_y_salida() -> Variant:
	var state := _isolate()
	var counts: Array = []
	var menu := _menu(counts)
	var view := menu.touch_view()
	var err := ""
	var full := PackedVector2Array([Vector2.ZERO, Vector2(520, 0), Vector2(520, 240), Vector2(0, 240)])

	menu.open()
	if menu.open() or counts[0] != 1:
		err = "doble apertura"
	elif view.phase() != PauseTouchView.Phase.OPENING or view.image_node().quad() != full:
		err = "no empieza a pantalla completa: %s" % str(view.image_node().quad())
	elif view.plate("continue").position.x >= 0:
		err = "las placas no entran por la izquierda"
	if err == "":
		view.advance(0.12)
		if view.plate("continue").position.x <= view.plate("exit").position.x:
			err = "las placas no entran escalonadas"
		# Un toque a media entrada no hace nada ni deja nada pulsado.
		var at := menu.row_hit_rect("continue").get_center()
		menu.handle_input(_event(at, true))
		view.advance(1.0)
		menu.handle_input(_event(at, false))
		if err == "" and (view.phase() != PauseTouchView.Phase.SHOWN or menu.is_closing() or counts[1] != 0):
			err = "el toque durante la entrada hizo algo"
	if err == "" and (view.image_node().quad() == full or view.thumbnail_rect().get_center().x < 260):
		err = "la miniatura no quedó a la derecha"
	if err == "" and (view.plate("continue").position.x < 0 or view.plate("continue").position.x > 60):
		err = "placas fuera de su sitio"
	if err == "":
		_tap(menu, menu.row_hit_rect("continue").get_center())
		view.advance(0.2)
		if counts[1] != 0 or not menu.is_open() or view.phase() != PauseTouchView.Phase.CLOSING:
			err = "se reanudó antes de acabar la salida"
		elif menu.open():
			err = "se volvió a abrir a media salida"
		else:
			menu.handle_input(_key(KEY_ESCAPE))
			_tap(menu, view.plate_hit_rect("exit").get_center())
			view.advance(0.1)
			if counts[1] != 1 or menu.is_open() or view.visible or menu.screen() != PauseMenu.Screen.CLOSED:
				err = "salida: resumed=%d abierta=%s" % [counts[1], menu.is_open()]
	# Abrir y cerrar sin esperar.
	if err == "":
		menu.open()
		menu.close()
		menu.close()
		view.advance(1.0)
		if menu.is_open() or counts[1] != 2 or counts[0] != 2:
			err = "apertura y cierre rápidos: %s" % str(counts)
	_restore(state, menu)
	return true if err == "" else err


func test_partida_congelada_y_controles_ocultos() -> Variant:
	var state := _isolate()
	var scene: Node2D = FF2.instantiate()
	scene.setup(VIEW, true, ReplayInput.new())
	var pause := LevelPause.attach(scene)
	pause.auto_change_scene = false
	var menu := pause.menu
	var touch: TouchControls = scene.touch_controls
	var level: Level = scene.level
	touch.apply_settings()
	var err := ""
	if not touch.visible:
		err = "sin controles antes de pausar"
	menu.open()
	if err == "" and (touch.visible or menu.touch_controls().visible):
		err = "palanca o controles visibles en la pausa"
	_settle(menu)
	if err == "" and menu.touch_view().place_texts() != ["FINAL FALL  ACT 2"]:
		err = "zona y acto: %s" % str(menu.touch_view().place_texts())
	if err == "":
		_tap(menu, menu.touch_view().thumbnail_rect().get_center())
		menu.touch_view().advance(0.2)
		if level.process_mode != Node.PROCESS_MODE_DISABLED or touch.visible \
				or not GameAudio.shared().music_paused():
			err = "se descongeló antes de acabar la salida"
	if err == "":
		menu.touch_view().advance(0.1)
		if level.process_mode == Node.PROCESS_MODE_DISABLED or not touch.visible \
				or GameAudio.shared().music_paused():
			err = "al acabar no se reanudó ni volvieron los controles"
	_restore(state, scene)
	return true if err == "" else err


func test_placas_confirmacion_y_opciones() -> Variant:
	var state := _isolate()
	var counts: Array = []
	var menu := _menu(counts)
	var view := menu.touch_view()
	var err := ""
	menu.open()
	_settle(menu)
	if not (view.get_node("Plates/Label_continue") is TouchTitle) \
			or not (view.get_node("Plates/Label_restart") is UiText):
		err = "CONTINUE debe ir con TouchTitle y el resto con UiText"
	var tops: Array[float] = []
	for id: String in ["continue", "restart", "checkpoint", "options", "exit"]:
		tops.append(view.plate(id).position.y)
	var sorted := tops.duplicate()
	sorted.sort()
	if err == "" and tops != sorted:
		err = "orden de las placas: %s" % str(tops)
	# Una tecla pasa a la vista clásica y recorre su orden; un toque vuelve.
	menu.handle_input(_key(KEY_DOWN))
	if err == "" and (view.is_active() or menu.selected_id() != menu.row_ids()[1]):
		err = "abajo desde CONTINUE fue a %s (táctil=%s)" % [menu.selected_id(), str(view.is_active())]
	menu.handle_input(_event(Vector2(3, 3), true))
	menu.handle_input(_event(Vector2(3, 3), false))
	_settle(menu)
	for id: String in ["restart", "exit"]:
		if err != "":
			break
		_tap(menu, menu.row_hit_rect(id).get_center())
		if menu.screen() != PauseMenu.Screen.CONFIRM or menu.confirm_is_yes():
			err = "%s: sin confirmación con NO" % id
		elif view.answer_plate(false).state() != TouchPlate.State.NORMAL \
				or view.answer_plate(true).state() != TouchPlate.State.RED:
			err = "%s: NO no es normal o YES no es rojo" % id
		else:
			_tap(menu, Vector2(3, 3))
			_tap(menu, view.plate_hit_rect("continue").get_center())
			if menu.screen() != PauseMenu.Screen.CONFIRM:
				err = "%s: tocar fuera hizo algo" % id
			_tap(menu, menu.answer_hit_rect(false).get_center())
			if err == "" and (menu.screen() != PauseMenu.Screen.MAIN or menu.selected_id() != id):
				err = "%s: NO no volvió" % id
	if err == "":
		_tap(menu, menu.row_hit_rect("options").get_center())
		if menu.screen() != PauseMenu.Screen.OPTIONS or view.visible or menu.options_panel() == null \
				or menu.touch_controls().visible or not menu.options_panel().is_touch_view():
			err = "OPTIONS no abrió la vista táctil"
		else:
			# «Atrás» de Android: sale de OPTIONS sin cambiar de vista.
			menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			if not view.visible or view.phase() != PauseTouchView.Phase.SHOWN \
					or menu.touch_controls().visible or menu.selected_id() != "options":
				err = "al volver de OPTIONS no está la vista táctil colocada"
	if err == "":
		_tap(menu, menu.row_hit_rect("exit").get_center())
		_tap(menu, menu.answer_hit_rect(true).get_center())
		if counts[3] != 1 or menu.screen() != PauseMenu.Screen.DONE:
			err = "YES no salió"
	_restore(state, menu)
	return true if err == "" else err


func test_checkpoint_bloqueado_oculto_y_listo() -> Variant:
	var state := _isolate()
	var counts: Array = []
	var err := ""
	var menu := _menu(counts, VIEW, PauseMenu.Checkpoint.LOCKED)
	menu.open()
	_settle(menu)
	_tap(menu, menu.row_hit_rect("checkpoint").get_center())
	if menu.touch_view().plate("checkpoint").state() != TouchPlate.State.LOCKED or counts[4] != 0:
		err = "CHECKPOINT bloqueado respondió"
	var last := menu.touch_view().plate("exit").position.y
	menu.free()

	menu = _menu(counts, VIEW, PauseMenu.Checkpoint.HIDDEN)
	menu.open()
	_settle(menu)
	var view := menu.touch_view()
	var gaps: Array[float] = []
	var previous := -1.0
	for id: String in ["continue", "restart", "options", "exit"]:
		if previous >= 0:
			gaps.append(view.plate(id).position.y - previous)
		previous = view.plate(id).position.y
	if err == "" and (menu.row_ids().size() != 4 or view.plate("checkpoint").visible
			or previous != last or gaps.max() - gaps.min() > 1.0):
		err = "las cuatro placas no se reparten: %s" % str(gaps)
	menu.free()

	menu = _menu(counts)
	menu.open()
	_settle(menu)
	_tap(menu, menu.row_hit_rect("checkpoint").get_center())
	if err == "" and (counts[4] != 1 or counts[1] != 1 or menu.is_open()):
		err = "CHECKPOINT no reapareció y cerró: %s" % str(counts)
	_restore(state, menu)
	return true if err == "" else err


func test_cambio_de_entrada_y_primer_toque() -> Variant:
	var state := _isolate(false)
	var counts: Array = []
	var menu := _menu(counts)
	var view := menu.touch_view()
	var err := ""
	menu.open()
	if view.visible or not menu.classic_view().row_text("continue").visible:
		err = "con teclado debe salir la pausa de siempre"
	menu.handle_input(_key(KEY_DOWN))
	var chosen := menu.selected_id()
	# Primer toque, justo encima de RESTART: solo cambia de vista.
	_tap(menu, menu.row_hit_rect("restart").get_center())
	if err == "" and (not view.visible or menu.screen() != PauseMenu.Screen.MAIN
			or menu.selected_id() != chosen or menu.classic_view().row_text("continue").visible):
		err = "primer toque: pantalla %d opción %s" % [menu.screen(), menu.selected_id()]
	if err == "" and menu.touch_controls().visible:
		err = "salen la palanca u OK y BACK"
	view.show_cursor = true
	if err == "" and view.plate(chosen).state() != TouchPlate.State.SELECTED:
		err = "no conservó la opción al pasar a táctil"
	if err == "":
		menu.handle_input(_key(KEY_DOWN))
		chosen = menu.selected_id()
		if view.visible or not menu.classic_view().row_text(chosen).selected or not menu.classic_view().row_text(chosen).visible:
			err = "no volvió a la pausa de siempre con la opción"
	if err == "":
		_tap(menu, Vector2(3, 3))
		# A221: sin mando forzado el menú apaga el cursor; la opción se conserva.
		view.show_cursor = true
		if not view.visible or view.plate(chosen).state() != TouchPlate.State.SELECTED:
			err = "no volvió a táctil"
	_restore(state, menu)
	return true if err == "" else err


func test_atras_de_android_y_perdida_de_foco() -> Variant:
	var state := _isolate()
	var counts: Array = []
	var menu := _menu(counts)
	var view := menu.touch_view()
	var err := ""
	menu.open()
	_settle(menu)
	var at := menu.row_hit_rect("restart").get_center()
	menu.handle_input(_event(at, true))
	view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	menu.handle_input(_event(at, false))
	if menu.screen() != PauseMenu.Screen.MAIN or view.plate("restart").is_pressed():
		err = "perder el foco no canceló el gesto"
	_tap(menu, at)
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if err == "" and menu.screen() != PauseMenu.Screen.MAIN:
		err = "atrás no cerró la confirmación"
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_settle(menu)
	if err == "" and (menu.is_open() or counts[1] != 1):
		err = "atrás no continuó"
	_restore(state, menu)
	return true if err == "" else err


func test_cabe_en_todas_las_vistas() -> Variant:
	var state := _isolate()
	var err := ""
	var widths_of_mini: Array[float] = []
	for width: int in WIDTHS:
		for inset: int in [0, 24]:
			if err != "":
				break
			var view_size := Vector2i(width, 240)
			# 320 es una vista fija, sin área segura.
			if inset > 0 and width == 320:
				continue
			if inset > 0:
				ScreenMode.screen_size_override = view_size * 4
				ScreenMode.safe_area_override = Rect2i(Vector2i(inset, 4) * 4,
						Vector2i(width - 2 * inset, 228) * 4)
				ScreenMode.select(ScreenMode.Aspect.ASPECT_AUTO)
			else:
				ScreenMode.safe_area_override = Rect2i()
				ScreenMode.select(ScreenMode.DEFAULT_ASPECT)
			var safe := Rect2(ScreenMode.safe_rect(view_size))
			var counts: Array = []
			var menu := _menu(counts, view_size)
			menu.zone_label = "ROBOTIC RESORT"
			menu.open()
			_settle(menu)
			var view := menu.touch_view()
			var zones: Array[Rect2] = [view.thumbnail_rect()]
			for id in menu.row_ids():
				zones.append(menu.row_hit_rect(id))
			var all := zones.duplicate()
			all.append_array(view.place_rects())
			var where := "%d margen %d" % [width, inset]
			for i in all.size():
				if not safe.encloses(all[i]):
					err = "%s: %s fuera de %s" % [where, str(all[i]), str(safe)]
				for j in range(i + 1, all.size()):
					if all[i].intersects(all[j]):
						err = "%s: %s pisa %s" % [where, str(all[i]), str(all[j])]
			for zone in zones:
				if zone.size.x < 28 or zone.size.y < 28:
					err = "%s: zona pequeña %s" % [where, str(zone)]
			if inset == 0:
				widths_of_mini.append(view.thumbnail_rect().size.x)
				if view.plate("exit").logical_rect().size.x != PauseTouchView.PLATE_WIDTH:
					err = "%s: se redujeron las placas" % where
			_tap(menu, menu.row_hit_rect("exit").get_center())
			for yes: bool in [false, true]:
				var answer := menu.answer_hit_rect(yes)
				if not safe.encloses(answer) or answer.size.y < 28:
					err = "%s: respuesta %s" % [where, str(answer)]
			if not view.background().covers_view(view_size):
				err = "%s: fondo incompleto" % where
			menu.free()
	if err == "" and not (widths_of_mini[0] < widths_of_mini[1] and widths_of_mini[1] < widths_of_mini[3]):
		err = "la miniatura no se reduce: %s" % str(widths_of_mini)
	_restore(state)
	return true if err == "" else err


func test_imagen_una_vez_y_sin_imagen() -> Variant:
	var state := _isolate()
	var counts: Array = []
	var menu := _menu(counts)
	var view := menu.touch_view()
	var err := ""
	menu.open()
	_settle(menu)
	if view.image_node().texture() != null:
		err = "en headless no debe haber imagen"
	menu.close()
	_settle(menu)
	var taken: Array = []
	view.snapshot_source = func() -> Image:
		taken.append(1)
		return Image.create(520, 240, false, Image.FORMAT_RGBA8)
	menu.open()
	_settle(menu)
	_tap(menu, menu.row_hit_rect("options").get_center())
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	view.advance(1.0)
	if err == "" and (taken.size() != 1 or view.image_node().texture() == null):
		err = "imagen tomada %d veces" % taken.size()
	menu.close()
	_settle(menu)
	menu.open()
	if err == "" and taken.size() != 2:
		err = "la segunda apertura no tomó otra imagen"
	_restore(state, menu)
	return true if err == "" else err


func test_perspectiva_sin_costura() -> Variant:
	var quad := PackedVector2Array([Vector2(262, 72), Vector2(494, 60), Vector2(494, 176), Vector2(262, 164)])
	var corners := [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]
	for i in 4:
		var uv := TiltedImage.uv_at(quad, quad[i])
		if uv.distance_to(corners[i]) > 0.001:
			return "esquina %d: %s" % [i, str(uv)]
	# Las diagonales se cortan en el centro de la imagen, no en el promedio.
	var cross: Vector2 = Geometry2D.segment_intersects_segment(quad[0], quad[2], quad[1], quad[3])
	var middle := TiltedImage.uv_at(quad, cross)
	if middle.distance_to(Vector2(0.5, 0.5)) > 0.001:
		return "sin perspectiva: %s" % str(middle)
	# El lado cercano (más alto) ocupa más que la mitad.
	if TiltedImage.uv_at(quad, Vector2(378, 118)).x >= 0.5 - 0.001 and cross.x >= 378:
		return "perspectiva invertida"
	return true
