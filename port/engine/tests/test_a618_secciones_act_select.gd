extends RefCounted
## A618: secciones de Act Select en depuración (zonas normales, fases especiales y
## fases de bonus): teclado, mando y toque, las catorce fases con los tres
## personajes, vuelta al mismo sitio, partida intacta y publicación sin cambios.

const A97 := preload("res://engine/tests/test_a97_act_select_completo.gd")
const Section := ActSelectSections.Section
const SECTION := ActSelectScreen.PickStep.SECTION
const CHARACTER := ActSelectScreen.PickStep.CHARACTER
const ACT := ActSelectScreen.PickStep.ACT

const TEST_SAVE := "user://test_a618_saves.json"
const VIEW := Vector2i(427, 240)
const VIEWS := [Vector2i(427, 240), Vector2i(320, 240), Vector2i(320, 224), Vector2i(520, 240)]
const PHASES := 7
const CHARACTERS: Array[String] = ["sonic", "tails", "knuckles"]


static func _begin() -> Dictionary:
	var state := A97._isolate()
	GameProgress.force_debug_build = true
	state["save_path"] = SaveStore.save_path
	SaveStore.save_path = TEST_SAVE
	DirAccess.remove_absolute(TEST_SAVE)
	SaveStore.load_saves()
	EmeraldTrip.reset()
	BonusTrip.reset()
	EmeraldTrip.auto_change_scene = false
	BonusTrip.auto_change_scene = false
	return state


static func _end(state: Dictionary) -> void:
	EmeraldTrip.reset()
	BonusTrip.reset()
	DirAccess.remove_absolute(TEST_SAVE)
	SaveStore.save_path = str(state["save_path"])
	SaveStore.load_saves()
	TouchAvailability.reset_runtime_state()
	ScreenOccupancy.clear()
	GameAudio.shared().stop_all()
	A97._restore(state)


## Sin el salto del paso de sección que hacen las pruebas anteriores.
static func _open(size := VIEW, mobile := false) -> ActSelectScreen:
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	TouchAvailability.force_mobile = false
	TouchAvailability.force_touchscreen = false
	if mobile:
		TouchAvailability.force_mobile = true
		TouchAvailability.force_touchscreen = true
	var scr: ActSelectScreen = A97.ACT_SELECT_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	scr.setup(size, mobile)
	return scr


static func _expect(errors: Array, what: String, got: Variant, wanted: Variant) -> void:
	if typeof(got) != typeof(wanted) or got != wanted:
		errors.append("%s: %s, se esperaba %s" % [what, got, wanted])


static func _result(errors: Array) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


## Manda el evento y exige el paso y la sección en que queda.
static func _send(errors: Array, scr: ActSelectScreen, ev: InputEvent, what: String,
		step: int, section: int) -> void:
	scr.handle_input(ev)
	_expect(errors, what + " (paso)", int(scr.pick_step), step)
	_expect(errors, what + " (sección)", int(scr.section), section)


static func _finish_fade(scr: ActSelectScreen) -> void:
	for _i in ActSelectScreen.FADE_OUT_TICKS:
		scr.step()


static func _tap(scr: ActSelectScreen, pos: Vector2) -> void:
	scr.handle_input(A97._touch(pos, true))
	scr.handle_input(A97._touch(pos, false))
	scr.touch_view().advance(1.0)


static func _walk(errors: Array, events: Dictionary) -> void:
	var scr := _open()
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	_expect(errors, "entra en la sección", int(scr.pick_step), int(SECTION))
	_expect(errors, "zonas normales al entrar", scr.visible_zone_count(), ActCatalog.ZONES.size())
	_expect(errors, "sin flechas", scr.classic_view().arrows_visible(), false)
	_send(errors, scr, events["down"], "abajo", SECTION, Section.SPECIAL)
	_expect(errors, "siete especiales", scr.visible_zone_count(), PHASES)
	_send(errors, scr, events["down"], "abajo", SECTION, Section.BONUS)
	_expect(errors, "siete de bonus", scr.visible_zone_count(), PHASES)
	_expect(errors, "rótulo de bonus", scr.selected_zone_name(), "BONUS STAGE")
	_send(errors, scr, events["down"], "da la vuelta", SECTION, Section.NORMAL)
	_send(errors, scr, events["up"], "arriba", SECTION, Section.BONUS)
	_send(errors, scr, events["left"], "izquierda no hace nada", SECTION, Section.BONUS)
	_send(errors, scr, events["right"], "derecha confirma", CHARACTER, Section.BONUS)
	_send(errors, scr, events["down"], "abajo mueve el personaje", CHARACTER, Section.BONUS)
	_expect(errors, "Tails", scr.selected_character_id(), "tails")
	_send(errors, scr, events["accept"], "aceptar personaje", ACT, Section.BONUS)
	_send(errors, scr, events["down"], "otra fase", ACT, Section.BONUS)
	_expect(errors, "fase 2", scr.selected_act_name(), "STAGE 2")
	_send(errors, scr, events["back"], "atrás al personaje", CHARACTER, Section.BONUS)
	_send(errors, scr, events["back"], "atrás a la sección", SECTION, Section.BONUS)
	_expect(errors, "aún no sale", requested.size(), 0)
	_send(errors, scr, events["back"], "atrás al menú", SECTION, Section.BONUS)
	_expect(errors, "menú", requested, [MenuRoutes.MAIN_MENU_SCENE] as Array[String])
	scr.free()


func test_recorrido_con_teclado() -> Variant:
	var st := _begin()
	var errors: Array = []
	_walk(errors, {
		"up": A97._key(KEY_UP), "down": A97._key(KEY_DOWN), "left": A97._key(KEY_LEFT),
		"right": A97._key(KEY_RIGHT), "accept": A97._key(KEY_ENTER), "back": A97._key(KEY_ESCAPE),
	})
	_end(st)
	return _result(errors)


func test_recorrido_con_mando() -> Variant:
	var st := _begin()
	var errors: Array = []
	_walk(errors, {
		"up": A97._joy(JOY_BUTTON_DPAD_UP), "down": A97._joy(JOY_BUTTON_DPAD_DOWN),
		"left": A97._joy(JOY_BUTTON_DPAD_LEFT), "right": A97._joy(JOY_BUTTON_DPAD_RIGHT),
		"accept": A97._joy(JOY_BUTTON_A), "back": A97._joy(JOY_BUTTON_B),
	})
	_end(st)
	return _result(errors)


func test_raton() -> Variant:
	var st := _begin()
	var errors: Array = []
	var scr := _open()
	var rect := scr.classic_view().section_slot_rect(Section.BONUS)
	_send(errors, scr, A97._click(rect.get_center()), "pulsar BONUS", CHARACTER, Section.BONUS)
	_expect(errors, "casilla fuera de su paso", scr.classic_view().section_slot_rect(0), Rect2())
	scr.free()
	_end(st)
	return _result(errors)


func test_toque_y_cursor_en_las_pestanas() -> Variant:
	var st := _begin()
	var errors: Array = []
	var scr := _open(VIEW, true)
	var view := scr.touch_view()
	_expect(errors, "pestañas", view.tabs_visible(), true)
	for section: int in [Section.SPECIAL, Section.BONUS, Section.NORMAL, Section.SPECIAL]:
		_tap(scr, view.tab_plate(section).hit_rect().get_center())
		_expect(errors, "toque en la pestaña", int(scr.section), section)
		for i in ActSelectSections.LABELS.size():
			_expect(errors, "pestaña %d elegida" % i, view.tab_plate(i).state() == TouchPlate.State.SELECTED,
					i == section)
	# Mando en la vista táctil: izquierda a los personajes, arriba a las pestañas.
	view.show_cursor = true
	view.handle_pad(A97._joy(JOY_BUTTON_DPAD_LEFT))
	view.handle_pad(A97._joy(JOY_BUTTON_DPAD_UP))
	view.handle_pad(A97._joy(JOY_BUTTON_DPAD_RIGHT))
	_expect(errors, "mando: pestaña siguiente", int(scr.section), int(Section.BONUS))
	_expect(errors, "cursor visible", view.tab_plate(Section.BONUS).is_pressed(), true)
	view.handle_pad(A97._joy(JOY_BUTTON_DPAD_DOWN))
	view.handle_pad(A97._joy(JOY_BUTTON_DPAD_DOWN))
	_expect(errors, "mando: de vuelta a los personajes", scr.selected_character_id(), "tails")
	scr.free()
	_end(st)
	return _result(errors)


## Lanza la fase desde la pantalla como lo hace el jugador y devuelve la escena.
static func _launch(errors: Array, section: int, number: int, character: String,
		touch: bool) -> String:
	var scr := _open(VIEW, touch)
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	var tag := "sección %d fase %d %s" % [section, number, character]
	scr._select_section(section)
	scr._select_character(CHARACTERS.find(character))
	if touch:
		scr.touch_view().zone_focused.emit(number - 1)
		scr.touch_view().advance(1.0)
		_tap(scr, scr.touch_view().act_plate(0).hit_rect().get_center())
	else:
		scr.pick_step = ACT
		scr.selected_zone_index = number - 1
		scr._push_state()
		scr.handle_input(A97._key(KEY_ENTER))
	_expect(errors, tag + ": sin pregunta de forma", int(scr.phase), int(ActSelectScreen.Phase.FADE_OUT))
	_finish_fade(scr)
	_expect(errors, tag + ": una escena", requested.size(), 1)
	scr.free()
	return requested[0] if requested.size() == 1 else ""


static func _check_return(errors: Array, section: int, number: int, character: String,
		tag: String) -> void:
	var back := _open()
	_expect(errors, tag + ": vuelve al paso", int(back.pick_step), int(ACT))
	_expect(errors, tag + ": sección", int(back.section), section)
	_expect(errors, tag + ": fase", back.selected_zone_index, number - 1)
	_expect(errors, tag + ": personaje", back.selected_character_id(), character)
	back.free()


func test_las_siete_fases_especiales_con_los_tres_personajes() -> Variant:
	var st := _begin()
	var errors: Array = []
	var ends := {"lose": false, "win": false, "exit": false}
	for number in range(1, PHASES + 1):
		for c in CHARACTERS.size():
			var character := CHARACTERS[c]
			var tag := "especial %d %s" % [number, character]
			var target := _launch(errors, Section.SPECIAL, number, character, c == 1)
			_expect(errors, tag + ": escena", target, SpecialStageConstants.SCENE_PATH)
			var stage := (load(SpecialStageConstants.SCENE_PATH) as PackedScene).instantiate() as SpecialStage
			stage.auto_step = false
			EmeraldTrip.enter_stage(stage, VIEW, PackedStringArray())
			_expect(errors, tag + ": número", stage.stage_number, number)
			_expect(errors, tag + ": personaje", stage.character_id, CharacterCatalog.code_of(character))
			_expect(errors, tag + ": sin partida", stage.persist_to_save_store, false)
			_expect(errors, tag + ": petición consumida", EmeraldTrip.request, null)
			var how: String = ends.keys()[(number + c) % ends.size()]
			if how == "exit":
				stage.pause_controller.exit_requested.emit()
			else:
				stage.stage_completed.emit(how, 0, [])
			_expect(errors, tag + " " + how + ": vuelve", EmeraldTrip.requested_scene, MenuRoutes.ACT_SELECT_SCENE)
			EmeraldTrip.requested_scene = ""
			stage.free()
			_check_return(errors, Section.SPECIAL, number, character, tag)
	_end(st)
	return _result(errors)


func test_las_siete_fases_de_bonus_con_los_tres_personajes() -> Variant:
	var st := _begin()
	var errors: Array = []
	for number in range(1, PHASES + 1):
		for c in CHARACTERS.size():
			var character := CHARACTERS[c]
			var tag := "bonus %d %s" % [number, character]
			var target := _launch(errors, Section.BONUS, number, character, c == 2)
			_expect(errors, tag + ": directa a la fase", target, BonusTrip.STAGE_SCENE)
			_expect(errors, tag + ": personaje", BonusTrip.request.character_code,
					CharacterCatalog.code_of(character))
			var stage := (load(BonusTrip.STAGE_SCENE) as PackedScene).instantiate() as BonusStage
			stage.auto_step = false
			_expect(errors, tag + ": entra", BonusTrip.enter_stage(stage, VIEW, InputSource.new()), true)
			_expect(errors, tag + ": número", stage.run.phase_number, number)
			_expect(errors, tag + ": sin billete", BonusTrip.ticket, null)
			if c == 0:
				stage.exit_requested.emit()
			else:
				stage.finished.emit({})
			_expect(errors, tag + ": vuelve", BonusTrip.requested_scene, MenuRoutes.ACT_SELECT_SCENE)
			BonusTrip.requested_scene = ""
			stage.free()
			_check_return(errors, Section.BONUS, number, character, tag)
	_end(st)
	return _result(errors)


func test_la_partida_guardada_no_cambia() -> Variant:
	var st := _begin()
	var errors: Array = []
	SaveStore.new_game(1, "sonic")
	SaveStore.consume_session_start()
	SaveStore.update_progress({"score": 1234, "lives": 5})
	var before := FileAccess.get_file_as_bytes(TEST_SAVE)
	_expect(errors, "hay partida", before.is_empty(), false)
	_launch(errors, Section.SPECIAL, 3, "sonic", false)
	var special := (load(SpecialStageConstants.SCENE_PATH) as PackedScene).instantiate() as SpecialStage
	EmeraldTrip.enter_stage(special, VIEW, PackedStringArray())
	special._on_results_score_added(500)
	special._on_results_finished()
	special.free()
	_launch(errors, Section.BONUS, 3, "sonic", false)
	var bonus := (load(BonusTrip.STAGE_SCENE) as PackedScene).instantiate() as BonusStage
	BonusTrip.enter_stage(bonus, VIEW, InputSource.new())
	bonus.finished.emit({})
	bonus.free()
	_expect(errors, "byte a byte", FileAccess.get_file_as_bytes(TEST_SAVE) == before, true)
	SaveStore.active_slot = -1
	_end(st)
	return _result(errors)


func test_publicacion_sin_paso_ni_pestanas() -> Variant:
	var st := _begin()
	var errors: Array = []
	# Lo que quedara elegido en depuración no vale en publicación.
	var debug := _open()
	debug._select_section(Section.SPECIAL)
	debug.free()
	GameProgress.force_debug_build = false
	GameProgress.force_completed_acts = 99
	var scr := _open()
	var requested: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: requested.append(p))
	_expect(errors, "entra en el personaje", int(scr.pick_step), int(CHARACTER))
	_expect(errors, "zonas normales", int(scr.section), int(Section.NORMAL))
	_expect(errors, "todo el catálogo", scr.visible_zone_count(), ActCatalog.ZONES.size())
	_expect(errors, "sin casillas", scr.classic_view().section_slot_rect(0), Rect2())
	scr.handle_input(A97._key(KEY_ESCAPE))
	_expect(errors, "atrás al menú", requested, [MenuRoutes.MAIN_MENU_SCENE] as Array[String])
	scr.free()
	var touch := _open(VIEW, true)
	_expect(errors, "sin pestañas", touch.touch_view().tabs_visible(), false)
	touch.free()
	_end(st)
	return _result(errors)


func test_nada_se_sale_ni_se_pisa() -> Variant:
	var st := _begin()
	var errors: Array = []
	for size: Vector2i in VIEWS:
		var bounds := Rect2(Vector2.ZERO, Vector2(size))
		for section: int in [Section.NORMAL, Section.SPECIAL, Section.BONUS]:
			ActSelectScreen.reset_remembered_selection()
			var scr := _open(size)
			scr._select_section(section)
			for step: int in [SECTION, CHARACTER, ACT]:
				scr.pick_step = step as ActSelectScreen.PickStep
				scr._push_state()
				var err := A97._check_rects(scr.all_visible_rects(), bounds,
						"clásica %s sección %d paso %d" % [size, section, step])
				if err != "":
					errors.append(err)
			scr.free()
			TouchAvailability.reset_runtime_state()
			var touch := _open(size, true)
			touch._select_section(section)
			_check_tabs(errors, touch, bounds, "táctil %s sección %d" % [size, section])
			touch.free()
			TouchAvailability.reset_runtime_state()
	_end(st)
	return _result(errors)


## Las pestañas quedan dentro y no tocan ninguna otra pieza ni el encabezado.
static func _check_tabs(errors: Array, scr: ActSelectScreen, bounds: Rect2, tag: String) -> void:
	var view := scr.touch_view()
	var tabs: Array[Rect2] = []
	for i in ActSelectSections.LABELS.size():
		var plate := view.tab_plate(i)
		var r := Rect2(plate.position, plate.logical_rect().size)
		tabs.append(r)
		for line: Node in plate.get_children():
			if line is UiText and not r.encloses(Rect2(UiText.visible_rect(line).position + plate.position,
					UiText.visible_rect(line).size)):
				errors.append("%s: el rótulo se sale de la pestaña %d" % [tag, i])
	var others := scr.all_visible_rects()
	for r in tabs:
		if not bounds.encloses(r):
			errors.append("%s: pestaña fuera %s" % [tag, r])
		for other in others:
			if not other.is_equal_approx(r) and r.intersects(other):
				errors.append("%s: pestaña %s pisa %s" % [tag, r, other])
