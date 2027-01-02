extends RefCounted
## A632: pestaña HUD en OPTIONS con GLOBAL HUD STYLE, subopciones por modo,
## HUD STYLE condicional, EFFECT HUD STYLE, MOVE HUD y ajuste de las 5 pestañas.

const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const TEST_CONFIG := "user://test_a632_settings.cfg"
const VIEWS: Array[Vector2i] = [Vector2i(320, 240), Vector2i(427, 240), Vector2i(560, 240)]
const THEME := UserSettings.HudTheme
const EFFECT := UserSettings.EffectHudStyle


static func _isolate(mobile := false, touch := false, gamepad := false) -> Dictionary:
	var state := {
		"config": ScreenMode.config_path,
		"chars": UserSettings.playable_character_count,
		"selected": ScreenMode.selected,
	}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	UserSettings.playable_character_count = 1
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = touch
	TouchAvailability.force_gamepad = gamepad
	UiInputHints.reset_runtime_state()
	ScreenOccupancy.clear()
	UserSettings.active().reset_to_defaults()
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config"])
	UserSettings.playable_character_count = int(state["chars"])
	ScreenMode.selected = state["selected"]
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ScreenOccupancy.clear()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	return ev


static func _joy(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _touch(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _ids(rows: Array) -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in rows:
		out.append(str(r["id"]))
	return out


func test_pestana_hud_orden_filas_y_video_limpia() -> Variant:
	var st := _isolate(false, false, false)
	var s := UserSettings.active()
	var err := ""

	var tabs := OptionRows.build_tabs(false, false, true, s, false)
	var tab_ids: Array[String] = []
	for t: Dictionary in tabs:
		tab_ids.append(str(t["id"]))
	if tab_ids != ["video", "hud", "controls", "game", "engine"]:
		err = "orden de pestañas inesperado: %s" % str(tab_ids)

	var video_ids := _ids(tabs[0]["rows"])
	for moved: String in ["hud_style", "effect_hud_style", "effect_hud_side"]:
		if video_ids.has(moved):
			err = "VIDEO aún contiene %s: %s" % [moved, str(video_ids)]

	var hud_rows: Array = tabs[1]["rows"]
	var hud_ids := _ids(hud_rows)
	if hud_ids != ["global_hud_style", "hud_levels", "hud_special", "hud_bonus",
			"effect_hud_style", "back"]:
		err = "HUD (1 personaje, sin táctil): %s" % str(hud_ids)

	for sub_id: String in ["hud_levels", "hud_special", "hud_bonus"]:
		var found := false
		for r: Dictionary in hud_rows:
			if str(r["id"]) == sub_id:
				found = true
				if not bool(r.get("sub", false)):
					err = "%s no tiene sub=true" % sub_id
		if not found:
			err = "falta %s" % sub_id

	# Rótulos sin tildes, + ni &.
	for t: Dictionary in tabs:
		var lbl := str(t["label"])
		if lbl.contains("+") or lbl.contains("&") or lbl.contains("Á") or lbl.contains("É") \
				or lbl.contains("Í") or lbl.contains("Ó") or lbl.contains("Ú"):
			err = "rótulo inválido en pestaña: %s" % lbl
		for r: Dictionary in t["rows"]:
			var rlbl := str(r["label"])
			if rlbl.contains("+") or rlbl.contains("&") or rlbl.contains("Á") or rlbl.contains("É") \
					or rlbl.contains("Í") or rlbl.contains("Ó") or rlbl.contains("Ú"):
				err = "rótulo inválido en fila: %s" % rlbl

	# Con 2 personajes: HUD STYLE aparece si LEVELS != CLASSIC; desaparece en CLASSIC.
	UserSettings.playable_character_count = 2
	s.hud_levels = THEME.DEMO
	var hud_two_demo := _ids(OptionRows.build_tabs(false, true, false, s, false)[1]["rows"])
	if hud_two_demo != ["global_hud_style", "hud_levels", "hud_special", "hud_bonus",
			"hud_style", "effect_hud_style", "move_hud"]:
		err = "HUD (2 personajes, DEMO, táctil): %s" % str(hud_two_demo)
	var ctrl_ids := _ids(OptionRows.build_tabs(false, true, false, s, false)[2]["rows"])
	if not ctrl_ids.has("move_hud"):
		err = "CONTROLS perdió MOVE HUD: %s" % str(ctrl_ids)

	s.hud_levels = THEME.CLASSIC
	s.effect_hud_style = EFFECT.COMPACT
	var hud_two_classic := _ids(OptionRows.build_tabs(false, true, false, s, false)[1]["rows"])
	if hud_two_classic != ["global_hud_style", "hud_levels", "hud_special", "hud_bonus",
			"effect_hud_style", "effect_hud_side", "move_hud"]:
		err = "HUD (2 personajes, CLASSIC, COMPACT): %s" % str(hud_two_classic)

	# Lista clásica de pausa: sustituye hud_style por global_hud_style y mantiene effect_hud_style.
	s.hud_levels = THEME.DEMO
	var pause_rows := _ids(OptionRows.build_pause_rows(false, false, s))
	if pause_rows.has("hud_style") or not pause_rows.has("global_hud_style") \
			or not pause_rows.has("effect_hud_style") or not pause_rows.has("effect_hud_side"):
		err = "pausa clásica incorrecta: %s" % str(pause_rows)

	_restore(st)
	return true if err == "" else err


func test_global_hud_style_y_custom() -> Variant:
	var st := _isolate(false, false, false)
	var s := UserSettings.active()
	var err := ""

	if OptionValues.label(s, "global_hud_style") != "DEMO":
		err = "inicial no es DEMO: %s" % OptionValues.label(s, "global_hud_style")
	# GLOBAL DEMO -> CLASSIC cambia los tres.
	if err == "" and not OptionValues.change(s, "global_hud_style", 1, false):
		err = "change global_hud_style falló"
	if err == "" and (s.hud_levels != THEME.CLASSIC or s.hud_special != THEME.CLASSIC \
			or s.hud_bonus != THEME.CLASSIC or OptionValues.label(s, "global_hud_style") != "CLASSIC"):
		err = "GLOBAL CLASSIC no aplicó a los tres"
	# Cambiar una subopción produce CUSTOM.
	if err == "" and not OptionValues.change(s, "hud_special", 1, false):
		err = "change hud_special falló"
	if err == "" and (s.hud_special != THEME.DEMO \
			or OptionValues.label(s, "global_hud_style") != "CUSTOM"):
		err = "mezcla no mostró CUSTOM: %s" % OptionValues.label(s, "global_hud_style")
	# Desde CUSTOM, siguiente es DEMO (no se puede elegir CUSTOM a mano).
	if err == "" and not OptionValues.change(s, "global_hud_style", 1, true):
		err = "change desde CUSTOM falló"
	if err == "" and (s.hud_levels != THEME.DEMO or s.hud_special != THEME.DEMO \
			or s.hud_bonus != THEME.DEMO or OptionValues.label(s, "global_hud_style") != "DEMO"):
		err = "desde CUSTOM no volvió a DEMO: %s" % OptionValues.label(s, "global_hud_style")

	_restore(st)
	return true if err == "" else err


func test_teclado_mando_tactil_y_move_hud() -> Variant:
	var st := _isolate(false, false, false)
	var s := UserSettings.active()
	UserSettings.playable_character_count = 2
	var err := ""

	# Teclado en clásica: entrar en HUD, bajar a LEVELS y cambiarlo oculta HUD STYLE.
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(Vector2i(427, 240), false, s, TEST_CONFIG)
	opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
	if opt.visible_tab_ids()[opt.selected_tab] != "hud":
		err = "hombro no fue a hud: %s" % opt.visible_tab_ids()[opt.selected_tab]
	elif not opt.visible_row_ids().has("hud_style"):
		err = "falta hud_style en DEMO con 2 personajes"
	else:
		opt.handle_input(_key(KEY_DOWN))
		opt.handle_input(_key(KEY_RIGHT))
		if s.hud_levels != THEME.CLASSIC or opt.visible_row_ids().has("hud_style"):
			err = "cambiar LEVELS a CLASSIC no ocultó hud_style: %s" % str(opt.visible_row_ids())
		elif OptionValues.label(s, "global_hud_style") != "CUSTOM":
			err = "no pasó a CUSTOM tras cambiar LEVELS"
		opt.handle_input(_key(KEY_UP))
		opt.handle_input(_key(KEY_ENTER))
		if s.global_hud_style() != THEME.DEMO or not opt.visible_row_ids().has("hud_style"):
			err = "Enter en CUSTOM no volvió a DEMO con hud_style"
	opt.free()

	# Táctil: pestaña HUD visible, MOVE HUD abre editor y GLOBAL HUD STYLE funciona.
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	UiInputHints.reset_runtime_state()
	var opt_t: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt_t.auto_step = false
	opt_t.auto_change_scene = false
	opt_t.setup(Vector2i(427, 240), true, s, TEST_CONFIG)
	var tv := opt_t.touch_view()
	opt_t.handle_input(_touch(tv.tab_rect(1).get_center()))
	opt_t.handle_input(_touch(tv.tab_rect(1).get_center(), false))
	tv.advance(1.0)
	if err == "" and opt_t.visible_tab_ids()[opt_t.selected_tab] != "hud":
		err = "toque en tab 1 no abrió hud"
	elif err == "" and not tv.row_ids().has("move_hud"):
		err = "táctil HUD sin move_hud: %s" % str(tv.row_ids())
	elif err == "":
		var right_arrow := tv.arrow_rect("global_hud_style", 1).get_center()
		opt_t.handle_input(_touch(right_arrow))
		opt_t.handle_input(_touch(right_arrow, false))
		if s.global_hud_style() != THEME.CLASSIC:
			err = "flecha táctil en global_hud_style no puso CLASSIC"
		else:
			tv.set_cursor("move_hud")
			var mh_at := tv.row_rect("move_hud").get_center()
			opt_t.handle_input(_touch(mh_at))
			opt_t.handle_input(_touch(mh_at, false))
			tv.advance(1.0)
			if opt_t.layout_editor() == null:
				err = "MOVE HUD en pestaña HUD no abrió el editor"
	opt_t.free()

	_restore(st)
	return true if err == "" else err


func test_cinco_pestanas_caben_en_tres_relaciones() -> Variant:
	var err := ""
	for mobile: bool in [false, true]:
		for view: Vector2i in VIEWS:
			var st := _isolate(mobile, mobile, false)
			var s := UserSettings.active()
			UserSettings.playable_character_count = 2
			s.effect_hud_style = EFFECT.COMPACT
			var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
			opt.auto_step = false
			opt.auto_change_scene = false
			opt.setup(view, mobile, s, TEST_CONFIG)
			opt.selected_tab = opt.visible_tab_ids().find("hud")
			opt.rebuild_tabs()
			var safe := Rect2(ScreenMode.safe_rect(view))
			if mobile:
				var tv := opt.touch_view()
				for i in 5:
					var r := tv.tab_rect(i)
					if not safe.encloses(r):
						err = "táctil %s tab %d fuera de safe: %s vs %s" % [view, i, r, safe]
					if i > 0 and tv.tab_rect(i - 1).end.y > r.position.y:
						err = "táctil %s tab %d pisa anterior" % [view, i]
			else:
				var bar := opt.tab_bar()
				var rects := bar.text_rects()
				for i in rects.size():
					if not safe.encloses(rects[i]):
						err = "clásica %s tab %d fuera de safe: %s vs %s" % [view, i, rects[i], safe]
					if i > 0 and rects[i - 1].end.x >= rects[i].position.x:
						err = "clásica %s tab %d pisa anterior" % [view, i]
			opt.free()
			_restore(st)
			if err != "":
				return err
	return true


func test_pausa_tactil_tiene_pestana_hud_en_vivo() -> Variant:
	var st := _isolate(true, true, false)
	var s := UserSettings.active()
	var menu := PauseMenu.new()
	menu.options_factory = func() -> Node2D:
		var p := PauseOptionsPanel.new()
		p.config_path = TEST_CONFIG
		return p
	menu.setup(Vector2i(427, 240), s, true)
	menu.open()
	menu.touch_view().advance(1.0)
	menu.touch_view().option_activated.emit("options")
	var panel := menu.options_panel() as PauseOptionsPanel
	var err := ""
	if panel == null or panel.visible_tab_ids() != ["video", "hud", "controls", "game", "engine"]:
		err = "pausa táctil pestañas: %s" % (str(panel.visible_tab_ids()) if panel != null else "null")
	else:
		panel.touch_view().tab_selected.emit(1)
		panel.touch_view().row_stepped.emit("global_hud_style", 1)
		if s.global_hud_style() != THEME.CLASSIC:
			err = "pausa táctil no cambió global_hud_style a CLASSIC"
	menu.free()
	_restore(st)
	return true if err == "" else err
