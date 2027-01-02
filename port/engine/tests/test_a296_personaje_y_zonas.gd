extends RefCounted
## Pruebas de A296: zonas permitidas por personaje y cómo empieza su partida.
##
## - The Doomsday solo admite a Sonic; con Tails y Knuckles sale LOCKED en Act
##   Select (vista clásica y táctil), también en depuración.
## - ActCatalog es la única fuente de la primera zona por personaje.
## - CharacterCatalog declara "inicio_cinematica" para Tails y Knuckles, y
##   "segunda_cinematica" para Knuckles; la partida nueva (ranura vacía y NO
##   SAVE) empieza ahí y sigue sola hasta Final Fall 1.
## - CONTINUE / repetir partida empezada / Act Select no ponen la cinemática.
## - Una partida guardada de Tails nunca ofrece The Doomsday en Data Select.

const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")
const DATA_SELECT_SCENE := preload("res://menus/data_select/data_select_screen.tscn")
const DEATH_EGG_FALL_SCENE := preload("res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn")

const TEST_SAVE := "user://test_a296_saves.json"
const TEST_CONFIG := "user://test_a296_settings.cfg"

const DD_SCENE := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const FF1_SCENE := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2_SCENE := "res://levels/final_fall/act_2/final_fall_2.tscn"

const VIEW_WIDE := Vector2i(427, 240)
const VIEW_TOUCH := Vector2i(520, 240)


static func _all_ready_chars() -> Array[Dictionary]:
	return [
		{
			"id": CharacterCatalog.ID_SONIC,
			"nombre": "SONIC",
			"retrato": "res://assets/ui/personajes/sonic.png",
			"listo": true,
		},
		{
			"id": CharacterCatalog.ID_TAILS,
			"nombre": "TAILS",
			"retrato": "res://assets/ui/personajes/tails.png",
			"listo": true,
			"inicio_cinematica": MenuRoutes.FLIGHT_CUTSCENE_SCENE,
		},
		{
			"id": CharacterCatalog.ID_KNUCKLES,
			"nombre": "KNUCKLES",
			"retrato": "res://assets/ui/personajes/knuckles.png",
			"listo": true,
			"inicio_cinematica": MenuRoutes.FLIGHT_CUTSCENE_SCENE,
			"segunda_cinematica": MenuRoutes.KNUCKLES_CUTSCENE_SCENE,
		},
	]


static func _isolate(mobile: bool = false) -> Dictionary:
	var prev_save := SaveStore.save_path
	var prev_cfg := ScreenMode.config_path
	SaveStore.save_path = TEST_SAVE
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_CONFIG)
	SaveStore.load_saves()
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	MenuAudio.enter()
	GameAudio.shared().stop_all()
	return {"save_path": prev_save, "config_path": prev_cfg}


static func _restore(state: Dictionary) -> void:
	GameAudio.shared().stop_all()
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_CONFIG)
	SaveStore.save_path = str(state["save_path"])
	SaveStore.load_saves()
	ScreenMode.config_path = str(state["config_path"])
	TouchAvailability.reset_runtime_state()
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()


static func _key(keycode: Key, pressed: bool = true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = pressed
	ev.echo = false
	return ev


static func _touch(pos: Vector2, pressed: bool, idx: int = 0) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _tap(scr: ActSelectScreen, pos: Vector2) -> void:
	scr.handle_input(_touch(pos, true))
	scr.handle_input(_touch(pos, false))
	scr.touch_view().advance(1.0)


static func _find_zone(zones: Array[Dictionary], zone_id: String) -> Dictionary:
	for z in zones:
		if str(z.get("id", "")) == zone_id:
			return z
	return {}


static func _make_act_select(size: Vector2i, mobile: bool, chars: Array) -> ActSelectScreen:
	var scr: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	scr.setup(size, mobile, UserSettings.active(), null, true, chars)
	return scr


static func _make_data_select(chars: Array, initial_col: int = 1) -> DataSelectScreen:
	var ds: DataSelectScreen = DATA_SELECT_SCENE.instantiate()
	ds.auto_step = false
	ds.auto_change_scene = false
	ds.setup(VIEW_WIDE, false, UserSettings.active(), initial_col, chars)
	return ds


static func _result(errors: Array[String]) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


static func _check_err(errors: Array[String], ok: bool, msg: String) -> void:
	if not ok:
		errors.append(msg)


func test_catalogo_tres_personajes_debug_y_publicacion() -> Variant:
	var st := _isolate()
	var errors: Array[String] = []

	# Catálogo real: los tres listos (A312), y solo Tails tiene cinemática inicial.
	var real_sonic := CharacterCatalog.find_character(CharacterCatalog.ID_SONIC)
	var real_tails := CharacterCatalog.find_character(CharacterCatalog.ID_TAILS)
	var real_knux := CharacterCatalog.find_character(CharacterCatalog.ID_KNUCKLES)
	_check_err(errors, bool(real_sonic.get("listo", false)), "Sonic debe seguir listo")
	_check_err(errors, bool(real_tails.get("listo", false)), "Tails debe estar listo")
	_check_err(errors, bool(real_knux.get("listo", false)), "Knuckles debe estar listo")
	_check_err(errors, CharacterCatalog.start_cutscene(CharacterCatalog.ID_SONIC) == "", "Sonic no debe tener inicio_cinematica")
	_check_err(errors, CharacterCatalog.start_cutscene(CharacterCatalog.ID_TAILS) == MenuRoutes.FLIGHT_CUTSCENE_SCENE, "Tails debe tener inicio_cinematica = FLIGHT_CUTSCENE_SCENE")
	_check_err(errors, CharacterCatalog.start_cutscene(CharacterCatalog.ID_KNUCKLES) == MenuRoutes.FLIGHT_CUTSCENE_SCENE, "Knuckles debe tener inicio_cinematica = FLIGHT_CUTSCENE_SCENE")
	_check_err(errors, CharacterCatalog.second_cutscene(CharacterCatalog.ID_SONIC) == "", "Sonic no debe tener segunda_cinematica")
	_check_err(errors, CharacterCatalog.second_cutscene(CharacterCatalog.ID_TAILS) == "", "Tails no debe tener segunda_cinematica")
	_check_err(errors, CharacterCatalog.second_cutscene(CharacterCatalog.ID_KNUCKLES) == MenuRoutes.KNUCKLES_CUTSCENE_SCENE, "Knuckles debe tener segunda_cinematica = KNUCKLES_CUTSCENE_SCENE")

	# Primera zona por personaje en ActCatalog.
	_check_err(errors, ActCatalog.first_zone_id(CharacterCatalog.ID_SONIC) == "the_doomsday", "primera zona de Sonic != the_doomsday")
	_check_err(errors, ActCatalog.first_zone_id(CharacterCatalog.ID_TAILS) == "final_fall", "primera zona de Tails != final_fall")
	_check_err(errors, ActCatalog.first_zone_id(CharacterCatalog.ID_KNUCKLES) == "final_fall", "primera zona de Knuckles != final_fall")
	_check_err(errors, ActCatalog.first_zone_index(CharacterCatalog.ID_SONIC) == 0, "first_zone_index Sonic != 0")
	_check_err(errors, ActCatalog.first_zone_index(CharacterCatalog.ID_TAILS) == 1, "first_zone_index Tails != 1")
	_check_err(errors, ActCatalog.first_zone_index(CharacterCatalog.ID_KNUCKLES) == 1, "first_zone_index Knuckles != 1")

	# En depuración: The Doomsday jugable solo para Sonic; Final Fall 1 y 2
	# jugables para los tres.
	GameProgress.force_debug_build = true
	GameProgress.force_completed_acts = 0
	for ch_id in [CharacterCatalog.ID_SONIC, CharacterCatalog.ID_TAILS, CharacterCatalog.ID_KNUCKLES]:
		var vis := ActCatalog.visible_zones(ActCatalog.ZONES, true, ch_id)
		var dd := _find_zone(vis, "the_doomsday")
		var ff := _find_zone(vis, "final_fall")
		var want_dd: bool = ch_id == CharacterCatalog.ID_SONIC
		_check_err(errors, bool(dd.get("jugable", false)) == want_dd, "debug %s: the_doomsday jugable=%s" % [ch_id, str(dd.get("jugable", false))])
		_check_err(errors, bool(dd.get("bloqueada", true)) == (not want_dd), "debug %s: the_doomsday bloqueada" % ch_id)
		var dd_act: Dictionary = (dd["actos"] as Array)[0]
		_check_err(errors, bool(dd_act.get("jugable", false)) == want_dd, "debug %s: the_doomsday acto jugable" % ch_id)
		_check_err(errors, bool(dd_act.get("bloqueado", true)) == (not want_dd), "debug %s: the_doomsday acto bloqueado" % ch_id)
		var ff_acts: Array = ff["actos"]
		_check_err(errors, bool((ff_acts[0] as Dictionary).get("jugable", false)), "debug %s: final_fall 1 debe ser jugable" % ch_id)
		_check_err(errors, bool((ff_acts[1] as Dictionary).get("jugable", false)), "debug %s: final_fall 2 debe ser jugable" % ch_id)

	# En publicación con 2 actos completados:
	# - Sonic alcanza The Doomsday (0) y Final Fall 1 (1); Final Fall 2 (2) sigue bloqueado.
	# - Tails y Knuckles no juegan The Doomsday (bloqueado aunque esté alcanzado),
	#   pero ese acto cuenta en el avance: igual que Sonic, Final Fall 2 sigue
	#   bloqueado.
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 2
	for ch_id in [CharacterCatalog.ID_SONIC, CharacterCatalog.ID_TAILS, CharacterCatalog.ID_KNUCKLES]:
		var vis := ActCatalog.visible_zones(ActCatalog.ZONES, true, ch_id)
		var dd := _find_zone(vis, "the_doomsday")
		var ff := _find_zone(vis, "final_fall")
		var ff_acts: Array = ff["actos"]
		if ch_id == CharacterCatalog.ID_SONIC:
			_check_err(errors, bool(dd.get("jugable", false)), "pub sonic: the_doomsday debe ser jugable")
			_check_err(errors, bool((ff_acts[0] as Dictionary).get("jugable", false)), "pub sonic: ff1 debe ser jugable")
			_check_err(errors, not bool((ff_acts[1] as Dictionary).get("jugable", true)), "pub sonic: ff2 debe estar bloqueado")
		else:
			_check_err(errors, not bool(dd.get("jugable", true)), "pub %s: the_doomsday debe estar bloqueado" % ch_id)
			_check_err(errors, bool((ff_acts[0] as Dictionary).get("jugable", false)), "pub %s: ff1 debe ser jugable" % ch_id)
			_check_err(errors, not bool((ff_acts[1] as Dictionary).get("jugable", true)), "pub %s: ff2 debe estar bloqueado" % ch_id)

	# Con 3 actos completados, los dos de Final Fall abiertos.
	GameProgress.force_completed_acts = 3
	for ch_id in [CharacterCatalog.ID_TAILS, CharacterCatalog.ID_KNUCKLES]:
		var ff := _find_zone(ActCatalog.visible_zones(ActCatalog.ZONES, true, ch_id), "final_fall")
		for act: Dictionary in ff["actos"]:
			_check_err(errors, bool(act.get("jugable", false)), "pub %s con 3: %s debe ser jugable" % [ch_id, act["nombre"]])

	_restore(st)
	return _result(errors)


func test_act_select_clasico_y_tactil_recalcula_al_cambiar_personaje() -> Variant:
	var errors: Array[String] = []
	var chars := _all_ready_chars()

	# Vista clásica.
	var st := _isolate(false)
	GameProgress.force_debug_build = true
	var scr := _make_act_select(VIEW_WIDE, false, chars)
	_check_err(errors, scr.selected_zone_name() == "THE DOOMSDAY", "clásico inicial debe ser THE DOOMSDAY")
	_check_err(errors, scr.is_current_zone_playable(), "clásico sonic: the_doomsday jugable")

	# Cambiar a Tails: The Doomsday sigue a la vista, pero LOCKED.
	scr.handle_input(_key(KEY_ENTER, true)) # ZONAS NORMALES
	scr.handle_input(_key(KEY_DOWN, true))
	_check_err(errors, scr.selected_character_id() == CharacterCatalog.ID_TAILS, "debió elegir Tails")
	_check_err(errors, scr.selected_zone_name() == "THE DOOMSDAY", "la zona bloqueada debe quedarse a la vista")
	_check_err(errors, not scr.is_current_zone_playable(), "tails: the_doomsday no jugable")
	_check_err(errors, scr.classic_view().thumb_locked_label_node().visible, "tails: falta LOCKED en clásico")
	_check_err(errors, scr.classic_view().thumb_locked_label_node().text == "LOCKED", "tails: texto LOCKED incorrecto")

	# Intentar entrar no lanza nada y la vista clásica devuelve rechazo.
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	scr.handle_input(_key(KEY_ENTER, true)) # paso ACTO
	_check_err(errors, scr.pick_step == ActSelectScreen.PickStep.ACT, "tails: no pasó al paso ACTO")
	var opened := scr.handle_input(_key(KEY_ENTER, true))
	_check_err(errors, not opened and scr.phase == ActSelectScreen.Phase.SELECT, "tails no debe entrar a the_doomsday")
	_check_err(errors, requested.is_empty(), "tails no debe emitir scene_requested en the_doomsday")

	# Cambiar a Knuckles: sigue LOCKED en The Doomsday.
	scr.handle_input(_key(KEY_ESCAPE, true)) # vuelve al paso PERSONAJE
	scr.handle_input(_key(KEY_DOWN, true))
	_check_err(errors, scr.selected_character_id() == CharacterCatalog.ID_KNUCKLES, "debió elegir Knuckles")
	_check_err(errors, scr.selected_zone_name() == "THE DOOMSDAY", "knuckles: la zona sigue a la vista")
	_check_err(errors, not scr.is_current_zone_playable(), "knuckles: the_doomsday no jugable")
	_check_err(errors, scr.classic_view().thumb_locked_label_node().visible, "knuckles: falta LOCKED en clásico")

	# Volver a Sonic: vuelve a ser jugable.
	scr.handle_input(_key(KEY_DOWN, true))
	_check_err(errors, scr.selected_character_id() == CharacterCatalog.ID_SONIC, "debió volver a Sonic")
	_check_err(errors, scr.is_current_zone_playable(), "sonic: the_doomsday vuelve a ser jugable")
	_check_err(errors, not scr.classic_view().thumb_locked_label_node().visible, "sonic: no debe mostrar LOCKED")
	scr.free()
	_restore(st)

	# Vista táctil.
	var st_t := _isolate(true)
	GameProgress.force_debug_build = true
	var scr_t := _make_act_select(VIEW_TOUCH, true, chars)
	var tv := scr_t.touch_view()
	_check_err(errors, scr_t.selected_zone_name() == "THE DOOMSDAY", "táctil inicial debe ser THE DOOMSDAY")
	_check_err(errors, not tv.zone_state_label(0).visible, "táctil sonic: no debe mostrar LOCKED")
	_check_err(errors, tv.act_plate(0).state() != TouchPlate.State.LOCKED, "táctil sonic: placa no bloqueada")

	_tap(scr_t, tv.char_medal(1).position) # Tails
	_check_err(errors, scr_t.chosen_character_id() == CharacterCatalog.ID_TAILS, "táctil debió elegir Tails")
	_check_err(errors, scr_t.selected_zone_name() == "THE DOOMSDAY", "táctil: zona sigue a la vista con Tails")
	_check_err(errors, tv.zone_state_label(0).visible and tv.zone_state_label(0).text == "LOCKED", "táctil tails: medallón sin LOCKED")
	_check_err(errors, tv.act_plate(0).state() == TouchPlate.State.LOCKED, "táctil tails: placa no LOCKED")
	_tap(scr_t, tv.act_plate(0).hit_rect().get_center())
	_check_err(errors, scr_t.phase == ActSelectScreen.Phase.SELECT, "táctil tails no debe lanzar the_doomsday")

	_tap(scr_t, tv.char_medal(2).position) # Knuckles
	_check_err(errors, scr_t.chosen_character_id() == CharacterCatalog.ID_KNUCKLES, "táctil debió elegir Knuckles")
	_check_err(errors, tv.zone_state_label(0).visible and tv.zone_state_label(0).text == "LOCKED", "táctil knuckles: medallón sin LOCKED")
	scr_t.free()
	_restore(st_t)

	return _result(errors)


func test_partida_nueva_tres_personajes_y_cinematica_tails() -> Variant:
	var st := _isolate()
	var errors: Array[String] = []
	var chars := _all_ready_chars()

	# 1. Sonic en ranura 1: The Doomsday, sin cinemática inicial.
	var ds_s := _make_data_select(chars, 1)
	var req_s: Array[String] = []
	ds_s.scene_requested.connect(func(p: String) -> void: req_s.append(p))
	ds_s.handle_input(_key(KEY_ENTER, true))
	ds_s.handle_input(_key(KEY_ENTER, true)) # HYPER
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds_s.step()
	_check_err(errors, req_s == [DD_SCENE], "sonic partida nueva: %s != [%s]" % [str(req_s), DD_SCENE])
	_check_err(errors, str(SaveStore.get_slot(1).get("zone_id", "")) == "the_doomsday", "sonic zone_id != the_doomsday")
	ds_s.free()

	# 2. Tails en ranura 2: Death Egg Fall -> sigue a Final Fall 1.
	MenuRoutes.reset_character_session()
	var ds_t := _make_data_select(chars, 2)
	var req_t: Array[String] = []
	ds_t.scene_requested.connect(func(p: String) -> void: req_t.append(p))
	ds_t.handle_input(_key(KEY_DOWN, true)) # Tails
	ds_t.handle_input(_key(KEY_ENTER, true))
	ds_t.handle_input(_key(KEY_ENTER, true)) # HYPER
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds_t.step()
	var tails_slot := SaveStore.get_slot(2)
	_check_err(errors, req_t == [MenuRoutes.FLIGHT_CUTSCENE_SCENE], "tails partida nueva: %s != [%s]" % [str(req_t), MenuRoutes.FLIGHT_CUTSCENE_SCENE])
	_check_err(errors, str(tails_slot.get("character_id", "")) == CharacterCatalog.ID_TAILS, "tails character_id")
	_check_err(errors, str(tails_slot.get("zone_id", "")) == "final_fall", "tails zone_id != final_fall")
	_check_err(errors, int(tails_slot.get("act_index", -1)) == 0, "tails act_index != 0")
	_check_err(errors, SaveStore.start_scene(2) == FF1_SCENE, "tails SaveStore.start_scene != FF1")
	_check_err(errors, MenuRoutes.launched_character_id == CharacterCatalog.ID_TAILS, "tails launched_character_id")
	ds_t.free()

	# Comprobar la cinemática real: al saltarla sigue a Final Fall 1.
	var cs_skip: DeathEggFall = DEATH_EGG_FALL_SCENE.instantiate()
	cs_skip.auto_step = false
	cs_skip.auto_change_scene = false
	cs_skip.setup(VIEW_WIDE, false, GameAudio.shared())
	var next_skip: Array[String] = []
	cs_skip.next_scene_requested.connect(func(p: String) -> void: next_skip.append(p))
	cs_skip.skip()
	_check_err(errors, next_skip == [FF1_SCENE], "saltar cinemática no lleva a FF1: %s" % str(next_skip))
	cs_skip.free()

	# Comprobar la cinemática real: al verla entera sigue a Final Fall 1.
	var cs_full: DeathEggFall = DEATH_EGG_FALL_SCENE.instantiate()
	cs_full.auto_step = false
	cs_full.auto_change_scene = false
	cs_full.setup(VIEW_WIDE, false, GameAudio.shared())
	var next_full: Array[String] = []
	cs_full.next_scene_requested.connect(func(p: String) -> void: next_full.append(p))
	for _tick in 10000:
		cs_full.step()
		if cs_full.is_finished():
			break
	_check_err(errors, cs_full.is_finished(), "cinemática Death Egg Fall no terminó en 10000 ticks")
	_check_err(errors, next_full == [FF1_SCENE], "ver cinemática entera no lleva a FF1: %s" % str(next_full))
	cs_full.free()

	# 3. Tails en NO SAVE también abre la cinemática inicial.
	var ds_ns := _make_data_select(chars, DataSelectScreen.COL_NO_SAVE)
	var req_ns: Array[String] = []
	ds_ns.scene_requested.connect(func(p: String) -> void: req_ns.append(p))
	ds_ns.handle_input(_key(KEY_DOWN, true)) # Tails
	ds_ns.handle_input(_key(KEY_ENTER, true))
	ds_ns.handle_input(_key(KEY_ENTER, true)) # HYPER
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds_ns.step()
	_check_err(errors, req_ns == [MenuRoutes.FLIGHT_CUTSCENE_SCENE], "tails NO SAVE: %s != [%s]" % [str(req_ns), MenuRoutes.FLIGHT_CUTSCENE_SCENE])
	ds_ns.free()

	# 4. Repetir partida empezada de Tails (ranura 2 ocupada): va directo a FF1,
	# sin cinemática.
	var ds_cont := _make_data_select(chars, 2)
	var req_cont: Array[String] = []
	ds_cont.scene_requested.connect(func(p: String) -> void: req_cont.append(p))
	ds_cont.handle_input(_key(KEY_ENTER, true))
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds_cont.step()
	_check_err(errors, req_cont == [FF1_SCENE], "tails CONTINUE no debe repetir cinemática: %s" % str(req_cont))
	ds_cont.free()

	# 5. Act Select con Tails en Final Fall 1: va directo a FF1, sin cinemática.
	GameProgress.force_debug_build = true
	MenuRoutes.reset_character_session()
	var scr_as := _make_act_select(VIEW_WIDE, false, chars)
	var req_as: Array[String] = []
	scr_as.scene_requested.connect(func(p: String) -> void: req_as.append(p))
	scr_as.handle_input(_key(KEY_ENTER, true)) # ZONAS NORMALES
	scr_as.handle_input(_key(KEY_DOWN, true)) # Tails
	_check_err(errors, scr_as.selected_character_id() == CharacterCatalog.ID_TAILS, "Act Select: debió elegir Tails")
	scr_as.handle_input(_key(KEY_ENTER, true)) # paso ACTO
	scr_as.handle_input(_key(KEY_DOWN, true)) # Final Fall Act 1
	scr_as.handle_input(_key(KEY_ENTER, true))
	scr_as.handle_input(_key(KEY_ENTER, true)) # HYPER
	for _i in ActSelectScreen.FADE_OUT_TICKS:
		scr_as.step()
	_check_err(errors, req_as == [FF1_SCENE], "tails Act Select no debe poner cinemática: %s" % str(req_as))
	scr_as.free()

	# 6. Knuckles en ranura 3: Death Egg Fall -> cinemática de Knuckles -> FF1.
	MenuRoutes.reset_character_session()
	var ds_k := _make_data_select(chars, 3)
	var req_k: Array[String] = []
	ds_k.scene_requested.connect(func(p: String) -> void: req_k.append(p))
	ds_k.handle_input(_key(KEY_DOWN, true)) # Tails
	ds_k.handle_input(_key(KEY_DOWN, true)) # Knuckles
	ds_k.handle_input(_key(KEY_ENTER, true))
	ds_k.handle_input(_key(KEY_ENTER, true)) # HYPER
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds_k.step()
	_check_err(errors, req_k == [MenuRoutes.FLIGHT_CUTSCENE_SCENE], "knuckles partida nueva: %s != [%s]" % [str(req_k), MenuRoutes.FLIGHT_CUTSCENE_SCENE])
	_check_err(errors, str(SaveStore.get_slot(3).get("zone_id", "")) == "final_fall", "knuckles zone_id != final_fall")
	ds_k.free()

	_restore(st)
	return _result(errors)


func test_partida_guardada_tails_nunca_ofrece_the_doomsday() -> Variant:
	var st := _isolate()
	var errors: Array[String] = []
	var chars := _all_ready_chars()

	# Guardar incluso un estado corrupto con zone_id="the_doomsday" y
	# max_zone_index=0 para comprobar que Data Select lo acota a Final Fall.
	var payload := {
		"schema_version": SaveStore.SCHEMA_VERSION,
		"last_slot": 1,
		"slots": [
			{
				"occupied": true,
				"character_id": CharacterCatalog.ID_TAILS,
				"zone_id": "the_doomsday",
				"act_index": 0,
				"max_zone_index": 0,
			},
			{
				"occupied": true,
				"character_id": CharacterCatalog.ID_TAILS,
				"zone_id": "final_fall",
				"act_index": 0,
				"max_zone_index": 2,
				"last_finished": {"zone_id": "peak_panic", "act_index": 1},
			},
		],
	}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(payload))
	f.close()

	var ds := _make_data_select(chars, 1)
	var z1_init := ds.selected_zone_index_for_slot(1)
	ds.handle_input(_key(KEY_UP, true))
	var z1_up := ds.selected_zone_index_for_slot(1)

	ds.handle_input(_key(KEY_RIGHT, true)) # ranura 2 (CLEAR)
	var z2_init := ds.selected_zone_index_for_slot(2)
	ds.handle_input(_key(KEY_UP, true))
	ds.handle_input(_key(KEY_UP, true))
	var z2_up := ds.selected_zone_index_for_slot(2)
	ds.free()

	_check_err(errors, z1_init == 1, "tails ranura 1 inicial debe ser final_fall (1), dio %d" % z1_init)
	_check_err(errors, z1_up == 1, "tails ranura 1 no debe subir a the_doomsday (0), dio %d" % z1_up)
	_check_err(errors, z2_init == 1, "tails ranura 2 CLEAR inicial debe ser final_fall (1), dio %d" % z2_init)
	_check_err(errors, z2_up == 1, "tails ranura 2 CLEAR no debe subir a the_doomsday (0), dio %d" % z2_up)

	_restore(st)
	return _result(errors)
