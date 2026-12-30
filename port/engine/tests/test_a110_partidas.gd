extends RefCounted
## Pruebas de A110: almacén de partidas (SaveStore) y su enlace con GameProgress.

const TEST_SAVE := "user://test_a110_saves.json"


static func _remove_temp() -> void:
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(TEST_SAVE)
	var tmp := TEST_SAVE + ".tmp"
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)


static func _begin() -> Dictionary:
	var prev := SaveStore.save_path
	SaveStore.save_path = TEST_SAVE
	_remove_temp()
	GameProgress.reset_overrides()
	return {"save_path": prev}


static func _end(state: Dictionary) -> void:
	_remove_temp()
	SaveStore.save_path = str(state["save_path"])
	SaveStore.load_saves()
	GameProgress.reset_overrides()


static func _write_text(text: String) -> void:
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


static func _read_text() -> String:
	var f := FileAccess.open(TEST_SAVE, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_as_text()
	f.close()
	return text


static func _result(errors: Array) -> Variant:
	if errors.is_empty():
		return true
	return "; ".join(errors)


func test_ida_y_vuelta_de_las_8_ranuras() -> Variant:
	var state := _begin()
	var errors: Array = []
	var zone_count := ActCatalog.ZONES.size()
	var expected: Array = []
	SaveStore.load_saves()

	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		if not SaveStore.new_game(slot, CharacterCatalog.ID_SONIC):
			errors.append("new_game(%d) devolvio false" % slot)
			continue
		var zone_index := (slot - 1) % zone_count
		var zone_id := str((ActCatalog.ZONES[zone_index] as Dictionary)["id"])
		var acts: Array = (ActCatalog.ZONES[zone_index] as Dictionary)["actos"]
		var act_index := (slot - 1) % acts.size()
		var emeralds: Array = []
		for e in SaveStore.EMERALD_COUNT:
			emeralds.append(((e + slot) % 2) == 0)
		var rings := {"acto_%d" % slot: [slot - 1, slot]}
		var info := {
			"zone_id": zone_id,
			"act_index": act_index,
			"lives": slot + 1,
			"score": slot * 1000,
			"emeralds": emeralds,
			"special_rings_used": rings,
		}
		if slot == SaveStore.SLOT_COUNT:
			info["last_finished"] = {"zone_id": "peak_panic", "act_index": 1}
		if not SaveStore.update_progress(info):
			errors.append("update_progress(%d) devolvio false" % slot)
		var expected_max := maxi(0, zone_index)
		info["max_zone_index"] = expected_max
		expected.append(info)

	if SaveStore.last_slot != 8:
		errors.append("last_slot antes de recargar: %d" % SaveStore.last_slot)
	if not SaveStore.load_saves():
		errors.append("load_saves no reconocio el archivo guardado")
	if SaveStore.last_slot != 8:
		errors.append("last_slot tras recargar: %d" % SaveStore.last_slot)

	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		var info: Dictionary = expected[slot - 1]
		var got := SaveStore.get_slot(slot)
		if not bool(got.get("occupied", false)):
			errors.append("ranura %d no ocupada tras recargar" % slot)
		if str(got.get("character_id", "")) != CharacterCatalog.ID_SONIC:
			errors.append("ranura %d personaje %s" % [slot, str(got.get("character_id", ""))])
		if str(got.get("zone_id", "")) != str(info["zone_id"]):
			errors.append("ranura %d zona %s != %s" % [slot, str(got.get("zone_id", "")), str(info["zone_id"])])
		if int(got.get("act_index", -1)) != int(info["act_index"]):
			errors.append("ranura %d acto %d != %d" % [slot, int(got.get("act_index", -1)), int(info["act_index"])])
		if int(got.get("max_zone_index", -1)) != int(info["max_zone_index"]):
			errors.append("ranura %d max_zone %d != %d" % [slot, int(got.get("max_zone_index", -1)), int(info["max_zone_index"])])
		if int(got.get("lives", -1)) != int(info["lives"]):
			errors.append("ranura %d vidas %d != %d" % [slot, int(got.get("lives", -1)), int(info["lives"])])
		if int(got.get("score", -1)) != int(info["score"]):
			errors.append("ranura %d score %d != %d" % [slot, int(got.get("score", -1)), int(info["score"])])
		if got.get("emeralds") != info["emeralds"]:
			errors.append("ranura %d esmeraldas %s != %s" % [slot, str(got.get("emeralds")), str(info["emeralds"])])
		if got.get("special_rings_used") != info["special_rings_used"]:
			errors.append("ranura %d anillos %s != %s" % [slot, str(got.get("special_rings_used")), str(info["special_rings_used"])])
		if SaveStore.is_complete(got) != (slot == SaveStore.SLOT_COUNT):
			errors.append("ranura %d is_complete incorrecto" % slot)

	var copy := SaveStore.get_slot(1)
	var original := SaveStore.get_slot(1)
	copy["lives"] = 999
	(copy["emeralds"] as Array)[0] = not bool((original["emeralds"] as Array)[0])
	(copy["special_rings_used"] as Dictionary)["acto_1"] = [77]
	var again := SaveStore.get_slot(1)
	if int(again["lives"]) != int(original["lives"]):
		errors.append("get_slot devolvio referencia interna (lives)")
	if again["emeralds"] != original["emeralds"]:
		errors.append("get_slot devolvio referencia interna (emeralds)")
	if again["special_rings_used"] != original["special_rings_used"]:
		errors.append("get_slot devolvio referencia interna (special_rings_used)")

	_end(state)
	return _result(errors)


func test_archivo_ausente_corrupto_o_incompleto() -> Variant:
	var state := _begin()
	var errors: Array = []

	# Archivo ausente: todo por defecto, sin fallar.
	if SaveStore.load_saves():
		errors.append("load_saves devolvio true sin archivo")
	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		var got := SaveStore.get_slot(slot)
		if bool(got.get("occupied", false)):
			errors.append("ranura %d ocupada sin archivo" % slot)
		if int(got.get("lives", -1)) != SaveStore.DEFAULT_LIVES:
			errors.append("ranura %d vidas por defecto %d" % [slot, int(got.get("lives", -1))])
		if (got.get("emeralds", []) as Array).size() != SaveStore.EMERALD_COUNT:
			errors.append("ranura %d emeralds sin tamano 7" % slot)
		if not (got.get("special_rings_used", {}) as Dictionary).is_empty():
			errors.append("ranura %d special_rings_used no vacio" % slot)
		if SaveStore.is_complete(got):
			errors.append("ranura %d is_complete por defecto" % slot)

	# Archivo corrupto: valores por defecto y sin fallar.
	_write_text("{esto no es json")
	if SaveStore.load_saves():
		errors.append("load_saves devolvio true con archivo corrupto")
	if SaveStore.has_save():
		errors.append("has_save true con archivo corrupto")
	if bool(SaveStore.get_slot(1).get("occupied", false)):
		errors.append("ranura 1 ocupada con archivo corrupto")

	# Faltan ranuras y claves: se completan con valores por defecto.
	var partial := {
		"schema_version": SaveStore.SCHEMA_VERSION,
		"last_slot": 4,
		"slots": [
			{
				"occupied": true,
				"character_id": CharacterCatalog.ID_SONIC,
				"zone_id": "final_fall",
				"act_index": 1,
			},
		],
	}
	_write_text(JSON.stringify(partial))
	if not SaveStore.load_saves():
		errors.append("load_saves no acepto archivo con claves y ranuras de menos")
	if SaveStore.last_slot != 4:
		errors.append("last_slot parcial %d != 4" % SaveStore.last_slot)
	var s1 := SaveStore.get_slot(1)
	if not bool(s1.get("occupied", false)):
		errors.append("ranura 1 parcial no ocupada")
	if int(s1.get("lives", -1)) != SaveStore.DEFAULT_LIVES:
		errors.append("ranura 1 parcial vidas %d" % int(s1.get("lives", -1)))
	if int(s1.get("score", -1)) != 0:
		errors.append("ranura 1 parcial score %d" % int(s1.get("score", -1)))
	if (s1.get("emeralds", []) as Array) != [false, false, false, false, false, false, false]:
		errors.append("ranura 1 parcial emeralds %s" % str(s1.get("emeralds")))
	if not (s1.get("special_rings_used", {}) as Dictionary).is_empty():
		errors.append("ranura 1 parcial special_rings_used no vacio")
	if SaveStore.is_complete(s1):
		errors.append("ranura 1 parcial is_complete true")
	for slot in range(2, SaveStore.SLOT_COUNT + 1):
		if bool(SaveStore.get_slot(slot).get("occupied", false)):
			errors.append("ranura %d inexistente quedo ocupada" % slot)

	_end(state)
	return _result(errors)


func test_new_game_rechaza_personajes_no_listos() -> Variant:
	var state := _begin()
	# En publicación; los tres del catálogo real están listos (A312), así que los
	# no listos salen de una copia.
	GameProgress.force_debug_build = false
	var errors: Array = []
	SaveStore.load_saves()
	var locked: Array = CharacterCatalog.CHARACTERS.duplicate(true)
	locked[1]["listo"] = false
	locked[2]["listo"] = false

	for bad_id in [CharacterCatalog.ID_TAILS, CharacterCatalog.ID_KNUCKLES, "desconocido", ""]:
		if SaveStore.new_game(1, bad_id, locked):
			errors.append("new_game acepto personaje no listo '%s'" % bad_id)
	if SaveStore.new_game(0, CharacterCatalog.ID_TAILS, locked):
		errors.append("new_game NO SAVE acepto Tails")
	if SaveStore.new_game(9, CharacterCatalog.ID_SONIC):
		errors.append("new_game acepto ranura 9")
	if SaveStore.new_game(-1, CharacterCatalog.ID_SONIC):
		errors.append("new_game acepto ranura -1")
	if SaveStore.has_save():
		errors.append("has_save true tras rechazos")
	if not SaveStore.new_game(1, CharacterCatalog.ID_SONIC):
		errors.append("new_game rechazo a Sonic")
	var slot := SaveStore.get_slot(1)
	if not bool(slot.get("occupied", false)):
		errors.append("ranura nueva no ocupada")
	if str(slot.get("character_id", "")) != CharacterCatalog.ID_SONIC:
		errors.append("personaje nueva partida %s" % str(slot.get("character_id", "")))
	if str(slot.get("zone_id", "")) != "the_doomsday":
		errors.append("zona nueva partida %s" % str(slot.get("zone_id", "")))
	if int(slot.get("act_index", -1)) != 0:
		errors.append("act_index nueva partida %d" % int(slot.get("act_index", -1)))
	if int(slot.get("max_zone_index", -1)) != 0:
		errors.append("max_zone_index nueva partida %d" % int(slot.get("max_zone_index", -1)))
	if int(slot.get("lives", -1)) != 3:
		errors.append("vidas nueva partida %d" % int(slot.get("lives", -1)))
	if int(slot.get("score", -1)) != 0:
		errors.append("score nueva partida %d" % int(slot.get("score", -1)))
	if SaveStore.is_complete(slot):
		errors.append("is_complete nueva partida true")
	var doomsday_scene := str(((ActCatalog.ZONES[0] as Dictionary)["actos"] as Array)[0]["escena"])
	if SaveStore.start_scene(1) != doomsday_scene:
		errors.append("escena de inicio %s != %s" % [SaveStore.start_scene(1), doomsday_scene])
	if SaveStore.start_scene(1) != "res://levels/the_doomsday/flight/the_doomsday.tscn":
		errors.append("escena de inicio no es The Doomsday: %s" % SaveStore.start_scene(1))

	_end(state)
	return _result(errors)


func test_delete_limpia_todo() -> Variant:
	var state := _begin()
	var errors: Array = []
	SaveStore.load_saves()
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	SaveStore.new_game(2, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({
		"zone_id": "peak_panic",
		"act_index": 1,
		"lives": 9,
		"score": 5555,
		"emeralds": [true, true, true, true, true, true, true],
		"special_rings_used": {"final_fall_1": [0, 2], "peak_panic_2": [1]},
		"last_finished": {"zone_id": "peak_panic", "act_index": 1},
	})
	SaveStore.start_session(2)
	if not SaveStore.delete(2):
		errors.append("delete(2) devolvio false")
	var slot := SaveStore.get_slot(2)
	if bool(slot.get("occupied", true)):
		errors.append("delete no desocupa la ranura")
	if str(slot.get("character_id", "x")) != "":
		errors.append("delete dejo character_id %s" % str(slot.get("character_id", "")))
	if str(slot.get("zone_id", "x")) != "":
		errors.append("delete dejo zone_id %s" % str(slot.get("zone_id", "")))
	if int(slot.get("act_index", -1)) != 0 or int(slot.get("max_zone_index", -1)) != 0:
		errors.append("delete dejo indices de zona/acto")
	if int(slot.get("lives", -1)) != SaveStore.DEFAULT_LIVES:
		errors.append("delete dejo vidas %d" % int(slot.get("lives", -1)))
	if int(slot.get("score", -1)) != 0:
		errors.append("delete dejo score %d" % int(slot.get("score", -1)))
	if (slot.get("emeralds", []) as Array) != [false, false, false, false, false, false, false]:
		errors.append("delete dejo esmeraldas %s" % str(slot.get("emeralds")))
	if not (slot.get("special_rings_used", {}) as Dictionary).is_empty():
		errors.append("delete dejo special_rings_used %s" % str(slot.get("special_rings_used")))
	if SaveStore.is_complete(slot):
		errors.append("delete dejo is_complete true")
	if SaveStore.active_slot != SaveStore.NO_SAVE:
		errors.append("delete no paso sesion activa a NO SAVE")
	if not bool(SaveStore.get_slot(1).get("occupied", false)):
		errors.append("delete borro otra ranura")
	if SaveStore.delete(0) or SaveStore.delete(9):
		errors.append("delete acepto ranura invalida")
	# Persistido en disco.
	SaveStore.load_saves()
	var reloaded := SaveStore.get_slot(2)
	if bool(reloaded.get("occupied", true)) or SaveStore.is_complete(reloaded):
		errors.append("la ranura borrada resucito tras recargar")
	if not (reloaded.get("special_rings_used", {}) as Dictionary).is_empty():
		errors.append("special_rings_used resucito tras recargar")
	if not bool(SaveStore.get_slot(1).get("occupied", false)):
		errors.append("la ranura 1 se perdio al recargar")

	_end(state)
	return _result(errors)


func test_no_save_no_escribe_en_disco() -> Variant:
	var state := _begin()
	var errors: Array = []
	SaveStore.load_saves()

	if not SaveStore.new_game(0, CharacterCatalog.ID_SONIC):
		errors.append("new_game NO SAVE devolvio false")
	if SaveStore.active_slot != SaveStore.NO_SAVE:
		errors.append("sesion NO SAVE no quedo en 0")
	if FileAccess.file_exists(TEST_SAVE):
		errors.append("NO SAVE creo el archivo")
	if SaveStore.start_scene(0) != "res://levels/the_doomsday/flight/the_doomsday.tscn":
		errors.append("escena NO SAVE Sonic %s" % SaveStore.start_scene(0))
	var info := {
		"zone_id": "peak_panic",
		"act_index": 1,
		"lives": 7,
		"score": 4321,
		"emeralds": [true, false, true, false, true, false, true],
		"special_rings_used": {"peak_panic_1": [0]},
		"last_finished": {"zone_id": "peak_panic", "act_index": 1},
	}
	if not SaveStore.update_progress(info):
		errors.append("update_progress NO SAVE devolvio false")
	if FileAccess.file_exists(TEST_SAVE):
		errors.append("NO SAVE escribio el archivo al progresar")
	var session := SaveStore.get_slot(SaveStore.NO_SAVE)
	if str(session.get("zone_id", "")) != "peak_panic" or int(session.get("lives", -1)) != 7:
		errors.append("NO SAVE no conservo el progreso en memoria")
	if not (session.get("special_rings_used", {}) as Dictionary).has("peak_panic_1"):
		errors.append("NO SAVE no conservo anillos en memoria")

	# Con una partida en disco, NO SAVE no altera el archivo ni las ranuras.
	if not SaveStore.new_game(1, CharacterCatalog.ID_SONIC):
		errors.append("no se pudo crear ranura 1")
	var before := _read_text()
	if not SaveStore.new_game(0, CharacterCatalog.ID_SONIC):
		errors.append("new_game NO SAVE con archivo devolvio false")
	SaveStore.update_progress({"zone_id": "golden_gate", "act_index": 1, "lives": 1, "last_finished": {"zone_id": "peak_panic", "act_index": 1}})
	var after := _read_text()
	if after != before:
		errors.append("NO SAVE modifico el archivo existente")
	var slot1 := SaveStore.get_slot(1)
	if str(slot1.get("zone_id", "")) != "the_doomsday" or int(slot1.get("lives", -1)) != 3:
		errors.append("NO SAVE modifico la ranura 1")

	_end(state)
	return _result(errors)


func test_max_zone_index_no_retrocede() -> Variant:
	var state := _begin()
	var errors: Array = []
	SaveStore.load_saves()
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	var zone_final := ActCatalog.ZONES[1] as Dictionary
	var zone_peak := ActCatalog.ZONES[2] as Dictionary
	SaveStore.update_progress({"zone_id": str(zone_final["id"]), "act_index": 0, "lives": 4})
	if int(SaveStore.get_slot(1).get("max_zone_index", -1)) != 1:
		errors.append("max_zone_index no avanzo a 1")
	SaveStore.update_progress({"zone_id": "the_doomsday", "act_index": 0, "lives": 6})
	var s := SaveStore.get_slot(1)
	if int(s.get("max_zone_index", -1)) != 1:
		errors.append("max_zone_index retrocedio a %d" % int(s.get("max_zone_index", -1)))
	if str(s.get("zone_id", "")) != "the_doomsday":
		errors.append("zone_id no se actualizo a the_doomsday")
	if int(s.get("lives", -1)) != 6:
		errors.append("lives no se actualizo")
	SaveStore.update_progress({"zone_id": str(zone_peak["id"]), "act_index": 1, "lives": 5})
	s = SaveStore.get_slot(1)
	if int(s.get("max_zone_index", -1)) != 2:
		errors.append("max_zone_index no avanzo a 2: %d" % int(s.get("max_zone_index", -1)))
	if int(s.get("act_index", -1)) != 1:
		errors.append("act_index no avanzo a 1")
	SaveStore.load_saves()
	s = SaveStore.get_slot(1)
	if int(s.get("max_zone_index", -1)) != 2 or int(s.get("act_index", -1)) != 1:
		errors.append("progreso no persistido: max=%d act=%d" % [int(s.get("max_zone_index", -1)), int(s.get("act_index", -1))])

	_end(state)
	return _result(errors)


func test_last_slot() -> Variant:
	var state := _begin()
	var errors: Array = []
	SaveStore.load_saves()
	if SaveStore.last_slot != SaveStore.DEFAULT_LAST_SLOT:
		errors.append("last_slot por defecto %d" % SaveStore.last_slot)
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	if SaveStore.last_slot != 1:
		errors.append("last_slot tras ranura 1: %d" % SaveStore.last_slot)
	SaveStore.new_game(4, CharacterCatalog.ID_SONIC)
	if SaveStore.last_slot != 4:
		errors.append("last_slot tras ranura 4: %d" % SaveStore.last_slot)
	SaveStore.load_saves()
	if SaveStore.last_slot != 4:
		errors.append("last_slot persistido %d != 4" % SaveStore.last_slot)
	SaveStore.start_session(1)
	if SaveStore.last_slot != 1:
		errors.append("last_slot tras continuar ranura 1: %d" % SaveStore.last_slot)
	SaveStore.load_saves()
	if SaveStore.last_slot != 1:
		errors.append("last_slot continuacion persistido %d != 1" % SaveStore.last_slot)
	SaveStore.new_game(0, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 0})
	if SaveStore.last_slot != 1:
		errors.append("NO SAVE cambio last_slot a %d" % SaveStore.last_slot)

	_end(state)
	return _result(errors)


func test_game_progress_con_y_sin_partidas() -> Variant:
	var state := _begin()
	var errors: Array = []
	SaveStore.load_saves()
	GameProgress.reset_overrides()

	if GameProgress.has_save():
		errors.append("GameProgress.has_save true sin partidas")
	if GameProgress.completed_acts() != 0:
		errors.append("GameProgress.completed_acts %d sin partidas" % GameProgress.completed_acts())

	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	if not GameProgress.has_save():
		errors.append("GameProgress.has_save false con ranura ocupada")
	if GameProgress.completed_acts() != 0:
		errors.append("completed_acts %d en partida nueva" % GameProgress.completed_acts())

	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 1})
	if GameProgress.completed_acts() != 2:
		errors.append("completed_acts %d != 2 en Final Fall Act 2" % GameProgress.completed_acts())

	SaveStore.new_game(2, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({"zone_id": "peak_panic", "act_index": 0})
	if GameProgress.completed_acts() != 3:
		errors.append("completed_acts %d != 3 (mayor entre ranuras)" % GameProgress.completed_acts())

	GameProgress.force_has_save = false
	GameProgress.force_completed_acts = 0
	GameProgress.force_debug_build = true
	if GameProgress.has_save():
		errors.append("force_has_save ignorado")
	if GameProgress.completed_acts() != 0:
		errors.append("force_completed_acts ignorado")
	if not GameProgress.is_debug_build():
		errors.append("force_debug_build ignorado")
	GameProgress.reset_overrides()
	if not GameProgress.has_save():
		errors.append("reset_overrides no volvio a SaveStore (has_save)")
	if GameProgress.completed_acts() != 3:
		errors.append("reset_overrides no volvio a SaveStore (completed_acts)")

	SaveStore.delete(1)
	SaveStore.delete(2)
	if GameProgress.has_save():
		errors.append("has_save true tras borrar todas las ranuras")
	if GameProgress.completed_acts() != 0:
		errors.append("completed_acts %d tras borrar todas" % GameProgress.completed_acts())

	_end(state)
	return _result(errors)


func test_escena_invalida_cae_a_la_primera_jugable() -> Variant:
	var state := _begin()
	var errors: Array = []
	var invalid := {
		"schema_version": SaveStore.SCHEMA_VERSION,
		"last_slot": 1,
		"slots": [
			{
				"occupied": true,
				"character_id": CharacterCatalog.ID_SONIC,
				"zone_id": "zona_inexistente",
				"act_index": 99,
			},
		],
	}
	_write_text(JSON.stringify(invalid))
	SaveStore.load_saves()
	var fallback := ActCatalog.first_act_scene()
	if SaveStore.start_scene(1) != fallback or fallback == "":
		errors.append("zona invalida: %s != %s" % [SaveStore.start_scene(1), fallback])

	var valid_act2 := {
		"schema_version": SaveStore.SCHEMA_VERSION,
		"last_slot": 1,
		"slots": [
			{
				"occupied": true,
				"character_id": CharacterCatalog.ID_SONIC,
				"zone_id": "final_fall",
				"act_index": 1,
				"max_zone_index": 1,
			},
		],
	}
	_write_text(JSON.stringify(valid_act2))
	SaveStore.load_saves()
	var act2_scene := str(((ActCatalog.ZONES[1] as Dictionary)["actos"] as Array)[1]["escena"])
	if SaveStore.start_scene(1) != act2_scene:
		errors.append("acto guardado: %s != %s" % [SaveStore.start_scene(1), act2_scene])

	_end(state)
	return _result(errors)
