extends RefCounted
## Pruebas de A245: entrar a una cinemática no congela la pantalla (LevelGate,
## CutsceneMount y la carga mientras se juega el nivel anterior).

const AID := "res://levels/angel_island_destruction/angel_island_destruction.tscn"
const DEF := "res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn"
const FF2 := "res://levels/final_fall/act_2/final_fall_2.tscn"
const DOOMSDAY := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const TEST_SAVE := "user://test_a245_saves.json"
const MAX_ADVANCES := 20000


static func _clean() -> void:
	LevelGate.reset()
	var i := 0
	while ScenePreloader.is_started() and not ScenePreloader.is_finished() and i < MAX_ADVANCES:
		ScenePreloader.advance()
		OS.delay_msec(1)
		i += 1
	ScenePreloader.reset()
	GameAudio.reset_shared()


static func _finish_job() -> bool:
	var i := 0
	while not LevelGate.job().is_done() and i < MAX_ADVANCES:
		LevelGate.job().advance()
		OS.delay_msec(1)
		i += 1
	return LevelGate.job().step == LevelGate.Step.READY


static func _enter_tree(path: String) -> Node2D:
	var sc: Node2D = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(sc)
	if not sc.is_node_ready():
		sc._ready()
	return sc


static func _leave_tree(sc: Node) -> void:
	sc.get_parent().remove_child(sc)
	sc.free()


func test_a245_el_montaje_se_reparte_y_el_tick_0_espera() -> Variant:
	for path: String in [AID, DEF]:
		_clean()
		var sc := _enter_tree(path)
		sc.auto_change_scene = false
		var msg := ""
		if sc.is_staged_setup_complete() or sc.view() != null:
			msg = "_ready montó la vista de una vez"
		var mount: CutsceneMount = sc.get_node_or_null("Mount")
		var steps := 0
		while msg == "" and not sc.is_staged_setup_complete() and steps < 20:
			# Sin montar no avanza.
			sc.step()
			var ticks: int = sc.sim().real_tick() if path == DEF else sc.sim().tick_count()
			if ticks != 0:
				msg = "la simulación avanzó sin estar montada"
			mount.step()
			steps += 1
		if msg == "" and (steps < 3 or not sc.is_staged_setup_complete() or sc.view() == null):
			msg = "montaje incompleto tras %d pasos" % steps
		if msg == "" and mount.get_child_count() != 0:
			msg = "quedó la cubierta o los sombreadores de prueba"
		if msg == "":
			sc.step()
			var after: int = sc.sim().real_tick() if path == DEF else sc.sim().tick_count()
			if after != 1:
				msg = "el primer tick tras montar fue %d" % after
		_leave_tree(sc)
		_clean()
		if msg != "":
			return "%s: %s" % [path.get_file(), msg]
	return true


func test_a245_preparar_carga_todo_sin_soltar_la_zona() -> Variant:
	for path: String in [AID, DEF]:
		_clean()
		LevelZoneCache.enter("res://levels/final_fall")
		var marker := "res://test_a245_marca.json"
		LevelDataCache.put_json(marker, {})
		LevelGate.prepare(path)
		var msg := ""
		if not _finish_job():
			msg = "la preparación no terminó"
		elif not LevelDataCache.has_json(marker):
			msg = "preparar la cinemática soltó la caché de la zona"
		else:
			var probe: Node = LevelGate.job().scene.instantiate()
			var paths: Dictionary = probe.prewarm_paths()
			probe.free()
			var wanted: PackedStringArray = paths["textures"].call()
			if wanted.is_empty() or LevelGate.held_resources(path).size() != wanted.size():
				msg = "retiene %d imágenes de %d" % [LevelGate.held_resources(path).size(),
						wanted.size()]
			for id: String in paths["audio"]:
				if msg == "" and not AudioCatalog.is_cached(id):
					msg = "sonido sin cargar: %s" % id
		_clean()
		LevelZoneCache.enter("")
		if msg != "":
			return "%s: %s" % [path.get_file(), msg]
	return true


func test_a245_el_nivel_anterior_pide_su_cinematica() -> Variant:
	_clean()
	LevelGate.ahead_in_headless = true
	var msg := ""
	var act: Node2D = (load(FF2) as PackedScene).instantiate()
	act.setup(Vector2i(427, 240))
	act._on_act_card_finished()
	if LevelGate.job() == null or LevelGate.job().path != AID:
		msg = "Final Fall 2 no preparó Angel Island"
	act.free()
	_clean()
	LevelGate.ahead_in_headless = true
	var flight := _enter_tree(DOOMSDAY)
	flight.act_card.finished.emit()
	if msg == "" and (LevelGate.job() == null or LevelGate.job().path != DEF):
		msg = "The Doomsday no preparó Death Egg Fall"
	_leave_tree(flight)
	_clean()
	return true if msg == "" else msg


func test_a245_el_menu_prepara_la_partida_de_continue() -> Variant:
	_clean()
	var previous := SaveStore.save_path
	SaveStore.save_path = TEST_SAVE
	DirAccess.remove_absolute(TEST_SAVE)
	SaveStore.load_saves()
	SaveStore.new_game(1, CharacterCatalog.ID_SONIC)
	LevelGate.ahead_in_headless = true
	var menu := MainMenuScreen.new()
	menu.setup()
	var target := SaveStore.start_scene(1)
	var msg := ""
	if LevelGate.job() == null or LevelGate.job().path != target:
		msg = "el menú no preparó %s" % target
	menu.free()
	DirAccess.remove_absolute(TEST_SAVE)
	SaveStore.save_path = previous
	SaveStore.load_saves()
	_clean()
	return true if msg == "" else msg
