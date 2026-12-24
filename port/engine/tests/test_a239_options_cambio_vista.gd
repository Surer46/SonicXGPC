extends RefCounted
## A239: al pasar de la vista táctil a la clásica (y al revés), la que aparece
## está dispuesta y con sus filas a la vista, en OPTIONS y en las opciones de la
## pausa.

const CONFIG := "user://test_a239_settings.cfg"
const VIEWS: Array[Vector2i] = [Vector2i(320, 240), Vector2i(426, 240), Vector2i(520, 240)]
const TAB_COUNT := 4


static func _isolate(mobile: bool) -> Dictionary:
	var state := {"config": ScreenMode.config_path, "selected": ScreenMode.selected}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.screen_size_override = Vector2i.ZERO
	ScreenMode.safe_area_override = Rect2i()
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = true
	TouchAvailability.force_gamepad = false
	UiInputHints.reset_runtime_state()
	UserSettings.active().reset_to_defaults()
	return state


static func _restore(state: Dictionary, node: Node) -> void:
	node.free()
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config"])
	ScreenMode.selected = state["selected"]
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameAudio.shared().stop_all()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


## Un toque en el borde de arriba: cambia de vista y no activa nada.
static func _touch(node: Node, view: Vector2i) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = Vector2(view.x / 2.0, 1.0)
		ev.pressed = pressed
		node.call("handle_input", ev)


static func _options(view: Vector2i, mobile: bool) -> OptionsScreen:
	var screen := OptionsScreen.new()
	screen.auto_change_scene = false
	screen.setup(view, mobile, UserSettings.active(), CONFIG)
	return screen


static func _screen_rect(view: Vector2i) -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(view))


static func _row_in_view(row: UiOptionRow, view: Vector2i) -> bool:
	if row == null or not HdLayer.is_shown(row):
		return false
	var rects := row.text_rects()
	return not rects.is_empty() and rects.all(
		func(r: Rect2) -> bool: return _screen_rect(view).encloses(r)
	)


## Filas de la lista clásica recién aparecida: sin nada que esquivar se ven
## todas; si la lista se desplaza, se ve la elegida y cada una al bajar hasta
## ella.
static func _classic_list(
	node: Node, rows: Callable, ids: Array[String], view: Vector2i, all_at_once: bool
) -> String:
	if ids.is_empty():
		return "lista sin filas"
	if all_at_once:
		for id in ids:
			if not _row_in_view(rows.call(id), view):
				return "fila %s sin ver" % id
		return ""
	for i in ids.size():
		if i > 0:
			node.call("handle_input", _key(KEY_DOWN))
		if not _row_in_view(rows.call(ids[i]), view):
			return "fila %s sin ver al elegirla" % ids[i]
	return ""


## Como _classic_list: en móvil la tabla se desplaza si los botones no le dejan
## sitio.
static func _controls_table(
	node: Node, table: OptionsControlsTab, view: Vector2i, all_at_once: bool
) -> String:
	if table == null or not HdLayer.is_shown(table):
		return "tabla de CONTROLS sin ver"
	var ids := table.row_ids()
	for i in ids.size():
		if i > 0 and not all_at_once:
			node.call("handle_input", _key(KEY_DOWN))
		var label := table.get_node_or_null("BindLabel_%s" % ids[i]) as UiText
		if label == null:
			label = table.get_node_or_null("CtrlAction_%s" % ids[i]) as UiText
		if label == null or not HdLayer.is_shown(label):
			return "fila %s sin ver" % ids[i]
		for r in table.visible_rects():
			if not _screen_rect(view).encloses(Rect2(r.position + table.position, r.size)):
				return "texto fuera de la pantalla %s" % str(r)
	return ""


static func _touch_list(touch: OptionsTouchView, view: Vector2i, tab: int) -> String:
	if not HdLayer.is_shown(touch):
		return "vista táctil sin ver"
	if touch.row_ids().is_empty():
		return "" if tab == 3 else "vista táctil sin filas"
	for id in touch.row_ids():
		touch.reveal_row(id)
		var rect := touch.row_rect(id)
		if not HdLayer.is_shown(touch.row_plate(id)) or not rect.has_area() \
				or not _screen_rect(view).encloses(rect):
			return "fila táctil %s sin ver" % id
	return ""


func test_options_al_cambiar_de_vista() -> Variant:
	for mobile: bool in [true, false]:
		for view: Vector2i in VIEWS:
			for tab in TAB_COUNT:
				var st := _isolate(mobile)
				var screen := _options(view, mobile)
				var err := _options_case(screen, view, tab, mobile)
				_restore(st, screen)
				if err != "":
					return "móvil=%s %s pestaña %d: %s" % [str(mobile), str(view), tab, err]
	return true


static func _options_case(screen: OptionsScreen, view: Vector2i, tab: int, mobile: bool) -> String:
	_touch(screen, view)
	if screen.touch_view() == null or not screen.touch_view().visible:
		return "no empieza en la vista táctil"
	screen.touch_view().tab_selected.emit(tab)

	screen.handle_input(_key(KEY_F13))
	if screen.touch_view().visible or screen.selected_tab != tab:
		return "no pasa a la clásica en la misma pestaña"
	var err := ""
	match tab:
		1:
			err = _controls_table(screen, screen.controls_tab(), view, not mobile)
		3:
			var engine := screen.engine_tab()
			if engine == null or not HdLayer.is_shown(engine) or not engine.visible_rects().all(
				func(r: Rect2) -> bool: return _screen_rect(view).encloses(r)
			):
				err = "ENGINE sin ver"
		_:
			err = _classic_list(screen, screen.option_row, screen.visible_row_ids(), view, not mobile)
	if err != "":
		return "clásica: " + err

	_touch(screen, view)
	return _touch_list(screen.touch_view(), view, tab)


func test_pausa_al_cambiar_de_vista() -> Variant:
	for mobile: bool in [true, false]:
		for view: Vector2i in VIEWS:
			for tab in TAB_COUNT:
				var st := _isolate(mobile)
				var menu := PauseMenu.new()
				menu.options_factory = func() -> Node2D:
					var p := PauseOptionsPanel.new()
					p.config_path = CONFIG
					return p
				menu.setup(view, UserSettings.active(), mobile)
				var err := _pause_case(menu, view, tab)
				_restore(st, menu)
				if err != "":
					return "pausa móvil=%s %s pestaña %d: %s" % [str(mobile), str(view), tab, err]
	return true


static func _pause_case(menu: PauseMenu, view: Vector2i, tab: int) -> String:
	_touch(menu, view)
	menu.open()
	menu.touch_view().advance(1.0)
	menu.touch_view().option_activated.emit("options")
	var panel := menu.options_panel() as PauseOptionsPanel
	if panel == null or not panel.is_touch_view():
		return "no abre las opciones táctiles"
	panel.touch_view().tab_selected.emit(tab)

	menu.handle_input(_key(KEY_F13))
	if panel.is_touch_view():
		return "no pasa a la clásica"
	var err := ""
	if tab == 1:
		err = _controls_table(menu, panel.controls_tab(), view, true)
	else:
		err = _classic_list(menu, panel.option_row, panel.row_ids(), view, true)
	if err != "":
		return "clásica: " + err

	_touch(menu, view)
	if not panel.is_touch_view():
		return "no vuelve a la táctil"
	# La pausa vuelve a la pestaña de la que salió (CONTROLS) o a la anterior.
	return _touch_list(panel.touch_view(), view, panel.selected_tab)


## Al volver del editor, la vista se reactiva: las filas fuera de la lista
## desplazada siguen ocultas.
func test_reactivar_no_destapa_filas_desplazadas() -> Variant:
	var classic := PauseOptionsClassicView.new()
	classic.set_rows(OptionRows.build_pause_rows(false, true))
	classic.set_box(Rect2i(100, 40, 216, 60), true)
	classic.arrange(0, 0)
	var last: UiOptionRow = classic.option_row("back")
	var hidden_before := not last.visible
	classic.set_active(false)
	classic.set_active(true)
	var shown_after := last.visible
	classic.free()
	if not hidden_before:
		return "el recuadro de la prueba no desplaza la lista"
	if shown_after:
		return "reactivar destapa una fila fuera de la lista"
	return true


## Sin botones en pantalla las filas de CONTROLS van alineadas; con ellos (móvil)
## ninguna los pisa y sus dibujos OK y BACK salen.
func test_controls_alineadas_o_esquivando() -> Variant:
	for mobile: bool in [true, false]:
		for view: Vector2i in VIEWS:
			var st := _isolate(mobile)
			HdLayer.force_enabled = true
			var screen := _options(view, mobile)
			var err := _controls_case(screen, view, mobile)
			if screen.touch_controls().hd_mirror() != null:
				screen.touch_controls().hd_mirror().release()
			HdLayer.force_enabled = false
			_restore(st, screen)
			if err != "":
				return "móvil=%s %s: %s" % [str(mobile), str(view), err]
	return true


static func _controls_case(screen: OptionsScreen, view: Vector2i, mobile: bool) -> String:
	_touch(screen, view)
	screen.touch_view().tab_selected.emit(1)
	screen.handle_input(_key(KEY_F13))
	var table := screen.controls_tab()
	var labels: Array[UiText] = []
	for slot in UserSettings.CONTROL_SLOTS:
		labels.append(table.get_node("BindLabel_%s" % str(slot["id"])) as UiText)
	var hud := table.get_node_or_null("CtrlAction_move_hud") as UiText
	if hud == null:
		return "falta MOVE HUD"
	labels.append(hud)

	var touch := screen.touch_controls()
	if not mobile:
		if touch.visible:
			return "en PC con teclado no hay botones"
		for label in labels:
			if label.position.x != labels[0].position.x:
				return "%s corrida: x=%d y no %d" % [label.name, label.position.x, labels[0].position.x]
		return ""

	if not touch.visible:
		return "en móvil la clásica lleva botones"
	for label in labels:
		var rect := UiText.visible_rect(label)
		for r in touch.occupied_rects():
			if rect.intersects(r):
				return "%s pisa un botón" % label.name
	touch.hd_mirror().sync()
	var drawn: Array = touch.hd_mirror().drawn.map(
		func(d: Dictionary) -> String: return str((d["sprite"] as Node).name)
	)
	for piece: String in ["Base", "Button_ok", "Button_back"]:
		if not drawn.has(piece):
			return "no se dibuja %s: %s" % [piece, str(drawn)]
	return ""
