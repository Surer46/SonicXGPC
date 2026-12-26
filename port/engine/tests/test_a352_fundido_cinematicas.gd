extends RefCounted
## Pruebas de A352: fundido lento a negro entre Death Egg Fall y la cinemática
## de Knuckles.

const DEF_SCENE := preload("res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn")
const KC_SCENE := preload("res://levels/knuckles_cutscene/knuckles_cutscene.tscn")
const FF1_PATH := "res://levels/final_fall/act_1/final_fall_1.tscn"
const DD_PATH := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const VIEW_427 := Vector2i(427, 240)
const MAX_ADVANCES := 20000
const MAX_DEF_TICKS := 3000


static func _check(errors: Array[String], ok: bool, msg: String) -> void:
	if not ok:
		errors.append(msg)


static func _result(errors: Array[String]) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


static func _save_routes() -> Dictionary:
	return {
		"act": MenuRoutes.launched_act_scene,
		"char": MenuRoutes.launched_character_id,
		"ret": MenuRoutes.cutscene_return_scene,
	}


static func _restore_routes(saved: Dictionary) -> void:
	MenuRoutes.launched_act_scene = str(saved["act"])
	MenuRoutes.launched_character_id = str(saved["char"])
	MenuRoutes.cutscene_return_scene = str(saved["ret"])


static func _find_gate(tree: SceneTree) -> LevelGate:
	for child: Node in tree.root.get_children():
		if child is LevelGate:
			return child as LevelGate
	return null


static func _finish_job() -> bool:
	var i: int = 0
	while LevelGate.job() != null and not LevelGate.job().is_done() and i < MAX_ADVANCES:
		LevelGate.job().advance()
		OS.delay_msec(1)
		i += 1
	return LevelGate.job() != null and LevelGate.job().is_done()


static func _clean_gate(tree: SceneTree, gate: LevelGate, prev: Node, dummy: Node) -> void:
	if gate != null and is_instance_valid(gate):
		gate.free()
	tree.current_scene = prev
	if dummy != null and is_instance_valid(dummy):
		if dummy.get_parent() == tree.root:
			tree.root.remove_child(dummy)
		dummy.free()
	GameAudio.shared().stop_all()
	LevelGate.reset()
	ScenePreloader.reset()


static func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	return ev


## (a) go() con darken_frames y escena sin cargar: siempre negro, nunca blanco,
## y no cambia hasta llegar a alfa 1 y estar cargada.
func test_go_con_darken_frames_sin_cargar_siempre_negro() -> Variant:
	var errors: Array[String] = []
	LevelGate.reset()
	ScenePreloader.reset()
	var tree := Engine.get_main_loop() as SceneTree
	var prev := tree.current_scene
	var dummy := Node.new()
	tree.root.add_child(dummy)
	tree.current_scene = dummy
	GameAudio.shared().play_music(DeathEggFallSim.MUSIC_ID, false)

	var frames_target: int = 10
	LevelGate.go(tree, KnucklesCutscene.SCENE_PATH, frames_target)
	var gate := _find_gate(tree)
	_check(errors, gate != null, "no se montó LevelGate")
	if gate != null:
		_check(errors, dummy.process_mode == Node.PROCESS_MODE_DISABLED,
				"la escena saliente no quedó detenida")
		_check(errors, not GameAudio.shared().is_music_playing(),
				"la música no se detuvo al empezar el fundido")
		_check(errors, not LevelGate.job().is_done(),
				"la escena ya estaba cargada antes de medir")
		_check(errors, gate.veil_color() == Color(Color.BLACK, 0.0),
				"color inicial no es negro transparente: %s" % str(gate.veil_color()))
		for f: int in range(1, frames_target + 1):
			var ready: bool = gate.advance_fade()
			var c: Color = gate.veil_color()
			_check(errors, not ready, "cambió antes de terminar en fotograma %d" % f)
			_check(errors, Color(c, 1.0) == Color.BLACK,
					"color distinto de negro en fotograma %d: %s" % [f, str(c)])
			_check(errors, is_equal_approx(c.a, float(f) / float(frames_target)),
					"alfa inesperado en fotograma %d: %.3f" % [f, c.a])
		# Con alfa 1 pero escena aún cargando, sigue en negro sin cambiar.
		for _extra: int in 3:
			_check(errors, not gate.advance_fade(),
					"cambió con la escena todavía sin cargar")
			_check(errors, gate.veil_color() == Color.BLACK,
					"dejó de ser negro total mientras esperaba carga")
		_check(errors, _finish_job(), "el trabajo de carga no terminó")
		_check(errors, gate.advance_fade(),
				"no cambió al estar en negro total y con la escena lista")
		_check(errors, gate.veil_color() == Color.BLACK, "color final != negro")

	_clean_gate(tree, gate, prev, dummy)
	return _result(errors)


## (b) go() sin darken_frames conserva el comportamiento previo: blanco a negro
## si no hay tarjeta y no está cargada; CARD_FADE_FRAMES si va a un acto con tarjeta.
func test_go_sin_darken_frames_conserva_comportamiento() -> Variant:
	var errors: Array[String] = []
	var tree := Engine.get_main_loop() as SceneTree
	var prev := tree.current_scene

	# Sin tarjeta y sin cargar: empieza blanco y oscurece a negro.
	LevelGate.reset()
	ScenePreloader.reset()
	LevelGate.go(tree, KnucklesCutscene.SCENE_PATH)
	var gate_c := _find_gate(tree)
	_check(errors, gate_c != null, "no se montó LevelGate para escena sin cargar")
	if gate_c != null:
		_check(errors, not gate_c.advance_fade(), "cambió antes de cargar")
		var c1: Color = gate_c.veil_color()
		var want1: Color = Color.WHITE.lerp(Color.BLACK, 1.0 / float(LevelGate.DARKEN_FRAMES))
		_check(errors, c1.is_equal_approx(want1),
				"sin darken_frames debe fundir de blanco a negro: dio %s, esperaba %s" % [str(c1), str(want1)])
	_clean_gate(tree, gate_c, prev, null)

	# Con tarjeta: fundido a negro en CARD_FADE_FRAMES.
	var dummy := Node.new()
	tree.root.add_child(dummy)
	tree.current_scene = dummy
	LevelGate.go(tree, FF1_PATH)
	var gate_a := _find_gate(tree)
	_check(errors, gate_a != null, "no se montó LevelGate hacia acto con tarjeta")
	if gate_a != null:
		_check(errors, _finish_job(), "no terminó carga de FF1")
		var f: int = 0
		while not gate_a.advance_fade() and f <= LevelGate.CARD_FADE_FRAMES + 1:
			f += 1
			_check(errors, Color(gate_a.veil_color(), 1.0) == Color.BLACK,
					"acto con tarjeta mostró color no negro en %d" % f)
		_check(errors, f == LevelGate.CARD_FADE_FRAMES,
				"acto con tarjeta debe tardar %d fotogramas, dio %d" % [LevelGate.CARD_FADE_FRAMES, f])
	_clean_gate(tree, gate_a, prev, dummy)
	return _result(errors)


static func _run_def_to_end(launched_act: String, char_id: String) -> Dictionary:
	MenuRoutes.launched_act_scene = launched_act
	MenuRoutes.launched_character_id = char_id
	var audio := GameAudio.new()
	var sc: DeathEggFall = DEF_SCENE.instantiate()
	sc.auto_step = false
	sc.auto_change_scene = false
	sc.setup(VIEW_427, false, audio)
	var sim := sc.sim()
	var fade_start: int = -1
	var fade_full: int = -1
	var end_tick: int = -1
	var alpha_at_end: float = 0.0
	for _i: int in MAX_DEF_TICKS:
		sc.step()
		var rt: int = sim.real_tick()
		var fa: float = sim.fade_alpha()
		if rt > DeathEggFallSim.FADE_IN_TICKS:
			if fade_start < 0 and fa > 0.0:
				fade_start = rt
			if fade_start >= 0 and fade_full < 0 and is_equal_approx(fa, 1.0):
				fade_full = rt
		if sc.is_finished():
			end_tick = rt
			alpha_at_end = fa
			break
	var cfg_ticks: int = sim.fade_out_ticks()
	sc.free()
	audio.free()
	return {
		"cfg_ticks": cfg_ticks,
		"fade_start": fade_start,
		"fade_full": fade_full,
		"end_tick": end_tick,
		"alpha_at_end": alpha_at_end,
	}


## (c) Partida nueva con Knuckles: fundido de 60 ticks, negro total antes de
## terminar, mismo tick final que con Sonic, y LevelGate con 10 fotogramas.
func test_final_natural_knuckles_60_ticks_y_go_10() -> Variant:
	var saved := _save_routes()
	var errors: Array[String] = []

	var sonic := _run_def_to_end(DD_PATH, CharacterCatalog.ID_SONIC)
	var tails := _run_def_to_end(DeathEggFall.SCENE_PATH, CharacterCatalog.ID_TAILS)
	var knux := _run_def_to_end(DeathEggFall.SCENE_PATH, CharacterCatalog.ID_KNUCKLES)

	_check(errors, int(sonic["cfg_ticks"]) == DeathEggFallSim.FADE_OUT_TICKS,
			"Sonic debe conservar %d ticks de fundido" % DeathEggFallSim.FADE_OUT_TICKS)
	_check(errors, int(tails["cfg_ticks"]) == DeathEggFallSim.FADE_OUT_TICKS,
			"Tails debe conservar %d ticks de fundido" % DeathEggFallSim.FADE_OUT_TICKS)
	_check(errors, int(knux["cfg_ticks"]) == DeathEggFall.SECOND_CUTSCENE_FADE_OUT_TICKS,
			"Knuckles debe usar 60 ticks de fundido, dio %d" % int(knux["cfg_ticks"]))

	_check(errors, int(knux["fade_start"]) == int(sonic["fade_start"]),
			"inicio de fundido distinto: Knuckles=%d Sonic=%d" % [int(knux["fade_start"]), int(sonic["fade_start"])])
	_check(errors, int(knux["end_tick"]) == int(sonic["end_tick"]),
			"tick final distinto: Knuckles=%d Sonic=%d" % [int(knux["end_tick"]), int(sonic["end_tick"])])
	_check(errors, int(knux["fade_full"]) - int(knux["fade_start"]) == 59,
			"duración real de fundido de Knuckles debe ser 60 ticks (diff 59), dio %d" % (int(knux["fade_full"]) - int(knux["fade_start"])))
	_check(errors, int(knux["fade_full"]) < int(knux["end_tick"]),
			"Knuckles debe llegar a negro total (%d) antes de terminar (%d)" % [int(knux["fade_full"]), int(knux["end_tick"])])
	_check(errors, is_equal_approx(float(knux["alpha_at_end"]), 1.0),
			"alpha al terminar debe ser 1.0, dio %.3f" % float(knux["alpha_at_end"]))

	# Al terminar en árbol con Knuckles, monta LevelGate con 10 fotogramas de negro.
	LevelGate.reset()
	ScenePreloader.reset()
	MenuRoutes.launched_act_scene = DeathEggFall.SCENE_PATH
	MenuRoutes.launched_character_id = CharacterCatalog.ID_KNUCKLES
	var tree := Engine.get_main_loop() as SceneTree
	var prev := tree.current_scene
	var audio := GameAudio.new()
	var sc: DeathEggFall = DEF_SCENE.instantiate()
	sc.auto_step = false
	sc.auto_change_scene = true
	sc.setup(VIEW_427, false, audio)
	tree.root.add_child(sc)
	tree.current_scene = sc
	for _i: int in MAX_DEF_TICKS:
		sc.step()
		if sc.is_finished():
			break
	var gate := _find_gate(tree)
	_check(errors, gate != null, "al terminar con Knuckles no montó LevelGate")
	if gate != null:
		_check(errors, _finish_job(), "no cargó KnucklesCutscene")
		var frames: int = 0
		while not gate.advance_fade() and frames <= 20:
			frames += 1
			_check(errors, Color(gate.veil_color(), 1.0) == Color.BLACK,
					"gate final mostró color no negro en %d" % frames)
		_check(errors, frames == DeathEggFall.SECOND_CUTSCENE_END_DARKEN_FRAMES,
				"gate final debe durar 10 fotogramas, dio %d" % frames)
	_clean_gate(tree, gate, prev, sc)
	audio.free()
	_restore_routes(saved)
	return _result(errors)


## (d) SKIP con Knuckles no pone la vista negra de golpe, para música, ignora
## entradas y funde en 45 fotogramas; con Sonic sigue igual que hoy.
func test_skip_knuckles_no_corta_a_negro_y_funde_45() -> Variant:
	var saved := _save_routes()
	var errors: Array[String] = []
	var tree := Engine.get_main_loop() as SceneTree
	var prev := tree.current_scene

	# Knuckles en partida nueva.
	LevelGate.reset()
	ScenePreloader.reset()
	MenuRoutes.launched_act_scene = DeathEggFall.SCENE_PATH
	MenuRoutes.launched_character_id = CharacterCatalog.ID_KNUCKLES
	var audio_k := GameAudio.new()
	var sc_k: DeathEggFall = DEF_SCENE.instantiate()
	sc_k.auto_step = false
	sc_k.auto_change_scene = true
	sc_k.setup(VIEW_427, false, audio_k)
	tree.root.add_child(sc_k)
	tree.current_scene = sc_k
	for _i: int in 40:
		sc_k.step()
	var next_k: Array[String] = []
	sc_k.next_scene_requested.connect(func(p: String) -> void: next_k.append(p))
	sc_k._input(_key(KEY_P))
	sc_k._input(_key(KEY_P))
	_check(errors, sc_k.is_finished(), "SKIP con Knuckles debe marcar fin")
	_check(errors, next_k == [KnucklesCutscene.SCENE_PATH],
			"SKIP con Knuckles debe pedir una sola vez KnucklesCutscene: %s" % str(next_k))
	_check(errors, audio_k.current_music_id() == "" and not audio_k.is_music_playing(),
			"SKIP con Knuckles debe parar la música")
	var fade_k := sc_k.view().fade_rect()
	_check(errors, not fade_k.visible and is_zero_approx(sc_k.sim().fade_alpha()),
			"SKIP con Knuckles no debe poner negra de golpe la vista")
	var gate_k := _find_gate(tree)
	_check(errors, gate_k != null, "SKIP con Knuckles debe montar LevelGate")
	if gate_k != null:
		_check(errors, sc_k.process_mode == Node.PROCESS_MODE_DISABLED,
				"SKIP con Knuckles debe dejar quieta la escena")
		_check(errors, _finish_job(), "no cargó KnucklesCutscene tras SKIP")
		var frames: int = 0
		while not gate_k.advance_fade() and frames <= 60:
			frames += 1
			_check(errors, Color(gate_k.veil_color(), 1.0) == Color.BLACK,
					"gate SKIP mostró color no negro en %d" % frames)
		_check(errors, frames == DeathEggFall.SECOND_CUTSCENE_SKIP_DARKEN_FRAMES,
				"gate SKIP con Knuckles debe durar 45 fotogramas, dio %d" % frames)
	_clean_gate(tree, gate_k, prev, sc_k)
	audio_k.free()

	# Sonic: SKIP pone la vista negra de golpe como hoy.
	MenuRoutes.launched_act_scene = DD_PATH
	MenuRoutes.launched_character_id = CharacterCatalog.ID_SONIC
	var audio_s := GameAudio.new()
	var sc_s: DeathEggFall = DEF_SCENE.instantiate()
	sc_s.auto_step = false
	sc_s.auto_change_scene = false
	sc_s.setup(VIEW_427, false, audio_s)
	for _i: int in 40:
		sc_s.step()
	sc_s.skip()
	var fade_s := sc_s.view().fade_rect()
	_check(errors, fade_s.visible and is_equal_approx(fade_s.color.a, 1.0),
			"SKIP con Sonic debe poner negra la vista de golpe")
	sc_s.free()
	audio_s.free()

	_restore_routes(saved)
	return _result(errors)


## (e) Cinemática de Knuckles: empieza en negro y a los 75 ticks se ve del todo.
func test_knuckles_cutscene_aparece_en_75_ticks() -> Variant:
	var errors: Array[String] = []
	var audio := GameAudio.new()
	var sc: KnucklesCutscene = KC_SCENE.instantiate()
	sc.auto_step = false
	sc.auto_change_scene = false
	sc.setup(VIEW_427, false, audio)
	var sim := sc.sim()

	_check(errors, KnucklesCutsceneSim.FADE_IN_TICKS == 75,
			"FADE_IN_TICKS esperado 75, actual %d" % KnucklesCutsceneSim.FADE_IN_TICKS)
	_check(errors, is_equal_approx(sim.fade_alpha(), 1.0),
			"tick 0 debe empezar en negro total")
	for t: int in range(1, 76):
		sc.step()
		if t == 30:
			_check(errors, sim.fade_alpha() > 0.5,
					"en tick 30 aún debe estar oscurecida (alpha=%.3f)" % sim.fade_alpha())
		if t == 74:
			_check(errors, sim.fade_alpha() > 0.0,
					"en tick 74 aún no debe ser 0 (alpha=%.3f)" % sim.fade_alpha())
		if t == 75:
			_check(errors, is_equal_approx(sim.fade_alpha(), 0.0),
					"en tick 75 debe verse del todo (alpha=%.3f)" % sim.fade_alpha())

	sc.free()
	audio.free()
	return _result(errors)
