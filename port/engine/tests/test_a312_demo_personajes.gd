extends RefCounted
## A312: la demo publicada con Tails y Knuckles. Recorrido como en publicación
## (partida nueva, Final Fall 1 y 2, desbloqueo en Act Select, continuar). El
## anillo, la fase y la vuelta están en levels/emerald_stages/tests/test_a311.

const Demo := preload("res://engine/tests/test_a290_demo.gd")
const DOOMSDAY := Demo.DOOMSDAY
const FF1 := Demo.FF1
const FF2 := Demo.FF2
const PP1 := Demo.PP1
const PP2 := Demo.PP2


func test_tails_recorre_la_demo() -> Variant:
	return _route(CharacterCatalog.ID_TAILS, [MenuRoutes.FLIGHT_CUTSCENE_SCENE])


func test_knuckles_recorre_la_demo() -> Variant:
	return _route(CharacterCatalog.ID_KNUCKLES,
			[MenuRoutes.FLIGHT_CUTSCENE_SCENE, KnucklesCutscene.SCENE_PATH])


static func _route(character: String, opening_cutscenes: Array[String]) -> Variant:
	var previous := Demo._begin()
	var errors: Array = []

	var first_scene := opening_cutscenes[0] if not opening_cutscenes.is_empty() else FF1
	Demo._expect(errors, "partida nueva", _new_game(character), first_scene)
	# Empezar más adelante que Sonic no es haber terminado nada.
	Demo._expect(errors, "actos terminados al empezar", SaveStore.completed_acts(), 0)
	Demo._expect(errors, "actos abiertos al empezar", _playable(character), [])
	var menu := Demo._main_menu()
	Demo._expect(errors, "Act Select al empezar",
			menu.is_row_locked(MainMenuScreen.ROW_ID_ACT_SELECT), true)
	menu.free()
	for i in opening_cutscenes.size():
		var next_wanted := opening_cutscenes[i + 1] if i + 1 < opening_cutscenes.size() else FF1
		Demo._expect(errors, "tras " + opening_cutscenes[i].get_file(),
				Demo._skip_cutscene(opening_cutscenes[i]), next_wanted)

	Demo._expect(errors, "tras Final Fall 1", Demo._finish_act(FF1), FF2)
	Demo._expect(errors, "abiertos tras Final Fall 1", _playable(character), [FF1])
	# A361: Data Select vuelve a empezar la zona; CONTINUE retoma el Acto 2.
	Demo._expect(errors, "CONTINUE en el Acto 2", _continue(), FF2)
	Demo._expect(errors, "tras Final Fall 2", Demo._finish_act(FF2), AngelIslandDestruction.SCENE_PATH)
	Demo._expect(errors, "tras la cinemática de Angel Island",
			Demo._skip_cutscene(AngelIslandDestruction.SCENE_PATH), PP1)
	Demo._expect(errors, "tras Peak Panic 1", Demo._finish_act(PP1), PP2)
	Demo._expect(errors, "tras Peak Panic 2", Demo._finish_act(PP2), MenuRoutes.DATA_SELECT_SCENE)
	Demo._expect(errors, "abiertos al acabar", _playable(character), [FF1, FF2, PP1, PP2])
	Demo._expect(errors, "Data Select tras acabar", Demo._start_slot_one(), PP1)
	Demo._expect(errors, "personaje guardado", SaveStore.get_slot(1)["character_id"], character)

	Demo._end(previous)
	return Demo._result(errors)


## CONTINUE del menú principal; devuelve la escena que pide.
static func _continue() -> String:
	var menu := Demo._main_menu()
	var targets: Array = []
	menu.scene_requested.connect(func(target: String) -> void: targets.append(target))
	menu._activate_continue(false)
	menu.free()
	return str(targets[0]) if targets.size() == 1 else str(targets)


## Partida nueva en la ranura 1 eligiendo al personaje en Data Select.
static func _new_game(character: String) -> String:
	var screen := Demo._data_select()
	var targets: Array = []
	screen.scene_requested.connect(func(target: String) -> void: targets.append(target))
	screen.selected_column = 1
	for i in CharacterCatalog.CHARACTERS.size():
		if str(screen.selected_character_for_column(1)["id"]) == character:
			break
		screen._change_vertical(1)
	screen._activate_selected(false)
	screen._answer(0, false)
	for i in DataSelectScreen.FADE_OUT_TICKS:
		screen.step()
	screen.free()
	return str(targets[0]) if targets.size() == 1 else str(targets)


## Actos que Act Select deja lanzar con ese personaje.
static func _playable(character: String) -> Array:
	var out: Array = []
	for zone in ActCatalog.visible_zones(ActCatalog.ZONES, true, character):
		for act: Dictionary in zone["actos"]:
			if bool(act["jugable"]):
				out.append(str(act["escena"]))
	return out
