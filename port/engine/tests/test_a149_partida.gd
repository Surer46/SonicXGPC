extends RefCounted
## Pruebas de A149: LevelSession encadena actos y guarda el progreso.

const TEST_SAVE := "user://test_a149_saves.json"
const DOOMSDAY := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const PP1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const VIEW := Vector2i(427, 240)
const MAX_TALLY_TICKS := 3000


static func _remove_temp() -> void:
	for path in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func _begin() -> String:
	var previous := SaveStore.save_path
	SaveStore.save_path = TEST_SAVE
	_remove_temp()
	SaveStore.load_saves()
	MenuRoutes.reset_character_session()
	return previous


static func _end(previous: String) -> void:
	_remove_temp()
	SaveStore.save_path = previous
	SaveStore.load_saves()
	MenuRoutes.reset_character_session()


static func _result(errors: Array) -> Variant:
	if errors.is_empty():
		return true
	return "; ".join(errors)


static func _expect(errors: Array, what: String, got: Variant, wanted: Variant) -> void:
	if got != wanted:
		errors.append("%s: %s, se esperaba %s" % [what, got, wanted])


static func _file_text() -> String:
	if not FileAccess.file_exists(TEST_SAVE):
		return ""
	return FileAccess.get_file_as_string(TEST_SAVE)


## Lo que queda en disco para la ranura, releído desde cero.
static func _stored(slot: int) -> Dictionary:
	var data: Variant = JSON.parse_string(_file_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data["slots"][slot - 1]


## Escena de nivel armada sin dibujo, con su sesión y las salidas anotadas.
static func _open(path: String) -> Dictionary:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(VIEW, false, InputSource.new())
	var session := LevelSession.attach(scene)
	session.auto_change_scene = false
	var requests: Array = []
	session.scene_requested.connect(func(target: String) -> void: requests.append(target))
	return {"scene": scene, "session": session, "requests": requests}


static func _close(opened: Dictionary) -> void:
	(opened["scene"] as Node).free()


static func _finish_act(opened: Dictionary) -> void:
	var end: ActEnd = opened["scene"].level.act_end
	end.act_finished.emit(end.next_frame)
	for i in LevelSession.FADE_OUT_TICKS:
		opened["session"].step()


func test_partida_nueva_hasta_el_ultimo_acto() -> Variant:
	var previous := _begin()
	var errors: Array = []
	SaveStore.new_game(2, CharacterCatalog.ID_SONIC)
	MenuRoutes.register_act_launch(SaveStore.start_scene(2), CharacterCatalog.ID_SONIC)

	var opened := _open(DOOMSDAY)
	_expect(errors, "zona al entrar", _stored(2).get("zone_id"), "the_doomsday")
	var flight_player: FlightPlayer = opened["scene"].player
	flight_player.score = 700
	flight_player.lives = 5
	opened["scene"].level.victory_finished.emit()
	_expect(errors, "zona tras The Doomsday", _stored(2).get("zone_id"), "final_fall")
	_expect(errors, "acto tras The Doomsday", int(_stored(2).get("act_index", -1)), 0)
	_expect(errors, "puntos tras The Doomsday", int(_stored(2).get("score", -1)), 700)
	_close(opened)

	opened = _open(FF1)
	var player: Player = opened["scene"].player
	_expect(errors, "vidas al entrar en el Acto 1", player.lives, 5)
	_expect(errors, "puntos al entrar en el Acto 1", player.score, 700)
	# Cuenta de bonos real, de principio a fin.
	var level: Level = opened["scene"].level
	level.act_end.finished = 1
	var before := _file_text()
	var written_in_play := false
	var requests: Array = opened["requests"]
	for i in MAX_TALLY_TICKS:
		if not requests.is_empty():
			break
		level.tick()
		opened["session"].step()
		if requests.is_empty() and _file_text() != before:
			written_in_play = true
	_expect(errors, "se guardó antes de acabar el fundido", written_in_play, false)
	_expect(errors, "salida del Acto 1", requests, [FF2])
	_expect(errors, "fundido del Acto 1", opened["session"].fade_rect() != null \
			and is_equal_approx(opened["session"].fade_rect().color.a, 1.0), true)
	_expect(errors, "acto guardado tras el Acto 1", int(_stored(2).get("act_index", -1)), 1)
	_expect(errors, "puntos guardados tras el Acto 1", int(_stored(2).get("score", -1)), player.score)
	var score := player.score
	_close(opened)

	opened = _open(FF2)
	player = opened["scene"].player
	_expect(errors, "puntos al entrar en el Acto 2", player.score, score)
	player.lives = 4
	player.score = score + 100
	_finish_act(opened)
	_expect(errors, "salida del último acto", opened["requests"], [AngelIslandDestruction.SCENE_PATH])
	_expect(errors, "destino tras cinemática", MenuRoutes.consume_cutscene_return(), PP1)
	_expect(errors, "zona final", _stored(2).get("zone_id"), "peak_panic")
	_expect(errors, "acto final", int(_stored(2).get("act_index", -1)), 0)
	_expect(errors, "vidas finales", int(_stored(2).get("lives", -1)), 4)
	_expect(errors, "puntos finales", int(_stored(2).get("score", -1)), score + 100)
	_expect(errors, "game_complete no se guarda", _stored(2).has("game_complete"), false)
	_close(opened)
	_end(previous)
	return _result(errors)


func test_retomar_en_final_fall_2() -> Variant:
	var previous := _begin()
	var errors: Array = []
	SaveStore.new_game(3, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 1, "lives": 7,
			"score": 4200, "emeralds": [true, false, true, false, false, false, false]})
	# Como CONTINUE: se relee el archivo y se entra en la última ranura.
	SaveStore.load_saves()
	SaveStore.start_session(SaveStore.last_slot)
	var target := SaveStore.start_scene(SaveStore.active_slot)
	_expect(errors, "escena de CONTINUE", target, FF2)
	MenuRoutes.register_act_launch(target, CharacterCatalog.ID_SONIC)
	var opened := _open(FF2)
	var player: Player = opened["scene"].player
	_expect(errors, "vidas", player.lives, 7)
	_expect(errors, "puntos", player.score, 4200)
	_expect(errors, "esmeraldas", opened["scene"].level.save_state.emeralds, 2)
	_close(opened)
	_end(previous)
	return _result(errors)


func test_no_save_no_escribe_y_encadena() -> Variant:
	var previous := _begin()
	var errors: Array = []
	SaveStore.new_game(SaveStore.NO_SAVE, CharacterCatalog.ID_SONIC)
	MenuRoutes.register_act_launch(FF1, CharacterCatalog.ID_SONIC)
	var opened := _open(FF1)
	opened["scene"].player.score = 900
	_finish_act(opened)
	_expect(errors, "salida", opened["requests"], [FF2])
	_close(opened)
	opened = _open(FF2)
	_expect(errors, "puntos en el Acto 2", opened["scene"].player.score, 900)
	_finish_act(opened)
	_expect(errors, "salida del último acto", opened["requests"], [AngelIslandDestruction.SCENE_PATH])
	_expect(errors, "destino tras cinemática (no save)", MenuRoutes.consume_cutscene_return(), PP1)
	_expect(errors, "archivo creado", FileAccess.file_exists(TEST_SAVE), false)
	_close(opened)
	_end(previous)
	return _result(errors)


func test_act_select_no_toca_las_partidas() -> Variant:
	var previous := _begin()
	var errors: Array = []
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	# Partida jugada y luego un acto abierto desde Act Select.
	MenuRoutes.register_act_launch(DOOMSDAY, CharacterCatalog.ID_SONIC)
	MenuRoutes.register_act_launch(FF1, CharacterCatalog.ID_SONIC)
	var before := _file_text()
	var opened := _open(FF1)
	_finish_act(opened)
	_expect(errors, "salida", opened["requests"], [FF2])
	_close(opened)
	opened = _open(FF2)
	_finish_act(opened)
	_expect(errors, "salida del último acto", opened["requests"], [AngelIslandDestruction.SCENE_PATH])
	_expect(errors, "destino tras cinemática (act select)", MenuRoutes.consume_cutscene_return(), PP1)
	_expect(errors, "archivo", _file_text(), before)
	_close(opened)
	_end(previous)
	return _result(errors)


func test_sin_vidas_vuelve_al_origen_y_conserva_la_partida() -> Variant:
	var previous := _begin()
	var errors: Array = []
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	MenuRoutes.register_act_launch(FF1, CharacterCatalog.ID_SONIC)
	var opened := _open(FF1)
	var before := _file_text()
	var player: Player = opened["scene"].player
	PlayerHealth.consume_life(player)
	for i in LevelSession.GAME_OVER_WAIT_TICKS:
		opened["session"].step()
	_expect(errors, "con vidas no sale", opened["requests"], [])
	player.lives = 1
	PlayerHealth.consume_life(player)
	for i in LevelSession.GAME_OVER_WAIT_TICKS + LevelSession.FADE_OUT_TICKS:
		opened["session"].step()
	_expect(errors, "salida", opened["requests"], [MenuRoutes.DATA_SELECT_SCENE])
	_expect(errors, "archivo", _file_text(), before)
	_close(opened)
	_end(previous)
	return _result(errors)


func test_archivo_danado() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string("{ esto no es JSON")
	file.close()
	_expect(errors, "load_saves", SaveStore.load_saves(), false)
	_expect(errors, "CONTINUE", SaveStore.start_session(SaveStore.last_slot), false)
	MenuRoutes.register_act_launch(FF1, CharacterCatalog.ID_SONIC)
	var opened := _open(FF1)
	_finish_act(opened)
	_expect(errors, "salida", opened["requests"], [FF2])
	_expect(errors, "archivo intacto", _file_text(), "{ esto no es JSON")
	_close(opened)
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	_expect(errors, "partida nueva sobre el dañado", _stored(1).get("occupied"), true)
	_end(previous)
	return _result(errors)


## Las tres escenas jugadas solas montan la sesión.
func test_las_escenas_montan_la_sesion() -> Variant:
	var previous := _begin()
	var errors: Array = []
	for path in [DOOMSDAY, FF1, FF2]:
		var scene: Node2D = (load(path) as PackedScene).instantiate()
		scene._ready()
		_expect(errors, "sesión en %s" % path, scene.has_node(LevelSession.NODE_NAME), true)
		scene.free()
	_end(previous)
	return _result(errors)
