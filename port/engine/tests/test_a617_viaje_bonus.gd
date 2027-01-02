extends RefCounted
## A617: estrella del Lamp Post, selector, fase de bonus y vuelta al acto.
## Guía: docs/eventos/bonus-stages.md, §1.1, §1.2 y §1.5.

const C := preload("res://engine/physics_constants.gd")
const LEVEL_SCENE := preload("res://engine/simulation/level/level.tscn")
const TEST_SAVE := "user://test_a617_saves.json"
const FF1 := "res://levels/final_fall/act_1/final_fall_1.tscn"
const PP2 := "res://levels/peak_panic/act_2/peak_panic_2.tscn"
const SELECT := preload("res://levels/bonus_stages/bonus_select_screen.tscn")
const STAGE := preload("res://levels/bonus_stages/bonus_stage.tscn")
const VIEW := Vector2i(427, 240)
const HANDLE_STAR := 1056
## Edad de la estrella a la que se la toca en los viajes.
const CATCH_AGE := 150
const STAGE_LIMIT := 3000


class _NullInput extends InputSource:
	func poll() -> InputState:
		return InputState.new()


static func _begin() -> String:
	var previous := SaveStore.save_path
	SaveStore.save_path = TEST_SAVE
	_remove_temp()
	SaveStore.load_saves()
	MenuRoutes.reset_character_session()
	BonusTrip.reset()
	BonusTrip.auto_change_scene = false
	GameAudio.reset_shared()
	return previous


static func _end(previous: String) -> void:
	_remove_temp()
	SaveStore.save_path = previous
	SaveStore.load_saves()
	MenuRoutes.reset_character_session()
	BonusTrip.reset()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ScreenOccupancy.clear()
	GameAudio.reset_shared()


static func _remove_temp() -> void:
	for path in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func _expect(errors: Array, what: String, got: Variant, wanted: Variant) -> void:
	if got != wanted:
		errors.append("%s: %s, se esperaba %s" % [what, got, wanted])


static func _result(errors: Array) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


## Suelo plano en y = 800 con postes centrados en y = 769.
static func _flat(lamps: Array, emeralds: int, tick: int) -> Level:
	var lv: Level = LEVEL_SCENE.instantiate()
	lv.screen_size_override = VIEW
	var map := LevelCollisionMap.create(128, 64)
	var full := map.add_tile(TileCollision.make_full())
	map.fill_rect(0, 50, 128, 14, full)
	lv.load_map(map)
	lv.set_objects([], [], [], [], [], [], lamps)
	lv.save_state.emeralds = emeralds
	lv.tick_count = tick
	return lv


static func _standing(lv: Level, x: int, rings: int) -> Player:
	var p := lv.add_player(ReplayInput.new(), x, 780)
	p.grounded = true
	p.rings = rings
	return p


static func _has_star(emeralds: int, rings: int, tick: int) -> bool:
	var lamp := LampPost.create(5, "Lamp Post", 400, 769)
	var lv := _flat([lamp], emeralds, tick)
	_standing(lv, 400, rings)
	lv.tick()
	var out := lv.bonus_star != null
	lv.free()
	return out


func test_condiciones_de_la_estrella() -> Variant:
	var errors: Array = []
	_expect(errors, "25 anillos, 1 esmeralda, 181", _has_star(1, 25, 181), true)
	_expect(errors, "24 anillos", _has_star(1, 24, 181), false)
	_expect(errors, "sin esmeraldas", _has_star(0, 25, 181), false)
	_expect(errors, "tick 180", _has_star(1, 25, 180), false)
	var first := LampPost.create(5, "Lamp Post", 400, 769)
	var second := LampPost.create(6, "Lamp Post", 600, 769)
	var lv := _flat([first, second], 1, 181)
	var p := _standing(lv, 400, 30)
	lv.tick()
	p.set_pixel_position(600, 780)
	lv.tick()
	_expect(errors, "segunda estrella a la vez",
			[second.is_lit(p), lv.bonus_star.lamp_id], [true, first.id])
	lv.free()
	return _result(errors)


## Crece hasta 35 px, se apaga sola y ese poste no da otra.
func test_la_estrella_se_apaga_sola() -> Variant:
	var errors: Array = []
	var lamp := LampPost.create(5, "Lamp Post", 400, 769)
	var lv := _flat([lamp], 1, 181)
	var p := _standing(lv, 400, 30)
	lv.tick()
	var star := lv.bonus_star
	_expect(errors, "centro", star.center, Vector2i(400, 723))
	var peak := 0
	var ticks := 0
	while lv.bonus_star != null and ticks < 1000:
		lv.tick()
		ticks += 1
		peak = maxi(peak, star.radius)
	_expect(errors, "radio máximo", peak, 35 * C.BONUS_STAR_UNIT)
	_expect(errors, "vida en ticks", ticks, 475)
	for _i in 30:
		lv.tick()
	_expect(errors, "no vuelve", lv.bonus_star == null and lamp.is_lit(p), true)
	lv.free()
	return _result(errors)


func test_ventana_de_captura() -> Variant:
	var errors: Array = []
	var lv := _flat([], 1, 0)
	var p := _standing(lv, 400, 0)
	var star := BonusStar.new(Vector2i(400, 700))
	var catches := func(age: int, dx: int, dy: int, ysp: int, grounded: bool) -> bool:
		star.age = age
		p.set_pixel_position(400 + dx, 700 + dy)
		p.ysp = ysp
		p.grounded = grounded
		return star.catches(p)
	_expect(errors, "edad 100", catches.call(100, 0, 0, 256, false), false)
	_expect(errors, "edad 101", catches.call(101, 0, 0, 256, false), true)
	_expect(errors, "edad 349", catches.call(349, 0, 0, 256, false), true)
	_expect(errors, "edad 350", catches.call(350, 0, 0, 256, false), false)
	_expect(errors, "x 19", catches.call(200, -19, 0, 256, false), true)
	_expect(errors, "x 20", catches.call(200, 20, 0, 256, false), false)
	_expect(errors, "y -5", catches.call(200, 0, -5, 256, false), true)
	_expect(errors, "y -6", catches.call(200, 0, -6, 256, false), false)
	_expect(errors, "y 10", catches.call(200, 0, 10, 256, false), true)
	_expect(errors, "y 11", catches.call(200, 0, 11, 256, false), false)
	_expect(errors, "subiendo", catches.call(200, 0, 0, -256, false), false)
	_expect(errors, "en el suelo", catches.call(200, 0, 0, 256, true), false)
	p.super_form.active = true
	_expect(errors, "en Super", catches.call(200, 0, 0, 256, false), false)
	lv.free()
	return _result(errors)


## Acto armado como en _ready(), sin tarjeta.
static func _open_act(path: String, character: String, decor := false) -> Node2D:
	MenuRoutes.launched_character_id = character
	var scene: Node2D = (load(path) as PackedScene).instantiate()
	scene.setup(VIEW, decor, _NullInput.new())
	return scene


static func _close(scene: Node2D) -> void:
	scene.free()


## El último poste del acto que está apoyado en el suelo (en FF1 el primero
## flota sobre él).
static func _post(level: Level) -> LampPost:
	return level.lamp_posts[mini(1, level.lamp_posts.size() - 1)]


## Enciende ese poste con las condiciones de la estrella.
static func _light(scene: Node2D) -> LampPost:
	var level: Level = scene.level
	var lamp := _post(level)
	level.save_state.set_emerald_flags([true, false, true])
	level.tick_count = C.LAMP_POST_STAR_MIN_TICKS + 1
	scene.player.rings = 30
	scene.player.set_pixel_position(lamp.x, lamp.y)
	level.camera.reset_to_target()
	level.tick()
	return lamp


static func _catch(scene: Node2D) -> void:
	var p: Player = scene.player
	var star: BonusStar = scene.level.bonus_star
	star.age = CATCH_AGE
	p.set_pixel_position(star.center.x, star.center.y)
	p.grounded = false
	p.xsp = 0
	p.ysp = 256
	scene.level.tick()


static func _select(errors: Array) -> void:
	var screen: BonusSelectScreen = SELECT.instantiate()
	_expect(errors, "selector con billete", BonusTrip.enter_select(screen, VIEW), true)
	_expect(errors, "casillas", [screen.select.is_available(0), screen.select.is_available(1),
			screen.select.is_available(2)], [true, false, true])
	screen.select.move(1)
	screen.select.confirm()
	for _i in BonusSelectScreen.EXIT_TICKS:
		screen.step()
	_expect(errors, "a la fase", BonusTrip.requested_scene, BonusTrip.STAGE_SCENE)
	screen.free()


static func _enter_stage(errors: Array) -> BonusStage:
	var stage: BonusStage = STAGE.instantiate()
	_expect(errors, "fase con billete",
			BonusTrip.enter_stage(stage, VIEW, InputSource.new()), true)
	return stage


static func _run_to_end(stage: BonusStage) -> void:
	for _i in STAGE_LIMIT:
		if stage.run.done:
			return
		stage.step()


static func _free_stage(stage: BonusStage) -> void:
	stage.audio.stop()
	stage.free()


## Viaje entero desde FF1. 'outcome': "win" o "lose".
static func _trip(errors: Array, character: String, outcome: String, shield: int) -> void:
	var scene := _open_act(FF1, character)
	var level: Level = scene.level
	var p: Player = scene.player
	BonusDeparture.watch(scene)
	var departure := scene.get_node(BonusDeparture.BONUS_NODE_NAME) as BonusDeparture
	var lamp := _light(scene)
	_expect(errors, "hay estrella", level.bonus_star != null, true)
	if level.bonus_star == null:
		_close(scene)
		return
	p.score = 1200
	p.lives = 4
	p.shield = shield
	level.triggers.resume_background(1)
	if not level.giant_rings.is_empty():
		level.giant_rings[0].remove()
	_catch(scene)
	var time := p.act_time
	_expect(errors, "captado", [level.is_captured(p), level.bonus_star == null], [true, true])
	var lamp_id := lamp.id
	var lamp_x := lamp.x
	var foot := lamp.foot_y()
	var gone: int = level.giant_rings.size()
	for _i in SpecialStageConstants.DEPART_CHANGE_TICK:
		departure.step()
	_expect(errors, "al selector", BonusTrip.requested_scene, BonusTrip.SELECT_SCENE)
	_close(scene)

	_select(errors)
	var stage := _enter_stage(errors)
	_expect(errors, "fase, personaje y entrada",
			[stage.run.phase_number, stage.run.entry_rings, stage.run.entry_shield],
			[3, 30, shield])
	stage.run.lives = 1
	if outcome == "win":
		stage.run.blue_orbs = 70
		stage.run.rings = 57
		stage.run.score = 5400
		stage.run.items.shield = BonusItems.SHIELD_WATER
		stage.run._end(BonusRun.END_WON)
	else:
		stage.run.score = 700
		stage.run._red_orb_touched = true
	var finished: Array = []
	stage.finished.connect(func(r: Dictionary) -> void: finished.append(r))
	_run_to_end(stage)
	_expect(errors, "fase terminada", finished.size(), 1)
	_expect(errors, "vuelta al acto", BonusTrip.requested_scene, FF1)
	_free_stage(stage)
	if finished.is_empty():
		return
	var result: Dictionary = finished[0]

	scene = _open_act(FF1, character)
	level = scene.level
	p = scene.player
	_expect(errors, "llega", BonusTrip.arrive(scene, level, p), true)
	_expect(errors, "billete consumido", BonusTrip.ticket, null)
	_expect(errors, "junto al poste", [p.pixel_x(), absi(p.pixel_y() + p.height_radius - foot) <= 4],
			[lamp_x, true])
	_expect(errors, "anillos y escudo", [p.rings, p.shield],
			[result["exit_rings"], result["exit_shield"]])
	_expect(errors, "lo que sale de la fase", [p.rings, p.shield],
			[57, BonusItems.SHIELD_WATER] if outcome == "win" else [30, shield])
	_expect(errors, "puntos y vidas", [p.score, p.lives],
			[1200 + int(result["score"]) + int(result["prize"]), 5])
	_expect(errors, "reloj del acto", p.act_time, time)
	var cp: LampPost.Checkpoint = level.checkpoints.get(p.get_instance_id())
	_expect(errors, "checkpoint", -1 if cp == null else cp.lamp_id, lamp_id)
	_expect(errors, "fondo", level.triggers.background_state, 1)
	if gone > 0:
		_expect(errors, "anillo gigante usado", level.giant_rings[0].active, false)

	# De vuelta en el poste, con todo a favor: ya está encendido, no hay estrella.
	BonusDeparture.watch(scene)
	var again := _light(scene)
	_expect(errors, "sin segunda estrella",
			[again.is_lit(p), level.bonus_star == null], [true, true])
	_close(scene)


func test_viaje_ganando_con_sonic() -> Variant:
	var previous := _begin()
	var errors: Array = []
	_trip(errors, CharacterCatalog.ID_SONIC, "win", PlayerHealth.SHIELD_NONE)
	_end(previous)
	return _result(errors)


func test_viaje_perdiendo_con_tails_conserva_escudo_normal() -> Variant:
	var previous := _begin()
	var errors: Array = []
	_trip(errors, CharacterCatalog.ID_TAILS, "lose", PlayerHealth.SHIELD_NORMAL)
	_end(previous)
	return _result(errors)


func test_viaje_ganando_con_knuckles() -> Variant:
	var previous := _begin()
	var errors: Array = []
	_trip(errors, CharacterCatalog.ID_KNUCKLES, "win", PlayerHealth.SHIELD_FIRE)
	_end(previous)
	return _result(errors)


func test_salir_de_la_fase_va_al_menu() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var scene := _open_act(FF1, CharacterCatalog.ID_SONIC)
	var lamp := _light(scene)
	BonusTrip.depart(scene, scene.level, scene.player, lamp, false)
	BonusTrip.ticket.phase = 1
	_close(scene)
	var stage := _enter_stage(errors)
	stage.exit_requested.emit()
	_expect(errors, "al menú", BonusTrip.requested_scene, MenuRoutes.exit_scene())
	_expect(errors, "sin billete", BonusTrip.ticket, null)
	_free_stage(stage)
	_end(previous)
	return _result(errors)


## Fase ganada en 'slot' con esos récords; devuelve lo que queda en la ranura.
static func _win_records(errors: Array, slot: int, orbs: int, link: int, score: int) -> Dictionary:
	var scene := _open_act(FF1, CharacterCatalog.ID_SONIC)
	var lamp := _light(scene)
	BonusTrip.depart(scene, scene.level, scene.player, lamp, true)
	BonusTrip.ticket.phase = 1
	_close(scene)
	var stage := _enter_stage(errors)
	stage.finished.emit({"exit_rings": 0, "exit_shield": 0, "score": 0, "prize": 0, "lives": 0,
			"phase": 1, "records": {"orbs": orbs, "link": link, "score": score}})
	_free_stage(stage)
	BonusTrip.ticket = null
	return SaveStore.get_slot(slot).get(SaveStore.KEY_BONUS_RECORDS, {}).get("1", {})


func test_records_solo_mejoran_y_no_save_no_escribe() -> Variant:
	var previous := _begin()
	var errors: Array = []
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	_expect(errors, "primeros", _win_records(errors, 1, 60, 10, 900),
			{"best_orbs": 60, "best_link": 10, "best_score": 900})
	_expect(errors, "solo mejora", _win_records(errors, 1, 50, 12, 800),
			{"best_orbs": 60, "best_link": 12, "best_score": 900})
	SaveStore.load_saves()
	_expect(errors, "en disco", SaveStore.get_slot(1)[SaveStore.KEY_BONUS_RECORDS].get("1", {}),
			{"best_orbs": 60, "best_link": 12, "best_score": 900})

	_remove_temp()
	SaveStore.load_saves()
	SaveStore.new_game(SaveStore.NO_SAVE, CharacterCatalog.ID_SONIC)
	_expect(errors, "NO SAVE en la sesión", _win_records(errors, SaveStore.NO_SAVE, 61, 2, 3),
			{"best_orbs": 61, "best_link": 2, "best_score": 3})
	_expect(errors, "NO SAVE sin archivo", FileAccess.file_exists(TEST_SAVE), false)
	_end(previous)
	return _result(errors)


func test_una_partida_vieja_se_abre_sin_records() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema_version": 1, "last_slot": 1, "slots": [
		{"occupied": true, "character_id": CharacterCatalog.ID_SONIC, "score": 77, "form": "hyper"},
	]}))
	file.close()
	SaveStore.load_saves()
	var slot := SaveStore.get_slot(1)
	_expect(errors, "abre", [slot.get("score"), slot.get(SaveStore.KEY_BONUS_RECORDS)], [77, {}])
	_end(previous)
	return _result(errors)


## La estrella no toca la simulación del acto: con ella y sin ella, igual.
func test_sin_tocar_la_estrella_el_acto_no_cambia() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var traces: Array = []
	for emeralds: bool in [false, true]:
		var scene := _open_act(FF1, CharacterCatalog.ID_SONIC)
		BonusDeparture.watch(scene)
		var level: Level = scene.level
		var lamp: LampPost = level.lamp_posts[0]
		level.save_state.set_emerald_flags([emeralds])
		level.tick_count = C.LAMP_POST_STAR_MIN_TICKS + 1
		scene.player.rings = 30
		scene.player.set_pixel_position(lamp.x, lamp.y)
		var trace: Array = []
		var had_star := false
		for _i in 240:
			level.tick()
			had_star = had_star or level.bonus_star != null
			var p: Player = scene.player
			trace.append([p.x_sub, p.y_sub, p.xsp, p.ysp, p.rings, p.act_time])
		_expect(errors, "estrella", had_star, emeralds)
		traces.append(trace)
		_close(scene)
	_expect(errors, "trazas iguales", traces[0] == traces[1], true)
	_end(previous)
	return _result(errors)


## Las partículas se cargan con el acto y se ven al salir la estrella.
func test_la_estrella_se_dibuja_sin_cargar_nada() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var scene := _open_act(FF1, CharacterCatalog.ID_SONIC, true)
	var view: LevelObjectsView = scene.objects_view
	_expect(errors, "cargada con el acto", view._data.get(HANDLE_STAR) != null, true)
	_light(scene)
	for _i in 20:
		scene.level.tick()
		view.tick()
	var shown := 0
	for i in C.BONUS_STAR_PARTICLES:
		var sprite := view.sprite_of("lampstar%d" % i)
		if sprite != null and sprite.visible:
			shown += 1
	_expect(errors, "partículas a la vista", shown, C.BONUS_STAR_PARTICLES)
	scene.level.bonus_star = null
	view.tick()
	view.tick()
	_expect(errors, "se quitan", view.sprite_of("lampstar0") == null
			or not view.sprite_of("lampstar0").visible, true)
	_close(scene)
	_end(previous)
	return _result(errors)


## Volver de la fase no abre la ruta del Fang de Peak Panic 2 (Knuckles).
func test_la_ruta_del_fang_sigue_cerrada() -> Variant:
	var previous := _begin()
	var errors: Array = []
	var scene := _open_act(PP2, CharacterCatalog.ID_KNUCKLES)
	var lamp := _light(scene)
	BonusTrip.depart(scene, scene.level, scene.player, lamp, false)
	BonusTrip.ticket.returning = true
	_close(scene)
	scene = _open_act(PP2, CharacterCatalog.ID_KNUCKLES)
	_expect(errors, "llega", BonusTrip.arrive(scene, scene.level, scene.player), true)
	scene.level.tick()
	scene.level.tick()
	var closed: Array = []
	for object: ZoneObject in scene.level.zone_objects:
		if object.object_name == "fang_route":
			closed.append(object.get("closed"))
	_expect(errors, "ruta cerrada", closed, [true])
	_close(scene)
	_end(previous)
	return _result(errors)
