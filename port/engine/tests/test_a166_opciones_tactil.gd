extends RefCounted
## A166: en móvil los controles táctiles del menú no se ocultan por falta de
## sitio en OPTIONS ni en la pausa (427x240, 384x240, 320x224, BUTTON SIZE 100/150).

const TEST_CONFIG := "user://test_a166_settings.cfg"
const FF1 := preload("res://levels/final_fall/final_fall_1.tscn")
const WIDE := Vector2i(427, 240)
const MEDIUM := Vector2i(384, 240)
const CLASSIC := Vector2i(320, 224)
const VIEWS := [WIDE, MEDIUM, CLASSIC]


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	UiInputHints.reset_runtime_state()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return {"config_path": prev_cfg}


static func _restore(state: Dictionary, node: Node = null) -> void:
	if node != null:
		node.free()
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	UiInputHints.reset_runtime_state()
	for action in [&"menu_accept", &"menu_back", &"move_up", &"move_down", &"move_left", &"move_right"]:
		if InputMap.has_action(action):
			Input.action_release(action)
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _key(key: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	return ev


## Baja hasta la opción pedida: no depende del orden de la lista. Acotado, para
## que una opción ausente haga fallar la prueba en lugar de colgarla.
static func _select(menu: PauseMenu, id: String) -> void:
	for step in menu.row_ids().size():
		if menu.selected_id() == id:
			return
		menu.handle_input(_key(KEY_DOWN))


static func _touch(pos: Vector2, pressed := true, index := 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	ev.device = 0
	return ev


static func _check_no_overlap(rects: Array[Rect2], touch_rects: Array[Rect2], bounds: Rect2, label: String) -> String:
	for i in rects.size():
		var r := rects[i]
		if not bounds.encloses(r):
			return "%s: rect fuera de %s: %s" % [label, str(bounds), str(r)]
		for j in range(i + 1, rects.size()):
			if r.intersects(rects[j]):
				return "%s: solape %s vs %s" % [label, str(r), str(rects[j])]
		for tr in touch_rects:
			if r.intersects(tr):
				return "%s: texto %s pisa táctil %s" % [label, str(r), str(tr)]
	return ""


static func _content_rects_of_options(opt: OptionsScreen) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if opt.tab_bar() != null:
		out.append_array(opt.tab_bar().text_rects())
	if opt.in_touch_page() and opt.touch_page() != null:
		out.append_array(opt.touch_page().visible_rects())
	elif opt.controls_tab() != null:
		out.append_array(opt.controls_tab().visible_rects())
	else:
		for rid in opt.visible_row_ids():
			var row := opt.option_row(rid)
			if row != null and row.visible:
				out.append_array(row.text_rects())
	if opt.engine_tab() != null:
		out.append_array(opt.engine_tab().visible_rects())
	if opt.header() != null:
		var hr := opt.header().rect()
		if hr.size != Vector2.ZERO:
			out.append(hr)
	return out


func test_options_controles_siempre_visibles_y_sin_solapes() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	for bsz in [100, 150]:
		s.touch_button_size = bsz
		for view: Vector2i in VIEWS:
			var opt := OptionsScreen.new()
			opt.auto_step = false
			opt.auto_change_scene = false
			opt.setup(view, true, s, TEST_CONFIG)
			var bounds := Rect2(Vector2.ZERO, Vector2(view))
			var tab_ids := opt.visible_tab_ids()
			for tab_i in tab_ids.size():
				var tid := tab_ids[tab_i]
				opt.selected_tab = tab_i
				opt._in_touch_page = false
				opt.focus_in_tabs = false
				opt.selected_row = 0
				opt.scroll_offset = 0
				opt.rebuild_tabs()
				var sub_pages := ["main", "touch"] if tid == "controls" else ["main"]
				for sub: String in sub_pages:
					if sub == "touch":
						opt._open_touch_page()
					var where := "bsz=%d %s tab=%s/%s" % [bsz, str(view), tid, sub]
					if not opt.are_touch_controls_visible() or opt.touch_controls().suppressed:
						err = "%s: controles ocultos (vis=%s sup=%s)" % [
							where, str(opt.are_touch_controls_visible()), str(opt.touch_controls().suppressed)
						]
						break
					if opt.visible_row_ids().has("back"):
						err = "%s: aparece fila BACK con táctil visible" % where
						break
					var count := opt.visible_row_ids().size()
					var touch_rects := MenuTouchControls.compute_occupied_rects(view, s)
					for step in count:
						opt.selected_row = step
						opt.focus_in_tabs = false
						opt._set_active_row(step)
						opt._refresh_values_and_selection()
						var content := _content_rects_of_options(opt)
						var chk := _check_no_overlap(content, touch_rects, bounds, "%s row=%d" % [where, step])
						if chk != "":
							err = chk
							break
						# Verificar que la fila seleccionada esté visible (no fuera de scroll).
						var sel_id := opt.visible_row_ids()[step]
						if sub == "touch":
							var sr := opt.touch_page().row_hit_rect(sel_id)
							if sr.size == Vector2.ZERO:
								err = "%s row=%d (%s): fila elegida oculta" % [where, step, sel_id]
								break
						elif tid == "controls":
							var has_vis := false
							for r in opt.controls_tab().visible_rects():
								if r.size != Vector2.ZERO:
									has_vis = true
									break
							if not has_vis:
								err = "%s row=%d (%s): controls sin rects visibles" % [where, step, sel_id]
								break
						else:
							var rn := opt.option_row(sel_id)
							if rn == null or not rn.visible:
								err = "%s row=%d (%s): fila elegida oculta" % [where, step, sel_id]
								break
					if err != "":
						break
				if err != "":
					break
			opt.free()
			if err != "":
				break
		if err != "":
			break

	_restore(st)
	return true if err == "" else err


func test_cambio_screen_size_en_vivo_mueve_y_suelta_dedo() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	s.aspect = ScreenMode.Aspect.ASPECT_16_9
	var opt := OptionsScreen.new()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(WIDE, true, s, TEST_CONFIG)
	var err := ""

	var stick_169 := opt.touch_controls().piece_rect("stick")
	# Mantener un dedo pulsando la palanca hacia la derecha (en fila distinta de SCREEN SIZE).
	opt.selected_row = 1
	var c := Vector2(stick_169.get_center())
	opt.handle_input(_touch(c + Vector2(14, 0), true, 3))
	if opt.touch_controls().active_direction() != "right":
		err = "no registró dedo en palanca antes de cambiar SCREEN SIZE"

	# Cambiar SCREEN SIZE en vivo a 16:10 y luego a 4:3 y volver a 16:9.
	if err == "":
		opt.view_size = MEDIUM
		var stick_1610 := opt.touch_controls().piece_rect("stick")
		if not opt.are_touch_controls_visible() or opt.touch_controls().suppressed:
			err = "controles ocultos al pasar a 16:10"
		elif opt.touch_controls().active_direction() != "":
			err = "dedo no se soltó al pasar a 16:10"
		elif stick_1610 != TouchLayout.base_rect_for("stick", MEDIUM, 100):
			err = "stick no pasó a su sitio en 16:10: %s" % str(stick_1610)

	if err == "":
		opt.view_size = CLASSIC
		var stick_43 := opt.touch_controls().piece_rect("stick")
		var ok_43 := opt.touch_controls().piece_rect("ok")
		if not opt.are_touch_controls_visible() or opt.touch_controls().suppressed:
			err = "controles ocultos al pasar a 4:3"
		elif stick_43 != TouchLayout.base_rect_for("stick", CLASSIC, 100):
			err = "stick no pasó a su sitio en 4:3: %s" % str(stick_43)
		elif ok_43 != TouchLayout.base_rect_for("jump", CLASSIC, 100):
			err = "ok no pasó a su sitio en 4:3: %s" % str(ok_43)
		else:
			# Comprobar que siguen respondiendo en la nueva posición.
			var c43 := Vector2(stick_43.get_center())
			opt.handle_input(_touch(c43 + Vector2(14, 0), true, 4))
			if opt.touch_controls().active_direction() != "right":
				err = "palanca no respondió tras pasar a 4:3"
			opt.handle_input(_touch(c43 + Vector2(14, 0), false, 4))

	if err == "":
		opt.view_size = WIDE
		if not opt.are_touch_controls_visible() or opt.touch_controls().suppressed:
			err = "controles ocultos al volver a 16:9"
		elif opt.touch_controls().piece_rect("stick") != stick_169:
			err = "stick no volvió a su sitio en 16:9"

	_restore(st, opt)
	return true if err == "" else err


func test_pausa_controles_siempre_visibles_en_tres_vistas() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	for bsz in [100, 150]:
		s.touch_button_size = bsz
		for view: Vector2i in VIEWS:
			var sc: Node2D = FF1.instantiate()
			sc.setup(view, true, ReplayInput.new())
			LevelSession.attach(sc).auto_change_scene = false
			var pause := LevelPause.attach(sc)
			pause.auto_change_scene = false
			var menu: PauseMenu = pause.menu
			var touch_rects := MenuTouchControls.compute_occupied_rects(view, s)
			var bounds := Rect2(Vector2.ZERO, Vector2(view))

			menu.open()
			var where := "bsz=%d %s" % [bsz, str(view)]
			# La vista táctil de la pausa (A211) no usa palanca ni OK y BACK.
			if menu.touch_controls().visible:
				err = "%s MAIN: controles visibles" % where
			if err == "":
				_select(menu, "restart")
				menu.handle_input(_key(KEY_ENTER)) # restart -> CONFIRM
				if menu.screen() != PauseMenu.Screen.CONFIRM:
					err = "%s: no abrió CONFIRM" % where
				elif menu.touch_controls().visible:
					err = "%s CONFIRM: controles visibles" % where
			if err == "":
				menu.handle_input(_key(KEY_ESCAPE)) # -> MAIN
				_select(menu, "options")
				menu.handle_input(_key(KEY_ENTER)) # -> OPTIONS
				var panel: PauseOptionsPanel = menu.options_panel()
				if panel == null:
					err = "%s: no abrió OPTIONS" % where
				else:
					for pg: int in [PauseOptionsPanel.Page.GENERAL, PauseOptionsPanel.Page.TOUCH, PauseOptionsPanel.Page.CONTROLS]:
						panel.show_page(pg)
						var pwhere := "%s OPTIONS page=%d" % [where, pg]
						if not menu.touch_controls().visible or menu.touch_controls().suppressed:
							err = "%s: controles ocultos" % pwhere
							break
						if panel.row_ids().has("back"):
							err = "%s: aparece fila BACK con táctil visible" % pwhere
							break
						var count := panel.row_ids().size()
						var box := Rect2(menu.box_rect())
						for step in count:
							panel.selected_row = step
							panel.focus_in_tabs = false
							panel._refresh()
							var chk := _check_no_overlap(panel.text_rects(), touch_rects, box, "%s row=%d" % [pwhere, step])
							if chk != "":
								err = chk
								break
							if not bounds.encloses(box):
								err = "%s: recuadro fuera de vista %s" % [pwhere, str(box)]
								break
						if err != "":
							break
			sc.free()
			if err != "":
				break
		if err != "":
			break

	_restore(st)
	return true if err == "" else err
