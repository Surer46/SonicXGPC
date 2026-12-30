extends RefCounted
## A290: preajustes de exportación de la demo y recorrido como en publicación.
##
## El recorrido usa las pantallas y escenas reales, con
## GameProgress.force_debug_build = false y las partidas vacías en un archivo
## propio. Lo marcado con «HOY» es lo que el juego hace ahora y difiere del
## encargo A290: si se cambia a propósito, se actualiza aquí.

const PRESET := "res://export_presets.cfg"
const EXCLUDE := "engine/tests/*, engine/debug/*, tests/*, .scratch/*, levels/*/tests/*"
const TEST_SAVE := "user://test_a290_saves.json"
const DOOMSDAY := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const PP1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const PP2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const VIEW := Vector2i(427, 240)


func test_preajustes_de_la_demo() -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(PRESET) != OK:
		return "no se pudo leer %s" % PRESET
	var errors: Array = []
	var pc := _preset(cfg, "Demo PC")
	var android := _preset(cfg, "Demo Android")
	var android32 := _preset(cfg, "Demo Android 32")
	if pc == "" or android == "" or android32 == "":
		return "faltan los preajustes «Demo PC» o «Demo Android»"
	for section: String in [pc, android]:
		_expect(errors, section + " include", cfg.get_value(section, "include_filter", ""), "*.json, *.sxr")
		_expect(errors, section + " exclude", cfg.get_value(section, "exclude_filter", ""), EXCLUDE)
		_expect(errors, section + " recursos", cfg.get_value(section, "export_filter", ""), "all_resources")
		_expect(errors, section + " export_path", cfg.get_value(section, "export_path", "?"), "")
	_expect(errors, "plataforma PC", cfg.get_value(pc, "platform", ""), "Windows Desktop")
	var pco := pc + ".options"
	_expect(errors, "arquitectura PC", cfg.get_value(pco, "binary_format/architecture", ""), "x86_64")
	_expect(errors, ".pck incrustado", cfg.get_value(pco, "binary_format/embed_pck", false), true)
	_expect(errors, "nombre de producto", cfg.get_value(pco, "application/product_name", ""),
			ProjectSettings.get_setting("application/config/name"))
	_expect(errors, "icono", cfg.get_value(pco, "application/icon", ""),
			ProjectSettings.get_setting("application/config/windows_native_icon"))
	# «Demo Android» es «Android prueba» salvo el paquete y el nombre visible.
	var base := _preset(cfg, "Android prueba") + ".options"
	var demo := android + ".options"
	if not cfg.has_section(base) or not cfg.has_section(demo):
		return "faltan las opciones de Android"
	_expect(errors, "claves Android", cfg.get_section_keys(demo), cfg.get_section_keys(base))
	for key in cfg.get_section_keys(base):
		var wanted: Variant = cfg.get_value(base, key)
		if key == "package/unique_name":
			wanted = "org.sonicxgclassic.demo"
		elif key == "package/name":
			wanted = "Sonic XG+ Classic"
		if cfg.has_section_key(demo, key):
			_expect(errors, "Android " + key, cfg.get_value(demo, key), wanted)
	var android_options := android + ".options"
	var android32_options := android32 + ".options"
	_expect(errors, "claves Android 32", cfg.get_section_keys(android32_options), cfg.get_section_keys(android_options))
	for key in cfg.get_section_keys(android_options):
		var wanted32: Variant = cfg.get_value(android_options, key)
		if key == "architectures/armeabi-v7a":
			wanted32 = true
		elif key == "architectures/arm64-v8a":
			wanted32 = false
		_expect(errors, "Android 32 " + key, cfg.get_value(android32_options, key), wanted32)
	return _result(errors)


func test_recorrido_de_la_demo_como_en_publicacion() -> Variant:
	var previous := _begin()
	var errors: Array = []

	# Al principio: ni Act Select, ni Sound Test, ni CONTINUE.
	var menu := _main_menu()
	_expect(errors, "Act Select bloqueado al principio", menu.is_row_locked(MainMenuScreen.ROW_ID_ACT_SELECT), true)
	_expect(errors, "Time Attack bloqueado", menu.is_row_locked(MainMenuScreen.ROW_ID_TIME_ATTACK), true)
	_expect(errors, "Sound Test oculto", menu.visible_row_ids().has(MainMenuScreen.ROW_ID_SOUND_TEST), false)
	_expect(errors, "CONTINUE oculto", menu.visible_row_ids().has(MainMenuScreen.ROW_ID_CONTINUE), false)
	_expect(errors, "actos abiertos al principio", _playable_acts(errors), [])

	# Sin retorno de depuración.
	if DebugLevelReturn.arm_for_level(Engine.get_main_loop() as SceneTree) != null:
		errors.append("el retorno de depuración (F1) se arma en publicación")

	# START GAME -> Data Select -> partida nueva.
	_expect(errors, "fila inicial", menu.selected_row_id(), MainMenuScreen.ROW_ID_START)
	var targets: Array = []
	menu.scene_requested.connect(func(target: String) -> void: targets.append(target))
	menu._activate_selected(false)
	menu.free()
	_expect(errors, "START GAME", targets, [MenuRoutes.DATA_SELECT_SCENE])
	_expect(errors, "partida nueva", _start_slot_one(), DOOMSDAY)

	# The Doomsday -> caída del Death Egg -> Final Fall 1.
	var opened := _open(DOOMSDAY)
	var scene: Node = opened["scene"]
	var next: Array = []
	scene.next_scene_requested.connect(func(target: String) -> void: next.append(target))
	scene.level.victory_finished.emit()
	_expect(errors, "tras The Doomsday", next, [MenuRoutes.FLIGHT_CUTSCENE_SCENE])
	scene.free()
	_expect(errors, "actos abiertos tras The Doomsday", _playable_acts(errors), [DOOMSDAY])
	_expect(errors, "tras la caída", _skip_cutscene(MenuRoutes.FLIGHT_CUTSCENE_SCENE), FF1)

	# Orden correcto: Final Fall 1 -> Final Fall 2 -> cinemática de Angel Island.
	# El encargo A290 indicaba por error la cinemática tras el Acto 1.
	_expect(errors, "tras Final Fall 1", _finish_act(FF1), FF2)
	_expect(errors, "actos abiertos tras Final Fall 1", _playable_acts(errors), [DOOMSDAY, FF1])
	_expect(errors, "tras Final Fall 2", _finish_act(FF2), AngelIslandDestruction.SCENE_PATH)
	var last := _skip_cutscene(AngelIslandDestruction.SCENE_PATH)
	_expect(errors, "tras la cinemática de Angel Island", last, PP1)
	_expect(errors, "actos abiertos tras Final Fall 2", _playable_acts(errors), [DOOMSDAY, FF1, FF2])
	_expect(errors, "tras Peak Panic 1", _finish_act(PP1), PP2)
	last = _finish_act(PP2)
	_expect(errors, "tras Peak Panic 2", last, MenuRoutes.DATA_SELECT_SCENE)
	_expect(errors, "el menú final existe", ResourceLoader.exists(last), true)
	_expect(errors, "no hay acto tras Peak Panic 2", ActCatalog.next_act_scene(PP2), "")

	# El último acto terminado se abre en Act Select gracias a last_finished (A291).
	_expect(errors, "actos abiertos al acabar", _playable_acts(errors), [DOOMSDAY, FF1, FF2, PP1, PP2])
	menu = _main_menu()
	_expect(errors, "Act Select abierto al acabar", menu.is_row_locked(MainMenuScreen.ROW_ID_ACT_SELECT), false)
	_expect(errors, "Sound Test sigue oculto", menu.visible_row_ids().has(MainMenuScreen.ROW_ID_SOUND_TEST), false)
	menu.free()
	# La partida terminada vuelve a abrir una escena que existe.
	_expect(errors, "partida terminada", _start_slot_one(), PP1)

	_end(previous)
	return _result(errors)


## Con las partidas vacías, Data Select no ofrece ninguna zona sin portar.
func test_zonas_sin_portar_no_se_abren() -> Variant:
	var previous := _begin()
	var errors: Array = []
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 1})
	var screen := _data_select()
	screen.selected_column = 1
	for i in ActCatalog.ZONES.size():
		screen._change_vertical(1)
	screen._activate_selected(false)
	_expect(errors, "acto pendiente en Data Select", screen.pending_scene_path, FF2)
	screen.free()
	# Act Select las enseña bloqueadas (_playable_acts también intenta abrirlas).
	SaveStore.update_progress({"last_finished": {"zone_id": "peak_panic", "act_index": 1}})
	_expect(errors, "actos abiertos con la partida completa", _playable_acts(errors),
		[DOOMSDAY, FF1, FF2, PP1, PP2])
	_end(previous)
	return _result(errors)


static func _begin() -> Dictionary:
	var previous := {
		"path": SaveStore.save_path,
		"debug": GameProgress.force_debug_build,
		"save": GameProgress.force_has_save,
		"acts": GameProgress.force_completed_acts,
		"mobile": TouchAvailability.force_mobile,
		"touch": TouchAvailability.force_touchscreen,
		"pad": TouchAvailability.force_gamepad,
	}
	SaveStore.save_path = TEST_SAVE
	_remove_temp()
	SaveStore.load_saves()
	GameProgress.force_debug_build = false
	GameProgress.force_has_save = null
	GameProgress.force_completed_acts = null
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	TouchAvailability.force_gamepad = false
	MenuRoutes.reset_character_session()
	MenuRoutes.request_main_menu_row("")
	return previous


static func _end(previous: Dictionary) -> void:
	_remove_temp()
	SaveStore.save_path = previous["path"]
	SaveStore.load_saves()
	GameProgress.force_debug_build = previous["debug"]
	GameProgress.force_has_save = previous["save"]
	GameProgress.force_completed_acts = previous["acts"]
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	TouchAvailability.force_mobile = previous["mobile"]
	TouchAvailability.force_touchscreen = previous["touch"]
	TouchAvailability.force_gamepad = previous["pad"]
	MenuRoutes.reset_character_session()
	MenuRoutes.request_main_menu_row("")


static func _remove_temp() -> void:
	for path in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func _main_menu() -> MainMenuScreen:
	var menu: MainMenuScreen = (load(MenuRoutes.MAIN_MENU_SCENE) as PackedScene).instantiate()
	menu.auto_step = false
	menu.auto_change_scene = false
	menu.auto_quit = false
	menu.setup(VIEW, false)
	return menu


static func _data_select() -> DataSelectScreen:
	var screen: DataSelectScreen = (load(MenuRoutes.DATA_SELECT_SCENE) as PackedScene).instantiate()
	screen.auto_step = false
	screen.auto_change_scene = false
	screen.setup(VIEW, false)
	return screen


## Entra en la ranura 1 desde Data Select y devuelve la escena que pide.
static func _start_slot_one() -> String:
	var screen := _data_select()
	var targets: Array = []
	screen.scene_requested.connect(func(target: String) -> void: targets.append(target))
	screen.selected_column = 1
	screen._activate_selected(false)
	if screen.phase == DataSelectScreen.Phase.FORM_SELECT:
		screen._answer(0, false)
	for i in DataSelectScreen.FADE_OUT_TICKS:
		screen.step()
	screen.free()
	return str(targets[0]) if targets.size() == 1 else str(targets)


## Abre Act Select, intenta lanzar cada acto y devuelve las escenas que se
## dejan lanzar.
static func _playable_acts(errors: Array) -> Array:
	var screen: ActSelectScreen = (load(MenuRoutes.ACT_SELECT_SCENE) as PackedScene).instantiate()
	screen.auto_step = false
	screen.auto_change_scene = false
	screen.setup(VIEW, false)
	_expect(errors, "rótulo de depuración en Act Select", screen._debug_label.visible, false)
	var out: Array = []
	var zones := screen.visible_zones()
	for z in zones.size():
		var acts: Array = zones[z]["actos"]
		for a in acts.size():
			screen.selected_zone_index = z
			screen.selected_act_index = a
			if screen._launch_selected_act(CharacterCatalog.ID_SONIC):
				var target := screen.pending_scene_path
				out.append(target)
				if not ResourceLoader.exists(target):
					errors.append("Act Select abre una escena que no existe: " + target)
	screen.free()
	return out


static func _open(path: String) -> Dictionary:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.auto_change_scene = false
	scene.setup(VIEW, false, InputSource.new())
	var session := LevelSession.attach(scene)
	session.auto_change_scene = false
	return {"scene": scene, "session": session}


## Da por superado el acto y devuelve la escena a la que sale.
static func _finish_act(path: String) -> String:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(VIEW, false, InputSource.new())
	var session := LevelSession.attach(scene)
	session.auto_change_scene = false
	var targets: Array = []
	session.scene_requested.connect(func(target: String) -> void: targets.append(target))
	var end: ActEnd = scene.level.act_end
	end.act_finished.emit(end.next_frame)
	for i in LevelSession.FADE_OUT_TICKS:
		session.step()
	scene.free()
	return str(targets[0]) if targets.size() == 1 else str(targets)


## Salta la cinemática y devuelve la escena que pide.
static func _skip_cutscene(path: String) -> String:
	var audio := GameAudio.new()
	var scene: Node = (load(path) as PackedScene).instantiate()
	scene.auto_change_scene = false
	scene.auto_step = false
	var targets: Array = []
	scene.next_scene_requested.connect(func(target: String) -> void: targets.append(target))
	scene.setup(VIEW, false, audio)
	scene.skip()
	scene.free()
	audio.free()
	return str(targets[0]) if targets.size() == 1 else str(targets)


static func _preset(cfg: ConfigFile, preset_name: String) -> String:
	for section in cfg.get_sections():
		if cfg.get_value(section, "name", "") == preset_name:
			return section
	return ""


static func _expect(errors: Array, what: String, got: Variant, wanted: Variant) -> void:
	if typeof(got) != typeof(wanted) or got != wanted:
		errors.append("%s: %s, se esperaba %s" % [what, got, wanted])


static func _result(errors: Array) -> Variant:
	if errors.is_empty():
		return true
	return "; ".join(errors)
