extends RefCounted
## A218: Options táctil dentro de la pausa (reutiliza OptionsTouchView y
## OptionRows, mismos tabs/filas que OptionsScreen, SCREEN SIZE en vivo,
## editores sobre la partida, sonidos, mando en vivo y botones del teléfono).

const CONFIG := "user://test_a218_settings.cfg"
const VIEWS: Array[Vector2i] = [
	Vector2i(320, 240), Vector2i(384, 240), Vector2i(426, 240), Vector2i(520, 240),
]
const WIDE := Vector2i(426, 240)
const FF1 := preload("res://levels/final_fall/final_fall_1.tscn")
const CURSOR := MenuAudio.SND_CURSOR
const ACCEPT := MenuAudio.SND_ACCEPT
const TOGGLE := MenuAudio.SND_TOGGLE


static func _isolate(mobile := true, pads: Array = []) -> Dictionary:
	var state := {"config": ScreenMode.config_path, "selected": ScreenMode.selected}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.screen_size_override = Vector2i.ZERO
	ScreenMode.safe_area_override = Rect2i()
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	UiInputHints.reset_runtime_state()
	TouchAvailability.force_gamepad = not pads.is_empty()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	MenuAudio.enter()
	GameAudio.shared().stop_all()
	return state


static func _restore(state: Dictionary, node: Node = null) -> void:
	if node != null:
		node.free()
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config"])
	ScreenMode.selected = state["selected"]
	ScreenMode.screen_size_override = Vector2i.ZERO
	ScreenMode.safe_area_override = Rect2i()
	TouchAvailability.force_gamepad = null
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameAudio.shared().stop_all()
	Input.action_release(&"jump")
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


static func _touch(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _drag(pos: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	return ev


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


static func _joy(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _pause_menu(view := WIDE, mobile := true) -> PauseMenu:
	var menu := PauseMenu.new()
	menu.title_texture_path = LevelPause.TITLE_TEXTURE
	menu.zone_label = "FINAL FALL"
	menu.act_label = "ACT 1"
	menu.options_factory = func() -> Node2D:
		var p := PauseOptionsPanel.new()
		p.config_path = CONFIG
		return p
	menu.setup(view, UserSettings.active(), mobile)
	return menu


static func _open_touch_options(menu: PauseMenu) -> PauseOptionsPanel:
	menu.open()
	menu.touch_view().advance(1.0)
	var at := menu.row_hit_rect("options").get_center()
	menu.handle_input(_touch(at))
	menu.handle_input(_touch(at, false))
	menu.touch_view().advance(1.0)
	GameAudio.shared().stop_effects(true)
	return menu.options_panel() as PauseOptionsPanel


static func _tap(menu: PauseMenu, panel: PauseOptionsPanel, pos: Vector2) -> void:
	menu.handle_input(_touch(pos))
	menu.handle_input(_touch(pos, false))
	if panel != null and is_instance_valid(panel) and panel.touch_view() != null:
		panel.touch_view().advance(1.0)


static func _tab(menu: PauseMenu, panel: PauseOptionsPanel, index: int) -> void:
	_tap(menu, panel, panel.touch_view().tab_rect(index).get_center())


static func _row(panel: PauseOptionsPanel, id: String) -> Vector2:
	return panel.touch_view().row_rect(id).get_center()


static func _heard(what: String, want: String) -> String:
	var audio := GameAudio.shared()
	var total := audio.active_effect_count()
	var matches := audio.sample_count(want) if want != "" else 0
	audio.stop_effects(true)
	var expected := 0 if want == "" else 1
	if total == expected and matches == expected:
		return ""
	return "%s: se esperaba '%s', efectos=%d de esa muestra=%d; " % [what, want, total, matches]


static func _result(err: String) -> Variant:
	return true if err == "" else err


static func _zones(panel: PauseOptionsPanel, view_size: Vector2i, where: String) -> String:
	var view := panel.touch_view()
	var safe := Rect2(ScreenMode.safe_rect(view_size))
	var zones: Array[Rect2] = [view.back_button().hit_rect()]
	for i in panel.visible_tab_ids().size():
		zones.append(view.tab_rect(i))
	for id in view.row_ids():
		var row := view.row_rect(id)
		if not row.has_area():
			continue
		zones.append(row)
		for delta: int in [-1, 1]:
			var arrow := view.arrow_rect(id, delta)
			if arrow.has_area() and (arrow.size.x < 28 or arrow.size.y < 28 or not row.encloses(arrow)):
				return "%s: flecha de %s mal %s" % [where, id, str(arrow)]
		if view.arrow_rect(id, -1).has_area() \
				and view.arrow_rect(id, -1).intersects(view.arrow_rect(id, 1)):
			return "%s: flechas de %s solapadas" % [where, id]
		var bar := view.bar_rect(id)
		if bar.has_area() and not row.encloses(bar):
			return "%s: barra de %s fuera de su fila" % [where, id]
		var label := view.row_label(id)
		if label.position.x + UiText.text_width(label.text) > row.size.x:
			return "%s: rótulo de %s cortado" % [where, id]
	for i in zones.size():
		if not safe.encloses(zones[i]):
			return "%s: zona fuera %s" % [where, str(zones[i])]
		if zones[i].size.x < 28 or zones[i].size.y < 28:
			return "%s: zona pequeña %s" % [where, str(zones[i])]
		for j in range(i + 1, zones.size()):
			if zones[i].intersects(zones[j]):
				return "%s: solape %s %s" % [where, str(zones[i]), str(zones[j])]
	return ""


func test_pestanas_y_filas_identicas_a_options() -> Variant:
	var state := _isolate(true, [0])
	var err := ""
	for pads: Array in [[], [0]]:
		TouchAvailability.force_gamepad = not pads.is_empty()
		var opt := OptionsScreen.new()
		opt.auto_step = false
		opt.auto_change_scene = false
		opt.setup(WIDE, true, UserSettings.active(), CONFIG)
		var menu := _pause_menu(WIDE, true)
		var panel := _open_touch_options(menu)
		if panel == null or not panel.is_touch_view():
			err += "pausa no abrió vista táctil; "
		elif opt.visible_tab_ids() != panel.visible_tab_ids():
			err += "pestañas distintas: %s vs %s; " % [str(opt.visible_tab_ids()), str(panel.visible_tab_ids())]
		else:
			for i in opt.visible_tab_ids().size():
				opt.handle_input(_touch(opt.touch_view().tab_rect(i).get_center()))
				opt.handle_input(_touch(opt.touch_view().tab_rect(i).get_center(), false))
				_tab(menu, panel, i)
				if opt.visible_row_ids() != panel.row_ids():
					err += "filas distintas en %s (pads=%s): %s vs %s; " % [
						opt.visible_tab_ids()[i], str(pads), str(opt.visible_row_ids()), str(panel.row_ids())
					]
			# Subpágina TOUCH CONTROLS idéntica (solo existe con mando).
			if not pads.is_empty():
				opt.handle_input(_touch(opt.touch_view().tab_rect(1).get_center()))
				opt.handle_input(_touch(opt.touch_view().tab_rect(1).get_center(), false))
				var otc := opt.touch_view().row_rect("touch_controls").get_center()
				opt.handle_input(_touch(otc))
				opt.handle_input(_touch(otc, false))
				opt.touch_view().advance(1.0)
				_tab(menu, panel, 1)
				_tap(menu, panel, _row(panel, "touch_controls"))
				if opt.visible_row_ids() != panel.row_ids():
					err += "TOUCH CONTROLS distinto: %s vs %s; " % [
						str(opt.visible_row_ids()), str(panel.row_ids())
					]
		menu.free()
		opt.free()
		if err != "":
			break
	_restore(state)
	return _result(err)


func test_cuatro_vistas_con_area_segura() -> Variant:
	var state := _isolate(true, [0])
	var err := ""
	for size in VIEWS:
		ScreenMode.selected = ScreenMode.Aspect.ASPECT_AUTO if size.x == 520 \
				else ScreenMode.aspect_for_width(size.x)
		if size.x == 520:
			ScreenMode.screen_size_override = size * 4
			ScreenMode.safe_area_override = Rect2i(Vector2i(24, 4) * 4, Vector2i(size.x - 48, 228) * 4)
		else:
			ScreenMode.screen_size_override = Vector2i.ZERO
			ScreenMode.safe_area_override = Rect2i()
		var menu := _pause_menu(size, true)
		var panel := _open_touch_options(menu)
		if panel == null or not panel.is_touch_view() or menu.touch_controls().visible:
			err += "%s: no se ve solo la vista táctil; " % str(size)
		elif not panel.background().covers_view(size):
			err += "%s: fondo incompleto; " % str(size)
		else:
			for page: String in ["video", "controls", "game", "engine", "touch"]:
				if err != "":
					break
				if page == "touch":
					_tab(menu, panel, 1)
					_tap(menu, panel, _row(panel, "touch_controls"))
					if not panel.in_touch_page():
						err += "%s: no abrió TOUCH CONTROLS; " % str(size)
						break
				else:
					_tab(menu, panel, panel.visible_tab_ids().find(page))
				var where := "%s %s" % [str(size), page]
				err += _zones(panel, size, where)
				if page == "engine":
					var zone := Rect2(panel.touch_view().panel_rect())
					var logo := panel.engine_tab().logo_rect()
					if not zone.encloses(logo) or absf(logo.get_center().x - zone.get_center().x) > 1.0:
						err += "%s: logo sin centrar %s en %s; " % [where, str(logo), str(zone)]
		menu.free()
		if err != "":
			break
	_restore(state)
	return _result(err)


func test_sonidos_y_volver_con_misma_imagen() -> Variant:
	var state := _isolate(true, [0])
	var menu := _pause_menu(WIDE, true)
	var taken: Array = []
	menu.touch_view().snapshot_source = func() -> Image:
		taken.append(1)
		return Image.create(WIDE.x, WIDE.y, false, Image.FORMAT_RGBA8)
	var panel := _open_touch_options(menu)
	var view := panel.touch_view()
	var s := UserSettings.active()
	var err := ""

	_tab(menu, panel, 0)
	err += _heard("pestaña abierta", CURSOR)
	_tap(menu, panel, view.arrow_rect("scaling", 1).get_center())
	err += _heard("flecha", CURSOR)
	var was := s.scanlines
	_tap(menu, panel, _row(panel, "scanlines"))
	err += _heard("interruptor", TOGGLE)
	if s.scanlines == was:
		err += "interruptor no cambió; "
	_tap(menu, panel, _row(panel, "scaling"))
	err += _heard("fila flechas fuera de flechas", "")

	_tab(menu, panel, 2)
	err += _heard("GAME", CURSOR)
	var bar := view.bar_rect("music_volume")
	var y := bar.get_center().y
	menu.handle_input(_touch(Vector2(bar.end.x - 9, y)))
	menu.handle_input(_drag(Vector2(bar.get_center().x, y)))
	err += _heard("arrastrando barra", "")
	menu.handle_input(_touch(Vector2(bar.get_center().x, y), false))
	err += _heard("soltar barra", CURSOR)
	if s.music_volume != 5:
		err += "volumen %d != 5; " % s.music_volume
	_tap(menu, panel, Vector2(view.bar_rect("music_volume").get_center().x, y))
	err += _heard("mismo valor barra", "")
	_tap(menu, panel, Vector2(1, 1))
	err += _heard("toque fuera", "")

	_tab(menu, panel, 1)
	err += _heard("CONTROLS", CURSOR)
	menu.handle_input(_touch(_row(panel, "touch_controls")))
	menu.handle_input(_touch(_row(panel, "touch_controls"), false))
	err += _heard("TOUCH CONTROLS al tocar", ACCEPT)
	if panel.in_touch_page():
		err += "abrió antes del parpadeo; "
	view.advance(1.0)
	if not panel.in_touch_page():
		err += "no abrió TOUCH CONTROLS; "
	view.reveal_row("stick_mode")
	view.advance(1.0)
	GameAudio.shared().stop_effects(true)
	_tap(menu, panel, view.arrow_rect("stick_mode", 1).get_center())
	err += _heard("STICK", CURSOR)
	_tap(menu, panel, view.back_button().position)
	err += _heard("volver de TOUCH CONTROLS", ACCEPT)
	if panel.in_touch_page() or panel.selected_tab != 1:
		err += "volver no regresó a CONTROLS; "

	# Captura de botón en vista táctil + cancelar tocando fuera + asignar + timeout.
	_tap(menu, panel, _row(panel, "up"))
	err += _heard("celda", ACCEPT)
	if not panel.is_capturing():
		err += "no empezó la captura; "
	_tap(menu, panel, Vector2(1, 1))
	err += _heard("cancelar tocando fuera", "")
	if panel.is_capturing():
		err += "tocar fuera no canceló; "
	_tap(menu, panel, _row(panel, "up"))
	err += _heard("celda otra vez", ACCEPT)
	menu.handle_input(_joy(JOY_BUTTON_Y))
	err += _heard("asignar", ACCEPT)
	if int(s.joy_bindings["up"]) != JOY_BUTTON_Y or not panel.is_touch_view():
		err += "no asignó o cambió de vista; "
	_tap(menu, panel, _row(panel, "up"))
	err += _heard("celda timeout", ACCEPT)
	for _i in OptionsControlsTab.CAPTURE_TIMEOUT_TICKS:
		menu.step()
	err += _heard("límite de tiempo", "")
	if panel.is_capturing():
		err += "timeout no canceló; "

	# Volver regresa a la pausa con OPTIONS elegida y la misma imagen congelada.
	_tap(menu, panel, view.back_button().position)
	err += _heard("volver a pausa", ACCEPT)
	if menu.screen() != PauseMenu.Screen.MAIN or menu.selected_id() != "options":
		err += "no volvió a pausa con OPTIONS; "
	if not menu.touch_view().visible or menu.touch_view().phase() != PauseTouchView.Phase.SHOWN:
		err += "vista táctil de pausa no colocada; "
	if taken.size() != 1 or menu.touch_view().image_node().texture() == null:
		err += "imagen congelada cambiada: tomas=%d; " % taken.size()

	# Atrás de Android en TOUCH CONTROLS vuelve a CONTROLS y luego a pausa.
	_tap(menu, null, menu.row_hit_rect("options").get_center())
	menu.touch_view().advance(1.0)
	panel = menu.options_panel() as PauseOptionsPanel
	_tab(menu, panel, 1)
	_tap(menu, panel, _row(panel, "touch_controls"))
	GameAudio.shared().stop_effects(true)
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	err += _heard("atrás Android TOUCH CONTROLS", ACCEPT)
	if panel.in_touch_page() or menu.screen() != PauseMenu.Screen.OPTIONS:
		err += "atrás Android no cerró TOUCH CONTROLS; "
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	err += _heard("atrás Android OPTIONS", ACCEPT)
	if menu.screen() != PauseMenu.Screen.MAIN or menu.selected_id() != "options" or taken.size() != 1:
		err += "atrás Android no volvió a pausa con la misma imagen; "

	_restore(state, menu)
	return _result(err)


func test_screen_size_y_cambios_en_nivel() -> Variant:
	var state := _isolate(true, [])
	ScreenMode.selected = ScreenMode.Aspect.ASPECT_16_9
	var scene: Node2D = FF1.instantiate()
	scene.setup(WIDE, true, ReplayInput.new())
	var level: Level = scene.level
	var player: Player = scene.player
	var pause := LevelPause.attach(scene)
	pause.auto_change_scene = false
	var menu: PauseMenu = pause.menu
	var s := UserSettings.active()
	var err := ""

	var px := player.pixel_x()
	var py := player.pixel_y()
	var panel := _open_touch_options(menu)
	panel.config_path = CONFIG
	var view := panel.touch_view()
	var before_aspect := s.aspect
	_tap(menu, panel, view.arrow_rect("screen_size", 1).get_center())
	var expected_view := ScreenMode.size_of(s.aspect)
	if s.aspect == before_aspect:
		err += "SCREEN SIZE no cambió; "
	if level.process_mode != Node.PROCESS_MODE_DISABLED:
		err += "la partida se descongeló; "
	if level.camera.screen_size() != expected_view or menu.view_size != expected_view \
			or (scene.touch_controls as TouchControls).view_size != expected_view:
		err += "no recolocó nivel/menú/controles: cam=%s menu=%s touch=%s want=%s; " % [
			str(level.camera.screen_size()), str(menu.view_size),
			str((scene.touch_controls as TouchControls).view_size), str(expected_view)
		]
	if player.pixel_x() != px or player.pixel_y() != py:
		err += "Sonic se movió en pausa; "

	# DOOMSDAY FORM y SUPER STARS se guardan igual que en el menú.
	_tab(menu, panel, 2)
	var df := s.doomsday_form
	var ss := s.super_stars
	_tap(menu, panel, view.arrow_rect("doomsday_form", 1).get_center())
	_tap(menu, panel, _row(panel, "super_stars"))
	var saved := UserSettings.new()
	saved.load_from(CONFIG)
	if saved.doomsday_form == df or saved.super_stars == ss:
		err += "DOOMSDAY FORM o SUPER STARS no se guardaron; "

	# Al continuar no salta la cámara ni se mueve Sonic.
	var cam_x := level.camera.cam_x
	var cam_y := level.camera.cam_y
	_tap(menu, panel, view.back_button().position)
	var cont_at := menu.row_hit_rect("continue").get_center()
	menu.handle_input(_touch(cont_at))
	menu.handle_input(_touch(cont_at, false))
	menu.touch_view().advance(1.0)
	menu.touch_view().advance(1.0)
	if menu.is_open() or level.process_mode == Node.PROCESS_MODE_DISABLED:
		err += "no reanudó; "
	level.tick()
	if absi(level.camera.cam_x - cam_x) > 1 or absi(level.camera.cam_y - cam_y) > 1:
		err += "la cámara saltó al continuar: %d,%d -> %d,%d; " % [cam_x, cam_y, level.camera.cam_x, level.camera.cam_y]
	if player.pixel_x() != px or player.pixel_y() != py:
		err += "Sonic se movió al continuar; "

	_restore(state, scene)
	return _result(err)


func test_editores_sobre_partida_en_vivo() -> Variant:
	var state := _isolate(true, [])
	var scene: Node2D = FF1.instantiate()
	scene.setup(WIDE, true, ReplayInput.new())
	var pause := LevelPause.attach(scene)
	pause.auto_change_scene = false
	var menu: PauseMenu = pause.menu
	var hud: LevelHud = scene.hud
	var err := ""

	var panel := _open_touch_options(menu)
	panel.config_path = CONFIG
	var view := panel.touch_view()
	_tab(menu, panel, 1)
	for mode: String in ["move_controls", "move_hud"]:
		if err != "":
			break
		view.reveal_row(mode)
		view.advance(1.0)
		GameAudio.shared().stop_effects(true)
		_tap(menu, panel, _row(panel, mode))
		err += _heard(mode, ACCEPT)
		var ed := panel.layout_editor()
		if ed == null or view.visible or panel.background().visible:
			err += "%s no abrió el editor sobre la partida; " % mode
			break
		if mode == "move_hud" and ed.preview_hud() != hud:
			err += "MOVE HUD no usa el HUD del nivel; "
		ed.cancel()
		if panel.layout_editor() != null or not panel.is_touch_view() or not view.row_ids().has(mode):
			err += "%s no volvió a CONTROLS; " % mode

	_restore(state, scene)
	return _result(err)


func test_mando_en_vivo_botones_telefono_y_cambio_de_vista() -> Variant:
	var state := _isolate(true, [])
	var s := UserSettings.active()
	var menu := _pause_menu(WIDE, true)
	var panel := _open_touch_options(menu)
	var view := panel.touch_view()
	var err := ""

	# Botón de volumen no cambia a la clásica y no se consume.
	if menu.handle_input(_key(KEY_VOLUMEUP)) or not panel.is_touch_view():
		err += "KEY_VOLUMEUP cambió de vista o se consumió; "

	# Sin mando: ajustes táctiles directos. Con mando en vivo: aparece la tabla.
	const DIRECT := preload("res://engine/tests/test_a217_options_tactil.gd").DIRECT_ROWS
	_tab(menu, panel, 1)
	if view.row_ids() != DIRECT:
		err += "sin mando: %s; " % str(view.row_ids())
	TouchAvailability.force_gamepad = true
	menu.step()
	if not view.row_ids().has("jump") or not view.row_ids().has("reset"):
		err += "al conectar mando no salió la tabla: %s; " % str(view.row_ids())

	# RESET del mando no borra teclas ni ajustes táctiles.
	s.rebind_key("up", KEY_I)
	s.touch_opacity = 40
	s.rebind_joy("up", JOY_BUTTON_Y)
	view.reveal_row("reset")
	view.advance(1.0)
	_tap(menu, panel, _row(panel, "reset"))
	if int(s.joy_bindings["up"]) == JOY_BUTTON_Y or int(s.key_bindings["up"]) != KEY_I \
			or s.touch_opacity != 40:
		err += "RESET mando tocó teclas o táctil; "

	# Desconectar mando durante captura: cancela y oculta tabla.
	view.reveal_row("jump")
	view.advance(1.0)
	_tap(menu, panel, _row(panel, "jump"))
	if not panel.is_capturing():
		err += "no empezó captura; "
	TouchAvailability.force_gamepad = false
	menu.step()
	if panel.is_capturing() or view.row_ids() != DIRECT:
		err += "al quitar mando: captura=%s filas=%s; " % [str(panel.is_capturing()), str(view.row_ids())]

	# Perder foco cancela el gesto.
	view.reveal_row("move_controls")
	view.advance(1.0)
	menu.handle_input(_touch(_row(panel, "move_controls")))
	view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	menu.handle_input(_touch(_row(panel, "move_controls"), false))
	view.advance(1.0)
	if panel.layout_editor() != null:
		err += "perder foco no canceló el gesto; "

	# Desde TOUCH CONTROLS a clásica: abre CONTROLS con su primera fila.
	TouchAvailability.force_gamepad = true
	menu.step()
	_tap(menu, panel, _row(panel, "touch_controls"))
	menu.handle_input(_joy(JOY_BUTTON_LEFT_STICK))
	if panel.is_touch_view() or panel.page != PauseOptionsPanel.Page.CONTROLS or panel.selected_row != 0:
		err += "TOUCH CONTROLS -> clásica: touch=%s page=%d row=%d; " % [
			str(panel.is_touch_view()), panel.page, panel.selected_row
		]
	if panel.controls_tab().cell_hit_rect("up", OptionsControlsTab.COL_KEYBOARD).has_area() \
			or not panel.row_ids().has("move_hud"):
		err += "clásica móvil CONTROLS mal: %s; " % str(panel.row_ids())

	# Primer toque desde la clásica solo cambia de vista sin activar nada.
	var at := view.tab_rect(0).get_center()
	_tap(menu, panel, at)
	if not panel.is_touch_view() or panel.selected_tab != 1:
		err += "primer toque activó pestaña %d; " % panel.selected_tab

	menu.free()

	# PC con pantalla táctil: clásica conserva teclado, táctil sin teclado.
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = true
	TouchAvailability.force_gamepad = false
	var pc := _pause_menu(WIDE, false)
	pc.open()
	pc.handle_input(_key(KEY_DOWN))
	pc.handle_input(_key(KEY_ENTER))
	var pc_panel := pc.options_panel() as PauseOptionsPanel
	pc_panel.show_page(PauseOptionsPanel.Page.CONTROLS)
	if not pc_panel.controls_tab().cell_hit_rect("up", OptionsControlsTab.COL_KEYBOARD).has_area():
		err += "PC perdió teclado; "
	pc.handle_input(_touch(Vector2(2, 2)))
	pc.handle_input(_touch(Vector2(2, 2), false))
	if not pc_panel.is_touch_view() or pc_panel.row_ids() != DIRECT:
		err += "PC táctil sin mando: %s; " % str(pc_panel.row_ids())

	_restore(state, pc)
	return _result(err)
