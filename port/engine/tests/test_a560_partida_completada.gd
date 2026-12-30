extends RefCounted
## A560: partida completada calculada desde last_finished, partida incompleta
## fijada en su acto pendiente, lista táctil compacta y mini retratos en filas.

const DATA_SELECT := preload("res://menus/data_select/data_select_screen.tscn")
const TEST_SAVE := "user://test_a560_saves.json"
const TEST_CONFIG := "user://test_a560_settings.cfg"

const DOOMSDAY := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const PP1 := "res://levels/peak_panic/act_1/peak_panic_1.tscn"
const PP2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"

const WIDTHS: Array[int] = [320, 384, 426, 520]
const CHARACTERS: Array[String] = [
	CharacterCatalog.ID_SONIC,
	CharacterCatalog.ID_TAILS,
	CharacterCatalog.ID_KNUCKLES,
]


static func _isolate(mobile: bool) -> Dictionary:
	var st := {
		"save": SaveStore.save_path,
		"config": ScreenMode.config_path,
		"mobile": TouchAvailability.force_mobile,
		"touch": TouchAvailability.force_touchscreen,
	}
	SaveStore.save_path = TEST_SAVE
	ScreenMode.config_path = TEST_CONFIG
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_CONFIG)
	SaveStore.load_saves()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	TouchAvailability.force_mobile = mobile
	TouchAvailability.force_touchscreen = mobile
	MenuRoutes.reset_character_session()
	return st


static func _restore(st: Dictionary, screen: Node = null) -> void:
	if screen != null:
		screen.free()
	DirAccess.remove_absolute(TEST_SAVE)
	DirAccess.remove_absolute(TEST_CONFIG)
	SaveStore.save_path = str(st["save"])
	SaveStore.load_saves()
	ScreenMode.config_path = str(st["config"])
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	GameProgress.reset_overrides()
	TouchAvailability.force_mobile = st["mobile"]
	TouchAvailability.force_touchscreen = st["touch"]
	MenuRoutes.reset_character_session()


static func _expect(errors: Array, what: String, got: Variant, wanted: Variant) -> void:
	if got != wanted:
		errors.append("%s: %s != %s" % [what, str(got), str(wanted)])


static func _result(errors: Array) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


static func _screen(column: int, view: Vector2i, mobile: bool) -> DataSelectScreen:
	var s: DataSelectScreen = DATA_SELECT.instantiate()
	s.auto_step = false
	s.auto_change_scene = false
	s.setup(view, mobile, null, column)
	return s


## Puntos 1 y 2: is_complete se calcula de last_finished, no se guarda, y un
## archivo antiguo con game_complete true o false se lee sin fallar e ignora.
func test_is_complete_y_archivo_antiguo() -> Variant:
	var st := _isolate(false)
	var errors: Array = []

	_expect(errors, "sin last_finished", SaveStore.is_complete({}), false)
	_expect(errors, "last_finished FF2", SaveStore.is_complete({"last_finished": {"zone_id": "final_fall", "act_index": 1}}), false)
	_expect(errors, "last_finished PP1", SaveStore.is_complete({"last_finished": {"zone_id": "peak_panic", "act_index": 0}}), false)
	_expect(errors, "last_finished PP2", SaveStore.is_complete({"last_finished": {"zone_id": "peak_panic", "act_index": 1}}), true)
	# Si last_finished apunta más allá del último acto disponible, sigue siendo complete.
	_expect(errors, "last_finished posterior", SaveStore.is_complete({"last_finished": {"zone_id": "wood_works", "act_index": 0}}), true)

	# Archivo antiguo con game_complete=true sin last_finished -> incompleta.
	# Archivo antiguo con game_complete=false y last_finished=PP2 -> completa.
	var payload := {
		"schema_version": SaveStore.SCHEMA_VERSION,
		"last_slot": 1,
		"slots": [
			{
				"occupied": true,
				"character_id": CharacterCatalog.ID_SONIC,
				"zone_id": "final_fall",
				"act_index": 0,
				"max_zone_index": 1,
				"game_complete": true,
			},
			{
				"occupied": true,
				"character_id": CharacterCatalog.ID_TAILS,
				"zone_id": "final_fall",
				"act_index": 0,
				"max_zone_index": 1,
				"game_complete": false,
				"last_finished": {"zone_id": "peak_panic", "act_index": 1},
			},
		],
	}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(payload))
	f.close()

	_expect(errors, "load archivo antiguo", SaveStore.load_saves(), true)
	var s1 := SaveStore.get_slot(1)
	var s2 := SaveStore.get_slot(2)
	_expect(errors, "s1 sin clave game_complete", s1.has("game_complete"), false)
	_expect(errors, "s2 sin clave game_complete", s2.has("game_complete"), false)
	_expect(errors, "s1 game_complete=true ignorado", SaveStore.is_complete(s1), false)
	_expect(errors, "s2 game_complete=false ignorado", SaveStore.is_complete(s2), true)

	# Al guardar, tampoco se escribe game_complete.
	SaveStore.save()
	var saved_text := FileAccess.get_file_as_string(TEST_SAVE)
	_expect(errors, "no se guarda game_complete", saved_text.contains("game_complete"), false)

	_restore(st)
	return _result(errors)


## Puntos 3, 4 y 6: pending_act con y sin last_finished, y start_scene sigue
## al acto pendiente (también Acto 2 y primer acto nuevo aunque se jugara antes).
func test_pending_act_y_recorrido_de_tres_personajes() -> Variant:
	var st := _isolate(false)
	var errors: Array = []

	for ch in CHARACTERS:
		# Partida recién creada sin last_finished.
		SaveStore.new_game(1, ch)
		var expected_start := DOOMSDAY if ch == CharacterCatalog.ID_SONIC else FF1
		_expect(errors, "%s start_scene inicial" % ch, SaveStore.start_scene(1), expected_start)

		# Sin last_finished, si zone_id coincide con max_zone_index -> usa act_index guardado.
		SaveStore.update_progress({"zone_id": "final_fall", "act_index": 1})
		var d := SaveStore.get_slot(1)
		_expect(errors, "%s pending sin last_finished (misma zona)" % ch,
				SaveStore.pending_act(d), {"zone_id": "final_fall", "act_index": 1})
		_expect(errors, "%s start_scene FF2" % ch, SaveStore.start_scene(1), FF2)

		# Sin last_finished, si zone_id es anterior a max_zone_index -> primero de max_zone_index.
		SaveStore.update_progress({"zone_id": "final_fall", "act_index": 0})
		SaveStore.update_progress({"zone_id": "peak_panic", "act_index": 1})
		SaveStore.update_progress({"zone_id": "final_fall", "act_index": 0})
		d = SaveStore.get_slot(1)
		_expect(errors, "%s pending sin last_finished (zona anterior)" % ch,
				SaveStore.pending_act(d), {"zone_id": "peak_panic", "act_index": 0})
		_expect(errors, "%s start_scene PP1" % ch, SaveStore.start_scene(1), PP1)

		# Punto 6: con last_finished en FF2 (último de versión previa), aunque lo último
		# jugado fuera una zona anterior, pending_act es PP1 (primer acto nuevo).
		SaveStore.new_game(2, ch)
		SaveStore.update_progress({
			"zone_id": "final_fall",
			"act_index": 0,
			"last_finished": {"zone_id": "final_fall", "act_index": 1},
		})
		d = SaveStore.get_slot(2)
		_expect(errors, "%s deja de estar complete con actos nuevos" % ch, SaveStore.is_complete(d), false)
		_expect(errors, "%s pending tras FF2" % ch, SaveStore.pending_act(d), {"zone_id": "peak_panic", "act_index": 0})
		_expect(errors, "%s start_scene tras FF2" % ch, SaveStore.start_scene(2), PP1)

		# Incompleta en Data Select: sin flechas, PLAY entra a PP1.
		var ds := _screen(2, Vector2i(427, 240), false)
		var card := ds.classic_view().card_node(2)
		_expect(errors, "%s card badge PP1" % ch, card.badge_label_text(), "ACT 1")
		_expect(errors, "%s sin flecha arriba" % ch, card.zone_arrow_up_visual_rect().size, Vector2.ZERO)
		ds._change_vertical(-1)
		ds._change_vertical(1)
		ds._activate_selected(false)
		_expect(errors, "%s PLAY incompleta" % ch, ds.pending_scene_path, PP1)
		ds.free()

	_restore(st)
	return _result(errors)


## Punto 5: completada elige solo zonas jugables permitidas por el personaje,
## entra por el primer acto, y entrar/salir no quita COMPLETE.
func test_completada_elige_zona_y_no_pierde_complete() -> Variant:
	var st := _isolate(false)
	var errors: Array = []

	for ch in CHARACTERS:
		SaveStore.new_game(1, ch)
		SaveStore.update_progress({
			"zone_id": "final_fall",
			"act_index": 0,
			"last_finished": {"zone_id": "peak_panic", "act_index": 1},
		})
		var ds := _screen(1, Vector2i(427, 240), false)
		var expected_zones: Array[int] = [1, 2]
		if ch == CharacterCatalog.ID_SONIC:
			expected_zones = [0, 1, 2]
		var zones := ds._playable_zones_for(SaveStore.get_slot(1))
		_expect(errors, "%s zonas jugables" % ch, zones, expected_zones)
		# En vista clásica COMPLETE se cruza con la flecha arriba, así que sigue CLEAR.
		_expect(errors, "%s badge CLEAR" % ch, ds.classic_view().card_node(1).badge_label_text(), "CLEAR")

		# Ir a la primera zona permitida y lanzar: siempre entra por el primer acto.
		ds._change_vertical(-9)
		_expect(errors, "%s primera zona" % ch, ds.selected_zone_index_for_slot(1), expected_zones[0])
		ds._activate_selected(false)
		var want_scene := DOOMSDAY if ch == CharacterCatalog.ID_SONIC else FF1
		_expect(errors, "%s PLAY primera zona" % ch, ds.pending_scene_path, want_scene)
		ds.free()

		# Tras entrar y volver (aunque zone_id sea anterior y se actualice progreso), sigue COMPLETE.
		SaveStore.update_progress({"zone_id": "final_fall", "act_index": 0})
		_expect(errors, "%s sigue COMPLETE tras salir" % ch, SaveStore.is_complete(SaveStore.get_slot(1)), true)
		SaveStore.update_progress({"last_finished": {"zone_id": "final_fall", "act_index": 1}})
		_expect(errors, "%s sigue COMPLETE tras rejugar" % ch, SaveStore.is_complete(SaveStore.get_slot(1)), true)

	_restore(st)
	return _result(errors)


## Puntos 7, 8, 9 y notas de mini retratos: en 320, 384, 426 y 520, con los tres
## personajes, ROBOTIC RESORT y COMPLETE, ningún texto ni retrato sale de su fila
## ni pisa otro elemento.
func test_lista_tactil_retratos_y_textos_en_cuatro_anchos() -> Variant:
	var st := _isolate(true)
	var errors: Array = []

	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 1, "emeralds": [true, true, false, false, false, false, false]})
	SaveStore.new_game(2, CharacterCatalog.ID_TAILS)
	SaveStore.update_progress({"zone_id": "peak_panic", "act_index": 0, "emeralds": [true, true, true, true, true, true, true]})
	SaveStore.new_game(3, CharacterCatalog.ID_KNUCKLES)
	SaveStore.update_progress({
		"zone_id": "final_fall",
		"act_index": 0,
		"last_finished": {"zone_id": "peak_panic", "act_index": 1},
		"emeralds": [true, true, true, true, true, true, true],
	})

	for width in WIDTHS:
		var view_size := Vector2i(width, 240)
		for col in [1, 2, 3, 4]:
			var ds := _screen(col, view_size, true)
			var tv := ds.touch_view()
			# Comprobar también el peor caso de nombre largo (ROBOTIC RESORT) en la fila 1.
			var state: Dictionary = tv._state.duplicate(true)
			var rows: Array = state["rows"]
			(rows[1] as Dictionary)["zone_name"] = "ROBOTIC RESORT"
			(rows[1] as Dictionary)["act_badge"] = "ACT 2"
			if col == 3:
				(rows[3] as Dictionary)["zone_name"] = "ROBOTIC RESORT"
			tv.show_state(state)

			for r in [0, 1, 2, 3, 4]:
				var plate := tv.row_plate(r)
				var plate_rect := plate.logical_rect()
				var root := plate.get_parent()
				var portrait := tv.row_portrait(r)
				if portrait.visible and portrait.texture != null:
					var pr := Rect2(portrait.position, portrait.texture.get_size())
					if not plate_rect.encloses(pr):
						errors.append("%d col=%d fila=%d: retrato %s fuera de %s" % [width, col, r, str(pr), str(plate_rect)])
				var texts: Array[Rect2] = []
				for child in root.get_children():
					var t := child as UiText
					if t != null and t.visible:
						texts.append(Rect2(t.position + Vector2(t.align_offset_x(), 0),
								Vector2(UiText.text_width(t.text), UiStyle.glyph_height())))
				for i in texts.size():
					if texts[i].position.x < 0.0 or texts[i].end.x > plate_rect.size.x:
						errors.append("%d col=%d fila=%d: texto fuera %s en %s" % [width, col, r, str(texts[i]), str(plate_rect)])
					for j in range(i + 1, texts.size()):
						if texts[i].intersects(texts[j]):
							errors.append("%d col=%d fila=%d: textos pisados %s y %s" % [width, col, r, str(texts[i]), str(texts[j])])
			# En fila completada elegida: el nombre de zona en el medallón no tapa flechas ni PLAY.
			if col == 3:
				var ml := tv.medal_locked()
				if not ml.visible or ml.text != "ROBOTIC RESORT":
					errors.append("%d: medallón no muestra ROBOTIC RESORT (%s)" % [width, ml.text])
				var ml_rect := Rect2(
					tv.medal().position + ml.position + Vector2(ml.align_offset_x(), 0),
					Vector2(UiText.text_width(ml.text), UiStyle.glyph_height())
				)
				if ml_rect.intersects(tv.play_plate().hit_rect()):
					errors.append("%d: texto medallón %s pisa PLAY %s" % [width, str(ml_rect), str(tv.play_plate().hit_rect())])
				for delta in [-1, 1]:
					var ar := tv.arrow(delta)
					if ar.visible and ml_rect.intersects(ar.hit_rect()):
						errors.append("%d: texto medallón %s pisa flecha %s" % [width, str(ml_rect), str(ar.hit_rect())])
			ds.free()

	_restore(st)
	return _result(errors)
