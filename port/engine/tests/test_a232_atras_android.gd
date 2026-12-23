extends RefCounted
## A232: el botón Atrás de Android vuelve en los menús y salta cinemáticas en
## lugar de cerrar el juego, usando MenuGoBack como único sitio común.

const MAIN_MENU_SCENE := preload("res://menus/main_menu/main_menu_screen.tscn")
const INTRO_SCENE := preload("res://menus/intro/intro_screen.tscn")
const TITLE_SCENE := preload("res://menus/title/title_screen.tscn")
const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")
const SOUND_TEST_SCENE := preload("res://menus/sound_test/sound_test_screen.tscn")
const DATA_SELECT_SCENE := preload("res://menus/data_select/data_select_screen.tscn")
const OPTIONS_SCENE := preload("res://menus/options/options_screen.tscn")
const DEATH_EGG_FALL_SCENE := preload("res://levels/the_doomsday/death_egg_fall.tscn")
const ANGEL_ISLAND_SCENE := preload("res://levels/angel_island_destruction/angel_island_destruction.tscn")
const SAVE_PATH := "user://test_a232_saves.json"
const CONFIG_PATH := "user://test_a232_settings.cfg"
const VIEW := Vector2i(427, 240)
const VIEW_TOUCH := Vector2i(520, 240)


static func _isolate() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var state := {
		"save": SaveStore.save_path,
		"config": ScreenMode.config_path,
		"quit": tree.quit_on_go_back if tree != null else true,
	}
	SaveStore.save_path = SAVE_PATH
	ScreenMode.config_path = CONFIG_PATH
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.load_saves()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	MenuAudio._pending_back = false
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	if tree != null:
		tree.quit_on_go_back = true
	return state


static func _restore(state: Dictionary, nodes: Array = []) -> void:
	for n in nodes:
		if n != null and is_instance_valid(n):
			var p: Node = n.get_parent()
			if p != null:
				p.remove_child(n)
			n.free()
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(CONFIG_PATH)
	SaveStore.save_path = str(state["save"])
	SaveStore.load_saves()
	ScreenMode.config_path = str(state["config"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	MenuRoutes.consume_main_menu_row()
	MenuRoutes.reset_character_session()
	MenuAudio._pending_back = false
	GameAudio.shared().stop_all()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	ScreenMode.select(ScreenMode.DEFAULT_ASPECT)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.quit_on_go_back = bool(state["quit"])


static func _set_touch_mode(touch: bool) -> void:
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = touch
	TouchAvailability.force_touchscreen = touch


static func _preview_stub(size: Vector2i) -> Node2D:
	var n := Node2D.new()
	n.name = "PreviewStub_%d" % size.x
	return n


func _attach(node: Node) -> SceneTree:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(node)
	return tree


func _detach(node: Node) -> void:
	if node != null and node.get_parent() != null:
		node.get_parent().remove_child(node)


func _test_quit_flag_for(scene: PackedScene, label: String, should_hold: bool) -> String:
	var state := _isolate()
	var node := scene.instantiate()
	if node.get("auto_step") != null:
		node.set("auto_step", false)
	if node.get("auto_change_scene") != null:
		node.set("auto_change_scene", false)
	var tree := _attach(node)
	var got_inside := tree.quit_on_go_back
	var want_inside := not should_hold
	var err := ""
	if got_inside != want_inside:
		err = "%s: quit_on_go_back dentro = %s, esperado %s" % [label, str(got_inside), str(want_inside)]
	_detach(node)
	if err == "" and not tree.quit_on_go_back:
		err = "%s: quit_on_go_back no volvió a true al salir" % label
	_restore(state, [node])
	return err


static func _run_in_process_probe(method_name: String) -> Variant:
	var probe_path := "user://test_a232_probe_%s.gd" % method_name
	var code := """extends SceneTree
var _done := false
func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var t_script := load("res://engine/tests/test_a232_atras_android.gd") as GDScript
	var t = t_script.new()
	var res: Variant = t.call("%s")
	if typeof(res) == TYPE_BOOL and res:
		print("A232_PROBE_OK")
		quit(0)
	else:
		print("A232_PROBE_FAIL:" + str(res))
		quit(1)
	return true
""" % method_name
	var f := FileAccess.open(probe_path, FileAccess.WRITE)
	if f == null:
		return "no se pudo escribir %s" % probe_path
	f.store_string(code)
	f.close()
	var out: Array = []
	var rc := OS.execute(
		OS.get_executable_path(),
		[
			"--headless",
			"--path",
			ProjectSettings.globalize_path("res://"),
			"--script",
			ProjectSettings.globalize_path(probe_path),
		],
		out,
		true
	)
	DirAccess.remove_absolute(probe_path)
	var text := "\n".join(out)
	if rc == 0 and text.contains("A232_PROBE_OK"):
		return true
	return "subproceso %s rc=%d: %s" % [method_name, rc, text.strip_edges()]


func test_quit_on_go_back_ciclo_pantallas() -> Variant:
	var main_tree := Engine.get_main_loop() as SceneTree
	if main_tree == null or not main_tree.root.is_inside_tree():
		return _run_in_process_probe("test_quit_on_go_back_ciclo_pantallas")
	var cases := [
		[ACT_SELECT_SCENE, "ActSelect", true],
		[SOUND_TEST_SCENE, "SoundTest", true],
		[DATA_SELECT_SCENE, "DataSelect", true],
		[OPTIONS_SCENE, "Options", true],
		[DEATH_EGG_FALL_SCENE, "DeathEggFall", true],
		[ANGEL_ISLAND_SCENE, "AngelIslandDestruction", true],
		[MAIN_MENU_SCENE, "MainMenu", false],
		[INTRO_SCENE, "Intro", false],
		[TITLE_SCENE, "Title", false],
	]
	for c in cases:
		var err := _test_quit_flag_for(c[0], str(c[1]), bool(c[2]))
		if err != "":
			return err

	# Solapamiento: A entra, B entra, A sale -> sigue en false hasta que salga B.
	var state := _isolate()
	var a := ACT_SELECT_SCENE.instantiate()
	a.auto_step = false
	a.auto_change_scene = false
	var b := OPTIONS_SCENE.instantiate()
	b.auto_step = false
	b.auto_change_scene = false
	var tree := _attach(a)
	var err := ""
	if tree.quit_on_go_back:
		err = "solapamiento: no bajó al entrar A"
	_attach(b)
	if err == "" and tree.quit_on_go_back:
		err = "solapamiento: no siguió en false al entrar B"
	_detach(a)
	if err == "" and tree.quit_on_go_back:
		err = "solapamiento: volvió a true al salir A con B aún dentro"
	_detach(b)
	if err == "" and not tree.quit_on_go_back:
		err = "solapamiento: no volvió a true al salir B"
	_restore(state, [a, b])
	return true if err == "" else err


func test_act_select_atras() -> Variant:
	var state := _isolate()
	_set_touch_mode(false)
	var screen: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
	screen.auto_step = false
	screen.auto_change_scene = false
	var requested: Array[String] = []
	screen.scene_requested.connect(func(p: String) -> void: requested.append(p))
	_attach(screen)
	screen.setup(VIEW, false)
	var audio := GameAudio.shared()
	audio.stop_all()

	var err := ""
	screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if requested != [MenuRoutes.MAIN_MENU_SCENE]:
		err = "ActSelect clásica no volvió a Main Menu: %s" % str(requested)
	elif MenuRoutes.consume_main_menu_row() != MainMenuScreen.ROW_ID_ACT_SELECT:
		err = "ActSelect clásica no dejó seleccionada la fila ACT SELECT"
	elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
		err = "ActSelect clásica no sonó back: %d" % audio.sample_count(MenuAudio.SND_ACCEPT)
	elif screen.touch_view().visible:
		err = "ActSelect clásica cambió a vista táctil"

	# En fundido de salida no hace nada.
	if err == "":
		requested.clear()
		screen.phase = ActSelectScreen.Phase.FADE_OUT
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if not requested.is_empty():
			err = "ActSelect respondió a Atrás durante FADE_OUT"

	# En vista táctil: respeta parpadeo y vuelve manteniendo la vista.
	if err == "":
		_detach(screen)
		screen.free()
		_set_touch_mode(true)
		screen = ACT_SELECT_SCENE.instantiate()
		screen.auto_step = false
		screen.auto_change_scene = false
		requested.clear()
		screen.scene_requested.connect(func(p: String) -> void: requested.append(p))
		_attach(screen)
		screen.setup(VIEW_TOUCH, true)
		var back_piece := screen.touch_view().back_button()
		screen.touch_view()._blink.start([back_piece], func() -> void: pass)
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if not requested.is_empty():
			err = "ActSelect respondió a Atrás durante el parpadeo táctil"
		screen.touch_view().cancel_gesture()
		audio.stop_all()
		if err == "":
			screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			if requested != [MenuRoutes.MAIN_MENU_SCENE]:
				err = "ActSelect táctil no volvió a Main Menu"
			elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
				err = "ActSelect táctil no sonó back"
			elif not screen.touch_view().visible:
				err = "ActSelect táctil cambió a vista clásica"

	_restore(state, [screen])
	return true if err == "" else err


func test_sound_test_atras() -> Variant:
	var state := _isolate()
	GameProgress.force_debug_build = true
	_set_touch_mode(false)
	var audio := GameAudio.new()
	var screen: SoundTestScreen = SOUND_TEST_SCENE.instantiate()
	screen.auto_step = false
	screen.auto_change_scene = false
	var requested: Array[String] = []
	screen.scene_requested.connect(func(p: String) -> void: requested.append(p))
	_attach(screen)
	screen.setup(VIEW, false, null, audio)
	audio.stop_all()

	var err := ""
	screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if requested != [MenuRoutes.MAIN_MENU_SCENE]:
		err = "SoundTest clásica no volvió a Main Menu: %s" % str(requested)
	elif MenuRoutes.consume_main_menu_row() != MainMenuScreen.ROW_ID_SOUND_TEST:
		err = "SoundTest clásica no dejó seleccionada la fila SOUND TEST"
	elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
		err = "SoundTest clásica no sonó back: %d" % audio.sample_count(MenuAudio.SND_ACCEPT)
	elif screen.touch_view().visible:
		err = "SoundTest clásica cambió a vista táctil"

	# En vista táctil: respeta parpadeo y vuelve manteniendo la vista.
	if err == "":
		_detach(screen)
		screen.free()
		_set_touch_mode(true)
		audio = GameAudio.new()
		screen = SOUND_TEST_SCENE.instantiate()
		screen.auto_step = false
		screen.auto_change_scene = false
		requested.clear()
		screen.scene_requested.connect(func(p: String) -> void: requested.append(p))
		_attach(screen)
		screen.setup(VIEW_TOUCH, true, null, audio)
		screen.touch_view()._blink.start([screen.touch_view().back_button()], func() -> void: pass)
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if not requested.is_empty():
			err = "SoundTest respondió a Atrás durante el parpadeo táctil"
		screen.touch_view().cancel_gesture()
		audio.stop_all()
		if err == "":
			screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			if requested != [MenuRoutes.MAIN_MENU_SCENE]:
				err = "SoundTest táctil no volvió a Main Menu"
			elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
				err = "SoundTest táctil no sonó back"
			elif not screen.touch_view().visible:
				err = "SoundTest táctil cambió a vista clásica"

	_restore(state, [screen])
	return true if err == "" else err


func test_data_select_atras() -> Variant:
	var state := _isolate()
	_set_touch_mode(false)
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	var screen: DataSelectScreen = DATA_SELECT_SCENE.instantiate()
	screen.auto_step = false
	screen.auto_change_scene = false
	var requested: Array[String] = []
	screen.scene_requested.connect(func(p: String) -> void: requested.append(p))
	_attach(screen)
	screen.setup(VIEW, false, null, 1)
	var audio := GameAudio.shared()
	var err := ""

	# Pregunta DELETE abierta: responde NO y no borra la ranura.
	screen.phase = DataSelectScreen.Phase.DELETE_CONFIRM
	screen.confirm_slot = 1
	screen.confirm_choice = 1
	audio.stop_all()
	screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if screen.phase != DataSelectScreen.Phase.DELETE_SELECT:
		err = "DataSelect clásica DELETE_CONFIRM no volvió a DELETE_SELECT"
	elif not bool(SaveStore.get_slot(1).get("occupied", false)):
		err = "DataSelect DELETE_CONFIRM borró la ranura al pulsar Atrás"
	elif not requested.is_empty():
		err = "DataSelect salió al pulsar Atrás en DELETE_CONFIRM"
	elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
		err = "DataSelect DELETE_CONFIRM no sonó back"

	# En DELETE_SELECT vuelve a BROWSE.
	if err == "":
		audio.stop_all()
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if screen.phase != DataSelectScreen.Phase.BROWSE or screen.selected_column != DataSelectScreen.COL_DELETE:
			err = "DataSelect DELETE_SELECT no volvió a BROWSE en COL_DELETE"
		elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
			err = "DataSelect DELETE_SELECT no sonó back"

	# En FADE_OUT no hace nada.
	if err == "":
		screen.phase = DataSelectScreen.Phase.FADE_OUT
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if not requested.is_empty():
			err = "DataSelect respondió a Atrás durante FADE_OUT"
		screen.phase = DataSelectScreen.Phase.BROWSE

	# En BROWSE vuelve a Main Menu.
	if err == "":
		audio.stop_all()
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if requested != [MenuRoutes.MAIN_MENU_SCENE]:
			err = "DataSelect BROWSE no volvió a Main Menu: %s" % str(requested)
		elif MenuRoutes.consume_main_menu_row() != MainMenuScreen.ROW_ID_START:
			err = "DataSelect no dejó seleccionada la fila START GAME"
		elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
			err = "DataSelect BROWSE no sonó back"

	# Vista táctil: DELETE_CONFIRM -> BROWSE, respeta parpadeo.
	if err == "":
		_detach(screen)
		screen.free()
		_set_touch_mode(true)
		screen = DATA_SELECT_SCENE.instantiate()
		screen.auto_step = false
		screen.auto_change_scene = false
		requested.clear()
		screen.scene_requested.connect(func(p: String) -> void: requested.append(p))
		_attach(screen)
		screen.setup(VIEW_TOUCH, true, null, 1)
		screen.phase = DataSelectScreen.Phase.DELETE_CONFIRM
		screen.confirm_slot = 1
		screen.confirm_choice = 1
		audio.stop_all()
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if screen.phase != DataSelectScreen.Phase.BROWSE:
			err = "DataSelect táctil DELETE_CONFIRM no volvió a BROWSE"
		elif not bool(SaveStore.get_slot(1).get("occupied", false)):
			err = "DataSelect táctil DELETE_CONFIRM borró la ranura"
		elif not screen.touch_view().visible:
			err = "DataSelect táctil cambió a vista clásica"
		if err == "":
			screen.touch_view()._blink.start([screen.touch_view().back_button()], func() -> void: pass)
			screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			if not requested.is_empty():
				err = "DataSelect respondió a Atrás durante el parpadeo táctil"

	_restore(state, [screen])
	return true if err == "" else err


func test_options_atras() -> Variant:
	var state := _isolate()
	_set_touch_mode(true)
	var screen: OptionsScreen = OPTIONS_SCENE.instantiate()
	screen.auto_step = false
	screen.auto_change_scene = false
	screen.config_path = CONFIG_PATH
	screen.preview_provider = _preview_stub
	var requested: Array[String] = []
	screen.scene_requested.connect(func(p: String) -> void: requested.append(p))
	_attach(screen)
	screen.setup(VIEW_TOUCH, true, null, CONFIG_PATH)
	var audio := GameAudio.shared()
	var err := ""

	# Editor MOVE CONTROLS: Atrás sale del editor sin cerrar Options.
	screen._open_editor(LayoutEditor.Mode.CONTROLS)
	audio.stop_all()
	screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if screen.in_layout_editor():
		err = "Options no salió de MOVE CONTROLS al pulsar Atrás"
	elif not requested.is_empty():
		err = "Options salió al Main Menu desde MOVE CONTROLS"
	elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
		err = "Options MOVE CONTROLS no sonó back"

	# Editor MOVE HUD: Atrás sale del editor sin cerrar Options.
	if err == "":
		screen._open_editor(LayoutEditor.Mode.HUD)
		audio.stop_all()
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if screen.in_layout_editor():
			err = "Options no salió de MOVE HUD al pulsar Atrás"
		elif not requested.is_empty():
			err = "Options salió al Main Menu desde MOVE HUD"
		elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
			err = "Options MOVE HUD no sonó back"

	# Parpadeo: ignorado.
	if err == "":
		screen.touch_view()._blink.start([screen.touch_view().back_button()], func() -> void: pass)
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if not requested.is_empty():
			err = "Options respondió a Atrás durante el parpadeo táctil"
		screen.touch_view().cancel_gesture()

	# Subpágina TOUCH CONTROLS: cierra la subpágina.
	if err == "":
		screen.selected_tab = 1
		screen.rebuild_tabs()
		screen._open_touch_page()
		audio.stop_all()
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if screen.in_touch_page():
			err = "Options no cerró la subpágina TOUCH CONTROLS"
		elif not requested.is_empty():
			err = "Options salió al Main Menu desde TOUCH CONTROLS"

	# Táctil normal: vuelve a Main Menu sin cambiar de vista.
	if err == "":
		audio.stop_all()
		screen.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		if requested != [MenuRoutes.MAIN_MENU_SCENE]:
			err = "Options táctil no volvió a Main Menu: %s" % str(requested)
		elif MenuRoutes.consume_main_menu_row() != MainMenuScreen.ROW_ID_OPTIONS:
			err = "Options no dejó seleccionada la fila OPTIONS"
		elif audio.sample_count(MenuAudio.SND_ACCEPT) != 1:
			err = "Options táctil no sonó back"
		elif not screen.touch_view().visible:
			err = "Options táctil cambió a vista clásica"

	_restore(state, [screen])
	return true if err == "" else err


func test_cinematicas_atras() -> Variant:
	var main_tree := Engine.get_main_loop() as SceneTree
	if main_tree == null or not main_tree.root.is_inside_tree():
		return _run_in_process_probe("test_cinematicas_atras")
	var state := _isolate()
	var def_sc: DeathEggFall = DEATH_EGG_FALL_SCENE.instantiate()
	def_sc.auto_step = false
	def_sc.auto_change_scene = false
	var tree := _attach(def_sc)
	def_sc.setup(VIEW, false, GameAudio.new())
	var err := ""
	if tree.quit_on_go_back:
		err = "DeathEggFall no desactivó quit_on_go_back"
	def_sc.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if err == "" and not def_sc.is_finished():
		err = "DeathEggFall no se saltó con Atrás"
	_detach(def_sc)
	def_sc.free()

	var aid_sc: AngelIslandDestruction = ANGEL_ISLAND_SCENE.instantiate()
	aid_sc.auto_step = false
	aid_sc.auto_change_scene = false
	_attach(aid_sc)
	aid_sc.setup(VIEW, false, GameAudio.new())
	if err == "" and tree.quit_on_go_back:
		err = "AngelIslandDestruction no desactivó quit_on_go_back"
	aid_sc.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if err == "" and not aid_sc.is_finished():
		err = "AngelIslandDestruction no se saltó con Atrás"
	_detach(aid_sc)
	aid_sc.free()

	_restore(state)
	return true if err == "" else err


func test_pausa_comparte_control() -> Variant:
	var main_tree := Engine.get_main_loop() as SceneTree
	if main_tree == null or not main_tree.root.is_inside_tree():
		return _run_in_process_probe("test_pausa_comparte_control")
	var state := _isolate()
	_set_touch_mode(false)
	var pause := PauseMenu.new()
	pause.setup(VIEW, UserSettings.active(), false)
	var tree := _attach(pause)
	var err := ""
	if not tree.quit_on_go_back:
		err = "PauseMenu cerrada no debe retener quit_on_go_back"
	pause.open()
	if err == "" and tree.quit_on_go_back:
		err = "PauseMenu abierta no desactivó quit_on_go_back"
	pause.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if err == "" and pause.is_open():
		err = "PauseMenu no se cerró con Atrás"
	if err == "" and not tree.quit_on_go_back:
		err = "PauseMenu cerrada no restauró quit_on_go_back"

	# Con otro dueño activo, cerrar la pausa no restaura quit_on_go_back.
	var other := ACT_SELECT_SCENE.instantiate()
	other.auto_step = false
	other.auto_change_scene = false
	_attach(other)
	pause.open()
	pause.close()
	if err == "" and tree.quit_on_go_back:
		err = "cerrar PauseMenu con ActSelect dentro restauró quit_on_go_back antes de tiempo"
	_detach(other)
	if err == "" and not tree.quit_on_go_back:
		err = "al salir ActSelect no se restauró quit_on_go_back"

	_restore(state, [pause, other])
	return true if err == "" else err
