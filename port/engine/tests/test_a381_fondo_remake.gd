extends RefCounted
## A381: ajuste PEAK PANIC BG en GAME (ORIGINAL / REMAKE), ausente en la pausa,
## y fondo remake del Acto 1 de Peak Panic sin huecos en 4:3, 16:9 y 21:9.

const TEST_CONFIG := "user://test_a381_settings.cfg"
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const ACT_1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const ACT_2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const BG := preload("res://levels/peak_panic/common/peak_panic_background.gd")
const PP_PARALLAX := preload("res://levels/peak_panic/common/peak_panic_parallax.gd")
const WIDE := Vector2i(427, 240)
const VIEWS: Array[Vector2i] = [
	Vector2i(320, 224),
	Vector2i(427, 240),
	Vector2i(560, 240),
]

const REMAKE_SPECS: Array[Array] = [
	["act1_sky", 0, 0.01, 0.0],
	["act1_aurora", 0, 0.03, 0.0],
	["act1_mountains", 62, 0.06, 0.0],
	["act1_rocks_far", 124, 0.11, 0.0],
	["act1_rocks_mid", 154, 0.17, 52.0],
	["act1_pines", 164, 0.21, 0.0],
	["act1_rocks_near", 192, 0.28, 106.0],
]


static func _isolate() -> Dictionary:
	var state := {
		"config": ScreenMode.config_path,
		"selected": ScreenMode.selected,
		"debug": GameProgress.force_debug_build,
	}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	TouchAvailability.force_gamepad = null
	UiInputHints.reset_runtime_state()
	GameProgress.force_debug_build = null
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return state


static func _restore(state: Dictionary) -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(state["config"])
	ScreenMode.selected = state["selected"]
	GameProgress.force_debug_build = state["debug"]
	TouchAvailability.force_gamepad = null
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	AudioCatalog.set_zone("")
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _open(path: String, view := WIDE) -> Node2D:
	var prev := MenuRoutes.launched_character_id
	MenuRoutes.launched_character_id = "sonic"
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.with_audio = false
	var ok: bool = scene.setup(view, true, InputSource.new())
	MenuRoutes.launched_character_id = prev
	if ok:
		return scene
	scene.free()
	return null


static func _close(scene: Node2D) -> void:
	if scene != null:
		scene.free()
	AudioCatalog.set_zone("")


static func _joy(btn: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = true
	return ev


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


func test_por_defecto_guardado_y_valor_invalido() -> Variant:
	var st := _isolate()
	var s := UserSettings.new()
	var err := ""
	if s.background_style != UserSettings.BackgroundStyle.ORIGINAL \
			or OptionValues.label(s, "background_style") != "ORIGINAL":
		err += "por defecto no es ORIGINAL: %d; " % s.background_style

	s.background_style = UserSettings.BackgroundStyle.REMAKE
	if OptionValues.label(s, "background_style") != "REMAKE":
		err += "etiqueta REMAKE incorrecta; "
	if not s.save_to(TEST_CONFIG):
		err += "no guardó; "
	var loaded := UserSettings.new()
	if not loaded.load_from(TEST_CONFIG) \
			or loaded.background_style != UserSettings.BackgroundStyle.REMAKE:
		err += "no recuperó REMAKE: %d; " % loaded.background_style

	loaded.background_style = UserSettings.BackgroundStyle.ORIGINAL
	loaded.save_to(TEST_CONFIG)
	var loaded_orig := UserSettings.new()
	loaded_orig.load_from(TEST_CONFIG)
	if loaded_orig.background_style != UserSettings.BackgroundStyle.ORIGINAL:
		err += "no recuperó ORIGINAL; "

	var cfg_bad := ConfigFile.new()
	cfg_bad.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_BACKGROUND_STYLE, "hd")
	cfg_bad.save(TEST_CONFIG)
	var s_bad := UserSettings.new()
	s_bad.load_from(TEST_CONFIG)
	if s_bad.background_style != UserSettings.BackgroundStyle.ORIGINAL:
		err += "valor desconocido no cayó en ORIGINAL: %d; " % s_bad.background_style

	var cfg_type := ConfigFile.new()
	cfg_type.set_value(UserSettings.SECTION_GAME, UserSettings.KEY_BACKGROUND_STYLE, 99)
	cfg_type.save(TEST_CONFIG)
	var s_type := UserSettings.new()
	s_type.load_from(TEST_CONFIG)
	if s_type.background_style != UserSettings.BackgroundStyle.ORIGINAL:
		err += "tipo inválido no cayó en ORIGINAL: %d; " % s_type.background_style

	_restore(st)
	return true if err == "" else err


func test_fila_en_options_y_ausente_en_pausa() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	# Clásica de OptionsScreen: aparece en GAME justo después de CAMERA.
	var opt: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt.auto_step = false
	opt.auto_change_scene = false
	opt.setup(WIDE, false, s, TEST_CONFIG)
	opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
	opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
	opt.handle_input(_joy(JOY_BUTTON_RIGHT_SHOULDER))
	var rows := opt.visible_row_ids()
	var cam_idx := rows.find("camera")
	var bg_idx := rows.find("background_style")
	if cam_idx < 0 or bg_idx != cam_idx + 1:
		err += "clásica GAME sin background_style tras camera: %s; " % str(rows)
	var row := opt.option_row("background_style")
	if row == null or row.label != "PEAK PANIC BG" or row.value_text != "ORIGINAL":
		err += "fila clásica mal: %s; " % (row.label + "=" + row.value_text if row != null else "null")
	for _i in bg_idx:
		opt.handle_input(_key(KEY_DOWN))
	opt.handle_input(_key(KEY_RIGHT))
	if s.background_style != UserSettings.BackgroundStyle.REMAKE \
			or opt.option_row("background_style").value_text != "REMAKE":
		err += "cambiar en clásica no aplicó REMAKE; "
	opt.free()

	# Táctil de OptionsScreen: también aparece en GAME.
	s.background_style = UserSettings.BackgroundStyle.ORIGINAL
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	var opt_t: OptionsScreen = OPTIONS_SCENE.instantiate()
	opt_t.auto_step = false
	opt_t.auto_change_scene = false
	opt_t.setup(WIDE, true, s, TEST_CONFIG)
	opt_t._on_touch_tab(3)
	var t_rows := opt_t.visible_row_ids()
	if t_rows.find("background_style") != t_rows.find("camera") + 1:
		err += "táctil GAME sin background_style tras camera: %s; " % str(t_rows)
	opt_t.free()

	# Pausa táctil: NO aparece en GAME.
	var panel_t := PauseOptionsPanel.new()
	panel_t.config_path = TEST_CONFIG
	panel_t.open(WIDE, s, true)
	panel_t._on_touch_tab(3)
	if panel_t.row_ids().has("background_style"):
		err += "pausa táctil muestra background_style: %s; " % str(panel_t.row_ids())
	panel_t.free()

	# Pausa clásica: NO aparece en la lista GENERAL.
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	var panel_c := PauseOptionsPanel.new()
	panel_c.config_path = TEST_CONFIG
	panel_c.open(WIDE, s, false)
	if panel_c.row_ids().has("background_style"):
		err += "pausa clásica muestra background_style: %s; " % str(panel_c.row_ids())
	panel_c.free()

	# También sale en la versión publicada: Peak Panic ya está terminada.
	GameProgress.force_debug_build = false
	var release_tabs := OptionRows.build_tabs(false, false, true, s, false)
	var release_game: Array = release_tabs[3]["rows"]
	if not release_game.any(func(r: Dictionary) -> bool: return str(r["id"]) == "background_style"):
		err += "no sale en la versión publicada; "

	_restore(st)
	return true if err == "" else err


func test_remake_acto_1_capas_visibilidad_y_acto_2_original() -> Variant:
	var st := _isolate()
	UserSettings.active().background_style = UserSettings.BackgroundStyle.REMAKE
	var err := ""

	var sc1 := _open(ACT_1, WIDE)
	if sc1 == null:
		_restore(st)
		return "no cargó Acto 1"
	var px1: LevelParallax = sc1.parallax
	sc1.level.triggers.resume_background(BG.OUTSIDE)
	sc1.level.camera.cam_x = 0
	sc1.level.camera.cam_y = 200
	px1.step(sc1.level)

	# Orden atrás->delante, visibilidad, Y y desplazamiento inicial.
	var last_idx := -1
	var top: int = sc1.level.camera.view_y()
	for spec in REMAKE_SPECS:
		var name_id := str(spec[0])
		var want_y := int(spec[1])
		var init_x := float(spec[3])
		var p := px1.piece(name_id)
		if p == null:
			err += "falta capa %s; " % name_id
			continue
		var idx := px1.pieces.find(p)
		if idx <= last_idx:
			err += "orden incorrecto en %s (%d <= %d); " % [name_id, idx, last_idx]
		last_idx = idx
		if not p.sprite.visible:
			err += "%s oculta en exterior; " % name_id
		if int(p.sprite.position.y) != top + want_y:
			err += "%s y=%s != %d; " % [name_id, str(p.sprite.position.y), top + want_y]
		if int(p.sprite.position.x) != int(-init_x):
			err += "%s x inicial=%s != %d; " % [name_id, str(p.sprite.position.x), int(-init_x)]

	# Originales de exterior ocultas (incluida Piece 4) e interior oculto.
	var orig_outdoor := PP_PARALLAX.OUTSIDE_PIECES.duplicate()
	orig_outdoor.append("Level_Parallax_Piece 4")
	for obj in orig_outdoor:
		var p := px1.piece(obj)
		if p != null and p.sprite.visible:
			err += "original %s visible en REMAKE exterior; " % obj
	for obj in PP_PARALLAX.INSIDE_PIECES:
		var p := px1.piece(obj)
		if p != null and p.sprite.visible:
			err += "interior %s visible en exterior; " % obj

	# Al mover la cámara en X, cada capa avanza su fracción en píxel entero.
	sc1.level.camera.cam_x = 1000
	px1.step(sc1.level)
	for spec in REMAKE_SPECS:
		var name_id := str(spec[0])
		var speed := float(spec[2])
		var init_x := float(spec[3])
		var p := px1.piece(name_id)
		if p == null:
			continue
		var expected_x := int(1000.0 + fmod(-1000.0 * speed - init_x, float(p.a)))
		if int(p.sprite.position.x) != expected_x:
			err += "%s en cam_x=1000: x=%s != %d; " % [name_id, str(p.sprite.position.x), expected_x]

	# En interior: remake oculto, interior original visible.
	sc1.level.triggers.resume_background(BG.INSIDE)
	px1.step(sc1.level)
	for spec in REMAKE_SPECS:
		var p := px1.piece(str(spec[0]))
		if p != null and p.sprite.visible:
			err += "%s visible en interior; " % str(spec[0])
	for obj in PP_PARALLAX.INSIDE_PIECES:
		var p := px1.piece(obj)
		if p == null or not p.sprite.visible:
			err += "interior %s oculta en INSIDE; " % obj
	_close(sc1)

	# Acto 2: con REMAKE también usa sus capas remake (A412) y oculta el original.
	var sc2 := _open(ACT_2, WIDE)
	if sc2 == null:
		_restore(st)
		return "no cargó Acto 2"
	var px2: LevelParallax = sc2.parallax
	if px2.piece("act1_sky") == null or px2.piece("act2_cave_back") == null:
		err += "Acto 2 no añadió capas remake; "
	sc2.level.triggers.resume_background(BG.OUTSIDE)
	px2.step(sc2.level)
	if px2.piece("Level_Parallax_Piece 1").sprite.visible:
		err += "Acto 2 dejó visible el fondo original con REMAKE; "
	_close(sc2)

	_restore(st)
	return true if err == "" else err


func test_cambiar_ajuste_con_nivel_montado_no_cambia_fondo() -> Variant:
	var st := _isolate()
	var s := UserSettings.active()
	var err := ""

	# Montado en ORIGINAL -> pasar a REMAKE no añade ni muestra capas remake.
	s.background_style = UserSettings.BackgroundStyle.ORIGINAL
	var sc_orig := _open(ACT_1, WIDE)
	var px_orig: LevelParallax = sc_orig.parallax
	sc_orig.level.triggers.resume_background(BG.OUTSIDE)
	px_orig.step(sc_orig.level)
	s.background_style = UserSettings.BackgroundStyle.REMAKE
	px_orig.step(sc_orig.level)
	if px_orig.piece("act1_sky") != null \
			or not px_orig.piece("Level_Parallax_Piece 1").sprite.visible:
		err += "cambiar ORIGINAL->REMAKE alteró el nivel montado; "
	_close(sc_orig)

	# Montado en REMAKE -> pasar a ORIGINAL no oculta el remake ni vuelve al original.
	s.background_style = UserSettings.BackgroundStyle.REMAKE
	var sc_rem := _open(ACT_1, WIDE)
	var px_rem: LevelParallax = sc_rem.parallax
	sc_rem.level.triggers.resume_background(BG.OUTSIDE)
	px_rem.step(sc_rem.level)
	s.background_style = UserSettings.BackgroundStyle.ORIGINAL
	px_rem.step(sc_rem.level)
	if px_rem.piece("act1_sky") == null or not px_rem.piece("act1_sky").sprite.visible \
			or px_rem.piece("Level_Parallax_Piece 1").sprite.visible:
		err += "cambiar REMAKE->ORIGINAL alteró el nivel montado; "
	_close(sc_rem)

	_restore(st)
	return true if err == "" else err


func test_sin_huecos_en_4_3_16_9_y_21_9() -> Variant:
	var st := _isolate()
	UserSettings.active().background_style = UserSettings.BackgroundStyle.REMAKE
	var sc := _open(ACT_1, WIDE)
	if sc == null:
		_restore(st)
		return "no cargó Acto 1"
	var px: LevelParallax = sc.parallax
	sc.level.triggers.resume_background(BG.OUTSIDE)
	var err := ""

	for view in VIEWS:
		sc.resize_view(view)
		for cam_x: int in [0, 123, 1000, 2500]:
			for cam_y: int in [0, 400, 1000]:
				sc.level.camera.cam_x = cam_x
				sc.level.camera.cam_y = cam_y
				px.step(sc.level)
				var top: int = sc.level.camera.view_y()
				for spec in REMAKE_SPECS:
					var name_id := str(spec[0])
					var p := px.piece(name_id)
					var sp := p.sprite
					if sp.position != Vector2(int(sp.position.x), int(sp.position.y)):
						err += "%s pos no entera %s; " % [name_id, str(sp.position)]
					if sp.scale != Vector2.ONE or sp.flip_h or sp.flip_v:
						err += "%s estirado o reflejado; " % name_id
					var left_x := sp.position.x
					var right_x := left_x + sp.region_rect.size.x
					if left_x > cam_x or right_x < cam_x + view.x:
						err += "%s hueco X en %s cam_x=%d: [%.0f, %.0f]; " % [
							name_id, str(view), cam_x, left_x, right_x]
				var sky := px.piece("act1_sky").sprite
				var sky_top := sky.position.y
				var sky_bot := sky_top + sky.region_rect.size.y
				if sky_top > top or sky_bot < top + view.y:
					err += "hueco Y cielo en %s top=%d: [%.0f, %.0f]; " % [
						str(view), top, sky_top, sky_bot]
				var near := px.piece("act1_rocks_near").sprite
				if near.position.y + near.region_rect.size.y < top + view.y:
					err += "hueco inferior rocks_near en %s; " % str(view)
				if err != "":
					break
			if err != "":
				break
		if err != "":
			break

	_close(sc)
	_restore(st)
	return true if err == "" else err
