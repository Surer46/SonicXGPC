extends RefCounted
## A291: el último acto terminado se guarda en last_finished y se abre en Act Select.

const TEST_SAVE := "user://test_a291_saves.json"
const DOOMSDAY := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const VIEW := Vector2i(427, 240)
const DemoHelper := preload("res://engine/tests/test_a290_demo.gd")


func test_ultimo_acto_abre_los_tres_y_no_retrocede() -> Variant:
	var previous := _begin()
	var errors: Array = []

	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	SaveStore.start_session(1)
	MenuRoutes.launched_from_save = true
	MenuRoutes.launched_act_scene = DOOMSDAY
	_expect(errors, "actos al empezar", _playable_acts(errors), [])

	# The Doomsday (vuelo).
	var dd := DemoHelper._open(DOOMSDAY)
	var dd_scene: Node = dd["scene"]
	dd_scene.level.victory_finished.emit()
	dd_scene.free()
	_expect(errors, "last_finished tras The Doomsday",
			SaveStore.get_slot(1).get("last_finished", {}), {"zone_id": "the_doomsday", "act_index": 0})
	_expect(errors, "actos tras The Doomsday", _playable_acts(errors), [DOOMSDAY])

	# Final Fall 1.
	MenuRoutes.launched_act_scene = FF1
	DemoHelper._finish_act(FF1)
	_expect(errors, "last_finished tras Final Fall 1",
			SaveStore.get_slot(1).get("last_finished", {}), {"zone_id": "final_fall", "act_index": 0})
	_expect(errors, "actos tras Final Fall 1", _playable_acts(errors), [DOOMSDAY, FF1])

	# Final Fall 2 (último acto portado hoy).
	MenuRoutes.launched_act_scene = FF2
	DemoHelper._finish_act(FF2)
	_expect(errors, "last_finished tras Final Fall 2",
			SaveStore.get_slot(1).get("last_finished", {}), {"zone_id": "final_fall", "act_index": 1})
	_expect(errors, "game_complete no se guarda", SaveStore.get_slot(1).has("game_complete"), false)
	_expect(errors, "partida incompleta tras Final Fall 2", SaveStore.is_complete(SaveStore.get_slot(1)), false)
	_expect(errors, "actos tras Final Fall 2", _playable_acts(errors), [DOOMSDAY, FF1, FF2])

	# Rejugar The Doomsday no baja last_finished ni cierra Final Fall 2.
	MenuRoutes.launched_from_save = true
	MenuRoutes.launched_act_scene = DOOMSDAY
	dd = DemoHelper._open(DOOMSDAY)
	dd_scene = dd["scene"]
	dd_scene.level.victory_finished.emit()
	dd_scene.free()
	_expect(errors, "last_finished tras rejugar The Doomsday",
			SaveStore.get_slot(1).get("last_finished", {}), {"zone_id": "final_fall", "act_index": 1})
	_expect(errors, "actos tras rejugar The Doomsday", _playable_acts(errors), [DOOMSDAY, FF1, FF2])

	# Guardar y volver a cargar conserva last_finished y los tres actos.
	_expect(errors, "reload valido", SaveStore.load_saves(), true)
	_expect(errors, "last_finished tras recargar",
			SaveStore.get_slot(1).get("last_finished", {}), {"zone_id": "final_fall", "act_index": 1})
	_expect(errors, "completed_acts tras recargar", SaveStore.completed_acts(), 3)
	_expect(errors, "actos tras recargar", _playable_acts(errors), [DOOMSDAY, FF1, FF2])

	_end(previous)
	return _result(errors)


func test_partida_antigua_y_basura_en_last_finished() -> Variant:
	var previous := _begin()
	var errors: Array = []

	var slots: Array = [
		{
			"occupied": true,
			"character_id": CharacterCatalog.ID_SONIC,
			"zone_id": "final_fall",
			"act_index": 0,
			"max_zone_index": 1,
		},
		{"occupied": true, "character_id": CharacterCatalog.ID_SONIC, "zone_id": "the_doomsday", "act_index": 0, "last_finished": null},
		{"occupied": true, "character_id": CharacterCatalog.ID_SONIC, "zone_id": "the_doomsday", "act_index": 0, "last_finished": 42},
		{"occupied": true, "character_id": CharacterCatalog.ID_SONIC, "zone_id": "the_doomsday", "act_index": 0, "last_finished": "final_fall"},
		{"occupied": true, "character_id": CharacterCatalog.ID_SONIC, "zone_id": "the_doomsday", "act_index": 0, "last_finished": ["final_fall", 1]},
		{"occupied": true, "character_id": CharacterCatalog.ID_SONIC, "zone_id": "the_doomsday", "act_index": 0, "last_finished": {"zone_id": "no_existe", "act_index": 0}},
		{"occupied": true, "character_id": CharacterCatalog.ID_SONIC, "zone_id": "the_doomsday", "act_index": 0, "last_finished": {"zone_id": "final_fall", "act_index": -1}},
		{"occupied": true, "character_id": CharacterCatalog.ID_SONIC, "zone_id": "the_doomsday", "act_index": 0, "last_finished": {"zone_id": "final_fall", "act_index": 99}},
	]
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	if f == null:
		_end(previous)
		return "no se pudo escribir %s" % TEST_SAVE
	f.store_string(JSON.stringify({"schema_version": SaveStore.SCHEMA_VERSION, "last_slot": 1, "slots": slots}))
	f.close()

	_expect(errors, "load_saves antiguo", SaveStore.load_saves(), true)
	for i in range(1, SaveStore.SLOT_COUNT + 1):
		_expect(errors, "last_finished saneado ranura %d" % i, SaveStore.get_slot(i).get("last_finished", "ERR"), {})
	# La ranura 1 sigue usando el cálculo previo (Final Fall 1 alcanzado = 1 acto).
	_expect(errors, "completed_acts ranura antigua", SaveStore.completed_acts(), 1)

	# update_progress ignora valores inválidos en last_finished.
	SaveStore.start_session(1)
	SaveStore.update_progress({"last_finished": {"zone_id": "final_fall", "act_index": true}})
	_expect(errors, "last_finished ignora bool", SaveStore.get_slot(1).get("last_finished", "ERR"), {})

	_end(previous)
	return _result(errors)


func test_no_save_no_escribe_en_disco() -> Variant:
	var previous := _begin()
	var errors: Array = []

	SaveStore.new_game(SaveStore.NO_SAVE, CharacterCatalog.ID_SONIC)
	SaveStore.start_session(SaveStore.NO_SAVE)
	MenuRoutes.launched_from_save = true
	MenuRoutes.launched_act_scene = FF2
	DemoHelper._finish_act(FF2)

	_expect(errors, "NO SAVE guarda en memoria",
			SaveStore.get_slot(SaveStore.NO_SAVE).get("last_finished", {}), {"zone_id": "final_fall", "act_index": 1})
	_expect(errors, "NO SAVE no crea archivo", FileAccess.file_exists(TEST_SAVE), false)
	_expect(errors, "NO SAVE no crea .tmp", FileAccess.file_exists(TEST_SAVE + ".tmp"), false)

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


static func _playable_acts(errors: Array) -> Array:
	return DemoHelper._playable_acts(errors)


static func _expect(errors: Array, what: String, got: Variant, wanted: Variant) -> void:
	if typeof(got) != typeof(wanted) or got != wanted:
		errors.append("%s: %s, se esperaba %s" % [what, got, wanted])


static func _result(errors: Array) -> Variant:
	if errors.is_empty():
		return true
	return "; ".join(errors)
