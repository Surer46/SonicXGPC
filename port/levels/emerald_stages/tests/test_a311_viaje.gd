extends RefCounted
## A311: anillo gigante, Hidden Palace, fase especial y vuelta al acto; catálogo
## de fases, publicación, guardado y recarga.

const TEST_SAVE := "user://test_a311_saves.json"
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const VIEW := Vector2i(427, 240)
## El anillo no responde antes de 1000 ms (#1937).
const SETTLE_TICKS := 62
## Columna central por la que van corredor, anillos y bombas (vista de 320).
const PLAY_LEFT := 110
const PLAY_RIGHT := 210


class _NullInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


static func _begin() -> String:
	var previous := SaveStore.save_path
	SaveStore.save_path = TEST_SAVE
	_remove_temp()
	SaveStore.load_saves()
	MenuRoutes.reset_character_session()
	EmeraldTrip.reset()
	EmeraldTrip.auto_change_scene = false
	GameAudio.reset_shared()
	return previous


static func _end(previous: String) -> void:
	_remove_temp()
	SaveStore.save_path = previous
	SaveStore.load_saves()
	MenuRoutes.reset_character_session()
	EmeraldTrip.reset()
	GameProgress.reset_overrides()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ScreenOccupancy.clear()
	GameAudio.reset_shared()


static func _remove_temp() -> void:
	for path in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func _flags(won: int) -> Array:
	var out: Array = []
	for i in 7:
		out.append(i < won)
	return out


static func _expect(errors: Array, what: String, got: Variant, wanted: Variant) -> void:
	if got != wanted:
		errors.append("%s: %s, se esperaba %s" % [what, got, wanted])


static func _result(errors: Array) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


func test_catalogo_publicacion_y_depuracion() -> Variant:
	var errors: Array = []
	GameProgress.force_debug_build = false
	_expect(errors, "publicación con 0", EmeraldCatalog.next_stage(_flags(0)), 1)
	_expect(errors, "publicación con 3", EmeraldCatalog.next_stage(_flags(3)), 4)
	_expect(errors, "publicación con 4", EmeraldCatalog.next_stage(_flags(4)), 5)
	_expect(errors, "publicación con 6", EmeraldCatalog.next_stage(_flags(6)), 7)
	_expect(errors, "publicación con 7", EmeraldCatalog.next_stage(_flags(7)), 0)
	# Si un catálogo marca una fase «en_desarrollo», publicación la salta y depuración no.
	var con_marca: Array = EmeraldCatalog.STAGES.duplicate(true)
	con_marca[4] = {"en_desarrollo": true}
	con_marca[5] = {"en_desarrollo": true}
	con_marca[6] = {"en_desarrollo": true}
	_expect(errors, "en_desarrollo publicación con 4", EmeraldCatalog.next_stage(_flags(4), con_marca), 0)
	GameProgress.force_debug_build = true
	_expect(errors, "en_desarrollo depuración con 4", EmeraldCatalog.next_stage(_flags(4), con_marca), 5)
	_expect(errors, "depuración con 4", EmeraldCatalog.next_stage(_flags(4)), 5)
	_expect(errors, "depuración con 7", EmeraldCatalog.next_stage(_flags(7)), 0)
	_expect(errors, "hueco", EmeraldCatalog.next_stage([true, false, true]), 2)
	GameProgress.reset_overrides()
	return _result(errors)


## Acto armado sin dibujo, con lo que _ready() engancha para el anillo.
static func _open_act(character := CharacterCatalog.ID_SONIC) -> Node2D:
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(FF1) as PackedScene).instantiate()
	scene.setup(VIEW, false, _NullInput.new())
	return scene


static func _touch_ring(scene: Node2D) -> GiantRing:
	var level: Level = scene.level
	for _i in SETTLE_TICKS:
		level.tick()
	var ring: GiantRing = level.giant_rings[0]
	scene.player.set_pixel_position(ring.x, ring.y)
	level.tick()
	return ring


func test_publicacion_con_0_a_6_entra_con_7_da_el_premio() -> Variant:
	var previous := _begin()
	var errors: Array = []
	GameProgress.force_debug_build = false
	for won in [0, 3, 4, 6, 7]:
		var scene := _open_act()
		var level: Level = scene.level
		level.save_state.set_emerald_flags(_flags(won))
		var departure := EmeraldDeparture.attach(scene)
		scene.player.shield = PlayerHealth.SHIELD_NORMAL
		var ring := _touch_ring(scene)
		_expect(errors, "anillo quitado con %d" % won, ring.active, false)
		if won == 7:
			_expect(errors, "departure con 7", departure != null, true)
			_expect(errors, "captura con 7", level.is_captured(scene.player), false)
			_expect(errors, "premio con 7", scene.player.rings >= PhysicsConstants.GIANT_RING_BONUS_RINGS, true)
			_expect(errors, "escudo con 7", scene.player.shield, PlayerHealth.SHIELD_NONE)
			_expect(errors, "anillo no gastado", level.save_state.used_ring_ids(1), [])
		else:
			_expect(errors, "captura con %d" % won, level.is_captured(scene.player), true)
			_expect(errors, "fase con %d" % won,
					EmeraldTrip.ticket.stage if EmeraldTrip.ticket != null else 0, won + 1)
		EmeraldTrip.ticket = null
		scene.free()
	_end(previous)
	return _result(errors)


func test_destello_y_enterss_a_los_30_y_hidden_palace_a_los_110() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var scene := _open_act()
	var departure := EmeraldDeparture.attach(scene)
	_touch_ring(scene)
	var audio := GameAudio.shared()
	for i in SpecialStageConstants.DEPART_CHANGE_TICK - 1:
		departure.step()
		var want := 1 if i + 1 >= SpecialStageConstants.DEPART_FLASH_TICK else 0
		if audio.sample_count(SampleNames.SPECIAL_STAGE_ENTER) != want:
			errors.append("EnterSS en el tick %d" % (i + 1))
			break
		if (departure.get_node_or_null("FlashLayer/RingFlash") != null) != (want == 1):
			errors.append("destello en el tick %d" % (i + 1))
			break
	_expect(errors, "antes de los 110", EmeraldTrip.requested_scene, "")
	departure.step()
	_expect(errors, "a los 110", EmeraldTrip.requested_scene, EmeraldTrip.PALACE_SCENE)
	scene.free()
	_end(previous)
	return _result(errors)


func test_viaje_ganando_con_guardado_y_recarga() -> Variant:
	return _full_trip(true, CharacterCatalog.ID_SONIC)


func test_viaje_perdiendo_con_guardado_y_recarga() -> Variant:
	return _full_trip(false, CharacterCatalog.ID_SONIC)


func test_viaje_con_tails() -> Variant:
	return _full_trip(true, CharacterCatalog.ID_TAILS)


func test_viaje_con_knuckles() -> Variant:
	return _full_trip(false, CharacterCatalog.ID_KNUCKLES)


static func _ready_scene(path: String) -> Node2D:
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene._ready()
	scene.flush_staged_setup()
	return scene


## Con las escenas reales y sus _ready(): acto, Hidden Palace, fase y acto.
func _full_trip(win: bool, character: String) -> Variant:
	var previous := _begin()
	var errors: Array = []
	GameProgress.force_debug_build = false
	SaveStore.new_game(1, character)
	SaveStore.update_progress({"zone_id": "final_fall", "act_index": 0, "lives": 5, "score": 1000})
	SaveStore.start_session(1)
	MenuRoutes.register_act_launch(FF1, character)
	var left := _leave_act(errors)
	if not left.is_empty():
		_play_palace_and_stage(errors, win, CharacterCatalog.code_of(character))
		_check_return(errors, win, left)
		_check_reload(errors, win, character, left["ring_id"])
	_end(previous)
	return _result(errors)


## Toca el anillo con checkpoint y anillos; devuelve lo que la vuelta debe traer.
static func _leave_act(errors: Array) -> Dictionary:
	var act := _ready_scene(FF1)
	var level: Level = act.level
	var departure := act.get_node_or_null(EmeraldDeparture.NODE_NAME) as EmeraldDeparture
	if departure == null:
		act.free()
		errors.append("el acto no monta EmeraldDeparture")
		return {}
	var post := LampPost.Checkpoint.new()
	post.x = act.player.pixel_x()
	post.y = act.player.pixel_y()
	post.time = 33
	level.checkpoints[act.player.get_instance_id()] = post
	act.player.rings = 12
	var ring := _touch_ring(act)
	var left := {"ring_id": ring.ring_id, "pos": Vector2i(ring.x, ring.y),
			"time": level.save_state.return_time,
			"background": level.triggers.background_state}
	for _i in SpecialStageConstants.DEPART_CHANGE_TICK:
		departure.step()
	_expect(errors, "salida del acto", EmeraldTrip.requested_scene, EmeraldTrip.PALACE_SCENE)
	_expect(errors, "anillo usado en disco",
			(SaveStore.get_slot(1)["special_rings_used"] as Dictionary).has(FF1), true)
	act.free()
	return left


static func _play_palace_and_stage(errors: Array, win: bool, code: int) -> void:
	var palace := _ready_scene(EmeraldTrip.PALACE_SCENE)
	_expect(errors, "pedestal", palace.room.active_stage(), 1)
	_expect(errors, "personaje en la sala", palace.level.character_id, code)
	palace.room.stage_chosen.emit(1)
	_expect(errors, "salida de la sala", EmeraldTrip.requested_scene, EmeraldTrip.STAGE_SCENE)
	palace.free()

	var stage := (load(EmeraldTrip.STAGE_SCENE) as PackedScene).instantiate() as SpecialStage
	stage.auto_step = false
	stage.input_source = _NullInput.new()
	EmeraldTrip.enter_stage(stage, VIEW, PackedStringArray())
	_expect(errors, "fase", stage.stage_number, 1)
	_expect(errors, "personaje en la fase", stage.character_id, code)
	if win:
		stage.results.start(1, code, 10, false, stage.owned_emeralds)
		stage.owned_emeralds = stage.results.owned_after.duplicate()
		stage.score_total += 500
		stage.results.finished.emit()
	else:
		stage.run.finished = true
		stage.run.outcome = "fall_void"
		stage.step()
	_expect(errors, "salida de la fase", EmeraldTrip.requested_scene, FF1)
	stage.free()


static func _check_return(errors: Array, win: bool, left: Dictionary) -> void:
	var back := _ready_scene(FF1)
	var p: Player = back.player
	_expect(errors, "tarjeta del acto", back.act_card != null, true)
	_expect(errors, "anillo quitado al llegar", _ring_active(back.level, left["ring_id"]), false)
	_expect(errors, "columna del anillo", p.pixel_x(), left["pos"].x)
	var landed := p.pixel_y()
	_expect(errors, "fondo con la tarjeta", back.level.triggers.background_state, left["background"])
	_expect(errors, "bajo el anillo", landed >= left["pos"].y and landed - left["pos"].y < EmeraldTrip.GROUND_SEARCH, true)
	_expect(errors, "reloj", p.act_time, left["time"])
	_expect(errors, "puntos", p.score, 1500 if win else 1000)
	_expect(errors, "vidas", p.lives, 5)
	_expect(errors, "anillos", p.rings, 0)
	_expect(errors, "checkpoint", back.level.has_checkpoint(p), true)
	_expect(errors, "esmeraldas", back.level.save_state.emeralds, 1 if win else 0)
	back.level.tick()
	back.level.tick()
	_expect(errors, "de pie desde el principio", [p.grounded, p.pixel_y()], [true, landed])
	_expect(errors, "anillo usado", _ring_active(back.level, left["ring_id"]), false)
	_expect(errors, "billete consumido", EmeraldTrip.ticket, null)
	back.free()


## Recarga desde disco, como al cerrar el juego.
static func _check_reload(errors: Array, win: bool, character: String, ring_id: int) -> void:
	SaveStore.load_saves()
	var stored := SaveStore.get_slot(1)
	_expect(errors, "fases guardadas", stored["emeralds"], _flags(1 if win else 0))
	_expect(errors, "puntos guardados", int(stored["score"]), 1500 if win else 1000)
	# Ni Hidden Palace ni la fase cuentan como zona de la partida (A332).
	_expect(errors, "zona guardada", [stored["zone_id"], int(stored["act_index"])], ["final_fall", 0])
	SaveStore.start_session(1)
	MenuRoutes.register_act_launch(FF1, character)
	var again := _open_act(character)
	LevelSession.attach(again)
	again.level.tick()
	_expect(errors, "anillo tras recargar", _ring_active(again.level, ring_id), false)
	_expect(errors, "esmeraldas tras recargar", again.level.save_state.emeralds, 1 if win else 0)
	again.free()


static func _ring_active(level: Level, ring_id: int) -> bool:
	for ring: GiantRing in level.giant_rings:
		if ring.ring_id == ring_id:
			return ring.active
	return false


func test_salir_de_la_fase_olvida_el_viaje() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var stage := (load(EmeraldTrip.STAGE_SCENE) as PackedScene).instantiate() as SpecialStage
	stage.auto_step = false
	EmeraldTrip.ticket = EmeraldTrip.Ticket.new()
	EmeraldTrip.ticket.emeralds = [false, false, false, false, false, false, false]
	EmeraldTrip.enter_stage(stage, VIEW, PackedStringArray())
	stage.pause_controller.exit_requested.emit()
	_expect(errors, "EXIT", EmeraldTrip.requested_scene, MenuRoutes.exit_scene())
	_expect(errors, "billete", EmeraldTrip.ticket, null)
	stage.free()
	_end(previous)
	return _result(errors)


func test_argumentos_abren_una_fase_solo_en_depuracion() -> Variant:
	var previous := _begin()
	var errors: Array = []
	for debug in [true, false]:
		GameProgress.force_debug_build = debug
		var stage := (load(EmeraldTrip.STAGE_SCENE) as PackedScene).instantiate() as SpecialStage
		stage.auto_step = false
		EmeraldTrip.enter_stage(stage, VIEW, PackedStringArray(["--stage=6", "--character=tails"]))
		_expect(errors, "fase %s" % debug, stage.stage_number, 6 if debug else 1)
		_expect(errors, "personaje %s" % debug, stage.character_id,
				PhysicsConstants.CHARACTER_TAILS if debug else PhysicsConstants.CHARACTER_SONIC)
		stage.free()
	_end(previous)
	return _result(errors)


func test_partida_antigua_con_cantidad_de_esmeraldas() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema_version": 1, "slots": [
		{"occupied": true, "character_id": "sonic", "emeralds": 4},
		{"occupied": true, "character_id": "sonic", "emeralds": [false, true]},
	]}))
	file.close()
	SaveStore.load_saves()
	_expect(errors, "cantidad", SaveStore.get_slot(1)["emeralds"], _flags(4))
	_expect(errors, "fases", SaveStore.get_slot(2)["emeralds"],
			[false, true, false, false, false, false, false])
	_end(previous)
	return _result(errors)


func test_controles_tactiles_dejan_libre_la_pista() -> Variant:
	var previous := _begin()
	var errors: Array = []
	for view in [Vector2i(427, 240), Vector2i(384, 240), Vector2i(320, 224)]:
		var stage := (load(EmeraldTrip.STAGE_SCENE) as PackedScene).instantiate() as SpecialStage
		stage.auto_step = false
		stage.setup(1, PhysicsConstants.CHARACTER_SONIC, _NullInput.new(), view)
		var origin: int = floori((view.x - 320) / 2.0)
		var lane := Rect2i(origin + PLAY_LEFT, 0, PLAY_RIGHT - PLAY_LEFT, view.y)
		for id in [TouchLayout.STICK_ID, "jump"]:
			var rect := stage.touch_controls.piece_rect(id)
			if not rect.has_area() or not Rect2i(Vector2i.ZERO, view).encloses(rect):
				errors.append("%s no cabe en %s: %s" % [id, view, rect])
			elif rect.intersects(lane):
				errors.append("%s tapa la pista en %s: %s" % [id, view, rect])
		stage.free()
	_end(previous)
	return _result(errors)


## A355: tras vencer a Fang, el anillo de después de su pelea no lo revive; el
## de antes, o sin haberlo vencido, sí lo deja salir.
func test_fang_vencido_no_vuelve_tras_el_anillo() -> Variant:
	var errors: Array = []
	for case: Array in [["vencido, anillo de después", true, Vector2i(7438, 2571), false],
			["vencido, anillo de antes", true, Vector2i(3908, 1752), true],
			["sin vencer", false, Vector2i(7438, 2571), true]]:
		var previous := _begin()
		var first := _open_act(CharacterCatalog.ID_KNUCKLES)
		if case[1]:
			first.level.bosses[0].hits_left = 0
		first.level.save_state.return_x = case[2].x
		first.level.save_state.return_y = case[2].y
		EmeraldTrip.depart(first, first.level, first.player, false).returning = true
		first.free()
		var back := _open_act(CharacterCatalog.ID_KNUCKLES)
		var fang: FangBoss = back.level.bosses[0]
		if not EmeraldTrip.arrive(back, back.level, back.player):
			errors.append("%s: no volvió al acto" % case[0])
		var start: Rect2i = back.level.triggers.rect_of(PhysicsConstants.FANG_TRIGGER_START)
		back.player.set_pixel_position(start.get_center().x, start.get_center().y)
		for i in 90:
			back.level.tick()
		_expect(errors, "%s: Fang sale" % case[0], fang.entry_started, case[3])
		if not case[3]:
			_expect(errors, "se ve, explota o huye",
					fang.visible or fang.escape_active or not fang.debris.is_empty(), false)
		back.free()
		_end(previous)
	return _result(errors)
