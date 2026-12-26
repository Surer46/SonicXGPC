extends RefCounted
## A224: en la vista táctil no hay selección fija; la pieza tocada parpadea, suena
## al instante y actúa al acabar.

const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")
const VIEW := Vector2i(520, 240)
const CONFIG := "user://test_a224_settings.cfg"
const SAVES := "user://test_a224_saves.json"
const STEP := 1.0 / 60.0
## Aspecto por paso de 1/60 desde el toque: 3 veces elegido y normal en 0,25 s.
const SEQUENCE := "111001110011100"


static func _isolate() -> Dictionary:
	var state := {"config": ScreenMode.config_path, "save": SaveStore.save_path}
	ScreenMode.config_path = CONFIG
	SaveStore.save_path = SAVES
	DirAccess.remove_absolute(CONFIG)
	DirAccess.remove_absolute(SAVES)
	SaveStore.load_saves()
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = true
	TouchAvailability.force_touchscreen = true
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	GameProgress.force_debug_build = true
	GameProgress.force_has_save = false
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.reset_character_session()
	MenuRoutes.consume_main_menu_row()
	MenuAudio.enter()
	GameAudio.shared().stop_all()
	return state


static func _restore(state: Dictionary, node: Node = null) -> void:
	if node != null:
		node.free()
	GameAudio.shared().stop_all()
	DirAccess.remove_absolute(CONFIG)
	DirAccess.remove_absolute(SAVES)
	ScreenMode.config_path = str(state["config"])
	SaveStore.save_path = str(state["save"])
	SaveStore.load_saves()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.reset_character_session()
	MenuRoutes.consume_main_menu_row()


static func _event(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	return ev


## Toque sin dejar pasar el tiempo.
static func _touch(screen: Node, pos: Vector2) -> void:
	screen.handle_input(_event(pos, true))
	screen.handle_input(_event(pos, false))


## Botón del mando sin función en los menús: solo cambia de vista.
static func _pad() -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_LEFT_STICK
	ev.pressed = true
	return ev


## Número de efectos que sonaron desde la última llamada.
static func _sounds() -> int:
	var total := GameAudio.shared().active_effect_count()
	GameAudio.shared().stop_effects(true)
	return total


static func _first_blit(piece: TouchPiece) -> Texture2D:
	return piece.blits()[0]["tex"]


static func _is_piece(piece: TouchPiece, name: String) -> bool:
	return _first_blit(piece) == TouchAssets.texture(name)


static func _has_piece(piece: TouchPiece, name: String) -> bool:
	var tex := TouchAssets.texture(name)
	return piece.blits().any(func(b: Dictionary) -> bool: return b["tex"] == tex)


static func _pause(counts: Array) -> PauseMenu:
	var menu := PauseMenu.new()
	menu.checkpoint_state = func() -> int: return PauseMenu.Checkpoint.LOCKED
	menu.options_factory = func() -> Node2D: return PauseOptionsPanel.new()
	menu.setup(VIEW, UserSettings.active(), true)
	counts.resize(3)
	counts.fill(0)
	menu.resumed.connect(func() -> void: counts[0] += 1)
	menu.restart_requested.connect(func() -> void: counts[1] += 1)
	menu.accept_cued.connect(func() -> void: counts[2] += 1)
	menu.open()
	menu.touch_view().advance(1.0)
	return menu


static func _main(scenes: Array) -> MainMenuScreen:
	var menu := MainMenuScreen.new()
	menu.auto_step = false
	menu.auto_change_scene = false
	menu.auto_quit = false
	menu.setup(VIEW, true, UserSettings.active())
	menu.scene_requested.connect(func(path: String) -> void: scenes.append(path))
	_sounds()
	return menu


static func _acts() -> ActSelectScreen:
	var scr: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	var catalog := [{
		"id": "final_fall",
		"nombre": "FINAL FALL",
		"miniatura": "res://assets/ui/zonas/final_fall.png",
		"actos": [
			{"nombre": "ACT 1", "escena": "res://levels/final_fall/act1.tscn"},
			{"nombre": "ACT 2", "escena": "res://levels/final_fall/act2.tscn"},
		],
	}]
	scr.setup(VIEW, true, UserSettings.active(), catalog, false)
	_sounds()
	return scr


func test_reposo_sin_nada_dorado() -> Variant:
	var state := _isolate()
	var err := ""
	var counts: Array = []
	var pause := _pause(counts)
	var view := pause.touch_view()
	for id: String in ["continue", "restart", "options", "exit"]:
		var piece := view.plate(id)
		if not _is_piece(piece, "placa_31_normal_izq") or piece.position.x > 20:
			err += "pausa: %s no está normal. " % id
	if not _is_piece(view.plate("checkpoint"), "placa_31_normal_izq") \
			or view.plate("checkpoint").state() != TouchPlate.State.LOCKED:
		err += "pausa: CHECKPOINT no está apagada. "
	var title := view.get_node("Plates/Label_continue") as TouchTitle
	if not _is_piece(title, "letras_plata"):
		err += "pausa: CONTINUE en dorado. "
	view.show_cursor = true
	if view.plate("continue").state() != TouchPlate.State.SELECTED \
			or not _is_piece(title, "letras_oro"):
		err += "pausa: show_cursor no enseña lo elegido. "
	view.show_cursor = false

	_touch(pause, pause.row_hit_rect("restart").get_center())
	view.advance(1.0)
	var no := view.answer_plate(false)
	var yes := view.answer_plate(true)
	var height := int(no.logical_rect().size.y)
	if not _has_piece(no, "placa_%d_normal_izq" % TouchAssets.nearest(height,
			TouchAssets.sizes_of("placa_reflejo_", ""))) or no.state() != TouchPlate.State.NORMAL \
			or yes.state() != TouchPlate.State.RED:
		err += "confirmación: NO normal y YES rojo. "
	for node in view.get_node("Overlay").get_children():
		var letters := node as TouchTitle
		if letters != null and letters.position.y > no.position.y and not _is_piece(letters, "letras_plata"):
			err += "confirmación: respuesta en dorado. "
	view.show_cursor = true
	if no.state() != TouchPlate.State.SELECTED:
		err += "confirmación: show_cursor no elige NO. "
	pause.free()

	var scr := _acts()
	var acts := scr.touch_view()
	for i in 2:
		if acts.act_plate(i).state() != TouchPlate.State.NORMAL \
				or not _is_piece(acts.act_title_node(i), "letras_plata"):
			err += "actos: ACT %d no está normal. " % (i + 1)
	if not _has_piece(acts.zone_medal(0), "medallon_halo_%d" % acts.zone_medal(0).radius()):
		err += "actos: el medallón del centro es estado y debe verse elegido. "
	acts.show_cursor = true
	if acts.act_plate(0).state() != TouchPlate.State.SELECTED \
			or not _is_piece(acts.act_title_node(0), "letras_oro"):
		err += "actos: show_cursor no enseña lo elegido. "
	_restore(state, scr)
	return true if err == "" else err


func test_secuencia_sonido_accion_y_segundo_toque() -> Variant:
	var state := _isolate()
	var err := ""
	var counts: Array = []
	var pause := _pause(counts)
	var view := pause.touch_view()
	var at := pause.row_hit_rect("restart").get_center()
	_touch(pause, at)
	if counts[2] != 1 or pause.screen() != PauseMenu.Screen.MAIN:
		err += "pausa: el sonido va al tocar y la acción después. "
	var seen := ""
	for _i in SEQUENCE.length():
		seen += "1" if _is_piece(view.plate("restart"), "placa_31_elegida_izq") else "0"
		# Segundo toque y «atrás» durante el parpadeo: nada.
		_touch(pause, pause.row_hit_rect("exit").get_center())
		pause.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		view.advance(STEP)
	if seen != SEQUENCE:
		err += "pausa: secuencia %s. " % seen
	if pause.screen() != PauseMenu.Screen.CONFIRM or counts[2] != 1 or counts[0] != 0:
		err += "pausa: al acabar no abrió la confirmación una vez: %s. " % str(counts)
	_touch(pause, pause.answer_hit_rect(true).get_center())
	var answer := view.answer_plate(true)
	if counts[1] != 0 or not _has_piece(answer, "placa_%d_pulsada_izq" % int(answer.logical_rect().size.y)):
		err += "pausa: YES no parpadea antes de actuar. "
	view.advance(0.3)
	if counts[1] != 1 or counts[2] != 2:
		err += "pausa: YES: %s. " % str(counts)
	pause.free()

	var scenes: Array = []
	var menu := _main(scenes)
	var carousel := menu.touch_view()
	var medal := carousel.medal(0)
	var halo := "medallon_halo_%d" % medal.radius()
	_touch(menu, medal.position)
	if _sounds() != 1 or not scenes.is_empty():
		err += "menú: un sonido al tocar y sin abrir. "
	seen = ""
	for _i in SEQUENCE.length():
		seen += "1" if _has_piece(medal, halo) else "0"
		_touch(menu, carousel.back_button().position)
		carousel.advance(STEP)
	if seen != SEQUENCE:
		err += "menú: secuencia %s. " % seen
	if scenes != [menu.start_game_scene_path] or _sounds() != 0 or not _has_piece(medal, halo):
		err += "menú: al acabar: %s. " % str(scenes)
	scenes.clear()
	var back := carousel.back_button()
	_touch(menu, back.position)
	if not _is_piece(back, "boton_19_pulsado") or _sounds() != 1 or not scenes.is_empty():
		err += "menú: volver no parpadea. "
	carousel.advance(0.3)
	if scenes != [menu.title_scene_path] or _sounds() != 0:
		err += "menú: volver: %s. " % str(scenes)
	menu.free()

	var scr := _acts()
	var acts := scr.touch_view()
	_touch(scr, acts.act_plate(1).hit_rect().get_center())
	if _sounds() != 1 or scr.selected_act_index != 1 or scr.phase != ActSelectScreen.Phase.SELECT \
			or ActSelectScreen.remembered_scene() != "res://levels/final_fall/act2.tscn":
		err += "actos: al tocar elige y suena, sin jugar. "
	seen = ""
	for _i in SEQUENCE.length():
		seen += "1" if _is_piece(acts.act_title_node(1), "letras_oro") else "0"
		_touch(scr, acts.back_button().position)
		acts.advance(STEP)
	if seen != SEQUENCE:
		err += "actos: secuencia %s. " % seen
	if scr.phase != ActSelectScreen.Phase.FORM_SELECT or _sounds() != 0 \
			or scr.selected_act_scene() != "res://levels/final_fall/act2.tscn":
		err += "actos: al acabar no preguntó la forma de ACT 2. "
	scr.free()

	ActSelectScreen.reset_remembered_selection()
	scr = _acts()
	acts = scr.touch_view()
	_touch(scr, acts.zone_medal(0).position)
	if _sounds() != 1 or scr.phase != ActSelectScreen.Phase.SELECT:
		err += "actos: medallón, sonido al tocar. "
	acts.advance(0.3)
	if scr.phase != ActSelectScreen.Phase.FORM_SELECT or scr.selected_act_scene() != "res://levels/final_fall/act1.tscn" or _sounds() != 0:
		err += "actos: el medallón no eligió el primer acto: %s. " % scr.selected_act_scene()
	_restore(state, scr)
	return true if err == "" else err


func test_cancelacion() -> Variant:
	var state := _isolate()
	var err := ""
	var counts: Array = []
	var pause := _pause(counts)
	var view := pause.touch_view()
	var causes := {
		"foco": func() -> void: view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT),
		"app": func() -> void: view.notification(Node.NOTIFICATION_APPLICATION_PAUSED),
		"vista": func() -> void: view.set_layout(Vector2i(426, 240)),
		"mando": func() -> void: pause.handle_input(_pad()),
	}
	for cause: String in causes:
		_touch(pause, Vector2(2, 2))
		view.advance(1.0)
		_touch(pause, pause.row_hit_rect("restart").get_center())
		(causes[cause] as Callable).call()
		view.advance(1.0)
		var piece := view.plate("restart")
		if view.is_blinking() or piece.shows_chosen(false) or pause.screen() != PauseMenu.Screen.MAIN:
			err += "pausa/%s: no canceló. " % cause
	pause.free()

	var scenes: Array = []
	var menu := _main(scenes)
	var carousel := menu.touch_view()
	for cause: int in [Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_PAUSED, -1]:
		_touch(menu, Vector2(2, 2))
		_touch(menu, carousel.medal(0).position)
		if cause < 0:
			menu.handle_input(_pad())
		else:
			carousel.notification(cause)
		carousel.advance(1.0)
		if not scenes.is_empty() or carousel.medal(0).shows_chosen(false):
			err += "menú/%d: no canceló. " % cause
	menu.free()

	var scr := _acts()
	var acts := scr.touch_view()
	_touch(scr, acts.act_plate(0).hit_rect().get_center())
	scr.handle_input(_pad())
	acts.advance(1.0)
	if scr.phase != ActSelectScreen.Phase.SELECT or acts.act_plate(0).shows_chosen(false):
		err += "actos/mando: no canceló. "
	_restore(state, scr)
	return true if err == "" else err


func test_dura_igual_a_90_y_120_hz() -> Variant:
	for hz: int in [60, 90, 120]:
		var piece := TouchPlate.new()
		var done: Array = []
		var blink := TouchBlink.new()
		blink.start([piece], func() -> void: done.append(1))
		var frames := 0
		while done.is_empty() and frames < 100:
			blink.advance(1.0 / hz)
			frames += 1
		piece.free()
		if frames != ceili(TouchBlink.DURATION * hz - 0.01):
			return "a %d Hz tarda %d cuadros" % [hz, frames]
	return true


## El parpadeo de la pausa lo mueve _process con el árbol en pausa.
func test_pausa_con_el_arbol_en_pausa() -> Variant:
	var menu := PauseMenu.new()
	var mode := menu.process_mode
	menu.free()
	return true if mode == Node.PROCESS_MODE_ALWAYS else "la pausa no procesa en pausa"
