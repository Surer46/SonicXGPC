extends RefCounted
## Pruebas de A215: Act Select táctil + ocultado de icono en Main Menu bloqueado.

const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")
const A97 := preload("res://engine/tests/test_a97_act_select_completo.gd")
const VIEW := Vector2i(520, 240)
const VIEWS := [
	Vector2i(320, 240),
	Vector2i(384, 240),
	Vector2i(426, 240),
	Vector2i(520, 240),
]
const CONFIG_PATH := "user://test_a215_settings.cfg"


static func _isolate(mobile := true) -> Dictionary:
	var st := {
		"config": ScreenMode.config_path,
	}
	ScreenMode.config_path = CONFIG_PATH
	DirAccess.remove_absolute(CONFIG_PATH)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	GameProgress.force_debug_build = true
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.reset_character_session()
	MenuAudio.enter()
	_audio().stop_all()
	return st


static func _restore(st: Dictionary) -> void:
	_audio().stop_all()
	DirAccess.remove_absolute(CONFIG_PATH)
	ScreenMode.config_path = str(st["config"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.reset_character_session()


static func _audio() -> GameAudio:
	return GameAudio.shared()


static func _clear_audio() -> void:
	_audio().stop_effects(true)


static func _heard_exact(want: String, count := 1) -> String:
	var audio := _audio()
	var total := audio.active_effect_count()
	var matches := audio.sample_count(want) if want != "" else 0
	audio.stop_effects(true)
	var expected := 0 if want == "" else count
	if total == expected and matches == expected:
		return ""
	return "esperaba '%s' x%d, total=%d matches=%d" % [want, expected, total, matches]


static func _catalog_mixed() -> Array:
	return [
		{
			"id": "wood_works",
			"nombre": "WOOD WORKS",
			"miniatura": "res://assets/ui/zonas/wood_works.png",
			"actos": [
				{"nombre": "ACT 1", "escena": ""},
			],
		},
		{
			"id": "final_fall",
			"nombre": "FINAL FALL",
			"miniatura": "res://assets/ui/zonas/final_fall.png",
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/final_fall/act1.tscn"},
				{"nombre": "ACT 2", "escena": "res://levels/final_fall/act2.tscn"},
			],
		},
		{
			"id": "peak_panic",
			"nombre": "PEAK PANIC",
			"miniatura": "res://assets/ui/zonas/peak_panic.png",
			"en_desarrollo": true,
			"actos": [
				{"nombre": "ACT 1", "escena": "res://levels/peak_panic/act1.tscn", "en_desarrollo": true},
			],
		},
	]


static func _screen(
	size: Vector2i = VIEW,
	mobile := true,
	catalog: Variant = null,
	check_scenes := true,
	chars: Variant = null
) -> ActSelectScreen:
	var scr: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	scr.setup(size, mobile, UserSettings.active(), catalog, check_scenes, chars)
	A97.skip_section_step(scr)
	return scr


static func _touch(pos: Vector2, pressed: bool, idx := 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _tap(scr: ActSelectScreen, pos: Vector2) -> void:
	scr.handle_input(_touch(pos, true))
	scr.handle_input(_touch(pos, false))
	scr.touch_view().advance(1.0)


static func _drag(scr: ActSelectScreen, from: Vector2, to: Vector2) -> void:
	scr.handle_input(_touch(from, true))
	var ev := InputEventScreenDrag.new()
	ev.position = to
	scr.handle_input(ev)


static func _drag_to(scr: ActSelectScreen, to: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.position = to
	scr.handle_input(ev)


static func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	return ev


static func _placed(piece: TouchPiece) -> Rect2:
	var rect := piece.logical_rect()
	rect.position += piece.position
	return rect


func test_a_visibilidad_tactil_pc_y_volumen() -> Variant:
	var st := _isolate(false)
	var pc := _screen(VIEW, false)
	var pc_ok := not pc.touch_view().visible and pc.classic_view().visible \
		and pc.classic_view().input_hints().visible and pc.find_children("*", "MenuTouchControls", true, false).is_empty()
	pc.free()
	_restore(st)

	st = _isolate(true)
	var mob := _screen(VIEW, true)
	var view := mob.touch_view()
	var mob_ok := view.visible and not mob.classic_view().visible \
		and not mob.classic_view().input_hints().visible and mob.is_debug_label_visible() \
		and mob.find_children("*", "MenuTouchControls", true, false).is_empty()

	# Botón de volumen no debe cambiar a la vista clásica.
	var vol_consumed := mob.handle_input(_key(KEY_VOLUMEUP))
	var vol_ok := not vol_consumed and view.visible and not mob.classic_view().visible

	# Teclado real sí vuelve a la vista clásica; primer toque vuelve sin activar.
	var prev_zone := mob.selected_zone_index
	var prev_act := mob.selected_act_index
	mob.handle_input(_key(KEY_RIGHT)) # confirma el personaje: paso ACTO
	mob.handle_input(_key(KEY_RIGHT))
	var back_classic := not view.visible and mob.classic_view().visible \
		and (mob.selected_act_index != prev_act or mob.selected_zone_index != prev_zone)
	var saved_zone := mob.selected_zone_index
	var saved_act := mob.selected_act_index
	var req: Array[String] = []
	mob.scene_requested.connect(func(p: String) -> void: req.append(p))
	_tap(mob, view.back_button().position)
	var back_touch := view.visible and not mob.classic_view().visible \
		and mob.selected_zone_index == saved_zone and mob.selected_act_index == saved_act \
		and req.is_empty()
	mob.free()
	_restore(st)

	if not pc_ok:
		return "en PC debe verse la vista clásica y ayudas"
	if not mob_ok:
		return "en móvil debe verse la vista táctil, DEBUG y sin MenuTouchControls"
	if not vol_ok:
		return "KEY_VOLUMEUP no debe cambiar a la vista clásica ni consumirse"
	if not back_classic or not back_touch:
		return "cambio clásico/táctil falló: classic=%s touch=%s req=%s" % [str(back_classic), str(back_touch), str(req)]
	return true


func test_b_estados_locked_dev_y_personajes() -> Variant:
	var st := _isolate(true)
	var chars := [
		{"id": "sonic", "nombre": "SONIC", "retrato": "res://assets/ui/personajes/sonic.png", "listo": true},
		{"id": "tails", "nombre": "TAILS", "retrato": "res://assets/ui/personajes/tails.png", "listo": true},
		{"id": "knuckles", "nombre": "KNUCKLES", "retrato": "res://assets/ui/personajes/knuckles.png", "listo": false},
	]
	var scr := _screen(VIEW, true, _catalog_mixed(), false, chars)
	var view := scr.touch_view()
	var err := ""

	# Zona 0: WOOD WORKS (1 acto, PENDIENTE -> LOCKED)
	if view.act_plate_count() != 1:
		err += "WOOD WORKS debe tener 1 placa, tiene %d. " % view.act_plate_count()
	if view.act_plate(0).state() != TouchPlate.State.LOCKED:
		err += "WOOD WORKS ACT 1 debe estar LOCKED. "
	if not view.zone_state_label(0).visible or view.zone_state_label(0).text != "LOCKED":
		err += "medallón central bloqueado sin LOCKED. "
	_clear_audio()
	_tap(scr, view.zone_medal(0).position)
	var h := _heard_exact("")
	if scr.phase != ActSelectScreen.Phase.SELECT or h != "":
		err += "tocar medallón bloqueado arrancó o sonó (%s). " % h

	# Tocar personaje listo (Tails) cambia y suena 1 cursor.
	_clear_audio()
	_tap(scr, view.char_medal(1).position)
	h = _heard_exact("blip")
	if scr.chosen_character_id() != "tails" or h != "":
		err += "elegir Tails falló: char=%s (%s). " % [scr.chosen_character_id(), h]

	# Tocar personaje no listo (Knuckles) no tiene efecto ni suena.
	_clear_audio()
	_tap(scr, view.char_medal(2).position)
	h = _heard_exact("")
	if scr.chosen_character_id() != "tails" or h != "":
		err += "tocar Knuckles no listo tuvo efecto: char=%s (%s). " % [scr.chosen_character_id(), h]

	# Zona 2: PEAK PANIC (EN_DESARROLLO en debug -> DEV)
	_tap(scr, view.zone_medal(1).position)
	_clear_audio()
	_tap(scr, view.zone_medal(2).position)
	h = _heard_exact("blip")
	if h != "":
		err += "tocar vecino (%s). " % h
	if not view.act_dev_label(0).visible or view.act_dev_label(0).text != "DEV":
		err += "PEAK PANIC debe mostrar DEV. "
	_clear_audio()
	# En debug, PEAK PANIC (EN_DESARROLLO) es jugable; en release no.
	if scr.is_selected_act_playable() != true:
		err += "PEAK PANIC en debug debería ser jugable. "

	# Zona 1: FINAL FALL (LISTO) -> un toque en ACT 2 lo recuerda y pregunta la forma.
	_tap(scr, view.zone_medal(1).position)
	if scr.selected_zone_index != 1:
		err += "no volvió a zona 1 (está en %d, medal1=%s, char_col=%d). " % [
			scr.selected_zone_index, str(view.zone_medal(1).position), view._char_col_right
		]
	else:
		_clear_audio()
		_tap(scr, view.act_plate(1).hit_rect().get_center())
		h = _heard_exact("ding_fix")
		if scr.selected_act_index != 1:
			err += "elegir ACT 2 falló: act=%d. " % scr.selected_act_index
		if ActSelectScreen.remembered_scene() != "res://levels/final_fall/act2.tscn":
			err += "no recordó ACT 2: %s. " % ActSelectScreen.remembered_scene()
		if scr.phase != ActSelectScreen.Phase.FORM_SELECT or h != "":
			err += "jugar ACT 2 falló: phase=%d (%s). " % [scr.phase, h]

	scr.free()
	_restore(st)
	return true if err == "" else err


func test_c_arrastre_sonidos_y_cancelacion() -> Variant:
	var st := _isolate(true)
	var scr := _screen(VIEW, true, _catalog_mixed(), false)
	var view := scr.touch_view()
	var err := ""

	var start := view.zone_medal(0).position
	var spacing := view.zone_medal(1).position.x - start.x

	# Arrastre largo por 2 zonas: un cursor por cambio de elegido.
	_clear_audio()
	_drag(scr, start, start - Vector2(spacing * 1.1, 0))
	var h := _heard_exact("blip", 1)
	if h != "":
		err += "tras pasar 1 zona (%s). " % h
	_drag_to(scr, start - Vector2(spacing * 2.1, 0))
	h = _heard_exact("blip", 1)
	if h != "":
		err += "tras pasar 2 zonas (%s). " % h
	scr.handle_input(_touch(start - Vector2(spacing * 2.1, 0), false))
	view.advance(1.0)
	if scr.selected_zone_index != 2 or scr.phase != ActSelectScreen.Phase.SELECT:
		err += "arrastre no fijó zona 2 o activó: z=%d phase=%d. " % [scr.selected_zone_index, scr.phase]

	# Cancelar arrastre con pausa/foco devuelve la zona original.
	var origin := view.zone_medal(2).position
	_drag(scr, origin, origin + Vector2(spacing * 1.2, 0))
	view.notification(Node.NOTIFICATION_PAUSED)
	scr.handle_input(_touch(origin + Vector2(spacing * 1.2, 0), false))
	view.advance(1.0)
	if scr.selected_zone_index != 2 or view.selected_zone_index() != 2:
		err += "cancelación no restauró zona 2: %d/%d. " % [scr.selected_zone_index, view.selected_zone_index()]

	# Toque en botón volver suena exactamente 1 back.
	_clear_audio()
	var req: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: req.append(p))
	_tap(scr, view.back_button().position)
	h = _heard_exact("ding_fix")
	if req != [MenuRoutes.MAIN_MENU_SCENE] or h != "":
		err += "volver falló: req=%s (%s). " % [str(req), h]

	# Toque fuera no suena nada.
	_clear_audio()
	_tap(scr, Vector2(510, 10))
	h = _heard_exact("")
	if h != "":
		err += "toque fuera (%s). " % h

	scr.free()
	_restore(st)
	return true if err == "" else err


func test_d_main_menu_oculta_icono_en_bloqueada() -> Variant:
	var st := _isolate(true)
	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = false
	var menu := MainMenuScreen.new()
	menu.auto_step = false
	menu.auto_change_scene = false
	menu.auto_quit = false
	menu.setup(VIEW, true, UserSettings.active())
	var view := menu.touch_view()
	var ta_idx := menu.visible_row_ids().find(MainMenuScreen.ROW_ID_TIME_ATTACK)
	var err := ""
	if ta_idx < 0:
		err = "no existe TIME ATTACK"
	elif not view.locked_node(ta_idx).visible:
		err = "TIME ATTACK debe estar bloqueada"
	elif view.art_node(ta_idx).visible:
		err = "el icono de TIME ATTACK debe ocultarse mientras esté bloqueada"
	menu.free()
	_restore(st)
	return true if err == "" else err


func test_e_geometria_cuatro_vistas() -> Variant:
	var st := _isolate(true)
	var err := ""
	for size: Vector2i in VIEWS:
		var scr := _screen(size, true, _catalog_mixed(), false)
		var view := scr.touch_view()
		var bounds := Rect2(Vector2.ZERO, Vector2(size))
		for zi in [0, 1, 2]:
			view._selected_zone = zi
			scr.selected_zone_index = zi
			scr._push_touch_state()
			view.advance(1.0)
			var must_fit: Array[Rect2] = [
				scr.header().rect(),
				_placed(view.zone_medal(zi)),
				_placed(view.title_node()),
				_placed(view.dots_node()),
				_placed(view.back_button()),
			]
			for ci in view.char_count():
				must_fit.append(_placed(view.char_medal(ci)))
				if view.char_medal(ci).hit_rect().size.x < TouchPiece.MIN_HIT:
					err += "%s char %d hit pequeño. " % [str(size), ci]
			for ai in view.act_plate_count():
				must_fit.append(_placed(view.act_plate(ai)))
				if view.act_plate(ai).hit_rect().size.y < TouchPiece.MIN_HIT:
					err += "%s plate %d hit pequeño. " % [str(size), ai]
			if view.back_button().hit_rect().size.x < TouchPiece.MIN_HIT:
				err += "%s back hit pequeño. " % str(size)
			for r: Rect2 in must_fit:
				if not bounds.encloses(r):
					err += "%s z%d fuera de vista: %s. " % [str(size), zi, str(r)]
			for a in must_fit.size():
				for b in range(a + 1, must_fit.size()):
					if must_fit[a].intersects(must_fit[b]):
						err += "%s z%d solape %s con %s. " % [str(size), zi, str(must_fit[a]), str(must_fit[b])]
			if err != "":
				break
		scr.free()
		if err != "":
			break
	_restore(st)
	return true if err == "" else err


func test_f_carrusel_desliza_sin_saltar() -> Variant:
	var st := _isolate(true)
	var scr := _screen(VIEW, true, _catalog_mixed(), false)
	var view := scr.touch_view()
	var err := ""

	var start_x := view.zone_medal(0).position.x
	var target_x := view.zone_medal(1).position.x
	var spacing := target_x - start_x

	# 1. Tocar la vecina: no salta en 1 fotograma; pasa por valores intermedios y se centra.
	scr.handle_input(_touch(view.zone_medal(1).position, true))
	scr.handle_input(_touch(view.zone_medal(1).position, false))
	if scr.selected_zone_index != 1:
		err += "tocar vecina no fijó zona 1. "
	var tap_positions: Array[float] = []
	for _i in 30:
		view.advance(1.0 / 60.0)
		tap_positions.append(view.zone_medal(1).position.x)
	var tap_mid := false
	for x in tap_positions:
		if x > start_x + 2.0 and x < target_x - 2.0:
			tap_mid = true
			break
	if not tap_mid:
		err += "tocar vecina saltó sin valores intermedios: %s. " % str(tap_positions.slice(0, 6))
	if absf(view.zone_medal(1).position.x - start_x) > 1.0:
		err += "tras tocar vecina no acabó centrada: x=%s (esperaba %s). " % [
			str(view.zone_medal(1).position.x), str(start_x)
		]

	# 2. Volver a zona 0 de golpe al cambiar de vista (clásica -> táctil).
	scr.handle_input(_key(KEY_RIGHT)) # confirma el personaje: paso ACTO
	scr.handle_input(_key(KEY_UP))
	if scr.selected_zone_index != 0 or view.visible:
		err += "teclado no volvió a zona 0 y vista clásica. "
	_tap(scr, view.back_button().position)
	if not view.visible or absf(view.zone_medal(0).position.x - start_x) > 1.0:
		err += "al volver a táctil no colocó zona 0 de golpe: vis=%s x=%s. " % [
			str(view.visible), str(view.zone_medal(0).position.x)
		]

	# 3. Arrastre no se corta al cambiar de zona y sigue respondiendo al segundo tramo.
	var drag_start := view.zone_medal(0).position
	scr.handle_input(_touch(drag_start, true))
	var step1 := drag_start - Vector2(spacing * 0.6, 0)
	_drag_to(scr, step1)
	if scr.selected_zone_index != 1:
		err += "arrastre no cambió a zona 1 al cruzar mitad: z=%d. " % scr.selected_zone_index
	if not view._dragging:
		err += "arrastre se cortó al cambiar de zona. "
	var pos_after_step1 := view.zone_medal(1).position.x
	var step2 := drag_start - Vector2(spacing * 0.9, 0)
	_drag_to(scr, step2)
	if view.zone_medal(1).position.x >= pos_after_step1 - 1.0:
		err += "segundo tramo de arrastre no movió el carrusel: antes=%s ahora=%s. " % [
			str(pos_after_step1), str(view.zone_medal(1).position.x)
		]
	scr.handle_input(_touch(step2, false))
	view.advance(1.0)
	if scr.selected_zone_index != 1 or absf(view.zone_medal(1).position.x - start_x) > 1.0:
		err += "tras soltar arrastre no quedó en zona 1: z=%d x=%s. " % [
			scr.selected_zone_index, str(view.zone_medal(1).position.x)
		]

	# 4. Soltar un arrastre rápido (flick +1 desde zona 1 hacia zona 2) desliza sin saltar.
	var flick_start := view.zone_medal(1).position
	scr.handle_input(_touch(flick_start, true))
	view.advance(0.01)
	var flick_end := flick_start - Vector2(spacing * 0.25, 0)
	_drag_to(scr, flick_end)
	view.advance(0.01)
	scr.handle_input(_touch(flick_end, false))
	var release_x := view.zone_medal(2).position.x
	var flick_positions: Array[float] = []
	for _i in 35:
		view.advance(1.0 / 60.0)
		flick_positions.append(view.zone_medal(2).position.x)
	var flick_mid := false
	for x in flick_positions:
		if absf(x - release_x) > 2.0 and absf(x - start_x) > 2.0:
			flick_mid = true
			break
	if not flick_mid:
		err += "flick saltó sin valores intermedios: release=%s pos=%s. " % [
			str(release_x), str(flick_positions.slice(0, 6))
		]
	if absf(view.zone_medal(2).position.x - start_x) > 1.0 or scr.selected_zone_index != 2:
		err += "tras flick no acabó centrado en zona 2: z=%d x=%s (esperaba %s). " % [
			scr.selected_zone_index, str(view.zone_medal(2).position.x), str(start_x)
		]

	scr.free()
	_restore(st)
	return true if err == "" else err
