extends RefCounted
## A117: menú de pausa (PauseMenu, LevelPause y PauseOptionsPanel).

const FF1 := preload("res://levels/final_fall/final_fall_1.tscn")
const DOOMSDAY := preload("res://levels/the_doomsday/the_doomsday.tscn")
const TEST_CONFIG := "user://test_a117_settings.cfg"
const WIDE := Vector2i(427, 240)
const CLASSIC := Vector2i(320, 224)


static func _isolate() -> Dictionary:
	var prev := {"config_path": ScreenMode.config_path}
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	UiInputHints.reset_runtime_state()
	MenuRoutes.reset_character_session()
	GameAudio.shared().stop_all()
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)
	return prev


static func _restore(prev: Dictionary, scene: Node = null) -> void:
	if scene != null:
		scene.free()
	DirAccess.remove_absolute(TEST_CONFIG)
	ScreenMode.config_path = str(prev["config_path"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	MenuRoutes.reset_character_session()
	GameAudio.shared().stop_all()
	Input.action_release(&"jump")
	var s := UserSettings.active()
	s.reset_to_defaults()
	s.apply_all(null)


## [escena, LevelPause]
static func _open_level(packed: PackedScene, view := WIDE) -> Array:
	var scene: Node2D = packed.instantiate()
	scene.setup(view, true, ReplayInput.new())
	LevelSession.attach(scene).auto_change_scene = false
	var pause := LevelPause.attach(scene)
	pause.auto_change_scene = false
	return [scene, pause]


static func _key(key: Key, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	return ev


static func _joy(btn: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = true
	return ev


static func _touch(pos: Vector2, pressed := true) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


## Lleva la selección de la lista principal a id y la acepta.
static func _choose(menu: PauseMenu, id: String) -> void:
	for _i in menu.row_ids().size():
		if menu.selected_id() == id:
			break
		menu.handle_input(_key(KEY_DOWN))
	menu.handle_input(_key(KEY_ENTER))


static func _ticks(level: Node) -> int:
	return int(level.get("tick_count"))


func test_abrir_y_cerrar_con_cada_entrada() -> Variant:
	var st := _isolate()
	var made := _open_level(FF1)
	var scene: Node2D = made[0]
	var menu: PauseMenu = made[1].menu
	var err := ""

	for ev: InputEvent in [_key(KEY_ESCAPE), _key(KEY_ENTER), _key(KEY_KP_ENTER), _joy(JOY_BUTTON_START)]:
		menu.handle_input(ev)
		if menu.screen() != PauseMenu.Screen.MAIN:
			err = "no abrió con %s" % ev.as_text()
			break
		if menu.row_ids() != ["continue", "options", "restart", "checkpoint", "exit"]:
			err = "filas: %s" % str(menu.row_ids())
		menu.close()

	if err == "":
		for ev: InputEvent in [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START), _joy(JOY_BUTTON_B)]:
			menu.open()
			menu.handle_input(ev)
			if menu.is_open():
				err = "no reanudó con %s" % ev.as_text()
				break
	if err == "":
		menu.open()
		menu.handle_input(_key(KEY_ENTER))
		if menu.is_open():
			err = "Enter en CONTINUE no reanudó"

	# Botón táctil de pausa del HUD móvil, con el control táctil real.
	if err == "":
		TouchAvailability.force_mobile = true
		var tc: TouchControls = scene.touch_controls
		tc.apply_settings()
		var at := Vector2(tc.piece_rect("pause").get_center())
		tc.handle_input(_touch(at))
		tc.handle_input(_touch(at, false))
		if not menu.is_open():
			err = "el botón táctil de pausa no abrió"
		elif tc.visible:
			err = "los táctiles del nivel siguen visibles en pausa"
	if err == "":
		menu.handle_input(_touch(Vector2(3, 3)))
		if menu.screen() != PauseMenu.Screen.MAIN:
			err = "un toque fuera del recuadro hizo algo"
	if err == "":
		menu.touch_view().advance(1.0)
		var on_continue := menu.row_hit_rect("continue").get_center()
		menu.handle_input(_touch(on_continue))
		menu.handle_input(_touch(on_continue, false))
		# Uno para el parpadeo y otro para la salida.
		menu.touch_view().advance(1.0)
		menu.touch_view().advance(1.0)
		if menu.is_open() or not (scene.touch_controls as TouchControls).visible:
			err = "tocar CONTINUE no reanudó"

	_restore(st, scene)
	return true if err == "" else err


func test_simulacion_y_audio_congelados_y_siguen_igual() -> Variant:
	var st := _isolate()
	var made := _open_level(FF1)
	var scene: Node2D = made[0]
	var menu: PauseMenu = made[1].menu
	var level: Level = scene.level
	var audio := GameAudio.shared()
	for i in 30:
		level.tick()
	var before := [_ticks(level), scene.player.pixel_x(), scene.player.pixel_y(), scene.player.act_time]
	var err := ""

	menu.open()
	if level.process_mode != Node.PROCESS_MODE_DISABLED:
		err = "el nivel no quedó congelado"
	elif not audio.music_paused() or not audio.effects_paused():
		err = "audio sin pausar: música=%s efectos=%s" % [audio.music_paused(), audio.effects_paused()]
	for i in 60:
		menu.step()
	var during := [_ticks(level), scene.player.pixel_x(), scene.player.pixel_y(), scene.player.act_time]
	if err == "" and during != before:
		err = "la simulación avanzó en pausa: %s -> %s" % [str(before), str(during)]
	menu.handle_input(_key(KEY_ESCAPE))
	if err == "" and (level.process_mode == Node.PROCESS_MODE_DISABLED
			or audio.music_paused() or audio.effects_paused()):
		err = "no reanudó nivel o audio"
	level.tick()
	if err == "" and _ticks(level) != int(before[0]) + 1:
		err = "tras reanudar no sigue en el tick siguiente"

	_restore(st, scene)
	return true if err == "" else err


func test_no_se_pausa_muerto_ni_en_fin_de_acto() -> Variant:
	var st := _isolate()
	var made := _open_level(FF1)
	var scene: Node2D = made[0]
	var menu: PauseMenu = made[1].menu
	var err := ""
	scene.player.dead = true
	if menu.open():
		err = "se pausó muerto"
	scene.player.dead = false
	scene.level.act_end.finished = 1
	if err == "" and menu.open():
		err = "se pausó en el fin de acto"
	_restore(st, scene)
	return true if err == "" else err


func test_restart_y_exit_con_no_y_yes() -> Variant:
	var st := _isolate()
	var err := ""
	for id: String in ["restart", "exit"]:
		MenuRoutes.register_act_launch(FF1.resource_path, CharacterCatalog.ID_SONIC,
				MenuRoutes.ACT_SELECT_SCENE)
		var made := _open_level(FF1)
		var scene: Node2D = made[0]
		var pause: LevelPause = made[1]
		var menu := pause.menu
		var asked: Array[String] = []
		pause.scene_requested.connect(func(path: String) -> void: asked.append(path))
		scene.player.lives = 2

		menu.open()
		_choose(menu, id)
		if menu.screen() != PauseMenu.Screen.CONFIRM or menu.confirm_is_yes():
			err = "%s: sin confirmación con el foco en NO" % id
		else:
			menu.handle_input(_key(KEY_ENTER))
			if menu.screen() != PauseMenu.Screen.MAIN or menu.selected_id() != id or not asked.is_empty():
				err = "%s con NO: pantalla %d, pedidos %s" % [id, menu.screen(), str(asked)]
		if err == "":
			_choose(menu, id)
			menu.handle_input(_key(KEY_RIGHT))
			menu.handle_input(_key(KEY_ENTER))
			var want := FF1.resource_path if id == "restart" else MenuRoutes.ACT_SELECT_SCENE
			if asked.size() != 1 or asked[0] != want:
				err = "%s con YES pidió %s, esperado %s" % [id, str(asked), want]
			elif scene.player.lives != 2:
				err = "%s quitó vidas: %d" % [id, scene.player.lives]
		scene.free()
		if err == "" and id == "restart":
			var again := _open_level(FF1)
			if again[0].player.lives != 2:
				err = "RESTART no conservó las vidas: %d" % again[0].player.lives
			again[0].free()
		if err != "":
			break
	_restore(st)
	return true if err == "" else err


func test_exit_vuelve_al_origen() -> Variant:
	var st := _isolate()
	var direct := MenuRoutes.exit_scene()
	MenuRoutes.register_act_launch(FF1.resource_path, "", MenuRoutes.DATA_SELECT_SCENE)
	var from_data := MenuRoutes.exit_scene()
	_restore(st)
	if direct != MenuRoutes.MAIN_MENU_SCENE or from_data != MenuRoutes.DATA_SELECT_SCENE:
		return "destinos: directo=%s data=%s" % [direct, from_data]
	return true


func test_checkpoint_apagado_activo_y_sin_quitar_vidas() -> Variant:
	var st := _isolate()
	var made := _open_level(FF1)
	var scene: Node2D = made[0]
	var menu: PauseMenu = made[1].menu
	var level: Level = scene.level
	var player: Player = scene.player
	var err := ""

	menu.open()
	var row := menu.classic_view().row_text("checkpoint")
	if not row.disabled:
		err = "CHECKPOINT no está apagado sin Lamp Post"
	menu.handle_input(_key(KEY_DOWN))
	menu.handle_input(_key(KEY_DOWN))
	menu.handle_input(_key(KEY_DOWN))
	if err == "" and menu.selected_id() != "exit":
		err = "no saltó CHECKPOINT: %s" % menu.selected_id()
	# El primer toque solo pasa a la vista táctil (A211); el segundo ya pulsa.
	for i in 2:
		var at := menu.row_hit_rect("checkpoint").get_center()
		menu.handle_input(_touch(at))
		menu.handle_input(_touch(at, false))
		menu.touch_view().advance(1.0)
	if err == "" and menu.screen() != PauseMenu.Screen.MAIN:
		err = "CHECKPOINT apagado respondió al toque"
	menu.close()
	menu.touch_view().advance(1.0)

	var lamp: LampPost = level.lamp_posts[0]
	lamp.activate(player, level)
	var cp: LampPost.Checkpoint = level.checkpoints[player.get_instance_id()]
	player.set_pixel_position(cp.x + 300, cp.y)
	player.lives = 3
	player.rings = 12
	menu.open()
	if err == "" and menu.classic_view().row_text("checkpoint").disabled:
		err = "CHECKPOINT sigue apagado tras el Lamp Post"
	_choose(menu, "checkpoint")
	if err == "" and menu.is_open():
		err = "CHECKPOINT pidió confirmación"
	if err == "" and (player.pixel_x() != cp.x or player.rings != 0 or player.lives != 3):
		err = "reaparición: x=%d (cp %d) anillos=%d vidas=%d" % [player.pixel_x(), cp.x, player.rings, player.lives]

	_restore(st, scene)
	return true if err == "" else err


func test_doomsday_sin_checkpoint_y_congelado() -> Variant:
	var st := _isolate()
	var made := _open_level(DOOMSDAY)
	var scene: Node2D = made[0]
	var menu: PauseMenu = made[1].menu
	var err := ""
	menu.open()
	if menu.row_ids() != ["continue", "options", "restart", "exit"]:
		err = "filas en The Doomsday: %s" % str(menu.row_ids())
	elif scene.level.process_mode != Node.PROCESS_MODE_DISABLED:
		err = "The Doomsday no quedó congelado"
	_restore(st, scene)
	return true if err == "" else err


func test_options_en_pausa_en_vivo_y_volumen_sin_vuelta() -> Variant:
	var st := _isolate()
	var made := _open_level(FF1)
	var scene: Node2D = made[0]
	var menu: PauseMenu = made[1].menu
	var s := UserSettings.active()
	var err := ""

	menu.open()
	_choose(menu, "options")
	var panel: PauseOptionsPanel = menu.options_panel()
	var want := ["fullscreen", "scaling", "scanlines", "fps_counter", "animation",
			"music_volume", "sfx_volume", "controls"]
	if panel == null or panel.row_ids() != Array(want, TYPE_STRING, &"", null) or panel.has_tabs():
		err = "GENERAL sin táctil (sin BACK ni pestañas): %s" % ("null" if panel == null else str(panel.row_ids()))
	if err == "":
		for i in 5:
			menu.handle_input(_key(KEY_DOWN))
		menu.handle_input(_key(KEY_RIGHT))
		if s.music_volume != 10:
			err = "derecha en 10 dio la vuelta: %d" % s.music_volume
		menu.handle_input(_key(KEY_ENTER))
		if err == "" and s.music_volume != 0:
			err = "Enter en 10 no volvió a 0: %d" % s.music_volume
		menu.handle_input(_key(KEY_LEFT))
		if err == "" and s.music_volume != 0:
			err = "izquierda en 0 dio la vuelta: %d" % s.music_volume
		menu.handle_input(_key(KEY_ENTER))
		var saved := UserSettings.new()
		saved.load_from(TEST_CONFIG)
		if err == "" and (s.music_volume != 1 or saved.music_volume != 1):
			err = "no aplicó o no guardó: %d / %d" % [s.music_volume, saved.music_volume]

	# CONTROLS y vuelta.
	if err == "":
		menu.handle_input(_key(KEY_DOWN))
		menu.handle_input(_key(KEY_DOWN))
		menu.handle_input(_key(KEY_ENTER))
		if panel.controls_tab() == null:
			err = "CONTROLS no abrió la reasignación"
	if err == "":
		menu.handle_input(_key(KEY_ESCAPE))
		if panel.controls_tab() != null or menu.screen() != PauseMenu.Screen.OPTIONS:
			err = "BACK en CONTROLS no volvió a GENERAL"
	if err == "":
		menu.handle_input(_joy(JOY_BUTTON_B))
		if menu.screen() != PauseMenu.Screen.MAIN:
			err = "BACK en OPTIONS no volvió a la pausa"
		menu.handle_input(_joy(JOY_BUTTON_B))
		if err == "" and menu.is_open():
			err = "BACK en la pausa no reanudó"

	_restore(st, scene)
	return true if err == "" else err


## Ni solapes ni textos fuera del recuadro en el panel clásico, en las dos vistas,
## en PC y en móvil con teclado/mando, en las dos páginas. Sin guía ni táctil
## aparece la fila BACK.
func test_options_en_pausa_cabe_en_el_recuadro() -> Variant:
	var st := _isolate()
	var err := ""
	for view: Vector2i in [WIDE, CLASSIC]:
		for mobile: bool in [false, true]:
			TouchAvailability.reset_runtime_state()
			TouchAvailability.force_mobile = mobile
			TouchAvailability.force_touchscreen = mobile
			var made := _open_level(FF1, view)
			var menu: PauseMenu = made[1].menu
			menu.open()
			_choose(menu, "options")
			var panel: PauseOptionsPanel = menu.options_panel()
			for page: int in [PauseOptionsPanel.Page.GENERAL, PauseOptionsPanel.Page.CONTROLS]:
				panel.show_page(page)
				var where := "%s móvil=%s página=%d" % [str(view), str(mobile), page]
				var box := Rect2(menu.box_rect())
				if not Rect2(Vector2.ZERO, Vector2(view)).encloses(box):
					err = "%s: recuadro fuera %s" % [where, str(box)]
				var rects := panel.text_rects()
				for i in rects.size():
					if not box.encloses(rects[i]):
						err = "%s: %s fuera de %s" % [where, str(rects[i]), str(box)]
					for j in range(i + 1, rects.size()):
						if rects[i].intersects(rects[j]):
							err = "%s: solape %s %s" % [where, str(rects[i]), str(rects[j])]
				var has_back := panel.row_ids().has("back")
				var other := menu.classic_view().input_hints().visible or menu.touch_controls().visible
				if has_back == other:
					err = "%s: fila BACK=%s con guía o táctil=%s" % [where, has_back, other]
				if err != "":
					break
			made[0].free()
			if err != "":
				break
		if err != "":
			break
	_restore(st)
	return true if err == "" else err


func test_editores_desde_la_pausa_y_pausa_fija() -> Variant:
	var st := _isolate()
	TouchAvailability.force_mobile = true
	var s := UserSettings.active()
	var made := _open_level(FF1)
	var scene: Node2D = made[0]
	var menu: PauseMenu = made[1].menu
	var hud: LevelHud = scene.hud
	var err := ""

	# Un desplazamiento guardado de antes no mueve el botón de pausa.
	var factory := Vector2i((scene.touch_controls as TouchControls).piece_rect("pause").position)
	s.set_touch_offset(ScreenMode.Aspect.ASPECT_16_9, "pause", Vector2i(-40, 20))
	s.set_touch_piece_size(ScreenMode.Aspect.ASPECT_16_9, "pause", 200)
	s.apply_all(null)
	if (scene.touch_controls as TouchControls).piece_rect("pause") != Rect2i(factory, Vector2i(14, 15)):
		err = "la pausa táctil se movió con un valor guardado"

	menu.open()
	menu.touch_view().advance(1.0)
	var opt_at := menu.row_hit_rect("options").get_center()
	menu.handle_input(_touch(opt_at))
	menu.handle_input(_touch(opt_at, false))
	menu.touch_view().advance(1.0)
	var panel: PauseOptionsPanel = menu.options_panel()
	var tv := panel.touch_view()
	var ctrl_tab := tv.tab_rect(1).get_center()
	menu.handle_input(_touch(ctrl_tab))
	menu.handle_input(_touch(ctrl_tab, false))
	var tc_row := tv.row_rect("touch_controls").get_center()
	menu.handle_input(_touch(tc_row))
	menu.handle_input(_touch(tc_row, false))
	tv.advance(1.0)
	for mode: String in ["move_controls", "move_hud"]:
		if err != "":
			break
		var row_at := tv.row_rect(mode).get_center()
		menu.handle_input(_touch(row_at))
		menu.handle_input(_touch(row_at, false))
		tv.advance(1.0)
		var editor := panel.layout_editor()
		if editor == null:
			err = "%s no abrió el editor" % mode
			break
		if editor.piece_ids().has("pause"):
			err = "%s deja mover la pausa" % mode
		if mode == "move_controls":
			var pause_at := Vector2(editor.preview_touch().piece_rect("pause").get_center())
			menu.handle_input(_touch(pause_at))
			menu.handle_input(_touch(pause_at, false))
			if err == "" and editor.preview_touch().piece_rect("pause").position != factory:
				err = "la pausa se arrastró en el editor"
		elif editor.preview_hud() != hud:
			err = "MOVE HUD no usa el HUD del nivel"
		editor.cancel()
		if err == "" and (panel.layout_editor() != null or menu.screen() != PauseMenu.Screen.OPTIONS):
			err = "%s: cancelar no volvió a OPTIONS" % mode
		if err == "" and (hud.suppress_hud_pause or not hud.override_offsets.is_empty()):
			err = "el HUD del nivel quedó en modo editor"

	_restore(st, scene)
	return true if err == "" else err
