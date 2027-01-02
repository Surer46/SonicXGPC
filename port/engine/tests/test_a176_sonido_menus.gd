extends RefCounted
## Pruebas de A176: música y efectos de los menús, con las pantallas reales.
##
## Fuera del árbol un reproductor está «ocupado» mientras tiene muestra, así
## que cada acción se mide vaciando los efectos y contando los que deja puestos.
## La música se marca con el volumen MARK: si alguien la relanza, vuelve a 100.

const MAIN_MENU := preload("res://menus/main_menu/main_menu_screen.tscn")
const DATA_SELECT := preload("res://menus/data_select/data_select_screen.tscn")
const ACT_SELECT := preload("res://menus/act_select/act_select_screen.tscn")
const OPTIONS := preload("res://menus/options/options_screen.tscn")
const SOUND_TEST := preload("res://menus/sound_test/sound_test_screen.tscn")
const TITLE := preload("res://menus/title/title_screen.tscn")

const SAVE_PATH := "user://test_a176_saves.json"
const CONFIG_PATH := "user://test_a176_settings.cfg"
const VIEW := Vector2i(427, 240)
const MARK := 77
const LEVEL := "res://levels/no_existe.tscn"


static func _isolate() -> Dictionary:
	var state := {"save": SaveStore.save_path, "config": ScreenMode.config_path}
	SaveStore.save_path = SAVE_PATH
	ScreenMode.config_path = CONFIG_PATH
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.load_saves()
	_reset_runtime()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	# Deja sin «volver» pendiente y sin audio de pruebas anteriores.
	MenuAudio.enter()
	_audio().stop_all()
	return state


static func _restore(state: Dictionary) -> void:
	_audio().stop_all()
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.save_path = str(state["save"])
	SaveStore.load_saves()
	ScreenMode.config_path = str(state["config"])
	_reset_runtime()


static func _reset_runtime() -> void:
	TouchAvailability.reset_runtime_state()
	GamepadIcons.reset_overrides()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	ActSelectScreen.reset_remembered_selection()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


static func _audio() -> GameAudio:
	return GameAudio.shared()


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


static func _click(pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = true
	return ev


## "" si desde la última llamada sonó exactamente `want` ("" = nada).
static func _heard(what: String, want: String) -> String:
	var audio := _audio()
	var total := audio.active_effect_count()
	var matches := audio.sample_count(want) if want != "" else 0
	audio.stop_effects(true)
	var expected := 0 if want == "" else 1
	if total == expected and matches == expected:
		return ""
	return "%s: se esperaba '%s', efectos puestos=%d de esa muestra=%d; " % [what, want, total, matches]


static func _press(screen: Node, code: Key, what: String, want: String) -> String:
	screen.handle_input(_key(code))
	return _heard(what, want)


static func _music_kept(what: String) -> String:
	var audio := _audio()
	if audio.current_music_id() == MenuAudio.MENU_MUSIC and audio.music_volume() == MARK \
			and audio.is_music_looping():
		return ""
	return "%s: música '%s' vol=%d (se esperaba la de menús sin reiniciar); " % [
		what, audio.current_music_id(), audio.music_volume()]


static func _main_menu() -> MainMenuScreen:
	var menu: MainMenuScreen = MAIN_MENU.instantiate()
	menu.auto_change_scene = false
	menu.auto_quit = false
	menu.setup(VIEW, false)
	return menu


static func _data_select(column := -1) -> DataSelectScreen:
	var screen: DataSelectScreen = DATA_SELECT.instantiate()
	screen.auto_change_scene = false
	screen.setup(VIEW, false, null, column)
	return screen


static func _act_select() -> ActSelectScreen:
	var screen: ActSelectScreen = ACT_SELECT.instantiate()
	screen.auto_change_scene = false
	screen.setup(VIEW, false)
	return screen


static func _options() -> OptionsScreen:
	var screen: OptionsScreen = OPTIONS.instantiate()
	screen.auto_change_scene = false
	screen.setup(VIEW, false, null, CONFIG_PATH)
	return screen


static func _sound_test() -> SoundTestScreen:
	var screen: SoundTestScreen = SOUND_TEST.instantiate()
	screen.auto_change_scene = false
	screen.setup(VIEW, false)
	return screen


func test_musica_sigue_entre_menus_y_abrir_no_suena() -> Variant:
	var st := _isolate()
	var menu := _main_menu()
	var err := _heard("abrir menú principal", "")
	if _audio().current_music_id() != MenuAudio.MENU_MUSIC or not _audio().persist_music():
		err += "el menú principal no pone su música persistente; "
	_audio().set_music_volume(MARK)
	for build: Callable in [_data_select, _main_menu, _act_select, _options, _sound_test, _main_menu]:
		var screen: Node = build.call()
		var what := str(screen.get_script().get_global_name())
		err += _music_kept(what) + _heard("abrir " + what, "")
		screen.free()
	# Al volver de un nivel (u otra música) empieza de nuevo.
	_audio().play_music("titlescreen", false)
	var again := _main_menu()
	if _audio().current_music_id() != MenuAudio.MENU_MUSIC or _audio().music_volume() != 100:
		err += "al volver no empieza de nuevo la música de menús; "
	again.free()
	menu.free()
	_restore(st)
	return true if err == "" else err


func test_menu_principal() -> Variant:
	var st := _isolate()
	var menu := _main_menu()
	_heard("abrir", "")
	var err := _press(menu, KEY_DOWN, "abajo", "blip")
	err += _press(menu, KEY_UP, "arriba", "blip")
	err += _press(menu, KEY_ENTER, "aceptar", "ding_fix")
	err += _press(menu, KEY_ESCAPE, "volver", "ding_fix")
	var options_row := menu.visible_row_ids().find(MainMenuScreen.ROW_ID_OPTIONS)
	menu.handle_input(_click(menu.classic_view().row_hit_rect(options_row).get_center()))
	err += _heard("clic en OPTIONS", "ding_fix")
	var locked_row := menu.visible_row_ids().find(MainMenuScreen.ROW_ID_TIME_ATTACK)
	menu.handle_input(_click(menu.classic_view().row_hit_rect(locked_row).get_center()))
	err += _heard("clic en fila bloqueada", "blip")
	menu.handle_input(_click(menu.classic_view().row_hit_rect(locked_row).get_center()))
	err += _heard("clic repetido en bloqueada", "")
	err += _press(menu, KEY_ENTER, "aceptar bloqueada", "")
	menu.continue_scene_path = LEVEL
	menu.selected_index = 0
	menu._activate_continue()
	err += _heard("CONTINUE", "warpring")
	if _audio().is_music_playing():
		err += "CONTINUE entra al nivel con la música sonando; "
	menu.free()
	_restore(st)
	return true if err == "" else err


func test_data_select() -> Variant:
	var st := _isolate()
	SaveStore.new_game(2, CharacterCatalog.ID_SONIC)
	var screen := _data_select(1)
	_audio().set_music_volume(MARK)
	_heard("abrir", "")
	var err := _press(screen, KEY_LEFT, "a NO SAVE", "ding_fix")
	err += _press(screen, KEY_LEFT, "tope izquierdo", "")
	err += _press(screen, KEY_DOWN, "personaje", "41")
	err += _press(screen, KEY_UP, "personaje arriba", "41")
	for i in DataSelectScreen.COL_DELETE:
		err += _press(screen, KEY_RIGHT, "ranura %d" % i, "ding_fix")
	err += _press(screen, KEY_RIGHT, "tope derecho", "")
	err += _press(screen, KEY_ENTER, "coger el borrador", "49")
	err += _press(screen, KEY_LEFT, "mover borrando", "71")
	err += _press(screen, KEY_RIGHT, "mover borrando de vuelta", "71")
	err += _press(screen, KEY_ENTER, "abrir confirmación", "ding_fix")
	err += _press(screen, KEY_RIGHT, "elegir YES", "71")
	err += _press(screen, KEY_ENTER, "borrar", "54")
	err += _press(screen, KEY_ESCAPE, "salir de borrado", "ding_fix")
	err += _press(screen, KEY_LEFT, "a ranura vacía", "ding_fix")
	err += _music_kept("navegar Data Select")
	err += _press(screen, KEY_ENTER, "preguntar la forma", "ding_fix")
	err += _press(screen, KEY_ENTER, "partida nueva", "warp")
	for _i in DataSelectScreen.FADE_OUT_TICKS - 1:
		screen.step()
	if not _audio().is_music_playing() or _audio().music_volume() != 4:
		err += "la música no se funde con la pantalla (vol=%d); " % _audio().music_volume()
	screen.step()
	if _audio().is_music_playing():
		err += "la música sigue al entrar al nivel; "
	screen.free()
	_audio().stop_effects(true)
	for column: int in [DataSelectScreen.COL_NO_SAVE, 1]:
		if column == 1:
			SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
		var again := _data_select(column)
		if column == DataSelectScreen.COL_NO_SAVE:
			err += _press(again, KEY_ENTER, "preguntar la forma", "ding_fix")
		err += _press(again, KEY_ENTER, "jugar columna %d" % column, "warpring")
		again.free()
	_restore(st)
	return true if err == "" else err


func test_act_select() -> Variant:
	var st := _isolate()
	var screen := _act_select()
	_heard("abrir", "")
	var err := _press(screen, KEY_ENTER, "elegir ZONAS NORMALES", "ding_fix")
	err += _press(screen, KEY_DOWN, "personaje", "blip")
	err += _press(screen, KEY_UP, "personaje arriba", "blip")
	err += _press(screen, KEY_ENTER, "confirmar personaje", "ding_fix")
	err += _press(screen, KEY_RIGHT, "acto", "blip")
	err += _press(screen, KEY_DOWN, "zona", "blip")
	screen.handle_input(_click(screen.classic_view().char_slot_rect(screen.selected_character_index).get_center()))
	err += _heard("clic en el personaje ya elegido", "")
	err += _press(screen, KEY_ESCAPE, "volver al personaje", "ding_fix")
	err += _press(screen, KEY_ESCAPE, "volver a las secciones", "ding_fix")
	err += _press(screen, KEY_ESCAPE, "volver", "ding_fix")
	screen.free()
	# El recorrido anterior dejó recordado un acto que quizá no es jugable.
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.reset_character_session()
	var launch := _act_select()
	_audio().stop_effects(true)
	err += _press(launch, KEY_ENTER, "elegir ZONAS NORMALES", "ding_fix")
	err += _press(launch, KEY_ENTER, "confirmar personaje", "ding_fix")
	err += _press(launch, KEY_ENTER, "preguntar la forma", "ding_fix")
	err += _press(launch, KEY_ENTER, "entrar al acto", "warpring")
	for _i in ActSelectScreen.FADE_OUT_TICKS:
		launch.step()
	if _audio().is_music_playing():
		err += "la música sigue al entrar al acto; "
	launch.free()
	_restore(st)
	return true if err == "" else err


func test_options_y_volumen() -> Variant:
	var st := _isolate()
	var screen := _options()
	_heard("abrir", "")
	var s := screen.settings()
	var rows := screen.visible_row_ids()
	var err := ""
	while screen.selected_row < rows.find("scanlines"):
		err += _press(screen, KEY_DOWN, "bajar", "blip")
	err += _press(screen, KEY_RIGHT, "interruptor de lado", "49")
	err += _press(screen, KEY_ENTER, "interruptor al aceptar", "49")
	screen.selected_row = rows.find("scaling")
	err += _press(screen, KEY_RIGHT, "valor de lado", "blip")
	err += _press(screen, KEY_ENTER, "aceptar valor", "ding_fix")
	err += _press(screen, KEY_PAGEDOWN, "pestaña sin atajo", "")
	screen._switch_tab(screen.visible_tab_ids().find("game"))
	err += _heard("cambiar de pestaña", "blip")
	var music_row := screen.visible_row_ids().find("music_volume")
	screen.selected_row = music_row
	s.music_volume = UserSettings.MAX_VOLUME
	err += _press(screen, KEY_RIGHT, "tope del volumen", "")
	err += _press(screen, KEY_LEFT, "bajar volumen", "blip")
	var bus := AudioServer.get_bus_index(GameAudio.BUS_MUSIC)
	var want_db := GameAudio.volume_to_db(UserSettings.MAX_VOLUME - 1)
	if absf(AudioServer.get_bus_volume_db(bus) - want_db) > 0.05 \
			or _audio().music_player().bus != GameAudio.BUS_MUSIC:
		err += "el volumen de los ajustes no afecta a la música de menús; "
	s.sfx_volume = 0
	s.apply_all(null)
	screen.handle_input(_key(KEY_UP))
	var fx_bus := AudioServer.get_bus_index(GameAudio.BUS_EFFECTS)
	for player in _audio().interface_players():
		if player.stream != null and player.bus != GameAudio.BUS_EFFECTS:
			err += "un efecto de menú no sale por el bus Effects; "
	if not AudioServer.is_bus_mute(fx_bus):
		err += "SFX a 0 no silencia; "
	_audio().stop_effects(true)
	err += _press(screen, KEY_ESCAPE, "volver", "ding_fix")
	screen.free()
	_restore(st)
	return true if err == "" else err


func test_sound_test() -> Variant:
	var st := _isolate()
	var menu := _main_menu()
	_audio().set_music_volume(MARK)
	menu.free()
	var screen := _sound_test()
	var err := _music_kept("entrar a Sound Test")
	_heard("abrir", "")
	err += _press(screen, KEY_UP, "tope superior", "")
	err += _press(screen, KEY_DOWN, "fila", "blip")
	err += _press(screen, KEY_ENTER, "reproducir pista", "")
	if _audio().current_music_id() != screen.selected_item_id():
		err += "no suena la pista elegida; "
	screen.set_tab(SoundTestScreen.TAB_SOUNDS)
	err += _heard("pestaña", "blip")
	var chosen := screen.selected_item_id()
	err += _press(screen, KEY_ENTER, "reproducir efecto", chosen)
	screen.handle_input(_key(KEY_ENTER))
	screen.handle_input(_key(KEY_DOWN))
	if _audio().last_effect_id() != chosen:
		err += "el cursor desplaza el efecto en reproducción: '%s'; " % _audio().last_effect_id()
	_audio().stop_effects(true)
	err += _press(screen, KEY_ESCAPE, "volver (suena en el menú)", "")
	screen.free()
	var back := _main_menu()
	err += _heard("llegar al menú principal", "ding_fix")
	if _audio().current_music_id() != MenuAudio.MENU_MUSIC:
		err += "al volver no suena la música de menús; "
	back.free()
	_restore(st)
	return true if err == "" else err


func test_titulo_funde_y_remata_una_vez() -> Variant:
	var st := _isolate()
	var title: TitleScreen = TITLE.instantiate()
	title.auto_change_scene = false
	title.setup(VIEW, false)
	MenuAudio.title_music()
	for _i in TitleScreen.FADE_IN_TICKS + 1:
		title.step()
	var err := _heard("mientras suena la música", "")
	_audio().stop_music()
	title.step()
	err += _heard("al acabar la música", "twinkie_star")
	title.step()
	err += _heard("después", "")
	MenuAudio.title_music()
	title.handle_input(_key(KEY_ENTER))
	for _i in TitleScreen.FADE_OUT_TICKS - 1:
		title.step()
	if not _audio().is_music_playing() or _audio().music_volume() != 4:
		err += "la música del título no se funde (vol=%d); " % _audio().music_volume()
	title.step()
	if _audio().is_music_playing():
		err += "la música del título no se para al salir; "
	err += _heard("salir del título", "")
	title.free()
	_restore(st)
	return true if err == "" else err


func test_volumen_por_efecto_no_se_queda() -> Variant:
	var st := _isolate()
	var err := ""
	MenuAudio.accept()
	var quiet := GameAudio.track_volume_to_db(MenuAudio.ACCEPT_VOLUME)
	var found := false
	for player in _audio().interface_players():
		if player.stream != null and absf(player.volume_db - quiet) < 0.05:
			found = true
	if not found:
		err += "ding fix no suena a volumen 30; "
	_audio().stop_effects(true)
	for _i in GameAudio.INTERFACE_PLAYER_COUNT:
		MenuAudio.cursor()
	for player in _audio().interface_players():
		if absf(player.volume_db) > 0.05:
			err += "el volumen 30 se quedó en un reproductor; "
			break
	_restore(st)
	return true if err == "" else err
