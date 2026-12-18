extends RefCounted
## Pruebas de A91: título de cada pantalla de menú arriba con MenuHeader,
## desplazamiento de Opciones, centrado del menú principal, Act Select con DEBUG
## arriba a la izquierda, ayudas en un solo renglón en las tres vistas y editor
## de controles sin título.

const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")

const VIEW_16_9 := Vector2i(427, 240)
const VIEW_16_10 := Vector2i(384, 240)
const VIEW_4_3 := Vector2i(320, 224)
const ALL_VIEWS := [VIEW_16_9, VIEW_16_10, VIEW_4_3]
const TEST_CONFIG := "user://test_a91_settings.cfg"


static func _isolate() -> Dictionary:
	var prev_cfg := ScreenMode.config_path
	var prev_chars := UserSettings.playable_character_count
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
	return {"config_path": prev_cfg, "chars": prev_chars}


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config_path"])
	UserSettings.playable_character_count = int(state["chars"])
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


static func _key(keycode: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = pressed
	return ev


static func _joy(button: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	return ev


static func _touch(pos: Vector2, pressed := true, index := 0, device := 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	ev.index = index
	ev.device = device
	return ev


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


static func _check_header_top(hdr: MenuHeader, view: Vector2i, tag: String) -> String:
	if hdr == null:
		return "%s: falta MenuHeader" % tag
	if not hdr.visible:
		return "%s: MenuHeader oculto" % tag
	var r := hdr.rect()
	if r.size == Vector2.ZERO:
		return "%s: MenuHeader sin textura" % tag
	var bounds := Rect2(Vector2.ZERO, Vector2(view))
	if not bounds.encloses(r):
		return "%s: MenuHeader fuera de vista: %s" % [tag, str(r)]
	if int(r.position.y) != MenuHeader.TOP_Y:
		return "%s: MenuHeader no está arriba (y=%s, esperado=%d)" % [tag, str(r.position.y), MenuHeader.TOP_Y]
	var center_err := absf(r.get_center().x - float(view.x) * 0.5)
	if center_err > 1.0:
		return "%s: MenuHeader descentrado (center_x=%.1f, view_x=%d)" % [tag, r.get_center().x, view.x]
	return ""


static func _three_zone_catalog() -> Array[Dictionary]:
	var thumb := "res://assets/ui/zonas/final_fall.png"
	return [
		{
			"id": "final_fall",
			"nombre": "FINAL FALL",
			"miniatura": thumb,
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/final_fall/final_fall_1.tscn"},
				{"nombre": "ACT 2", "escena": "res://levels/final_fall/final_fall_2.tscn"},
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


func test_menu_header_componente_centrado_arriba() -> Variant:
	var paths := [
		UiStyle.MAIN_MENU_HEADER_PATH,
		UiStyle.OPTIONS_HEADER_PATH,
		UiStyle.ACT_SELECT_HEADER_PATH,
	]
	for p in paths:
		var hdr := MenuHeader.new()
		hdr.setup(p, VIEW_16_9)
		for view: Vector2i in ALL_VIEWS:
			hdr.layout(view)
			var err := _check_header_top(hdr, view, "MenuHeader/%s/%s" % [p.get_file(), str(view)])
			if err != "":
				hdr.free()
				return err
		hdr.free()
	return true


func test_menu_principal_titulo_arriba_y_lista_centrada() -> Variant:
	var st := _isolate()
	GameProgress.force_has_save = true
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = false
	var s := UserSettings.active()

	for view: Vector2i in ALL_VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		for cfg in [
			{"tag": "pc_kb", "mobile": false, "pad": false},
			{"tag": "pc_pad", "mobile": false, "pad": true},
			{"tag": "touch", "mobile": true, "pad": false},
		]:
			TouchAvailability.force_mobile = bool(cfg["mobile"])
			TouchAvailability.force_touchscreen = bool(cfg["mobile"])
			GamepadIcons.force_connected = bool(cfg["pad"])
			UiInputHints.reset_runtime_state()

			var mm: MainMenuScreen = MAIN_MENU_SCENE.instantiate()
			mm.auto_step = false
			mm.auto_change_scene = false
			mm.auto_quit = false
			mm.setup(view, bool(cfg["mobile"]), s)

			var tag := "main_menu/%s/%s" % [str(view), str(cfg["tag"])]
			var err := _check_header_top(mm.header(), view, tag)
			if err == "":
				err = _check_rects(mm.all_visible_rects(), bounds, tag)
			if err == "":
				var ids := mm.visible_row_ids()
				var first_row := mm.row_text_node(ids[0])
				var last_row := mm.row_text_node(ids[ids.size() - 1])
				var hdr_bottom := mm.header().rect().end.y
				var min_top_y := hdr_bottom + float(MainMenuScreen.HEADER_GAP_Y)
				if first_row.position.y < min_top_y:
					err = "%s: primera fila (y=%.0f) no deja %d px bajo el título (%.0f)" % [tag, first_row.position.y, MainMenuScreen.HEADER_GAP_Y, hdr_bottom]
				else:
					var rows_left := first_row.position.x + float(MainMenuScreen.MENU_CURSOR_OFFSET.x)
					var rows_right := mm.row_hit_rect(0).end.x - float(MainMenuScreen.HIT_RIGHT_PAD)
					for row_id in ids:
						var ln := mm.row_locked_node(row_id)
						if ln != null and ln.visible:
							rows_right = maxf(rows_right, ln.position.x + float(UiText.text_width(ln.text)))
					var hints := mm.input_hints()
					var bottom_bound := float(view.y)
					if hints.visible:
						for hr in hints.visible_rects():
							if hr.end.x > rows_left and hr.position.x < rows_right:
								bottom_bound = minf(bottom_bound, floorf(hr.position.y) - float(MainMenuScreen.BOTTOM_GAP_Y))
					if mm.touch_controls() != null and mm.touch_controls().visible:
						for tr in mm.touch_controls().occupied_rects():
							if tr.end.x > rows_left and tr.position.x < rows_right:
								bottom_bound = minf(bottom_bound, floorf(tr.position.y) - float(MainMenuScreen.BOTTOM_GAP_Y))
					var text_h := float(UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
					var row_h := maxf(text_h, float(MainMenuScreen.MENU_LINE_OFFSET.y + 3))
					var list_top := first_row.position.y
					var list_bottom := last_row.position.y + row_h
					var gap_top := list_top - min_top_y
					var gap_bottom := bottom_bound - list_bottom
					if absf(gap_top - gap_bottom) > 2.0:
						err = "%s: lista no centrada entre título y límite inferior (gap_top=%.1f gap_bottom=%.1f)" % [tag, gap_top, gap_bottom]
					if not bool(cfg["mobile"]):
						if not hints.visible or not hints.is_single_row():
							err = "%s: ayudas deben ir visibles en un solo renglón" % tag
						elif float(hints.top_y()) <= list_bottom:
							err = "%s: ayudas (y=%d) no quedan debajo de la lista (%.0f)" % [tag, hints.top_y(), list_bottom]
			mm.free()
			if err != "":
				_restore(st)
				return err

	_restore(st)
	return true


func test_opciones_titulo_arriba_pestanas_back_y_editor() -> Variant:
	var st := _isolate()
	UserSettings.playable_character_count = 2
	var s := UserSettings.active()

	if OptionsScreen.TAB_Y != 32 or OptionsScreen.LIST_START_Y != 66 or OptionsControlsTab.CONTROLS_HEADER_Y != 48 or OptionsScreen.BACK_Y != 206 or OptionsTouchPage.START_Y != 66:
		_restore(st)
		return "constantes de Opciones incorrectas: TAB_Y=%d LIST_START_Y=%d CTRL_HDR=%d BACK_Y=%d TOUCH_START=%d" % [
			OptionsScreen.TAB_Y,
			OptionsScreen.LIST_START_Y,
			OptionsControlsTab.CONTROLS_HEADER_Y,
			OptionsScreen.BACK_Y,
			OptionsTouchPage.START_Y,
		]

	for view: Vector2i in ALL_VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(view))
		for cfg in [
			{"tag": "pc_kb", "mobile": false, "pad": false},
			{"tag": "pc_pad", "mobile": false, "pad": true},
			{"tag": "touch", "mobile": true, "pad": false},
		]:
			TouchAvailability.force_mobile = bool(cfg["mobile"])
			TouchAvailability.force_touchscreen = true
			GamepadIcons.force_connected = bool(cfg["pad"])
			UiInputHints.reset_runtime_state()

			var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
			opt.auto_step = false
			opt.auto_change_scene = false
			opt.preview_provider = func(_sz: Vector2i) -> Node2D:
				return Node2D.new()
			opt.setup(view, bool(cfg["mobile"]), s, TEST_CONFIG)

			for tab_i in opt.visible_tab_ids().size():
				if tab_i > 0:
					opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER, true))
				var tab_id := opt.visible_tab_ids()[tab_i]
				var tag := "options/%s/%s/%s" % [str(view), str(cfg["tag"]), tab_id]

				var err := _check_header_top(opt.header(), view, tag)
				if err == "":
					err = _check_rects(opt.all_visible_text_rects(), bounds, tag)
				if err == "":
					var hdr_end := opt.header().rect().end.y
					for tr in opt.tab_bar().text_rects():
						if tr.position.y <= hdr_end:
							err = "%s: pestaña (%s) toca o queda arriba del título (end_y=%.0f)" % [tag, str(tr), hdr_end]
							break
				if err == "" and not bool(cfg["mobile"]):
					var hints := opt.input_hints()
					if not hints.visible or not hints.is_single_row():
						err = "%s: ayudas deben ir en un solo renglón" % tag
				if err == "" and opt.visible_row_ids().has("back"):
					var back_row := opt.option_row("back")
					if back_row != null:
						for br in back_row.text_rects():
							if int(br.position.y) != OptionsScreen.BACK_Y or not bounds.encloses(br):
								err = "%s: BACK mal colocado: %s" % [tag, str(br)]
								break

				if err == "" and tab_id == "controls":
					# Verificar PRESS KEY y PRESS BUTTON.
					opt.handle_input(_key(KEY_ENTER, true))
					err = _check_rects(opt.all_visible_text_rects(), bounds, "%s/PRESS_KEY" % tag)
					opt.handle_input(_key(KEY_ESCAPE, true))
					if err == "":
						opt.handle_input(_key(KEY_RIGHT, true))
						opt.handle_input(_key(KEY_ENTER, true))
						err = _check_rects(opt.all_visible_text_rects(), bounds, "%s/PRESS_BUTTON" % tag)
						opt.handle_input(_key(KEY_ESCAPE, true))

					# Verificar subpágina TOUCH CONTROLS y que LayoutEditor no muestre título.
					if err == "":
						var touch_r := opt.control_action_hit_rect("touch_controls")
						opt.handle_input(_touch(touch_r.get_center(), true, 0, 0))
						var tp_tag := "%s/touch_page" % tag
						err = _check_header_top(opt.header(), view, tp_tag)
						if err == "":
							err = _check_rects(opt.all_visible_text_rects(), bounds, tp_tag)
						if err == "" and view == VIEW_16_9 and cfg["tag"] == "touch":
							var move_r := opt.touch_page().row_hit_rect("move_controls")
							opt.handle_input(_touch(move_r.get_center(), true, 0, 0))
							if not opt.in_layout_editor():
								err = "%s: MOVE CONTROLS no abrió LayoutEditor" % tp_tag
							elif opt.header().visible:
								err = "%s: el editor de controles no debe mostrar título" % tp_tag
							if opt.in_layout_editor():
								var cancel_r := opt.layout_editor().button_hit_rect("cancel")
								opt.handle_input(_touch(cancel_r.get_center(), true, 0, 0))
						opt.handle_input(_key(KEY_ESCAPE, true))

				if err != "":
					opt.free()
					_restore(st)
					return err

			opt.free()

	_restore(st)
	return true


func test_act_select_titulo_arriba_debug_y_marco() -> Variant:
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
			GamepadIcons.force_connected = bool(cfg["pad"])
			UiInputHints.reset_runtime_state()

			for case_def in [
				{"tag": "1z", "cat": null, "check": true},
				{"tag": "3z", "cat": cat3, "check": false},
			]:
				var scr: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
				scr.auto_step = false
				scr.auto_change_scene = false
				scr.setup(view, bool(cfg["mobile"]), s, case_def["cat"], bool(case_def["check"]))

				var tag := "act_select_%s/%s/%s" % [str(case_def["tag"]), str(view), str(cfg["tag"])]
				var err := _check_header_top(scr.header(), view, tag)
				if err == "":
					err = _check_rects(scr.all_visible_rects(), bounds, tag)
				if err == "":
					var hdr_r := scr.header().rect()
					var dbg := scr.debug_label_node()
					if not dbg.visible:
						err = "%s: DEBUG debe estar visible" % tag
					else:
						var dbg_r := Rect2(
							dbg.position,
							Vector2(UiText.text_width(dbg.text), UiStyle.glyph_height() + 2 * UiStyle.TEXT_BOX_PAD)
						)
						if dbg_r.intersects(hdr_r):
							err = "%s: DEBUG (%s) toca el título (%s)" % [tag, str(dbg_r), str(hdr_r)]
						elif dbg.position.x > 16.0 or dbg.position.y > 16.0:
							err = "%s: DEBUG dejó de estar arriba a la izquierda (%s)" % [tag, str(dbg.position)]
					if err == "":
						var frame_y := scr.frame_sprite().position.y
						if frame_y <= hdr_r.end.y:
							err = "%s: marco (y=%.0f) no queda debajo del título (end_y=%.0f)" % [tag, frame_y, hdr_r.end.y]
					if err == "" and not bool(cfg["mobile"]):
						var hints := scr.input_hints()
						if not hints.visible or not hints.is_single_row():
							err = "%s: ayudas deben ir en un solo renglón" % tag

				scr.free()
				if err != "":
					_restore(st)
					return err

	_restore(st)
	return true
