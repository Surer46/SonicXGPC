extends RefCounted
## Pruebas de A348: cinemática de Knuckles antes de Final Fall 1.
##
## Comprueba:
## - Orden y ticks de todos los hechos (telones, rótulo, franja, nubes, Death
##   Egg nítido 1164 + explosiones 759 deterministas sin sonido, Fang + sonido
##   Eggmobile, Knuckles mirando y corriendo por los tres tramos, fin en 642).
## - Recorrido completo de Sonic, Tails y Knuckles (partida nueva y Act Select).
## - Saltar la cinemática lleva a Final Fall 1 y para la música.
## - En 320x240, 427x240 y 576x240 no queda hueco sin dibujar, sin estirar ni
##   reflejar, con desplazamiento correcto en vistas anchas y Fang empezando
##   fuera de la vista y pasando por cada punto en el mismo tick.

const KC_SCENE := preload("res://levels/knuckles_cutscene/knuckles_cutscene.tscn")
const DEF_SCENE := preload("res://levels/the_doomsday/death_egg_fall/death_egg_fall.tscn")
const DATA_SELECT_SCENE := preload("res://menus/data_select/data_select_screen.tscn")
const ACT_SELECT_SCENE := preload("res://menus/act_select/act_select_screen.tscn")

const TEST_SAVE := "user://test_a348_saves.json"
const DD_SCENE := "res://levels/the_doomsday/flight/the_doomsday.tscn"
const FF1_SCENE := "res://levels/final_fall/act_1/final_fall_1.tscn"
const VIEW_320 := Vector2i(320, 240)
const VIEW_427 := Vector2i(427, 240)
const VIEW_427_224 := Vector2i(427, 224)
const VIEW_576 := Vector2i(576, 240)


static func _check(errors: Array[String], ok: bool, msg: String) -> void:
	if not ok:
		errors.append(msg)


static func _result(errors: Array[String]) -> Variant:
	return true if errors.is_empty() else "; ".join(errors)


static func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	return ev


static func _isolate() -> Dictionary:
	var prev := {
		"save_path": SaveStore.save_path,
		"debug": GameProgress.force_debug_build,
	}
	SaveStore.save_path = TEST_SAVE
	DirAccess.remove_absolute(TEST_SAVE)
	SaveStore.load_saves()
	GameProgress.reset_overrides()
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.reset_character_session()
	MenuRoutes.consume_main_menu_row()
	GameAudio.shared().stop_all()
	return prev


static func _restore(prev: Dictionary) -> void:
	GameAudio.shared().stop_all()
	DirAccess.remove_absolute(TEST_SAVE)
	SaveStore.save_path = str(prev["save_path"])
	SaveStore.load_saves()
	GameProgress.reset_overrides()
	GameProgress.force_debug_build = prev["debug"]
	TouchAvailability.reset_runtime_state()
	UiInputHints.reset_runtime_state()
	ActSelectScreen.reset_remembered_selection()
	MenuRoutes.reset_character_session()
	MenuRoutes.consume_main_menu_row()


func test_hechos_tiempos_y_determinismo() -> Variant:
	var errors: Array[String] = []
	var audio := GameAudio.new()
	var sc: KnucklesCutscene = KC_SCENE.instantiate()
	sc.auto_step = false
	sc.auto_change_scene = false
	_check(errors, sc.setup(VIEW_427, false, audio), "setup devolvió false")

	var sim := sc.sim()
	var view := sc.view()
	var sounds: Array[Dictionary] = []
	var stopped: Array[int] = []
	var next_scenes: Array[String] = []
	sim.sound_requested.connect(func(id: String) -> void:
		sounds.append({"id": id, "tick": sim.tick_count()}))
	sim.music_stopped.connect(func() -> void: stopped.append(sim.tick_count()))
	sc.next_scene_requested.connect(func(p: String) -> void: next_scenes.append(p))

	# Tick 0: telón negro 1.0, música al 64 %, Knuckles anim 0, rótulo visible.
	_check(errors, is_equal_approx(sim.fade_alpha(), 1.0), "tick 0 fade_alpha != 1.0")
	_check(errors, sim.music_volume() == 64, "music_volume != 64")
	_check(errors, audio.current_music_id() == KnucklesCutsceneSim.MUSIC_ID,
			"música inicial != knuckles_cutscene")
	var knux := sim.actor_by_id("knuckles")
	var label := sim.actor_by_id("label")
	var strip := sim.actor_by_id("strip")
	var de := sim.actor_by_id("death_egg")
	var fang := sim.actor_by_id("fang")
	_check(errors, knux != null and knux.anim_index == 0 and knux.image == 9392,
			"Knuckles tick 0 debe estar en anim 0 (9392)")
	_check(errors, label != null and label.visible and is_equal_approx(label.alpha, 1.0),
			"rótulo tick 0 no visible")
	_check(errors, de != null and de.image == 1164 and Vector2(de.x, de.y).is_equal_approx(Vector2(-15.0, -23.0)),
			"Death Egg tick 0 incorrecto")
	_check(errors, fang != null and not fang.visible, "Fang debe empezar oculto")

	# Z-order: Death Egg y explosiones detrás de la franja, nubes y terreno.
	_check(errors, de.order < strip.order, "Death Egg debe ir detrás de la franja")
	_check(errors, KnucklesCutsceneSim.Z_EXPLOSION < strip.order, "Explosiones deben ir detrás de la franja")
	var de_sp := view.actor_sprite("death_egg")
	_check(errors, de_sp != null and de_sp.scale == Vector2.ONE
			and de_sp.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
			"Death Egg debe ser 1:1 sin suavizado")

	var strip_x0 := strip.x
	var exp_saw_alive := false
	var exp_saw_removed := false
	var knux_pos_after_run: Array[Vector2] = []

	for t in range(1, KnucklesCutsceneSim.END_TICK + 1):
		sc.step()
		if t == 30:
			_check(errors, is_equal_approx(strip.x, strip_x0 - 30.0 * 0.3),
					"franja no se movió a 0.3 px/tick")
			var want_de := Vector2(-15.0, -23.0) + Vector2(0.5556, 0.8315) * (0.3 * 30.0)
			_check(errors, Vector2(de.x, de.y).distance_to(want_de) < 0.01,
					"Death Egg no siguió dirección 27 a 0.3 px/tick")
		if t == KnucklesCutsceneSim.FADE_IN_TICKS:
			_check(errors, is_equal_approx(sim.fade_alpha(), 0.0), "tick 75 telón no desapareció")
		if t == 12:
			_check(errors, sim.explosions_spawned() == 2,
					"deben nacer explosiones cada 6 ticks (esperaba 2 en tick 12, dio %d)" % sim.explosions_spawned())
			if sim.actor_by_id("exp_1") != null:
				exp_saw_alive = true
				var exp_sp := view.actor_sprite("exp_1")
				_check(errors, exp_sp != null and exp_sp.material == null,
						"explosiones deben dibujarse con mezcla normal (sin material OR)")
		if t == 60 and sim.actor_by_id("exp_1") == null:
			exp_saw_removed = true
		if t == 240:
			_check(errors, label.visible and is_equal_approx(label.alpha, 1.0),
					"tick 240 rótulo debe seguir entero")
		if t == 257:
			_check(errors, label.visible and label.alpha > 0.3 and label.alpha < 0.7,
					"tick 257 rótulo debe estar desvaneciéndose")
		if t == 274:
			_check(errors, not label.visible, "tick 274 rótulo debe haberse ocultado")
		if t == 600:
			_check(errors, is_equal_approx(sim.fade_alpha(), 0.0), "tick 600 fade_out recién empieza")
		if t == 627:
			_check(errors, is_equal_approx(sim.fade_alpha(), 1.0), "tick 627 telón final debe ser 1.0")
		if sim.knuckles_run_tick() > 0 and t == sim.knuckles_run_tick() + 16:
			knux_pos_after_run.append(Vector2(knux.x, knux.y))
		if sim.knuckles_run_tick() > 0 and t == sim.knuckles_run_tick() + 35:
			knux_pos_after_run.append(Vector2(knux.x, knux.y))

	_check(errors, exp_saw_alive and exp_saw_removed, "las explosiones deben nacer y borrarse al acabar")
	_check(errors, sounds.size() == 1 and str(sounds[0]["id"]) == KnucklesCutsceneSim.SFX_EGGMOBILE
			and int(sounds[0]["tick"]) == 390,
			"sonido esperado solo eggmobile en tick 390, dio %s" % str(sounds))
	_check(errors, sim.knuckles_looked_tick() > 390 and sim.knuckles_looked_tick() < 420,
			"Knuckles debe mirar a la izquierda al asomar Fang, tick=%d" % sim.knuckles_looked_tick())
	_check(errors, sim.knuckles_run_tick() >= 480 and sim.knuckles_run_tick() <= 483,
			"Knuckles debe echar a correr al tocar Fang a 5456 (~481), dio %d" % sim.knuckles_run_tick())
	_check(errors, knux_pos_after_run.size() == 2
			and knux_pos_after_run[0].x > 220.0 and knux_pos_after_run[0].y < 145.0
			and knux_pos_after_run[1].x > 275.0 and knux_pos_after_run[1].y <= 116.0,
			"Knuckles no recorrió los tramos hacia arriba y derecha: %s" % str(knux_pos_after_run))
	_check(errors, not knux.visible, "Knuckles debe salir de la vista antes del final")
	_check(errors, sc.is_finished() and sim.tick_count() == 642, "debe terminar en tick 642")
	_check(errors, stopped == [642], "música debe pararse en tick 642, dio %s" % str(stopped))
	_check(errors, next_scenes == [FF1_SCENE], "al terminar debe pedir Final Fall 1, dio %s" % str(next_scenes))

	# Determinismo de explosiones con semilla fija.
	var sim_a := KnucklesCutsceneSim.new()
	var sim_b := KnucklesCutsceneSim.new()
	for _i in 30:
		sim_a.step()
		sim_b.step()
	var ea := sim_a.actor_by_id("exp_3")
	var eb := sim_b.actor_by_id("exp_3")
	_check(errors, ea != null and eb != null and is_equal_approx(ea.x, eb.x) and is_equal_approx(ea.y, eb.y),
			"explosiones no son deterministas")

	# Wrap vertical y horizontal de nubes.
	var sim_c := KnucklesCutsceneSim.new()
	var cloud := sim_c.actor_by_id("inst_851_4")
	cloud.y = -49.9
	cloud.x = -300.0
	sim_c.step()
	_check(errors, is_equal_approx(cloud.y, 280.0), "nube con y < -50 debe pasar a 280, dio %.2f" % cloud.y)
	_check(errors, cloud.x >= 427.0, "nube salida por izquierda debe reentrar por derecha, dio %.2f" % cloud.x)

	sc.free()
	audio.free()
	return _result(errors)


func test_saltar_cinematica_lleva_a_final_fall_1() -> Variant:
	var st := _isolate()
	var errors: Array[String] = []
	var audio := GameAudio.new()
	var sc: KnucklesCutscene = KC_SCENE.instantiate()
	sc.auto_step = false
	sc.auto_change_scene = false
	sc.setup(VIEW_427, false, audio)
	MenuRoutes.launched_act_scene = sc.scene_file_path
	var next_scenes: Array[String] = []
	sc.next_scene_requested.connect(func(p: String) -> void: next_scenes.append(p))

	for _i in 40:
		sc.step()
	sc._input(_key(KEY_P))
	_check(errors, sc.is_finished(), "KEY_P debe saltar la cinemática")
	_check(errors, next_scenes == [FF1_SCENE], "saltar debe llevar a FF1, dio %s" % str(next_scenes))
	_check(errors, MenuRoutes.launched_act_scene == FF1_SCENE,
			"launched_act_scene debe quedar en FF1, dio %s" % MenuRoutes.launched_act_scene)
	_check(errors, audio.current_music_id() == "", "saltar debe parar la música")

	sc.free()
	audio.free()
	_restore(st)
	return _result(errors)


func test_recorrido_tres_personajes_y_act_select() -> Variant:
	var st := _isolate()
	var errors: Array[String] = []

	# MenuRoutes.level_scenes() incluye la cinemática de Knuckles.
	_check(errors, MenuRoutes.level_scenes().has(KnucklesCutscene.SCENE_PATH),
			"MenuRoutes.level_scenes() no incluye knuckles_cutscene")

	# 1. Sonic: partida nueva -> The Doomsday -> Death Egg Fall -> FF1.
	var s_first := _start_new_game(1, 0)
	_check(errors, s_first == DD_SCENE, "Sonic nueva partida: %s" % s_first)
	MenuRoutes.launched_act_scene = DD_SCENE
	MenuRoutes.launched_character_id = CharacterCatalog.ID_SONIC
	_check(errors, _skip_def() == FF1_SCENE, "Sonic tras Death Egg Fall debe ir a FF1")

	# 2. Tails: partida nueva -> Death Egg Fall -> FF1.
	MenuRoutes.reset_character_session()
	var t_first := _start_new_game(2, 1)
	_check(errors, t_first == MenuRoutes.FLIGHT_CUTSCENE_SCENE, "Tails nueva partida: %s" % t_first)
	_check(errors, MenuRoutes.launched_act_scene == MenuRoutes.FLIGHT_CUTSCENE_SCENE,
			"Tails launched_act_scene inicial")
	var t_after_def := _skip_def()
	_check(errors, t_after_def == FF1_SCENE, "Tails tras Death Egg Fall: %s" % t_after_def)
	_check(errors, MenuRoutes.launched_act_scene == FF1_SCENE, "Tails launched_act_scene final")

	# 3. Knuckles: partida nueva -> Death Egg Fall -> Knuckles Cutscene -> FF1.
	MenuRoutes.reset_character_session()
	var k_first := _start_new_game(3, 2)
	_check(errors, k_first == MenuRoutes.FLIGHT_CUTSCENE_SCENE, "Knuckles nueva partida: %s" % k_first)
	var k_after_def := _skip_def()
	_check(errors, k_after_def == KnucklesCutscene.SCENE_PATH,
			"Knuckles tras Death Egg Fall debe ir a knuckles_cutscene, dio %s" % k_after_def)
	_check(errors, MenuRoutes.launched_act_scene == KnucklesCutscene.SCENE_PATH,
			"Knuckles launched_act_scene tras Death Egg Fall")
	var k_after_kc := _skip_kc()
	_check(errors, k_after_kc == FF1_SCENE, "Knuckles tras knuckles_cutscene debe ir a FF1, dio %s" % k_after_kc)
	_check(errors, MenuRoutes.launched_act_scene == FF1_SCENE, "Knuckles launched_act_scene final")

	# 4. Act Select con Knuckles en FF1: directo a FF1, sin cinemáticas.
	GameProgress.force_debug_build = true
	MenuRoutes.reset_character_session()
	var scr: ActSelectScreen = ACT_SELECT_SCENE.instantiate()
	scr.auto_step = false
	scr.auto_change_scene = false
	scr.setup(VIEW_427, false)
	var req_as: Array[String] = []
	scr.scene_requested.connect(func(p: String) -> void: req_as.append(p))
	scr.handle_input(_key(KEY_ENTER)) # ZONAS NORMALES
	scr.handle_input(_key(KEY_DOWN)) # Tails
	scr.handle_input(_key(KEY_DOWN)) # Knuckles
	scr.handle_input(_key(KEY_ENTER)) # paso ACTO
	scr.handle_input(_key(KEY_DOWN)) # Final Fall Act 1
	scr.handle_input(_key(KEY_ENTER))
	scr.handle_input(_key(KEY_ENTER)) # HYPER
	for _i in ActSelectScreen.FADE_OUT_TICKS:
		scr.step()
	_check(errors, req_as == [FF1_SCENE], "Act Select Knuckles no debe poner cinemáticas: %s" % str(req_as))
	scr.free()

	_restore(st)
	return _result(errors)


func test_resoluciones_sin_huecos_y_fang_fuera_de_vista() -> Variant:
	var errors: Array[String] = []
	var run_ticks: Dictionary = {}
	var fang_x_at_390: Dictionary = {}

	for size in [VIEW_320, VIEW_427, VIEW_576]:
		var audio := GameAudio.new()
		var sc: KnucklesCutscene = KC_SCENE.instantiate()
		sc.auto_step = false
		sc.auto_change_scene = false
		sc.setup(size, false, audio)
		var sim := sc.sim()
		var view := sc.view()

		var want_shift := maxf(0.0, float(size.x) - 427.0)
		var want_shift_y := maxf(0.0, float(size.y) - 224.0)
		_check(errors, is_equal_approx(view.actors_layer().position.x, want_shift),
				"%s: actors_layer.x=%.1f != %.1f" % [str(size), view.actors_layer().position.x, want_shift])
		_check(errors, is_equal_approx(view.actors_layer().position.y, want_shift_y),
				"%s: actors_layer.y=%.1f != %.1f" % [str(size), view.actors_layer().position.y, want_shift_y])
		_check(errors, is_equal_approx(view.strip_layer().position.y, want_shift_y),
				"%s: strip_layer.y=%.1f != %.1f" % [str(size), view.strip_layer().position.y, want_shift_y])
		_check(errors, view.sky_actors_layer().position.is_equal_approx(Vector2(want_shift, 0.0)),
				"%s: Death Egg y explosiones no deben desplazarse en vertical: %s" % [str(size), str(view.sky_actors_layer().position)])
		_check(errors, view.overlay_layer().position.is_equal_approx(Vector2.ZERO),
				"%s: overlay_layer (rótulo) no debe desplazarse" % str(size))
		_check(errors, view.background_rect().size == Vector2(size),
				"%s: fondo cielo no cubre toda la vista" % str(size))

		# Sin hueco bajo la roca (5449) ni bajo la franja 1711 a 240.
		var rock_sp := view.actor_sprite("inst_5449_9")
		_check(errors, rock_sp != null and rock_sp.texture != null
				and view.actors_layer().position.y + rock_sp.position.y + float(rock_sp.texture.get_height()) >= float(size.y),
				"%s: queda hueco bajo la roca" % str(size))

		# Cobertura continua de la franja 1711 en [0, size.x] y hasta el borde inferior.
		var tiles := view.strip_tiles()
		var min_x := 1e9
		var max_x := -1e9
		var strip_bottom := -1e9
		for sp in tiles:
			if not sp.visible:
				continue
			_check(errors, sp.scale == Vector2.ONE, "%s: franja estirada" % str(size))
			min_x = minf(min_x, sp.position.x)
			max_x = maxf(max_x, sp.position.x + float(sp.texture.get_width()))
			strip_bottom = maxf(strip_bottom, view.strip_layer().position.y + sp.position.y + float(sp.texture.get_height()))
		_check(errors, min_x <= 0.0 and max_x >= float(size.x) and strip_bottom >= float(size.y),
				"%s: franja deja hueco [%.1f, %.1f] bottom=%.1f" % [str(size), min_x, max_x, strip_bottom])

		# Fang empieza fuera de la vista por la izquierda al activarse.
		var fang := sim.actor_by_id("fang")
		var start_t := sim.fang_start_tick()
		var checked_outside := false
		for t in range(1, 500):
			sc.step()
			if t == start_t:
				var right_in_view := fang.x + want_shift - 27.0 + 55.0
				_check(errors, right_in_view <= 0.0,
						"%s: Fang no empieza fuera de la vista en tick %d (borde der=%.1f)" % [str(size), t, right_in_view])
				checked_outside = true
			if t == 390:
				fang_x_at_390[size.x] = fang.x
		_check(errors, checked_outside, "%s: no se comprobó entrada de Fang" % str(size))
		run_ticks[size.x] = sim.knuckles_run_tick()

		sc.free()
		audio.free()

	_check(errors, is_equal_approx(float(fang_x_at_390[427]), float(fang_x_at_390[576])),
			"Fang en tick 390 debe estar en la misma X en 427 y 576: %s" % str(fang_x_at_390))
	_check(errors, run_ticks[320] == run_ticks[427] and run_ticks[427] == run_ticks[576],
			"Knuckles debe empezar a correr en el mismo tick en todas las vistas: %s" % str(run_ticks))

	# A 224 el desplazamiento vertical es 0 y la roca y la franja llegan al borde.
	var audio_224 := GameAudio.new()
	var sc_224: KnucklesCutscene = KC_SCENE.instantiate()
	sc_224.auto_step = false
	sc_224.auto_change_scene = false
	sc_224.setup(VIEW_427_224, false, audio_224)
	var v224 := sc_224.view()
	_check(errors, is_equal_approx(v224.actors_layer().position.y, 0.0),
			"427x224: actors_layer.y debe ser 0, dio %.1f" % v224.actors_layer().position.y)
	_check(errors, is_equal_approx(v224.strip_layer().position.y, 0.0),
			"427x224: strip_layer.y debe ser 0, dio %.1f" % v224.strip_layer().position.y)
	_check(errors, is_equal_approx(v224.sky_actors_layer().position.y, 0.0),
			"427x224: sky_actors_layer.y debe ser 0")
	_check(errors, is_equal_approx(v224.overlay_layer().position.y, 0.0),
			"427x224: overlay_layer.y debe ser 0")
	sc_224.free()
	audio_224.free()
	return _result(errors)


func test_death_egg_volteado_horizontal() -> Variant:
	var errors: Array[String] = []
	var audio := GameAudio.new()
	var sc: KnucklesCutscene = KC_SCENE.instantiate()
	sc.auto_step = false
	sc.auto_change_scene = false
	_check(errors, sc.setup(VIEW_427, false, audio), "setup devolvió false")

	var sim := sc.sim()
	var view := sc.view()
	var de := sim.actor_by_id("death_egg")
	var de_sp := view.actor_sprite("death_egg")
	var de_assets := FlightSceneAssets.load_from_json(KnucklesCutsceneSim.DEATH_EGG_JSON_PATH)
	var hs := de_assets.image_hotspot(de.image)
	var tex_w := de_sp.texture.get_width()

	_check(errors, de_sp != null and de_sp.flip_h, "Death Egg debe dibujarse con flip_h=true")
	_check(errors, de_sp.scale == Vector2.ONE, "Death Egg debe mantener escala 1:1")
	var want_hs_x := float(tex_w - 1 - hs.x)
	var want_pos0 := Vector2(roundf(de.x) - want_hs_x, roundf(de.y) - float(hs.y))
	_check(errors, de_sp.position.is_equal_approx(want_pos0),
			"Death Egg tick 0 debe reflejar hotspot en X: dio %s, esperaba %s" % [str(de_sp.position), str(want_pos0)])

	var knux_sp := view.actor_sprite("knuckles")
	_check(errors, knux_sp != null and not knux_sp.flip_h, "Knuckles no debe tener flip_h")

	for _i in 60:
		sc.step()
	var want_pos60 := Vector2(roundf(de.x) - want_hs_x, roundf(de.y) - float(hs.y))
	_check(errors, de_sp.flip_h and de_sp.position.is_equal_approx(want_pos60),
			"Death Egg tick 60 debe mantener flip_h y hotspot reflejado")
	var exp_sp := view.actor_sprite("exp_10")
	_check(errors, exp_sp != null and not exp_sp.flip_h, "explosiones no deben tener flip_h")

	# Al voltear en horizontal la imagen 1164, la zona clara queda arriba a la derecha.
	var img := de_sp.texture.get_image()
	var lum_tl := 0.0
	var lum_tr := 0.0
	var half_w := img.get_width() / 2
	var half_h := img.get_height() / 2
	for y in half_h:
		for x in img.get_width():
			var src_x := (img.get_width() - 1 - x) if de_sp.flip_h else x
			var c := img.get_pixel(src_x, y)
			if c.a < 0.5:
				continue
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if x < half_w:
				lum_tl += lum
			else:
				lum_tr += lum
	_check(errors, lum_tr > lum_tl,
			"tras flip_h la zona clara del Death Egg debe quedar arriba a la derecha (tr=%.1f tl=%.1f)" % [lum_tr, lum_tl])

	sc.free()
	audio.free()
	return _result(errors)


static func _start_new_game(slot: int, down_presses: int) -> String:
	var ds: DataSelectScreen = DATA_SELECT_SCENE.instantiate()
	ds.auto_step = false
	ds.auto_change_scene = false
	ds.setup(VIEW_427, false, UserSettings.active(), slot)
	var req: Array[String] = []
	ds.scene_requested.connect(func(p: String) -> void: req.append(p))
	for _i in down_presses:
		ds.handle_input(_key(KEY_DOWN))
	ds.handle_input(_key(KEY_ENTER))
	ds.handle_input(_key(KEY_ENTER)) # HYPER
	for _i in DataSelectScreen.FADE_OUT_TICKS:
		ds.step()
	ds.free()
	return req[0] if req.size() == 1 else str(req)


static func _skip_def() -> String:
	var audio := GameAudio.new()
	var cs: DeathEggFall = DEF_SCENE.instantiate()
	cs.auto_step = false
	cs.auto_change_scene = false
	cs.setup(VIEW_427, false, audio)
	var next: Array[String] = []
	cs.next_scene_requested.connect(func(p: String) -> void: next.append(p))
	cs.skip()
	cs.free()
	audio.free()
	return next[0] if next.size() == 1 else str(next)


static func _skip_kc() -> String:
	var audio := GameAudio.new()
	var cs: KnucklesCutscene = KC_SCENE.instantiate()
	cs.auto_step = false
	cs.auto_change_scene = false
	cs.setup(VIEW_427, false, audio)
	var next: Array[String] = []
	cs.next_scene_requested.connect(func(p: String) -> void: next.append(p))
	cs.skip()
	cs.free()
	audio.free()
	return next[0] if next.size() == 1 else str(next)
