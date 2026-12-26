extends RefCounted
## A337: Act Select pregunta HYPER o SUPER al jugar un acto y no cambia las
## partidas guardadas.

const A215 := preload("res://engine/tests/test_a215_act_select_tactil.gd")
const HYPER := UserSettings.DoomsdayForm.HYPER
const SUPER := UserSettings.DoomsdayForm.SUPER
const SAVES := "user://test_a337_saves.json"


static func _key(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	return ev


static func _click(pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


static func _finish(scr: ActSelectScreen) -> void:
	for _i in ActSelectScreen.FADE_OUT_TICKS:
		scr.step()


func test_elegir_forma_sin_tocar_partidas() -> Variant:
	var st: Dictionary = A215._isolate(true)
	var saves := SaveStore.save_path
	SaveStore.save_path = SAVES
	DirAccess.remove_absolute(SAVES)
	SaveStore.load_saves()
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC, CharacterCatalog.CHARACTERS, SUPER)
	SaveStore.load_saves()
	var before := FileAccess.get_file_as_string(SAVES)
	var err := ""

	# Clásica: propone la de la última partida; volver cierra solo la pregunta.
	var scr: ActSelectScreen = A215._screen(Vector2i(427, 240), false, A215._catalog_mixed(), false)
	var question := scr.form_question()
	scr.handle_input(_key(KEY_ENTER)) # al paso acto
	scr._move_zone(1)
	scr.handle_input(_key(KEY_ENTER))
	if scr.phase != ActSelectScreen.Phase.FORM_SELECT or not question.classic_window().visible or question._choice != 1:
		err += "clásica: no pregunta con SUPER marcada; "
	scr.handle_input(_key(KEY_ESCAPE))
	if scr.phase != ActSelectScreen.Phase.SELECT or question.visible or scr.pick_step != ActSelectScreen.PickStep.ACT:
		err += "clásica: ESC no cierra solo la pregunta; "
	scr.handle_input(_key(KEY_ENTER))
	scr.handle_input(_click(question.classic_window().answer_rect(0).get_center()))
	_finish(scr)
	if UserSettings.active().doomsday_form != HYPER:
		err += "clásica: no juega con HYPER; "
	scr.free()

	# Táctil: recuerda la anterior; el botón de volver la cierra.
	for width: int in [320, 427, 533]:
		TouchAvailability.reset_runtime_state()
		TouchAvailability.force_mobile = true
		TouchAvailability.force_touchscreen = true
		scr = A215._screen(Vector2i(width, 240), true, A215._catalog_mixed(), false)
		question = scr.form_question()
		var view := scr.touch_view()
		view.advance(1.0)
		scr._on_touch_zone_focused(1)
		view.advance(1.0)
		var plate := view.act_plate(0).hit_rect().get_center()
		A215._tap(scr, plate)
		view.advance(1.0)
		if not question.touch_window().visible or scr.phase != ActSelectScreen.Phase.FORM_SELECT:
			err += "táctil %d: no pregunta; " % width
		if question.touch_window().panel_rect().intersects(question.back_button().hit_rect()):
			err += "táctil %d: la ventana pisa el botón; " % width
		A215._tap(scr, question.back_button().position)
		question.advance(1.0)
		if question.visible or scr.phase != ActSelectScreen.Phase.SELECT:
			err += "táctil %d: volver no cierra; " % width
		A215._tap(scr, view.act_plate(0).hit_rect().get_center())
		view.advance(1.0)
		if scr.pending_form != HYPER:
			err += "táctil %d: no recuerda la última; " % width
		A215._tap(scr, question.touch_window().hit_rect(true).get_center())
		if scr.phase == ActSelectScreen.Phase.FADE_OUT:
			err += "táctil %d: juega sin parpadear; " % width
		question.advance(1.0)
		_finish(scr)
		if UserSettings.active().doomsday_form != SUPER:
			err += "táctil %d: no juega con SUPER; " % width
		scr.free()
		ActSelectScreen._remembered_form = HYPER

	if FileAccess.get_file_as_string(SAVES) != before:
		err += "cambió las partidas; "
	DirAccess.remove_absolute(SAVES)
	SaveStore.save_path = saves
	SaveStore.load_saves()
	A215._restore(st)
	return true if err == "" else err
