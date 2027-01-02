extends RefCounted
## A213: sonidos de la pausa. Efectos de interfaz aparte de los de partida
## (GameAudio y SoundPool), avisos de PauseMenu y sonidos de OPTIONS y editores.

const FF1 := preload("res://levels/final_fall/act_1/final_fall_1.tscn")
const A177 := preload("res://engine/tests/test_a177_efectos_android.gd")
const OPTIONS := preload("res://menus/options/options_screen.tscn")
const CONFIG := "user://test_a213_settings.cfg"
const VIEW := Vector2i(427, 240)
const CURSOR := MenuAudio.SND_CURSOR
const ACCEPT := MenuAudio.SND_ACCEPT
const PAUSE := MenuAudio.SND_PAUSE
const RESUME := MenuAudio.SND_RESUME


static func _isolate(touch := false) -> Dictionary:
	var state := {"config": ScreenMode.config_path}
	ScreenMode.config_path = CONFIG
	DirAccess.remove_absolute(CONFIG)
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = touch
	TouchAvailability.force_touchscreen = touch
	UiInputHints.reset_runtime_state()
	MenuRoutes.reset_character_session()
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)
	# Deja sin «volver» pendiente de pruebas anteriores.
	MenuAudio.enter()
	GameAudio.shared().stop_all()
	return state


static func _restore(state: Dictionary, node: Node = null) -> void:
	if node != null:
		node.free()
	DirAccess.remove_absolute(CONFIG)
	ScreenMode.config_path = str(state["config"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	MenuRoutes.reset_character_session()
	GameAudio.shared().stop_all()
	Input.action_release(&"jump")
	UserSettings.active().reset_to_defaults()
	UserSettings.active().apply_all(null)


static func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	return ev


static func _joy(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


static func _click(pos: Vector2, pressed := true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = pressed
	return ev


static func _tap(menu: PauseMenu, pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = pos
		ev.pressed = pressed
		menu.handle_input(ev)
	# Deja acabar el parpadeo (A224).
	menu.touch_view().advance(0.3)


## Menú suelto; cues recoge sus avisos.
static func _menu(cues: Array, checkpoint := PauseMenu.Checkpoint.READY) -> PauseMenu:
	var menu := PauseMenu.new()
	menu.checkpoint_state = func() -> int: return checkpoint
	menu.options_factory = func() -> Node2D: return PauseOptionsPanel.new()
	menu.setup(VIEW, UserSettings.active(), TouchAvailability.is_mobile())
	menu.opened.connect(func() -> void: cues.append("pause"))
	menu.resume_cued.connect(func() -> void: cues.append("resume"))
	menu.cursor_cued.connect(func() -> void: cues.append("cursor"))
	menu.accept_cued.connect(func() -> void: cues.append("accept"))
	menu.back_cued.connect(func() -> void: cues.append("back"))
	return menu


## "" si desde la última llamada se avisó exactamente `want`.
static func _cued(cues: Array, what: String, want: Array) -> String:
	var got := cues.duplicate()
	cues.clear()
	return "" if got == want else "%s: %s, esperado %s; " % [what, str(got), str(want)]


## "" si desde la última llamada sonó exactamente `want` ("" = nada).
static func _heard(what: String, want: String) -> String:
	var audio := GameAudio.shared()
	var total := audio.active_effect_count()
	var matches := audio.sample_count(want) if want != "" else 0
	audio.stop_effects(true)
	var expected := 0 if want == "" else 1
	if total == expected and matches == expected:
		return ""
	return "%s: se esperaba '%s', efectos=%d de esa muestra=%d; " % [what, want, total, matches]


static func _result(err: String) -> Variant:
	return true if err == "" else err


func test_avisos_con_teclado_mando_y_atras() -> Variant:
	var state := _isolate()
	var cues: Array = []
	var menu := _menu(cues)
	menu.open()
	var err := _cued(cues, "abrir", ["pause"])
	menu.open()
	err += _cued(cues, "abrir ya abierta", [])
	menu.handle_input(_key(KEY_DOWN))
	err += _cued(cues, "bajar", ["cursor"])
	menu.handle_input(_key(KEY_UP))
	err += _cued(cues, "subir", ["cursor"])
	menu.handle_input(_key(KEY_ENTER))
	err += _cued(cues, "CONTINUE", ["resume"])
	for ev: InputEvent in [_key(KEY_ESCAPE), _joy(JOY_BUTTON_B), _joy(JOY_BUTTON_START)]:
		menu.open()
		menu.handle_input(ev)
		err += _cued(cues, ev.as_text(), ["pause", "resume"])
	menu.open()
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	err += _cued(cues, "atrás de Android", ["pause", "resume"])

	# Abrir con tecla, mando y botón del HUD; y nada si no se puede pausar.
	menu.open_button_rect = func() -> Rect2: return Rect2(0, 0, 20, 20)
	var openers: Array[InputEvent] = [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START), _click(Vector2(5, 5))]
	for ev: InputEvent in openers:
		menu.can_open = func() -> bool: return false
		menu.handle_input(ev)
		err += _cued(cues, "sin poder pausar: " + ev.as_text(), [])
		menu.can_open = Callable()
		menu.handle_input(ev)
		err += _cued(cues, "abrir con " + ev.as_text(), ["pause"])
		menu.close()
		cues.clear()

	menu.open()
	for _i in menu.row_ids().find("checkpoint"):
		menu.handle_input(_key(KEY_DOWN))
	cues.clear()
	menu.handle_input(_key(KEY_ENTER))
	err += _cued(cues, "CHECKPOINT", ["accept"])

	menu.open()
	for _i in menu.row_ids().find("restart"):
		menu.handle_input(_key(KEY_DOWN))
	cues.clear()
	menu.handle_input(_key(KEY_ENTER))
	err += _cued(cues, "RESTART", ["accept"])
	menu.handle_input(_key(KEY_RIGHT))
	err += _cued(cues, "cambiar a YES", ["cursor"])
	menu.handle_input(_key(KEY_LEFT))
	err += _cued(cues, "cambiar a NO", ["cursor"])
	menu.handle_input(_key(KEY_ENTER))
	err += _cued(cues, "NO", ["back"])
	menu.handle_input(_key(KEY_ENTER))
	cues.clear()
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	err += _cued(cues, "atrás en la confirmación", ["back"])
	menu.handle_input(_key(KEY_ENTER))
	menu.handle_input(_key(KEY_RIGHT))
	cues.clear()
	menu.handle_input(_key(KEY_ENTER))
	err += _cued(cues, "YES", ["accept"])
	_restore(state, menu)
	return _result(err)


func test_avisos_al_tocar_y_con_el_raton() -> Variant:
	var state := _isolate(true)
	var cues: Array = []
	var menu := _menu(cues)
	var view := menu.touch_view()
	var err := ""
	var open := func() -> void:
		menu.open()
		view.advance(1.0)
		cues.clear()
	for id: String in ["continue", "thumbnail", "checkpoint"]:
		open.call()
		var at := view.thumbnail_rect() if id == "thumbnail" else menu.row_hit_rect(id)
		_tap(menu, at.get_center())
		err += _cued(cues, "tocar " + id, ["accept" if id == "checkpoint" else "resume"])
		view.advance(1.0)
		err += _cued(cues, "al acabar de cerrar " + id, [])
	menu.open()
	err += _cued(cues, "abrir en táctil", ["pause"])
	view.advance(1.0)
	menu.close()
	view.advance(1.0)
	open.call()
	_tap(menu, Vector2(1, 1))
	err += _cued(cues, "toque fuera", [])
	for id: String in ["restart", "exit"]:
		_tap(menu, menu.row_hit_rect(id).get_center())
		err += _cued(cues, "tocar " + id, ["accept"])
		_tap(menu, menu.answer_hit_rect(false).get_center())
		err += _cued(cues, "tocar NO", ["back"])
	_tap(menu, menu.row_hit_rect("exit").get_center())
	cues.clear()
	_tap(menu, menu.answer_hit_rect(true).get_center())
	err += _cued(cues, "tocar YES", ["accept"])
	menu.free()

	menu = _menu(cues, PauseMenu.Checkpoint.LOCKED)
	view = menu.touch_view()
	open = func() -> void:
		menu.open()
		view.advance(1.0)
		cues.clear()
	open.call()
	var locked := menu.row_hit_rect("checkpoint").get_center()
	_tap(menu, locked)
	err += _cued(cues, "botón bloqueado", [])
	_tap(menu, menu.row_hit_rect("options").get_center())
	err += _cued(cues, "tocar OPTIONS", ["accept"])
	menu.free()

	# Vista clásica con el ratón.
	TouchAvailability.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	menu = _menu(cues)
	menu.open()
	cues.clear()
	menu.handle_input(_click(menu.row_hit_rect("continue").get_center()))
	err += _cued(cues, "clic CONTINUE", ["resume"])
	menu.open()
	cues.clear()
	menu.handle_input(_click(menu.row_hit_rect("restart").get_center()))
	err += _cued(cues, "clic RESTART", ["accept"])
	menu.handle_input(_click(menu.answer_hit_rect(false).get_center()))
	err += _cued(cues, "clic NO", ["back"])
	menu.handle_input(_click(Vector2(1, 1)))
	err += _cued(cues, "clic fuera", [])
	_restore(state, menu)
	return _result(err)


static func _open_level() -> Array:
	var scene: Node2D = FF1.instantiate()
	scene.setup(VIEW, true, ReplayInput.new())
	LevelSession.attach(scene).auto_change_scene = false
	var pause := LevelPause.attach(scene)
	pause.auto_change_scene = false
	return [scene, pause]


func test_en_el_nivel_suena_y_el_aceptar_sobrevive_a_la_salida() -> Variant:
	var state := _isolate()
	var made := _open_level()
	var scene: Node2D = made[0]
	var menu: PauseMenu = made[1].menu
	var audio := GameAudio.shared()
	AudioCatalog.ensure_loaded()
	var err := ""
	for sample: String in [PAUSE, RESUME]:
		if not AudioCatalog.has_id(sample):
			err += "falta la muestra %s; " % sample
	menu.open()
	err += _heard("abrir", PAUSE)
	menu.handle_input(_key(KEY_DOWN))
	err += _heard("cursor", CURSOR)
	menu.handle_input(_key(KEY_ESCAPE))
	err += _heard("volver", RESUME)
	menu.open()
	audio.stop_effects(true)
	menu.handle_input(_key(KEY_ENTER))
	err += _heard("CONTINUE", RESUME)
	made[1]._on_touch_action(PauseMenu.ACTION)
	err += _heard("botón táctil", PAUSE)
	menu.close()
	audio.stop_effects(true)
	for id: String in ["restart", "exit"]:
		menu.free()
		scene.free()
		made = _open_level()
		scene = made[0]
		menu = made[1].menu
		menu.open()
		# Las flechas se saltan CHECKPOINT bloqueado: se cuenta por selección.
		for _i in menu.row_ids().size():
			if menu.selected_id() != id:
				menu.handle_input(_key(KEY_DOWN))
		menu.handle_input(_key(KEY_ENTER))
		menu.handle_input(_key(KEY_RIGHT))
		audio.stop_effects(true)
		menu.handle_input(_key(KEY_ENTER))
		# Lo que hace LevelAudio al salir del árbol la escena anterior.
		audio.stop_effects()
		if audio.is_music_playing():
			err += "%s: la música sigue; " % id
		err += _heard(id + " con YES", ACCEPT)
	_restore(state, scene)
	return _result(err)


func test_la_interfaz_no_quita_reproductores_a_la_partida() -> Variant:
	var state := _isolate()
	var audio := GameAudio.shared()
	for _i in GameAudio.EFFECT_PLAYER_COUNT:
		audio.play_effect(SampleNames.SKID)
	audio.set_gameplay_paused(true)
	var held := audio.effect_players().map(
		func(p: AudioStreamPlayer) -> AudioStream: return p.stream)
	for _i in GameAudio.INTERFACE_PLAYER_COUNT * 3:
		MenuAudio.cursor()
	var err := ""
	if audio.sample_count(SampleNames.SKID) != GameAudio.EFFECT_PLAYER_COUNT \
			or audio.effect_players().map(
				func(p: AudioStreamPlayer) -> AudioStream: return p.stream) != held:
		err += "la interfaz pisó efectos de partida congelados; "
	if audio.sample_count(CURSOR) != GameAudio.INTERFACE_PLAYER_COUNT:
		err += "cursor puestos=%d; " % audio.sample_count(CURSOR)
	audio.stop_effects()
	if audio.sample_count(SampleNames.SKID) != 0 or audio.sample_count(CURSOR) == 0:
		err += "stop_effects() debe cortar solo la partida; "
	audio.stop_all()
	if audio.active_effect_count() != 0:
		err += "stop_all() debe cortar todo; "
	_restore(state)
	return _result(err)


func test_soundpool_interfaz_ajena_a_la_pausa_del_juego() -> Variant:
	var c: Dictionary = A177._make([SampleNames.SKID, CURSOR])
	var audio: GameAudio = c["audio"]
	var pool = c["pool"]
	var time: Array = c["time"]
	audio.play_effect(SampleNames.SKID)
	time[0] += 0.25
	audio.set_gameplay_paused(true)
	for _i in AndroidEffectBackend.INTERFACE_STREAMS * 3:
		MenuAudio.cursor(audio)
	var results := [
		A177._expect("solo se pausa la partida", pool.named("pause"), [["pause", 1]]),
		A177._expect("voces", [audio.sample_count(CURSOR), audio.sample_count(SampleNames.SKID)],
			[AndroidEffectBackend.INTERFACE_STREAMS, 1]),
		A177._expect("no se roba la de partida",
			pool.named("stop").any(func(s: Array) -> bool: return s[1] == 1), false),
	]
	time[0] += 1.5
	results.append(A177._expect("la interfaz acaba en pausa; la partida sigue en su punto",
		[audio.sample_count(CURSOR), audio.sample_count(SampleNames.SKID),
			audio.last_effect_position()], [0, 1, 0.25]))
	MenuAudio.cursor(audio)
	var interface_stream: int = pool.streams
	audio.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	time[0] += 30.0
	results.append(A177._expect("segundo plano pausa la interfaz",
		[pool.named("pause").back(), audio.sample_count(CURSOR)], [["pause", interface_stream], 1]))
	audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	results.append(A177._expect("al volver solo reanuda la interfaz",
		pool.named("resume"), [["resume", interface_stream]]))
	audio.set_gameplay_paused(false)
	results.append(A177._expect("reanuda la partida", pool.named("resume").back(), ["resume", 1]))
	MenuAudio.accept(audio)
	audio.stop_effects()
	results.append(A177._expect("stop_effects respeta la interfaz",
		[audio.sample_count(SampleNames.SKID), audio.sample_count(ACCEPT)], [0, 1]))
	return A177._done(c, A177._first_bad(results))


func test_soundpool_pausar_y_reanudar_se_oyen_enteros() -> Variant:
	var c: Dictionary = A177._make([SampleNames.SKID, PAUSE, RESUME])
	var audio: GameAudio = c["audio"]
	var pool = c["pool"]
	audio.play_effect(SampleNames.SKID)
	# El orden de LevelPause: congelar y sonar; sonar y, al cerrar, reanudar.
	audio.set_gameplay_paused(true)
	MenuAudio.pause(audio)
	var results := [A177._expect("al pausar solo se congela la partida",
		[pool.named("pause"), audio.sample_count(PAUSE)], [[["pause", 1]], 1])]
	MenuAudio.resume(audio)
	audio.set_gameplay_paused(false)
	results.append(A177._expect("reanudar no corta los de la pausa",
		[pool.named("stop"), pool.named("pause").size(),
			audio.sample_count(PAUSE), audio.sample_count(RESUME)], [[], 1, 1, 1]))
	return A177._done(c, A177._first_bad(results))


func test_options_de_la_pausa() -> Variant:
	var state := _isolate()
	var menu := _menu([])
	menu.open()
	menu.handle_input(_key(KEY_DOWN))
	menu.handle_input(_key(KEY_ENTER))
	var panel := menu.options_panel() as PauseOptionsPanel
	if panel == null:
		_restore(state, menu)
		return "no abrió OPTIONS"
	GameAudio.shared().stop_effects(true)
	var err := ""
	var press := func(code: Key, what: String, want: String) -> String:
		menu.handle_input(_key(code))
		return _heard(what, want)
	var rows := panel.row_ids()
	while panel.selected_row < rows.find("scanlines"):
		err += press.call(KEY_DOWN, "bajar", CURSOR)
	err += press.call(KEY_RIGHT, "interruptor de lado", MenuAudio.SND_TOGGLE)
	err += press.call(KEY_ENTER, "interruptor al aceptar", MenuAudio.SND_TOGGLE)
	panel.selected_row = rows.find("scaling")
	err += press.call(KEY_RIGHT, "valor de lado", CURSOR)
	err += press.call(KEY_ENTER, "aceptar valor", ACCEPT)
	panel.selected_row = rows.find("music_volume")
	UserSettings.active().music_volume = UserSettings.MAX_VOLUME
	err += press.call(KEY_RIGHT, "tope del volumen", "")
	err += press.call(KEY_LEFT, "bajar volumen", CURSOR)
	panel.selected_row = rows.find("controls")
	err += press.call(KEY_ENTER, "CONTROLS", ACCEPT)
	err += press.call(KEY_RIGHT, "columna", CURSOR)
	err += press.call(KEY_ENTER, "capturar", ACCEPT)
	err += press.call(KEY_ESCAPE, "cancelar captura", ACCEPT)
	err += press.call(KEY_ESCAPE, "salir de CONTROLS", ACCEPT)
	err += press.call(KEY_ESCAPE, "salir de OPTIONS", ACCEPT)
	if menu.screen() != PauseMenu.Screen.MAIN:
		err += "OPTIONS no se cerró; "
	_restore(state, menu)
	return _result(err)


func test_pestanas_y_pagina_tactil_de_la_pausa() -> Variant:
	var state := _isolate(true)
	var menu := _menu([])
	menu.open()
	menu.touch_view().advance(1.0)
	_tap(menu, menu.row_hit_rect("options").get_center())
	var panel := menu.options_panel() as PauseOptionsPanel
	if panel == null or not panel.is_touch_view():
		_restore(state, menu)
		return "no abrió OPTIONS táctil"
	var tv := panel.touch_view()
	GameAudio.shared().stop_effects(true)
	_tap(menu, tv.tab_rect(panel.visible_tab_ids().find("controls")).get_center())
	var err := _heard("pestaña CONTROLS", CURSOR)
	tv.reveal_row("stick_mode")
	tv.advance(1.0)
	GameAudio.shared().stop_effects(true)
	_tap(menu, tv.arrow_rect("stick_mode", 1).get_center())
	err += _heard("STICK", CURSOR)
	tv.reveal_row("move_controls")
	tv.advance(1.0)
	GameAudio.shared().stop_effects(true)
	_tap(menu, tv.row_rect("move_controls").get_center())
	tv.advance(1.0)
	err += _heard("MOVE CONTROLS", ACCEPT)
	var editor := panel.layout_editor()
	if editor == null:
		err += "sin editor; "
	else:
		_tap(menu, editor.button_hit_rect("done").get_center())
		if editor.bar() is LayoutEditorTouchBar:
			(editor.bar() as LayoutEditorTouchBar).advance(1.0)
		err += _heard("DONE en el editor", ACCEPT)
	_restore(state, menu)
	return _result(err)


func test_editor_botones_piezas_y_arrastre() -> Variant:
	var state := _isolate()
	var editor := LayoutEditor.new()
	editor.setup(LayoutEditor.Mode.CONTROLS, VIEW, UserSettings.active(), HudLayout.MOBILE, null)
	GameAudio.shared().stop_effects(true)
	var other := editor.piece_ids()[1]
	var at := Vector2(editor.piece_rect(other).get_center())
	editor.handle_input(_click(at))
	var err := _heard("elegir pieza", CURSOR)
	var drag := InputEventMouseMotion.new()
	drag.position = at + Vector2(3, 3)
	editor.handle_input(drag)
	editor.handle_input(_click(at + Vector2(3, 3), false))
	err += _heard("arrastrar y soltar", "")
	editor.handle_input(_key(KEY_LEFT))
	err += _heard("mover con flechas", "")
	editor.handle_input(_key(KEY_TAB))
	err += _heard("cambiar de pieza", CURSOR)
	editor.handle_input(_key(KEY_Q))
	err += _heard("tamaño", CURSOR)
	editor.handle_input(_key(KEY_ENTER))
	err += _heard("ir a los botones", ACCEPT)
	editor.handle_input(_key(KEY_LEFT))
	err += _heard("cambiar de botón", CURSOR)
	editor.handle_input(_click(editor.button_hit_rect("reset").get_center()))
	err += _heard("RESET", ACCEPT)
	editor.handle_input(_click(editor.button_hit_rect("cancel").get_center()))
	err += _heard("CANCEL", ACCEPT)
	editor.handle_input(_key(KEY_ESCAPE))
	err += _heard("Esc", ACCEPT)
	_restore(state, editor)
	return _result(err)


func test_editor_desde_options_suena_una_vez() -> Variant:
	var state := _isolate(true)
	var screen: OptionsScreen = OPTIONS.instantiate()
	screen.auto_change_scene = false
	screen.preview_provider = func(_view: Vector2i) -> Node2D: return Node2D.new()
	screen.setup(VIEW, true, UserSettings.active(), CONFIG)
	screen._open_editor(LayoutEditor.Mode.CONTROLS)
	GameAudio.shared().stop_effects(true)
	screen.handle_input(_key(KEY_ENTER))
	var err := _heard("aceptar pieza", ACCEPT)
	screen.handle_input(_key(KEY_ENTER))
	err += _heard("DONE", ACCEPT)
	if screen.in_layout_editor():
		(screen.layout_editor().bar() as LayoutEditorTouchBar).advance(1.0)
	if screen.in_layout_editor():
		err += "el editor sigue abierto; "
	_restore(state, screen)
	return _result(err)
