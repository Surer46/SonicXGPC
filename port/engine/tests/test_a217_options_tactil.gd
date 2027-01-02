extends RefCounted
## A217: Options táctil (pestañas en placas, filas en placas, sonidos, controles
## según plataforma y mando, y clásica sin ajustes táctiles).

const CONFIG := "user://test_a217_settings.cfg"
const VIEWS: Array[Vector2i] = [
	Vector2i(320, 240), Vector2i(384, 240), Vector2i(426, 240), Vector2i(520, 240),
]
const WIDE := Vector2i(426, 240)
const FF1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const CURSOR := MenuAudio.SND_CURSOR
const ACCEPT := MenuAudio.SND_ACCEPT
const TOGGLE := MenuAudio.SND_TOGGLE
const STEP := 1.0 / 60.0
## Filas de CONTROLS sin mando: solo los ajustes táctiles.
const DIRECT_ROWS: Array[String] = [
	"move_controls", "move_hud", "button_size", "opacity", "control_style", "stick_mode", "reset",
]


static func _isolate(mobile := true, pads: Array = []) -> Dictionary:
	var state := {"config": ScreenMode.config_path, "selected": ScreenMode.selected}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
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
	TouchAvailability.force_gamepad = null
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	MenuRoutes.consume_main_menu_row()
	GameAudio.shared().stop_all()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


static func _options(view := WIDE, mobile := true) -> OptionsScreen:
	var opt := OptionsScreen.new()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(view, mobile, UserSettings.active(), CONFIG)
	GameAudio.shared().stop_effects(true)
	return opt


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


## Toque completo y el parpadeo entero.
static func _tap(opt: OptionsScreen, pos: Vector2) -> void:
	opt.handle_input(_touch(pos))
	opt.handle_input(_touch(pos, false))
	opt.touch_view().advance(1.0)


static func _heard(what: String, want: String) -> String:
	var audio := GameAudio.shared()
	var total := audio.active_effect_count()
	var matches := audio.sample_count(want) if want != "" else 0
	audio.stop_effects(true)
	var expected := 0 if want == "" else 1
	if total == expected and matches == expected:
		return ""
	return "%s: se esperaba '%s', efectos=%d de esa muestra=%d; " % [what, want, total, matches]


static func _row(opt: OptionsScreen, id: String) -> Vector2:
	return opt.touch_view().row_rect(id).get_center()


static func _tab(opt: OptionsScreen, index: int) -> void:
	_tap(opt, opt.touch_view().tab_rect(index).get_center())


static func _tab_id(opt: OptionsScreen, id: String) -> void:
	_tab(opt, opt.visible_tab_ids().find(id))


static func _result(err: String) -> Variant:
	return true if err == "" else err


## Zonas de toque dentro del área segura, de 28 px o más y sin solaparse.
static func _zones(opt: OptionsScreen, where: String) -> String:
	var view := opt.touch_view()
	var safe := Rect2(ScreenMode.safe_rect(opt.view_size))
	var zones: Array[Rect2] = [view.back_button().hit_rect()]
	for i in opt.visible_tab_ids().size():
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
		if label.position.x < 20:
			return "%s: rótulo de %s pegado al borde (%s)" % [where, id, str(label.position.x)]
		if label.position.x + UiText.text_width(label.text) > row.size.x:
			return "%s: rótulo de %s cortado" % [where, id]
		var label_rect := Rect2(row.position + label.position, Vector2(UiText.text_width(label.text), UiStyle.glyph_height()))
		var left_arrow := view.arrow_rect(id, -1)
		if left_arrow.has_area() and label_rect.intersects(left_arrow):
			return "%s: rótulo de %s choca con flecha %s %s" % [where, id, str(label_rect), str(left_arrow)]
		if bar.has_area() and label_rect.intersects(bar):
			return "%s: rótulo de %s choca con barra %s %s" % [where, id, str(label_rect), str(bar)]
	for i in zones.size():
		if not safe.encloses(zones[i]):
			return "%s: zona fuera %s" % [where, str(zones[i])]
		if zones[i].size.x < 28 or zones[i].size.y < 28:
			return "%s: zona pequeña %s" % [where, str(zones[i])]
		for j in range(i + 1, zones.size()):
			if zones[i].intersects(zones[j]):
				return "%s: solape %s %s" % [where, str(zones[i]), str(zones[j])]
	return ""


func test_las_cuatro_vistas_con_todas_las_paginas() -> Variant:
	var state := _isolate(true, [0])
	var err := ""
	for size in VIEWS:
		ScreenMode.selected = ScreenMode.Aspect.ASPECT_AUTO if size.x == 520 \
				else ScreenMode.aspect_for_width(size.x)
		var opt := _options(size)
		if not opt.touch_view().visible or opt.are_touch_controls_visible() or opt.tab_bar().visible:
			err += "%s: no se ve solo la vista táctil; " % str(size)
		for page: String in ["video", "controls", "game", "engine"]:
			if err != "":
				break
			_tab(opt, opt.visible_tab_ids().find(page))
			var where := "%s %s" % [str(size), page]
			err += _zones(opt, where)
			if page == "engine":
				var zone := Rect2(opt.touch_view().panel_rect())
				var logo := opt.engine_tab().logo_rect()
				if not zone.encloses(logo) or absf(logo.get_center().x - zone.get_center().x) > 1.0:
					err += "%s: logo sin centrar %s en %s; " % [where, str(logo), str(zone)]
		opt.free()
		if err != "":
			break
	_restore(state)
	return _result(err)


func test_cada_accion_suena_una_vez() -> Variant:
	var state := _isolate(true, [0])
	var opt := _options()
	var view := opt.touch_view()
	var s := UserSettings.active()
	var err := ""

	_tab_id(opt, "video")
	err += _heard("pestaña abierta", CURSOR)
	_tap(opt, view.arrow_rect("scaling", 1).get_center())
	err += _heard("flecha", CURSOR)
	if s.scaling != ScreenMode.Scaling.FILL and s.scaling != ScreenMode.Scaling.SHARP:
		err += "scaling raro; "
	var was := s.scanlines
	_tap(opt, _row(opt, "scanlines"))
	err += _heard("interruptor", TOGGLE)
	if s.scanlines == was or view.switch_of("scanlines").is_on() != s.scanlines:
		err += "el interruptor no cambió; "
	_tap(opt, _row(opt, "scaling"))
	err += _heard("fila de flechas fuera de las flechas", "")

	_tab_id(opt, "game")
	err += _heard("GAME", CURSOR)
	view.reveal_row("music_volume")
	for _i in 60:
		opt.step()
	var bar := view.bar_rect("music_volume")
	var y := bar.get_center().y
	opt.handle_input(_touch(Vector2(bar.end.x - 9, y)))
	opt.handle_input(_drag(Vector2(bar.get_center().x, y)))
	# A342: el volumen cambia mientras se arrastra.
	err += _heard("arrastrando la barra", CURSOR)
	if s.music_volume != 5 or view.value_node("music_volume").text != "5":
		err += "la barra no aplicó al arrastrar o no se ve: %d %s; " % [
			s.music_volume, view.value_node("music_volume").text
		]
	opt.handle_input(_touch(Vector2(bar.get_center().x, y), false))
	err += _heard("soltar la barra", "")
	if s.music_volume != 5:
		err += "volumen %d, se esperaba 5; " % s.music_volume
	_tap(opt, Vector2(view.bar_rect("music_volume").get_center().x, y))
	err += _heard("tocar el mismo valor", "")
	_tap(opt, Vector2(1, 1))
	err += _heard("toque fuera", "")

	_tab_id(opt, "controls")
	err += _heard("CONTROLS", CURSOR)
	view.reveal_row("stick_mode")
	view.advance(1.0)
	GameAudio.shared().stop_effects(true)
	_tap(opt, view.arrow_rect("stick_mode", 1).get_center())
	err += _heard("STICK", CURSOR)
	if s.touch_stick_mode != TouchLayout.StickMode.DIRECTIONAL:
		err += "STICK no cambió; "

	view.reveal_row("up")
	view.advance(1.0)
	GameAudio.shared().stop_effects(true)
	_tap(opt, _row(opt, "up"))
	err += _heard("celda", ACCEPT)
	if not opt.capturing or view.value_node("up").text != OptionRows.TEXT_PRESS_BUTTON:
		err += "la celda no empezó la captura; "
	_tap(opt, Vector2(1, 1))
	err += _heard("cancelar tocando fuera", "")
	if opt.capturing:
		err += "tocar fuera no canceló; "
	_tap(opt, _row(opt, "up"))
	err += _heard("celda otra vez", ACCEPT)
	opt.handle_input(_joy(JOY_BUTTON_Y))
	err += _heard("asignar", ACCEPT)
	if int(s.joy_bindings["up"]) != JOY_BUTTON_Y or not view.visible:
		err += "no asignó o cambió de vista; "
	_tap(opt, _row(opt, "up"))
	err += _heard("celda", ACCEPT)
	for _i in OptionsScreen.CAPTURE_TIMEOUT_TICKS:
		opt.step()
	err += _heard("límite de tiempo", "")
	if opt.capturing:
		err += "el límite de tiempo no canceló; "

	var requested: Array[String] = []
	opt.scene_requested.connect(func(p: String) -> void: requested.append(p))
	_tap(opt, view.back_button().position)
	err += _heard("volver", ACCEPT)
	if requested != [MenuRoutes.MAIN_MENU_SCENE]:
		err += "volver no salió: %s; " % str(requested)
	_restore(state, opt)
	return _result(err)


func test_controles_segun_mando_y_plataforma() -> Variant:
	var state := _isolate(true, [])
	var s := UserSettings.active()
	var opt := _options()
	var view := opt.touch_view()
	var err := ""
	_tab_id(opt, "controls")
	if view.row_ids() != DIRECT_ROWS:
		err += "móvil sin mando: %s; " % str(view.row_ids())
	TouchAvailability.force_gamepad = true
	opt.step()
	if not view.row_ids().has("jump") or not view.row_ids().has("reset_pad"):
		err += "al conectar no apareció la tabla: %s; " % str(view.row_ids())
	# Se quita durante la captura.
	s.rebind_key("up", KEY_I)
	s.touch_opacity = 40
	s.rebind_joy("up", JOY_BUTTON_Y)
	view.reveal_row("reset_pad")
	view.advance(1.0)
	_tap(opt, _row(opt, "reset_pad"))
	if int(s.joy_bindings["up"]) == JOY_BUTTON_Y or int(s.key_bindings["up"]) != KEY_I \
			or s.touch_opacity != 40:
		err += "RESET del mando: joy=%d key=%d opacidad=%d; " % [
			int(s.joy_bindings["up"]), int(s.key_bindings["up"]), s.touch_opacity
		]
	opt._on_touch_button("jump")
	if not opt.capturing:
		err += "no empezó la captura; "
	TouchAvailability.force_gamepad = false
	opt.step()
	if opt.capturing or view.row_ids() != DIRECT_ROWS:
		err += "al quitar el mando: captura=%s filas=%s; " % [str(opt.capturing), str(view.row_ids())]

	# Clásica en móvil (mando en uso): solo la columna del mando, sin ajustes táctiles.
	TouchAvailability.force_gamepad = true
	opt.handle_input(_joy(JOY_BUTTON_DPAD_DOWN))
	var tab := opt.controls_tab()
	if view.visible or not opt.tab_bar().visible:
		err += "el mando no dejó la clásica; "
	if tab.cell_hit_rect("up", OptionsScreen.COL_KEYBOARD).has_area() \
			or not tab.cell_hit_rect("up", OptionsScreen.COL_GAMEPAD).has_area():
		err += "columnas en móvil; "
	if opt.visible_row_ids().has("touch_controls") or not opt.visible_row_ids().has("move_hud"):
		err += "filas clásicas: %s; " % str(opt.visible_row_ids())
	opt.handle_input(_key(KEY_RIGHT))
	if opt.selected_column != OptionsScreen.COL_GAMEPAD:
		err += "se pudo ir a la columna del teclado; "
	opt.free()

	# PC con pantalla táctil: la táctil sin teclado; la clásica lo conserva.
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = true
	TouchAvailability.force_gamepad = false
	var pc := _options(WIDE, false)
	pc.handle_input(_key(KEY_RIGHT))
	pc.handle_input(_key(KEY_UP))
	pc.handle_input(_key(KEY_DOWN))
	for _t in pc.visible_tab_ids().size():
		if pc.visible_tab_ids()[pc.selected_tab] == "controls":
			break
		pc.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
	if not pc.controls_tab().cell_hit_rect("up", OptionsScreen.COL_KEYBOARD).has_area():
		err += "PC perdió la columna del teclado; "
	pc.handle_input(_touch(Vector2(1, 1)))
	if pc.touch_view().row_ids() != DIRECT_ROWS:
		err += "PC táctil sin mando: %s; " % str(pc.touch_view().row_ids())
	_restore(state, pc)
	return _result(err)


func test_cambio_de_vista_y_botones_del_telefono() -> Variant:
	var state := _isolate(true, [0])
	var opt := _options()
	var view := opt.touch_view()
	var err := ""
	var game_idx := opt.visible_tab_ids().find("game")
	var controls_idx := opt.visible_tab_ids().find("controls")
	var video_idx := opt.visible_tab_ids().find("video")
	_tab(opt, game_idx)
	opt.handle_input(_key(KEY_VOLUMEUP))
	if not view.visible:
		err += "el volumen cambió a la clásica; "
	opt.handle_input(_key(KEY_DOWN))
	if view.visible or opt.selected_tab != game_idx or not opt.tab_bar().visible:
		err += "la tecla no dejó la clásica en la misma pestaña; "
	var row := opt.selected_row
	# El primer toque solo cambia de vista, aunque caiga sobre una pestaña.
	var at := view.tab_rect(video_idx).get_center()
	_tap(opt, at)
	if not view.visible or opt.selected_tab != game_idx or opt.selected_row != row:
		err += "el primer toque activó algo; "
	# De CONTROLS táctil a la clásica: CONTROLS, primera fila.
	_tab(opt, controls_idx)
	opt.handle_input(_key(KEY_DOWN))
	if opt.selected_tab != controls_idx or opt.selected_row > 1 or opt.touch_view().visible:
		err += "clásica desde CONTROLS: tab=%d fila=%d; " % [opt.selected_tab, opt.selected_row]
	# Cancelaciones: perder el foco corta el gesto y el parpadeo.
	_tap(opt, Vector2(1, 1))
	_tab(opt, controls_idx)
	opt.handle_input(_touch(_row(opt, "move_controls")))
	view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	opt.handle_input(_touch(_row(opt, "move_controls"), false))
	view.advance(1.0)
	if opt.in_layout_editor():
		err += "un gesto cancelado abrió el editor; "
	_restore(state, opt)
	return _result(err)


func test_arrastre_inercia_y_tamano_de_pantalla() -> Variant:
	var state := _isolate(true, [0])
	ScreenMode.selected = ScreenMode.Aspect.ASPECT_16_9
	# Con HUD STYLE, VIDEO tiene cinco filas y no cabe.
	var characters := UserSettings.playable_character_count
	UserSettings.playable_character_count = 2
	var opt := _options()
	var view := opt.touch_view()
	var s := UserSettings.active()
	var err := ""
	var video_idx := opt.visible_tab_ids().find("video")
	var controls_idx := opt.visible_tab_ids().find("controls")
	_tab(opt, controls_idx)
	GameAudio.shared().stop_effects(true)
	var from := _row(opt, "move_hud")
	opt.handle_input(_touch(from))
	for i in range(1, 7):
		view.advance(STEP)
		opt.handle_input(_drag(from - Vector2(0, i * 10)))
	var dragged := view.scroll_position()
	opt.handle_input(_touch(from - Vector2(0, 60), false))
	view.advance(STEP)
	var first := view.scroll_position()
	view.advance(STEP)
	if dragged < 40.0 or first <= dragged or view.scroll_position() <= first:
		err += "arrastre o inercia: %.1f %.1f %.1f; " % [dragged, first, view.scroll_position()]
	view.advance(3.0)
	err += _heard("desplazar la lista", "")
	if opt.capturing:
		err += "arrastrar activó una celda; "

	_tab(opt, video_idx)
	if view.scroll_position() != 0.0:
		err += "al cambiar de pestaña no volvió arriba; "
	var start := _row(opt, "scaling")
	opt.handle_input(_touch(start))
	opt.handle_input(_drag(start - Vector2(0, 30)))
	view.advance(0.5)
	opt.handle_input(_touch(start - Vector2(0, 30), false))
	view.advance(3.0)
	var kept := view.scroll_position()
	if kept <= 0.0 or view.max_scroll() <= 0.0:
		err += "VIDEO debía desplazarse; "
	var aspect := s.aspect
	view.reveal_row("screen_size")
	view.advance(1.0)
	_tap(opt, view.arrow_rect("screen_size", 1).get_center())
	if s.aspect == aspect or opt.selected_tab != video_idx or not view.visible:
		err += "SCREEN SIZE no cambió o perdió la pestaña; "
	if view.panel_rect().end.x > opt.view_size.x:
		err += "la vista no se recolocó; "
	UserSettings.playable_character_count = characters
	_restore(state, opt)
	return _result(err)


func test_editores_y_reset_tactil() -> Variant:
	var state := _isolate(true)
	var s := UserSettings.active()
	var opt := _options()
	var view := opt.touch_view()
	var err := ""
	_tab_id(opt, "controls")
	GameAudio.shared().stop_effects(true)
	for id: String in ["move_controls", "move_hud"]:
		view.reveal_row(id)
		view.advance(1.0)
		_tap(opt, _row(opt, id))
		err += _heard(id, ACCEPT)
		if not opt.in_layout_editor() or view.visible:
			err += "%s no abrió el editor; " % id
			break
		opt.layout_editor().cancel()
		GameAudio.shared().stop_effects(true)
		if not view.visible or view.row_ids() != DIRECT_ROWS:
			err += "%s: no volvió a CONTROLS; " % id
	s.touch_opacity = 40
	view.reveal_row("reset")
	view.advance(1.0)
	_tap(opt, _row(opt, "reset"))
	err += _heard("RESET", ACCEPT)
	if s.touch_opacity != TouchLayout.DEFAULT_OPACITY:
		err += "RESET no restauró la opacidad; "
	_restore(state, opt)
	return _result(err)


func test_pausa_clasica_sin_pestana_tactil() -> Variant:
	var state := _isolate(true, [0])
	var scene: Node2D = FF1.instantiate()
	scene.setup(WIDE, true, ReplayInput.new())
	LevelSession.attach(scene).auto_change_scene = false
	var pause := LevelPause.attach(scene)
	pause.auto_change_scene = false
	var menu: PauseMenu = pause.menu
	menu.open()
	for _i in menu.row_ids().size():
		if menu.selected_id() != "options":
			menu.handle_input(_key(KEY_DOWN))
	menu.handle_input(_key(KEY_ENTER))
	var panel := menu.options_panel() as PauseOptionsPanel
	var err := ""
	if panel == null:
		err = "no abrió OPTIONS"
	else:
		if panel.has_tabs():
			err += "la clásica dibuja pestañas; "
		panel.show_page(PauseOptionsPanel.Page.CONTROLS)
		if not panel.row_ids().has("move_hud") \
				or panel.controls_tab().cell_hit_rect("up", 0).has_area():
			err += "CONTROLS en móvil: %s; " % str(panel.row_ids())
	_restore(state, scene)
	return _result(err)
